-- SearchField: single-line search input with icon, placeholder and clear button.
-- Self-contained helper; copy together with Modules/SearchField.

local GROUP = "UIRefSearchField"
local REACTION_CHANGED = "ui_search_changed"
local REACTION_ENTER = "ui_search_enter"
local REACTION_ESC = "ui_search_esc"
local REACTION_FOCUS = "ui_search_focus"
local REACTION_CLEAR = "ui_search_clear_click"
local ADDON_NAME = "UIReference"

local HEIGHT = 32
local MIN_WIDTH = 160
local DEFAULT_WIDTH = 280
local ICON_X = 10
local ICON_Y = 8
local ICON_SIZE = 16
local EDIT_X = 32
local EDIT_Y = 4
local EDIT_H = 24
local EDIT_RIGHT_INSET = 30
local CLEAR_SIZE = 20
local CLEAR_X_RIGHT = 8
local CLEAR_Y = 6
local FOCUS_X = 8
local FOCUS_Y = 28
local FOCUS_H = 2
local DISABLED_FADE = 0.4

local entriesByEdit = {}   -- edit widget id -> entry
local entriesByClear = {}  -- clear button widget id -> entry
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

local function ToPlain(value)
    if value == nil then return "" end
    if type(value) == "string" then return value end
    local ok, plain = pcall(userMods.FromWString, value)
    if ok and type(plain) == "string" then return plain end
    return tostring(value)
end

local function SetTextWidget(widget, value)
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
            sizeY = h or HEIGHT,
        })
    end)
end

local function GetRawText(edit)
    if not IsValid(edit) then return nil end
    return Try(function() return edit:GetText() end)
end

local function IsEmpty(entry)
    local raw = GetRawText(entry.edit)
    if raw == nil then return true end
    return ToPlain(raw) == ""
end

local function UpdateState(entry)
    local empty = IsEmpty(entry)
    local hasText = not empty
    local showPlaceholder = entry.placeholderWide ~= nil
        and entry.placeholderWide ~= ""
        and not entry.focused
        and empty
    if IsValid(entry.placeholder) then
        pcall(function() entry.placeholder:Show(showPlaceholder) end)
    end
    if IsValid(entry.focusBar) then
        pcall(function() entry.focusBar:Show(entry.focused and not entry.disabled) end)
    end
    if IsValid(entry.clearButton) then
        pcall(function() entry.clearButton:Show(hasText and not entry.disabled) end)
    end
    if IsValid(entry.root) then
        pcall(function() entry.root:SetFade(entry.disabled and DISABLED_FADE or 1) end)
    end
end

local function EnsureEntryByRoot(root)
    local edit = Child(root, "SearchEdit")
    if not IsValid(edit) then return nil end
    local id = Try(function() return edit:GetId() end)
    if not id then return nil end
    local entry = entriesByEdit[id]
    if not entry or entry.root ~= root or not IsValid(entry.root) then return nil end
    return entry
end

local function EntryFromParams(params, lookup)
    if type(params) ~= "table" then return nil end
    local widget = params.widget
    if not IsValid(widget) then return nil end
    local id = Try(function() return widget:GetId() end)
    if not id then return nil end
    local entry = lookup[id]
    if not entry or not IsValid(entry.root) then return nil end
    return entry
end

local function SetTextInternal(entry, value)
    local wide = ToWide(value or "")
    pcall(function() entry.edit:SetText(wide or "") end)
    UpdateState(entry)
end

local function FireChange(entry, raw)
    if type(entry.onChange) == "function" then
        pcall(entry.onChange, entry.root, raw, ToPlain(raw))
    end
end

local UISearchField = {}

function UISearchField.Create(parent, name, x, y, width, opts)
    opts = opts or {}
    local form = rawget(_G, "mainForm") or Try(common.GetAddonMainForm, ADDON_NAME)
    if not form then return nil end
    local group = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    if not group then
        pcall(common.LogError, ADDON_NAME, "searchfield: template group UIRefSearchField not found")
        return nil
    end
    local desc = Try(function() return group:GetWidget("SearchRoot") end)
    if not desc then
        pcall(common.LogError, ADDON_NAME, "searchfield: root template is missing")
        return nil
    end

    local root = Try(function() return form:CreateChildByDesc(desc) end)
    if not root then return nil end
    if parent then pcall(function() parent:AddChild(root) end) end
    pcall(function() root:SetName(name) end)
    pcall(function() root:SetPriority(tonumber(opts.priority) or 10) end)

    local w = math.max(MIN_WIDTH, tonumber(width) or DEFAULT_WIDTH)
    SetPlacement(root, x or 0, y or 0, w, HEIGHT)

    local edit = Child(root, "SearchEdit")
    local placeholder = Child(root, "SearchPlaceholder")
    local clearButton = Child(root, "SearchClearButton")
    local focusBar = Child(root, "SearchFocus")
    local icon = Child(root, "SearchIcon")
    if not (edit and placeholder and clearButton and focusBar) then
        pcall(function() root:DestroyWidget() end)
        return nil
    end

    local editW = math.max(40, w - EDIT_X - EDIT_RIGHT_INSET)
    SetPlacement(edit, EDIT_X, EDIT_Y, editW, EDIT_H)
    SetPlacement(placeholder, EDIT_X, EDIT_Y, editW, EDIT_H)
    SetPlacement(clearButton, w - CLEAR_X_RIGHT - CLEAR_SIZE, CLEAR_Y, CLEAR_SIZE, CLEAR_SIZE)
    SetPlacement(focusBar, FOCUS_X, FOCUS_Y, math.max(20, w - FOCUS_X * 2), FOCUS_H)
    if IsValid(icon) then
        SetPlacement(icon, ICON_X, ICON_Y, ICON_SIZE, ICON_SIZE)
    end

    local editId = Try(function() return edit:GetId() end)
    if not editId then
        pcall(function() root:DestroyWidget() end)
        return nil
    end

    local entry = {
        root = root,
        edit = edit,
        placeholder = placeholder,
        clearButton = clearButton,
        focusBar = focusBar,
        placeholderWide = nil,
        focused = false,
        disabled = false,
        appliedDisabled = false,
        onChange = type(opts.onChange) == "function" and opts.onChange or nil,
        onSubmit = type(opts.onSubmit) == "function" and opts.onSubmit or nil,
        onClear = type(opts.onClear) == "function" and opts.onClear or nil,
        onEscape = type(opts.onEscape) == "function" and opts.onEscape or nil,
        onFocus = type(opts.onFocus) == "function" and opts.onFocus or nil,
    }
    entriesByEdit[editId] = entry

    local clearId = Try(function() return clearButton:GetId() end)
    if clearId then entriesByClear[clearId] = entry end

    local glyph = Child(clearButton, "SearchClearGlyph")
    SetTextWidget(glyph, opts.clearGlyph or "X")

    UISearchField.SetPlaceholder(root, opts.placeholder)
    SetTextInternal(entry, opts.text or "")
    if opts.disabled == true then
        UISearchField.SetEnabled(root, false)
    else
        UpdateState(entry)
    end

    pcall(function() root:Show(true) end)
    return root
end

function UISearchField.SetPlaceholder(root, value)
    local entry = EnsureEntryByRoot(root)
    if not entry then return end
    entry.placeholderWide = ToWide(value or "")
    if entry.placeholderWide ~= nil then
        pcall(function() entry.placeholder:SetVal("value", entry.placeholderWide) end)
    end
    UpdateState(entry)
end

function UISearchField.GetText(root)
    local entry = EnsureEntryByRoot(root)
    return entry and GetRawText(entry.edit) or nil
end

function UISearchField.GetPlainText(root)
    local entry = EnsureEntryByRoot(root)
    if not entry then return nil end
    return ToPlain(GetRawText(entry.edit))
end

function UISearchField.SetText(root, value)
    local entry = EnsureEntryByRoot(root)
    if not entry then return end
    SetTextInternal(entry, value)
end

function UISearchField.Clear(root)
    UISearchField.SetText(root, "")
end

function UISearchField.Focus(root)
    local entry = EnsureEntryByRoot(root)
    if not entry or entry.disabled then return end
    entry.focused = true
    pcall(function() entry.edit:SetFocus(true) end)
    UpdateState(entry)
end

function UISearchField.Blur(root)
    local entry = EnsureEntryByRoot(root)
    if not entry then return end
    entry.focused = false
    pcall(function() entry.edit:SetFocus(false) end)
    UpdateState(entry)
end

function UISearchField.SetEnabled(root, enabled)
    local entry = EnsureEntryByRoot(root)
    if not entry then return end
    entry.disabled = enabled == false
    if entry.appliedDisabled ~= entry.disabled then
        pcall(function() entry.root:Enable(not entry.disabled) end)
        pcall(function() entry.edit:Enable(not entry.disabled) end)
        entry.appliedDisabled = entry.disabled
    end
    if entry.disabled then
        entry.focused = false
        pcall(function() entry.edit:SetFocus(false) end)
    end
    UpdateState(entry)
end

function UISearchField.IsEnabled(root)
    local entry = EnsureEntryByRoot(root)
    return entry ~= nil and entry.disabled ~= true
end

function UISearchField.SetClearGlyph(root, glyph)
    local entry = EnsureEntryByRoot(root)
    if not entry then return end
    SetTextWidget(Child(entry.clearButton, "SearchClearGlyph"), glyph or "X")
end

function UISearchField.BindChange(root, callback)
    local entry = EnsureEntryByRoot(root)
    if entry then entry.onChange = type(callback) == "function" and callback or nil end
end

function UISearchField.BindSubmit(root, callback)
    local entry = EnsureEntryByRoot(root)
    if entry then entry.onSubmit = type(callback) == "function" and callback or nil end
end

function UISearchField.BindClear(root, callback)
    local entry = EnsureEntryByRoot(root)
    if entry then entry.onClear = type(callback) == "function" and callback or nil end
end

function UISearchField.BindEscape(root, callback)
    local entry = EnsureEntryByRoot(root)
    if entry then entry.onEscape = type(callback) == "function" and callback or nil end
end

function UISearchField.BindFocus(root, callback)
    local entry = EnsureEntryByRoot(root)
    if entry then entry.onFocus = type(callback) == "function" and callback or nil end
end

function UISearchField.Destroy(root)
    local entry = EnsureEntryByRoot(root)
    if not entry then return end
    local editId = Try(function() return entry.edit:GetId() end)
    if editId then entriesByEdit[editId] = nil end
    local clearId = Try(function() return entry.clearButton:GetId() end)
    if clearId then entriesByClear[clearId] = nil end
    if IsValid(entry.root) then
        pcall(function() entry.root:DestroyWidget() end)
    end
end

local function OnChanged(params)
    local entry = EntryFromParams(params, entriesByEdit)
    if not entry then return end
    UpdateState(entry)
    FireChange(entry, GetRawText(entry.edit))
end

local function OnEnter(params)
    local entry = EntryFromParams(params, entriesByEdit)
    if not entry or entry.disabled then return end
    local raw = GetRawText(entry.edit)
    if type(entry.onSubmit) == "function" then
        pcall(entry.onSubmit, entry.root, raw, ToPlain(raw))
    end
end

local function OnEscape(params)
    local entry = EntryFromParams(params, entriesByEdit)
    if not entry or entry.disabled then return end
    local hadText = not IsEmpty(entry)
    if hadText then
        SetTextInternal(entry, "")
    end
    pcall(function() entry.edit:SetFocus(false) end)
    entry.focused = false
    UpdateState(entry)
    if hadText then
        if type(entry.onClear) == "function" then
            pcall(entry.onClear, entry.root)
        end
        FireChange(entry, GetRawText(entry.edit))
    end
    if type(entry.onEscape) == "function" then
        pcall(entry.onEscape, entry.root, hadText)
    end
end

local function OnFocus(params)
    local entry = EntryFromParams(params, entriesByEdit)
    if not entry then return end
    entry.focused = params.active == true and not entry.disabled
    UpdateState(entry)
    if type(entry.onFocus) == "function" then
        pcall(entry.onFocus, entry.root, entry.focused)
    end
end

local function OnClearClick(params)
    if type(params) ~= "table" or params.active == false then return end
    local entry = EntryFromParams(params, entriesByClear)
    if not entry or entry.disabled then return end
    SetTextInternal(entry, "")
    entry.focused = true
    pcall(function() entry.edit:SetFocus(true) end)
    UpdateState(entry)
    if type(entry.onClear) == "function" then
        pcall(entry.onClear, entry.root)
    end
    FireChange(entry, GetRawText(entry.edit))
end

if not handlersRegistered then
    handlersRegistered = true
    pcall(common.RegisterReactionHandler, OnChanged, REACTION_CHANGED)
    pcall(common.RegisterReactionHandler, OnEnter, REACTION_ENTER)
    pcall(common.RegisterReactionHandler, OnEscape, REACTION_ESC)
    pcall(common.RegisterReactionHandler, OnFocus, REACTION_FOCUS)
    pcall(common.RegisterReactionHandler, OnClearClick, REACTION_CLEAR)
end

Global("UISearchField", UISearchField)

-- Usage:
-- local search = UISearchField.Create(parent, "Search", 16, 16, 280, {
--     placeholder = Wide("Поиск..."),
--     text = "",
--     onChange = function(root, raw, plain) end,
--     onSubmit = function(root, raw, plain) end,
--     onClear = function(root) end,
--     onEscape = function(root, cleared) end,
--     onFocus = function(root, focused) end,
-- })
-- UISearchField.SetPlaceholder(search, Wide("Поиск по названию..."))
-- UISearchField.SetText(search, Wide("метка"))
-- UISearchField.GetText(search) / GetPlainText(search)
-- UISearchField.Clear(search) / Focus(search) / Blur(search)
-- UISearchField.SetEnabled(search, false)
-- UISearchField.SetClearGlyph(search, "X")
-- UISearchField.BindChange(search, function(root, raw, plain) end)
-- UISearchField.BindSubmit(search, function(root, raw, plain) end)
-- UISearchField.BindClear(search, function(root) end)
-- UISearchField.BindEscape(search, function(root, cleared) end)
-- UISearchField.BindFocus(search, function(root, focused) end)
-- UISearchField.Destroy(search)
