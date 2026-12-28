-- Checkbox: minimal self-contained helper for the reference checkbox module.
-- Copy this file together with Modules/Checkbox if you need the same API.

local GROUP = "UIRefCheckbox"
local REACTION = "ui_checkbox_click"
local ADDON_NAME = "UIReference"
local DEFAULT_SIZE = 16

local entries = {} -- checkbox widget id -> entry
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

local function Apply(entry)
    local button = entry.widget
    if not IsValid(button) then return end
    if entry.appliedDisabled ~= entry.disabled then
        pcall(function() button:Enable(not entry.disabled) end)
        entry.appliedDisabled = entry.disabled
    end
    pcall(function() button:SetVariant(entry.checked and 1 or 0) end)
end

local function EnsureEntry(button)
    local id = Try(function() return button:GetId() end)
    if not id then return nil end
    local entry = entries[id]
    if not entry or entry.widget ~= button or not IsValid(entry.widget) then
        entry = { widget = button, checked = false, disabled = false, size = DEFAULT_SIZE }
        entries[id] = entry
    end
    return entry
end

local UICheckbox = {}

function UICheckbox.Create(parent, name, x, y, checked, opts)
    opts = opts or {}
    local form = rawget(_G, "mainForm") or Try(common.GetAddonMainForm, ADDON_NAME)
    if not form then return nil end
    local group = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    local desc = group and Try(function() return group:GetWidget("Checkbox") end)
    if not desc then return nil end
    local button = Try(function() return form:CreateChildByDesc(desc) end)
    if not button then return nil end

    if parent then pcall(function() parent:AddChild(button) end) end
    pcall(function() button:SetName(name) end)

    local size = tonumber(opts.size) or DEFAULT_SIZE
    local entry = EnsureEntry(button)
    if not entry then
        pcall(function() button:DestroyWidget() end)
        return nil
    end
    entry.size = size
    entry.checked = checked == true
    entry.disabled = opts.disabled == true

    pcall(function()
        button:SetPlacementPlain({
            alignX = WIDGET_ALIGN_LOW,
            alignY = WIDGET_ALIGN_LOW,
            posX = x or 0,
            posY = y or 0,
            sizeX = size,
            sizeY = size,
        })
    end)
    pcall(function() button:Show(true) end)
    Apply(entry)
    return button
end

function UICheckbox.SetChecked(button, checked, silent)
    local entry = IsValid(button) and EnsureEntry(button)
    if not entry then return end
    entry.checked = checked == true
    Apply(entry)
    if not silent and type(entry.onChange) == "function" then
        pcall(entry.onChange, entry.widget, entry.checked)
    end
end

function UICheckbox.IsChecked(button)
    local id = Try(function() return button:GetId() end)
    return id and entries[id] and entries[id].checked == true or false
end

function UICheckbox.SetEnabled(button, enabled)
    local entry = IsValid(button) and EnsureEntry(button)
    if not entry then return end
    entry.disabled = enabled == false
    Apply(entry)
end

function UICheckbox.BindChange(button, callback)
    local entry = IsValid(button) and EnsureEntry(button)
    if not entry then return end
    entry.onChange = callback
end

local function OnClick(params)
    if type(params) ~= "table" or params.active == false then return end
    if DnD and rawget(DnD, "JustDropped") then return end
    local widget = params.widget
    if not IsValid(widget) then return end
    local id = Try(function() return widget:GetId() end)
    local entry = id and entries[id]
    if not entry or entry.disabled then return end
    entry.checked = not entry.checked
    Apply(entry)
    if type(entry.onChange) == "function" then
        pcall(entry.onChange, entry.widget, entry.checked)
    end
end

if not handlerRegistered then
    handlerRegistered = true
    pcall(common.RegisterReactionHandler, OnClick, REACTION)
end

Global("UICheckbox", UICheckbox)

-- Usage:
-- local cb = UICheckbox.Create(panel, "EnabledCheckbox", 16, 16, true, { size = 16 })
-- UICheckbox.BindChange(cb, function(button, checked)
--     -- ...
-- end)
-- UICheckbox.SetChecked(cb, false, true)   -- без вызова onChange
-- UICheckbox.SetEnabled(cb, false)         -- серый disabled
