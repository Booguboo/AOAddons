-- ContextMenu: flat popup action list in the BossMarkersV1 panel style.
-- Self-contained helper.

local GROUP = "UIRefContextMenu"
local REACTION_ITEM = "ui_context_menu_item"
local ADDON_NAME = "UIReference"
local PAD = 8
local ROW_HEIGHT = 30
local ROW_GAP = 2
local MARGIN = 8
local DEFAULT_WIDTH = 190
local ANCHOR_OFFSET = 4

local active = nil
local itemByButtonId = {}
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
            sizeY = h or ROW_HEIGHT,
        })
    end)
end

local function SetText(widget, value)
    if not IsValid(widget) or value == nil then return end
    pcall(function() widget:SetVal("value", ToWide(value)) end)
end

local function Child(widget, name)
    if not IsValid(widget) then return nil end
    return Try(function() return widget:GetChildChecked(name, false) end)
end

local function CountItems(items)
    local count = 0
    for _, def in ipairs(items or {}) do
        if type(def) == "table" and def.separator ~= true then count = count + 1 end
    end
    return count
end

local function MenuWidth(opts)
    return math.max(120, tonumber(opts and opts.width) or DEFAULT_WIDTH)
end

local function MenuHeight(itemCount)
    if itemCount <= 0 then return PAD * 2 end
    return PAD * 2 + itemCount * ROW_HEIGHT + (itemCount - 1) * ROW_GAP
end

local function ClampPosition(x, y, width, height)
    local screenW, screenH = GetScreenSize()
    local maxX = math.max(MARGIN, screenW - width - MARGIN)
    local maxY = math.max(MARGIN, screenH - height - MARGIN)
    if x < MARGIN then x = MARGIN end
    if y < MARGIN then y = MARGIN end
    if x > maxX then x = maxX end
    if y > maxY then y = maxY end
    return x, y
end

local function CloseActive()
    if not active then return end
    local panel = active.panel
    for buttonId in pairs(active.buttonIds) do
        itemByButtonId[buttonId] = nil
    end
    active = nil
    if IsValid(panel) then
        pcall(function() panel:DestroyWidget() end)
    end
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

local UIContextMenu = {}

function UIContextMenu.Open(items, x, y, opts)
    opts = opts or {}
    local form = GetForm()
    if not form then return nil end
    local group = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    local panelDesc = group and Try(function() return group:GetWidget("ContextMenuPanel") end)
    local rowDesc = group and Try(function() return group:GetWidget("ContextMenuRow") end)
    if not (panelDesc and rowDesc) then
        pcall(common.LogError, ADDON_NAME, "contextmenu: UIRefContextMenu templates not found")
        return nil
    end

    CloseActive()

    local count = CountItems(items)
    local width = MenuWidth(opts)
    local height = MenuHeight(math.max(1, count))
    local screenW, screenH = GetScreenSize()
    local posX = tonumber(x) or math.floor((screenW - width) / 2)
    local posY = tonumber(y) or math.floor((screenH - height) / 2)
    posX, posY = ClampPosition(posX, posY, width, height)

    local panel = Try(function() return form:CreateChildByDesc(panelDesc) end)
    if not panel then return nil end
    pcall(function() panel:SetName(opts.name or "UIReferenceContextMenu") end)
    pcall(function() panel:SetPriority(opts.priority or 900) end)
    SetPlacement(panel, posX, posY, width, height)

    local menu = {
        panel = panel,
        width = width,
        height = height,
        x = posX,
        y = posY,
        buttonIds = {},
        items = {},
    }
    active = menu

    local rowWidth = width - PAD * 2
    local rowIndex = 0
    for _, raw in ipairs(items or {}) do
        if type(raw) == "table" and raw.separator ~= true then
            local row = Try(function() return form:CreateChildByDesc(rowDesc) end)
            if row then
                pcall(function() panel:AddChild(row) end)
                pcall(function() row:SetName("UIContextMenuRow" .. tostring(rowIndex + 1)) end)
                local rowY = PAD + rowIndex * (ROW_HEIGHT + ROW_GAP)
                SetPlacement(row, PAD, rowY, rowWidth, ROW_HEIGHT)
                pcall(function() row:Show(true) end)

                local item = {
                    id = raw.id ~= nil and tostring(raw.id) or tostring(rowIndex + 1),
                    label = raw.label or raw.id or "",
                    disabled = raw.disabled == true,
                    onClick = type(raw.onClick) == "function" and raw.onClick or nil,
                }
                local normalText = Child(row, "ContextMenuRowText")
                local disabledText = Child(row, "ContextMenuRowTextDisabled")
                for _, textWidget in ipairs({ normalText, disabledText }) do
                    if IsValid(textWidget) then
                        SetPlacement(textWidget, 12, 1, math.max(20, rowWidth - 24), ROW_HEIGHT)
                        SetText(textWidget, item.label)
                    end
                end
                if item.disabled then
                    if normalText then pcall(function() normalText:Show(false) end) end
                    if disabledText then pcall(function() disabledText:Show(true) end) end
                    pcall(function() row:Enable(false) end)
                else
                    if normalText then pcall(function() normalText:Show(true) end) end
                    if disabledText then pcall(function() disabledText:Show(false) end) end
                end

                local buttonId = Try(function() return row:GetId() end)
                if buttonId then
                    itemByButtonId[buttonId] = { menu = menu, item = item }
                    menu.buttonIds[buttonId] = true
                end
                menu.items[#menu.items + 1] = item
                rowIndex = rowIndex + 1
            end
        end
    end

    pcall(function() panel:Show(true) end)
    return menu
end

function UIContextMenu.OpenAt(items, anchor, opts)
    opts = opts or {}
    local width = MenuWidth(opts)
    local height = MenuHeight(math.max(1, CountItems(items)))
    local screenW, screenH = GetScreenSize()
    local rect = AnchorRect(anchor)
    local x, y
    if rect then
        x = rect.x + rect.w + ANCHOR_OFFSET
        y = rect.y + (tonumber(opts.offsetY) or 0)
        if x + width + MARGIN > screenW then
            local leftX = rect.x - width - ANCHOR_OFFSET
            if leftX >= MARGIN then
                x = leftX
            else
                x = rect.x
            end
        end
    else
        x = tonumber(opts.x) or 200
        y = tonumber(opts.y) or 200
    end
    x, y = ClampPosition(x, y, width, height)
    opts.x = x
    opts.y = y
    return UIContextMenu.Open(items, x, y, opts)
end

function UIContextMenu.Close(menu)
    if menu and active and active ~= menu then return end
    CloseActive()
end

function UIContextMenu.IsOpen(menu)
    if not active then return false end
    if menu and active ~= menu then return false end
    return IsValid(active.panel)
end

function UIContextMenu.GetSize(items, opts)
    local width = MenuWidth(opts)
    local height = MenuHeight(math.max(1, CountItems(items)))
    return width, height
end

local function OnItemClick(params)
    if type(params) ~= "table" or params.active == false then return end
    local widget = params.widget
    if not IsValid(widget) then return end
    local buttonId = Try(function() return widget:GetId() end)
    local ref = buttonId and itemByButtonId[buttonId]
    if not ref then return end
    local item = ref.item
    local menu = ref.menu
    if item.disabled then return end
    CloseActive()
    if item.onClick then pcall(item.onClick, item, menu) end
end

if not handlerRegistered then
    handlerRegistered = true
    pcall(common.RegisterReactionHandler, OnItemClick, REACTION_ITEM)
end

Global("UIContextMenu", UIContextMenu)

-- Usage:
-- local menu = UIContextMenu.OpenAt({
--     { id = "open", label = Wide("Открыть"), onClick = function(item) end },
--     { id = "rename", label = Wide("Переименовать"), onClick = function(item) end },
--     { id = "disabled", label = Wide("Недоступно"), disabled = true },
-- }, anchorButton, { width = 190 })
-- UIContextMenu.Open(items, x, y, opts) -- absolute virtual coordinates
-- UIContextMenu.Close(menu) / IsOpen(menu)
