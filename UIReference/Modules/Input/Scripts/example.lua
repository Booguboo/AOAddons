-- Input: single-line text input 32 px high based on WidgetEditLine.
-- Self-contained helper; copy together with Modules/Input.

local GROUP = "UIRefInput"
local REACTION_CHANGED = "ui_input_changed"
local REACTION_ENTER = "ui_input_enter"
local REACTION_ESC = "ui_input_esc"
local REACTION_FOCUS = "ui_input_focus"
local ADDON_NAME = "UIReference"
local HEIGHT = 32
local EDIT_X = 10
local EDIT_Y = 4
local EDIT_INSET = 10
local EDIT_HEIGHT = 24

local entries = {} -- edit widget id -> entry
local handlersRegistered = false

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

local function SetPlacement(widget, x, y, w, h)
    if not IsValid(widget) then return end
    pcall(function()
        widget:SetPlacementPlain({
            alignX = WIDGET_ALIGN_LOW,
            alignY = WIDGET_ALIGN_LOW,
            posX = x or 0,
            posY = y or 0,
            sizeX = w or 100,
            sizeY = h or HEIGHT,
        })
    end)
end

local function GetRawText(edit)
    if not IsValid(edit) then return nil end
    return Try(function() return edit:GetText() end)
end

local function IsEmpty(edit)
    local raw = GetRawText(edit)
    if raw == nil then return true end
    local ok, plain = pcall(userMods.FromWString, raw)
    if ok and type(plain) == "string" then return plain == "" end
    return raw == ""
end

local function UpdatePlaceholder(entry)
    if not IsValid(entry.placeholder) then return end
    local show = entry.placeholderWide ~= nil
        and entry.placeholderWide ~= ""
        and not entry.disabled
        and not entry.focused
        and IsEmpty(entry.edit)
    pcall(function() entry.placeholder:Show(show) end)
end

local function EnsureEntry(edit)
    local id = Try(function() return edit:GetId() end)
    if not id then return nil end
    local entry = entries[id]
    if not entry or entry.edit ~= edit or not IsValid(entry.edit) then
        return nil
    end
    return entry
end

local UIInput = {}

function UIInput.Create(parent, name, x, y, width, opts)
    opts = opts or {}
    local form = rawget(_G, "mainForm") or Try(common.GetAddonMainForm, ADDON_NAME)
    if not form then return nil end
    local group = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    local desc = group and Try(function() return group:GetWidget("Input") end)
    if not desc then return nil end
    local root = Try(function() return form:CreateChildByDesc(desc) end)
    if not root then return nil end

    if parent then pcall(function() parent:AddChild(root) end) end
    pcall(function() root:SetName(name) end)

    local w = math.max(80, tonumber(width) or 240)
    local edit = Child(root, "InputEdit")
    local placeholder = Child(root, "InputPlaceholder")
    if not edit or not placeholder then
        pcall(function() root:DestroyWidget() end)
        return nil
    end

    SetPlacement(root, x or 0, y or 0, w, HEIGHT)
    SetPlacement(edit, EDIT_X, EDIT_Y, w - EDIT_INSET * 2, EDIT_HEIGHT)
    SetPlacement(placeholder, EDIT_X, EDIT_Y, w - EDIT_INSET * 2, EDIT_HEIGHT)

    local id = Try(function() return edit:GetId() end)
    if not id then
        pcall(function() root:DestroyWidget() end)
        return nil
    end
    local entry = {
        root = root,
        edit = edit,
        placeholder = placeholder,
        placeholderWide = nil,
        focused = false,
        disabled = false,
        appliedDisabled = false,
    }
    entries[id] = entry

    pcall(function() root:Show(true) end)
    pcall(function() edit:Show(true) end)
    pcall(function() placeholder:Show(true) end)

    UIInput.SetPlaceholder(root, opts.placeholder)
    UIInput.SetText(root, opts.text)
    if opts.disabled == true then UIInput.SetEnabled(root, false) end
    return root
end

function UIInput.SetPlaceholder(input, value)
    local edit = IsValid(input) and Child(input, "InputEdit")
    local entry = edit and EnsureEntry(edit)
    if not entry then return end
    entry.placeholderWide = ToWide(value or "")
    if entry.placeholderWide ~= nil then
        pcall(function() entry.placeholder:SetVal("value", entry.placeholderWide) end)
    end
    UpdatePlaceholder(entry)
end

function UIInput.SetText(input, value)
    local edit = IsValid(input) and Child(input, "InputEdit")
    local entry = edit and EnsureEntry(edit)
    if not entry then return end
    local wide = ToWide(value or "")
    pcall(function() entry.edit:SetText(wide or "") end)
    UpdatePlaceholder(entry)
end

function UIInput.GetText(input)
    local edit = IsValid(input) and Child(input, "InputEdit")
    if not IsValid(edit) then return nil end
    return GetRawText(edit)
end

function UIInput.Clear(input)
    UIInput.SetText(input, "")
end

function UIInput.Focus(input)
    local edit = IsValid(input) and Child(input, "InputEdit")
    local entry = edit and EnsureEntry(edit)
    if not entry or entry.disabled then return end
    pcall(function() entry.edit:SetFocus(true) end)
    pcall(function() entry.edit:SetCursorPos(0) end)
end

function UIInput.SetEnabled(input, enabled)
    local edit = IsValid(input) and Child(input, "InputEdit")
    local entry = edit and EnsureEntry(edit)
    if not entry then return end
    entry.disabled = enabled == false
    if entry.appliedDisabled ~= entry.disabled then
        pcall(function() entry.root:Enable(not entry.disabled) end)
        pcall(function() entry.edit:Enable(not entry.disabled) end)
        entry.appliedDisabled = entry.disabled
    end
    UpdatePlaceholder(entry)
end

function UIInput.BindChange(input, callback)
    local edit = IsValid(input) and Child(input, "InputEdit")
    local entry = edit and EnsureEntry(edit)
    if entry then entry.onChange = callback end
end

function UIInput.BindEnter(input, callback)
    local edit = IsValid(input) and Child(input, "InputEdit")
    local entry = edit and EnsureEntry(edit)
    if entry then entry.onEnter = callback end
end

function UIInput.BindEscape(input, callback)
    local edit = IsValid(input) and Child(input, "InputEdit")
    local entry = edit and EnsureEntry(edit)
    if entry then entry.onEscape = callback end
end

function UIInput.BindFocus(input, callback)
    local edit = IsValid(input) and Child(input, "InputEdit")
    local entry = edit and EnsureEntry(edit)
    if entry then entry.onFocus = callback end
end

local function EntryFromParams(params)
    if type(params) ~= "table" then return nil end
    local widget = params.widget
    if not IsValid(widget) then return nil end
    return EnsureEntry(widget)
end

local function OnChanged(params)
    local entry = EntryFromParams(params)
    if not entry then return end
    UpdatePlaceholder(entry)
    if type(entry.onChange) == "function" then
        pcall(entry.onChange, entry.root, GetRawText(entry.edit))
    end
end

local function OnEnter(params)
    local entry = EntryFromParams(params)
    if not entry then return end
    if type(entry.onEnter) == "function" then
        pcall(entry.onEnter, entry.root, GetRawText(entry.edit))
    end
end

local function OnEscape(params)
    local entry = EntryFromParams(params)
    if not entry then return end
    if type(entry.onEscape) == "function" then
        pcall(entry.onEscape, entry.root)
    end
end

local function OnFocus(params)
    local entry = EntryFromParams(params)
    if not entry then return end
    entry.focused = params.active == true
    UpdatePlaceholder(entry)
    if type(entry.onFocus) == "function" then
        pcall(entry.onFocus, entry.root, entry.focused)
    end
end

if not handlersRegistered then
    handlersRegistered = true
    pcall(common.RegisterReactionHandler, OnChanged, REACTION_CHANGED)
    pcall(common.RegisterReactionHandler, OnEnter, REACTION_ENTER)
    pcall(common.RegisterReactionHandler, OnEscape, REACTION_ESC)
    pcall(common.RegisterReactionHandler, OnFocus, REACTION_FOCUS)
end

Global("UIInput", UIInput)

-- Usage:
-- local input = UIInput.Create(panel, "NameInput", 16, 60, 220, {
--     placeholder = Wide("Введите имя"),
--     text = "",
-- })
-- UIInput.BindChange(input, function(widget, rawWString) end)
-- UIInput.BindEnter(input, function(widget, rawWString) end)
-- UIInput.BindEscape(input, function(widget) end)
-- UIInput.SetText(input, Wide("Готово"))
-- UIInput.SetPlaceholder(input, Wide("Новое имя"))
-- UIInput.Focus(input)
-- UIInput.SetEnabled(input, false)
