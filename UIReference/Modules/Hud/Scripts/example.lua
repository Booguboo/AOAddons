-- Hud: compact draggable collapsible HUD panel with a flat 36 px header.
-- Requires LibDnD (global DnD) for dragging.

local GROUP = "UIRefHud"
local REACTION_TOGGLE = "ui_hud_toggle_click"
local ADDON_NAME = "UIReference"
local HEADER_X = 4
local HEADER_Y = 4
local HEADER_H = 36
local COLLAPSED_H = 46
local CONTENT_TOP = 44
local CONTENT_X = 12
local CONTENT_BOTTOM_PAD = 10
local TOGGLE_SIZE = 32
local TOGGLE_Y = 6
local TOGGLE_RIGHT_INSET = 36

local entries = {}   -- root widget id -> entry
local toggleById = {} -- toggle button id -> entry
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
    if not IsValid(widget) or value == nil then return end
    pcall(function() widget:SetVal("value", ToWide(value)) end)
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
            sizeY = h or 32,
        })
    end)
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

local function SyncPosition(entry)
    local place = Try(function() return entry.root:GetPlacementPlain() end)
    if type(place) == "table" then
        entry.x = tonumber(place.posX) or entry.x
        entry.y = tonumber(place.posY) or entry.y
    end
end

local function ApplyCollapsed(entry, silent)
    local width = entry.width
    local collapsed = entry.collapsed == true
    SyncPosition(entry)

    local height = collapsed and COLLAPSED_H or (CONTENT_TOP + entry.bodyHeight + CONTENT_BOTTOM_PAD)
    entry.height = height
    SetPlacement(entry.root, entry.x, entry.y, width, height)
    SetPlacement(entry.header, HEADER_X, HEADER_Y, width - HEADER_X * 2, HEADER_H)
    SetPlacement(entry.title, 14, 8, math.max(40, width - 56), 28)
    SetPlacement(entry.toggle, width - TOGGLE_RIGHT_INSET, TOGGLE_Y, TOGGLE_SIZE, TOGGLE_SIZE)
    SetPlacement(entry.content, CONTENT_X, CONTENT_TOP, width - CONTENT_X * 2, entry.bodyHeight)
    if IsValid(entry.content) then
        pcall(function() entry.content:Show(not collapsed) end)
    end
    local expandIcon = Child(entry.toggle, "HudToggleExpandIcon")
    local collapseIcon = Child(entry.toggle, "HudToggleCollapseIcon")
    if IsValid(expandIcon) then pcall(function() expandIcon:Show(collapsed) end) end
    if IsValid(collapseIcon) then pcall(function() collapseIcon:Show(not collapsed) end) end

    if not silent and type(entry.onToggle) == "function" then
        pcall(entry.onToggle, collapsed, entry.root)
    end
end

local UIHud = {}

function UIHud.Create(parent, name, x, y, width, opts)
    opts = opts or {}
    local form = rawget(_G, "mainForm") or Try(common.GetAddonMainForm, ADDON_NAME)
    if not form then return nil end
    local group = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    if not group then
        pcall(common.LogError, ADDON_NAME, "hud: template group UIRefHud not found")
        return nil
    end
    local function Desc(templateName)
        return Try(function() return group:GetWidget(templateName) end)
    end
    local rootDesc = Desc("HudPanel")
    local headerDesc = Desc("HudHeader")
    local titleDesc = Desc("HudTitle")
    local toggleDesc = Desc("HudToggleButton")
    local contentDesc = Desc("HudContent")
    if not (rootDesc and headerDesc and titleDesc and toggleDesc and contentDesc) then
        pcall(common.LogError, ADDON_NAME, "hud: required templates are missing")
        return nil
    end

    local w = math.max(220, tonumber(width) or 330)
    local bodyHeight = math.max(24, tonumber(opts.bodyHeight) or 86)
    local screenW, screenH = GetScreenSize()
    local posX = tonumber(x) or 24
    local posY = tonumber(y) or 96
    local height = opts.collapsed and COLLAPSED_H or (CONTENT_TOP + bodyHeight + CONTENT_BOTTOM_PAD)
    posX = math.max(8, math.min(posX, math.max(8, screenW - w - 8)))
    posY = math.max(8, math.min(posY, math.max(8, screenH - height - 8)))

    local root = Try(function() return form:CreateChildByDesc(rootDesc) end)
    if not root then return nil end
    if parent then pcall(function() parent:AddChild(root) end) end
    pcall(function() root:SetName(name) end)
    pcall(function() root:SetPriority(opts.priority or 550) end)
    SetPlacement(root, posX, posY, w, height)
    pcall(function() root:Show(true) end)

    local rootId = Try(function() return root:GetId() end)
    if not rootId then
        pcall(function() root:DestroyWidget() end)
        return nil
    end

    local function CreatePart(desc, parentWidget, partName, px, py, pw, ph, priority)
        local widget = Try(function() return form:CreateChildByDesc(desc) end)
        if not widget then return nil end
        if parentWidget then pcall(function() parentWidget:AddChild(widget) end) end
        pcall(function() widget:SetName(partName) end)
        if priority then pcall(function() widget:SetPriority(priority) end) end
        SetPlacement(widget, px, py, pw, ph)
        pcall(function() widget:Show(true) end)
        return widget
    end

    local header = CreatePart(headerDesc, root, name .. "Header", HEADER_X, HEADER_Y, w - HEADER_X * 2, HEADER_H, 1)
    local title = CreatePart(titleDesc, root, name .. "Title", 14, 8, math.max(40, w - 56), 28, 5)
    local toggle = CreatePart(toggleDesc, root, name .. "Toggle", w - TOGGLE_RIGHT_INSET, TOGGLE_Y, TOGGLE_SIZE, TOGGLE_SIZE, 10)
    local content = CreatePart(contentDesc, root, name .. "Content", CONTENT_X, CONTENT_TOP, w - CONTENT_X * 2, bodyHeight, 1)
    if not (header and title and toggle and content) then
        pcall(function() root:DestroyWidget() end)
        return nil
    end

    local entry = {
        id = rootId,
        root = root,
        header = header,
        title = title,
        toggle = toggle,
        content = content,
        x = posX,
        y = posY,
        width = w,
        height = height,
        bodyHeight = bodyHeight,
        collapsed = opts.collapsed == true,
        onToggle = type(opts.onToggle) == "function" and opts.onToggle or nil,
        visible = true,
    }
    entries[rootId] = entry

    local toggleId = Try(function() return toggle:GetId() end)
    if toggleId then toggleById[toggleId] = entry end

    UIHud.SetTitle(root, opts.title or "HUD")

    local dragKey = opts.dragKey or "UIReference.Hud"
    if DnD and type(DnD.Init) == "function" and IsValid(header) then
        local ok, err = pcall(DnD.Init, root, header, dragKey, true)
        if not ok then
            pcall(common.LogError, ADDON_NAME, "hud: DnD.Init failed: " .. tostring(err))
        end
    else
        pcall(common.LogError, ADDON_NAME, "hud: LibDnD is not available, dragging is disabled")
    end

    ApplyCollapsed(entry, true)
    return root
end

function UIHud.GetContent(hud)
    local entry = EnsureEntry(hud)
    return entry and entry.content or nil
end

function UIHud.SetTitle(hud, title)
    local entry = EnsureEntry(hud)
    if entry then SetText(entry.title, title) end
end

function UIHud.SetCollapsed(hud, collapsed, silent)
    local entry = EnsureEntry(hud)
    if not entry then return end
    collapsed = collapsed == true
    local changed = entry.collapsed ~= collapsed
    entry.collapsed = collapsed
    ApplyCollapsed(entry, silent == true or not changed)
end

function UIHud.IsCollapsed(hud)
    local entry = EnsureEntry(hud)
    return entry ~= nil and entry.collapsed == true
end

function UIHud.ToggleCollapsed(hud, silent)
    local entry = EnsureEntry(hud)
    if not entry then return end
    UIHud.SetCollapsed(hud, not entry.collapsed, silent)
end

function UIHud.Refresh(hud)
    local entry = EnsureEntry(hud)
    if entry then ApplyCollapsed(entry, true) end
end

function UIHud.Show(hud)
    local entry = EnsureEntry(hud)
    if not entry then return end
    pcall(function() entry.root:Show(true) end)
    entry.visible = true
end

function UIHud.Hide(hud)
    local entry = EnsureEntry(hud)
    if not entry then return end
    pcall(function() entry.root:Show(false) end)
    entry.visible = false
end

function UIHud.IsVisible(hud)
    local entry = EnsureEntry(hud)
    return entry ~= nil and entry.visible == true
end

function UIHud.Destroy(hud)
    local entry = EnsureEntry(hud)
    if not entry then return end
    entries[entry.id] = nil
    if entry.toggle then
        local toggleId = Try(function() return entry.toggle:GetId() end)
        if toggleId then toggleById[toggleId] = nil end
    end
    if DnD and type(DnD.Remove) == "function" then
        pcall(DnD.Remove, entry.root)
    end
    if IsValid(entry.root) then
        pcall(function() entry.root:DestroyWidget() end)
    end
end

local function OnToggleClick(params)
    if type(params) ~= "table" or params.active == false then return end
    local widget = params.widget
    if not IsValid(widget) then return end
    local id = Try(function() return widget:GetId() end)
    local entry = id and toggleById[id]
    if not entry then return end
    UIHud.SetCollapsed(entry.root, not entry.collapsed, false)
end

if not handlerRegistered then
    handlerRegistered = true
    pcall(common.RegisterReactionHandler, OnToggleClick, REACTION_TOGGLE)
end

Global("UIHud", UIHud)

-- Usage:
-- local hud = UIHud.Create(nil, "MyHud", 24, 96, 330, {
--     title = Wide("Сводка"),
--     bodyHeight = 86,
--     collapsed = false,
--     dragKey = "MyAddon.Hud",
--     onToggle = function(collapsed, hudWidget) end,
-- })
-- local content = UIHud.GetContent(hud)
-- -- add child widgets to content (coordinates relative to content panel)
-- UIHud.SetCollapsed(hud, true) / UIHud.ToggleCollapsed(hud)
-- UIHud.SetTitle(hud, Wide("Новый заголовок")) / UIHud.Show / Hide / Destroy
