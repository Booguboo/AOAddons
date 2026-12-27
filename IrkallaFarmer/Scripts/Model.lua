-- IrkallaFarmer: quests, anchor rotation, weekly progress and currency state.

local IF = IrkallaFarmer
local U = IF.Util
local S = IF.Schedule

local M = {}
IF.Model = M

local CONFIG_SECTION = "IrkallaFarmer"
local CURRENCY_NAME = "сигнет иркаллы"
local DAILY_PREFIX = "указ иркаллы"
local WEEKLY_NAME = "воля иркаллы"
local WEEKLY_TARGET = 3
local TRACKING_VERSION = 1

local QUEST_REFRESH_DELAY_MS = 120
local CURRENCY_RETRY_MS = 15000

local QUEST_READY_TO_RETURN = rawget(_G, "QUEST_READY_TO_RETURN")
local QUEST_COMPLETED = rawget(_G, "QUEST_COMPLETED")

local state = {
    ready = false,
    nowMs = 0,
    dayIndex = nil,
    weekIndex = nil,
    anchor = nil,
    todayTypeIndex = nil,
    schedule = nil,
    dailyFound = {},
    dailyMeta = {},
    dailyIds = {},
    dailyDone = { day = nil, type = nil },
    needsTrackingMigration = false,
    weeklyId = nil,
    lastQuestId = nil,
    questToken = nil,
    lastDiagKey = nil,
    lastWeeklyDiag = nil,
    weekly = {
        loaded = false,
        week = nil,
        best = 0,
        present = false,
        taken = false,
        ready = false,
        turnedInWeek = nil,
        current = nil,
    },
    currency = {
        id = nil,
        value = nil,
        icon = nil,
        sysName = nil,
        found = false,
        retryAt = 0,
    },
    currencyDiagLogged = false,
}

local function Clamp(value, low, high)
    value = tonumber(value) or low
    if value < low then return low end
    if value > high then return high end
    return value
end

local function HasAvatar()
    local ok, exists = pcall(function() return avatar.IsExist() end)
    return ok and exists == true
end

local function GetGlobalConfig()
    local cfg = U.Try(function() return userMods.GetGlobalConfigSection(CONFIG_SECTION) end)
    if type(cfg) ~= "table" then cfg = {} end
    return cfg
end

local function SaveGlobalConfig(cfg)
    local ok, err = pcall(userMods.SetGlobalConfigSection, CONFIG_SECTION, cfg)
    if not ok then
        U.Log("global config save failed: " .. tostring(err))
    end
end

local function GetAvatarConfig()
    local cfg = U.Try(function() return userMods.GetAvatarConfigSection(CONFIG_SECTION) end)
    if type(cfg) ~= "table" then cfg = {} end
    return cfg
end

local function SaveAvatarConfig(cfg)
    local ok, err = pcall(userMods.SetAvatarConfigSection, CONFIG_SECTION, cfg)
    if not ok then
        U.Log("avatar config save failed: " .. tostring(err))
    end
end

-- Text helpers ---------------------------------------------------------------

local function ValueToUtf8(value)
    if value == nil then return "" end
    local ok, ws = pcall(function() return value:ToWString() end)
    if ok and ws ~= nil then
        return U.FromWide(ws)
    end
    return U.FromWide(value)
end

local function NormalizeName(value)
    return U.NormalizeUtf8(ValueToUtf8(value))
end

local function GetDailyTypeIndex(normalizedName)
    if normalizedName:sub(1, #DAILY_PREFIX) ~= DAILY_PREFIX then
        return nil
    end
    local rest = normalizedName:sub(#DAILY_PREFIX + 1)
    if rest:sub(1, 1) ~= ":" then return nil end
    rest = U.Trim(rest:sub(2))
    for index, eventType in ipairs(S.Types) do
        if rest == U.LowerUtf8(eventType.name) then
            return index
        end
    end
    return nil
end

-- Anchor persistence ---------------------------------------------------------

local function LoadAnchor()
    local cfg = GetGlobalConfig()
    local saved = cfg.anchor
    if type(saved) ~= "table" then
        state.anchor = nil
        return
    end
    local day = tonumber(saved.day)
    local eventType = tonumber(saved.type)
    if not day or not eventType or eventType < 1 or eventType > #S.Types then
        state.anchor = nil
        return
    end
    state.anchor = { day = math.floor(day), type = math.floor(eventType) }
end

local function SaveAnchor()
    if not state.anchor then return end
    local cfg = GetGlobalConfig()
    cfg.anchor = { day = state.anchor.day, type = state.anchor.type }
    SaveGlobalConfig(cfg)
end

-- Per-character weekly progress and turned-in quests ------------------------

local function LoadAvatarState()
    local cfg = GetAvatarConfig()
    state.weekly.loaded = true
    state.weekly.week = tonumber(cfg.weeklyWeek)
    state.weekly.best = Clamp(tonumber(cfg.weeklyBest) or 0, 0, WEEKLY_TARGET)
    state.weekly.present = false
    state.weekly.taken = false
    state.weekly.ready = false
    state.weekly.turnedInWeek = tonumber(cfg.weeklyTurnedInWeek)
    state.weekly.current = nil
    state.dailyDone = {
        day = tonumber(cfg.dailyDoneDay),
        type = tonumber(cfg.dailyDoneType),
    }
    state.needsTrackingMigration = tonumber(cfg.trackingVersion) == nil
end

local function SaveAvatarState()
    local cfg = GetAvatarConfig()
    cfg.trackingVersion = TRACKING_VERSION
    cfg.weeklyWeek = state.weekly.week
    cfg.weeklyBest = state.weekly.best
    cfg.weeklyTurnedInWeek = state.weekly.turnedInWeek
    cfg.dailyDoneDay = state.dailyDone.day
    cfg.dailyDoneType = state.dailyDone.type
    SaveAvatarConfig(cfg)
end

local function EnsureWeeklyWeek(weekIndex)
    if not state.weekly.loaded then return false end
    if weekIndex == nil then return false end
    if state.weekly.week == weekIndex then return false end

    state.weekly.week = weekIndex
    state.weekly.best = 0
    state.weekly.present = false
    state.weekly.taken = false
    state.weekly.ready = false
    state.weekly.turnedInWeek = nil
    state.weekly.current = nil
    state.lastWeeklyDiag = nil
    SaveAvatarState()
    return true
end

-- Time and schedule ----------------------------------------------------------

local function UpdateTime(fallbackMs)
    local now = S.NowServerMs(fallbackMs)
    state.nowMs = now
    if now <= 0 then
        return false, false
    end

    local dayIndex = S.GetDayIndex(now)
    local weekIndex = S.GetWeekIndex(now)
    local dayChanged = state.dayIndex ~= nil and dayIndex ~= state.dayIndex
    local weekChanged = state.weekIndex ~= nil and weekIndex ~= state.weekIndex
    state.dayIndex = dayIndex
    state.weekIndex = weekIndex
    return dayChanged, weekChanged
end

local function UpdateSchedule()
    if state.anchor and state.dayIndex and state.nowMs > 0 then
        state.todayTypeIndex = S.GetTypeIndex(state.anchor, state.dayIndex)
        state.schedule = S.Evaluate(state.nowMs, state.todayTypeIndex)
    else
        state.todayTypeIndex = nil
        state.schedule = nil
    end
end

-- Currency -------------------------------------------------------------------

local function GetCurrencyInfo(currencyId)
    if currencyId == nil then return nil end
    local info = U.Try(function() return currencyId:GetInfo() end)
    if not info then
        info = U.Try(function() return avatar.GetCurrencyInfo(currencyId) end)
    end
    return info
end

local function GetCurrencyValue(currencyId)
    local values = U.Try(function() return avatar.GetCurrencyValue(currencyId) end)
    if type(values) == "table" and values.value ~= nil then
        return tonumber(values.value)
    end
    local info = GetCurrencyInfo(currencyId)
    if info and info.value ~= nil then
        return tonumber(info.value)
    end
    return nil
end

local function CurrencyNameMatches(currencyId)
    local info = GetCurrencyInfo(currencyId)
    if not info or not info.name then return false end
    return NormalizeName(info.name) == CURRENCY_NAME
end

local function RefreshCurrency()
    if not state.ready or not HasAvatar() then return end
    local cur = state.currency

    if cur.id ~= nil and GetCurrencyInfo(cur.id) == nil then
        cur.id = nil
        cur.found = false
    end

    if cur.id == nil then
        local categories = U.Try(function() return avatar.GetCurrencyCategories() end)
        if type(categories) == "table" then
            for _, categoryId in pairs(categories) do
                local ids = U.Try(function() return avatar.GetCategoryCurrencies(categoryId) end)
                if type(ids) == "table" then
                    for _, currencyId in pairs(ids) do
                        if CurrencyNameMatches(currencyId) then
                            cur.id = currencyId
                            break
                        end
                    end
                end
                if cur.id ~= nil then break end
            end
        end
    end

    if cur.id ~= nil then
        local info = GetCurrencyInfo(cur.id)
        if info then
            cur.found = true
            cur.value = GetCurrencyValue(cur.id)
            if cur.value == nil and info.value ~= nil then
                cur.value = tonumber(info.value)
            end
            cur.icon = info.image
            if type(info.sysName) == "string" then
                cur.sysName = info.sysName
            end
            cur.retryAt = 0
            if not state.currencyDiagLogged then
                state.currencyDiagLogged = true
                U.Log("currency resolved: sysName=" .. tostring(cur.sysName)
                    .. " name=" .. ValueToUtf8(info.name))
            end
            return
        end
    end

    cur.id = nil
    cur.found = false
    cur.value = nil
    cur.icon = nil
    cur.retryAt = state.nowMs + CURRENCY_RETRY_MS
end

-- Quests ---------------------------------------------------------------------

local function ReadWeeklyQuest(questId)
    local progress = U.Try(function() return avatar.GetQuestProgress(questId) end)
    if not progress then
        return { count = nil, ready = false, turnedIn = false, diag = "no-progress" }
    end

    local questState = progress.state
    local readyState = QUEST_READY_TO_RETURN ~= nil and questState == QUEST_READY_TO_RETURN
    local turnedInState = QUEST_COMPLETED ~= nil and questState == QUEST_COMPLETED

    local exactBest = nil
    local fallbackBest = nil
    local parts = {}

    for _, objectiveRef in pairs(progress.objectives or {}) do
        local objectiveId = objectiveRef
        if type(objectiveRef) == "table" and objectiveRef.id ~= nil then
            objectiveId = objectiveRef.id
        end
        local objective = U.Try(function() return avatar.GetQuestObjectiveInfo(objectiveId) end)
        if not objective and type(objectiveRef) == "table" then
            objective = objectiveRef
        end
        if objective then
            local current = tonumber(objective.progress) or 0
            local required = tonumber(objective.required) or 0
            parts[#parts + 1] = tostring(current) .. "/" .. tostring(required)
                .. (objective.isInternal and "i" or "")
            if required > 0 then
                if required == WEEKLY_TARGET then
                    local value = Clamp(current, 0, WEEKLY_TARGET)
                    if exactBest == nil or value > exactBest then
                        exactBest = value
                    end
                else
                    local scaled = Clamp(math.floor(current * WEEKLY_TARGET / required + 0.5), 0, WEEKLY_TARGET)
                    if fallbackBest == nil or scaled > fallbackBest then
                        fallbackBest = scaled
                    end
                end
            end
        end
    end

    local count = exactBest or fallbackBest
    if readyState or turnedInState then
        count = WEEKLY_TARGET
    end

    return {
        count = count,
        ready = readyState or (count ~= nil and count >= WEEKLY_TARGET and not turnedInState),
        turnedIn = turnedInState,
        diag = "state=" .. tostring(questState)
            .. " count=" .. tostring(count)
            .. " objectives=[" .. table.concat(parts, ",") .. "]",
    }
end

local NotifyUI

local function ScheduleQuestRefresh(delayMs)
    if not state.ready then return end
    if state.questToken ~= nil then return end

    local token = {}
    local function Run()
        if state.questToken ~= token then return end
        state.questToken = nil
        M.RefreshQuests()
    end

    state.questToken = token

    if not (common and common.DelayedCall) then
        Run()
        return
    end

    local ok = pcall(common.DelayedCall, delayMs or QUEST_REFRESH_DELAY_MS, Run)
    if not ok then
        if state.questToken == token then state.questToken = nil end
        M.RefreshQuests()
    end
end

function M.RefreshQuests()
    if not state.ready or not HasAvatar() then return end
    state.questToken = nil

    local _, weekChanged = UpdateTime()
    if EnsureWeeklyWeek(state.weekIndex) or weekChanged then
        state.lastWeeklyDiag = nil
    end

    local book = U.Try(function() return avatar.GetQuestBook() end)
    if type(book) ~= "table" then book = {} end

    local dailyFound = {}
    local dailyMeta = {}
    local dailyIds = {}
    local weeklyId = nil
    local weeklyList = {}
    local diagParts = {}

    for _, questId in pairs(book) do
        local info = U.Try(function() return avatar.GetQuestInfo(questId) end)
        if info then
            local normalized = NormalizeName(info.name)
            local dailyType = GetDailyTypeIndex(normalized)
            if dailyType ~= nil then
                dailyFound[dailyType] = true
                dailyIds[dailyType] = questId
                dailyMeta[dailyType] = {
                    questId = questId,
                    sysName = info.sysName,
                    name = ValueToUtf8(info.name),
                }
                diagParts[#diagParts + 1] = "D" .. tostring(dailyType) .. ":" .. tostring(info.sysName)
            end
            if normalized == WEEKLY_NAME then
                weeklyList[#weeklyList + 1] = { questId = questId, info = info }
                if weeklyId == nil then weeklyId = questId end
                diagParts[#diagParts + 1] = "W:" .. tostring(info.sysName)
            end
        end
    end

    -- The first accepted "Указ Иркаллы" fixes the rotation anchor.
    if state.anchor == nil then
        local chosenType = nil
        local chosenMeta = nil
        for index = 1, #S.Types do
            if dailyFound[index] then
                local meta = dailyMeta[index]
                if state.lastQuestId ~= nil and meta and U.IdEquals(meta.questId, state.lastQuestId) then
                    chosenType = index
                    chosenMeta = meta
                    break
                end
                if chosenType == nil then
                    chosenType = index
                    chosenMeta = meta
                end
            end
        end

        if chosenType ~= nil and state.dayIndex ~= nil then
            state.anchor = { day = state.dayIndex, type = chosenType }
            SaveAnchor()
            U.Log("anchor set: day=" .. tostring(state.dayIndex)
                .. " event=" .. S.Types[chosenType].name
                .. " sysName=" .. tostring(chosenMeta and chosenMeta.sysName))
        end
    end

    state.lastQuestId = nil
    state.dailyFound = dailyFound
    state.dailyMeta = dailyMeta
    state.dailyIds = dailyIds
    state.weeklyId = weeklyId

    local diagKey = table.concat(diagParts, ",")
    if diagKey ~= state.lastDiagKey then
        state.lastDiagKey = diagKey
        U.Log("quests matched: " .. diagKey)
    end

    local weeklyPresent = #weeklyList > 0
    local weeklyCount = nil
    local weeklyReady = false
    local weeklyTurnedIn = false
    local weeklyDiagParts = {}

    for _, weekly in ipairs(weeklyList) do
        local result = ReadWeeklyQuest(weekly.questId)
        if result.ready then weeklyReady = true end
        if result.turnedIn then weeklyTurnedIn = true end
        if result.count ~= nil and (weeklyCount == nil or result.count > weeklyCount) then
            weeklyCount = result.count
        end
        weeklyDiagParts[#weeklyDiagParts + 1] = tostring(weekly.info.sysName) .. ":" .. result.diag
    end

    local previousBest = state.weekly.best or 0
    local previousTurnedInWeek = state.weekly.turnedInWeek
    local best = previousBest
    if weeklyPresent and weeklyCount ~= nil then
        best = math.max(best, weeklyCount)
    end
    if weeklyReady or weeklyTurnedIn then
        best = WEEKLY_TARGET
    end
    best = Clamp(best, 0, WEEKLY_TARGET)

    state.weekly.best = best
    state.weekly.present = weeklyPresent
    state.weekly.taken = weeklyPresent
    state.weekly.ready = weeklyPresent and (weeklyReady or best >= WEEKLY_TARGET)
    state.weekly.current = weeklyCount
    if weeklyTurnedIn then
        state.weekly.turnedInWeek = state.weekIndex
    end

    local needsSave = best ~= previousBest or state.weekly.turnedInWeek ~= previousTurnedInWeek

    -- One-time migration from builds without turned-in tracking. If the anchor
    -- was set today and the daily is already gone, it must have been handed in
    -- while the old build was running. The same applies to a finished weekly.
    if state.needsTrackingMigration then
        state.needsTrackingMigration = false
        local todayType = nil
        if state.anchor ~= nil and state.dayIndex ~= nil then
            todayType = S.GetTypeIndex(state.anchor, state.dayIndex)
        end
        if state.anchor ~= nil and state.anchor.day == state.dayIndex
            and todayType ~= nil
            and dailyFound[todayType] ~= true then
            state.dailyDone = { day = state.dayIndex, type = todayType }
            U.Log("migration: daily marked turned in for anchor day")
        end
        if not weeklyPresent and state.weekIndex ~= nil
            and (state.weekly.best or 0) >= WEEKLY_TARGET then
            state.weekly.turnedInWeek = state.weekIndex
            U.Log("migration: weekly marked turned in")
        end
        needsSave = true
    end

    if needsSave then
        SaveAvatarState()
    end

    local weeklyDiag = tostring(weeklyPresent) .. "|" .. tostring(weeklyReady)
        .. "|" .. tostring(weeklyTurnedIn) .. "|" .. tostring(best)
        .. "|" .. table.concat(weeklyDiagParts, ";")
    if weeklyDiag ~= state.lastWeeklyDiag then
        state.lastWeeklyDiag = weeklyDiag
        U.Log("weekly: present=" .. tostring(weeklyPresent)
            .. " ready=" .. tostring(weeklyReady)
            .. " turnedIn=" .. tostring(weeklyTurnedIn)
            .. " best=" .. tostring(best)
            .. " " .. table.concat(weeklyDiagParts, ";"))
    end

    UpdateSchedule()
    NotifyUI()
end

-- Lifecycle ------------------------------------------------------------------

function M.Init()
    LoadAnchor()
end

function M.OnAvatarCreated()
    state.ready = true
    state.questToken = nil
    state.lastQuestId = nil
    state.lastDiagKey = nil
    state.lastWeeklyDiag = nil
    state.dailyFound = {}
    state.dailyMeta = {}
    state.dailyIds = {}
    state.dailyDone = { day = nil, type = nil }
    state.weeklyId = nil
    state.todayTypeIndex = nil
    state.schedule = nil
    state.currency = {
        id = nil,
        value = nil,
        icon = nil,
        sysName = nil,
        found = false,
        retryAt = 0,
    }
    state.currencyDiagLogged = false
    state.weekly = {
        loaded = false,
        week = nil,
        best = 0,
        present = false,
        taken = false,
        ready = false,
        turnedInWeek = nil,
        current = nil,
    }

    local now = S.NowServerMs()
    state.nowMs = now
    if now > 0 then
        state.dayIndex = S.GetDayIndex(now)
        state.weekIndex = S.GetWeekIndex(now)
    else
        state.dayIndex = nil
        state.weekIndex = nil
    end

    LoadAvatarState()
    EnsureWeeklyWeek(state.weekIndex)
    RefreshCurrency()
    M.RefreshQuests()
    UpdateSchedule()
end

function M.OnSecond(params)
    local fallbackMs = type(params) == "table" and params.timeMs or nil
    local dayChanged, weekChanged = UpdateTime(fallbackMs)

    if weekChanged then
        EnsureWeeklyWeek(state.weekIndex)
    end
    if dayChanged then
        -- Do not keep yesterday's daily highlight while the delayed scan runs.
        state.dailyFound = {}
    end
    UpdateSchedule()

    if state.ready then
        if weekChanged or dayChanged then
            ScheduleQuestRefresh(QUEST_REFRESH_DELAY_MS)
        end

        local cur = state.currency
        if not cur.found and state.nowMs >= (cur.retryAt or 0) then
            RefreshCurrency()
        end
    end
end

function M.OnQuestEvent(params)
    if type(params) == "table" and params.questId ~= nil then
        state.lastQuestId = params.questId
    end
    ScheduleQuestRefresh(QUEST_REFRESH_DELAY_MS)
end

-- EVENT_QUEST_COMPLETED fires when a quest is handed in (сдан), not when its
-- objectives are merely finished. That is exactly the "СДЕЛАНО" state.
function M.OnQuestCompleted(params)
    if not state.ready or not HasAvatar() then return end
    local questId = type(params) == "table" and params.questId or nil
    if questId == nil then return end

    UpdateTime()
    EnsureWeeklyWeek(state.weekIndex)

    local dailyType = nil
    for index = 1, #S.Types do
        local knownId = state.dailyIds[index]
        if knownId ~= nil and U.IdEquals(knownId, questId) then
            dailyType = index
            break
        end
    end

    local isWeekly = state.weeklyId ~= nil and U.IdEquals(state.weeklyId, questId)
    if dailyType == nil and not isWeekly then
        local info = U.Try(function() return avatar.GetQuestInfo(questId) end)
        if info then
            local normalized = NormalizeName(info.name)
            dailyType = GetDailyTypeIndex(normalized)
            if normalized == WEEKLY_NAME then
                isWeekly = true
            end
        end
    end

    local saved = false
    if isWeekly and state.weekIndex ~= nil then
        state.weekly.turnedInWeek = state.weekIndex
        state.weekly.best = WEEKLY_TARGET
        state.weekly.ready = false
        saved = true
        U.Log("weekly turned in: week=" .. tostring(state.weekIndex))
    end

    if dailyType ~= nil and state.dayIndex ~= nil then
        if state.anchor == nil then
            state.anchor = { day = state.dayIndex, type = dailyType }
            SaveAnchor()
            U.Log("anchor set from completed daily: day=" .. tostring(state.dayIndex)
                .. " event=" .. S.Types[dailyType].name)
        end
        state.dailyDone = { day = state.dayIndex, type = dailyType }
        saved = true
        U.Log("daily turned in: day=" .. tostring(state.dayIndex)
            .. " event=" .. S.Types[dailyType].name)
    end

    if saved then
        SaveAvatarState()
    end

    -- Show the turned-in row immediately, then reconcile with the quest book.
    UpdateSchedule()
    NotifyUI()
    ScheduleQuestRefresh(QUEST_REFRESH_DELAY_MS)
end

function M.OnCurrencyEvent(params)
    local cur = state.currency
    local eventId = type(params) == "table" and params.id or nil

    if eventId ~= nil then
        if cur.id ~= nil and U.IdEquals(cur.id, eventId) then
            if type(params.sysName) == "string" then cur.sysName = params.sysName end
            RefreshCurrency()
        elseif cur.id == nil and CurrencyNameMatches(eventId) then
            cur.id = eventId
            if type(params.sysName) == "string" then cur.sysName = params.sysName end
            RefreshCurrency()
        end
    elseif not cur.found then
        RefreshCurrency()
    end

    if cur.found and not state.currencyDiagLogged then
        state.currencyDiagLogged = true
        U.Log("currency resolved via event: sysName=" .. tostring(cur.sysName))
    end

    NotifyUI()
end

function M.GetView()
    UpdateSchedule()

    local eventType = state.todayTypeIndex and S.Types[state.todayTypeIndex] or nil
    local schedule = state.schedule
    local dailyFound = state.anchor ~= nil and state.todayTypeIndex ~= nil
        and state.dailyFound[state.todayTypeIndex] == true
    local dailyDone = state.anchor ~= nil and state.todayTypeIndex ~= nil
        and state.dayIndex ~= nil
        and state.dailyDone.day == state.dayIndex
        and state.dailyDone.type == state.todayTypeIndex
    local cur = state.currency
    local weekly = state.weekly
    local weeklyDone = state.weekIndex ~= nil and weekly.turnedInWeek == state.weekIndex

    return {
        hasAnchor = state.anchor ~= nil,
        eventName = eventType and eventType.name or nil,
        nextStartMs = schedule and schedule.nextStartMs or nil,
        nextStartClock = schedule and schedule.nextStartClock or nil,
        reminderMode = schedule and schedule.reminderMode or nil,
        reminderMs = schedule and schedule.reminderMs or nil,

        dailyKnown = state.anchor ~= nil and eventType ~= nil,
        dailyTaken = dailyFound,
        dailyDone = dailyDone == true,

        weeklyTaken = weekly.taken == true,
        weeklyReady = weekly.ready == true,
        weeklyDone = weeklyDone == true,
        weeklyBest = Clamp(weekly.best or 0, 0, WEEKLY_TARGET),

        currencyFound = cur.found == true,
        currencyValue = cur.value,
        currencyIcon = cur.icon,
    }
end

NotifyUI = function()
    local ok, ui = pcall(function() return IF.UI end)
    if ok and ui and ui.Refresh then
        pcall(ui.Refresh)
    end
end
