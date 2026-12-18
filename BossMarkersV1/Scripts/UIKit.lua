-- BossMarkersV1: standalone widget toolkit (no BooAddonsCore dependency).

local Common = BMCommon
local UIKit = {}

local GROUP = "BMV1Widgets"
local checkboxes = {}
local inputs = {}
local inputHandlerRegistered = false
local checkboxHandlerRegistered = false

local function Try(fn)
    return Common.Try(fn)
end

local function ResolveForm()
    local form = rawget(_G, "mainForm")
    if form then return form end
    local ok, result = pcall(common.GetAddonMainForm, "BossMarkersV1")
    if ok then return result end
    return nil
end

function UIKit.Create(template, parent, name, x, y, w, h)
    local form = ResolveForm()
    if not form then return nil end
    local okGroup, group = pcall(common.GetAddonRelatedWidgetGroup, GROUP, true)
    if not okGroup or not group then return nil end
    local desc = nil
    pcall(function() desc = group:GetWidget(template) end)
    if not desc then return nil end
    local okCreate, widget = pcall(function()
        return form:CreateChildByDesc(desc)
    end)
    if not okCreate or not widget then return nil end
    if parent then
        pcall(function() parent:AddChild(widget) end)
    end
    if name then
        pcall(function() widget:SetName(name) end)
    end
    Common.SetRect(widget, x or 0, y or 0, w or 100, h or 32)
    pcall(function() widget:Show(true) end)
    return widget
end

function UIKit.Panel(parent, name, x, y, w, h, inset)
    return UIKit.Create(inset and "PanelInset" or "Panel", parent, name, x, y, w, h)
end

function UIKit.Text(parent, name, x, y, w, h, text, style)
    local template = "Text"
    if style == "center" then template = "TextCenter"
    elseif style == "title" then template = "Title" end
    local widget = UIKit.Create(template, parent, name, x, y, w, h)
    if widget and text ~= nil then
        Common.SetWidgetText(widget, text)
    end
    return widget
end

function UIKit.Button(parent, name, x, y, w, h, label, callback)
    local button = UIKit.Create("Button", parent, name, x, y, w, h)
    if not button then return nil end
    if label ~= nil then Common.SetWidgetText(button, label) end
    if type(callback) == "function" then
        Common.RegisterButton(button, callback)
    end
    return button
end

function UIKit.SetSelected(button, selected)
    if not Common.IsValid(button) then return end
    pcall(function() button:SetVariant(selected and 1 or 0) end)
end

-- Checkboxes -----------------------------------------------------------------

local function OnCheckboxClick(params)
    if type(params) ~= "table" or params.active == false then return end
    local widget = params.widget
    if not Common.IsValid(widget) then return end
    local id = Try(function() return widget:GetId() end)
    local cb = id and checkboxes[id]
    if cb then cb:Toggle() end
end

function UIKit.CreateCheckbox(parent, opts)
    opts = opts or {}
    local size = opts.size or 16
    local widget = UIKit.Create("Checkbox", parent, opts.name or "BMCheckbox",
        opts.x or 0, opts.y or 0, size, size)
    if not widget then return nil end
    local cb = {
        widget = widget,
        root = widget,
        opts = opts,
        checked = opts.checked == true,
    }
    local id = Try(function() return widget:GetId() end)
    if id then checkboxes[id] = cb end
    function cb:IsChecked() return self.checked == true end
    function cb:SetChecked(checked, silent)
        self.checked = checked == true
        if Common.IsValid(self.widget) then
            pcall(function() self.widget:SetVariant(self.checked and 1 or 0) end)
        end
        if not silent and type(self.opts.onChange) == "function" then
            pcall(self.opts.onChange, self, self.checked)
        end
    end
    function cb:Toggle()
        self:SetChecked(not self.checked, false)
    end
    function cb:SetBounds(x, y, sz)
        Common.SetRect(self.widget, x, y, sz or size, sz or size)
    end
    function cb:Show(visible)
        Common.ShowWidget(self.widget, visible == true)
    end
    cb:SetChecked(cb.checked, true)
    return cb
end

-- Inputs ---------------------------------------------------------------------

local function WidgetInput(params)
    if type(params) ~= "table" then return nil end
    local widget = params.widget
    if not Common.IsValid(widget) then return nil end
    local id = Try(function() return widget:GetId() end)
    return id and inputs[id] or nil
end

local function OnInputEnter(params)
    local input = WidgetInput(params)
    if input and type(input.opts.onEnter) == "function" then
        pcall(input.opts.onEnter, input, input:GetText())
    end
end

local function OnInputEscape(params)
    local input = WidgetInput(params)
    if input and type(input.opts.onEscape) == "function" then
        pcall(input.opts.onEscape, input)
    end
end

local function OnInputChanged(params)
    local input = WidgetInput(params)
    if input and type(input.opts.onChanged) == "function" then
        pcall(input.opts.onChanged, input, input:GetText())
    end
end

local function OnInputFocus(params)
    local input = WidgetInput(params)
    if input and type(input.opts.onFocus) == "function" then
        pcall(input.opts.onFocus, input, params.active == true)
    end
end

local function EnsureInputHandlers()
    if inputHandlerRegistered then return end
    inputHandlerRegistered = true
    pcall(common.RegisterReactionHandler, OnInputEnter, "bmv1_input_enter")
    pcall(common.RegisterReactionHandler, OnInputEscape, "bmv1_input_esc")
    pcall(common.RegisterReactionHandler, OnInputChanged, "bmv1_input_changed")
    pcall(common.RegisterReactionHandler, OnInputFocus, "bmv1_input_focus")
end

function UIKit.CreateInput(parent, opts)
    EnsureInputHandlers()
    opts = opts or {}
    local x, y = opts.x or 0, opts.y or 0
    local w, h = opts.w or 240, opts.h or 34
    local name = opts.name or "BMInput"
    local bg = UIKit.Panel(parent, name .. "Bg", x, y, w, h, true)
    if not bg then return nil end
    local widget = UIKit.Create("EditLine", bg, name, 10, 4, math.max(40, w - 20), math.max(20, h - 8))
    if not widget then
        pcall(function() bg:DestroyWidget() end)
        return nil
    end
    local input = {
        widget = widget,
        root = bg,
        opts = opts,
    }
    local id = Try(function() return widget:GetId() end)
    if id then inputs[id] = input end
    function input:GetText()
        if not Common.IsValid(self.widget) then return "" end
        local raw = Try(function() return self.widget:GetText() end)
        return Common.Trim(Common.FromWide(raw))
    end
    function input:SetText(text)
        if not Common.IsValid(self.widget) then return end
        pcall(function() self.widget:SetText(Common.Wide(text or "")) end)
    end
    function input:Focus()
        if not Common.IsValid(self.widget) then return end
        pcall(function() self.widget:SetFocus(true) end)
        pcall(function() self.widget:SetCursorPos(0) end)
    end
    function input:SetBounds(ix, iy, iw, ih)
        Common.SetRect(self.root, ix, iy, iw, ih)
        Common.SetRect(self.widget, 10, 4, math.max(40, (iw or w) - 20), math.max(20, (ih or h) - 8))
    end
    function input:Show(visible)
        Common.ShowWidget(self.root, visible == true)
        Common.ShowWidget(self.widget, visible == true)
    end
    if opts.text ~= nil then input:SetText(opts.text) end
    return input
end

-- Scroll helpers -------------------------------------------------------------

function UIKit.CreateScroll(parent, name, x, y, w, h)
    return UIKit.Create("Scroll", parent, name, x, y, w, h)
end

function UIKit.UpdateScrollBarVisibility(scroll)
    if not Common.IsValid(scroll) then return end
    local maxOffset = Try(function() return scroll:GetMaxContainerOffset() end)
    local need = type(maxOffset) == "number" and maxOffset > 0.5
    local bar = Try(function() return scroll:GetChildUnchecked("ScrollBar", true) end)
    if Common.IsValid(bar) then
        pcall(function() bar:Show(need) end)
    end
    local children = Try(function() return scroll:GetNamedChildren() end)
    if type(children) == "table" then
        for _, child in pairs(children) do
            if Common.IsValid(child) then
                local place = Try(function() return child:GetPlacementPlain() end)
                local sizeX = type(place) == "table" and tonumber(place.sizeX) or nil
                if sizeX and sizeX > 0 and sizeX <= 24 then
                    pcall(function() child:Show(need) end)
                end
            end
        end
    end
end

function UIKit.ScrollPush(scroll, widget)
    if not Common.IsValid(scroll) or not Common.IsValid(widget) then return end
    pcall(function() scroll:PushBack(widget) end)
    pcall(function() scroll:ForceReposition() end)
    UIKit.UpdateScrollBarVisibility(scroll)
end

function UIKit.ScrollRemove(scroll, widget)
    if Common.IsValid(scroll) and Common.IsValid(widget) then
        pcall(function() scroll:Remove(widget) end)
    end
end

function UIKit.ScrollReposition(scroll)
    if not Common.IsValid(scroll) then return end
    pcall(function() scroll:ForceReposition() end)
    UIKit.UpdateScrollBarVisibility(scroll)
end

-- Modal overlay --------------------------------------------------------------

function UIKit.CreateOverlay(prefix, panelW, panelH, priority)
    local screenW, screenH = Common.GetScreenSize()
    local overlay = UIKit.Create("Overlay", nil, prefix .. "Overlay", 0, 0, screenW, screenH)
    if not overlay then return nil, nil end
    if priority then pcall(function() overlay:SetPriority(priority) end) end
    local panel = UIKit.Panel(overlay, prefix .. "Panel",
        math.floor((screenW - panelW) / 2),
        math.floor((screenH - panelH) / 2),
        panelW, panelH)
    if not panel then
        pcall(function() overlay:DestroyWidget() end)
        return nil, nil
    end
    pcall(function()
        panel:SetTransparentInput(false)
        panel:SetPickChildrenOnly(true)
    end)
    Common.ShowWidget(overlay, false)
    return overlay, panel
end

function UIKit.Init()
    Common.InitButtons()
    if not checkboxHandlerRegistered then
        checkboxHandlerRegistered = true
        pcall(common.RegisterReactionHandler, OnCheckboxClick, "bmv1_checkbox_click")
    end
    EnsureInputHandlers()
end

Global("BMUIKit", UIKit)
