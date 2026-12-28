-- IconButton32: minimal self-contained helper.
-- Copy this file together with Modules/IconButton32 if you need the same API.

local GROUP = "UIRefIconButton32"          -- rename to your group if needed
local REACTION = "ui_icon_button_click"    -- prefer an addon-specific prefix in a real addon

local entries = {} -- widgetId -> entry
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

local function Child(button, childName)
    if not IsValid(button) then return nil end
    return Try(function() return button:GetChildChecked(childName, false) end)
end

-- AllodsSystem has different optical bearings for "X" and "...":
-- at 13 px "X" visually sits ~1.4 px left and ~2 px above the box center,
-- while "..." sits ~0.7 px left and ~2 px below. These offsets center the
-- visible glyphs, not just the line box. Adjust for other strings if needed.
local function TextOffset(value)
    if value == "X" then return 1, 2 end
    if value == "..." then return 1, -2 end
    return 0, 0
end

local function ApplyTextPlacement(button, value)
    local dx, dy = TextOffset(value)
    local texts = {
        Child(button, "IconButton32Text"),
        Child(button, "IconButton32TextDisabled"),
    }
    for _, widget in ipairs(texts) do
        if IsValid(widget) then
            pcall(function()
                widget:SetPlacementPlain({
                    alignX = WIDGET_ALIGN_LOW,
                    alignY = WIDGET_ALIGN_LOW,
                    posX = dx,
                    posY = dy,
                    sizeX = 32,
                    sizeY = 32,
                })
            end)
        end
    end
end

local function Apply(entry)
    local button = entry.widget
    if not IsValid(button) then return end

    if entry.appliedDisabled ~= entry.disabled then
        pcall(function() button:Enable(not entry.disabled) end)
        entry.appliedDisabled = entry.disabled
    end

    local icon = Child(button, "IconButton32Icon")
    local iconDisabled = Child(button, "IconButton32IconDisabled")
    local text = Child(button, "IconButton32Text")
    local textDisabled = Child(button, "IconButton32TextDisabled")

    if entry.text ~= nil then
        if icon then pcall(function() icon:Show(false) end) end
        if iconDisabled then pcall(function() iconDisabled:Show(false) end) end
        if text then pcall(function() text:Show(not entry.disabled) end) end
        if textDisabled then pcall(function() textDisabled:Show(entry.disabled) end) end
    else
        if text then pcall(function() text:Show(false) end) end
        if textDisabled then pcall(function() textDisabled:Show(false) end) end
        if icon then pcall(function() icon:Show(not entry.disabled) end) end
        if iconDisabled then pcall(function() iconDisabled:Show(entry.disabled) end) end
    end

    pcall(function() button:SetVariant(entry.selected and 1 or 0) end)
end

local function EnsureEntry(button)
    local id = Try(function() return button:GetId() end)
    if not id then return nil end
    local entry = entries[id]
    if not entry or entry.widget ~= button or not IsValid(entry.widget) then
        entry = { widget = button, selected = false, disabled = false, text = nil }
        entries[id] = entry
    end
    return entry
end

local IconButton32 = {}

function IconButton32.Create(parent, name, x, y)
    local form = rawget(_G, "mainForm") or Try(common.GetAddonMainForm, "UIReference")
    if not form then return nil end
    local group = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    local desc = group and Try(function() return group:GetWidget("IconButton32") end)
    if not desc then return nil end
    local button = Try(function() return form:CreateChildByDesc(desc) end)
    if not button then return nil end
    if parent then pcall(function() parent:AddChild(button) end) end
    pcall(function() button:SetName(name) end)
    pcall(function()
        button:SetPlacementPlain({
            alignX = WIDGET_ALIGN_LOW,
            alignY = WIDGET_ALIGN_LOW,
            posX = x or 0,
            posY = y or 0,
            sizeX = 32,
            sizeY = 32,
        })
    end)
    pcall(function() button:Show(true) end)
    local entry = EnsureEntry(button)
    if entry then Apply(entry) end
    return button
end

function IconButton32.SetSelected(button, selected)
    local entry = IsValid(button) and EnsureEntry(button)
    if not entry then return end
    entry.selected = selected == true
    Apply(entry)
end

function IconButton32.SetEnabled(button, enabled)
    local entry = IsValid(button) and EnsureEntry(button)
    if not entry then return end
    entry.disabled = enabled == false
    Apply(entry)
end

function IconButton32.SetText(button, value)
    local entry = IsValid(button) and EnsureEntry(button)
    if not entry then return end
    entry.text = value ~= nil and tostring(value) or nil
    if entry.text ~= nil then
        -- For non-ASCII text convert through the same Wide()/ToWString helper as the addon.
        local ok, wide = pcall(userMods.ToWString, entry.text)
        if ok and wide ~= nil then
            local text = Child(button, "IconButton32Text")
            local textDisabled = Child(button, "IconButton32TextDisabled")
            if text then pcall(function() text:SetVal("value", wide) end) end
            if textDisabled then pcall(function() textDisabled:SetVal("value", wide) end) end
        end
        ApplyTextPlacement(button, entry.text)
    end
    Apply(entry)
end

function IconButton32.SetIcon(button)
    IconButton32.SetText(button, nil)
end

function IconButton32.IsSelected(button)
    local id = Try(function() return button:GetId() end)
    return id and entries[id] and entries[id].selected == true or false
end

function IconButton32.EnableDrag(button, dragKey)
    if not IsValid(button) then return false end
    if not (DnD and type(DnD.Init) == "function") then return false end
    local key = dragKey or "UIReference.IconButton32"
    local ok, err = pcall(DnD.Init, button, button, key, true)
    if not ok then return false end
    return true
end

function IconButton32.BindClick(button, callback)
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
        entry.onClick(entry.widget)
    end
end

if not handlerRegistered then
    handlerRegistered = true
    pcall(common.RegisterReactionHandler, OnClick, REACTION)
end

Global("IconButton32", IconButton32)

-- Usage:
-- local button = IconButton32.Create(panel, "SettingsButton", 24, 24)
-- IconButton32.SetSelected(button, true)
-- IconButton32.SetText(button, "X")             -- text instead of icon; optically centered
-- IconButton32.SetEnabled(button, false)         -- disabled background + disabled icon/text
-- IconButton32.SetIcon(button)                   -- back to icon mode
-- IconButton32.BindClick(button, function(b) IconButton32.SetSelected(b, not IconButton32.IsSelected(b)) end)
--
-- Replace REACTION with "<youraddon>_icon_button_click" in a real addon.
