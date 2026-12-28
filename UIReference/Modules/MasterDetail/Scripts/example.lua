-- MasterDetail: left List + right detail panel (title, description, actions).
-- Depends on modules List (UIList) and TextButton (UITextButton).

local GROUP = "UIRefMasterDetail"
local ADDON_NAME = "UIReference"
local PAD_X = 16
local TITLE_Y = 8
local TITLE_H = 24
local CONTENT_Y = 36
local BOTTOM_PAD = 12
local COLUMN_GAP = 10
local DETAIL_PAD = 10
local ACTION_H = 32
local ACTION_GAP = 8

local entries = {}     -- root widget id -> entry
local actionById = {}  -- action button id -> { entry = entry, action = actionEntry }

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

local function RefreshDetail(entry)
    local item = entry.selectedId and entry.itemsById[entry.selectedId] or nil
    if item then
        SetText(entry.detailTitle, item.title or item.label or item.id)
        SetText(entry.detailBody, item.description or "")
    else
        SetText(entry.detailTitle, "")
        SetText(entry.detailBody, entry.emptyText or "")
    end
    local hasItem = item ~= nil
    for _, action in ipairs(entry.actions) do
        if IsValid(action.button) then
            UITextButton.SetEnabled(action.button, hasItem and not action.def.disabled)
        end
    end
end

local function HandleSelect(entry, id, item)
    entry.selectedId = id
    RefreshDetail(entry)
    if type(entry.onSelect) == "function" then
        pcall(entry.onSelect, id, entry.itemsById[id] or item, entry.root)
    end
end

local UIMasterDetail = {}

function UIMasterDetail.Create(parent, name, x, y, width, height, opts)
    opts = opts or {}
    local form = rawget(_G, "mainForm") or Try(common.GetAddonMainForm, ADDON_NAME)
    if not form then return nil end
    local group = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    if not group then return nil end
    local function Desc(templateName)
        return Try(function() return group:GetWidget(templateName) end)
    end
    local rootDesc = Desc("MasterDetailPanel")
    local titleDesc = Desc("MasterDetailTitle")
    local detailDesc = Desc("MasterDetailDetailPanel")
    local detailTitleDesc = Desc("MasterDetailDetailTitle")
    local detailBodyDesc = Desc("MasterDetailDetailBody")
    if not (rootDesc and titleDesc and detailDesc and detailTitleDesc and detailBodyDesc) then
        return nil
    end
    if not (UIList and UITextButton) then
        pcall(common.LogError, ADDON_NAME, "masterdetail: UIList/UITextButton helpers are not loaded")
        return nil
    end

    local w = math.max(260, tonumber(width) or 404)
    local h = math.max(110, tonumber(height) or 150)
    local root = Try(function() return form:CreateChildByDesc(rootDesc) end)
    if not root then return nil end
    if parent then pcall(function() parent:AddChild(root) end) end
    pcall(function() root:SetName(name) end)
    SetPlacement(root, x or 0, y or 0, w, h)
    pcall(function() root:Show(true) end)

    local rootId = Try(function() return root:GetId() end)
    if not rootId then
        pcall(function() root:DestroyWidget() end)
        return nil
    end

    local function CreateChild(desc, parentWidget, childName, cx, cy, cw, ch)
        local widget = Try(function() return form:CreateChildByDesc(desc) end)
        if not widget then return nil end
        if parentWidget then pcall(function() parentWidget:AddChild(widget) end) end
        if childName then pcall(function() widget:SetName(childName) end) end
        SetPlacement(widget, cx, cy, cw, ch)
        pcall(function() widget:Show(true) end)
        return widget
    end

    local contentY = CONTENT_Y
    local contentH = math.max(60, h - CONTENT_Y - BOTTOM_PAD)
    local leftW = tonumber(opts.leftWidth) or math.max(100, math.floor((w - PAD_X * 2 - COLUMN_GAP) * 0.42))
    local detailX = PAD_X + leftW + COLUMN_GAP
    local detailW = math.max(100, w - PAD_X - detailX)

    local title = CreateChild(titleDesc, root, name .. "Title", PAD_X, TITLE_Y, w - PAD_X * 2, TITLE_H)
    local detailPanel = CreateChild(detailDesc, root, name .. "Detail", detailX, contentY, detailW, contentH)
    if not title or not detailPanel then
        pcall(function() root:DestroyWidget() end)
        return nil
    end
    SetText(title, opts.title or "")
    local detailTitle = CreateChild(detailTitleDesc, detailPanel, name .. "DetailTitle",
        DETAIL_PAD, 6, detailW - DETAIL_PAD * 2, 20)
    local detailBody = CreateChild(detailBodyDesc, detailPanel, name .. "DetailBody",
        DETAIL_PAD, 28, detailW - DETAIL_PAD * 2, math.max(16, contentH - 28 - 40))
    if not detailTitle or not detailBody then
        pcall(function() root:DestroyWidget() end)
        return nil
    end

    local entry = {
        id = rootId,
        root = root,
        title = title,
        detailPanel = detailPanel,
        detailTitle = detailTitle,
        detailBody = detailBody,
        list = nil,
        actions = {},
        itemsById = {},
        selectedId = nil,
        emptyText = opts.emptyText,
        onSelect = type(opts.onSelect) == "function" and opts.onSelect or nil,
        onAction = type(opts.onAction) == "function" and opts.onAction or nil,
    }
    entries[rootId] = entry

    local actionDefs = type(opts.actions) == "table" and opts.actions or {}
    local actionY = contentH - 6 - ACTION_H
    local actionX = DETAIL_PAD
    local actionCount = math.max(1, #actionDefs)
    local defaultActionW = math.floor((detailW - DETAIL_PAD * 2 - ACTION_GAP * (actionCount - 1)) / actionCount)
    for index, def in ipairs(actionDefs) do
        local actionW = tonumber(def.width) or defaultActionW
        local button = UITextButton.Create(detailPanel, name .. "Action" .. tostring(index), actionX, actionY, actionW, {
            label = def.label or def.id or "OK",
            danger = def.danger == true,
        })
        if button then
            local actionEntry = {
                index = index,
                def = def,
                button = button,
            }
            entry.actions[#entry.actions + 1] = actionEntry
            local buttonId = Try(function() return button:GetId() end)
            if buttonId then actionById[buttonId] = { entry = entry, action = actionEntry } end
            UITextButton.BindClick(button, function()
                if not entry.selectedId then return end
                local item = entry.itemsById[entry.selectedId]
                if type(def.onClick) == "function" then
                    pcall(def.onClick, def, item, entry.root)
                end
                if type(entry.onAction) == "function" then
                    pcall(entry.onAction, def, item, entry.root)
                end
            end)
            actionX = actionX + actionW + ACTION_GAP
        end
    end

    local function BuildItemMap(items)
        local map = {}
        for index, raw in ipairs(items or {}) do
            local item = type(raw) == "table" and raw or { id = tostring(raw), label = tostring(raw) }
            local id = item.id ~= nil and tostring(item.id) or tostring(index)
            map[id] = {
                id = id,
                label = item.label or id,
                title = item.title,
                description = item.description,
                data = item.data,
            }
        end
        return map
    end

    local function onListSelect(id, item)
        HandleSelect(entry, id, item)
    end

    local items = type(opts.items) == "table" and opts.items or {}
    entry.itemsById = BuildItemMap(items)
    local initialId = opts.selectedId ~= nil and tostring(opts.selectedId) or nil
    if initialId and not entry.itemsById[initialId] then initialId = nil end
    entry.list = UIList.Create(root, name .. "List", PAD_X, contentY, leftW, contentH, {
        items = items,
        selectedId = initialId,
        onSelect = onListSelect,
    })
    entry.selectedId = initialId
    RefreshDetail(entry)
    return root
end

function UIMasterDetail.SetItems(root, items, opts)
    local entry = EnsureEntry(root)
    if not entry or not entry.list then return end
    opts = opts or {}
    local map = {}
    for index, raw in ipairs(items or {}) do
        local item = type(raw) == "table" and raw or { id = tostring(raw), label = tostring(raw) }
        local id = item.id ~= nil and tostring(item.id) or tostring(index)
        map[id] = {
            id = id,
            label = item.label or id,
            title = item.title,
            description = item.description,
            data = item.data,
        }
    end
    local target = opts.selectedId ~= nil and tostring(opts.selectedId) or entry.selectedId
    if target and not map[target] then target = nil end
    entry.itemsById = map
    entry.selectedId = target
    UIList.SetItems(entry.list, items or {}, { selectedId = target })
    RefreshDetail(entry)
end

function UIMasterDetail.SetSelected(root, id, silent)
    local entry = EnsureEntry(root)
    if not entry or not entry.list then return false end
    if id == nil then
        UIList.SetSelected(entry.list, nil, true)
        entry.selectedId = nil
        RefreshDetail(entry)
        return true
    end
    id = tostring(id)
    if not entry.itemsById[id] then return false end
    if silent == true then
        UIList.SetSelected(entry.list, id, true)
        entry.selectedId = id
        RefreshDetail(entry)
    else
        if entry.selectedId == id then
            RefreshDetail(entry)
        else
            UIList.SetSelected(entry.list, id, false)
        end
    end
    return true
end

function UIMasterDetail.GetSelected(root)
    local entry = EnsureEntry(root)
    return entry and entry.selectedId or nil
end

function UIMasterDetail.GetSelectedItem(root)
    local entry = EnsureEntry(root)
    return entry and entry.selectedId and entry.itemsById[entry.selectedId] or nil
end

function UIMasterDetail.GetList(root)
    local entry = EnsureEntry(root)
    return entry and entry.list or nil
end

function UIMasterDetail.GetDetailPanel(root)
    local entry = EnsureEntry(root)
    return entry and entry.detailPanel or nil
end

function UIMasterDetail.RefreshDetail(root)
    local entry = EnsureEntry(root)
    if entry then RefreshDetail(entry) end
end

function UIMasterDetail.SetActionLabel(root, index, label)
    local entry = EnsureEntry(root)
    local action = entry and entry.actions[index]
    if not action then return end
    action.def.label = label
    UITextButton.SetLabel(action.button, label)
end

function UIMasterDetail.Destroy(root)
    local entry = EnsureEntry(root)
    if not entry then return end
    entries[entry.id] = nil
    if entry.list then
        pcall(UIList.Destroy, entry.list)
    end
    for _, action in ipairs(entry.actions) do
        local buttonId = Try(function() return action.button:GetId() end)
        if buttonId then actionById[buttonId] = nil end
    end
    if IsValid(entry.root) then
        pcall(function() entry.root:DestroyWidget() end)
    end
end

Global("UIMasterDetail", UIMasterDetail)

-- Usage:
-- local md = UIMasterDetail.Create(parent, "MyMasterDetail", 16, 326, 404, 150, {
--     title = Wide("Наборы"),
--     emptyText = Wide("Выберите элемент"),
--     items = {
--         { id = "a", label = Wide("Первый"), title = Wide("Первый набор"), description = Wide("Описание") },
--     },
--     selectedId = "a",
--     onSelect = function(id, item, root) end,
--     actions = {
--         { id = "open", label = Wide("Открыть"), width = 96, onClick = function(action, item, root) end },
--     },
-- })
-- UIMasterDetail.SetSelected(md, "a")
-- UIMasterDetail.SetItems(md, items, { selectedId = "a" })
-- UIMasterDetail.SetActionLabel(md, 1, Wide("Готово"))
-- UIMasterDetail.GetList(md) / GetDetailPanel(md) / GetSelected(md) / Destroy(md)
