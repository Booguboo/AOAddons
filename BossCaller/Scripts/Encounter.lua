-- BossCaller: generic event-driven encounter/timer engine (DBM-like core).

local Core = BooAddonsCore
local Common = BCCommon
local Locale = BCLocale
local Data = BCData
local Settings = BCSettings
local Sound = BCSound
local FightBosses = BCFightBosses
local Encounter = {}

local TICK_MS = 100
local BAR_PRIORITY = {
    active = 1,
    upcoming = 2,
    cooldown = 3,
}

local state = {
    active = false,
    profileActive = false,
    profileInitDone = false,
    selectedBossId = nil,
    module = nil,
    units = {},
    bars = {},
    timers = {},
    mechanicOrder = {},
    bossHpPercent = nil,
    tickGen = 0,
}

local ctx = {}
local RefreshSteps
local ActivateProfile
local EnsureProfile

local function Try(fn)
    if type(fn) ~= "function" then return nil end
    local ok, result = pcall(fn)
    if ok then return result end
    return nil
end

-- The fight window UI lives in its own script/branch; the encounter engine
-- works without it and forwards updates only when BCFightPanel is loaded.
local function FightPanelCall(method, ...)
    local panel = BCFightPanel
    if panel and type(panel[method]) == "function" then
        pcall(panel[method], ...)
    end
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

local function ClampPercent(value)
    value = tonumber(value) or 0
    if value < 0 then return 0 end
    if value > 100 then return 100 end
    return value
end

local function GetMechanic(mechanicId)
    if not state.module then return nil end
    return FightBosses.GetMechanic(state.module.id, mechanicId)
end

local function IsMechanicEnabled(mechanicId)
    if not state.module then return false end
    return Settings.IsNotificationEnabled(state.module.id, mechanicId)
end

-- Timers ---------------------------------------------------------------------

local function CancelToken(token)
    if token and not token.cancelled then
        token.cancelled = true
        state.timers[token] = nil
        if token.ref ~= nil then
            pcall(common.CancelDelayedCall, token.ref)
        end
    end
end

local function CancelAllTimers()
    for token in pairs(state.timers) do
        CancelToken(token)
    end
    state.timers = {}
end

local function Schedule(delayMs, fn)
    local token = { cancelled = false }
    local delay = math.floor((tonumber(delayMs) or 0) + 0.5)
    if delay < 1 then delay = 1 end
    local function Wrapped()
        if token.cancelled then return end
        token.cancelled = true
        state.timers[token] = nil
        local ok, err = pcall(fn)
        if not ok then
            Common.LogError("timer callback failed: " .. tostring(err))
        end
    end
    local ok, ref = pcall(common.DelayedCall, delay, Wrapped)
    if ok and ref ~= nil then
        token.ref = ref
    end
    if not token.cancelled then
        state.timers[token] = true
    end
    return token
end

-- Unit cache -----------------------------------------------------------------

local function ClassifyWith(module, meta)
    local cat = nil
    if module and type(module.classify) == "function" then
        local ok, result = pcall(module.classify, meta.name, meta)
        if ok and type(result) == "string" and result ~= "" and result ~= "unknown" then
            cat = result
        end
    end
    if not cat then
        if meta.enemy and meta.isMob then
            cat = "mob"
        else
            cat = "unknown"
        end
    end
    return cat
end

local function UpdateUnitHp(unitId)
    local meta = state.units[unitId]
    if not meta then return nil end
    local ok, info = pcall(object.GetHealthInfo, unitId)
    if not ok or type(info) ~= "table" then return nil end
    local percent = tonumber(info.valuePercents)
    if not percent then
        local value = tonumber(info.value)
        local limit = tonumber(info.limit)
        if value and limit and limit > 0 then
            percent = value / limit * 100
        end
    end
    if not percent then return nil end
    percent = ClampPercent(percent)
    meta.hpPercent = percent
    if meta.cat == "boss" then
        state.bossHpPercent = percent
        if state.profileActive then
            FightPanelCall("SetBossHpPercent", percent)
        end
    end
    return percent
end

local function AddUnit(unitId)
    if unitId == nil or state.units[unitId] then return state.units[unitId] end
    local name = Try(function() return object.GetName(unitId) end)
    local text = ToText(name)
    local dead = Try(function() return object.IsDead(unitId) end) == true
    if dead then return nil end
    local enemy = Try(function() return object.IsEnemy(unitId) end) == true
    local isMob = Try(function() return object.IsMob(unitId) end) == true
    local meta = {
        id = unitId,
        name = text,
        enemy = enemy,
        isMob = isMob,
        dead = false,
        counted = state.active == true,
    }
    local module = state.module or FightBosses.GetBoss(state.selectedBossId)
    meta.cat = ClassifyWith(module, meta)
    state.units[unitId] = meta
    UpdateUnitHp(unitId)
    return meta
end

local function RemoveUnit(unitId)
    local meta = state.units[unitId]
    if not meta then return nil end
    state.units[unitId] = nil
    return meta
end

local function ReclassifyUnits(module)
    for _, meta in pairs(state.units) do
        meta.cat = ClassifyWith(module, meta)
        UpdateUnitHp(meta.id)
    end
end

local function FindModuleForUnits()
    for _, boss in ipairs(FightBosses.ListBosses()) do
        if type(boss.classify) == "function" then
            for _, meta in pairs(state.units) do
                local ok, cat = pcall(boss.classify, meta.name, meta)
                if ok and type(cat) == "string" and cat ~= "" and cat ~= "unknown" then
                    return boss
                end
            end
        end
    end
    return nil
end

local function CollectUnits(category)
    local list = {}
    for _, meta in pairs(state.units) do
        if meta.cat == category and not meta.dead then
            if category ~= "mob" or meta.counted then
                list[#list + 1] = meta
            end
        end
    end
    return list
end

local function CountUnits(category)
    local count = 0
    for _, meta in pairs(state.units) do
        if meta.cat == category and not meta.dead then
            if category ~= "mob" or meta.counted then
                count = count + 1
            end
        end
    end
    return count
end

local function AverageUnitHp(category)
    local sum, count = 0, 0
    for _, meta in pairs(state.units) do
        if meta.cat == category and not meta.dead then
            if category ~= "mob" or meta.counted then
                local hp = meta.hpPercent
                if hp == nil then hp = UpdateUnitHp(meta.id) end
                if hp ~= nil then
                    sum = sum + hp
                    count = count + 1
                end
            end
        end
    end
    if count == 0 then return nil end
    return sum / count
end

-- Bars -----------------------------------------------------------------------

local function RemoveBar(barId)
    local bar = state.bars[barId]
    if not bar then return end
    state.bars[barId] = nil
    Common.LogInfo("step off: " .. tostring(barId))
end

local function EnsureBar(barId, mechanicId)
    if not state.profileActive or not state.module then return nil end
    local existing = state.bars[barId]
    mechanicId = mechanicId or (existing and existing.mechanicId) or barId
    local spec = GetMechanic(mechanicId)
    if not spec then return nil end
    if spec.notifyOnly then
        if existing then RemoveBar(barId) end
        return nil
    end
    if not IsMechanicEnabled(mechanicId) then
        if existing then RemoveBar(barId) end
        return nil
    end
    local bar = existing
    if not bar then
        bar = { id = barId, mechanicId = mechanicId, state = "upcoming", progress = 0 }
        state.bars[barId] = bar
    end
    bar.mechanicId = mechanicId
    bar.spec = spec
    return bar
end

local function SetUpcoming(barId, durationSec, opts)
    opts = opts or {}
    local bar = EnsureBar(barId, opts.mechanicId)
    if not bar then return nil end
    if opts.titleSuffix then bar.titleSuffix = opts.titleSuffix end
    durationSec = tonumber(durationSec) or 0
    bar.state = "upcoming"
    bar.timeMode = durationSec > 0
    bar.durationMs = durationSec > 0 and durationSec * 1000 or nil
    bar.startAtMs = NowMs() or 0
    bar.endAtMs = nil
    bar.loop = opts.loop ~= false
    bar.progress = 0
    bar.expireAction = nil
    bar.expireCooldown = nil
    if not bar.loggedUpcoming then
        bar.loggedUpcoming = true
        Common.LogInfo(string.format("upcoming on: %s (%.0fs)", tostring(barId), durationSec))
    end
    return bar
end

local function EnsureUpcoming(barId, durationSec)
    if not IsMechanicEnabled(barId) then return nil end
    if GetMechanic(barId) == nil then return nil end
    local spec = GetMechanic(barId)
    if spec and spec.notifyOnly then return nil end
    local bar = state.bars[barId]
    if bar then
        return bar
    end
    return SetUpcoming(barId, durationSec, { loop = true })
end

local function SetUpcomingPercent(barId, percent, opts)
    opts = opts or {}
    local bar = EnsureBar(barId, opts.mechanicId)
    if not bar then return nil end
    if opts.titleSuffix then bar.titleSuffix = opts.titleSuffix end
    bar.state = "upcoming"
    bar.timeMode = false
    bar.durationMs = nil
    bar.startAtMs = nil
    bar.endAtMs = nil
    bar.loop = false
    bar.progress = ClampPercent(percent)
    bar.expireAction = nil
    bar.expireCooldown = nil
    if not bar.loggedUpcoming then
        bar.loggedUpcoming = true
        Common.LogInfo("upcoming on: " .. tostring(barId))
    end
    return bar
end

local function SetActive(barId, percent, opts)
    opts = opts or {}
    local bar = EnsureBar(barId, opts.mechanicId)
    if not bar then return nil end
    if opts.titleSuffix then bar.titleSuffix = opts.titleSuffix end
    local wasActive = bar.state == "active"
    bar.state = "active"
    bar.loggedUpcoming = false
    bar.persistCooldown = nil
    if opts.durationSec and tonumber(opts.durationSec) and tonumber(opts.durationSec) > 0 then
        local now = NowMs() or 0
        bar.timeMode = true
        bar.durationMs = tonumber(opts.durationSec) * 1000
        bar.startAtMs = now
        bar.endAtMs = now + bar.durationMs
        bar.progress = 100
        bar.loop = false
        if opts.expireCooldown and tonumber(opts.expireCooldown) and tonumber(opts.expireCooldown) > 0 then
            bar.expireAction = "cooldown"
            bar.expireCooldown = tonumber(opts.expireCooldown)
        else
            bar.expireAction = "remove"
            bar.expireCooldown = nil
        end
    else
        bar.timeMode = false
        bar.durationMs = nil
        bar.startAtMs = nil
        bar.endAtMs = nil
        bar.progress = ClampPercent(percent ~= nil and percent or (bar.progress ~= nil and bar.progress or 100))
        bar.expireAction = nil
        bar.expireCooldown = nil
    end
    if not wasActive then
        Common.LogInfo("step on: " .. tostring(barId))
        if not opts.silent and bar.spec and bar.spec.sound and bar.spec.soundOnActive ~= false then
            Sound.Play(bar.spec.sound)
        end
        if barId ~= "start" then
            local startBar = state.bars.start
            if startBar and startBar.state == "active" then
                RemoveBar("start")
            end
        end
    end
    return bar
end

local function CompleteBar(barId, cooldownSec)
    local bar = state.bars[barId]
    if not bar then return end
    local cooldown = tonumber(cooldownSec) or 0
    if cooldown <= 0 then
        RemoveBar(barId)
        return
    end
    local now = NowMs() or 0
    bar.state = "cooldown"
    bar.timeMode = true
    bar.durationMs = cooldown * 1000
    bar.startAtMs = now
    bar.endAtMs = now + bar.durationMs
    bar.loop = false
    bar.progress = 100
    bar.expireAction = "remove"
    bar.expireCooldown = nil
    bar.persistCooldown = false
    bar.loggedUpcoming = false
    Common.LogInfo(string.format("cooldown on: %s (%.0fs)", tostring(barId), cooldown))
end

local function SetCooldown(barId, cooldownSec, opts)
    opts = opts or {}
    local bar = EnsureBar(barId, opts.mechanicId)
    if not bar then return nil end
    if opts.titleSuffix then bar.titleSuffix = opts.titleSuffix end
    local cooldown = tonumber(cooldownSec) or 0
    if cooldown <= 0 then return bar end
    local now = NowMs() or 0
    bar.state = "cooldown"
    bar.timeMode = true
    bar.durationMs = cooldown * 1000
    bar.startAtMs = now
    bar.endAtMs = now + bar.durationMs
    bar.loop = false
    bar.progress = 100
    bar.expireAction = "remove"
    bar.expireCooldown = nil
    bar.persistCooldown = opts.persist == true
    bar.loggedUpcoming = false
    Common.LogInfo(string.format("cooldown on: %s (%.0fs)", tostring(barId), cooldown))
    return bar
end

local function UpdateBarTime(now)
    if not now then return end
    local actions = {}
    for barId, bar in pairs(state.bars) do
        if bar.state == "upcoming" and bar.timeMode and bar.durationMs and bar.durationMs > 0 and bar.startAtMs then
            local elapsed = now - bar.startAtMs
            if elapsed < 0 then elapsed = 0 end
            if elapsed >= bar.durationMs then
                if bar.loop then
                    local mod = elapsed % bar.durationMs
                    bar.startAtMs = now - mod
                    bar.progress = ClampPercent(mod / bar.durationMs * 100)
                else
                    bar.progress = 100
                end
            else
                bar.progress = ClampPercent(elapsed / bar.durationMs * 100)
            end
        elseif bar.state == "active" and bar.timeMode and bar.endAtMs and bar.durationMs and bar.durationMs > 0 then
            local remaining = bar.endAtMs - now
            if remaining <= 0 then
                bar.progress = 0
                actions[#actions + 1] = {
                    id = barId,
                    action = bar.expireAction or "remove",
                    cooldown = bar.expireCooldown,
                }
            else
                bar.progress = ClampPercent(remaining / bar.durationMs * 100)
            end
        elseif bar.state == "cooldown" and bar.endAtMs and bar.durationMs and bar.durationMs > 0 then
            local remaining = bar.endAtMs - now
            if remaining <= 0 then
                bar.progress = 0
                actions[#actions + 1] = {
                    id = barId,
                    action = bar.persistCooldown and "ready" or "remove",
                }
            else
                bar.progress = ClampPercent(remaining / bar.durationMs * 100)
            end
        end
    end
    for _, act in ipairs(actions) do
        local bar = state.bars[act.id]
        if bar then
            if act.action == "cooldown" then
                CompleteBar(act.id, act.cooldown or 0)
            elseif act.action == "ready" then
                SetActive(act.id, 100, { silent = true, mechanicId = bar.mechanicId })
            else
                RemoveBar(act.id)
            end
        end
    end
end

RefreshSteps = function()
    if not state.profileActive or not state.module then
        FightPanelCall("SetMechanics", {})
        return
    end
    local now = NowMs() or 0
    local entries = {}
    for barId, bar in pairs(state.bars) do
        local mechanicId = bar.mechanicId or barId
        local spec = bar.spec or GetMechanic(mechanicId)
        if spec and not spec.notifyOnly then
            local remainingSec = nil
            if bar.state == "cooldown" and bar.endAtMs then
                remainingSec = math.max(0, (bar.endAtMs - now) / 1000)
            end
            local title = Locale.Get(spec.titleKey)
            if bar.titleSuffix and bar.titleSuffix ~= "" then
                title = title .. bar.titleSuffix
            end
            local color = spec.color
            if not color and spec.colorType and FightBosses.GetColor then
                color = FightBosses.GetColor(spec.colorType)
            end
            entries[#entries + 1] = {
                id = barId,
                key = spec.titleKey,
                titleKey = spec.titleKey,
                text = title,
                state = bar.state,
                progress = bar.progress or 0,
                color = color,
                remainingSec = remainingSec,
                order = state.mechanicOrder[mechanicId] or 999,
            }
        end
    end
    table.sort(entries, function(a, b)
        local pa = BAR_PRIORITY[a.state] or 9
        local pb = BAR_PRIORITY[b.state] or 9
        if pa ~= pb then return pa < pb end
        if a.order ~= b.order then return a.order < b.order end
        return tostring(a.id) < tostring(b.id)
    end)
    FightPanelCall("SetMechanics", entries)
end

-- Module dispatch ------------------------------------------------------------

local function CallModule(module, name, ...)
    local handler = module and module[name]
    if type(handler) ~= "function" then return end
    local ok, err = pcall(handler, ctx, ...)
    if not ok then
        Common.LogError(string.format("module %s %s: %s", tostring(module.id), tostring(name), tostring(err)))
    end
end

local function TriggerModule(module, name, ...)
    if not module then return end
    CallModule(module, name, ...)
    if state.profileActive then
        RefreshSteps()
    end
end

-- Context API exposed to boss modules ----------------------------------------

function ctx:NowMs()
    return NowMs()
end

function ctx:LogInfo(message)
    Common.LogInfo(message)
end

function ctx:GetAvatarId()
    return Try(function() return avatar.GetId() end)
end

function ctx:IsProfileActive()
    return state.profileActive == true
end

function ctx:IsEnabled(mechanicId)
    return IsMechanicEnabled(mechanicId)
end

function ctx:GetMechanic(mechanicId)
    return GetMechanic(mechanicId)
end

function ctx:GetBar(barId)
    return state.bars[barId]
end

function ctx:GetUnitById(unitId)
    return state.units[unitId]
end

function ctx:GetUnits(category)
    return CollectUnits(category)
end

function ctx:CountUnits(category)
    return CountUnits(category)
end

function ctx:GetAverageHp(category)
    return AverageUnitHp(category)
end

function ctx:GetUnitHp(unitId)
    local meta = state.units[unitId]
    if not meta then return nil end
    if meta.hpPercent == nil then
        return UpdateUnitHp(unitId)
    end
    return meta.hpPercent
end

function ctx:GetBossHpPercent()
    return state.bossHpPercent
end

function ctx:SetBossHpPercent(percent)
    percent = tonumber(percent)
    if not percent then return end
    percent = ClampPercent(percent)
    if state.bossHpPercent and math.abs(state.bossHpPercent - percent) < 0.01 then
        return
    end
    state.bossHpPercent = percent
    if state.profileActive then
        FightPanelCall("SetBossHpPercent", percent)
    end
end

function ctx:Schedule(delayMs, fn)
    return Schedule(delayMs, fn)
end

function ctx:Cancel(token)
    CancelToken(token)
end

function ctx:PlaySound(mechanicId)
    if not state.profileActive then return end
    if not IsMechanicEnabled(mechanicId) then return end
    local spec = GetMechanic(mechanicId)
    if spec and spec.sound then
        Sound.Play(spec.sound)
    end
end

function ctx:Notify(mechanicId, opts)
    if not state.profileActive then return end
    if not IsMechanicEnabled(mechanicId) then return end
    local spec = GetMechanic(mechanicId)
    if not spec then return end
    Common.LogInfo("step on: " .. tostring(mechanicId))
    if not (opts and opts.silent) and spec.sound then
        Sound.Play(spec.sound)
    end
end

function ctx:SetUpcoming(barId, durationSec, opts)
    return SetUpcoming(barId, durationSec, opts)
end

function ctx:EnsureUpcoming(barId, durationSec)
    return EnsureUpcoming(barId, durationSec)
end

function ctx:SetUpcomingPercent(barId, percent, opts)
    return SetUpcomingPercent(barId, percent, opts)
end

function ctx:SetActive(barId, percent, opts)
    return SetActive(barId, percent, opts)
end

function ctx:SetCooldown(barId, cooldownSec, opts)
    return SetCooldown(barId, cooldownSec, opts)
end

function ctx:Complete(barId, cooldownSec)
    CompleteBar(barId, cooldownSec)
end

function ctx:Remove(barId)
    RemoveBar(barId)
end

function ctx:TryActivateProfile()
    local active = EnsureProfile(false)
    return active == true
end

-- Profile lifecycle ----------------------------------------------------------

ActivateProfile = function(module, playInitialSound)
    if not state.active or state.profileActive then return false end
    if not module then return false end
    state.module = module
    state.profileActive = true
    state.profileInitDone = false
    state.bars = {}
    state.bossHpPercent = nil
    state.mechanicOrder = {}
    for index, mechanic in ipairs(module.mechanics or {}) do
        state.mechanicOrder[mechanic.id] = index
    end
    ReclassifyUnits(module)
    FightPanelCall("SetBoss", module.id)
    CallModule(module, "OnFightStart")
    state.profileInitDone = true
    local snapshot = {}
    for _, meta in pairs(state.units) do
        snapshot[#snapshot + 1] = meta
    end
    for _, meta in ipairs(snapshot) do
        if state.units[meta.id] then
            CallModule(module, "OnUnitSpawned", meta, { initial = true })
        end
    end
    CallModule(module, "OnTick", NowMs())
    RefreshSteps()
    return true
end

EnsureProfile = function(playInitialSound)
    if state.profileActive then return true, false end
    if not state.active then return false, false end
    local module = state.module or FightBosses.GetBoss(state.selectedBossId) or FindModuleForUnits()
    if not module then return false, false end
    local activated = ActivateProfile(module, playInitialSound)
    return state.profileActive, activated
end

-- Raw game event handlers ----------------------------------------------------

local function HandleSpawn(unitId)
    if unitId == nil or state.units[unitId] then return end
    local meta = AddUnit(unitId)
    if not meta then return end
    if not state.active then return end
    local activated = false
    if not state.profileActive then
        local _, didActivate = EnsureProfile(false)
        activated = didActivate
    end
    if state.profileActive and state.module and not activated then
        TriggerModule(state.module, "OnUnitSpawned", meta, { initial = false })
    end
end

local function OnUnitsChanged(params)
    if type(params) ~= "table" then return end
    if type(params.spawned) == "table" then
        for _, unitId in ipairs(params.spawned) do
            HandleSpawn(unitId)
        end
    end
    if type(params.despawned) == "table" then
        for _, unitId in ipairs(params.despawned) do
            local meta = RemoveUnit(unitId)
            if meta and state.profileActive and state.module then
                TriggerModule(state.module, "OnUnitRemoved", meta)
            end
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
            HandleSpawn(unitId)
        end
        return
    end
    local dead = Try(function() return object.IsDead(unitId) end) == true
    if dead then
        local removed = RemoveUnit(unitId)
        if removed and state.profileActive and state.module then
            TriggerModule(state.module, "OnUnitRemoved", removed)
        end
    end
end

local function OnObjectHealthChanged(params)
    if type(params) ~= "table" then return end
    local unitId = params.id
    if unitId == nil then return end
    if not state.units[unitId] then return end
    local percent = UpdateUnitHp(unitId)
    if state.profileActive and state.module then
        TriggerModule(state.module, "OnUnitHealth", state.units[unitId], percent or 0)
    end
end

local function OnBuffAdded(params)
    if type(params) ~= "table" or not state.active then return end
    local module = state.module
    if not module then
        module = FightBosses.GetBoss(state.selectedBossId) or FindModuleForUnits()
    end
    if not module then return end
    CallModule(module, "OnBuffAdded", params)
    if state.profileActive then
        RefreshSteps()
    end
end

local function OnBuffRemoved(params)
    if type(params) ~= "table" then return end
    if state.profileActive and state.module then
        TriggerModule(state.module, "OnBuffRemoved", params)
    end
end

local function EnsureUnitForAction(unitId)
    local meta = state.units[unitId]
    if not meta then
        meta = AddUnit(unitId)
        if meta then
            local activated = false
            if state.active and not state.profileActive then
                local _, didActivate = EnsureProfile(false)
                activated = didActivate
            end
            if meta and state.profileActive and state.module and not activated then
                TriggerModule(state.module, "OnUnitSpawned", meta, { initial = false })
            end
        end
    end
    if not meta then return nil end
    if state.active and not state.profileActive then
        EnsureProfile(false)
    end
    return meta
end

local function OnMobActionStart(params)
    if type(params) ~= "table" or not state.active then return end
    local casterId = params.id
    if casterId == nil then return end
    local meta = EnsureUnitForAction(casterId)
    if not meta or not state.profileActive or not state.module then return end
    local actionName = ToText(params.name)
    local duration = tonumber(params.duration) or 0
    local progress = tonumber(params.progress) or 0
    TriggerModule(state.module, "OnCastStart", meta, actionName, duration, progress, params)
end

local function OnMobActionFinish(params)
    if type(params) ~= "table" or not state.active then return end
    local casterId = params.id
    if casterId == nil then return end
    local meta = state.units[casterId]
    if not meta then return end
    if state.profileActive and state.module then
        TriggerModule(state.module, "OnCastFinish", meta, ToText(params.name), params)
    end
end

-- Public API ----------------------------------------------------------------

function Encounter.Tick()
    if not state.active then return end
    local now = NowMs()
    UpdateBarTime(now)
    if state.profileActive and state.module then
        TriggerModule(state.module, "OnTick", now)
    end
end

local function StartTickLoop()
    state.tickGen = state.tickGen + 1
    local gen = state.tickGen
    local function Step()
        if gen ~= state.tickGen or not state.active then return end
        local ok, err = pcall(Encounter.Tick)
        if not ok then
            Common.LogError("tick failed: " .. tostring(err))
        end
        if gen == state.tickGen and state.active then
            pcall(common.DelayedCall, TICK_MS, Step)
        end
    end
    pcall(common.DelayedCall, TICK_MS, Step)
end

function Encounter.StartFight()
    CancelAllTimers()
    state.active = true
    state.profileActive = false
    state.profileInitDone = false
    state.module = nil
    state.bars = {}
    state.bossHpPercent = nil
    for _, meta in pairs(state.units) do
        meta.counted = false
    end
    FightPanelCall("SetMechanics", {})
    FightPanelCall("SetBossHpPercent", nil)

    local module = FightBosses.GetBoss(state.selectedBossId) or FindModuleForUnits()
    if module then
        ActivateProfile(module, false)
    end
    StartTickLoop()
end

function Encounter.StopFight()
    CancelAllTimers()
    state.tickGen = state.tickGen + 1
    local module = state.module
    if state.profileActive and module then
        CallModule(module, "OnFightEnd")
    end
    state.active = false
    state.profileActive = false
    state.profileInitDone = false
    state.module = nil
    state.bars = {}
    state.bossHpPercent = nil
    state.mechanicOrder = {}
    FightPanelCall("SetMechanics", {})
    FightPanelCall("SetBossHpPercent", nil)
    FightPanelCall("SetBoss", state.selectedBossId)
end

function Encounter.SetSelectedBoss(bossId)
    state.selectedBossId = bossId
    if state.active then
        if not state.profileActive then
            local module = FightBosses.GetBoss(bossId)
            if module then
                ActivateProfile(module, false)
            end
        end
        if state.profileActive and state.module then
            FightPanelCall("SetBoss", state.module.id)
        end
    else
        FightPanelCall("SetBoss", bossId)
    end
end

function Encounter.OnSettingsChanged()
    if not state.profileActive then return end
    local changed = false
    local toRemove = {}
    for barId, bar in pairs(state.bars) do
        local mechanicId = bar.mechanicId or barId
        if not IsMechanicEnabled(mechanicId) then
            toRemove[#toRemove + 1] = barId
        end
    end
    for _, barId in ipairs(toRemove) do
        RemoveBar(barId)
        changed = true
    end
    if state.module then
        CallModule(state.module, "OnTick", NowMs())
    end
    RefreshSteps()
end

function Encounter.OnZoneChanged()
    CancelAllTimers()
    state.units = {}
    if state.active then
        state.profileActive = false
        state.module = nil
        state.bars = {}
        state.bossHpPercent = nil
        FightPanelCall("SetMechanics", {})
        FightPanelCall("SetBossHpPercent", nil)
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
