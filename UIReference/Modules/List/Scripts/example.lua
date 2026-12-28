-- List: scrollable single-selection list with 32 px rows (WidgetScrollableContainer).
-- Self-contained helper; copy together with Modules/List.

local GROUP = "UIRefList"
local REACTION_ROW = "ui_list_row_click"
local ADDON_NAME = "UIReference"
local ROW_HEIGHT = 32
local ROW_TEXT_LEFT = 12
local ROW_TEXT_RIGHT = 12
local SCROLLBAR_RESERVE = 14

local lists = {}          -- scroll widget id -> list entry
local rowsByWidgetId = {} -- row button widget id -> { list = entry, row = rowInfo }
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
            sizeY = h or ROW_HEIGHT,
        })
    end)
end

local function UpdateScrollBarVisibility(scroll)
    if not IsValid(scroll) then return end
    local maxOffset = Try(function() return scroll:GetMaxContainerOffset() end)
    local need = type(maxOffset) == "number" and maxOffset > 0.5
    local bar = Try(function() return scroll:GetChildUnchecked("ScrollBar", true) end)
    if IsValid(bar) then
        pcall(function() bar:Show(need) end)
    end
    local children = Try(function() return scroll:GetNamedChildren() end)
    if type(children) == "table" then
        for _, child in pairs(children) do
            if IsValid(child) then
                local place = Try(function() return child:GetPlacementPlain() end)
                local sizeX = type(place) == "table" and tonumber(place.sizeX) or nil
                if sizeX and sizeX > 0 and sizeX <= 24 then
                    pcall(function() child:Show(need) end)
                end
            end
        end
    end
end

local function RefreshLayout(entry)
    local scroll = entry.scroll
    if not IsValid(scroll) then return end
    pcall(function() scroll:ForceReposition() end)
    UpdateScrollBarVisibility(scroll)
end

local function EnsureEntry(scroll)
    if not IsValid(scroll) then return nil end
    local id = Try(function() return scroll:GetId() end)
    if not id then return nil end
    local entry = lists[id]
    if not entry or entry.scroll ~= scroll or not IsValid(entry.scroll) then
        return nil
    end
    return entry
end

local function UpdateRowVisual(entry, rowInfo)
    if not IsValid(rowInfo.row) then return end
    local selected = entry.selectedId == rowInfo.id
    pcall(function() rowInfo.row:SetVariant(selected and 1 or 0) end)
end

local function ApplySelection(entry, id, silent)
    local rowInfo = id and entry.rowsById[id] or nil
    if not rowInfo then return false end
    if entry.selectedId == id then return true end
    entry.selectedId = id
    for _, info in ipairs(entry.rows) do
        UpdateRowVisual(entry, info)
    end
    if not silent and type(entry.onSelect) == "function" then
        pcall(entry.onSelect, id, rowInfo.item, rowInfo.row, entry.scroll)
    end
    return true
end

local UIList = {}

function UIList.Create(parent, name, x, y, width, height, opts)
    opts = opts or {}
    local form = rawget(_G, "mainForm") or Try(common.GetAddonMainForm, ADDON_NAME)
    if not form then return nil end
    local group = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    local desc = group and Try(function() return group:GetWidget("Scroll") end)
    if not desc then return nil end
    local scroll = Try(function() return form:CreateChildByDesc(desc) end)
    if not scroll then return nil end

    if parent then pcall(function() parent:AddChild(scroll) end) end
    pcall(function() scroll:SetName(name) end)
    local w = math.max(80, tonumber(width) or 240)
    local h = math.max(40, tonumber(height) or 160)
    SetPlacement(scroll, x or 0, y or 0, w, h)
    pcall(function() scroll:Show(true) end)

    local id = Try(function() return scroll:GetId() end)
    if not id then
        pcall(function() scroll:DestroyWidget() end)
        return nil
    end
    local entry = {
        scroll = scroll,
        width = w,
        height = h,
        rowWidth = math.max(60, w - SCROLLBAR_RESERVE),
        rows = {},
        rowsById = {},
        selectedId = nil,
        onSelect = type(opts.onSelect) == "function" and opts.onSelect or nil,
    }
    lists[id] = entry

    if type(opts.items) == "table" then
        UIList.SetItems(scroll, opts.items, { selectedId = opts.selectedId })
    end
    return scroll
end

function UIList.Clear(scroll)
    local entry = EnsureEntry(scroll)
    if not entry then return end
    for _, rowInfo in ipairs(entry.rows) do
        local row = rowInfo.row
        local rowId = Try(function() return row:GetId() end)
        if rowId then rowsByWidgetId[rowId] = nil end
        if IsValid(row) then
            pcall(function() entry.scroll:Remove(row) end)
            pcall(function() row:DestroyWidget() end)
        end
    end
    entry.rows = {}
    entry.rowsById = {}
    entry.selectedId = nil
    RefreshLayout(entry)
end

function UIList.SetItems(scroll, items, opts)
    local entry = EnsureEntry(scroll)
    if not entry then return end
    opts = opts or {}
    local form = rawget(_G, "mainForm") or Try(common.GetAddonMainForm, ADDON_NAME)
    local group = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    local rowDesc = group and Try(function() return group:GetWidget("ListRow") end)
    if not (form and rowDesc) then return end

    local previousSelected = entry.selectedId
    UIList.Clear(scroll)

    local rowW = math.max(60, entry.width - SCROLLBAR_RESERVE)
    entry.rowWidth = rowW
    local textW = math.max(20, rowW - ROW_TEXT_LEFT - ROW_TEXT_RIGHT)

    for index, def in ipairs(items) do
        local row = Try(function() return form:CreateChildByDesc(rowDesc) end)
        if row then
            pcall(function() scroll:AddChild(row) end)
            pcall(function() row:SetName(entry.scroll:GetName() .. "Row" .. tostring(index)) end)
            SetPlacement(row, 0, 0, rowW, ROW_HEIGHT)
            pcall(function() row:Show(true) end)

            local item = type(def) == "table" and def or { id = tostring(def), label = tostring(def) }
            local itemId = item.id ~= nil and tostring(item.id) or tostring(index)
            local normalized = { id = itemId, label = item.label or itemId, data = item.data }

            local text = Child(row, "ListRowText")
            if text then
                SetPlacement(text, ROW_TEXT_LEFT, 1, textW, ROW_HEIGHT)
                pcall(function() text:SetVal("value", ToWide(normalized.label) or "") end)
            end

            pcall(function() scroll:PushBack(row) end)

            local rowInfo = { id = itemId, item = normalized, row = row }
            entry.rows[#entry.rows + 1] = rowInfo
            entry.rowsById[itemId] = rowInfo
            local rowWidgetId = Try(function() return row:GetId() end)
            if rowWidgetId then
                rowsByWidgetId[rowWidgetId] = { list = entry, row = rowInfo }
            end
            UpdateRowVisual(entry, rowInfo)
        end
    end

    RefreshLayout(entry)

    local targetId = opts.selectedId
    if targetId == nil and previousSelected and entry.rowsById[previousSelected] then
        targetId = previousSelected
    end
    if targetId ~= nil and entry.rowsById[tostring(targetId)] then
        entry.selectedId = tostring(targetId)
        for _, info in ipairs(entry.rows) do
            UpdateRowVisual(entry, info)
        end
    end
end

function UIList.SetSelected(scroll, id, silent)
    local entry = EnsureEntry(scroll)
    if not entry then return false end
    return ApplySelection(entry, id ~= nil and tostring(id) or nil, silent == true)
end

function UIList.GetSelected(scroll)
    local entry = EnsureEntry(scroll)
    return entry and entry.selectedId or nil
end

function UIList.GetSelectedItem(scroll)
    local entry = EnsureEntry(scroll)
    local rowInfo = entry and entry.selectedId and entry.rowsById[entry.selectedId] or nil
    return rowInfo and rowInfo.item or nil
end

function UIList.GetItems(scroll)
    local entry = EnsureEntry(scroll)
    local items = {}
    if entry then
        for _, rowInfo in ipairs(entry.rows) do
            items[#items + 1] = rowInfo.item
        end
    end
    return items
end

function UIList.BindSelect(scroll, callback)
    local entry = EnsureEntry(scroll)
    if entry then entry.onSelect = type(callback) == "function" and callback or nil end
end

function UIList.Refresh(scroll)
    local entry = EnsureEntry(scroll)
    if entry then RefreshLayout(entry) end
end

function UIList.Destroy(scroll)
    local entry = EnsureEntry(scroll)
    if not entry then return end
    UIList.Clear(scroll)
    local id = Try(function() return entry.scroll:GetId() end)
    if id then lists[id] = nil end
    if IsValid(entry.scroll) then
        pcall(function() entry.scroll:DestroyWidget() end)
    end
end

local function OnRowClick(params)
    if type(params) ~= "table" or params.active == false then return end
    local widget = params.widget
    if not IsValid(widget) then return end
    local id = Try(function() return widget:GetId() end)
    local ref = id and rowsByWidgetId[id]
    if not ref then return end
    ApplySelection(ref.list, ref.row.id, false)
end

if not handlerRegistered then
    handlerRegistered = true
    pcall(common.RegisterReactionHandler, OnRowClick, REACTION_ROW)
end

Global("UIList", UIList)

-- Usage:
-- local list = UIList.Create(panel, "MyList", 16, 60, 240, 160, {
--     items = {
--         { id = "a", label = Wide("Первый"), data = ... },
--         { id = "b", label = Wide("Второй") },
--     },
--     selectedId = "a",
--     onSelect = function(id, item, rowWidget, listWidget) end,
-- })
-- UIList.SetSelected(list, "b")
-- UIList.SetItems(list, newItems, { selectedId = "b" })
-- UIList.GetSelected(list) / GetSelectedItem(list) / GetItems(list)
-- UIList.Clear(list) / Refresh(list) / Destroy(list)
