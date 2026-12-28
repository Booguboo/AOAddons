-- TextButton: minimal self-contained helper for the reference module.
-- Copy this file together with Modules/TextButton if you need the same API.

local GROUP = "UIRefTextButton"
local REACTION = "ui_text_button_click"
local ADDON_NAME = "UIReference"
local DEFAULT_WIDTH = 120
local DEFAULT_HEIGHT = 32

local entries = {} -- button widget id -> entry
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

local function Child(button, name)
    if not IsValid(button) then return nil end
    return Try(function() return button:GetChildChecked(name, false) end)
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
            sizeX = w or DEFAULT_WIDTH,
            sizeY = h or DEFAULT_HEIGHT,
        })
    end)
end

local function Apply(entry)
    local button = entry.widget
    if not IsValid(button) then return end

    if entry.appliedDisabled ~= entry.disabled then
        pcall(function() button:Enable(not entry.disabled) end)
        entry.appliedDisabled = entry.disabled
    end

    local normal = Child(button, "TextButtonText")
    local danger = Child(button, "TextButtonTextDanger")
    local disabled = Child(button, "TextButtonTextDisabled")
    local width = entry.width or DEFAULT_WIDTH

    for _, widget in ipairs({ normal, danger, disabled }) do
        if IsValid(widget) then
            SetPlacement(widget, 0, 1, width, DEFAULT_HEIGHT)
            if entry.wideLabel ~= nil then
                pcall(function() widget:SetVal("value", entry.wideLabel) end)
            end
        end
    end

    local showNormal = not entry.disabled and not entry.danger
    local showDanger = not entry.disabled and entry.danger
    local showDisabled = entry.disabled
    if normal then pcall(function() normal:Show(showNormal) end) end
    if danger then pcall(function() danger:Show(showDanger) end) end
    if disabled then pcall(function() disabled:Show(showDisabled) end) end

    pcall(function() button:SetVariant(entry.selected and 1 or 0) end)
end

local function EnsureEntry(button)
    local id = Try(function() return button:GetId() end)
    if not id then return nil end
    local entry = entries[id]
    if not entry or entry.widget ~= button or not IsValid(entry.widget) then
        entry = {
            widget = button,
            width = DEFAULT_WIDTH,
            selected = false,
            danger = false,
            disabled = false,
            wideLabel = nil,
        }
        entries[id] = entry
    end
    return entry
end

local UITextButton = {}

function UITextButton.Create(parent, name, x, y, width, opts)
    opts = opts or {}
    local form = rawget(_G, "mainForm") or Try(common.GetAddonMainForm, ADDON_NAME)
    if not form then return nil end
    local group = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    local desc = group and Try(function() return group:GetWidget("TextButton") end)
    if not desc then return nil end
    local button = Try(function() return form:CreateChildByDesc(desc) end)
    if not button then return nil end

    if parent then pcall(function() parent:AddChild(button) end) end
    pcall(function() button:SetName(name) end)

    local entry = EnsureEntry(button)
    if not entry then
        pcall(function() button:DestroyWidget() end)
        return nil
    end
    entry.width = tonumber(width) or DEFAULT_WIDTH
    entry.selected = opts.selected == true
    entry.danger = opts.danger == true
    entry.disabled = opts.disabled == true
    entry.wideLabel = ToWide(opts.label or "")

    SetPlacement(button, x or 0, y or 0, entry.width, DEFAULT_HEIGHT)
    pcall(function() button:Show(true) end)
    Apply(entry)
    return button
end

function UITextButton.SetLabel(button, value)
    local entry = IsValid(button) and EnsureEntry(button)
    if not entry then return end
    entry.wideLabel = ToWide(value or "")
    Apply(entry)
end

function UITextButton.SetSelected(button, selected)
    local entry = IsValid(button) and EnsureEntry(button)
    if not entry then return end
    entry.selected = selected == true
    Apply(entry)
end

function UITextButton.IsSelected(button)
    local id = Try(function() return button:GetId() end)
    return id and entries[id] and entries[id].selected == true or false
end

function UITextButton.SetDanger(button, danger)
    local entry = IsValid(button) and EnsureEntry(button)
    if not entry then return end
    entry.danger = danger == true
    Apply(entry)
end

function UITextButton.SetEnabled(button, enabled)
    local entry = IsValid(button) and EnsureEntry(button)
    if not entry then return end
    entry.disabled = enabled == false
    Apply(entry)
end

function UITextButton.BindClick(button, callback)
    local entry = IsValid(button) and EnsureEntry(button)
    if not entry then return end
    entry.onClick = callback
end

local function OnClick(params)
    if type(params) ~= "table" or params.active == false then return end
    if DnD and rawget(DnD, "JustDropped") then return end
    local widget = params.widget
    if not IsValid(widget) then return end
    local id = Try(function() return widget:GetId() end)
    local entry = id and entries[id]
    if entry and type(entry.onClick) == "function" then
        pcall(entry.onClick, entry.widget)
    end
end

if not handlerRegistered then
    handlerRegistered = true
    pcall(common.RegisterReactionHandler, OnClick, REACTION)
end

Global("UITextButton", UITextButton)

-- Usage:
-- local button = UITextButton.Create(panel, "SaveButton", 16, 16, 120, {
--     label = Wide("Сохранить"),
--     selected = false,
--     danger = false,
--     disabled = false,
-- })
-- UITextButton.BindClick(button, function(b) ... end)
-- UITextButton.SetSelected(button, true)
-- UITextButton.SetDanger(button, true)
-- UITextButton.SetEnabled(button, false)
-- UITextButton.SetLabel(button, Wide("Готово"))
