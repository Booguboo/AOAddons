-- BooAddonsCore shared Lua library (v0.2).
-- Included by consumer addons via ScriptFileRefs:
--   <Item href="/Mods/Addons/BooAddonsCore/Lib/Core.lua" />
-- and by BooAddonsCore itself. Each addon has its own Lua VM, so every
-- consumer gets its own copy of Core and its functions.

local Core = {}

Core.VERSION = "0.2.0"
Core.ADDON_NAME = "BooAddonsCore"

Core.EVENTS = {
    CORE_READY = "SCRIPT_BOOCORE_CORE_READY",
    REGISTER_TAB = "SCRIPT_BOOCORE_REGISTER_TAB",
    UNREGISTER_TAB = "SCRIPT_BOOCORE_UNREGISTER_TAB",
    TAB_READY = "SCRIPT_BOOCORE_TAB_READY",
    ACTIVATE_TAB = "SCRIPT_BOOCORE_ACTIVATE_TAB",
    TAB_CHANGED = "SCRIPT_BOOCORE_TAB_CHANGED",
    LANGUAGE_CHANGED = "SCRIPT_BOOCORE_LANGUAGE_CHANGED",
    LAYOUT = "SCRIPT_BOOCORE_LAYOUT",
}

-- Encoding helpers (adapted from Alerts): Lua sources are UTF-8, while
-- userMods.ToWString expects the system ANSI code page (cp1251 on RU Windows).

local CP1251_HIGH = {
    0x0402, 0x0403, 0x201A, 0x0453, 0x201E, 0x2026, 0x2020, 0x2021,
    0x20AC, 0x2030, 0x0409, 0x2039, 0x040A, 0x040C, 0x040B, 0x040F,
    0x0452, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014,
    0x0098, 0x2122, 0x0459, 0x203A, 0x045A, 0x045C, 0x045B, 0x045F,
    0x00A0, 0x040E, 0x045E, 0x0408, 0x00A4, 0x0490, 0x00A6, 0x00A7,
    0x0401, 0x00A9, 0x0404, 0x00AB, 0x00AC, 0x00AD, 0x00AE, 0x0407,
    0x00B0, 0x00B1, 0x0406, 0x0456, 0x0491, 0x00B5, 0x00B6, 0x00B7,
    0x0451, 0x2116, 0x0454, 0x00BB, 0x0458, 0x0405, 0x0455, 0x0457,
}

local function Utf8Encode(cp)
    if cp < 0x80 then
        return string.char(cp)
    elseif cp < 0x800 then
        return string.char(0xC0 + math.floor(cp / 0x40), 0x80 + cp % 0x40)
    elseif cp < 0x10000 then
        return string.char(
            0xE0 + math.floor(cp / 0x1000),
            0x80 + math.floor(cp / 0x40) % 0x40,
            0x80 + cp % 0x40
        )
    end
    return string.char(
        0xF0 + math.floor(cp / 0x40000),
        0x80 + math.floor(cp / 0x1000) % 0x40,
        0x80 + math.floor(cp / 0x40) % 0x40,
        0x80 + cp % 0x40
    )
end

local function Utf8SequenceLength(value, index)
    local byte = value:byte(index)
    if not byte then return nil end
    if byte < 0x80 then return 1 end
    if byte >= 0xC2 and byte <= 0xDF then
        local b2 = value:byte(index + 1)
        if b2 and b2 >= 0x80 and b2 <= 0xBF then return 2 end
        return nil
    end
    if byte >= 0xE0 and byte <= 0xEF then
        local b2, b3 = value:byte(index + 1, index + 2)
        if b2 and b3 and b2 >= 0x80 and b2 <= 0xBF and b3 >= 0x80 and b3 <= 0xBF then
            return 3
        end
        return nil
    end
    if byte >= 0xF0 and byte <= 0xF4 then
        local b2, b3, b4 = value:byte(index + 1, index + 3)
        if b2 and b3 and b4 and b2 >= 0x80 and b2 <= 0xBF
            and b3 >= 0x80 and b3 <= 0xBF and b4 >= 0x80 and b4 <= 0xBF then
            return 4
        end
        return nil
    end
    return nil
end

local utf8ToCp1251 = {}
local cp1251ToUtf8 = {}
for byte = 128, 255 do
    local cp
    if byte <= 191 then
        cp = CP1251_HIGH[byte - 127]
    else
        cp = 0x0410 + (byte - 192)
    end
    if cp and cp ~= 0x0098 then
        local char = Utf8Encode(cp)
        cp1251ToUtf8[byte] = char
        utf8ToCp1251[char] = byte
    end
end

local function Cp1251ToUtf8(value)
    if not value:find("[\128-\255]") then return value end
    local out = {}
    for index = 1, #value do
        local byte = value:byte(index)
        if byte < 128 then
            out[#out + 1] = string.char(byte)
        else
            out[#out + 1] = cp1251ToUtf8[byte] or "?"
        end
    end
    return table.concat(out)
end

local function Utf8ToCp1251(value)
    if not value:find("[\128-\255]") then return value end
    local out = {}
    local index = 1
    local length = #value
    while index <= length do
        local seqLen = Utf8SequenceLength(value, index)
        if not seqLen then
            out[#out + 1] = "?"
            index = index + 1
        elseif seqLen == 1 then
            out[#out + 1] = value:sub(index, index)
            index = index + 1
        else
            local char = value:sub(index, index + seqLen - 1)
            local byte = utf8ToCp1251[char]
            out[#out + 1] = byte and string.char(byte) or "?"
            index = index + seqLen
        end
    end
    return table.concat(out)
end

function Core.Wide(value)
    if value == nil then value = "" end
    if type(value) == "number" or type(value) == "boolean" then value = tostring(value) end
    if type(value) ~= "string" then return value end
    local native = Utf8ToCp1251(value)
    local ok, res = pcall(userMods.ToWString, native)
    if ok and res ~= nil then return res end
    return value
end

function Core.FromWide(value)
    if value == nil then return "" end
    if type(value) == "string" then return Cp1251ToUtf8(value) end
    local ok, res = pcall(userMods.FromWString, value)
    if ok and type(res) == "string" then
        return Cp1251ToUtf8(res)
    end
    return tostring(value)
end

function Core.Trim(value)
    return (tostring(value or ""):match("^%s*(.-)%s*$")) or ""
end

-- Basic helpers ---------------------------------------------------------------

function Core.GetVersion()
    return Core.VERSION
end

function Core.Add(a, b)
    return (tonumber(a) or 0) + (tonumber(b) or 0)
end

function Core.GetConsumerSysName()
    return common.GetAddonSysName()
end

function Core.GetConsumerName()
    local name = common.GetAddonSysName()
    return name:match("UserAddon/(.+)$") or name
end

function Core.Log(message)
    pcall(common.LogInfo, Core.ADDON_NAME, tostring(message))
end

function Core.Chat(message)
    local text = Core.Wide("[BooAddonsCore] " .. tostring(message))
    pcall(userMods.SendSelfChatMessage, text, "notice")
end

function Core.SafeId(id)
    return (tostring(id or ""):gsub("[^%w_]", "_"))
end

function Core.GetCoreForm()
    local ok, form = pcall(common.GetAddonMainForm, Core.ADDON_NAME)
    if ok and form then return form end
    return nil
end

function Core.GetConsumerForm()
    local form = rawget(_G, "mainForm")
    if form ~= nil then return form end
    local ok, res = pcall(common.GetAddonMainForm, Core.GetConsumerName())
    if ok then return res end
    return nil
end

function Core.GetTabHost(id)
    local form = Core.GetCoreForm()
    if not form then return nil end
    local host = nil
    pcall(function()
        host = form:GetChildUnchecked("BooTabHost_" .. Core.SafeId(id), true)
    end)
    return host
end

-- Creates a widget from a related-widgets group available in the CONSUMER addon
-- and attaches it to parent (which may belong to BooAddonsCore).
function Core.CreateWidget(groupName, templateName, parent, name, x, y, w, h)
    local okGroup, group = pcall(common.GetAddonRelatedWidgetGroup, groupName, true)
    if not okGroup or not group then
        return nil
    end
    local desc = nil
    pcall(function()
        desc = group:GetWidget(templateName)
    end)
    if not desc then
        return nil
    end
    local form = Core.GetConsumerForm()
    if not form then
        return nil
    end
    local okCreate, widget = pcall(function()
        return form:CreateChildByDesc(desc)
    end)
    if not okCreate or not widget then
        return nil
    end
    if parent then
        pcall(function()
            parent:AddChild(widget)
        end)
    end
    if name then
        pcall(function()
            widget:SetName(name)
        end)
    end
    pcall(function()
        widget:SetPlacementPlain({
            alignX = WIDGET_ALIGN_LOW,
            alignY = WIDGET_ALIGN_LOW,
            posX = x or 0,
            posY = y or 0,
            sizeX = w or 300,
            sizeY = h or 32,
        })
    end)
    pcall(function()
        widget:Show(true)
    end)
    return widget
end

-- Tab protocol client helpers -------------------------------------------------

function Core.PlaceOverlay(widget, layout)
    if not widget or type(layout) ~= "table" then return end
    pcall(function()
        local place = widget:GetPlacementPlain()
        -- Layout coordinates are virtual UI coordinates relative to the
        -- full-screen consumer main form, the same space as widget placement.
        place.alignX = WIDGET_ALIGN_LOW
        place.alignY = WIDGET_ALIGN_LOW
        place.posX = tonumber(layout.x) or 0
        place.posY = tonumber(layout.y) or 0
        place.sizeX = tonumber(layout.w) or 300
        place.sizeY = tonumber(layout.h) or 200
        widget:SetPlacementPlain(place)
    end)
end

function Core.SendEvent(eventName, data)
    pcall(common.SendEvent, eventName, data or {})
end

function Core.RegisterTab(spec)
    if type(spec) ~= "table" or type(spec.id) ~= "string" or spec.id == "" then
        return false
    end
    Core.SendEvent(Core.EVENTS.REGISTER_TAB, {
        id = spec.id,
        owner = spec.owner or common.GetAddonSysName(),
        titleRu = spec.titleRu or spec.titleEn or spec.id,
        titleEn = spec.titleEn or spec.titleRu or spec.id,
        order = tonumber(spec.order) or 100,
    })
    return true
end

function Core.UnregisterTab(id)
    if type(id) ~= "string" or id == "" then return false end
    Core.SendEvent(Core.EVENTS.UNREGISTER_TAB, { id = id })
    return true
end

function Core.ActivateTab(id)
    if type(id) ~= "string" or id == "" then return false end
    Core.SendEvent(Core.EVENTS.ACTIVATE_TAB, { id = id })
    return true
end

-- ============================================================================
-- Core UI components: Canvas, List, Checkbox, TextBox
-- ============================================================================

local uiState = {
    initialized = false,
    buttons = {},
    rows = {},
    rightRows = {},
    checkboxes = {},
    textboxes = {},
    sliders = {},
}

local function UISafe(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, res = pcall(fn, ...)
    if ok then return res end
    return nil
end

local function UIWidgetId(widget)
    if not widget then return nil end
    return UISafe(function() return widget:GetId() end)
end

local function UIWidgetValid(widget)
    if not widget then return false end
    return UISafe(function() return widget:IsValid() end) == true
end

local function UISetRect(widget, x, y, w, h)
    if not UIWidgetValid(widget) then return end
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

local function UIGetSize(widget)
    if not widget then return 1000, 676 end
    local place = UISafe(function() return widget:GetPlacementPlain() end)
    if type(place) == "table" then
        local w = tonumber(place.sizeX)
        local h = tonumber(place.sizeY)
        if w and h and w > 0 and h > 0 then return w, h end
    end
    local rect = UISafe(function() return widget:GetRealRect() end)
    if type(rect) == "table" then
        local w = (tonumber(rect.x2) or 0) - (tonumber(rect.x1) or 0)
        local h = (tonumber(rect.y2) or 0) - (tonumber(rect.y1) or 0)
        if w > 0 and h > 0 then return w, h end
    end
    return 1000, 676
end

local function UISetWidgetText(widget, text)
    if not UIWidgetValid(widget) then return end
    pcall(function()
        widget:SetVal("value", Core.Wide(text or ""))
    end)
end

-- Hide the internal scrollbar when the container content already fits.
-- WidgetScrollableContainer creates its scrollbar child from the template and
-- does not hide it automatically.
function Core.UpdateScrollBarVisibility(scrollWidget)
    if not UIWidgetValid(scrollWidget) then return false end
    local maxOffset = UISafe(function()
        return scrollWidget:GetMaxContainerOffset()
    end)
    local needScroll = type(maxOffset) == "number" and maxOffset > 0.5
    local handled = false

    local bar = UISafe(function()
        return scrollWidget:GetChildUnchecked("ScrollBar", true)
    end)
    if UIWidgetValid(bar) then
        pcall(function() bar:Show(needScroll) end)
        handled = true
    end

    local children = UISafe(function()
        return scrollWidget:GetNamedChildren()
    end)
    if type(children) == "table" then
        for _, child in pairs(children) do
            if UIWidgetValid(child) then
                local place = UISafe(function()
                    return child:GetPlacementPlain()
                end)
                local sizeX = type(place) == "table" and tonumber(place.sizeX) or nil
                if sizeX and sizeX > 0 and sizeX <= 24 then
                    pcall(function() child:Show(needScroll) end)
                    handled = true
                end
            end
        end
    end
    return handled
end

local function OnUIButtonClick(params)
    if type(params) ~= "table" or params.active == false then return end
    local widget = params.widget
    if not UIWidgetValid(widget) then return end
    local id = UIWidgetId(widget)
    local fn = id and uiState.buttons[id]
    if fn then pcall(fn, widget) end
end

local function OnUIRowClick(params)
    if type(params) ~= "table" or params.active == false then return end
    local widget = params.widget
    if not UIWidgetValid(widget) then return end
    local id = UIWidgetId(widget)
    local entry = id and uiState.rows[id]
    if entry and entry.list and entry.list.selectable ~= false then
        if entry.list.CloseContextMenu then entry.list:CloseContextMenu() end
        entry.list:Select(entry.itemId)
    end
end

local function OnUIRowRightClick(params)
    if type(params) ~= "table" then return end
    local widget = params.widget
    if not UIWidgetValid(widget) then return end
    local id = UIWidgetId(widget)
    local entry = id and uiState.rightRows[id]
    if entry and entry.list and entry.list.contextMenuEnabled ~= false then
        entry.list:Select(entry.itemId)
        entry.list:OpenContextMenu(widget)
    end
end

local function OnUICheckboxClick(params)
    if type(params) ~= "table" or params.active == false then return end
    local widget = params.widget
    if not UIWidgetValid(widget) then return end
    local id = UIWidgetId(widget)
    local cb = id and uiState.checkboxes[id]
    if cb then cb:Toggle() end
end

local function OnUISliderChanged(params)
    if type(params) ~= "table" then return end
    local widget = params.widget
    if not UIWidgetValid(widget) then return end
    local id = UIWidgetId(widget)
    local slider = id and uiState.sliders[id]
    if slider then slider:HandleChanged() end
end

local function OnUIInputFocus(params)
    if type(params) ~= "table" then return end
    local widget = params.widget
    if not UIWidgetValid(widget) then return end
    local id = UIWidgetId(widget)
    local tb = id and uiState.textboxes[id]
    if tb then tb:HandleFocus(params.active == true) end
end

local function OnUIInputChanged(params)
    if type(params) ~= "table" then return end
    local widget = params.widget
    if not UIWidgetValid(widget) then return end
    local id = UIWidgetId(widget)
    local tb = id and uiState.textboxes[id]
    if tb then tb:HandleChanged() end
end

local function OnUIInputEnter(params)
    if type(params) ~= "table" then return end
    local widget = params.widget
    if not UIWidgetValid(widget) then return end
    local id = UIWidgetId(widget)
    local tb = id and uiState.textboxes[id]
    if tb then tb:HandleEnter() end
end

local function OnUIInputEscape(params)
    if type(params) ~= "table" then return end
    local widget = params.widget
    if not UIWidgetValid(widget) then return end
    local id = UIWidgetId(widget)
    local tb = id and uiState.textboxes[id]
    if tb then tb:HandleEscape() end
end

local function EnsureUIInitialized()
    if uiState.initialized then return end
    uiState.initialized = true
    pcall(common.RegisterReactionHandler, OnUIButtonClick, "boo_button_click")
    pcall(common.RegisterReactionHandler, OnUIRowClick, "boo_row_click")
    pcall(common.RegisterReactionHandler, OnUIRowRightClick, "boo_row_right_click")
    pcall(common.RegisterReactionHandler, OnUICheckboxClick, "boo_checkbox_click")
    pcall(common.RegisterReactionHandler, OnUISliderChanged, "boo_slider_changed")
    pcall(common.RegisterReactionHandler, OnUIInputFocus, "boo_input_focus")
    pcall(common.RegisterReactionHandler, OnUIInputChanged, "boo_input_changed")
    pcall(common.RegisterReactionHandler, OnUIInputEnter, "boo_input_enter")
    pcall(common.RegisterReactionHandler, OnUIInputEscape, "boo_input_esc")
end

-- Canvas: empty transparent container for composing UI.
function Core.CreateCanvas(parent, name, x, y, w, h)
    return Core.CreateWidget("BooCoreWidgets", "Canvas", parent, name, x, y, w, h)
end

-- TextBox: direct editable input widget (with its own background layer) so
-- text entry works inside modal panels as well as inside lists.
function Core.CreateTextBox(parent, opts)
    EnsureUIInitialized()
    opts = opts or {}
    local w = opts.w or 200
    local h = opts.h or 40
    local baseName = opts.name or "BooTextBox"
    local widget = Core.CreateWidget(
        "BooCoreWidgets", "ModalInput", parent, baseName,
        opts.x or 0, opts.y or 0, w, h
    )
    if not widget then return nil end
    pcall(function()
        widget:Enable(true)
        widget:SetTransparentInput(false)
        widget:SetPickChildrenOnly(false)
    end)

    local tb = {
        root = widget,
        box = widget,
        widget = widget,
        opts = opts,
        updating = false,
        focused = false,
        id = UIWidgetId(widget),
    }

    function tb:GetRoot()
        return self.root
    end

    function tb:GetWidget()
        return self.widget
    end

    function tb:GetText()
        if not UIWidgetValid(self.widget) then return "" end
        local raw = UISafe(function() return self.widget:GetText() end)
        return Core.Trim(Core.FromWide(raw))
    end

    function tb:SetText(text)
        if not UIWidgetValid(self.widget) then return end
        self.updating = true
        pcall(function()
            self.widget:SetText(Core.Wide(text or ""))
        end)
        self.updating = false
    end

    function tb:SetBounds(x, y, w, h)
        UISetRect(self.widget, x, y, w, h)
    end

    function tb:Show(visible)
        if UIWidgetValid(self.widget) then
            pcall(function() self.widget:Show(visible == true) end)
        end
    end

    function tb:SetFocused(focused)
        self.focused = focused == true
    end

    function tb:Focus()
        if not UIWidgetValid(self.widget) then return end
        pcall(function() self.widget:SetFocus(true) end)
        pcall(function() self.widget:SetCursorPos(0) end)
        self.focused = true
    end

    function tb:HandleFocus(focused)
        self:SetFocused(focused == true)
    end

    function tb:HandleChanged()
        if self.updating then return end
        if type(self.opts.onChanged) == "function" then
            pcall(self.opts.onChanged, self, self:GetText())
        end
    end

    function tb:HandleEnter()
        if type(self.opts.onEnter) == "function" then
            pcall(self.opts.onEnter, self, self:GetText())
        end
    end

    function tb:HandleEscape()
        if type(self.opts.onEscape) == "function" then
            pcall(self.opts.onEscape, self)
        end
    end

    if tb.id then
        uiState.textboxes[tb.id] = tb
    end
    if opts.text ~= nil then
        tb:SetText(opts.text)
    end
    return tb
end

-- Checkbox: toggle button wrapper.
function Core.CreateCheckbox(parent, opts)
    EnsureUIInitialized()
    opts = opts or {}
    local size = opts.size or 20
    local outer = size + 16
    local root = Core.CreateWidget(
        "BooCoreWidgets", "ComponentRoot", parent, (opts.name or "BooCheckbox") .. "Root",
        opts.x or 0, opts.y or 0, outer, outer
    )
    if not root then return nil end
    local widget = Core.CreateWidget(
        "BooCoreWidgets", "Checkbox", root, opts.name,
        8, 8, size, size
    )
    if not widget then
        pcall(function() root:DestroyWidget() end)
        return nil
    end

    local cb = {
        root = root,
        widget = widget,
        opts = opts,
        checked = opts.checked == true,
        id = UIWidgetId(widget),
    }

    function cb:GetRoot()
        return self.root
    end

    function cb:GetWidget()
        return self.widget
    end

    function cb:IsChecked()
        return self.checked == true
    end

    function cb:SetChecked(checked, silent)
        self.checked = checked == true
        if UIWidgetValid(self.widget) then
            pcall(function()
                self.widget:SetVariant(self.checked and 1 or 0)
            end)
        end
        if not silent and type(self.opts.onChange) == "function" then
            pcall(self.opts.onChange, self, self.checked)
        end
    end

    function cb:Toggle()
        self:SetChecked(not self.checked, false)
    end

    function cb:SetBounds(x, y, sz)
        local s = sz or self.opts.size or 20
        UISetRect(self.root, x, y, s + 16, s + 16)
        UISetRect(self.widget, 8, 8, s, s)
    end

    function cb:Show(visible)
        if UIWidgetValid(self.root) then
            pcall(function() self.root:Show(visible == true) end)
        end
    end

    if cb.id then
        uiState.checkboxes[cb.id] = cb
    end
    cb:SetChecked(cb.checked, true)
    return cb
end

-- Slider: WidgetDiscreteSlider wrapper with radio-style discrete positions.
function Core.CreateSlider(parent, opts)
    EnsureUIInitialized()
    opts = opts or {}
    local w = opts.w or 240
    local h = opts.h or 40
    local root = Core.CreateWidget(
        "BooCoreWidgets", "ComponentRoot", parent, (opts.name or "BooSlider") .. "Root",
        opts.x or 0, opts.y or 0, w, h
    )
    if not root then return nil end
    local widget = Core.CreateWidget(
        "BooCoreWidgets", "Slider", root, opts.name,
        8, 8, math.max(40, w - 16), math.max(22, h - 16)
    )
    if not widget then
        pcall(function() root:DestroyWidget() end)
        return nil
    end

    local steps = math.floor(tonumber(opts.stepsCount) or 10)
    if steps < 1 then steps = 1 end
    local minValue = tonumber(opts.min) or 0
    local maxValue = tonumber(opts.max) or steps
    local initialPos = math.floor(tonumber(opts.pos) or 0)
    if initialPos < 0 then initialPos = 0 end
    if initialPos > steps then initialPos = steps end

    local slider = {
        root = root,
        widget = widget,
        opts = opts,
        stepsCount = steps,
        pos = initialPos,
        minValue = minValue,
        maxValue = maxValue,
        updating = false,
        id = UIWidgetId(widget),
    }

    function slider:GetRoot()
        return self.root
    end

    function slider:GetWidget()
        return self.widget
    end

    function slider:GetStepsCount()
        return self.stepsCount
    end

    function slider:GetPos()
        if UIWidgetValid(self.widget) then
            local value = UISafe(function() return self.widget:GetPos() end)
            if type(value) == "number" then
                return value
            end
        end
        return self.pos
    end

    function slider:GetValue()
        local pos = self:GetPos()
        if self.stepsCount <= 0 then return self.minValue end
        return self.minValue + (self.maxValue - self.minValue) * pos / self.stepsCount
    end

    function slider:SetStepsCount(count, silent)
        local steps = math.floor(tonumber(count) or 10)
        if steps < 1 then steps = 1 end
        self.stepsCount = steps
        if UIWidgetValid(self.widget) then
            pcall(function() self.widget:SetStepsCount(steps) end)
        end
        local pos = self.pos
        if pos > steps then pos = steps end
        self:SetPos(pos, silent)
    end

    function slider:SetPos(pos, silent)
        pos = math.floor(tonumber(pos) or 0)
        if pos < 0 then pos = 0 end
        if pos > self.stepsCount then pos = self.stepsCount end
        self.pos = pos
        if UIWidgetValid(self.widget) then
            self.updating = true
            pcall(function() self.widget:SetPos(pos) end)
            self.updating = false
        end
        if not silent and type(self.opts.onChange) == "function" then
            pcall(self.opts.onChange, self, pos, self:GetValue())
        end
    end

    function slider:SetBounds(x, y, sw, sh)
        local rw = sw or self.opts.w or 240
        local rh = sh or self.opts.h or 40
        UISetRect(self.root, x, y, rw, rh)
        UISetRect(self.widget, 8, 8, math.max(40, rw - 16), math.max(22, rh - 16))
    end

    function slider:Show(visible)
        if UIWidgetValid(self.root) then
            pcall(function() self.root:Show(visible == true) end)
        end
    end

    function slider:HandleChanged()
        if self.updating then return end
        local pos = self:GetPos()
        if pos == self.pos then return end
        self.pos = pos
        if type(self.opts.onChange) == "function" then
            pcall(self.opts.onChange, self, pos, self:GetValue())
        end
    end

    if slider.id then
        uiState.sliders[slider.id] = slider
    end
    if UIWidgetValid(widget) then
        pcall(function() widget:SetStepsCount(steps) end)
        pcall(function() widget:SetPos(initialPos) end)
    end
    return slider
end

-- List: scrollable list + bottom Add button + right-click menu (Add/Delete/Cancel)
-- + built-in Add modal with a name input.
function Core.CreateList(parent, opts)
    EnsureUIInitialized()
    opts = opts or {}

    Core._listSeq = (Core._listSeq or 0) + 1
    local self = {
        parent = parent,
        opts = opts,
        name = opts.name or ("BooList" .. tostring(Core._listSeq)),
        language = opts.language or "ru",
        x = opts.x or 0,
        y = opts.y or 0,
        w = opts.w or 300,
        h = opts.h or 400,
        rows = {},
        rowRoots = {},
        rowChecks = {},
        rowIds = {},
        rowWidgetIds = {},
        itemTexts = {},
        order = {},
        selectedId = nil,
        selectable = opts.selectable ~= false,
        contextMenuEnabled = opts.contextMenu ~= false,
        contextMenuAdd = opts.contextMenuAdd ~= false,
        contextMenuRename = opts.contextMenuRename ~= false,
        contextMenuDelete = opts.contextMenuDelete ~= false,
        addable = opts.addable ~= false,
    }

    local titleRu = opts.titleRu or opts.title
    local titleEn = opts.titleEn or opts.titleRu or opts.title
    self.labels = {
        ru = {
            title = titleRu,
            add = opts.addRu or "Добавить",
            delete = opts.deleteRu or "Удалить",
            rename = opts.renameRu or "Переименовать",
            cancel = opts.cancelRu or "Отмена",
            modalTitle = opts.modalTitleRu or "Название элемента",
        },
        en = {
            title = titleEn,
            add = opts.addEn or "Add",
            delete = opts.deleteEn or "Delete",
            rename = opts.renameEn or "Rename",
            cancel = opts.cancelEn or "Cancel",
            modalTitle = opts.modalTitleEn or "Item name",
        },
    }

    self.root = Core.CreateWidget("BooCoreWidgets", "ComponentRoot", parent, self.name .. "Root", self.x, self.y, self.w, self.h)
    if not self.root then return nil end

    if titleRu ~= nil or titleEn ~= nil then
        self.titleBar = Core.CreateWidget(
            "BooCoreWidgets", "ListHeader", self.root,
            self.name .. "Header", 8, 8, math.max(80, self.w - 16), 36
        )
        if self.titleBar then
            self.title = Core.CreateWidget(
                "BooCoreWidgets", "ListTitle", self.titleBar,
                self.name .. "Title", 14, 0, math.max(40, self.w - 44), 36
            )
        end
    end

    self.scroll = Core.CreateWidget(
        "BooCoreWidgets", "Scroll", self.root,
        self.name .. "Scroll", 0, 0, self.w, math.max(60, self.h - 44)
    )
    if self.addable then
        self.addButton = Core.CreateWidget(
            "BooCoreWidgets", "Button", self.root,
            self.name .. "AddButton", 0, math.max(60, self.h - 44) + 10, self.w, 34
        )
        self.addButtonId = UIWidgetId(self.addButton)
        if self.addButtonId then
            uiState.buttons[self.addButtonId] = function()
                self:CloseContextMenu()
                self:OpenAddModal()
            end
        end
    end

    function self:GetLabels()
        return self.labels[self.language] or self.labels.en
    end

    function self:SetLanguage(lang)
        if lang ~= nil then
            self.language = tostring(lang)
        end
        local L = self:GetLabels()
        if self.title then
            UISetWidgetText(self.title, L.title or "")
        end
        UISetWidgetText(self.addButton, L.add)
        UISetWidgetText(self.ctxAdd, L.add)
        UISetWidgetText(self.ctxDelete, L.delete)
        UISetWidgetText(self.ctxRename, L.rename)
        UISetWidgetText(self.ctxCancel, L.cancel)
        local renameMode = self.modalMode == "rename"
        UISetWidgetText(self.modalTitle, renameMode and L.rename or L.modalTitle)
        UISetWidgetText(self.modalAdd, renameMode and L.rename or L.add)
        UISetWidgetText(self.modalCancel, L.cancel)
    end

    local function ListRowWidth()
        return math.max(60, self.w - 16 - 28)
    end

    function self:SetBounds(x, y, w, h)
        if x ~= nil then self.x = x end
        if y ~= nil then self.y = y end
        if w ~= nil then self.w = w end
        if h ~= nil then self.h = h end
        local margin = 8
        local addH = self.addable and 34 or 0
        local gap = self.addable and 8 or 0
        local hasTitle = UIWidgetValid(self.titleBar)
        local headerH = hasTitle and 36 or 0
        local headerGap = hasTitle and 8 or 0
        local innerW = math.max(80, self.w - margin * 2)
        local scrollY = margin + headerH + headerGap
        local scrollH = math.max(40, self.h - margin * 2 - addH - gap - headerH - headerGap)
        UISetRect(self.root, self.x, self.y, self.w, self.h)
        if hasTitle then
            UISetRect(self.titleBar, margin, margin, innerW, headerH)
            UISetRect(self.title, 14, 0, math.max(40, innerW - 28), headerH)
        end
        UISetRect(self.scroll, margin, scrollY, innerW, scrollH)
        if self.addable then
            UISetRect(self.addButton, margin, scrollY + scrollH + gap, innerW, addH)
        end
        local rowW = ListRowWidth()
        for id, row in pairs(self.rows) do
            local rowRoot = self.rowRoots[id] or row
            UISetRect(rowRoot, 0, 0, rowW, 32)
            local cb = self.rowChecks[id]
            if cb then
                UISetRect(row, 0, 0, math.max(40, rowW - 36), 32)
                if type(cb.SetBounds) == "function" then
                    cb:SetBounds(math.max(0, rowW - 34), 0, 16)
                end
            else
                UISetRect(row, 0, 0, rowW, 32)
            end
        end
        if UIWidgetValid(self.scroll) then
            pcall(function() self.scroll:ForceReposition() end)
        end
        Core.UpdateScrollBarVisibility(self.scroll)
    end

    function self:AddItem(id, text, opts)
        if not UIWidgetValid(self.scroll) then return nil end
        opts = opts or {}
        local rowW = ListRowWidth()
        local checkable = opts.checkable == true
        local rowRoot = nil
        local row = nil
        if checkable then
            rowRoot = Core.CreateWidget(
                "BooCoreWidgets", "TabHost", self.scroll,
                self.name .. "RowRoot_" .. Core.SafeId(id),
                0, 0, rowW, 32
            )
            if not rowRoot then return nil end
            row = Core.CreateWidget(
                "BooCoreWidgets", "ListRow", rowRoot,
                self.name .. "Row_" .. Core.SafeId(id),
                0, 0, math.max(40, rowW - 36), 32
            )
            if not row then
                pcall(function() rowRoot:DestroyWidget() end)
                return nil
            end
        else
            row = Core.CreateWidget(
                "BooCoreWidgets", "ListRow", self.scroll,
                self.name .. "Row_" .. Core.SafeId(id),
                0, 0, rowW, 32
            )
            if not row then return nil end
            rowRoot = row
        end
        pcall(function() row:SetVariant(0) end)
        UISetWidgetText(row, text or tostring(id))
        local cb = nil
        if checkable then
            cb = Core.CreateCheckbox(rowRoot, {
                name = self.name .. "RowCheck_" .. Core.SafeId(id),
                x = math.max(0, rowW - 34),
                y = 0,
                size = 16,
                checked = opts.checked == true,
                onChange = function(_, checked)
                    if type(opts.onToggle) == "function" then
                        pcall(opts.onToggle, id, checked == true)
                    end
                end,
            })
        end
        pcall(function() self.scroll:PushBack(rowRoot) end)
        pcall(function()
            self.scroll:ForceReposition()
        end)
        Core.UpdateScrollBarVisibility(self.scroll)
        self.rows[id] = row
        self.rowRoots[id] = rowRoot
        self.rowChecks[id] = cb
        self.itemTexts[id] = text or tostring(id)
        self.order[#self.order + 1] = id
        local wid = UIWidgetId(row)
        if wid then
            self.rowIds[wid] = id
            self.rowWidgetIds[id] = wid
            uiState.rows[wid] = { list = self, itemId = id }
            uiState.rightRows[wid] = { list = self, itemId = id }
        end
        return row
    end

    function self:SetItemText(id, text)
        self.itemTexts[id] = text or tostring(id)
        UISetWidgetText(self.rows[id], text or tostring(id))
    end

    function self:GetItemText(id)
        return self.itemTexts[id] or ""
    end

    function self:SetItemChecked(id, checked, silent)
        local cb = self.rowChecks[id]
        if cb and type(cb.SetChecked) == "function" then
            cb:SetChecked(checked == true, silent == true)
        end
    end

    function self:GetItemChecked(id)
        local cb = self.rowChecks[id]
        return cb ~= nil and cb:IsChecked() == true
    end

    function self:ScrollToTop()
        if UIWidgetValid(self.scroll) then
            pcall(function()
                self.scroll:ForceReposition()
                self.scroll:SetContainerOffset(0)
            end)
        end
    end

    function self:ScrollToEnd()
        if UIWidgetValid(self.scroll) then
            pcall(function()
                self.scroll:ForceReposition()
                local maxOffset = self.scroll:GetMaxContainerOffset()
                if type(maxOffset) == "number" then
                    self.scroll:SetContainerOffset(maxOffset)
                end
            end)
        end
    end

    function self:RefreshSelection()
        for id, row in pairs(self.rows) do
            if UIWidgetValid(row) then
                pcall(function()
                    row:SetVariant(id == self.selectedId and 1 or 0)
                end)
            end
        end
    end

    function self:GetSelectedId()
        return self.selectedId
    end

    function self:Select(id)
        if id ~= nil and self.rows[id] == nil then
            id = nil
        end
        self.selectedId = id
        self:RefreshSelection()
        if type(self.opts.onSelect) == "function" then
            pcall(self.opts.onSelect, id)
        end
    end

    function self:RemoveItem(id)
        local row = self.rows[id]
        local rowRoot = self.rowRoots[id] or row
        if UIWidgetValid(rowRoot) then
            if UIWidgetValid(self.scroll) then
                pcall(function() self.scroll:Remove(rowRoot) end)
            end
            pcall(function() rowRoot:DestroyWidget() end)
        end
        self.rows[id] = nil
        self.rowRoots[id] = nil
        self.itemTexts[id] = nil
        local cb = self.rowChecks[id]
        if cb and cb.id then
            uiState.checkboxes[cb.id] = nil
        end
        self.rowChecks[id] = nil
        local wid = self.rowWidgetIds[id]
        if wid then
            uiState.rows[wid] = nil
            uiState.rightRows[wid] = nil
            self.rowIds[wid] = nil
            self.rowWidgetIds[id] = nil
        end
        local newOrder = {}
        for _, entryId in ipairs(self.order) do
            if entryId ~= id then
                newOrder[#newOrder + 1] = entryId
            end
        end
        self.order = newOrder
        if self.selectedId == id then
            self.selectedId = nil
        end
        if UIWidgetValid(self.scroll) then
            pcall(function() self.scroll:ForceReposition() end)
        end
        Core.UpdateScrollBarVisibility(self.scroll)
    end

    function self:DeleteSelected()
        local id = self.selectedId
        if id == nil then return end
        local nextId = nil
        for index, entryId in ipairs(self.order) do
            if entryId == id then
                nextId = self.order[index + 1] or self.order[index - 1]
                break
            end
        end
        self:RemoveItem(id)
        if type(self.opts.onDelete) == "function" then
            pcall(self.opts.onDelete, id)
        end
        self:Select(nextId)
    end

    function self:CloseContextMenu()
        if UIWidgetValid(self.contextMenu) then
            pcall(function() self.contextMenu:Show(false) end)
        end
    end

    function self:EnsureContextMenu()
        if not self.contextMenuEnabled then return nil end
        if UIWidgetValid(self.contextMenu) then return self.contextMenu end
        local L = self:GetLabels()
        local items = {}
        if self.contextMenuAdd then
            items[#items + 1] = { key = "add", suffix = "CtxAdd", label = L.add, field = "ctxAdd" }
        end
        if self.contextMenuRename then
            items[#items + 1] = { key = "rename", suffix = "CtxRename", label = L.rename, field = "ctxRename" }
        end
        if self.contextMenuDelete then
            items[#items + 1] = { key = "delete", suffix = "CtxDelete", label = L.delete, field = "ctxDelete" }
        end
        items[#items + 1] = { key = "cancel", suffix = "CtxCancel", label = L.cancel, field = "ctxCancel" }
        local menuW = 180
        -- The MenuFlyout background uses a 15px top and 31px bottom border.
        local menuH = 52 + #items * 36
        local menu = Core.CreateWidget(
            "BooCoreWidgets", "ContextMenu", self.parent,
            self.name .. "ContextMenu", 0, 0, menuW, menuH
        )
        if not menu then return nil end
        local function MakeButton(suffix, key, label, y)
            local btn = Core.CreateWidget(
                "BooCoreWidgets", "Button", menu,
                self.name .. suffix, 24, y, 132, 32
            )
            if btn then
                UISetWidgetText(btn, label)
                local wid = UIWidgetId(btn)
                if wid then
                    uiState.buttons[wid] = function()
                        if key == "add" then
                            self:CloseContextMenu()
                            self:OpenAddModal()
                        elseif key == "rename" then
                            self:CloseContextMenu()
                            self:OpenRenameModal(self.selectedId)
                        elseif key == "delete" then
                            self:CloseContextMenu()
                            self:DeleteSelected()
                        else
                            self:CloseContextMenu()
                        end
                    end
                end
            end
            return btn
        end
        for index, item in ipairs(items) do
            self[item.field] = MakeButton(item.suffix, item.key, item.label, 18 + (index - 1) * 36)
        end
        self.contextMenuWidth = menuW
        self.contextMenuHeight = menuH
        pcall(function() menu:SetPriority(200) end)
        pcall(function() menu:Show(false) end)
        self.contextMenu = menu
        return menu
    end

    function self:OpenContextMenu(rowWidget)
        local menu = self:EnsureContextMenu()
        if not menu then return end
        self:SetLanguage()
        local pw, ph = UIGetSize(self.parent)
        local rowRect = UISafe(function() return rowWidget:GetRealRect() end)
        local parentRect = UISafe(function() return self.parent:GetRealRect() end)
        local x, y = 8, 8
        if type(rowRect) == "table" and type(parentRect) == "table" then
            local realW = (tonumber(parentRect.x2) or 0) - (tonumber(parentRect.x1) or 0)
            local realH = (tonumber(parentRect.y2) or 0) - (tonumber(parentRect.y1) or 0)
            local scaleX = (realW > 0 and pw > 0) and (pw / realW) or 1
            local scaleY = (realH > 0 and ph > 0) and (ph / realH) or 1
            x = ((tonumber(rowRect.x2) or 0) - (tonumber(parentRect.x1) or 0)) * scaleX + 4
            y = ((tonumber(rowRect.y1) or 0) - (tonumber(parentRect.y1) or 0)) * scaleY
        end
        local menuW = self.contextMenuWidth or 180
        local menuH = self.contextMenuHeight or 196
        x = math.max(8, math.min(x, pw - menuW - 8))
        y = math.max(8, math.min(y, ph - menuH - 8))
        UISetRect(menu, x, y, menuW, menuH)
        pcall(function() menu:Show(true) end)
    end

    function self:CloseAddModal()
        self.modalOpen = false
        if UIWidgetValid(self.modal) then
            pcall(function() self.modal:Show(false) end)
        end
    end

    function self:EnsureAddModal()
        if UIWidgetValid(self.modal) then return self.modal end
        local modal = Core.CreateWidget(
            "BooCoreWidgets", "ModalBackdrop", self.parent,
            self.name .. "AddModal", 0, 0, 1000, 676
        )
        if not modal then return nil end
        pcall(function() modal:SetPriority(300) end)
        local panel = Core.CreateWidget(
            "BooCoreWidgets", "ModalPanel", modal,
            self.name .. "AddModalPanel", 0, 0, 480, 180
        )
        if not panel then
            pcall(function() modal:DestroyWidget() end)
            return nil
        end
        pcall(function()
            panel:SetTransparentInput(false)
            panel:SetPickChildrenOnly(true)
        end)
        self.modalPanel = panel
        self.modalTitle = Core.CreateWidget(
            "BooCoreWidgets", "Text", panel,
            self.name .. "ModalTitle", 20, 14, 440, 28
        )
        self.modalInput = Core.CreateTextBox(panel, {
            name = self.name .. "ModalInput",
            x = 20, y = 52, w = 440, h = 40,
            onEnter = function()
                self:SubmitAddModal()
            end,
            onEscape = function()
                self:CloseAddModal()
            end,
        })
        self.modalAdd = Core.CreateWidget(
            "BooCoreWidgets", "Button", panel,
            self.name .. "ModalAdd", 20, 116, 210, 34
        )
        self.modalCancel = Core.CreateWidget(
            "BooCoreWidgets", "Button", panel,
            self.name .. "ModalCancel", 250, 116, 210, 34
        )
        local addId = UIWidgetId(self.modalAdd)
        if addId then
            uiState.buttons[addId] = function()
                self:SubmitAddModal()
            end
        end
        local cancelId = UIWidgetId(self.modalCancel)
        if cancelId then
            uiState.buttons[cancelId] = function()
                self:CloseAddModal()
            end
        end
        pcall(function() modal:Show(false) end)
        self.modal = modal
        return modal
    end

    function self:PositionAddModal()
        if not UIWidgetValid(self.modal) then return end
        local pw, ph = UIGetSize(self.parent)
        UISetRect(self.modal, 0, 0, pw, ph)
        if UIWidgetValid(self.modalPanel) then
            UISetRect(self.modalPanel, math.floor((pw - 480) / 2), math.floor((ph - 180) / 2), 480, 180)
        end
    end

    function self:FocusAddModalInput()
        if not self.modalInput then return end
        self.modalInput:Focus()
        pcall(common.DelayedCall, 60, function()
            if self.modalOpen and UIWidgetValid(self.modal) and self.modalInput then
                self.modalInput:Focus()
            end
        end)
    end

    function self:OpenAddModal()
        if not self.addable then return end
        local modal = self:EnsureAddModal()
        if not modal then return end
        self.modalMode = "add"
        self.modalEditId = nil
        self:SetLanguage()
        self:PositionAddModal()
        local defaultName = ""
        if type(self.opts.getDefaultName) == "function" then
            defaultName = tostring(self.opts.getDefaultName() or "")
        end
        if self.modalInput then
            self.modalInput:SetText(defaultName)
        end
        self.modalOpen = true
        pcall(function() modal:Show(true) end)
        self:FocusAddModalInput()
    end

    function self:OpenRenameModal(id)
        if id == nil or self.rows[id] == nil then return end
        local modal = self:EnsureAddModal()
        if not modal then return end
        self.modalMode = "rename"
        self.modalEditId = id
        self:SetLanguage()
        self:PositionAddModal()
        if self.modalInput then
            self.modalInput:SetText(self.itemTexts[id] or "")
        end
        self.modalOpen = true
        pcall(function() modal:Show(true) end)
        self:FocusAddModalInput()
    end

    function self:SubmitAddModal()
        local text = ""
        if self.modalInput then
            text = self.modalInput:GetText()
        end
        local mode = self.modalMode or "add"
        local editId = self.modalEditId
        if mode ~= "rename" and text == "" and type(self.opts.getDefaultName) == "function" then
            text = tostring(self.opts.getDefaultName() or "")
        end
        self:CloseAddModal()
        if mode == "rename" then
            if type(self.opts.onRename) == "function" and editId ~= nil then
                pcall(self.opts.onRename, editId, text)
            end
        elseif type(self.opts.onAdd) == "function" then
            pcall(self.opts.onAdd, text)
        end
    end

    self:SetBounds(self.x, self.y, self.w, self.h)
    self:SetLanguage(self.language)
    return self
end

Global("BooAddonsCore", Core)
