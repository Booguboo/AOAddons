local A = AlertsAddon
local SafeCall = A.SafeCall

local active = false
local avatarId = nil
local units = {}
local activeRules = {}
local trackedBuffNames = {}
local spellRulesByName = {}
local buffNameByRule = {}
local castingRulesByName = {}
local castingRoles = {}
local hasSpellRules = false
local hasBuffRules = false
local playerRoles = {}
local mobRoles = {}
local needsTimer = false
local playerSpellRoles = {}
local mobSpellRoles = {}
local timerHandler = nil
local lastTarget = nil
local globalHandlerIds = {}
local runtimeHandlers = {}
local healthConditions = false
local combatOnlyConditions = false
local selectedOnlyConditions = false

local watchFields = { ally = "onAllies", enemy = "onEnemies", self = "onSelf" }
local creatorFields = { ally = "creatorAllies", enemy = "creatorEnemies", self = "creatorSelf" }
local castingFields = { ally = "castingAllies", enemy = "castingEnemies" }
local globalEventHandlers = {}

local function NowMs()
    return mission.GetPlayTimeMs()
end

local function VisibleName(value)
    return A.Strings.VisibleName(value)
end

local function IsUnit(id)
    return id ~= nil and SafeCall(object.IsExist, id) == true and SafeCall(object.IsUnit, id) == true
end

local function RoleOf(id)
    if id == avatarId then return "self" end
    return SafeCall(object.IsEnemy, id) == true and "enemy" or "ally"
end

local function MatchWatch(rule, unit)
    if not rule[watchFields[unit.role]] then return false end
    return (not rule.playersOnly or unit.player) and (not rule.mobsOnly or not unit.player)
end

local function MatchCreator(rule, buff)
    if rule.creatorSelf and rule.creatorAllies and rule.creatorEnemies then return true end
    return IsUnit(buff.creator) and rule[creatorFields[RoleOf(buff.creator)]] == true
end

local function RemainingSeconds(buff)
    if not buff or not buff.ends then return nil end
    return math.max(0, (buff.ends - NowMs()) / 1000)
end

local function FindBuff(unit, name, rule)
    local found = nil
    for _, buff in pairs(unit.buffs) do
        if buff.name == name and
            (not rule or MatchCreator(rule, buff)) and
            (not buff.ends or NowMs() < buff.ends) and
            (not found or found.stacks < buff.stacks) then
            found = buff
        end
    end
    return found
end

local function RuleMatches(rule, unit, skipCombine, cache)
    if rule.selectedOnly and avatar.GetTarget() ~= unit.id then
        return false
    end
    if rule.combatOnly then
        local inCombat
        if cache then
            if not cache.combatRead then
                cache.combatRead = true
                cache.combat = SafeCall(object.IsInCombat, unit.id)
            end
            inCombat = cache.combat
        else
            inCombat = SafeCall(object.IsInCombat, unit.id)
        end
        if inCombat ~= true then return false end
    end
    if rule.kind == "casting" then
        return true
    end
    if rule.healthBelow or rule.healthAbove then
        local health
        if cache then
            if not cache.healthRead then
                cache.healthRead = true
                cache.health = SafeCall(object.GetHealthInfo, unit.id)
            end
            health = cache.health
        else
            health = SafeCall(object.GetHealthInfo, unit.id)
        end
        local percent = nil
        if health then
            percent = tonumber(health.valuePercents)
            if not percent and health.limit and health.limit > 0 and health.value then
                percent = health.value / health.limit * 100
            end
        end
        if percent then
            if rule.healthBelow and not (percent < rule.healthPercent) then
                return false
            end
            if rule.healthAbove and not (percent > rule.healthAbovePercent) then
                return false
            end
        end
    end
    if rule.unlessEnabled then
        for _, name in ipairs(rule.unlessNames) do
            if FindBuff(unit, VisibleName(name)) then
                return false
            end
        end
    end
    if rule.kind == "buff" and rule.combine and not skipCombine then
        local any = false
        for _, name in ipairs(rule.combineNames) do
            local normalized = VisibleName(name)
            if normalized ~= "" then
                any = true
                local buff = FindBuff(unit, normalized)
                local seconds = buff and RemainingSeconds(buff)
                if not buff or (rule.combineSeconds > 0 and (not seconds or seconds < rule.combineSeconds)) then
                    return false
                end
            end
        end
        if not any then return false end
    end
    return true
end

local function MakeEvent(rule, unit, buff, expire)
    return {
        key = tostring(unit.id) .. ":" .. tostring(rule.id),
        unitId = unit.id,
        rule = rule,
        role = unit.role,
        unit = unit.name,
        texture = buff and buff.texture or nil,
        stacks = buff and buff.stacks or 0,
        seconds = buff and RemainingSeconds(buff) or 0,
        expire = expire == true,
    }
end

local function TriggerRule(rule, unit, buff, expire)
    if not A.Display then return false end
    if rule.repeatSeconds == 0 then
        return A.Display.Show(MakeEvent(rule, unit, buff, expire), false, false)
    end
    local now = NowMs()
    local last = unit.seen[rule.id]
    local muted = last ~= nil and (now - last) < rule.repeatSeconds * 1000
    local shown = A.Display.Show(MakeEvent(rule, unit, buff, expire), false, muted)
    if shown and not muted then
        unit.seen[rule.id] = now
    end
    return shown
end

local function UpdateBuffEntry(unit, buffId, info)
    info = info or SafeCall(object.GetBuffInfo, buffId)
    local name = nil
    if info then
        name = VisibleName(info.name)
    end
    if not info or not name or name == "" or not trackedBuffNames[name] then
        unit.buffs[buffId] = nil
        return false
    end
    local remainingMs = tonumber(info.remainingMs) or 0
    unit.buffs[buffId] = {
        name = name,
        stacks = math.max(1, tonumber(info.stackCount) or 1),
        ends = remainingMs > 0 and (NowMs() + remainingMs) or nil,
        creator = A.BuffSource(info),
        texture = info.texture,
    }
    return true
end

local function ClearUnitWatch(unit, keepDisplay)
    for _, hook in ipairs(unit.hooks) do
        pcall(common.UnRegisterEventHandler, hook.fn, hook.name, hook.filter)
    end
    unit.hooks = {}
    unit.buffWatch = false
    unit.spellWatch = false
    unit.buffs = {}
    unit.states = {}
    unit.seen = {}
    if not keepDisplay and A.Display then
        A.Display.RemoveUnit(unit.id)
    end
end

local function InitUnitMeta(unit)
    unit.role = RoleOf(unit.id)
    unit.player = SafeCall(A.IsPlayer, unit.id) == true
    unit.name = A.Text(SafeCall(object.GetName, unit.id))
end

local function UpdateUnitBuffs(unit, selectedOnlyMode)
    if not active or not IsUnit(unit.id) then return end
    local cache = nil
    if healthConditions or combatOnlyConditions then cache = {} end
    for _, rule in ipairs(activeRules) do
        if rule.kind == "buff" then
            local eligible = (not selectedOnlyMode) or rule.selectedOnly
            if eligible and MatchWatch(rule, unit) then
                local state = unit.states[rule.id]
                local buff = FindBuff(unit, buffNameByRule[rule], rule)
                if buff then
                    if not state then
                        state = {}
                        unit.states[rule.id] = state
                    end
                    local seconds = RemainingSeconds(buff)
                    if rule.minStacksEnabled and buff.stacks < rule.stacks then
                        state.fired = false
                    end
                    local canTrigger = rule.persistent or not rule.remainingEnabled or
                        (seconds ~= nil and seconds <= rule.seconds)
                    local conditionOk = canTrigger and RuleMatches(rule, unit, false, cache)
                    if rule.appears and conditionOk and not state.fired then
                        state.fired = TriggerRule(rule, unit, buff, false)
                    end
                    if rule.persistent and A.Display then
                        local event = MakeEvent(rule, unit, buff, false)
                        if conditionOk and rule.appears then
                            if not state.fired or (rule.textEnabled and not A.Display.Update(event)) then
                                state.fired = TriggerRule(rule, unit, buff, false)
                            end
                        else
                            A.Display.Remove(event.key)
                            state.fired = false
                        end
                    end
                    state.last = buff
                    state.present = true
                else
                    if rule.persistent and A.Display then
                        A.Display.Remove(tostring(unit.id) .. ":" .. tostring(rule.id))
                    end
                    if state and state.present and rule.expires and RuleMatches(rule, unit, true, cache) then
                        TriggerRule(rule, unit, state.last, true)
                    end
                    unit.states[rule.id] = nil
                end
            elseif eligible then
                local state = unit.states[rule.id]
                if state then
                    if rule.persistent and A.Display then
                        A.Display.Remove(tostring(unit.id) .. ":" .. tostring(rule.id))
                    end
                    if state.present and rule.expires and RuleMatches(rule, unit, true, cache) then
                        TriggerRule(rule, unit, state.last, true)
                    end
                    unit.states[rule.id] = nil
                end
            end
        end
    end
end

local function ProcessSpellEvent(unitId, spellId, abilityName)
    local unit = units[unitId]
    if not active or not hasSpellRules or not unit then return end
    local roleMap = unit.player and playerSpellRoles or mobSpellRoles
    if not roleMap[unit.role] then return end
    local spellName = VisibleName(abilityName)
    if spellName == "" and spellId then
        local desc = SafeCall(spellLib.GetDescription, spellId)
        if desc then
            spellName = VisibleName(desc.name)
        end
    end
    local rules = spellRulesByName[spellName]
    if not rules or not IsUnit(unitId) then return end
    local now = nil
    for _, rule in ipairs(rules) do
        if MatchWatch(rule, unit) and RuleMatches(rule, unit, false) then
            local repeatEnabled = rule.repeatSeconds > 0
            if repeatEnabled and not now then now = NowMs() end
            local seen = nil
            if repeatEnabled then seen = unit.seen[rule.id] end
            if not seen or (now - seen) >= rule.repeatSeconds * 1000 then
                if repeatEnabled then unit.seen[rule.id] = now end
                local event = MakeEvent(rule, unit, nil, false)
                event.spellId = spellId
                if A.Display then A.Display.Show(event, false) end
            end
        end
    end
end

local function ProcessCasting(unit, rules, castName, spellId, duration, progress)
    if not unit or not rules or not duration or duration <= 0 or progress < 0 or duration <= progress then
        return
    end
    local castStart = NowMs() - progress
    if unit.castName == castName and unit.castStart == castStart then return end
    unit.castStart = castStart
    unit.castName = castName
    for _, rule in ipairs(rules) do
        if rule[castingFields[unit.role]] and RuleMatches(rule, unit, false) then
            local event = MakeEvent(rule, unit, nil, false)
            event.spellId = spellId
            event.seconds = (duration - progress) / 1000
            if A.Display then A.Display.Show(event, false) end
        end
    end
end

local function ProcessCastStart(casterId, action)
    local unit = units[casterId]
    if not unit then return end
    if casterId == avatarId then return end
    if unit.player then return end
    if not castingRoles[unit.role] then return end
    if not action or not action.duration or action.duration <= 0 then return end
    local castName = VisibleName(action.name)
    if castName == "" and action.spellId then
        local desc = SafeCall(spellLib.GetDescription, action.spellId)
        if desc then
            castName = VisibleName(desc.name)
        end
    end
    ProcessCasting(unit, castingRulesByName[castName], castName, action.spellId, action.duration, action.progress or 0)
end

local function AnyRuleUsesBuff(unit)
    if not hasBuffRules then return false end
    for _, rule in ipairs(activeRules) do
        if MatchWatch(rule, unit) and (rule.kind == "buff" or (rule.kind == "spell" and rule.unlessEnabled)) then
            return true
        end
    end
    return false
end

local SyncTimer

local function SetupUnitWatchers(unit, forceReset)
    local wantBuffWatch = AnyRuleUsesBuff(unit)
    if unit.buffWatch == wantBuffWatch and unit.spellWatch == hasSpellRules then
        if forceReset and wantBuffWatch then
            unit.buffs = {}
            for _, buffId in pairs(SafeCall(object.GetBuffs, unit.id) or {}) do
                UpdateBuffEntry(unit, buffId)
            end
        end
        if wantBuffWatch then
            UpdateUnitBuffs(unit)
        end
        return
    end

    local oldStates = unit.states
    local oldSeen = unit.seen
    ClearUnitWatch(unit, true)
    unit.states = oldStates
    unit.seen = oldSeen
    unit.spellWatch = hasSpellRules
    unit.buffWatch = wantBuffWatch

    local function addHook(eventName, filter, fn)
        unit.hooks[#unit.hooks + 1] = {
            name = eventName,
            filter = filter,
            fn = A.On(eventName, fn, filter),
        }
    end

    if wantBuffWatch or hasSpellRules then
        addHook("EVENT_OBJECT_BUFF_ADDED", { objectId = unit.id }, function(event)
            if not hasSpellRules and event.buffName and not trackedBuffNames[VisibleName(event.buffName)] then
                return
            end
            local info = SafeCall(object.GetBuffInfo, event.buffId)
            if hasSpellRules and info then
                local casterId = A.BuffSource(info)
                local casterUnit = casterId and units[casterId]
                if not casterId or (casterUnit and (casterUnit.player and playerSpellRoles or mobSpellRoles)[casterUnit.role]) then
                    local sourceId, spellId = A.BuffSource(info, event.buffId)
                    ProcessSpellEvent(sourceId, spellId)
                end
            end
            if wantBuffWatch and UpdateBuffEntry(unit, event.buffId, info) then
                UpdateUnitBuffs(unit)
                SyncTimer()
            end
        end)
    end

    if wantBuffWatch then
        addHook("EVENT_OBJECT_BUFF_REMOVED", { objectId = unit.id }, function(event)
            if unit.buffs[event.buffId] then
                unit.buffs[event.buffId] = nil
                UpdateUnitBuffs(unit)
                SyncTimer()
            end
        end)
        addHook("EVENT_OBJECT_BUFF_CHANGED", { objectId = unit.id }, function() end)
        for _, buffId in pairs(SafeCall(object.GetBuffs, unit.id) or {}) do
            UpdateBuffEntry(unit, buffId)
        end
        UpdateUnitBuffs(unit)
    end

    if hasSpellRules then
        addHook("EVENT_UNIT_DAMAGE_RECEIVED", { targetId = unit.id }, function(event)
            if event.damageSource == ENUM_DamageSource_SPELL or event.damageSource == "DamageSource_SPELL" then
                ProcessSpellEvent(event.sourceId or event.source, event.spellId, event.ability)
            end
        end)
        addHook("EVENT_UNIT_HEAL_RECEIVED", { targetId = unit.id }, function(event)
            ProcessSpellEvent(event.sourceId or event.healerId, event.spellId)
        end)
    end
end

local function AddUnit(id)
    if units[id] or not IsUnit(id) then return end
    local unit = {
        id = id,
        hooks = {},
        buffs = {},
        states = {},
        seen = {},
    }
    units[id] = unit
    InitUnitMeta(unit)
    SetupUnitWatchers(unit, true)
end

local function RemoveUnit(id)
    local unit = units[id]
    if unit then
        ClearUnitWatch(unit)
        units[id] = nil
    end
end

local function OnSecondTimer()
    local now = NowMs()
    for _, unit in pairs(units) do
        if unit.buffWatch and next(unit.buffs) then
            for buffId, buff in pairs(unit.buffs) do
                if buff.ends and buff.ends <= now then
                    unit.buffs[buffId] = nil
                end
            end
            UpdateUnitBuffs(unit)
        end
    end
    SyncTimer()
end

SyncTimer = function()
    local needTimer = false
    if needsTimer then
        for _, unit in pairs(units) do
            if unit.buffWatch and next(unit.buffs) then
                needTimer = true
                break
            end
        end
    end
    if needTimer and not timerHandler then
        timerHandler = A.On("EVENT_SECOND_TIMER", OnSecondTimer)
    elseif not needTimer and timerHandler then
        common.UnRegisterEventHandler(timerHandler, "EVENT_SECOND_TIMER")
        timerHandler = nil
    end
end

local function Cleanup(preservePanels)
    active = false
    local ids = {}
    for id in pairs(units) do ids[#ids + 1] = id end
    for _, id in ipairs(ids) do
        RemoveUnit(id)
    end
    for _, hook in ipairs(runtimeHandlers) do
        pcall(common.UnRegisterEventHandler, hook.fn, hook.name)
    end
    runtimeHandlers = {}
    for eventName, handler in pairs(globalHandlerIds) do
        pcall(common.UnRegisterEventHandler, handler, eventName)
    end
    globalHandlerIds = {}
    selectedOnlyConditions = false
    combatOnlyConditions = false
    healthConditions = false
    if timerHandler then
        pcall(common.UnRegisterEventHandler, timerHandler, "EVENT_SECOND_TIMER")
        timerHandler = nil
    end
    if A.Display then
        A.Display.Clear(preservePanels == true)
    end
    castingRoles = {}
    castingRulesByName = {}
    avatarId = nil
    lastTarget = nil
    buffNameByRule = {}
    spellRulesByName = {}
    trackedBuffNames = {}
    activeRules = {}
    hasBuffRules = false
    hasSpellRules = false
    needsTimer = false
    mobRoles = {}
    playerRoles = {}
    playerSpellRoles = {}
    mobSpellRoles = {}
end

local function SyncGlobalHandlers()
    lastTarget = SafeCall(avatar.GetTarget)
    local wanted = {
        EVENT_MOB_ACTION_PROGRESS_START = castingRoles.ally or castingRoles.enemy,
        EVENT_OBJECT_BUFFS_ELEMENT_CHANGED = hasBuffRules,
        EVENT_OBJECTS_HEALTH_CHANGED = healthConditions,
        EVENT_OBJECT_COMBAT_STATUS_CHANGED = combatOnlyConditions,
        EVENT_AVATAR_TARGET_CHANGED = selectedOnlyConditions,
    }
    for eventName, fn in pairs(globalEventHandlers) do
        if wanted[eventName] and not globalHandlerIds[eventName] then
            globalHandlerIds[eventName] = A.On(eventName, fn)
        elseif not wanted[eventName] and globalHandlerIds[eventName] then
            pcall(common.UnRegisterEventHandler, globalHandlerIds[eventName], eventName)
            globalHandlerIds[eventName] = nil
        end
    end
end

globalEventHandlers.EVENT_MOB_ACTION_PROGRESS_START = function(event)
    if event.id ~= avatarId then
        ProcessCastStart(event.id, event)
    end
end

globalEventHandlers.EVENT_OBJECT_BUFFS_ELEMENT_CHANGED = function(event)
    local changedAny = false
    for objectId, changed in pairs(event.objects or {}) do
        local unit = units[objectId]
        if unit and unit.buffWatch then
            local unitChanged = false
            for buffId in pairs(changed) do
                local buff = unit.buffs[buffId]
                if buff then
                    changedAny = true
                    unitChanged = true
                    if IsUnit(objectId) and SafeCall(object.IsValidBuff, buffId) == true and SafeCall(object.GetBuffDynamicInfo, buffId) then
                        local dynamic = SafeCall(object.GetBuffDynamicInfo, buffId)
                        if dynamic then
                            local remainingMs = tonumber(dynamic.remainingMs) or 0
                            buff.ends = remainingMs > 0 and (NowMs() + remainingMs) or nil
                            buff.stacks = math.max(1, tonumber(dynamic.stackCount) or 1)
                        end
                    else
                        unit.buffs[buffId] = nil
                    end
                end
            end
            if unitChanged then
                UpdateUnitBuffs(unit)
            end
        end
    end
    if changedAny then
        SyncTimer()
    end
end

globalEventHandlers.EVENT_OBJECTS_HEALTH_CHANGED = function(event)
    for _, id in pairs(event) do
        local unit = units[id]
        if unit then
            UpdateUnitBuffs(unit)
        end
    end
end

globalEventHandlers.EVENT_OBJECT_COMBAT_STATUS_CHANGED = function(event)
    local id = event.objectId or event.unitId
    local unit = units[id]
    if unit then
        UpdateUnitBuffs(unit)
    end
end

globalEventHandlers.EVENT_AVATAR_TARGET_CHANGED = function()
    local newTarget = SafeCall(avatar.GetTarget)
    local oldTarget = lastTarget
    lastTarget = newTarget
    if newTarget == oldTarget then return end
    local oldUnit = oldTarget and units[oldTarget]
    if oldUnit then
        UpdateUnitBuffs(oldUnit, true)
    end
    local newUnit = newTarget and units[newTarget]
    if newUnit then
        UpdateUnitBuffs(newUnit, true)
    end
end

local function Startup()
    active = true
    avatarId = avatar.GetId()
    local function addEvent(name, fn)
        runtimeHandlers[#runtimeHandlers + 1] = {
            name = name,
            fn = A.On(name, fn),
        }
    end
    addEvent("EVENT_UNITS_CHANGED", function(event)
        for _, id in pairs(event.despawned or {}) do
            RemoveUnit(id)
        end
        for _, id in pairs(event.spawned or {}) do
            AddUnit(id)
        end
        SyncTimer()
    end)
    SyncGlobalHandlers()
    addEvent("EVENT_UNIT_RELATION_CHANGED", function(event)
        local id = event.unitId or event.objectId
        local unit = units[id]
        if unit then
            InitUnitMeta(unit)
            SetupUnitWatchers(unit, false)
            UpdateUnitBuffs(unit)
            SyncTimer()
        end
    end)
    addEvent("EVENT_OBJECT_NAME_CHANGED", function(event)
        local unit = units[event.objectId]
        if unit then
            InitUnitMeta(unit)
        end
    end)
    AddUnit(avatarId)
    for _, id in pairs(SafeCall(avatar.GetUnitList) or {}) do
        AddUnit(id)
    end
    SyncTimer()
end

function A.Configure(force, changedRule)
    local settings = A.Settings()
    if A.unloading or not settings or not settings.enabled or not avatar.IsExist() then
        Cleanup()
        return
    end
    local watchedNamesChanged = false
    if force then
        if changedRule and A.Display then
            A.Display.RemoveRule(changedRule.id)
        end
        local oldTracked = trackedBuffNames
        castingRoles = {}
        castingRulesByName = {}
        buffNameByRule = {}
        spellRulesByName = {}
        trackedBuffNames = {}
        activeRules = {}
        hasSpellRules = false
        hasBuffRules = false
        needsTimer = false
        playerRoles = {}
        mobRoles = {}
        playerSpellRoles = {}
        mobSpellRoles = {}
        selectedOnlyConditions = false
        combatOnlyConditions = false
        healthConditions = false
        local panelEnabled = {}
        for _, panel in ipairs(settings.panels) do
            panelEnabled[panel.id] = panel.enabled ~= false
        end
        for _, rule in ipairs(settings.rules) do
            local ruleName = VisibleName(rule.matchName)
            if rule.enabled and (rule.textEnabled or rule.sound) and panelEnabled[rule.panelId] and
                (rule.kind ~= "casting" or rule.castingAllies or rule.castingEnemies) and
                ruleName ~= "" then
                activeRules[#activeRules + 1] = rule
                if rule.kind == "casting" then
                    castingRulesByName[ruleName] = castingRulesByName[ruleName] or {}
                    table.insert(castingRulesByName[ruleName], rule)
                    castingRoles.ally = castingRoles.ally or rule.castingAllies
                    castingRoles.enemy = castingRoles.enemy or rule.castingEnemies
                elseif rule.kind == "spell" then
                    spellRulesByName[ruleName] = spellRulesByName[ruleName] or {}
                    table.insert(spellRulesByName[ruleName], rule)
                    hasSpellRules = true
                    for role, field in pairs(watchFields) do
                        if rule[field] then
                            if not rule.mobsOnly then
                                playerSpellRoles[role] = true
                                playerRoles[role] = true
                            end
                            if not rule.playersOnly then
                                mobSpellRoles[role] = true
                                mobRoles[role] = true
                            end
                        end
                    end
                else
                    healthConditions = healthConditions or rule.healthBelow or rule.healthAbove
                    combatOnlyConditions = combatOnlyConditions or rule.combatOnly
                    selectedOnlyConditions = selectedOnlyConditions or rule.selectedOnly
                    buffNameByRule[rule] = ruleName
                    trackedBuffNames[ruleName] = true
                    hasBuffRules = true
                    if rule.remainingEnabled or rule.persistent or (rule.combine and rule.combineSeconds > 0) then
                        needsTimer = true
                    end
                end
                if rule.kind ~= "casting" and rule.unlessEnabled then
                    for _, name in ipairs(rule.unlessNames) do
                        local normalized = VisibleName(name)
                        trackedBuffNames[normalized] = true
                        hasBuffRules = true
                    end
                end
                if rule.kind == "buff" and rule.combine then
                    for _, name in ipairs(rule.combineNames) do
                        local normalized = VisibleName(name)
                        if normalized ~= "" then
                            trackedBuffNames[normalized] = true
                            hasBuffRules = true
                        end
                    end
                end
            end
        end

        for name in pairs(trackedBuffNames) do
            if not oldTracked[name] then watchedNamesChanged = true; break end
        end
        if not watchedNamesChanged then
            for name in pairs(oldTracked) do
                if not trackedBuffNames[name] then watchedNamesChanged = true; break end
            end
        end

        local activeIds = {}
        for _, rule in ipairs(activeRules) do
            activeIds[rule.id] = true
        end
        for _, unit in pairs(units) do
            for id in pairs(unit.states) do
                if not activeIds[id] or changedRule == nil or (changedRule and changedRule.id == id) then
                    unit.states[id] = nil
                end
            end
            for id in pairs(unit.seen) do
                if not activeIds[id] or changedRule == nil or (changedRule and changedRule.id == id) then
                    unit.seen[id] = nil
                end
            end
        end
    end

    if #activeRules == 0 then
        Cleanup(true)
        if A.Display then A.Display.Sync() end
        return
    end

    if not active then
        Startup()
    elseif force then
        SyncGlobalHandlers()
        for _, unit in pairs(units) do
            SetupUnitWatchers(unit, watchedNamesChanged)
        end
        SyncTimer()
    end
    if A.Display then A.Display.Sync() end
end

function A.GetState()
    return {
        active = active,
        units = units,
        rules = activeRules,
        avatarId = avatarId,
        castingRoles = castingRoles,
        trackedBuffNames = trackedBuffNames,
        spellRules = spellRulesByName,
        playerSpellRoles = playerSpellRoles,
        mobSpellRoles = mobSpellRoles,
        healthConditions = healthConditions,
        combatOnlyConditions = combatOnlyConditions,
        selectedOnlyConditions = selectedOnlyConditions,
    }
end

A.On("EVENT_AVATAR_CREATED", function()
    Cleanup()
    A.Configure(true)
end)

for _, eventName in ipairs({ "EVENT_AVATAR_CLIENT_ZONE_CHANGED", "EVENT_AVATAR_MAP_CHANGED" }) do
    A.On(eventName, function()
        if active then
            Cleanup()
            A.Configure(true)
        end
    end)
end

A.On("EVENT_DISCONNECT", function()
    Cleanup()
end)

A.OnUnload("AlertsRuntime", function()
    Cleanup()
end)
