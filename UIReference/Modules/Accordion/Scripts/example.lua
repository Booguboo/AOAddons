-- Accordion: vertical stack of collapsible cards with flat 36 px headers.
-- Self-contained helper.

local GROUP = "UIRefAccordion"
local REACTION_HEADER = "ui_accordion_header_click"
local ADDON_NAME = "UIReference"
local HEADER_H = 36
local GAP = 6
local TITLE_X = 12
local ICON_RIGHT = 12
local ICON_W = 20
local TITLE_RIGHT = 48
local DEFAULT_BODY_H = 70

local entries = {}   -- root widget id -> entry
local headerById = {} -- header button id -> { entry = entry, card = card }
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
            sizeY = h or HEADER_H,
        })
    end)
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

local function Layout(entry)
    local y = 0
    for _, card in ipairs(entry.cards) do
        card.y = y
        SetPlacement(card.header, 0, y, entry.width, HEADER_H)
        SetPlacement(card.body, 0, y + HEADER_H, entry.width, card.bodyHeight)
        local title = Child(card.header, "AccordionHeaderTitle")
        local expandIcon = Child(card.header, "AccordionExpandIcon")
        local collapseIcon = Child(card.header, "AccordionCollapseIcon")
        local iconX = entry.width - ICON_RIGHT - ICON_W
        local iconY = math.floor((HEADER_H - ICON_W) / 2)
        SetPlacement(title, TITLE_X, 1, math.max(20, entry.width - TITLE_X - TITLE_RIGHT), HEADER_H)
        SetPlacement(expandIcon, iconX, iconY, ICON_W, ICON_W)
        SetPlacement(collapseIcon, iconX, iconY, ICON_W, ICON_W)
        if IsValid(expandIcon) then pcall(function() expandIcon:Show(not card.expanded) end) end
        if IsValid(collapseIcon) then pcall(function() collapseIcon:Show(card.expanded) end) end
        if IsValid(card.body) then
            pcall(function() card.body:Show(card.expanded) end)
        end
        y = y + HEADER_H + (card.expanded and card.bodyHeight or 0) + GAP
    end
    entry.height = math.max(HEADER_H, y - GAP)
    SetPlacement(entry.root, entry.x, entry.y, entry.width, entry.height)
end

local UIAccordion = {}

function UIAccordion.Create(parent, name, x, y, width, opts)
    opts = opts or {}
    local form = rawget(_G, "mainForm") or Try(common.GetAddonMainForm, ADDON_NAME)
    if not form then return nil end
    local group = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    if not group then
        pcall(common.LogError, ADDON_NAME, "accordion: template group UIRefAccordion not found")
        return nil
    end
    local function Desc(templateName)
        return Try(function() return group:GetWidget(templateName) end)
    end
    local rootDesc = Desc("AccordionRoot")
    local headerDesc = Desc("AccordionHeader")
    local bodyDesc = Desc("AccordionBody")
    if not (rootDesc and headerDesc and bodyDesc) then
        pcall(common.LogError, ADDON_NAME, "accordion: required templates are missing")
        return nil
    end

    local w = math.max(240, tonumber(width) or 600)
    local root = Try(function() return form:CreateChildByDesc(rootDesc) end)
    if not root then return nil end
    if parent then pcall(function() parent:AddChild(root) end) end
    pcall(function() root:SetName(name) end)
    SetPlacement(root, x or 0, y or 0, w, HEADER_H)
    pcall(function() root:Show(true) end)

    local rootId = Try(function() return root:GetId() end)
    if not rootId then
        pcall(function() root:DestroyWidget() end)
        return nil
    end
    local entry = {
        id = rootId,
        root = root,
        form = form,
        name = name,
        x = x or 0,
        y = y or 0,
        width = w,
        height = HEADER_H,
        cards = {},
        cardsById = {},
        single = opts.single == true,
        onToggle = type(opts.onToggle) == "function" and opts.onToggle or nil,
    }
    entries[rootId] = entry

    for index, raw in ipairs(opts.cards or {}) do
        local def = type(raw) == "table" and raw or { title = raw }
        local id = def.id ~= nil and tostring(def.id) or tostring(index)
        local card = {
            id = id,
            title = def.title or id,
            expanded = def.expanded == true,
            bodyHeight = math.max(24, tonumber(def.bodyHeight) or DEFAULT_BODY_H),
            onToggle = type(def.onToggle) == "function" and def.onToggle or nil,
        }

        local header = Try(function() return form:CreateChildByDesc(headerDesc) end)
        local body = Try(function() return form:CreateChildByDesc(bodyDesc) end)
        if header and body then
            pcall(function() root:AddChild(header) end)
            pcall(function() root:AddChild(body) end)
            pcall(function() header:SetName(name .. "Header_" .. id) end)
            pcall(function() body:SetName(name .. "Body_" .. id) end)
            pcall(function() header:Show(true) end)
            pcall(function() body:Show(card.expanded) end)
            SetPlacement(body, 0, HEADER_H, w, card.bodyHeight)
            SetText(Child(header, "AccordionHeaderTitle"), card.title)
            card.header = header
            card.body = body
            local headerId = Try(function() return header:GetId() end)
            if headerId then headerById[headerId] = { entry = entry, card = card } end
            entry.cards[#entry.cards + 1] = card
            entry.cardsById[id] = card
        end
    end

    Layout(entry)
    return root
end

function UIAccordion.SetExpanded(root, id, expanded, silent)
    local entry = EnsureEntry(root)
    if not entry then return end
    local card = entry.cardsById[id ~= nil and tostring(id) or ""]
    if not card then return end
    expanded = expanded == true
    if entry.single and expanded then
        for _, other in ipairs(entry.cards) do
            if other ~= card then other.expanded = false end
        end
    end
    local changed = card.expanded ~= expanded
    card.expanded = expanded
    Layout(entry)
    if changed and not silent then
        if type(card.onToggle) == "function" then
            pcall(card.onToggle, card, expanded, entry.root)
        end
        if type(entry.onToggle) == "function" then
            pcall(entry.onToggle, card.id, expanded, card, entry.root)
        end
    end
end

function UIAccordion.Toggle(root, id)
    local entry = EnsureEntry(root)
    local card = entry and entry.cardsById[id ~= nil and tostring(id) or ""]
    if not card then return end
    UIAccordion.SetExpanded(root, card.id, not card.expanded, false)
end

function UIAccordion.IsExpanded(root, id)
    local entry = EnsureEntry(root)
    local card = entry and entry.cardsById[id ~= nil and tostring(id) or ""]
    return card ~= nil and card.expanded == true
end

function UIAccordion.GetBody(root, id)
    local entry = EnsureEntry(root)
    local card = entry and entry.cardsById[id ~= nil and tostring(id) or ""]
    return card and card.body or nil
end

function UIAccordion.SetTitle(root, id, title)
    local entry = EnsureEntry(root)
    local card = entry and entry.cardsById[id ~= nil and tostring(id) or ""]
    if not card then return end
    card.title = title
    SetText(Child(card.header, "AccordionHeaderTitle"), title)
end

function UIAccordion.Refresh(root)
    local entry = EnsureEntry(root)
    if entry then Layout(entry) end
end

function UIAccordion.Destroy(root)
    local entry = EnsureEntry(root)
    if not entry then return end
    entries[entry.id] = nil
    for _, card in ipairs(entry.cards) do
        local headerId = card.header and Try(function() return card.header:GetId() end)
        if headerId then headerById[headerId] = nil end
    end
    if IsValid(entry.root) then
        pcall(function() entry.root:DestroyWidget() end)
    end
end

local function OnHeaderClick(params)
    if type(params) ~= "table" or params.active == false then return end
    local widget = params.widget
    if not IsValid(widget) then return end
    local id = Try(function() return widget:GetId() end)
    local ref = id and headerById[id]
    if not ref then return end
    UIAccordion.SetExpanded(ref.entry.root, ref.card.id, not ref.card.expanded, false)
end

if not handlerRegistered then
    handlerRegistered = true
    pcall(common.RegisterReactionHandler, OnHeaderClick, REACTION_HEADER)
end

Global("UIAccordion", UIAccordion)

-- Usage:
-- local acc = UIAccordion.Create(parent, "MyAccordion", 16, 182, 812, {
--     single = false,
--     cards = {
--         { id = "one", title = Wide("Заголовок 1"), bodyHeight = 70, expanded = true },
--         { id = "two", title = Wide("Заголовок 2"), bodyHeight = 44 },
--     },
--     onToggle = function(id, expanded, card, root) end,
-- })
-- local body = UIAccordion.GetBody(acc, "one")
-- -- add children to body (coordinates relative to body panel)
-- UIAccordion.SetExpanded(acc, "two", true)
-- UIAccordion.SetTitle(acc, "one", Wide("Новый заголовок"))
