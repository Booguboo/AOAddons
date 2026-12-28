-- QuickMenu: anchored 6x3 (configurable) quick-slot popup with footer actions.
-- Self-contained reference helper. Requires LibDnD (global DnD) for dragging
-- the launcher button and repositioning the popup around it.

local GROUP = "UIRefQuickMenu"
local TOGGLE_REACTION = "ui_quick_menu_toggle"
local ITEM_REACTION = "ui_quick_menu_item"
local ACTION_REACTION = "ui_quick_menu_action"
local ADDON_NAME = "UIReference"

local SLOT_SIZE = 40
local SLOT_GAP = 10
local PAD_X = 16
local PAD_TOP = 14
local PAD_BOTTOM = 14
local GRID_ACTIONS_GAP = 10
local ACTION_HEIGHT = 30
local ACTION_GAP = 8
local SCREEN_MARGIN = 8
local BUTTON_SIZE = 32
local BUTTON_OFFSET = 10

local menus = {}          -- menu entry -> true
local togglesById = {}    -- launcher widget id -> menu entry
local itemsById = {}      -- item button id -> { menu = entry, item = item }
local actionsById = {}    -- action button id -> { menu = entry, action = action }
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

local function Log(message)
    pcall(common.LogInfo, ADDON_NAME, tostring(message))
end

local function LogError(message)
    pcall(common.LogError, ADDON_NAME, tostring(message))
end

local function GetForm()
    local form = rawget(_G, "mainForm")
    if form then return form end
    return Try(common.GetAddonMainForm, ADDON_NAME)
end

local function Child(widget, name)
    if not IsValid(widget) then return nil end
    return Try(function() return widget:GetChildChecked(name, false) end)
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

local function SetText(widget, value)
    if not IsValid(widget) or value == nil then return end
    local text = value
    if type(text) == "string" then
        local ok, wide = pcall(userMods.ToWString, text)
        if ok and wide ~= nil then text = wide end
    end
    pcall(function() widget:SetVal("value", text) end)
end

local function GetScreenSize()
    local params = Try(common.GetPosConverterParams)
    if type(params) == "table" then
        local width = tonumber(params.fullVirtualSizeX) or 0
        local height = tonumber(params.fullVirtualSizeY) or 0
        if width > 0 and height > 0 then
            return width, height
        end
    end
    return 1600, 900
end

local function ApplyItemActive(item, active)
    item.active = active == true
    for _, edgeName in ipairs({
        "QuickMenuItemEdgeTop",
        "QuickMenuItemEdgeBottom",
        "QuickMenuItemEdgeLeft",
        "QuickMenuItemEdgeRight",
    }) do
        local edge = Child(item.button, edgeName)
        if IsValid(edge) then
            pcall(function() edge:Show(item.active) end)
        end
    end
end

local function LayoutMenu(menu)
    if not menu or not IsValid(menu.panel) then return end
    local screenW, screenH = GetScreenSize()
    local place = Try(function() return menu.launcher:GetPlacementPlain() end)
    local buttonX = type(place) == "table" and tonumber(place.posX) or menu.defaultX
    local buttonY = type(place) == "table" and tonumber(place.posY) or menu.defaultY
    if not buttonX then buttonX = math.floor(screenW / 2) end
    if not buttonY then buttonY = math.floor(screenH / 2) end

    local buttonCenter = buttonX + BUTTON_SIZE / 2
    local menuX
    if buttonCenter <= screenW / 2 then
        menuX = buttonX + BUTTON_SIZE + BUTTON_OFFSET
    else
        menuX = buttonX - menu.width - BUTTON_OFFSET
    end
    local maxX = math.max(SCREEN_MARGIN, screenW - menu.width - SCREEN_MARGIN)
    if menuX < SCREEN_MARGIN then menuX = SCREEN_MARGIN end
    if menuX > maxX then menuX = maxX end

    local menuY = buttonY + math.floor((BUTTON_SIZE - menu.height) / 2)
    local maxY = math.max(SCREEN_MARGIN, screenH - menu.height - SCREEN_MARGIN)
    if menuY < SCREEN_MARGIN then menuY = SCREEN_MARGIN end
    if menuY > maxY then menuY = maxY end

    SetPlacement(menu.panel, menuX, menuY, menu.width, menu.height)
end

local function RelayoutOpenMenus()
    for menu in pairs(menus) do
        if menu.visible then LayoutMenu(menu) end
    end
end

local UIQuickMenu = {}

function UIQuickMenu.Create(opts)
    opts = opts or {}
    local form = GetForm()
    if not form then
        LogError("quickmenu: main form not found")
        return nil
    end
    local group = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    if not group then
        LogError("quickmenu: template group UIRefQuickMenu not found")
        return nil
    end
    local function GetDesc(templateName)
        return group and Try(function() return group:GetWidget(templateName) end)
    end

    local toggleDesc = GetDesc("QuickMenuToggle")
    local panelDesc = GetDesc("QuickMenuPanel")
    local itemDesc = GetDesc("QuickMenuItem")
    local actionDesc = GetDesc("QuickMenuAction")
    if not (toggleDesc and panelDesc and itemDesc and actionDesc) then
        LogError("quickmenu: required templates are missing")
        return nil
    end

    local itemDefs = type(opts.items) == "table" and opts.items or {}
    local actionDefs = type(opts.actions) == "table" and opts.actions or {}
    local columns = math.max(1, tonumber(opts.columns) or 6)
    local rows = math.max(1, tonumber(opts.rows) or math.ceil(math.max(1, #itemDefs) / columns))
    local gridW = columns * SLOT_SIZE + (columns - 1) * SLOT_GAP
    local gridH = rows * SLOT_SIZE + (rows - 1) * SLOT_GAP
    local menuW = gridW + PAD_X * 2
    local menuH = PAD_TOP + gridH + GRID_ACTIONS_GAP + ACTION_HEIGHT + PAD_BOTTOM

    local screenW, screenH = GetScreenSize()
    -- Safe defaults even when the UI reports 0x0 during addon startup:
    -- 1000x400 (BossMarkersV1 default) on a 1600x900 fallback screen.
    local defaultX = tonumber(opts.x) or math.floor(screenW * 0.625)
    local defaultY = tonumber(opts.y) or math.floor(screenH * 0.445)
    defaultX = math.max(8, math.min(defaultX, math.max(8, screenW - BUTTON_SIZE - 8)))
    defaultY = math.max(8, math.min(defaultY, math.max(8, screenH - BUTTON_SIZE - 8)))

    local launcher = Try(function() return form:CreateChildByDesc(toggleDesc) end)
    if not launcher then
        LogError("quickmenu: cannot create launcher")
        return nil
    end
    local panel = Try(function() return form:CreateChildByDesc(panelDesc) end)
    if not panel then
        pcall(function() launcher:DestroyWidget() end)
        LogError("quickmenu: cannot create panel")
        return nil
    end

    local baseName = opts.name or "UIReferenceQuickMenu"
    pcall(function() launcher:SetName(baseName .. "Button") end)
    pcall(function() launcher:SetPriority(opts.launcherPriority or 700) end)
    SetPlacement(launcher, defaultX, defaultY, BUTTON_SIZE, BUTTON_SIZE)
    SetText(Child(launcher, "QuickMenuToggleText"), opts.toggleLabel or "M")
    pcall(function() launcher:Show(true) end)
    Log(string.format("quickmenu: launcher shown at %s,%s (screen %sx%s)",
        tostring(defaultX), tostring(defaultY), tostring(screenW), tostring(screenH)))

    pcall(function() panel:SetName(baseName .. "Panel") end)
    pcall(function() panel:SetPriority(opts.panelPriority or 701) end)
    SetPlacement(panel, 0, 0, menuW, menuH)
    pcall(function() panel:Show(false) end)

    local menu = {
        name = baseName,
        form = form,
        launcher = launcher,
        panel = panel,
        visible = false,
        columns = columns,
        rows = rows,
        width = menuW,
        height = menuH,
        defaultX = defaultX,
        defaultY = defaultY,
        items = {},
        itemsById = {},
        actions = {},
        onOpen = type(opts.onOpen) == "function" and opts.onOpen or nil,
        onClose = type(opts.onClose) == "function" and opts.onClose or nil,
    }

    local launcherId = Try(function() return launcher:GetId() end)
    local panelId = Try(function() return panel:GetId() end)
    if not launcherId or not panelId then
        pcall(function() launcher:DestroyWidget() end)
        pcall(function() panel:DestroyWidget() end)
        LogError("quickmenu: widget id is missing")
        return nil
    end
    togglesById[launcherId] = menu
    menus[menu] = true

    for index, def in ipairs(itemDefs) do
        local row = math.floor((index - 1) / columns)
        local col = (index - 1) % columns
        if row < rows then
            local x = PAD_X + col * (SLOT_SIZE + SLOT_GAP)
            local y = PAD_TOP + row * (SLOT_SIZE + SLOT_GAP)
            local button = Try(function() return form:CreateChildByDesc(itemDesc) end)
            if button then
                pcall(function() panel:AddChild(button) end)
                pcall(function() button:SetName(baseName .. "Item" .. tostring(index)) end)
                SetPlacement(button, x, y, SLOT_SIZE, SLOT_SIZE)
                pcall(function() button:Show(true) end)

                local item = {
                    id = def.id or tostring(index),
                    text = def.text or tostring(index),
                    active = def.active == true,
                    onClick = type(def.onClick) == "function" and def.onClick or nil,
                    button = button,
                }
                local buttonId = Try(function() return button:GetId() end)
                if buttonId then itemsById[buttonId] = { menu = menu, item = item } end
                SetText(Child(button, "QuickMenuItemText"), item.text)
                ApplyItemActive(item, item.active)
                menu.items[#menu.items + 1] = item
                menu.itemsById[item.id] = item
            end
        end
    end

    local actionCount = #actionDefs
    local defaultWidth = 100
    if actionCount > 0 then
        defaultWidth = math.floor((gridW - ACTION_GAP * (actionCount - 1)) / actionCount)
    end
    local actionX = PAD_X
    local actionY = PAD_TOP + gridH + GRID_ACTIONS_GAP
    for index, def in ipairs(actionDefs) do
        local width = tonumber(def.width) or defaultWidth
        local button = Try(function() return form:CreateChildByDesc(actionDesc) end)
        if button then
            pcall(function() panel:AddChild(button) end)
            pcall(function() button:SetName(baseName .. "Action" .. tostring(index)) end)
            SetPlacement(button, actionX, actionY, width, ACTION_HEIGHT)
            pcall(function() button:Show(true) end)
            local text = Child(button, "QuickMenuActionText")
            SetPlacement(text, 0, 1, width, ACTION_HEIGHT)
            SetText(text, def.label or tostring(index))

            local action = {
                index = index,
                label = def.label or tostring(index),
                onClick = type(def.onClick) == "function" and def.onClick or nil,
                button = button,
                text = text,
            }
            local buttonId = Try(function() return button:GetId() end)
            if buttonId then actionsById[buttonId] = { menu = menu, action = action } end
            menu.actions[#menu.actions + 1] = action
            actionX = actionX + width + ACTION_GAP
        end
    end

    local dragKey = opts.dragKey or "UIReference.QuickMenuButton"
    if DnD and type(DnD.Init) == "function" then
        local ok, err = pcall(DnD.Init, launcher, launcher, dragKey, true)
        if not ok then
            LogError("quickmenu: DnD.Init failed: " .. tostring(err))
        else
            Log("quickmenu: DnD initialized, key=" .. tostring(dragKey))
        end
    else
        LogError("quickmenu: LibDnD is not available, dragging is disabled")
    end

    return menu
end

function UIQuickMenu.IsOpen(menu)
    return menu ~= nil and menu.visible == true and IsValid(menu.panel)
end

function UIQuickMenu.Open(menu)
    if not menu or not IsValid(menu.panel) then return end
    LayoutMenu(menu)
    pcall(function() menu.panel:Show(true) end)
    menu.visible = true
    if type(menu.onOpen) == "function" then pcall(menu.onOpen, menu) end
end

function UIQuickMenu.Close(menu)
    if not menu or not IsValid(menu.panel) then return end
    pcall(function() menu.panel:Show(false) end)
    menu.visible = false
    if type(menu.onClose) == "function" then pcall(menu.onClose, menu) end
end

function UIQuickMenu.Toggle(menu)
    if UIQuickMenu.IsOpen(menu) then
        UIQuickMenu.Close(menu)
    else
        UIQuickMenu.Open(menu)
    end
end

function UIQuickMenu.SetItemActive(menu, itemId, active)
    if not menu then return end
    local item = menu.itemsById[itemId]
    if item then ApplyItemActive(item, active) end
end

function UIQuickMenu.IsItemActive(menu, itemId)
    local item = menu and menu.itemsById[itemId]
    return item ~= nil and item.active == true
end

function UIQuickMenu.SetItemText(menu, itemId, text)
    local item = menu and menu.itemsById[itemId]
    if not item then return end
    item.text = text
    SetText(Child(item.button, "QuickMenuItemText"), text)
end

function UIQuickMenu.SetActionLabel(menu, index, label)
    local action = menu and menu.actions[index]
    if not action then return end
    action.label = label
    SetText(action.text, label)
end

function UIQuickMenu.GetLauncher(menu)
    return menu and menu.launcher or nil
end

function UIQuickMenu.Destroy(menu)
    if not menu then return end
    menus[menu] = nil
    menu.visible = false
    if DnD and type(DnD.Remove) == "function" then
        if IsValid(menu.launcher) then pcall(DnD.Remove, menu.launcher) end
    end
    local launcherId = menu.launcher and Try(function() return menu.launcher:GetId() end)
    if launcherId then togglesById[launcherId] = nil end
    for _, item in ipairs(menu.items) do
        local id = item.button and Try(function() return item.button:GetId() end)
        if id then itemsById[id] = nil end
    end
    for _, action in ipairs(menu.actions) do
        local id = action.button and Try(function() return action.button:GetId() end)
        if id then actionsById[id] = nil end
    end
    if IsValid(menu.panel) then pcall(function() menu.panel:DestroyWidget() end) end
    if IsValid(menu.launcher) then pcall(function() menu.launcher:DestroyWidget() end) end
end

local function OnToggleClick(params)
    if type(params) ~= "table" or params.active == false then return end
    if DnD and rawget(DnD, "JustDropped") then return end
    local widget = params.widget
    if not IsValid(widget) then return end
    local id = Try(function() return widget:GetId() end)
    local menu = id and togglesById[id]
    if menu then UIQuickMenu.Toggle(menu) end
end

local function OnItemClick(params)
    if type(params) ~= "table" or params.active == false then return end
    local widget = params.widget
    if not IsValid(widget) then return end
    local id = Try(function() return widget:GetId() end)
    local ref = id and itemsById[id]
    if not ref then return end
    local item = ref.item
    local menu = ref.menu
    ApplyItemActive(item, not item.active)
    if type(item.onClick) == "function" then
        pcall(item.onClick, item, item.active, menu)
    end
end

local function OnActionClick(params)
    if type(params) ~= "table" or params.active == false then return end
    local widget = params.widget
    if not IsValid(widget) then return end
    local id = Try(function() return widget:GetId() end)
    local ref = id and actionsById[id]
    if not ref then return end
    if type(ref.action.onClick) == "function" then
        pcall(ref.action.onClick, ref.menu, ref.action)
    end
end

if not handlersRegistered then
    handlersRegistered = true
    pcall(common.RegisterReactionHandler, OnToggleClick, TOGGLE_REACTION)
    pcall(common.RegisterReactionHandler, OnItemClick, ITEM_REACTION)
    pcall(common.RegisterReactionHandler, OnActionClick, ACTION_REACTION)
    pcall(common.RegisterEventHandler, function()
        RelayoutOpenMenus()
    end, "EVENT_POS_CONVERTER_CHANGED")
    if DnD then
        local previousLayout = DnD.OnLayoutChanged
        DnD.OnLayoutChanged = function()
            if type(previousLayout) == "function" then pcall(previousLayout) end
            RelayoutOpenMenus()
        end
    end
end

Global("UIQuickMenu", UIQuickMenu)

-- Usage:
-- local menu = UIQuickMenu.Create({
--     dragKey = "MyAddon.QuickButton",
--     columns = 6,
--     items = {
--         { id = "1", text = "1", active = true, onClick = function(item, active) end },
--         -- ...
--     },
--     actions = {
--         { label = "Save", width = 117, onClick = function(menu) end },
--         { label = "Share", width = 117, onClick = function(menu) end },
--         { label = "...", width = 40, onClick = function(menu) UIQuickMenu.Close(menu) end },
--     },
-- })
-- UIQuickMenu.SetItemActive(menu, "1", false)
-- UIQuickMenu.Open(menu) / Close(menu) / Toggle(menu)
-- UIQuickMenu.Destroy(menu)
