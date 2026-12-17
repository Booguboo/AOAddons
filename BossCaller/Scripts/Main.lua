-- BossCaller: BooAddonsCore module bootstrap and event wiring.

local Core = BooAddonsCore
local Common = BCCommon
local Locale = BCLocale
local Settings = BCSettings
local Panel = BCPanel
local FightPanel = BCFightPanel
local Encounter = BCEncounter
local UI = BCUI
local ADDON_NAME = "BossCaller"
local TAB_ID = "bosscaller"
local Try = Common.Try

local state = {
    initialized = false,
    uiRebuildToken = nil,
    avatarId = nil,
    inCombat = false,
    combatStartMs = nil,
}

local function NowMs()
    local value = Try(function()
        return mission.GetPlayTimeMs()
    end)
    if type(value) == "number" then
        return value
    end
    return nil
end

local function UpdateCombatTimer()
    if not state.inCombat then return end
    local now = NowMs()
    if not now then return end
    if not state.combatStartMs then
        state.combatStartMs = now
    end
    local elapsed = math.max(0, now - state.combatStartMs)
    FightPanel.SetTimerSeconds(elapsed / 1000)
end

local function StartCombatTimer()
    if state.inCombat and state.combatStartMs then
        UpdateCombatTimer()
        return
    end
    state.inCombat = true
    state.combatStartMs = NowMs()
    FightPanel.SetTimerSeconds(0)
    Encounter.StartFight()
end

local function StopCombatTimer()
    state.inCombat = false
    state.combatStartMs = nil
    FightPanel.ResetTimer()
    Encounter.StopFight()
end

local function GetCoreLanguage()
    local cfg = Try(function()
        return userMods.GetGlobalConfigSection("BooAddonsCore_Settings")
    end)
    local language = type(cfg) == "table" and cfg.language or nil
    if language ~= "ru" and language ~= "en" then
        local locale = Try(function()
            return common.GetLocale()
        end)
        language = (locale == "ru") and "ru" or "en"
    end
    return language
end

local function RegisterTab()
    Core.RegisterTab({
        id = TAB_ID,
        owner = common.GetAddonSysName(),
        titleRu = "BossCaller",
        titleEn = "BossCaller",
        order = 30,
    })
end

local function SetLanguage(language)
    if language ~= "ru" and language ~= "en" then return end
    Locale.SetLanguage(language)
    Panel.UpdateTexts()
    FightPanel.UpdateTexts()
    UI.SetLanguage(language)
end

local function OnCoreReady(params)
    if type(params) == "table" and type(params.language) == "string" then
        SetLanguage(params.language)
    end
    Common.LogInfo("core ready event received, registering tab")
    RegisterTab()
end

local function OnTabReady(params)
    if type(params) ~= "table" or params.id ~= TAB_ID then return end
    if type(params.language) == "string" then
        SetLanguage(params.language)
    end
    UI.OnTabReady(params)
end

local function OnTabChanged(params)
    UI.OnTabChanged(params)
end

local function OnLanguageChanged(params)
    if type(params) == "table" and type(params.language) == "string" then
        SetLanguage(params.language)
    end
end

local function OnLayout(params)
    UI.OnLayout(params)
end

local function OnCombatChanged(params)
    if type(params) ~= "table" then return end
    if state.avatarId == nil or params.objectId ~= state.avatarId then return end
    if params.inCombat == true then
        if not state.inCombat then
            StartCombatTimer()
        end
    elseif state.inCombat then
        StopCombatTimer()
    end
end

local function OnSecondTimer()
    if state.inCombat then
        UpdateCombatTimer()
    end
end

local function OnAvatarCreated()
    local avatarId = Try(function() return avatar.GetId() end)
    state.avatarId = avatarId
    if not avatarId then
        StopCombatTimer()
        return
    end
    local inCombat = Try(function()
        return object.IsInCombat(avatarId)
    end) == true
    if inCombat then
        if not state.inCombat then
            StartCombatTimer()
        end
    else
        StopCombatTimer()
    end
end

local function OnZoneChanged()
    if not state.avatarId then return end
    local inCombat = Try(function()
        return object.IsInCombat(state.avatarId)
    end) == true
    if not inCombat and state.inCombat then
        StopCombatTimer()
    end
    Encounter.OnZoneChanged()
end

local function OnUiReloaded()
    local fightVisible = FightPanel.IsPositioning() or Settings.GetFightWindowVisible()
    Panel.ResetUi()
    FightPanel.ResetUi()
    UI.ResetUi()
    local token = {}
    state.uiRebuildToken = token
    common.DelayedCall(350, function()
        if state.uiRebuildToken ~= token then return end
        state.uiRebuildToken = nil
        Panel.UpdateTexts()
        FightPanel.UpdateTexts()
        UI.Rebuild()
        if fightVisible then
            FightPanel.SetPositioning(true)
            UI.SetFightPositioning(true)
        end
        if state.inCombat then
            UpdateCombatTimer()
        end
    end)
end

local function Init()
    if state.initialized then return end
    state.initialized = true

    if BooAddonsCore == nil then
        Common.LogError("BooAddonsCore global is missing; BossCaller requires BooAddonsCore")
        return
    end

    local language = GetCoreLanguage()
    Locale.SetLanguage(language)
    UI.Init()
    Encounter.Init()
    UI.SetLanguage(language)
    Panel.UpdateTexts()
    FightPanel.UpdateTexts()

    pcall(common.RegisterEventHandler, OnCoreReady, Core.EVENTS.CORE_READY)
    pcall(common.RegisterEventHandler, OnTabReady, Core.EVENTS.TAB_READY)
    pcall(common.RegisterEventHandler, OnTabChanged, Core.EVENTS.TAB_CHANGED)
    pcall(common.RegisterEventHandler, OnLanguageChanged, Core.EVENTS.LANGUAGE_CHANGED)
    pcall(common.RegisterEventHandler, OnLayout, Core.EVENTS.LAYOUT)
    pcall(common.RegisterEventHandler, OnUiReloaded, "EVENT_UI_RELOADED")
    pcall(common.RegisterEventHandler, OnCombatChanged, "EVENT_OBJECT_COMBAT_STATUS_CHANGED")
    pcall(common.RegisterEventHandler, OnSecondTimer, "EVENT_SECOND_TIMER")
    pcall(common.RegisterEventHandler, OnAvatarCreated, "EVENT_AVATAR_CREATED")
    pcall(common.RegisterEventHandler, OnZoneChanged, "EVENT_AVATAR_CLIENT_ZONE_CHANGED")

    if Settings.GetFightWindowVisible() then
        FightPanel.SetPositioning(true)
    end

    local avatarId = Try(function() return avatar.GetId() end)
    if avatarId then
        state.avatarId = avatarId
        local inCombat = Try(function()
            return object.IsInCombat(avatarId)
        end) == true
        if inCombat then
            StartCombatTimer()
        end
    end

    RegisterTab()

    Common.LogInfo("initialized v2 language=" .. tostring(Locale.GetLanguage()))
end

Init()
