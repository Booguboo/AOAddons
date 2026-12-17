-- BossCaller: movable on-screen text notification panel (positioning mode).

local Core = BooAddonsCore
local Common = BCCommon
local Locale = BCLocale
local Panel = {}

local PANEL_WIDTH = 420
local PANEL_HEIGHT = 120
local DND_CONFIG_KEY = "BossCaller.NotificationPanel"

local state = {
    root = nil,
    handle = nil,
    body = nil,
    positioning = false,
    dndHandle = nil,
}

local function UpdateTexts()
    Common.SetWidgetText(state.handle, Locale.Get("panelHandle"))
    Common.SetWidgetText(state.body, Locale.Get("panelBody"))
end

local function EnsurePanel()
    if Common.IsValid(state.root) then return true end
    Common.InitReactions()

    local form = Core.GetConsumerForm()
    if not form then
        Common.LogError("notification panel: consumer form not found")
        return false
    end

    local root = Core.CreateWidget(
        "BooCoreWidgets", "Canvas", nil, "BossCallerPanelRoot",
        0, 0, PANEL_WIDTH, PANEL_HEIGHT
    )
    if not root then
        Common.LogError("notification panel: failed to create root")
        return false
    end
    pcall(function()
        root:SetPlacementPlain({
            alignX = WIDGET_ALIGN_CENTER,
            alignY = WIDGET_ALIGN_CENTER,
            posX = 0,
            posY = 0,
            highPosX = 0,
            highPosY = 0,
            sizeX = PANEL_WIDTH,
            sizeY = PANEL_HEIGHT,
        })
    end)

    local handle = Core.CreateWidget(
        "BooCoreWidgets", "Button", root, "BossCallerPanelHandle",
        12, 10, PANEL_WIDTH - 24, 34
    )
    local body = Core.CreateWidget(
        "BooCoreWidgets", "Text", root, "BossCallerPanelBody",
        16, 52, PANEL_WIDTH - 32, 56
    )
    if not handle or not body then
        pcall(function() root:DestroyWidget() end)
        Common.LogError("notification panel: failed to create widgets")
        return false
    end

    state.root = root
    state.handle = handle
    state.body = body
    UpdateTexts()

    if DnD and DnD.Init and Common.IsValid(handle) then
        pcall(DnD.Init, root, handle, DND_CONFIG_KEY, true)
        state.dndHandle = handle
        pcall(DnD.Enable, handle, false)
    else
        Common.LogError("notification panel: LibDnD is not available")
    end

    pcall(function()
        root:SetPriority(95)
        root:Show(false)
    end)
    return true
end

function Panel.SetPositioning(enabled)
    enabled = enabled == true
    state.positioning = enabled
    if not EnsurePanel() then
        state.positioning = false
        return false
    end
    if enabled then
        pcall(function() state.root:SetPriority(200) end)
        Common.ShowWidget(state.root, true)
        Common.ShowWidget(state.handle, true)
        if state.dndHandle and DnD and DnD.Enable then
            pcall(DnD.Enable, state.dndHandle, true)
        end
    else
        if state.dndHandle and DnD and DnD.Enable then
            pcall(DnD.Enable, state.dndHandle, false)
        end
        Common.ShowWidget(state.root, false)
    end
    return true
end

function Panel.IsPositioning()
    return state.positioning == true
end

function Panel.UpdateTexts()
    UpdateTexts()
end

function Panel.ResetUi()
    if state.dndHandle then
        if DnD and DnD.Dragging and DnD.StopDragging then
            pcall(DnD.StopDragging, false)
        end
        if DnD and DnD.Remove then
            pcall(DnD.Remove, state.dndHandle)
        end
    end
    if Common.IsValid(state.root) then
        pcall(function() state.root:DestroyWidget() end)
    end
    state.root = nil
    state.handle = nil
    state.body = nil
    state.dndHandle = nil
    state.positioning = false
end

Global("BCPanel", Panel)
