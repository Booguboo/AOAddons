-- Dropdown: inset select field with a popup option list.
-- Self-contained helper; copy together with Modules/Dropdown.

local GROUP = "UIRefDropdown"
local REACTION_TOGGLE = "ui_dropdown_toggle"
local REACTION_OPTION = "ui_dropdown_option_click"
local ADDON_NAME = "UIReference"

local DEFAULT_WIDTH = 260
local MIN_WIDTH = 120
local FIELD_HEIGHT = 32
local VALUE_X = 12
local VALUE_RIGHT = 44
local ARROW_SIZE = 16
local ARROW_RIGHT = 12
local ARROW_Y = 8
local POPUP_PAD = 6
local ROW_HEIGHT = 28
local ROW_GAP = 2
local POPUP_GAP = 2
local MARGIN = 8
local TEXT_INSET = 10

local VALUE_FORMAT = '<html fontname="AllodsSystem" fontsize="13" color="0xffe8f6ff" outline="1" outlinecolor="0xff05080c" aligny="middle" alignx="left"><r name="value"/></html>'
local VALUE_PLACEHOLDER_FORMAT = '<html fontname="AllodsSystem" fontsize="13" color="0xff8fa3b8" outline="1" outlinecolor="0xff05080c" aligny="middle" alignx="left"><r name="value"/></html>'
local VALUE_DISABLED_FORMAT = '<html fontname="AllodsSystem" fontsize="13" color="0xff62778c" outline="1" outlinecolor="0xff05080c" aligny="middle" alignx="left"><r name="value"/></html>'
local OPTION_FORMAT = '<html fontname="AllodsSystem" fontsize="13" color="0xffe8f6ff" outline="1" outlinecolor="0xff05080c" aligny="middle" alignx="left"><r name="value"/></html>'
local OPTION_SELECTED_FORMAT = '<html fontname="AllodsSystem" fontsize="13" color="0xff9fdcff" outline="1" outlinecolor="0xff05080c" aligny="middle" alignx="left"><r name="value"/></html>'
local OPTION_DISABLED_FORMAT = '<html fontname="AllodsSystem" fontsize="13" color="0xff62778c" outline="1" outlinecolor="0xff05080c" aligny="middle" alignx="left"><r name="value"/></html>'

local entries = {}         -- field root widget id -> entry
local hitById = {}         -- field hit-button widget id -> entry
local optionByWidgetId = {} -- popup option button widget id -> { popup = popup, item = item }
local active = nil
local handlerRegistered = false

local function IsValid(widget)
    if not widget then return false end
    local ok, valid = pcall(function() return widget:IsValid() end)
    return ok and valid == true
end

local function Try(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, result = pcall(fn, ...)
    if ok then return result end
    return nil
end

local function Child(widget, name)
    if not IsValid(widget) then return nil end
    return Try(function() return widget:GetChildChecked(name, false) end)
end

local function ToWide(value)
    if value == nil then return nil end
    if type(value) == "string" then
        local ok, wide = pcall(userMods.ToWString, value)
        if ok and wide ~= nil then return wide end
    end
    return value
end

local function SetText(widget, value)
    if not IsValid(widget) then return end
    pcall(function() widget:SetVal("value", ToWide(value or "")) end)
end

local function SetPlacement(widget, x, y, w, h)
    if not IsValid(widget) then return end
    pcall(function()
        widget:SetPlacementPlain({
            alignX = WIDGET_ALIGN_LOW,
            alignY = WIDGET_ALIGN_LOW,
            posX = x or 0,
            posY = y or 0,
            sizeX = w or 100,
            sizeY = h or FIELD_HEIGHT,
        })
    end)
end

local function GetForm()
    local form = rawget(_G, "mainForm")
    if form then return form end
    return Try(common.GetAddonMainForm, ADDON_NAME)
end

local function GetScreenSize()
    local params = Try(common.GetPosConverterParams)
    if type(params) == "table" then
        local w = tonumber(params.fullVirtualSizeX) or 0
        local h = tonumber(params.fullVirtualSizeY) or 0
        if w > 0 and h > 0 then return w, h end
    end
    return 1600, 900
end

local function AnchorRect(anchor)
    if not IsValid(anchor) then return nil end
    local params = Try(common.GetPosConverterParams)
    local rect = Try(function() return anchor:GetRealRect() end)
    if type(params) ~= "table" or type(rect) ~= "table" then return nil end
    local realW = tonumber(params.realSizeX)
    local realH = tonumber(params.realSizeY)
    if not realW or not realH or realW <= 0 or realH <= 0 then return nil end
    local sx = (tonumber(params.fullVirtualSizeX) or 0) / realW
    local sy = (tonumber(params.fullVirtualSizeY) or 0) / realH
    local x1 = tonumber(rect.x1) or 0
    local y1 = tonumber(rect.y1) or 0
    local x2 = tonumber(rect.x2) or x1
    local y2 = tonumber(rect.y2) or y1
    return { x = x1 * sx, y = y1 * sy, w = (x2 - x1) * sx, h = (y2 - y1) * sy }
end

local function Clamp(value, low, high)
    if value < low then return low end
    if value > high then return high end
    return value
end

local function EnsureEntry(root)
    if not IsValid(root) then return nil end
    local id = Try(function() return root:GetId() end)
    if not id then return nil end
    local entry = entries[id]
    if not entry or entry.root ~= root or not IsValid(entry.root) then
        return nil
    end
    return entry
end

local function NormalizeItems(items)
    local out = {}
    local byId = {}
    for index, raw in ipairs(items or {}) do
        local item
        if type(raw) == "table" then
            local id = raw.id ~= nil and tostring(raw.id) or tostring(index)
            item = {
                id = id,
                label = raw.label or raw.title or id,
                disabled = raw.disabled == true,
                data = raw.data,
            }
        else
            local id = tostring(raw)
            item = { id = id, label = id, disabled = false }
        end
        out[#out + 1] = item
        byId[item.id] = item
    end
    return out, byId
end

local function ApplyFormat(widget, format)
    if not IsValid(widget) then return end
    pcall(function() widget:SetFormat(ToWide(format)) end)
end

local function UpdateFieldVisual(entry)
    local selected = entry.selectedId and entry.itemsById[entry.selectedId] or nil
    if IsValid(entry.valueWidget) then
        if entry.disabled then
            ApplyFormat(entry.valueWidget, VALUE_DISABLED_FORMAT)
        elseif selected then
            ApplyFormat(entry.valueWidget, VALUE_FORMAT)
        else
            ApplyFormat(entry.valueWidget, VALUE_PLACEHOLDER_FORMAT)
        end
        if selected then
            SetText(entry.valueWidget, selected.label)
        else
            SetText(entry.valueWidget, entry.placeholder or "")
        end
    end
    if IsValid(entry.arrowWidget) then
        pcall(function() entry.arrowWidget:SetFade(entry.disabled and 0.45 or 1) end)
    end
    if IsValid(entry.hitWidget) then
        pcall(function() entry.hitWidget:Enable(not entry.disabled) end)
        pcall(function() entry.hitWidget:SetVariant(entry.open and 1 or 0) end)
    end
end

local function ClosePopup()
    if not active then return end
    local popup = active
    active = nil
    for buttonId in pairs(popup.optionButtonIds) do
        optionByWidgetId[buttonId] = nil
    end
    local entry = popup.dropdown
    if entry then
        entry.open = false
        entry.popup = nil
        if IsValid(entry.root) then
            UpdateFieldVisual(entry)
        end
    end
    if IsValid(popup.panel) then
        pcall(function() popup.panel:DestroyWidget() end)
    end
end

local function OptionFormat(item, selected)
    if item.disabled then return OPTION_DISABLED_FORMAT end
    if selected then return OPTION_SELECTED_FORMAT end
    return OPTION_FORMAT
end

local function OpenPopup(entry)
    if not entry or entry.disabled or not IsValid(entry.root) then return end
    ClosePopup()
    if #entry.items == 0 then return end
    local form = entry.form
    if not form then return end

    local count = #entry.items
    local width = entry.width
    local rowWidth = math.max(60, width - POPUP_PAD * 2)
    local height = POPUP_PAD * 2 + count * ROW_HEIGHT + (count - 1) * ROW_GAP

    local panel = Try(function() return form:CreateChildByDesc(entry.descs.popup) end)
    if not panel then return end
    pcall(function() panel:SetName(entry.name .. "Popup") end)
    pcall(function() panel:SetPriority(910) end)

    local screenW, screenH = GetScreenSize()
    local rect = AnchorRect(entry.root)
    local x, y
    if rect then
        x = rect.x
        y = rect.y + rect.h + POPUP_GAP
        if y + height > screenH - MARGIN and rect.y - height - POPUP_GAP >= MARGIN then
            y = rect.y - height - POPUP_GAP
        end
    else
        x = entry.x
        y = entry.y + FIELD_HEIGHT + POPUP_GAP
    end
    x = Clamp(x, MARGIN, math.max(MARGIN, screenW - width - MARGIN))
    y = Clamp(y, MARGIN, math.max(MARGIN, screenH - height - MARGIN))
    SetPlacement(panel, x, y, width, height)

    local popup = {
        dropdown = entry,
        panel = panel,
        optionButtonIds = {},
    }
    active = popup
    entry.open = true
    entry.popup = popup

    for index, item in ipairs(entry.items) do
        local row = Try(function() return form:CreateChildByDesc(entry.descs.option) end)
        if row then
            pcall(function() panel:AddChild(row) end)
            pcall(function() row:SetName(entry.name .. "Option" .. tostring(index)) end)
            pcall(function() row:Show(true) end)
            local rowY = POPUP_PAD + (index - 1) * (ROW_HEIGHT + ROW_GAP)
            SetPlacement(row, POPUP_PAD, rowY, rowWidth, ROW_HEIGHT)

            local selected = entry.selectedId == item.id
            local textWidget = Child(row, "DropdownOptionText")
            if textWidget then
                SetPlacement(textWidget, TEXT_INSET, 1, math.max(20, rowWidth - TEXT_INSET * 2), ROW_HEIGHT - 2)
                ApplyFormat(textWidget, OptionFormat(item, selected))
                SetText(textWidget, item.label)
            end
            pcall(function() row:SetVariant(selected and 1 or 0) end)
            if item.disabled then
                pcall(function() row:Enable(false) end)
            end

            local buttonId = Try(function() return row:GetId() end)
            if buttonId then
                popup.optionButtonIds[buttonId] = true
                optionByWidgetId[buttonId] = { popup = popup, item = item }
            end
        end
    end

    pcall(function() panel:Show(true) end)
    UpdateFieldVisual(entry)
end

local function ApplySelection(entry, id, silent)
    local item = id ~= nil and entry.itemsById[tostring(id)] or nil
    if id ~= nil and not item then return false end
    if item and item.disabled then return false end
    local newId = item and item.id or nil
    local changed = entry.selectedId ~= newId
    entry.selectedId = newId
    UpdateFieldVisual(entry)
    if changed and not silent and type(entry.onChange) == "function" then
        pcall(entry.onChange, entry.root, newId, item)
    end
    return true
end

local UIDropdown = {}

function UIDropdown.Create(parent, name, x, y, width, opts)
    opts = opts or {}
    local form = GetForm()
    if not form then return nil end
    local group = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    if not group then
        pcall(common.LogError, ADDON_NAME, "dropdown: template group UIRefDropdown not found")
        return nil
    end
    local function Desc(templateName)
        return Try(function() return group:GetWidget(templateName) end)
    end

    local descs = {
        field = Desc("DropdownField"),
        value = Desc("DropdownValue"),
        arrow = Desc("DropdownArrow"),
        hit = Desc("DropdownHit"),
        popup = Desc("DropdownPopup"),
        option = Desc("DropdownOption"),
    }
    if not (descs.field and descs.value and descs.arrow and descs.hit and descs.popup and descs.option) then
        pcall(common.LogError, ADDON_NAME, "dropdown: required templates are missing")
        return nil
    end

    local w = math.max(MIN_WIDTH, tonumber(width) or DEFAULT_WIDTH)
    local root = Try(function() return form:CreateChildByDesc(descs.field) end)
    if not root then return nil end
    if parent then pcall(function() parent:AddChild(root) end) end
    pcall(function() root:SetName(name) end)
    pcall(function() root:SetPriority(tonumber(opts.priority) or 10) end)
    SetPlacement(root, x or 0, y or 0, w, FIELD_HEIGHT)
    pcall(function() root:Show(true) end)

    local rootId = Try(function() return root:GetId() end)
    if not rootId then
        pcall(function() root:DestroyWidget() end)
        return nil
    end

    local function Part(desc, partName, priority)
        local widget = Try(function() return form:CreateChildByDesc(desc) end)
        if not widget then return nil end
        pcall(function() root:AddChild(widget) end)
        pcall(function() widget:SetName(name .. partName) end)
        if priority then pcall(function() widget:SetPriority(priority) end) end
        pcall(function() widget:Show(true) end)
        return widget
    end

    local valueWidget = Part(descs.value, "Value", 5)
    local arrowWidget = Part(descs.arrow, "Arrow", 5)
    local hitWidget = Part(descs.hit, "Hit", 1)
    if not (valueWidget and arrowWidget and hitWidget) then
        pcall(function() root:DestroyWidget() end)
        return nil
    end

    SetPlacement(hitWidget, 0, 0, w, FIELD_HEIGHT)
    SetPlacement(valueWidget, VALUE_X, 0, math.max(20, w - VALUE_RIGHT), FIELD_HEIGHT)
    SetPlacement(arrowWidget, w - ARROW_RIGHT - ARROW_SIZE, ARROW_Y, ARROW_SIZE, ARROW_SIZE)

    local hitId = Try(function() return hitWidget:GetId() end)
    if not hitId then
        pcall(function() root:DestroyWidget() end)
        return nil
    end

    local items, itemsById = NormalizeItems(opts.items)
    local selectedId = nil
    if opts.selectedId ~= nil then
        local key = tostring(opts.selectedId)
        if itemsById[key] and not itemsById[key].disabled then selectedId = key end
    end

    local entry = {
        id = rootId,
        root = root,
        form = form,
        name = name,
        width = w,
        x = x or 0,
        y = y or 0,
        descs = descs,
        valueWidget = valueWidget,
        arrowWidget = arrowWidget,
        hitWidget = hitWidget,
        hitId = hitId,
        items = items,
        itemsById = itemsById,
        selectedId = selectedId,
        placeholder = opts.placeholder or "",
        disabled = opts.disabled == true,
        open = false,
        popup = nil,
        onChange = type(opts.onChange) == "function" and opts.onChange or nil,
    }
    entries[rootId] = entry
    hitById[hitId] = entry

    UpdateFieldVisual(entry)
    return root
end

function UIDropdown.GetItems(root)
    local entry = EnsureEntry(root)
    local out = {}
    if not entry then return out end
    for _, item in ipairs(entry.items) do
        out[#out + 1] = {
            id = item.id,
            label = item.label,
            disabled = item.disabled,
            data = item.data,
        }
    end
    return out
end

function UIDropdown.SetItems(root, items, opts)
    local entry = EnsureEntry(root)
    if not entry then return false end
    if entry.open then ClosePopup() end
    opts = opts or {}
    entry.items, entry.itemsById = NormalizeItems(items)
    local target = opts.selectedId
    if target == nil then
        target = entry.selectedId
    end
    if target ~= nil then
        local key = tostring(target)
        if entry.itemsById[key] and not entry.itemsById[key].disabled then
            entry.selectedId = key
        else
            entry.selectedId = nil
        end
    else
        entry.selectedId = nil
    end
    UpdateFieldVisual(entry)
    return true
end

function UIDropdown.SetValue(root, id, silent)
    local entry = EnsureEntry(root)
    if not entry then return false end
    if entry.open then ClosePopup() end
    return ApplySelection(entry, id, silent == true)
end

function UIDropdown.GetSelected(root)
    local entry = EnsureEntry(root)
    return entry and entry.selectedId or nil
end

function UIDropdown.GetSelectedItem(root)
    local entry = EnsureEntry(root)
    local item = entry and entry.selectedId and entry.itemsById[entry.selectedId] or nil
    if not item then return nil end
    return { id = item.id, label = item.label, disabled = item.disabled, data = item.data }
end

function UIDropdown.SetPlaceholder(root, text)
    local entry = EnsureEntry(root)
    if not entry then return false end
    entry.placeholder = text or ""
    UpdateFieldVisual(entry)
    return true
end

function UIDropdown.SetEnabled(root, enabled)
    local entry = EnsureEntry(root)
    if not entry then return false end
    entry.disabled = enabled == false
    if entry.disabled and entry.open then ClosePopup() end
    UpdateFieldVisual(entry)
    return true
end

function UIDropdown.IsEnabled(root)
    local entry = EnsureEntry(root)
    return entry ~= nil and entry.disabled ~= true
end

function UIDropdown.Open(root)
    local entry = EnsureEntry(root)
    if not entry or entry.disabled then return false end
    if entry.open then return true end
    OpenPopup(entry)
    return entry.open == true
end

function UIDropdown.Close(root)
    if root ~= nil then
        local entry = EnsureEntry(root)
        if not entry then return false end
        if entry.open then ClosePopup() end
        return true
    end
    ClosePopup()
    return true
end

function UIDropdown.Toggle(root)
    local entry = EnsureEntry(root)
    if not entry or entry.disabled then return end
    if entry.open then
        ClosePopup()
    else
        OpenPopup(entry)
    end
end

function UIDropdown.IsOpen(root)
    if root == nil then return active ~= nil end
    local entry = EnsureEntry(root)
    return entry ~= nil and entry.open == true and active ~= nil and active.dropdown == entry
end

function UIDropdown.Refresh(root)
    local entry = EnsureEntry(root)
    if entry then UpdateFieldVisual(entry) end
end

function UIDropdown.Destroy(root)
    local entry = EnsureEntry(root)
    if not entry then return end
    if entry.open then ClosePopup() end
    entries[entry.id] = nil
    if entry.hitId then hitById[entry.hitId] = nil end
    if IsValid(entry.root) then
        pcall(function() entry.root:DestroyWidget() end)
    end
end

local function OnToggle(params)
    if type(params) ~= "table" or params.active == false then return end
    if DnD and rawget(DnD, "JustDropped") then return end
    local widget = params.widget
    if not IsValid(widget) then return end
    local id = Try(function() return widget:GetId() end)
    local entry = id and hitById[id]
    if not entry then return end
    UIDropdown.Toggle(entry.root)
end

local function OnOptionClick(params)
    if type(params) ~= "table" or params.active == false then return end
    local widget = params.widget
    if not IsValid(widget) then return end
    local id = Try(function() return widget:GetId() end)
    local ref = id and optionByWidgetId[id]
    if not ref then return end
    local item = ref.item
    if not item or item.disabled then return end
    local entry = ref.popup and ref.popup.dropdown or nil
    if not entry or active ~= ref.popup then return end
    ClosePopup()
    ApplySelection(entry, item.id, false)
end

if not handlerRegistered then
    handlerRegistered = true
    pcall(common.RegisterReactionHandler, OnToggle, REACTION_TOGGLE)
    pcall(common.RegisterReactionHandler, OnOptionClick, REACTION_OPTION)
end

Global("UIDropdown", UIDropdown)

-- Usage:
-- local dd = UIDropdown.Create(parent, "MyDropdown", 16, 16, 280, {
--     placeholder = Wide("Выберите значение"),
--     selectedId = "high",
--     items = {
--         { id = "auto", label = Wide("Автоматически") },
--         { id = "high", label = Wide("Высокое") },
--         { id = "off", label = Wide("Отключено"), disabled = true },
--     },
--     onChange = function(root, id, item) end,
-- })
-- UIDropdown.Toggle(dd) / Open / Close / IsOpen
-- UIDropdown.SetValue(dd, "low") / GetSelected(dd) / GetSelectedItem(dd)
-- UIDropdown.SetItems(dd, items, { selectedId = "high" })
-- UIDropdown.SetPlaceholder(dd, Wide("...")) / SetEnabled(dd, false) / Destroy(dd)
