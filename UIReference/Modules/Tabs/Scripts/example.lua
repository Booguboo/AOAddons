-- Tabs: segmented inset tab bar + content slot.
-- Self-contained helper (no TextButton dependency after the redesign).

local GROUP = "UIRefTabs"
local REACTION_TAB = "ui_tabs_click"
local ADDON_NAME = "UIReference"
local TAB_HEIGHT = 36
local TAB_MAX_WIDTH = 164
local BAR_HEIGHT = 36
local TAB_Y = 0
local SIDE = 0
local CONTENT_Y = 44

local tabsById = {}  -- root widget id -> tabs entry
local clickById = {} -- tab button widget id -> { entry = entry, tab = tab }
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

local function SetPlacement(widget, x, y, w, h)
    if not IsValid(widget) then return end
    pcall(function()
        widget:SetPlacementPlain({
            alignX = WIDGET_ALIGN_LOW,
            alignY = WIDGET_ALIGN_LOW,
            posX = x or 0,
            posY = y or 0,
            sizeX = w or 100,
            sizeY = h or TAB_HEIGHT,
        })
    end)
end

local function SafeId(value)
    return (tostring(value or ""):gsub("[^%w_]", "_"))
end

local function EnsureEntry(tabs)
    if not IsValid(tabs) then return nil end
    local id = Try(function() return tabs:GetId() end)
    if not id then return nil end
    local entry = tabsById[id]
    if not entry or entry.root ~= tabs or not IsValid(entry.root) then
        return nil
    end
    return entry
end

local function SetTabVisual(tab, selected)
    local button = tab.button
    if not IsValid(button) then return end
    local width = tab.width or TAB_MAX_WIDTH
    pcall(function() button:SetVariant(selected and 1 or 0) end)

    local normalText = Child(button, "TabButtonText")
    local activeText = Child(button, "TabButtonTextActive")
    local accent = Child(button, "TabButtonAccent")
    if normalText then
        SetPlacement(normalText, 0, 1, width, TAB_HEIGHT)
        pcall(function() normalText:Show(not selected) end)
    end
    if activeText then
        SetPlacement(activeText, 0, 1, width, TAB_HEIGHT)
        pcall(function() activeText:Show(selected) end)
    end
    if accent then
        SetPlacement(accent, 0, TAB_HEIGHT - 2, width, 2)
        pcall(function() accent:Show(selected) end)
    end
end

local function SetTabButtonLabel(tab, label)
    local button = tab.button
    if not IsValid(button) then return end
    tab.label = label
    local wide = ToWide(label)
    local normalText = Child(button, "TabButtonText")
    local activeText = Child(button, "TabButtonTextActive")
    if normalText then pcall(function() normalText:SetVal("value", wide or "") end) end
    if activeText then pcall(function() activeText:SetVal("value", wide or "") end) end
end

local function ApplySelection(entry, id, silent)
    local changed = entry.selectedId ~= id
    entry.selectedId = id
    for _, tab in ipairs(entry.tabs) do
        SetTabVisual(tab, tab.id == id)
    end
    for pageId, page in pairs(entry.pages) do
        if IsValid(page) then
            pcall(function() page:Show(pageId == id) end)
        end
    end
    if changed and not silent and type(entry.onChange) == "function" then
        pcall(entry.onChange, id, entry.tabsById[id], entry.root)
    end
end

local function DestroyButtons(entry)
    for _, tab in ipairs(entry.tabs) do
        local buttonId = tab.button and Try(function() return tab.button:GetId() end)
        if buttonId then clickById[buttonId] = nil end
        if IsValid(tab.button) then
            pcall(function() tab.button:DestroyWidget() end)
        end
    end
    entry.tabs = {}
    entry.tabsById = {}
end

local function BuildTabs(entry, defs)
    DestroyButtons(entry)
    defs = type(defs) == "table" and defs or {}
    local count = math.max(1, #defs)
    local baseW = math.floor(entry.width / count)

    for index, def in ipairs(defs) do
        local raw = type(def) == "table" and def or { id = tostring(index), label = tostring(def) }
        local id = raw.id ~= nil and tostring(raw.id) or tostring(index)
        local label = raw.label ~= nil and raw.label or id
        local button = Try(function() return entry.form:CreateChildByDesc(entry.tabButtonDesc) end)
        if button then
            local x = (index - 1) * baseW
            local tabW = (index == count) and (entry.width - x) or baseW
            pcall(function() entry.bar:AddChild(button) end)
            pcall(function() button:SetName(entry.name .. "Tab_" .. SafeId(id)) end)
            SetPlacement(button, x, TAB_Y, tabW, TAB_HEIGHT)
            pcall(function() button:Show(true) end)

            local tab = { id = id, label = label, button = button, width = tabW }
            SetTabButtonLabel(tab, label)
            SetTabVisual(tab, false)
            entry.tabs[#entry.tabs + 1] = tab
            entry.tabsById[id] = tab
            local buttonId = Try(function() return button:GetId() end)
            if buttonId then clickById[buttonId] = { entry = entry, tab = tab } end
        end
    end
end

local UITabs = {}

function UITabs.Create(parent, name, x, y, width, height, opts)
    opts = opts or {}
    local form = rawget(_G, "mainForm") or Try(common.GetAddonMainForm, ADDON_NAME)
    if not form then return nil end
    local group = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    if not group then
        pcall(common.LogError, ADDON_NAME, "tabs: template group UIRefTabs not found")
        return nil
    end
    local function Desc(templateName)
        return Try(function() return group:GetWidget(templateName) end)
    end
    local rootDesc = Desc("TabsRoot")
    local barDesc = Desc("TabsBar")
    local contentDesc = Desc("TabsContent")
    local buttonDesc = Desc("TabButton")
    if not (rootDesc and barDesc and contentDesc and buttonDesc) then
        pcall(common.LogError, ADDON_NAME, "tabs: required templates are missing")
        return nil
    end

    local w = math.max(200, tonumber(width) or 600)
    local h = math.max(80, tonumber(height) or 300)
    local root = Try(function() return form:CreateChildByDesc(rootDesc) end)
    if not root then return nil end
    if parent then pcall(function() parent:AddChild(root) end) end
    pcall(function() root:SetName(name) end)
    SetPlacement(root, x or 0, y or 0, w, h)
    pcall(function() root:Show(true) end)

    local bar = Try(function() return form:CreateChildByDesc(barDesc) end)
    local content = Try(function() return form:CreateChildByDesc(contentDesc) end)
    if not (bar and content) then
        pcall(function() root:DestroyWidget() end)
        return nil
    end
    pcall(function() root:AddChild(bar) end)
    pcall(function() bar:SetName(name .. "Bar") end)
    SetPlacement(bar, 0, 0, w, BAR_HEIGHT)
    pcall(function() bar:Show(true) end)

    pcall(function() root:AddChild(content) end)
    pcall(function() content:SetName(name .. "Content") end)
    SetPlacement(content, 0, CONTENT_Y, w, math.max(36, h - CONTENT_Y))
    pcall(function() content:Show(true) end)

    local rootId = Try(function() return root:GetId() end)
    if not rootId then
        pcall(function() root:DestroyWidget() end)
        return nil
    end
    local entry = {
        root = root,
        name = name,
        form = form,
        tabButtonDesc = buttonDesc,
        bar = bar,
        content = content,
        width = w,
        height = h,
        tabWidth = tonumber(opts.tabWidth),
        tabs = {},
        tabsById = {},
        pages = {},
        selectedId = nil,
        onChange = type(opts.onChange) == "function" and opts.onChange or nil,
    }
    tabsById[rootId] = entry

    BuildTabs(entry, opts.tabs)
    local firstId = entry.tabs[1] and entry.tabs[1].id or nil
    local target = opts.selectedId ~= nil and tostring(opts.selectedId) or firstId
    if target and not entry.tabsById[target] then target = firstId end
    ApplySelection(entry, target, true)
    if type(opts.pages) == "table" then
        for pageId, page in pairs(opts.pages) do
            UITabs.SetPage(root, tostring(pageId), page)
        end
    end
    return root
end

function UITabs.SetTabs(tabs, defs, opts)
    local entry = EnsureEntry(tabs)
    if not entry then return end
    opts = opts or {}
    local previous = entry.selectedId
    BuildTabs(entry, defs)
    local firstId = entry.tabs[1] and entry.tabs[1].id or nil
    local target = opts.selectedId ~= nil and tostring(opts.selectedId) or previous
    if not target or not entry.tabsById[target] then target = firstId end
    ApplySelection(entry, target, true)
end

function UITabs.SetSelected(tabs, id, silent)
    local entry = EnsureEntry(tabs)
    if not entry or id == nil then return false end
    id = tostring(id)
    if not entry.tabsById[id] then return false end
    ApplySelection(entry, id, silent == true)
    return true
end

function UITabs.GetSelected(tabs)
    local entry = EnsureEntry(tabs)
    return entry and entry.selectedId or nil
end

function UITabs.GetContent(tabs)
    local entry = EnsureEntry(tabs)
    return entry and entry.content or nil
end

function UITabs.SetPage(tabs, id, page)
    local entry = EnsureEntry(tabs)
    if not entry or id == nil then return end
    id = tostring(id)
    entry.pages[id] = page
    if IsValid(page) then
        pcall(function() page:Show(id == entry.selectedId) end)
    end
end

function UITabs.GetPage(tabs, id)
    local entry = EnsureEntry(tabs)
    if not entry or id == nil then return nil end
    return entry.pages[tostring(id)]
end

function UITabs.GetTab(tabs, id)
    local entry = EnsureEntry(tabs)
    if not entry or id == nil then return nil end
    return entry.tabsById[tostring(id)]
end

function UITabs.SetTabLabel(tabs, id, label)
    local entry = EnsureEntry(tabs)
    local tab = entry and id ~= nil and entry.tabsById[tostring(id)] or nil
    if not tab then return end
    SetTabButtonLabel(tab, label)
end

function UITabs.Destroy(tabs)
    local entry = EnsureEntry(tabs)
    if not entry then return end
    local rootId = Try(function() return entry.root:GetId() end)
    if rootId then tabsById[rootId] = nil end
    for _, tab in ipairs(entry.tabs) do
        local buttonId = tab.button and Try(function() return tab.button:GetId() end)
        if buttonId then clickById[buttonId] = nil end
    end
    for _, page in pairs(entry.pages) do
        if IsValid(page) then pcall(function() page:DestroyWidget() end) end
    end
    if IsValid(entry.root) then
        pcall(function() entry.root:DestroyWidget() end)
    end
end

local function OnTabClick(params)
    if type(params) ~= "table" or params.active == false then return end
    local widget = params.widget
    if not IsValid(widget) then return end
    local id = Try(function() return widget:GetId() end)
    local ref = id and clickById[id]
    if not ref then return end
    UITabs.SetSelected(ref.entry.root, ref.tab.id, false)
end

if not handlerRegistered then
    handlerRegistered = true
    pcall(common.RegisterReactionHandler, OnTabClick, REACTION_TAB)
end

Global("UITabs", UITabs)

-- Usage:
-- local tabs = UITabs.Create(parent, "MyTabs", 0, 0, 828, 492, {
--     tabs = {
--         { id = "a", label = Wide("Первая") },
--         { id = "b", label = Wide("Вторая") },
--     },
--     selectedId = "a",
--     onChange = function(id, tab, tabsWidget) end,
-- })
-- local content = UITabs.GetContent(tabs)
-- local pageA = CreatePage(content)
-- UITabs.SetPage(tabs, "a", pageA)
-- UITabs.SetTabLabel(tabs, "a", Wide("Новое имя"))
-- UITabs.SetSelected(tabs, "b")
