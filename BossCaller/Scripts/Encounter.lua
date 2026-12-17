-- BossCaller: event-driven Brichka encounter tracker.

local Core = BooAddonsCore
local Common = BCCommon
local Locale = BCLocale
local Data = BCData
local Settings = BCSettings
local Sound = BCSound
local FightPanel = BCFightPanel
local Encounter = {}

local BRICHKA_ID = "sadrok_brichka"

local state = {
    active = false,
    profileActive = false,
    selectedBossId = nil,
    units = {},
    countedMobs = {},
    addlater = {},
    steps = {},
    casts = {},
    timers = {},
    phase70 = false,
    phase40 = false,
    phase30 = false,
    phase75 = false,
    bossHpPercent = nil,
    profileInitDone = false,
}

local function Try(fn)
    if type(fn) ~= "function" then return nil end
    local ok, result = pcall(fn)
    if ok then return result end
    return nil
end

local function NowMs()
    local value = Try(function() return mission.GetPlayTimeMs() end)
    if type(value) == "number" then return value end
    return nil
end

local function ToText(value)
    if value == nil then return "" end
    if type(value) == "string" then return value end
    local ok, result = pcall(Core.FromWide, value)
    if ok and type(result) == "string" then return result end
    return ""
end

local function NormalizeText(value)
    local text = Core.Trim(value or "")
    text = text:gsub("ё", "е"):gsub("Ё", "Е")
    return text
end

local function ClassifyName(name)
    local n = NormalizeText(name)
    if n == "" then return "unknown" end
    if n:find("Призрак рубаки", 1, true) then return "rukaki" end
    if n:find("Призрак чаропл", 1, true) then return "charoplety" end
    if n:find("Призрак громилы", 1, true) then return "gromily" end
    if n:find("Призрак диверсанта", 1, true) then return "saboteur" end
    if n:find("Триумфальная колонна", 1, true) then return "column" end
    if n:find("кристалл", 1, true) or n:find("Кристалл", 1, true) then return "crystals" end
    if n:find("бричк", 1, true) or n:find("Бричк", 1, true) then return "boss" end
    return nil
end

local NAMED_CATS = {
    rukaki = true,
    charoplety = true,
    gromily = true,
    saboteur = true,
    crystals = true,
    column = true,
    boss = true,
}

local function GetCat(meta)
    if not meta then return "unknown" end
    if meta.baseCat and meta.baseCat ~= "unknown" then return meta.baseCat end
    if meta.enemy and meta.isMob then return "mob" end
    return "unknown"
end

local function IsMechanicEnabled(mechanicId)
    return Settings.IsNotificationEnabled(BRICHKA_ID, mechanicId)
end

local function GetMechanic(mechanicId)
    local mechanics = Data.GetMechanics(BRICHKA_ID)
    if not mechanics then return nil end
    for _, mechanic in ipairs(mechanics) do
        if mechanic.id == mechanicId then return mechanic end
    end
    return nil
end

local function PlayMechanicSound(mechanicId)
    local mechanic = GetMechanic(mechanicId)
    if mechanic and mechanic.sound then
        Sound.Play(mechanic.sound)
    end
end

local function CancelToken(token)
    if token and not token.cancelled then
        token.cancelled = true
        if token.ref ~= nil then
            pcall(common.CancelDelayedCall, token.ref)
        end
    end
end

local function Schedule(delayMs, fn)
    local token = { cancelled = false }
    local delay = math.floor((tonumber(delayMs) or 0) + 0.5)
    if delay < 1 then delay = 1 end
    local function Wrapped()
        if token.cancelled then return end
        token.cancelled = true
        local ok, err = pcall(fn)
        if not ok then
            Common.LogError("timer callback failed: " .. tostring(err))
        end
    end
    local ok, ref = pcall(common.DelayedCall, delay, Wrapped)
    if ok and ref ~= nil then
        token.ref = ref
    end
    return token
end

local function CancelCast(mechanicId)
    local cast = state.casts and state.casts[mechanicId]
    if not cast then return end
    CancelToken(cast.midToken)
    CancelToken(cast.endToken)
    state.casts[mechanicId] = nil
end

local function CancelAllTimers()
    for pid, cast in pairs(state.casts or {}) do
        CancelToken(cast.midToken)
        CancelToken(cast.endToken)
        state.casts[pid] = nil
    end
    for _, token in pairs(state.timers or {}) do
        CancelToken(token)
    end
    state.timers = {}
end

local function RefreshSteps()
    if not state.profileActive then
        FightPanel.SetMechanics({})
        return
    end
    local result = {}
    local mechanics = Data.GetMechanics(BRICHKA_ID) or {}
    for _, mechanic in ipairs(mechanics) do
        if state.steps[mechanic.id] then
            result[#result + 1] = {
                id = mechanic.id,
                key = mechanic.titleKey,
                text = Locale.Get(mechanic.titleKey),
            }
        end
    end
    FightPanel.SetMechanics(result)
end

local function RemoveStep(mechanicId)
    if state.steps[mechanicId] then
        state.steps[mechanicId] = nil
        Common.LogInfo("step off: " .. tostring(mechanicId))
        RefreshSteps()
    end
end

local function ActivateStep(mechanicId, opts)
    if not state.profileActive then return end
    opts = opts or {}
    if not IsMechanicEnabled(mechanicId) then
        RemoveStep(mechanicId)
        return
    end
    local existed = state.steps[mechanicId] ~= nil
    if not existed then
        state.steps[mechanicId] = { id = mechanicId }
        if mechanicId ~= "start" then
            state.steps.start = nil
        end
        Common.LogInfo("step on: " .. tostring(mechanicId))
        if not opts.silent then
            PlayMechanicSound(mechanicId)
        end
        RefreshSteps()
    elseif opts.repeatSound and not opts.silent then
        PlayMechanicSound(mechanicId)
    end
end

local function CountCat(cat)
    local count = 0
    for id, meta in pairs(state.units) do
        if GetCat(meta) == cat then
            if cat ~= "mob" or state.countedMobs[id] then
                count = count + 1
            end
        end
    end
    return count
end

local function HasProfileUnits()
    for _, meta in pairs(state.units) do
        if NAMED_CATS[GetCat(meta)] then
            return true
        end
    end
    return false
end

local function UpdateUnitHealth(unitId)
    local meta = state.units[unitId]
    if not meta then return end
    local cat = GetCat(meta)
    if cat ~= "boss" and cat ~= "column" then return end
    local ok, info = pcall(object.GetHealthInfo, unitId)
    if not ok or type(info) ~= "table" then return end
    local percent = tonumber(info.valuePercents)
    if not percent then
        local value = tonumber(info.value)
        local limit = tonumber(info.limit)
        if value and limit and limit > 0 then
            percent = value / limit * 100
        end
    end
    if not percent then return end

    state.bossHpPercent = percent
    if state.profileActive then
        FightPanel.SetBossHpPercent(percent)
    end

    if cat == "boss" then
        if percent <= 70 and not state.phase70 then
            state.phase70 = true
            ActivateStep("column70")
        end
        if percent <= 40 and not state.phase40 then
            state.phase40 = true
            RemoveStep("column70")
        end
        if percent <= 30 and not state.phase30 then
            state.phase30 = true
            ActivateStep("column30")
        end
    elseif cat == "column" then
        if percent <= 75 and not state.phase75 then
            state.phase75 = true
            ActivateStep("crystals")
        end
    end
end

local TriggerSpawned

local function ActivateProfileIfNeeded(playInitialSound)
    if not state.active or state.profileActive then return end
    local should = state.selectedBossId == BRICHKA_ID or HasProfileUnits()
    if not should then return end
    state.profileActive = true
    state.profileInitDone = false
    FightPanel.SetBoss(BRICHKA_ID)
    if IsMechanicEnabled("start") then
        state.steps.start = { id = "start" }
    end
    RefreshSteps()

    local list = {}
    for id, meta in pairs(state.units) do
        list[#list + 1] = { id = id, meta = meta }
    end
    state.profileInitDone = true
    for _, entry in ipairs(list) do
        TriggerSpawned(entry.id, entry.meta, playInitialSound == true, true)
    end
    if state.bossHpPercent and state.bossHpPercent <= 100 then
        -- Re-evaluate HP thresholds if the boss was already tracked.
    end
    RefreshSteps()
end

local function HandleRemoved(unitId, meta)
    if not state.profileActive or not meta then return end
    local cat = GetCat(meta)
    if cat == "mob" and not state.countedMobs[unitId] then return end

    if cat == "rukaki" then
        local cast = state.casts.topot
        if cast and cast.casterId == unitId then
            CancelCast("topot")
            RemoveStep("topot")
        end
        if CountCat("rukaki") == 0 then
            RemoveStep("rukaki")
            RemoveStep("topot")
            CancelCast("topot")
        end
    elseif cat == "charoplety" then
        if CountCat("charoplety") == 0 then
            RemoveStep("charoplety")
            RemoveStep("ignition")
            CancelCast("ignition")
        end
    elseif cat == "gromily" then
        local cast = state.casts.smash
        if cast and cast.casterId == unitId then
            CancelCast("smash")
            RemoveStep("smash")
        end
        if CountCat("gromily") == 0 then
            RemoveStep("gromily")
            RemoveStep("smash")
            CancelCast("smash")
        end
    elseif cat == "saboteur" then
        if CountCat("saboteur") == 0 then
            RemoveStep("saboteur")
        end
    elseif cat == "crystals" then
        if CountCat("crystals") == 0 and CountCat("column") == 0 then
            RemoveStep("crystals")
        end
    elseif cat == "column" then
        if CountCat("crystals") == 0 then
            RemoveStep("crystals")
        end
    elseif cat == "mob" then
        state.countedMobs[unitId] = nil
        if CountCat("mob") == 0 then
            RemoveStep("mobs")
        end
    end
end

TriggerSpawned = function(unitId, meta, playSound, initial)
    if not state.profileActive or not meta then return end
    local cat = GetCat(meta)
    if cat == "mob" then
        if not state.countedMobs[unitId] then return end
    end
    local silent = not playSound
    if cat == "rukaki" then
        ActivateStep("rukaki", { silent = silent })
    elseif cat == "charoplety" then
        ActivateStep("charoplety", { silent = silent })
    elseif cat == "gromily" then
        ActivateStep("gromily", { silent = silent })
        RemoveStep("column70")
    elseif cat == "saboteur" then
        ActivateStep("saboteur", { silent = silent })
    elseif cat == "crystals" then
        ActivateStep("crystals", { silent = silent })
    elseif cat == "column" then
        ActivateStep("crystals", { silent = silent })
        RemoveStep("column30")
        UpdateUnitHealth(unitId)
    elseif cat == "boss" then
        UpdateUnitHealth(unitId)
    elseif cat == "mob" then
        ActivateStep("mobs", { silent = silent })
    end
end

local function AddUnit(unitId)
    if unitId == nil or state.units[unitId] then return state.units[unitId] end
    local name = Try(function() return object.GetName(unitId) end)
    local text = ToText(name)
    local dead = Try(function() return object.IsDead(unitId) end) == true
    local enemy = Try(function() return object.IsEnemy(unitId) end) == true
    local isMob = Try(function() return object.IsMob(unitId) end) == true
    local meta = {
        name = text,
        baseCat = ClassifyName(text) or "unknown",
        enemy = enemy,
        isMob = isMob,
        dead = dead,
    }
    state.units[unitId] = meta
    if dead then
        state.units[unitId] = nil
        return nil
    end
    return meta
end

local function RemoveUnit(unitId)
    local meta = state.units[unitId]
    if not meta then return end
    state.units[unitId] = nil
    state.countedMobs[unitId] = nil
    if state.addlater[unitId] then
        state.addlater[unitId] = nil
        if next(state.addlater) == nil then
            RemoveStep("addlater")
        end
    end
    HandleRemoved(unitId, meta)
end

local function OnUnitSpawned(unitId, meta)
    if not state.active then
        return
    end
    local cat = GetCat(meta)
    if cat == "mob" then
        state.countedMobs[unitId] = true
    end
    if not state.profileActive then
        ActivateProfileIfNeeded(false)
        if state.profileActive then
            return
        end
        return
    end
    TriggerSpawned(unitId, meta, true, false)
end

local function OnUnitsChanged(params)
    if type(params) ~= "table" then return end
    if type(params.spawned) == "table" then
        for _, unitId in ipairs(params.spawned) do
            if not state.units[unitId] then
                local meta = AddUnit(unitId)
                if meta then
                    OnUnitSpawned(unitId, meta)
                end
            end
        end
    end
    if type(params.despawned) == "table" then
        for _, unitId in ipairs(params.despawned) do
            RemoveUnit(unitId)
        end
    end
end

local function OnUnitDeadChanged(params)
    if type(params) ~= "table" then return end
    local unitId = params.unitId
    if unitId == nil then return end
    local meta = state.units[unitId]
    if not meta then
        if not (Try(function() return object.IsDead(unitId) end) == true) then
            local newMeta = AddUnit(unitId)
            if newMeta then OnUnitSpawned(unitId, newMeta) end
        end
        return
    end
    local dead = Try(function() return object.IsDead(unitId) end)
    if dead == true then
        RemoveUnit(unitId)
    end
end

local function IsAddlaterValue(value)
    local text = ToText(value)
    if text == "" then return false end
    local lower = string.lower(text)
    return lower:find("addlater", 1, true) ~= nil
end

local function OnBuffAdded(params)
    if type(params) ~= "table" then return end
    if not (IsAddlaterValue(params.buffName) or IsAddlaterValue(params.sysName)) then
        return
    end
    local id = params.objectId
    if id == nil then return end
    state.addlater[id] = true
    if state.active then
        ActivateProfileIfNeeded(false)
        if state.profileActive then
            ActivateStep("addlater")
        end
    end
end

local function OnBuffRemoved(params)
    if type(params) ~= "table" then return end
    if not (IsAddlaterValue(params.buffName) or IsAddlaterValue(params.sysName)) then
        return
    end
    local id = params.objectId
    if id ~= nil then
        state.addlater[id] = nil
    end
    if next(state.addlater) == nil then
        RemoveStep("addlater")
    end
end

local function OnObjectHealthChanged(params)
    if type(params) ~= "table" then return end
    local id = params.id
    if id == nil then return end
    if state.units[id] then
        UpdateUnitHealth(id)
    end
end

local function IsActionNamed(actionName, expected)
    local normalized = NormalizeText(actionName)
    return normalized == expected or normalized:find(expected, 1, true) ~= nil
end

local function OnMobActionStart(params)
    if type(params) ~= "table" or not state.active then return end
    local casterId = params.id
    if casterId == nil then return end
    local meta = state.units[casterId]
    if not meta then
        meta = AddUnit(casterId)
        if meta then
            OnUnitSpawned(casterId, meta)
        end
    end
    if not meta then return end
    if not state.profileActive then
        ActivateProfileIfNeeded(false)
        if not state.profileActive then return end
    end

    local cat = GetCat(meta)
    local actionName = ToText(params.name)
    local duration = tonumber(params.duration) or 0
    local progress = tonumber(params.progress) or 0
    local remaining = duration - progress
    if remaining < 0 then remaining = 0 end
    local now = NowMs()
    local endAt = now and (now + remaining) or nil

    if cat == "rukaki" and IsActionNamed(actionName, "Сокрушительный топот") then
        local cast = state.casts.topot
        if cast and cast.casterId == casterId and cast.endAt and endAt
            and math.abs(cast.endAt - endAt) < 300 then
            return
        end
        if cast then
            CancelToken(cast.midToken)
            CancelToken(cast.endToken)
        end
        cast = { casterId = casterId, endAt = endAt }
        state.casts.topot = cast
        ActivateStep("topot", { silent = true })
        local midDelay = duration / 2 - progress
        if midDelay < 0 then midDelay = 0 end
        cast.midToken = Schedule(midDelay, function()
            if state.casts.topot ~= cast or not state.active then return end
            if state.steps.topot and IsMechanicEnabled("topot") then
                PlayMechanicSound("topot")
            end
        end)
        cast.endToken = Schedule(remaining + 250, function()
            if state.casts.topot ~= cast then return end
            state.casts.topot = nil
            RemoveStep("topot")
        end)
    elseif cat == "gromily" and IsActionNamed(actionName, "Размашистый удар") then
        local cast = state.casts.smash
        if cast and cast.casterId == casterId and cast.endAt and endAt
            and math.abs(cast.endAt - endAt) < 300 then
            return
        end
        if cast then
            CancelToken(cast.endToken)
        end
        cast = { casterId = casterId, endAt = endAt }
        state.casts.smash = cast
        ActivateStep("smash", { repeatSound = true })
        cast.endToken = Schedule(remaining + 250, function()
            if state.casts.smash ~= cast then return end
            state.casts.smash = nil
            RemoveStep("smash")
        end)
    elseif cat == "charoplety" and IsActionNamed(actionName, "Воспламенение") then
        local cast = state.casts.ignition
        if cast and cast.casterId == casterId and cast.endAt and endAt
            and math.abs(cast.endAt - endAt) < 300 then
            return
        end
        if cast then
            CancelToken(cast.endToken)
        end
        cast = { casterId = casterId, endAt = endAt }
        state.casts.ignition = cast
        ActivateStep("ignition", { repeatSound = true })
        cast.endToken = Schedule(remaining + 4000, function()
            if state.casts.ignition ~= cast then return end
            state.casts.ignition = nil
            RemoveStep("ignition")
        end)
    end
end

local function OnMobActionFinish(params)
    if type(params) ~= "table" or not state.active then return end
    local casterId = params.id
    if casterId == nil then return end
    local meta = state.units[casterId]
    if not meta then return end
    local cat = GetCat(meta)

    if cat == "rukaki" and state.casts.topot and state.casts.topot.casterId == casterId then
        CancelCast("topot")
        RemoveStep("topot")
    elseif cat == "gromily" and state.casts.smash and state.casts.smash.casterId == casterId then
        CancelCast("smash")
        RemoveStep("smash")
    end
end

function Encounter.StartFight()
    CancelAllTimers()
    state.active = true
    state.profileActive = false
    state.profileInitDone = false
    state.steps = {}
    state.addlater = {}
    state.phase70 = false
    state.phase40 = false
    state.phase30 = false
    state.phase75 = false
    state.bossHpPercent = nil
    state.countedMobs = {}
    for _, meta in pairs(state.units) do
        meta.dead = false
    end

    local avatarId = Try(function() return avatar.GetId() end)
    if avatarId then
        pcall(function()
            local buffs = object.GetBuffsInfo(avatarId, true, false)
            if type(buffs) == "table" then
                for _, info in pairs(buffs) do
                    if type(info) == "table" and IsAddlaterValue(info.name) then
                        state.addlater[avatarId] = true
                    end
                end
            end
        end)
    end

    ActivateProfileIfNeeded(false)
    if state.profileActive and next(state.addlater) ~= nil then
        ActivateStep("addlater")
    end
end

function Encounter.StopFight()
    CancelAllTimers()
    state.active = false
    state.profileActive = false
    state.profileInitDone = false
    state.steps = {}
    state.addlater = {}
    state.countedMobs = {}
    state.phase70 = false
    state.phase40 = false
    state.phase30 = false
    state.phase75 = false
    state.bossHpPercent = nil
    FightPanel.SetMechanics({})
    FightPanel.SetBossHpPercent(nil)
    FightPanel.SetBoss(state.selectedBossId)
end

function Encounter.SetSelectedBoss(bossId)
    state.selectedBossId = bossId
    if state.active then
        ActivateProfileIfNeeded(false)
    end
    if state.active and state.profileActive then
        FightPanel.SetBoss(BRICHKA_ID)
    elseif not state.active then
        FightPanel.SetBoss(bossId)
    end
end

function Encounter.OnSettingsChanged()
    if not state.profileActive then return end
    local changed = false
    for mechanicId in pairs(state.steps) do
        if not IsMechanicEnabled(mechanicId) then
            state.steps[mechanicId] = nil
            changed = true
        end
    end
    if changed then
        RefreshSteps()
    end
end

function Encounter.OnZoneChanged()
    CancelAllTimers()
    state.units = {}
    state.countedMobs = {}
    state.addlater = {}
    if state.active then
        state.profileActive = false
        state.steps = {}
        FightPanel.SetMechanics({})
    end
end

function Encounter.IsActive()
    return state.active == true
end

function Encounter.IsProfileActive()
    return state.profileActive == true
end

local function Wrap(name, handler)
    return function(params)
        local ok, err = pcall(handler, params)
        if not ok then
            Common.LogError(name .. ": " .. tostring(err))
        end
    end
end

function Encounter.Init()
    pcall(common.RegisterEventHandler, Wrap("EVENT_UNITS_CHANGED", OnUnitsChanged), "EVENT_UNITS_CHANGED")
    pcall(common.RegisterEventHandler, Wrap("EVENT_UNIT_DEAD_CHANGED", OnUnitDeadChanged), "EVENT_UNIT_DEAD_CHANGED")
    pcall(common.RegisterEventHandler, Wrap("EVENT_MOB_ACTION_PROGRESS_START", OnMobActionStart), "EVENT_MOB_ACTION_PROGRESS_START")
    pcall(common.RegisterEventHandler, Wrap("EVENT_MOB_ACTION_PROGRESS_FINISH", OnMobActionFinish), "EVENT_MOB_ACTION_PROGRESS_FINISH")
    pcall(common.RegisterEventHandler, Wrap("EVENT_OBJECT_BUFF_ADDED", OnBuffAdded), "EVENT_OBJECT_BUFF_ADDED")
    pcall(common.RegisterEventHandler, Wrap("EVENT_OBJECT_BUFF_REMOVED", OnBuffRemoved), "EVENT_OBJECT_BUFF_REMOVED")
    pcall(common.RegisterEventHandler, Wrap("EVENT_OBJECT_HEALTH_CHANGED", OnObjectHealthChanged), "EVENT_OBJECT_HEALTH_CHANGED")
end

Global("BCEncounter", Encounter)
