-- FarmTracker: current farm session and overall statistics.

local FT = FarmTracker
local U = FT.Util

local T = {}
FT.Tracker = T

local TARGET_NAME = "Жетоны Героя"
local CURRENCY_KEYWORD_1 = "жетон"
local CURRENCY_KEYWORD_2 = "геро"
local CURRENCY_KEYWORD_EN_1 = "hero"
local CURRENCY_KEYWORD_EN_2 = "token"

local RARE_DROP_NAME = "Древний потускневший ларец"
local RARE_DROP_LOWER = U.LowerUtf8(RARE_DROP_NAME)

local SESSION_TIMEOUT_MS = 2 * 60 * 1000
local KILL_UNIT = 26
local MATCH_WINDOW_MS = 3000
local NOTIFY_DEDUP_MS = 300
local RARE_DEDUP_MS = 2000
local RARE_BAG_MATCH_MS = 60000
local CURRENCY_DEDUP_MS = 100
local CONFIG_SECTION = "FarmTracker"
local SAVE_DELAY_MS = 800

local KILL_PATTERNS = {
    "вы убили",
    "вы повергли",
    "вы сразили",
    "вы уничтожили",
    "вы победили",
    "вы одолели",
    "вы одержали победу",
    "вами убит",
    "вами повержен",
    "вами уничтожен",
    "противник убит",
    "враг убит",
    "враг повержен",
    "монстр убит",
    "моб убит",
    "цель убита",
    "вы нанесли последний удар",
    "you killed",
    "you have killed",
    "you slew",
    "you have slain",
    "you defeated",
    "you have defeated",
    "you destroyed",
    "mob killed",
    "target killed",
    "enemy killed",
    "enemy slain",
}

local NON_KILL_PATTERNS = {
    "вы были убиты",
    "вы погибли",
    "вас убили",
    "вы умерли",
    "вы повержены",
    "you died",
    "you were killed",
    "you have been killed",
    "you are dead",
    "you are defeated",
    "you have been defeated",
    "you were defeated",
}

local RARE_NON_DROP_ACTIONS = {
    ["ENUM_TakeItemActionType_Mail"] = true,
    ["ENUM_TakeItemActionType_Vendor"] = true,
    ["ENUM_TakeItemActionType_Craft"] = true,
    ["ENUM_TakeItemActionType_AuctionBet"] = true,
    ["ENUM_TakeItemActionType_AuctionCreate"] = true,
    ["ENUM_TakeItemActionType_AuctionBuyout"] = true,
    ["ENUM_TakeItemActionType_ItemMall"] = true,
    ["ENUM_TakeItemActionType_CurrencyExchange"] = true,
}

local state = {
    targetId = nil,
    targetName = TARGET_NAME,
    targetSysName = nil,
    balance = nil,
    currencyIconTexture = nil,

    session = {
        status = "idle",
        startMs = 0,
        lastGainMs = 0,
        endMs = 0,
        currency = 0,
        kills = 0,
        rareDrops = 0,
    },
    countedKills = { notify = {}, currency = {} },
    pendingNotify = {},
    pendingRareDrops = {},
    pendingRareBagDrops = {},
    lastNotifySignal = nil,
    lastCurrencyGain = nil,

    stats = { currency = 0, kills = 0, rareDrops = 0 },
    seenRareItemIds = {},
    lastRareDropMs = 0,
    lootScanPending = false,
    saveToken = nil,
    dataLoaded = false,
}

T.state = state
T.SESSION_TIMEOUT_MS = SESSION_TIMEOUT_MS
T.KILL_UNIT = KILL_UNIT
T.RARE_DROP_NAME = RARE_DROP_NAME

local function RefreshUi()
    if FT.UI and FT.UI.Refresh then
        pcall(FT.UI.Refresh)
    end
end

local function ResetSession()
    state.session = {
        status = "idle",
        startMs = 0,
        lastGainMs = 0,
        endMs = 0,
        currency = 0,
        kills = 0,
        rareDrops = 0,
    }
    state.countedKills = { notify = {}, currency = {} }
    state.pendingNotify = {}
    state.pendingRareDrops = {}
end

-- Persistence ---------------------------------------------------------------

local function GetConfigSection()
    local cfg = U.Try(function() return userMods.GetGlobalConfigSection(CONFIG_SECTION) end)
    if type(cfg) ~= "table" then cfg = {} end
    return cfg
end

local SaveDataNow

local function ScheduleSave()
    if not (common and common.DelayedCall) then
        SaveDataNow()
        return
    end
    if state.saveToken ~= nil then return end
    local token = {}
    state.saveToken = token
    local ok = pcall(common.DelayedCall, SAVE_DELAY_MS, function()
        if state.saveToken ~= token then return end
        state.saveToken = nil
        SaveDataNow()
    end)
    if not ok then
        state.saveToken = nil
        SaveDataNow()
    end
end

SaveDataNow = function()
    state.saveToken = nil
    local cfg = GetConfigSection()
    local stats = state.stats or {}
    cfg.stats = {
        currency = tonumber(stats.currency) or 0,
        kills = tonumber(stats.kills) or 0,
        rareDrops = tonumber(stats.rareDrops) or 0,
    }
    cfg.history = nil
    cfg.rareIconId = nil
    local ok, err = pcall(userMods.SetGlobalConfigSection, CONFIG_SECTION, cfg)
    if not ok then
        U.Log("config save failed: " .. tostring(err))
    end
end

function T.LoadData()
    local cfg = GetConfigSection()
    local stats = type(cfg.stats) == "table" and cfg.stats or {}
    state.stats = {
        currency = tonumber(stats.currency) or 0,
        kills = tonumber(stats.kills) or 0,
        rareDrops = tonumber(stats.rareDrops) or 0,
    }
    state.dataLoaded = true
    U.Log("data loaded: total=" .. tostring(state.stats.currency)
        .. " kills=" .. tostring(state.stats.kills)
        .. " rare=" .. tostring(state.stats.rareDrops))
end

function T.Init()
    if not state.dataLoaded then
        T.LoadData()
    end
end

-- Currency resolution -------------------------------------------------------

local function NameMatches(name)
    local lower = U.LowerUtf8(U.Trim(name or ""))
    if lower == "" then return false end
    if lower:find(CURRENCY_KEYWORD_1, 1, true) and lower:find(CURRENCY_KEYWORD_2, 1, true) then
        return true
    end
    if lower:find(CURRENCY_KEYWORD_EN_1, 1, true) and lower:find(CURRENCY_KEYWORD_EN_2, 1, true) then
        return true
    end
    return false
end

local function GetCurrencyInfo(currencyId)
    local info = U.Try(function() return currencyId:GetInfo() end)
    if not info and avatar and avatar.GetCurrencyInfo then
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

local function RefreshBalance(currencyId)
    if not currencyId then return end
    local value = GetCurrencyValue(currencyId)
    if value ~= nil then
        state.balance = value
    end
end

local function CheckTarget(currencyId, sysName, allowResolve)
    if currencyId == nil then return false end
    if state.targetId ~= nil then
        return U.IdEquals(currencyId, state.targetId)
    end
    if not allowResolve then return false end

    local info = GetCurrencyInfo(currencyId)
    if not info or not info.name then return false end
    local name = U.FromWide(info.name)
    if not NameMatches(name) then return false end

    state.targetId = currencyId
    state.targetName = U.Trim(name) ~= "" and U.Trim(name) or TARGET_NAME
    state.targetSysName = sysName or info.sysName
    state.balance = tonumber(info.value) or GetCurrencyValue(currencyId) or state.balance
    if info.image ~= nil then
        state.currencyIconTexture = info.image
    end
    U.Log("target currency matched: name=" .. tostring(state.targetName)
        .. " sysName=" .. tostring(state.targetSysName)
        .. " value=" .. tostring(state.balance))
    return true
end

function T.ResolveCurrency()
    if not avatar or not avatar.IsExist or not avatar.IsExist() then return false end
    if state.targetId ~= nil then
        RefreshBalance(state.targetId)
        return true
    end

    local found = false

    local function checkList(ids)
        if type(ids) ~= "table" then return false end
        for _, currencyId in pairs(ids) do
            if CheckTarget(currencyId, nil, true) then
                return true
            end
        end
        return false
    end

    local ids = U.Try(function() return avatar.GetCurrencies() end)
    found = checkList(ids)

    if not found then
        local categories = U.Try(function() return avatar.GetCurrencyCategories() end)
        if type(categories) == "table" then
            for _, categoryId in pairs(categories) do
                local list = U.Try(function() return avatar.GetCategoryCurrencies(categoryId) end)
                if checkList(list) then
                    found = true
                    break
                end
            end
        end
    end

    if found then
        RefreshBalance(state.targetId)
        U.Log("currency resolved: name=" .. tostring(state.targetName)
            .. " sysName=" .. tostring(state.targetSysName)
            .. " balance=" .. tostring(state.balance))
    else
        U.Log("currency not resolved yet, waiting for currency events")
    end
    return found
end

-- Kill accounting -----------------------------------------------------------

local function PruneQueue(queue, now, windowMs)
    windowMs = windowMs or MATCH_WINDOW_MS
    local drop = 0
    for i = 1, #queue do
        if now - queue[i] > windowMs then
            drop = i
        else
            break
        end
    end
    for _ = 1, drop do
        table.remove(queue, 1)
    end
end

local function PrunePending(now)
    PruneQueue(state.pendingNotify, now)
end

local function AddKillUnits(source, units, now)
    units = math.floor(tonumber(units) or 0)
    if units <= 0 then return 0 end

    local other = source == "notify" and "currency" or "notify"
    local ownQueue = state.countedKills[source]
    local otherQueue = state.countedKills[other]
    local added = 0

    for _ = 1, units do
        local matchIndex = nil
        for j = 1, #otherQueue do
            if now - otherQueue[j] <= MATCH_WINDOW_MS then
                matchIndex = j
                break
            end
        end
        if matchIndex then
            table.remove(otherQueue, matchIndex)
        else
            ownQueue[#ownQueue + 1] = now
            added = added + 1
        end
    end

    PruneQueue(ownQueue, now)
    PruneQueue(otherQueue, now)
    return added
end

local function FinalizeSession(now)
    local session = state.session
    if session.status ~= "active" then return end
    session.status = "ended"
    session.endMs = session.lastGainMs + SESSION_TIMEOUT_MS
    state.countedKills = { notify = {}, currency = {} }
    SaveDataNow()
    U.Log(string.format("session ended: currency=%d kills=%d rare=%d",
        session.currency or 0, session.kills or 0, session.rareDrops or 0))
end

local function UpdateTimeout(now)
    local session = state.session
    if session.status == "active" and now - session.lastGainMs >= SESSION_TIMEOUT_MS then
        FinalizeSession(now)
        return true
    end
    return false
end

local function StartSession(now)
    state.session = {
        status = "active",
        startMs = now,
        lastGainMs = now,
        endMs = 0,
        currency = 0,
        kills = 0,
        rareDrops = 0,
    }
    state.countedKills = { notify = {}, currency = {} }

    PrunePending(now)
    local pending = state.pendingNotify
    state.pendingNotify = {}
    for _, ts in ipairs(pending) do
        state.countedKills.notify[#state.countedKills.notify + 1] = ts
        state.session.kills = state.session.kills + 1
        state.stats.kills = (state.stats.kills or 0) + 1
    end

    PruneQueue(state.pendingRareDrops, now, MATCH_WINDOW_MS)
    local pendingRare = state.pendingRareDrops
    state.pendingRareDrops = {}
    if #pendingRare > 0 then
        state.session.rareDrops = state.session.rareDrops + #pendingRare
    end
end

local function HandleGain(delta, now)
    if state.session.status ~= "active" then
        StartSession(now)
    end
    state.session.lastGainMs = now
    state.session.currency = state.session.currency + delta
    state.stats.currency = (state.stats.currency or 0) + delta

    if delta % KILL_UNIT == 0 then
        local units = math.floor(delta / KILL_UNIT)
        local added = AddKillUnits("currency", units, now)
        state.session.kills = state.session.kills + added
        state.stats.kills = (state.stats.kills or 0) + added
    end
    ScheduleSave()
end

local function ContainsNumber(text, number)
    local num = tostring(number)
    return text:find("%f[%d]" .. num .. "%f[%D]") ~= nil
end

local function MentionsTargetCurrency(text)
    if text:find(CURRENCY_KEYWORD_1, 1, true) and text:find(CURRENCY_KEYWORD_2, 1, true) then
        return true
    end
    if text:find(CURRENCY_KEYWORD_EN_1, 1, true) and text:find(CURRENCY_KEYWORD_EN_2, 1, true) then
        return true
    end
    return false
end

local function IsDeathNotification(text)
    for _, pattern in ipairs(NON_KILL_PATTERNS) do
        if text:find(pattern, 1, true) then return true end
    end
    return false
end

local function IsKillNotification(text)
    if IsDeathNotification(text) then return false end
    for _, pattern in ipairs(KILL_PATTERNS) do
        if text:find(pattern, 1, true) then return true end
    end
    if MentionsTargetCurrency(text) and ContainsNumber(text, KILL_UNIT) then
        return true
    end
    return false
end

local function HandleNotificationKill(source, text, now)
    if now - (state.lastNotifySignal and state.lastNotifySignal.time or -NOTIFY_DEDUP_MS) < NOTIFY_DEDUP_MS then
        return
    end
    state.lastNotifySignal = { time = now, source = source, text = text }

    U.Log("kill notification [" .. tostring(source) .. "]: " .. tostring(text))
    UpdateTimeout(now)

    if state.session.status == "active" then
        local added = AddKillUnits("notify", 1, now)
        state.session.kills = state.session.kills + added
        state.stats.kills = (state.stats.kills or 0) + added
        if added > 0 then ScheduleSave() end
    else
        state.pendingNotify[#state.pendingNotify + 1] = now
        PrunePending(now)
    end
end

-- Rare drop tracking --------------------------------------------------------

local function RareDropMatches(rawName)
    local normalized = U.NormalizeText(rawName)
    if normalized == "" then return false end
    return normalized == RARE_DROP_LOWER or normalized:find(RARE_DROP_LOWER, 1, true) ~= nil
end

local function LooksLikeRareDrop(rawName)
    local normalized = U.NormalizeText(rawName)
    return normalized:find("ларец", 1, true) ~= nil
        or normalized:find("древн", 1, true) ~= nil
end

local function HandleRareDrop(source, now)
    local last = state.lastRareDropMs or 0
    if last > 0 and now - last < RARE_DEDUP_MS then
        return false
    end
    state.lastRareDropMs = now
    state.stats.rareDrops = (state.stats.rareDrops or 0) + 1
    if state.session.status == "active" then
        state.session.rareDrops = (state.session.rareDrops or 0) + 1
    else
        PruneQueue(state.pendingRareDrops, now, MATCH_WINDOW_MS)
        state.pendingRareDrops[#state.pendingRareDrops + 1] = now
    end
    if source == "bag" or source == "tick" then
        PruneQueue(state.pendingRareBagDrops, now, RARE_BAG_MATCH_MS)
        state.pendingRareBagDrops[#state.pendingRareBagDrops + 1] = now
    end
    U.Log("rare drop [" .. tostring(source) .. "]: " .. RARE_DROP_NAME)
    ScheduleSave()
    if FT.UI and FT.UI.ShowRareAlert then
        pcall(FT.UI.ShowRareAlert, RARE_DROP_NAME)
    end
    return true
end

local function GetItemRawName(itemId)
    if itemId == nil then return nil end
    local info = U.Try(function() return itemLib.GetItemInfo(itemId) end)
    if type(info) == "table" and info.name ~= nil then
        return info.name
    end
    return U.Try(function() return object.GetName(itemId) end)
end

local function CheckRareItemId(source, itemId, now)
    if itemId == nil then return false end
    local key = tostring(itemId)
    if state.seenRareItemIds[key] then return false end

    local rawName = GetItemRawName(itemId)
    if rawName == nil then return false end
    if not RareDropMatches(rawName) then
        if LooksLikeRareDrop(rawName) then
            U.Log("loot candidate [" .. tostring(source) .. "]: " .. U.FromWide(rawName))
        end
        return false
    end

    state.seenRareItemIds[key] = true
    return HandleRareDrop(source, now)
end

local function AvatarExists()
    if not avatar or type(avatar.IsExist) ~= "function" then return false end
    local ok, exists = pcall(function() return avatar.IsExist() end)
    return ok and exists == true
end

local function IsLootBagOpen()
    if not AvatarExists() then return false end
    local ok, opened = pcall(function() return avatar.IsLootBagOpen() end)
    return ok and opened == true
end

local function ScanLootBag(source)
    if not IsLootBagOpen() then return false end
    local now = U.NowMs()
    local changed = false
    local slots = U.Try(function() return avatar.GetLootBagSlots() end)
    if type(slots) == "table" and type(slots.items) == "table" then
        for _, itemId in pairs(slots.items) do
            if itemId ~= nil and CheckRareItemId(source, itemId, now) then
                changed = true
            end
        end
    end
    return changed
end

local function TriggerLootBagScan()
    local changed = ScanLootBag("bag")
    if common and common.DelayedCall and not state.lootScanPending then
        state.lootScanPending = true
        local ok = pcall(common.DelayedCall, 150, function()
            state.lootScanPending = false
            if ScanLootBag("bag") then RefreshUi() end
        end)
        if not ok then state.lootScanPending = false end
    end
    return changed
end

local function IsItemObject(obj)
    if obj == nil then return false end
    local itemType = rawget(_G, "VAL_OBJ_TYPE_ITEM")
    if itemType == nil then return false end
    local getType = obj.GetType
    if type(getType) ~= "function" then return false end
    return U.Try(function() return obj:GetType() end) == itemType
end

local function AppendValueName(value, add)
    if type(value) ~= "table" then return end
    if value.text ~= nil then add(value.text) end
    if type(value.int) == "number" then add(value.int) end

    local function addObject(obj)
        if obj == nil then return end
        local id = U.Try(function() return obj:GetId() end)
        if id == nil then return end
        local raw = nil
        if IsItemObject(obj) then
            raw = GetItemRawName(id)
        else
            raw = U.Try(function() return object.GetName(id) end)
        end
        if raw ~= nil then add(raw) end
    end

    addObject(value.resourceObject)
    if value.objectId ~= nil then
        local raw = U.Try(function() return object.GetName(value.objectId) end)
        if raw ~= nil then add(raw) end
    end
    if type(value.resourceList) == "table" then
        for _, item in pairs(value.resourceList) do
            if type(item) == "table" then
                addObject(item.resourceObject)
            end
        end
    end
end

local function ExtractClientMessageText(params)
    local parts = {}
    local function add(value)
        if value == nil then return end
        local text = U.FromWide(value)
        if text ~= "" then
            parts[#parts + 1] = text
        end
    end

    add(params.text)
    if type(params.values) == "table" then
        for _, value in pairs(params.values) do
            if type(value) == "table" then
                AppendValueName(value, add)
            end
        end
    end
    return U.NormalizeUtf8(table.concat(parts, " "))
end

-- Public events -------------------------------------------------------------

function T.OnAvatarCreated()
    state.targetId = nil
    state.targetName = TARGET_NAME
    state.targetSysName = nil
    state.balance = nil
    state.lastNotifySignal = nil
    state.lastCurrencyGain = nil
    state.lastRareDropMs = 0
    state.seenRareItemIds = {}
    state.pendingRareBagDrops = {}
    state.lootScanPending = false
    ResetSession()
    T.ResolveCurrency()
    U.Log("avatar created, target=" .. tostring(state.targetId ~= nil))
    RefreshUi()
end

function T.OnSecondTimer(params)
    local now = U.NowMs(params)
    UpdateTimeout(now)
    if AvatarExists() and IsLootBagOpen() then
        ScanLootBag("tick")
    end
    RefreshUi()
end

function T.OnLootBagEvent()
    TriggerLootBagScan()
    RefreshUi()
end

function T.OnCurrencyChanged(params)
    if type(params) ~= "table" or params.id == nil then return end
    local currencyId = params.id

    local isTarget = false
    if state.targetId ~= nil then
        isTarget = U.IdEquals(currencyId, state.targetId)
    else
        isTarget = CheckTarget(currencyId, params.sysName, true)
    end
    if not isTarget then return end

    local delta = tonumber(params.delta) or 0
    local now = U.NowMs()
    RefreshBalance(currencyId)

    if delta > 0 then
        local last = state.lastCurrencyGain
        if last and last.delta == delta and U.IdEquals(last.id, currencyId)
            and now >= last.time and now - last.time < CURRENCY_DEDUP_MS then
            U.Log(string.format("duplicate currency +%d ignored", delta))
            return
        end
        state.lastCurrencyGain = { id = currencyId, delta = delta, time = now }
        UpdateTimeout(now)
        HandleGain(delta, now)
        U.Log(string.format("currency +%d, session=%d, kills=%d, balance=%s",
            delta, state.session.currency or 0, state.session.kills or 0, tostring(state.balance)))
    end
    RefreshUi()
end

function T.OnClientMessage(params)
    if type(params) ~= "table" then return end
    local text = ExtractClientMessageText(params)
    if text == "" then return end

    if IsKillNotification(text) then
        HandleNotificationKill("client", text, U.NowMs())
        RefreshUi()
    end
end

function T.OnChatMessage(params)
    if type(params) ~= "table" or params.isEcho == true then return end
    local text = U.NormalizeText(params.msg)
    if text == "" then return end

    if IsKillNotification(text) then
        HandleNotificationKill("chat", text, U.NowMs())
        RefreshUi()
    end
end

function T.OnAvatarItemTaken(params)
    if type(params) ~= "table" then return end
    local action = tostring(params.actionType or "")
    if action ~= "" and RARE_NON_DROP_ACTIONS[action] then
        return
    end

    local itemObject = params.itemObject
    local itemId = U.Try(function() return itemObject:GetId() end)
    if itemId == nil then return end

    local now = U.NowMs()
    local rawName = GetItemRawName(itemId)
    if rawName == nil or not RareDropMatches(rawName) then
        if rawName ~= nil and LooksLikeRareDrop(rawName) then
            U.Log("taken item candidate [" .. action .. "]: " .. U.FromWide(rawName))
        end
        return
    end

    PruneQueue(state.pendingRareBagDrops, now, RARE_BAG_MATCH_MS)
    if #state.pendingRareBagDrops > 0 then
        table.remove(state.pendingRareBagDrops, 1)
        state.seenRareItemIds[tostring(itemId)] = true
        U.Log("rare drop confirmed by item taken [" .. action .. "]")
        return
    end

    if CheckRareItemId("item:" .. action, itemId, now) then
        RefreshUi()
    end
end

function T.ClearAll()
    ResetSession()
    state.stats = { currency = 0, kills = 0, rareDrops = 0 }
    state.lastNotifySignal = nil
    state.lastCurrencyGain = nil
    state.lastRareDropMs = 0
    state.seenRareItemIds = {}
    state.pendingRareBagDrops = {}
    SaveDataNow()
    U.Log("statistics cleared")
    RefreshUi()
end

function T.GetView(now)
    now = now or U.NowMs()
    local session = state.session
    local stats = state.stats or {}
    local view = {
        title = state.targetName or TARGET_NAME,
        balance = state.balance,
        currencyIcon = state.currencyIconTexture,
        currency = session.currency or 0,
        kills = session.kills or 0,
        rareDrops = session.rareDrops or 0,
        status = session.status or "idle",
        elapsedMs = 0,
        remainingMs = 0,
        statsCurrency = stats.currency or 0,
        statsKills = stats.kills or 0,
        statsRareDrops = stats.rareDrops or 0,
    }
    if view.status == "active" then
        view.elapsedMs = math.max(0, now - (session.startMs or now))
        view.remainingMs = math.max(0, SESSION_TIMEOUT_MS - (now - (session.lastGainMs or now)))
    end
    return view
end

-- Exposed for tests/diagnostics.
T.IsKillNotificationText = function(text)
    return IsKillNotification(U.NormalizeText(text))
end
T.ResetSession = ResetSession
T.UpdateTimeout = UpdateTimeout
T.SaveDataNow = SaveDataNow
T.ScanLootBag = ScanLootBag
