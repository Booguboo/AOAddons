-- RadioGroup: vertical list of radio options with single selection.
-- Self-contained helper; copy together with Modules/RadioGroup.

local GROUP = "UIRefRadioGroup"
local REACTION_SELECT = "ui_radio_select"
local REACTION_POINTING = "ui_radio_pointing"
local ADDON_NAME = "UIReference"

local DEFAULT_WIDTH = 280
local MIN_WIDTH = 120
local ROW_HEIGHT = 32
local ROW_GAP = 2
local MARK_SIZE = 16
local MARK_X = 8
local MARK_Y = 8
local LABEL_X = 32
local LABEL_RIGHT_PAD = 4

local LABEL_FORMAT = '<html fontname="AllodsSystem" fontsize="14" color="0xffe8f6ff" outline="1" outlinecolor="0xff05080c" aligny="middle" alignx="left"><r name="value"/></html>'
local LABEL_DISABLED_FORMAT = '<html fontname="AllodsSystem" fontsize="14" color="0xff7f95aa" outline="1" outlinecolor="0xff05080c" aligny="middle" alignx="left"><r name="value"/></html>'

local groupsById = {}   -- root widget id -> group
local optionByRowId = {}  -- row button id -> option
local optionByRowName = {} -- row widget name -> option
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

local function ToWide(value)
    if value == nil then return nil end
    if type(value) == "string" then
        local ok, wide = pcall(userMods.ToWString, value)
        if ok and wide ~= nil then return wide end
    end
    return value
end

local function SetText(widget, value)
    if not IsValid(widget) then return end
    pcall(function() widget:SetVal("value", ToWide(value or "")) end)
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

local function EnsureGroup(root)
    if not IsValid(root) then return nil end
    local id = Try(function() return root:GetId() end)
    if not id then return nil end
    local group = groupsById[id]
    if not group or group.root ~= root or not IsValid(group.root) then
        return nil
    end
    return group
end

local function IsOptionDisabled(group, option)
    return group.disabled == true or option.disabled == true
end

local function ApplyOption(group, option)
    local row = option.row
    if not IsValid(row) then return end
    local disabled = IsOptionDisabled(group, option)
    local selected = group.selectedId == option.id
    local hovered = (not disabled) and group.hoveredId == option.id

    pcall(function() row:Enable(not disabled) end)
    pcall(function() row:SetVariant(selected and 1 or 0) end)

    if IsValid(option.mark) then
        local variant
        if disabled then
            variant = selected and 5 or 4
        elseif hovered then
            variant = selected and 3 or 2
        else
            variant = selected and 1 or 0
        end
        pcall(function() option.mark:SetVariant(variant) end)
    end

    if IsValid(option.labelWidget) then
        local format = disabled and LABEL_DISABLED_FORMAT or LABEL_FORMAT
        pcall(function() option.labelWidget:SetFormat(ToWide(format)) end)
    end
end

local function ApplyAll(group)
    for _, option in ipairs(group.options) do
        ApplyOption(group, option)
    end
end

local function NormalizeOptions(items)
    local options = {}
    local optionsById = {}
    items = type(items) == "table" and items or {}
    for index, raw in ipairs(items) do
        local id, label, disabled, data
        if type(raw) == "table" then
            id = raw.id ~= nil and tostring(raw.id) or tostring(index)
            label = raw.label ~= nil and raw.label or raw.title or id
            disabled = raw.disabled == true
            data = raw.data
        else
            id = tostring(index)
            label = raw
            disabled = false
        end
        local option = {
            id = id,
            label = label,
            disabled = disabled,
            data = data,
        }
        options[#options + 1] = option
        optionsById[id] = option
    end
    return options, optionsById
end

local UIRadioGroup = {}

function UIRadioGroup.Create(parent, name, x, y, width, opts)
    opts = opts or {}
    local form = rawget(_G, "mainForm") or Try(common.GetAddonMainForm, ADDON_NAME)
    if not form then return nil end
    local groupDesc = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    if not groupDesc then
        pcall(common.LogError, ADDON_NAME, "radiogroup: template group UIRefRadioGroup not found")
        return nil
    end
    local function Desc(templateName)
        return Try(function() return groupDesc:GetWidget(templateName) end)
    end

    local descs = {
        root = Desc("RadioRoot"),
        row = Desc("RadioRow"),
        mark = Desc("RadioMark"),
        label = Desc("RadioLabel"),
    }
    if not (descs.root and descs.row and descs.mark and descs.label) then
        pcall(common.LogError, ADDON_NAME, "radiogroup: required templates are missing")
        return nil
    end

    local w = math.max(MIN_WIDTH, tonumber(width) or DEFAULT_WIDTH)
    local options, optionsById = NormalizeOptions(opts.items)
    local count = #options
    local height = 0
    if count > 0 then
        height = count * ROW_HEIGHT + (count - 1) * ROW_GAP
    end

    local root = Try(function() return form:CreateChildByDesc(descs.root) end)
    if not root then return nil end
    if parent then pcall(function() parent:AddChild(root) end) end
    pcall(function() root:SetName(name) end)
    pcall(function() root:SetPriority(tonumber(opts.priority) or 10) end)
    SetPlacement(root, x or 0, y or 0, w, math.max(1, height))
    pcall(function() root:Show(true) end)

    local rootId = Try(function() return root:GetId() end)
    if not rootId then
        pcall(function() root:DestroyWidget() end)
        return nil
    end

    local function CreateChild(parentWidget, desc, childName, priority)
        local widget = Try(function() return form:CreateChildByDesc(desc) end)
        if not widget then return nil end
        if parentWidget then pcall(function() parentWidget:AddChild(widget) end) end
        pcall(function() widget:SetName(childName) end)
        if priority then pcall(function() widget:SetPriority(priority) end) end
        return widget
    end

    for index, option in ipairs(options) do
        local rowY = (index - 1) * (ROW_HEIGHT + ROW_GAP)
        local rowName = name .. "_Opt" .. tostring(index)
        local row = CreateChild(root, descs.row, rowName, 10)
        local mark = row and CreateChild(row, descs.mark, rowName .. "_Mark", 5)
        local labelWidget = row and CreateChild(row, descs.label, rowName .. "_Label", 5)
        if not (row and mark and labelWidget) then
            pcall(function() root:DestroyWidget() end)
            return nil
        end

        SetPlacement(row, 0, rowY, w, ROW_HEIGHT)
        SetPlacement(mark, MARK_X, MARK_Y, MARK_SIZE, MARK_SIZE)
        local labelW = math.max(40, w - LABEL_X - LABEL_RIGHT_PAD)
        SetPlacement(labelWidget, LABEL_X, 0, labelW, ROW_HEIGHT)
        pcall(function() row:Show(true) end)
        pcall(function() mark:Show(true) end)
        pcall(function() labelWidget:Show(true) end)
        SetText(labelWidget, option.label)

        local rowId = Try(function() return row:GetId() end)
        option.row = row
        option.rowId = rowId
        option.rowName = rowName
        option.mark = mark
        option.labelWidget = labelWidget
        if rowId then
            optionByRowId[rowId] = option
        end
        optionByRowName[rowName] = option
    end

    local selectedId = nil
    if opts.selectedId ~= nil then
        local key = tostring(opts.selectedId)
        if optionsById[key] then selectedId = key end
    end

    local entry = {
        id = rootId,
        root = root,
        form = form,
        name = name,
        x = x or 0,
        y = y or 0,
        width = w,
        height = math.max(1, height),
        options = options,
        optionsById = optionsById,
        selectedId = selectedId,
        hoveredId = nil,
        disabled = opts.disabled == true,
        onChange = type(opts.onChange) == "function" and opts.onChange or nil,
    }
    for _, option in ipairs(options) do
        option.group = entry
    end
    groupsById[rootId] = entry

    ApplyAll(entry)
    return root
end

function UIRadioGroup.GetSelected(root)
    local group = EnsureGroup(root)
    return group and group.selectedId or nil
end

function UIRadioGroup.GetSelectedItem(root)
    local group = EnsureGroup(root)
    if not group or not group.selectedId then return nil end
    local option = group.optionsById[group.selectedId]
    if not option then return nil end
    return {
        id = option.id,
        label = option.label,
        disabled = option.disabled,
        data = option.data,
    }
end

function UIRadioGroup.GetOptions(root)
    local group = EnsureGroup(root)
    local out = {}
    if not group then return out end
    for index, option in ipairs(group.options) do
        out[index] = {
            id = option.id,
            label = option.label,
            disabled = option.disabled,
            data = option.data,
        }
    end
    return out
end

function UIRadioGroup.SetSelected(root, id, silent)
    local group = EnsureGroup(root)
    if not group then return false end
    local key = id ~= nil and tostring(id) or nil
    if key ~= nil and not group.optionsById[key] then return false end
    local changed = group.selectedId ~= key
    group.selectedId = key
    if key == nil then
        group.hoveredId = nil
    end
    ApplyAll(group)
    if changed and not silent and type(group.onChange) == "function" then
        pcall(group.onChange, group.root, key, key and group.optionsById[key] or nil)
    end
    return true
end

function UIRadioGroup.SetOptionLabel(root, id, label)
    local group = EnsureGroup(root)
    if not group then return false end
    local option = group.optionsById[tostring(id)]
    if not option then return false end
    option.label = label or ""
    SetText(option.labelWidget, option.label)
    return true
end

function UIRadioGroup.SetOptionEnabled(root, id, enabled)
    local group = EnsureGroup(root)
    if not group then return false end
    local option = group.optionsById[tostring(id)]
    if not option then return false end
    option.disabled = enabled == false
    if option.disabled and group.hoveredId == option.id then
        group.hoveredId = nil
    end
    ApplyOption(group, option)
    return true
end

function UIRadioGroup.IsOptionEnabled(root, id)
    local group = EnsureGroup(root)
    if not group then return false end
    local option = group.optionsById[tostring(id)]
    if not option then return false end
    return not IsOptionDisabled(group, option)
end

function UIRadioGroup.SetEnabled(root, enabled)
    local group = EnsureGroup(root)
    if not group then return false end
    group.disabled = enabled == false
    if group.disabled then group.hoveredId = nil end
    ApplyAll(group)
    return true
end

function UIRadioGroup.IsEnabled(root)
    local group = EnsureGroup(root)
    return group ~= nil and group.disabled ~= true
end

function UIRadioGroup.BindChange(root, callback)
    local group = EnsureGroup(root)
    if not group then return end
    group.onChange = type(callback) == "function" and callback or nil
end

function UIRadioGroup.Refresh(root)
    local group = EnsureGroup(root)
    if not group then return end
    ApplyAll(group)
end

function UIRadioGroup.Destroy(root)
    local group = EnsureGroup(root)
    if not group then return end
    groupsById[group.id] = nil
    for _, option in ipairs(group.options) do
        if option.rowId then optionByRowId[option.rowId] = nil end
        if option.rowName then optionByRowName[option.rowName] = nil end
    end
    if IsValid(group.root) then
        pcall(function() group.root:DestroyWidget() end)
    end
end

local function FindOption(params)
    local widget = params.widget
    local option = nil
    if IsValid(widget) then
        local id = Try(function() return widget:GetId() end)
        option = id and optionByRowId[id] or nil
    end
    if not option and type(params.sender) == "string" then
        option = optionByRowName[params.sender]
    end
    return option
end

local function OnSelect(params)
    if type(params) ~= "table" or params.active == false then return end
    if DnD and rawget(DnD, "JustDropped") then return end
    local option = FindOption(params)
    if not option then return end
    local group = option.group
    if not group or not IsValid(group.root) then return end
    if IsOptionDisabled(group, option) then return end
    if group.selectedId == option.id then return end
    group.selectedId = option.id
    group.hoveredId = option.id
    ApplyAll(group)
    if type(group.onChange) == "function" then
        pcall(group.onChange, group.root, option.id, option)
    end
end

local function OnPointing(params)
    if type(params) ~= "table" then return end
    local option = FindOption(params)
    if not option then return end
    local group = option.group
    if not group or not IsValid(group.root) then return end
    if params.active == true then
        if IsOptionDisabled(group, option) then return end
        if group.hoveredId == option.id then return end
        group.hoveredId = option.id
        ApplyAll(group)
    else
        if group.hoveredId ~= option.id then return end
        group.hoveredId = nil
        ApplyAll(group)
    end
end

if not handlersRegistered then
    handlersRegistered = true
    pcall(common.RegisterReactionHandler, OnSelect, REACTION_SELECT)
    pcall(common.RegisterReactionHandler, OnPointing, REACTION_POINTING)
end

Global("UIRadioGroup", UIRadioGroup)

-- Usage:
-- local radio = UIRadioGroup.Create(parent, "ModeRadio", 16, 16, 280, {
--     items = {
--         { id = "auto", label = Wide("Автоматически") },
--         { id = "high", label = Wide("Высокое") },
--         { id = "low", label = Wide("Низкое") },
--         { id = "off", label = Wide("Отключено"), disabled = true },
--     },
--     selectedId = "auto",
--     onChange = function(root, id, item) end,
-- })
-- UIRadioGroup.SetSelected(radio, "high")
-- UIRadioGroup.SetSelected(radio, nil) -- снять выбор
-- UIRadioGroup.SetOptionLabel(radio, "high", Wide("Максимум"))
-- UIRadioGroup.SetOptionEnabled(radio, "off", true)
-- UIRadioGroup.SetEnabled(radio, false)
-- UIRadioGroup.GetSelected(radio) / GetSelectedItem(radio) / GetOptions(radio)
-- UIRadioGroup.IsEnabled(radio) / IsOptionEnabled(radio, "low") / Refresh / BindChange / Destroy
