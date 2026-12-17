-- BossCaller: shared helpers, widget placement and reaction buses.

local Core = BooAddonsCore
local Common = {}

local ADDON_NAME = "BossCaller"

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

function Common.SetPriority(widget, priority)
    if not Common.IsValid(widget) then return end
    pcall(function()
        widget:SetPriority(priority)
    end)
end

-- Reaction buses -------------------------------------------------------------

local buttons = {}
local rows = {}
local checkboxes = {}
local reactionsReady = false

local function WidgetId(widget)
    if not Common.IsValid(widget) then return nil end
    return Try(function() return widget:GetId() end)
end

local function OnButtonClick(params)
    if type(params) ~= "table" or params.active == false then return end
    local widget = params.widget
    local id = WidgetId(widget)
    local callback = id and buttons[id]
    if callback then pcall(callback) end
end

local function OnRowClick(params)
    if type(params) ~= "table" or params.active == false then return end
    local widget = params.widget
    local id = WidgetId(widget)
    local callback = id and rows[id]
    if callback then pcall(callback) end
end

local function OnCheckboxClick(params)
    if type(params) ~= "table" or params.active == false then return end
    local widget = params.widget
    local id = WidgetId(widget)
    local entry = id and checkboxes[id]
    if not entry then return end
    entry.checked = not entry.checked
    if Common.IsValid(entry.widget) then
        pcall(function() entry.widget:SetVariant(entry.checked and 1 or 0) end)
    end
    if type(entry.onChange) == "function" then
        pcall(entry.onChange, entry.checked)
    end
end

function Common.InitReactions()
    if reactionsReady then return end
    reactionsReady = true
    pcall(common.RegisterReactionHandler, OnButtonClick, "boo_button_click")
    pcall(common.RegisterReactionHandler, OnRowClick, "boo_row_click")
    pcall(common.RegisterReactionHandler, OnCheckboxClick, "boo_checkbox_click")
end

function Common.RegisterButton(widget, callback)
    local id = WidgetId(widget)
    if id then buttons[id] = callback end
end

function Common.RegisterRow(widget, callback)
    local id = WidgetId(widget)
    if id then rows[id] = callback end
end

function Common.ClearButtons()
    buttons = {}
    rows = {}
end

function Common.ClearCheckboxes()
    checkboxes = {}
end

function Common.ClearAllReactions()
    buttons = {}
    rows = {}
    checkboxes = {}
end

-- Minimal checkbox built from BooCoreWidgets templates, tracked by our own
-- reaction handler so it does not depend on Core.CreateCheckbox state maps.
function Common.CreateCheckbox(parent, opts)
    opts = opts or {}
    Common.InitReactions()
    local size = tonumber(opts.size) or 20
    local outer = size + 16
    local name = opts.name or "BCCheckbox"
    local root = Core.CreateWidget(
        "BooCoreWidgets", "ComponentRoot", parent, name .. "Root",
        opts.x or 0, opts.y or 0, outer, outer
    )
    if not root then return nil end
    local box = Core.CreateWidget(
        "BooCoreWidgets", "Checkbox", root, name, 8, 8, size, size
    )
    if not box then
        pcall(function() root:DestroyWidget() end)
        return nil
    end
    local entry = {
        root = root,
        widget = box,
        checked = opts.checked == true,
        onChange = opts.onChange,
    }
    local id = WidgetId(box)
    if id then checkboxes[id] = entry end
    pcall(function() box:SetVariant(entry.checked and 1 or 0) end)

    function entry:SetChecked(checked, silent)
        self.checked = checked == true
        if Common.IsValid(self.widget) then
            pcall(function() self.widget:SetVariant(self.checked and 1 or 0) end)
        end
        if not silent and type(self.onChange) == "function" then
            pcall(self.onChange, self.checked)
        end
    end

    function entry:IsChecked()
        return self.checked == true
    end

    function entry:SetBounds(x, y, sz)
        local s = sz or size
        Common.SetRect(self.root, x, y, s + 16, s + 16)
        Common.SetRect(self.widget, 8, 8, s, s)
    end

    function entry:Show(visible)
        Common.ShowWidget(self.root, visible == true)
    end

    return entry
end

Global("BCCommon", Common)
