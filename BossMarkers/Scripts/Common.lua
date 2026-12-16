-- BossMarkers: shared helpers, marker metadata and widget utilities.

local Core = BooAddonsCore
local Common = {}

local ADDON_NAME = "BossMarkers"

local MARKER_IDS = {
    "1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", "12",
    "r", "b", "g", "p", "y", "o",
}
local MARKER_SET = {}
for _, id in ipairs(MARKER_IDS) do
    MARKER_SET[id] = true
end

local COLOR_SET = { r = true, b = true, g = true, p = true, y = true, o = true }

Common.MARKER_IDS = MARKER_IDS
Common.MARKER_SET = MARKER_SET
Common.COLOR_SET = COLOR_SET

local function Try(fn)
    if type(fn) ~= "function" then return nil end
    local ok, result = pcall(fn)
    if ok then return result end
    return nil
end

Common.Try = Try

function Common.IsValid(widget)
    return widget ~= nil and Try(function()
        return widget:IsValid()
    end) == true
end

function Common.LogInfo(message)
    pcall(common.LogInfo, ADDON_NAME, tostring(message))
end

function Common.LogError(message)
    pcall(common.LogError, ADDON_NAME, tostring(message))
end

function Common.Notify(message, level)
    local text = "[" .. ADDON_NAME .. "] " .. tostring(message or "")
    pcall(function()
        userMods.SendSelfChatMessage(Core.Wide(text), level or "notice")
    end)
end

function Common.SetRect(widget, x, y, w, h)
    if not Common.IsValid(widget) then return end
    pcall(function()
        widget:SetPlacementPlain({
            alignX = WIDGET_ALIGN_LOW,
            alignY = WIDGET_ALIGN_LOW,
            posX = x or 0,
            posY = y or 0,
            sizeX = w or 100,
            sizeY = h or 32,
        })
    end)
end

function Common.SetWidgetText(widget, text)
    if not Common.IsValid(widget) then return end
    pcall(function()
        widget:SetVal("value", Core.Wide(text or ""))
    end)
end

function Common.ShowWidget(widget, visible)
    if not Common.IsValid(widget) then return end
    pcall(function()
        widget:Show(visible == true)
    end)
end

function Common.GetScreenSize()
    local params = Try(function()
        return common.GetPosConverterParams()
    end)
    if type(params) == "table" then
        return tonumber(params.fullVirtualSizeX) or 1600,
            tonumber(params.fullVirtualSizeY) or 900
    end
    return 1600, 900
end

function Common.CreateModal(opts)
    if type(opts) ~= "table" then return nil, nil end
    local x = tonumber(opts.x) or 0
    local y = tonumber(opts.y) or 0
    local w = tonumber(opts.w) or 0
    local h = tonumber(opts.h) or 0
    local panelW = tonumber(opts.panelW) or w
    local panelH = tonumber(opts.panelH) or h

    local backdrop = Core.CreateWidget(
        "BooCoreWidgets", "ModalBackdrop", opts.parent,
        tostring(opts.prefix or "BMModal") .. "Backdrop", x, y, w, h
    )
    if not backdrop then return nil, nil end
    if opts.priority ~= nil then
        pcall(function() backdrop:SetPriority(opts.priority) end)
    end
    pcall(function() backdrop:Show(false) end)

    local panel = Core.CreateWidget(
        "BooCoreWidgets", "ModalPanel", backdrop,
        tostring(opts.prefix or "BMModal") .. "Panel",
        math.floor(x + (w - panelW) / 2),
        math.floor(y + (h - panelH) / 2),
        panelW, panelH
    )
    if not panel then
        pcall(function() backdrop:DestroyWidget() end)
        return nil, nil
    end
    pcall(function()
        panel:SetTransparentInput(false)
        panel:SetPickChildrenOnly(true)
    end)
    return backdrop, panel
end

-- Shared button reaction bus -------------------------------------------------

local buttons = {}
local buttonHandlerRegistered = false

local function OnButtonClick(params)
    if type(params) ~= "table" or params.active == false then return end
    local widget = params.widget
    if not Common.IsValid(widget) then return end
    local id = Try(function() return widget:GetId() end)
    local callback = id and buttons[id]
    if callback then
        pcall(callback)
    end
end

function Common.RegisterButton(widget, callback)
    if not widget then return end
    local id = Try(function() return widget:GetId() end)
    if id then
        buttons[id] = callback
    end
end

function Common.ClearButtons()
    buttons = {}
end

function Common.InitButtons()
    if buttonHandlerRegistered then return end
    local ok = pcall(common.RegisterReactionHandler, OnButtonClick, "boo_button_click")
    if ok then
        buttonHandlerRegistered = true
    end
end

Global("BMCommon", Common)
