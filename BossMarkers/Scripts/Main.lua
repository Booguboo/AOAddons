-- BossMarkers: bootstrap, events and integration with BooAddonsCore.

local Core = BooAddonsCore
local Common = BMCommon
local Locale = BMLocale
local ADDON_NAME = "BossMarkers"
local TAB_ID = "bossmarkers"
local Try = Common.Try

local state = {
    initialized = false,
    uiRebuildToken = nil,
}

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

-- Core / game events --------------------------------------------------------

local function RegisterTab()
    Core.RegisterTab({
        id = TAB_ID,
        owner = common.GetAddonSysName(),
        titleRu = "BossMarkers",
        titleEn = "BossMarkers",
        order = 20,
    })
end

local function SetLanguage(language)
    if language ~= "ru" and language ~= "en" then return end
    Locale.SetLanguage(language)
    BMUI.SetLanguage(language)
    BMDialogs.SetLanguage(language)
    BMActions.SetLanguage()
    BMQuickMenu.SetLanguage(language)
end

local function TryLegacyActivation()
    if not avatar.IsExist() then return nil end
    local zoneKey = BMZone.GetKey()
    if not zoneKey then return nil end
    local elementId = BMStorage.ActivateLegacyForZone(zoneKey)
    if elementId then
        BMUI.RefreshElements(elementId)
    end
    return elementId
end

local function OnCoreReady(params)
    if type(params) == "table" and type(params.language) == "string" then
        SetLanguage(params.language)
    end
    BMUI.OnCoreReady(params)
    Common.LogInfo("core ready event received, registering tab")
    RegisterTab()
end

local function OnTabReady(params)
    if type(params) ~= "table" or params.id ~= TAB_ID then return end
    if type(params.language) == "string" then
        SetLanguage(params.language)
    end
    BMUI.OnTabReady(params)
end

local function OnLanguageChanged(params)
    if type(params) == "table" and type(params.language) == "string" then
        SetLanguage(params.language)
    end
end

local function OnLayout(params)
    BMUI.OnLayout(params)
end

local function OnAvatarCreated()
    TryLegacyActivation()
    BMMarkers.ResetRetry()
    BMMarkers.ScheduleRefresh(250)
end

local function OnZoneChanged()
    TryLegacyActivation()
    BMMarkers.ResetRetry()
    BMMarkers.ScheduleRefresh(150)
end

local function OnUiReloaded()
    BMActions.ResetUi()
    BMMarkers.ResetUi()
    BMUI.ResetUi()
    BMQuickMenu.ResetUi()
    BMDialogs.ResetUi()

    local token = {}
    state.uiRebuildToken = token
    common.DelayedCall(350, function()
        if state.uiRebuildToken == token then
            state.uiRebuildToken = nil
            BMUI.Rebuild()
        end
    end)
    BMMarkers.ScheduleRefresh(300)
end

local function OnShareEsc()
    BMActions.HideSharePanel()
end

local function Init()
    if state.initialized then return end
    state.initialized = true

    if BooAddonsCore == nil then
        Common.LogError("BooAddonsCore global is missing; BossMarkers requires BooAddonsCore")
        return
    end

    local language = GetCoreLanguage()
    Locale.SetLanguage(language)
    BMStorage.Load()
    BMSettings.Load()
    BMMarkers.Init()
    BMDialogs.Init()
    BMDialogs.SetLanguage(language)
    BMDialogs.SetHandlers({
        onAccept = BMActions.OnSharedAccept,
        onLoadExisting = BMActions.OnSharedLoadExisting,
        onOverwrite = BMActions.OnSharedOverwrite,
        onSaveAs = BMActions.OnSharedSaveAs,
        getSaveAsDefault = BMActions.OnSharedSaveAsDefault,
    })
    BMUI.Init({
        onCreate = function(name)
            return BMActions.SaveCurrent(name, "UI")
        end,
        onRename = BMActions.RenameElement,
        onLoad = BMActions.LoadElement,
        onClear = BMActions.ClearCurrentMarkers,
        onDraft = BMActions.GoToDraft,
        onToggleMarker = BMActions.ToggleElementMarker,
        onDeleteMarker = BMActions.DeleteElementMarker,
        onDelete = BMActions.DeleteElement,
        onShare = BMActions.ShareElement,
    })
    BMUI.SetLanguage(language)
    BMQuickMenu.Init({
        onMarker = BMActions.ToggleMarkerAtAvatar,
        onSave = BMActions.SaveCurrentFromQuickMenu,
        onShare = BMActions.ShareCurrentFromQuickMenu,
    })
    BMQuickMenu.SetLanguage(language)

    pcall(common.RegisterEventHandler, OnCoreReady, Core.EVENTS.CORE_READY)
    pcall(common.RegisterEventHandler, OnTabReady, Core.EVENTS.TAB_READY)
    pcall(common.RegisterEventHandler, OnLanguageChanged, Core.EVENTS.LANGUAGE_CHANGED)
    pcall(common.RegisterEventHandler, OnLayout, Core.EVENTS.LAYOUT)
    pcall(common.RegisterEventHandler, BMCommands.Handle, "EVENT_UNKNOWN_SLASH_COMMAND")
    pcall(common.RegisterEventHandler, BMActions.OnChatMessage, "EVENT_CHAT_MESSAGE")
    pcall(common.RegisterEventHandler, OnAvatarCreated, "EVENT_AVATAR_CREATED")
    pcall(common.RegisterEventHandler, OnZoneChanged, "EVENT_AVATAR_CLIENT_ZONE_CHANGED")
    pcall(common.RegisterEventHandler, OnZoneChanged, "EVENT_AVATAR_ZONE_CHANGED")
    pcall(common.RegisterEventHandler, OnZoneChanged, "EVENT_AVATAR_MAP_INFO_AVAILABLE")
    pcall(common.RegisterEventHandler, OnZoneChanged, "EVENT_AVATAR_MAP_CHANGED")
    pcall(common.RegisterEventHandler, OnUiReloaded, "EVENT_UI_RELOADED")
    pcall(common.RegisterReactionHandler, OnShareEsc, "BossMarkersShareEsc")

    RegisterTab()
    TryLegacyActivation()
    if avatar.IsExist() then
        BMMarkers.ResetRetry()
        BMMarkers.ScheduleRefresh(250)
    end

    Common.LogInfo("initialized v2 language=" .. tostring(Locale.GetLanguage())
        .. " elements=" .. tostring(#BMStorage.ListElements()))
end

Init()
