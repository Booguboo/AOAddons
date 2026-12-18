-- BossMarkersV1: standalone bootstrap and game events (no BooAddonsCore dependency).

local Common = BMCommon
local Locale = BMLocale
local ADDON_NAME = "BossMarkersV1"

local state = {
    initialized = false,
    uiRebuildToken = nil,
}

local function SetLanguage(language)
    if language ~= "ru" and language ~= "en" then return end
    Locale.SetLanguage(language)
    BMUI.SetLanguage(language)
    BMDialogs.SetLanguage(language)
    BMActions.SetLanguage()
    BMQuickMenu.SetLanguage(language)
end

local function ToggleLanguage()
    local current = Locale.GetLanguage()
    local nextLanguage = current == "ru" and "en" or "ru"
    BMSettings.SetLanguage(nextLanguage)
    SetLanguage(nextLanguage)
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

local function OnAvatarCreated()
    TryLegacyActivation()
    BMMarkers.ResetRetry()
    BMMarkers.ScheduleRefresh(250)
    BMQuickMenu.Refresh()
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
    BMMarkers.ScheduleRefresh(300)
end

local function OnShareEsc()
    BMActions.HideSharePanel()
end

local function Init()
    if state.initialized then return end
    state.initialized = true

    BMStorage.Load()
    local _, _, language = BMSettings.Load()
    if language ~= "ru" and language ~= "en" then language = "ru" end
    Locale.SetLanguage(language)
    BMUIKit.Init()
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
        onSaveCurrent = function(name)
            return BMActions.SaveCurrent(name, "Quick")
        end,
        onToggleLanguage = ToggleLanguage,
    })
    BMUI.SetLanguage(language)
    BMQuickMenu.Init({
        onMarker = BMActions.ToggleMarkerAtAvatar,
        onSave = function()
            BMUI.PromptSaveCurrent()
        end,
        onShare = BMActions.ShareCurrentFromQuickMenu,
        onMenu = function()
            BMQuickMenu.Close()
            BMUI.Open()
        end,
    })
    BMQuickMenu.SetLanguage(language)

    pcall(common.RegisterEventHandler, BMCommands.Handle, "EVENT_UNKNOWN_SLASH_COMMAND")
    pcall(common.RegisterEventHandler, BMActions.OnChatMessage, "EVENT_CHAT_MESSAGE")
    pcall(common.RegisterEventHandler, OnAvatarCreated, "EVENT_AVATAR_CREATED")
    pcall(common.RegisterEventHandler, OnZoneChanged, "EVENT_AVATAR_CLIENT_ZONE_CHANGED")
    pcall(common.RegisterEventHandler, OnZoneChanged, "EVENT_AVATAR_ZONE_CHANGED")
    pcall(common.RegisterEventHandler, OnZoneChanged, "EVENT_AVATAR_MAP_INFO_AVAILABLE")
    pcall(common.RegisterEventHandler, OnZoneChanged, "EVENT_AVATAR_MAP_CHANGED")
    pcall(common.RegisterEventHandler, OnUiReloaded, "EVENT_UI_RELOADED")
    pcall(common.RegisterReactionHandler, OnShareEsc, "BossMarkersShareEsc")

    TryLegacyActivation()
    if avatar.IsExist() then
        BMMarkers.ResetRetry()
        BMMarkers.ScheduleRefresh(250)
        BMQuickMenu.Refresh()
    end

    Common.LogInfo("initialized v1.0 language=" .. tostring(Locale.GetLanguage())
        .. " elements=" .. tostring(#BMStorage.ListElements()))
end

Init()
