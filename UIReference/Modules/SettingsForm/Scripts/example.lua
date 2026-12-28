-- SettingsForm: sectioned settings form with toggle/input rows and save/reset footer.
-- Depends on Checkbox (UICheckbox), Input (UIInput) and TextButton (UITextButton).
-- Copy together with Modules/SettingsForm, Modules/Checkbox, Modules/Input, Modules/TextButton.

local GROUP = "UIRefSettingsForm"
local ADDON_NAME = "UIReference"

local PAD = 12
local SECTION_H = 36
local ROW_H = 44
local SECTION_GAP = 8
local FOOTER_H = 44
local LABEL_X = 14
local RIGHT_PAD = 14
local TOGGLE_SIZE = 16
local TOGGLE_Y = 14
local INPUT_H = 32
local INPUT_Y = 6
local DEFAULT_INPUT_W = 220
local BUTTON_H = 32
local BUTTON_Y = 6
local BUTTON_GAP = 8
local RESET_W = 110
local SAVE_W = 130

local LABEL_FORMAT = '<html fontname="AllodsSystem" fontsize="13" color="0xffe8f6ff" aligny="middle" alignx="left"><r name="value"/></html>'
local LABEL_DISABLED_FORMAT = '<html fontname="AllodsSystem" fontsize="13" color="0xff7f95aa" aligny="middle" alignx="left"><r name="value"/></html>'
local DESC_FORMAT = '<html fontname="AllodsSystem" fontsize="11" color="0xff9fb4c8" aligny="middle" alignx="left"><r name="value"/></html>'
local DESC_DISABLED_FORMAT = '<html fontname="AllodsSystem" fontsize="11" color="0xff62778c" aligny="middle" alignx="left"><r name="value"/></html>'

local entries = {} -- root widget id -> entry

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

local function ToPlain(value)
    if value == nil then return "" end
    if type(value) == "string" then return value end
    local ok, plain = pcall(userMods.FromWString, value)
    if ok and type(plain) == "string" then return plain end
    local ok2, text = pcall(tostring, value)
    if ok2 and type(text) == "string" then return text end
    return ""
end

local function HasText(value)
    if value == nil then return false end
    return ToPlain(value) ~= ""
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
            sizeY = h or ROW_H,
        })
    end)
end

local function CloneValues(values)
    local out = {}
    for key, value in pairs(values or {}) do
        out[key] = value
    end
    return out
end

local function ValuesEqual(a, b)
    for key, value in pairs(a or {}) do
        if (b or {})[key] ~= value then return false end
    end
    for key, value in pairs(b or {}) do
        if (a or {})[key] ~= value then return false end
    end
    return true
end

local function DepsReady()
    return type(UICheckbox) == "table"
        and type(UIInput) == "table"
        and type(UITextButton) == "table"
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

local function RefreshDirty(entry)
    entry.dirty = not ValuesEqual(entry.values, entry.saved)
end

local function UpdateStatus(entry)
    if not IsValid(entry.statusWidget) then return end
    local text = entry.dirty and entry.statusDirty or entry.statusSaved
    SetText(entry.statusWidget, text)
end

local function ApplyRowFormat(info)
    local labelFormat = info.disabled and LABEL_DISABLED_FORMAT or LABEL_FORMAT
    local descFormat = info.disabled and DESC_DISABLED_FORMAT or DESC_FORMAT
    if IsValid(info.labelWidget) then
        pcall(function() info.labelWidget:SetFormat(ToWide(labelFormat)) end)
    end
    if IsValid(info.descWidget) then
        pcall(function() info.descWidget:SetFormat(ToWide(descFormat)) end)
    end
end

local function LayoutRow(entry, info, rowW)
    if not IsValid(info.row) then return end
    local controlW = info.type == "input" and info.inputWidth or TOGGLE_SIZE
    local textW = math.max(80, rowW - LABEL_X - RIGHT_PAD - controlW - 16)
    local hasDesc = info.hasDesc == true
    local labelY = hasDesc and 3 or 1
    local labelH = hasDesc and 20 or (ROW_H - 2)

    SetPlacement(info.labelWidget, LABEL_X, labelY, textW, labelH)
    SetPlacement(info.descWidget, LABEL_X, 22, textW, 18)
    if IsValid(info.descWidget) then
        pcall(function() info.descWidget:Show(hasDesc) end)
    end

    if info.type == "toggle" then
        SetPlacement(info.control, rowW - RIGHT_PAD - TOGGLE_SIZE, TOGGLE_Y, TOGGLE_SIZE, TOGGLE_SIZE)
    elseif info.type == "input" then
        SetPlacement(info.control, rowW - RIGHT_PAD - info.inputWidth, INPUT_Y, info.inputWidth, INPUT_H)
    end
end

local function Layout(entry)
    local innerW = math.max(240, entry.width - PAD * 2)
    local y = PAD

    for _, section in ipairs(entry.sections) do
        SetPlacement(section.header, PAD, y, innerW, SECTION_H)
        SetPlacement(section.accent, 0, 0, 3, SECTION_H)
        SetPlacement(section.titleWidget, 14, 1, math.max(40, innerW - 28), SECTION_H - 2)
        y = y + SECTION_H
        for _, row in ipairs(section.rows) do
            SetPlacement(row.row, PAD, y, innerW, ROW_H)
            LayoutRow(entry, row, innerW)
            y = y + ROW_H
        end
        y = y + SECTION_GAP
    end

    local height
    if entry.hasFooter then
        local footerY = y
        height = footerY + FOOTER_H + PAD
        local saveX = entry.width - PAD - SAVE_W
        local resetX = saveX - BUTTON_GAP - RESET_W
        local statusW = math.max(80, resetX - (PAD + 2) - 12)
        SetPlacement(entry.statusWidget, PAD + 2, footerY + 10, statusW, 24)
        SetPlacement(entry.resetButton, resetX, footerY + BUTTON_Y, RESET_W, BUTTON_H)
        SetPlacement(entry.saveButton, saveX, footerY + BUTTON_Y, SAVE_W, BUTTON_H)
    else
        if #entry.sections > 0 then
            height = y - SECTION_GAP + PAD
        else
            height = PAD * 2
        end
    end

    entry.height = math.max(60, height)
    SetPlacement(entry.root, entry.x, entry.y, entry.width, entry.height)
end

local function ApplyRowValue(entry, info, value)
    if not IsValid(info.control) then return end
    entry.applying = true
    if info.type == "toggle" then
        pcall(UICheckbox.SetChecked, info.control, value == true, true)
    elseif info.type == "input" then
        pcall(UIInput.SetText, info.control, value or "")
    end
    entry.applying = false
end

local function HandleRowChange(entry, info, value, silent)
    entry.values[info.id] = value
    RefreshDirty(entry)
    UpdateStatus(entry)
    if not silent and type(entry.onChange) == "function" then
        pcall(entry.onChange, info.id, value, CloneValues(entry.values), entry.root)
    end
end

local UISettingsForm = {}

function UISettingsForm.Create(parent, name, x, y, width, opts)
    opts = opts or {}
    if not DepsReady() then
        pcall(common.LogError, ADDON_NAME,
            "settings form: requires Checkbox (UICheckbox), Input (UIInput) and TextButton (UITextButton)")
        return nil
    end

    local form = rawget(_G, "mainForm") or Try(common.GetAddonMainForm, ADDON_NAME)
    if not form then return nil end
    local group = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    if not group then
        pcall(common.LogError, ADDON_NAME, "settings form: template group UIRefSettingsForm not found")
        return nil
    end
    local function Desc(templateName)
        return Try(function() return group:GetWidget(templateName) end)
    end

    local rootDesc = Desc("SettingsFormRoot")
    local sectionDesc = Desc("SettingsFormSection")
    local accentDesc = Desc("SettingsFormAccent")
    local sectionTitleDesc = Desc("SettingsFormSectionTitle")
    local rowDesc = Desc("SettingsFormRow")
    local labelDesc = Desc("SettingsFormLabel")
    local descriptionDesc = Desc("SettingsFormDescription")
    local statusDesc = Desc("SettingsFormStatus")
    if not (rootDesc and sectionDesc and accentDesc and sectionTitleDesc
        and rowDesc and labelDesc and descriptionDesc and statusDesc) then
        pcall(common.LogError, ADDON_NAME, "settings form: required templates are missing")
        return nil
    end

    local w = math.max(360, tonumber(width) or 812)
    local root = Try(function() return form:CreateChildByDesc(rootDesc) end)
    if not root then return nil end
    if parent then pcall(function() parent:AddChild(root) end) end
    pcall(function() root:SetName(name) end)
    SetPlacement(root, x or 0, y or 0, w, 200)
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
        height = 200,
        sections = {},
        sectionsById = {},
        rows = {},
        values = {},
        saved = {},
        dirty = false,
        applying = false,
        hasFooter = opts.footer ~= false,
        statusWidget = nil,
        saveButton = nil,
        resetButton = nil,
        statusSaved = ToWide(opts.statusSaved or "Saved"),
        statusDirty = ToWide(opts.statusDirty or "Unsaved changes"),
        onChange = type(opts.onChange) == "function" and opts.onChange or nil,
        onSave = type(opts.onSave) == "function" and opts.onSave or nil,
        onReset = type(opts.onReset) == "function" and opts.onReset or nil,
    }
    entries[rootId] = entry

    local function CreatePart(desc, parentWidget, partName)
        local widget = Try(function() return form:CreateChildByDesc(desc) end)
        if not widget then return nil end
        if parentWidget then pcall(function() parentWidget:AddChild(widget) end) end
        pcall(function() widget:SetName(partName) end)
        pcall(function() widget:Show(true) end)
        return widget
    end

    for sectionIndex, rawSection in ipairs(opts.sections or {}) do
        local sectionDef = type(rawSection) == "table" and rawSection or { title = rawSection }
        local sectionId = sectionDef.id ~= nil and tostring(sectionDef.id) or tostring(sectionIndex)
        local titleWide = ToWide(sectionDef.title or sectionId)
        local header = CreatePart(sectionDesc, root, name .. "Section_" .. sectionId)
        if header then
            local accent = CreatePart(accentDesc, header, name .. "Accent_" .. sectionId)
            local titleWidget = CreatePart(sectionTitleDesc, header, name .. "SectionTitle_" .. sectionId)
            local section = {
                id = sectionId,
                header = header,
                accent = accent,
                titleWidget = titleWidget,
                titleWide = titleWide,
                rows = {},
            }
            SetText(titleWidget, titleWide)
            entry.sections[#entry.sections + 1] = section
            entry.sectionsById[sectionId] = section

            for rowIndex, rawRow in ipairs(sectionDef.rows or {}) do
                local rowDef = type(rawRow) == "table" and rawRow or { label = rawRow }
                local rowId = rowDef.id ~= nil and tostring(rowDef.id) or (sectionId .. "_" .. tostring(rowIndex))
                local kind = rowDef.type == "input" and "input" or "toggle"
                local rowName = name .. "Row_" .. rowId
                local rowWidget = CreatePart(rowDesc, root, rowName)
                if rowWidget then
                    local labelWidget = CreatePart(labelDesc, rowWidget, rowName .. "Label")
                    local descWidget = CreatePart(descriptionDesc, rowWidget, rowName .. "Desc")
                    local labelWide = ToWide(rowDef.label or rowId)
                    local descWide = ToWide(rowDef.description or "")

                    local info = {
                        id = rowId,
                        section = section,
                        type = kind,
                        row = rowWidget,
                        labelWidget = labelWidget,
                        descWidget = descWidget,
                        labelWide = labelWide,
                        descWide = descWide,
                        hasDesc = HasText(descWide),
                        placeholderWide = ToWide(rowDef.placeholder or ""),
                        inputWidth = math.max(80, tonumber(rowDef.inputWidth) or DEFAULT_INPUT_W),
                        disabled = rowDef.disabled == true,
                        control = nil,
                    }
                    ApplyRowFormat(info)
                    SetText(labelWidget, labelWide)
                    SetText(descWidget, descWide)

                    local value
                    if kind == "toggle" then
                        value = rowDef.value == true
                        info.control = UICheckbox.Create(
                            rowWidget, rowName .. "Checkbox", 0, 0, value,
                            { disabled = info.disabled }
                        )
                        if info.control then
                            UICheckbox.BindChange(info.control, function(button, checked)
                                if entry.applying then return end
                                HandleRowChange(entry, info, checked == true, false)
                            end)
                        end
                    else
                        value = ToPlain(rowDef.value)
                        info.control = UIInput.Create(
                            rowWidget, rowName .. "Input", 0, 0, info.inputWidth,
                            {
                                text = value,
                                placeholder = info.placeholderWide,
                                disabled = info.disabled,
                            }
                        )
                        if info.control then
                            UIInput.BindChange(info.control, function(widget, rawText)
                                if entry.applying then return end
                                HandleRowChange(entry, info, ToPlain(rawText), false)
                            end)
                        end
                    end

                    if not info.control then
                        pcall(common.LogError, ADDON_NAME,
                            "settings form: failed to create control for row " .. tostring(rowId))
                    end

                    section.rows[#section.rows + 1] = info
                    entry.rows[rowId] = info
                    entry.values[rowId] = value
                end
            end
        end
    end

    if entry.hasFooter then
        entry.statusWidget = CreatePart(statusDesc, root, name .. "Status")
        entry.resetButton = UITextButton.Create(root, name .. "ResetButton", 0, 0, RESET_W, {
            label = ToWide(opts.resetLabel or "Reset"),
        })
        entry.saveButton = UITextButton.Create(root, name .. "SaveButton", 0, 0, SAVE_W, {
            label = ToWide(opts.saveLabel or "Save"),
            selected = true,
        })
        if entry.resetButton then
            UITextButton.BindClick(entry.resetButton, function()
                UISettingsForm.Reset(root)
            end)
        end
        if entry.saveButton then
            UITextButton.BindClick(entry.saveButton, function()
                UISettingsForm.Save(root)
            end)
        end
    end

    entry.saved = CloneValues(entry.values)
    entry.dirty = false
    Layout(entry)
    UpdateStatus(entry)
    return root
end

function UISettingsForm.GetValues(root)
    local entry = EnsureEntry(root)
    return entry and CloneValues(entry.values) or {}
end

function UISettingsForm.GetValue(root, id)
    local entry = EnsureEntry(root)
    local row = entry and entry.rows[tostring(id)]
    if not row then return nil end
    return entry.values[row.id]
end

function UISettingsForm.SetValue(root, id, value, silent)
    local entry = EnsureEntry(root)
    local row = entry and entry.rows[tostring(id)]
    if not row then return false end
    if row.type == "toggle" then
        value = value == true
    else
        value = ToPlain(value)
    end
    if entry.values[row.id] == value then return false end
    entry.values[row.id] = value
    ApplyRowValue(entry, row, value)
    RefreshDirty(entry)
    UpdateStatus(entry)
    if not silent and type(entry.onChange) == "function" then
        pcall(entry.onChange, row.id, value, CloneValues(entry.values), entry.root)
    end
    return true
end

function UISettingsForm.SetValues(root, values, silent)
    local entry = EnsureEntry(root)
    if not entry or type(values) ~= "table" then return false end
    local changed = {}
    for id, rawValue in pairs(values) do
        local row = entry.rows[tostring(id)]
        if row then
            local value
            if row.type == "toggle" then
                value = rawValue == true
            else
                value = ToPlain(rawValue)
            end
            if entry.values[row.id] ~= value then
                entry.values[row.id] = value
                ApplyRowValue(entry, row, value)
                changed[#changed + 1] = { row = row, value = value }
            end
        end
    end
    RefreshDirty(entry)
    UpdateStatus(entry)
    if not silent and type(entry.onChange) == "function" then
        for _, item in ipairs(changed) do
            pcall(entry.onChange, item.row.id, item.value, CloneValues(entry.values), entry.root)
        end
    end
    return #changed > 0
end

function UISettingsForm.IsDirty(root)
    local entry = EnsureEntry(root)
    return entry ~= nil and entry.dirty == true
end

function UISettingsForm.Save(root)
    local entry = EnsureEntry(root)
    if not entry then return false end
    if type(entry.onSave) == "function" then
        local ok, result = pcall(entry.onSave, CloneValues(entry.values), entry.root)
        if not ok then
            pcall(common.LogError, ADDON_NAME, "settings form: onSave error: " .. tostring(result))
            return false
        end
        if result == false then return false end
    end
    entry.saved = CloneValues(entry.values)
    RefreshDirty(entry)
    UpdateStatus(entry)
    return true
end

function UISettingsForm.Reset(root, silent)
    local entry = EnsureEntry(root)
    if not entry then return false end
    entry.values = CloneValues(entry.saved)
    for id, row in pairs(entry.rows) do
        ApplyRowValue(entry, row, entry.values[id])
    end
    RefreshDirty(entry)
    UpdateStatus(entry)
    if not silent and type(entry.onReset) == "function" then
        pcall(entry.onReset, CloneValues(entry.values), entry.root)
    end
    return true
end

function UISettingsForm.SetStatus(root, text)
    local entry = EnsureEntry(root)
    if not entry then return end
    SetText(entry.statusWidget, text)
end

function UISettingsForm.SetStatusTexts(root, savedText, dirtyText)
    local entry = EnsureEntry(root)
    if not entry then return end
    entry.statusSaved = ToWide(savedText)
    entry.statusDirty = ToWide(dirtyText)
    UpdateStatus(entry)
end

function UISettingsForm.SetButtonLabels(root, saveLabel, resetLabel)
    local entry = EnsureEntry(root)
    if not entry then return end
    if entry.saveButton and saveLabel ~= nil then
        UITextButton.SetLabel(entry.saveButton, ToWide(saveLabel))
    end
    if entry.resetButton and resetLabel ~= nil then
        UITextButton.SetLabel(entry.resetButton, ToWide(resetLabel))
    end
end

function UISettingsForm.SetSectionTitle(root, sectionId, title)
    local entry = EnsureEntry(root)
    local section = entry and entry.sectionsById[tostring(sectionId)]
    if not section then return end
    section.titleWide = ToWide(title)
    SetText(section.titleWidget, section.titleWide)
end

function UISettingsForm.SetLabel(root, rowId, label, description)
    local entry = EnsureEntry(root)
    local row = entry and entry.rows[tostring(rowId)]
    if not row then return end
    if label ~= nil then
        row.labelWide = ToWide(label)
        SetText(row.labelWidget, row.labelWide)
    end
    if description ~= nil then
        row.descWide = ToWide(description)
        row.hasDesc = HasText(row.descWide)
        SetText(row.descWidget, row.descWide)
        LayoutRow(entry, row, math.max(240, entry.width - PAD * 2))
    end
end

function UISettingsForm.SetPlaceholder(root, rowId, placeholder)
    local entry = EnsureEntry(root)
    local row = entry and entry.rows[tostring(rowId)]
    if not row or row.type ~= "input" then return end
    row.placeholderWide = ToWide(placeholder or "")
    if IsValid(row.control) then
        UIInput.SetPlaceholder(row.control, row.placeholderWide)
    end
end

function UISettingsForm.SetEnabled(root, rowId, enabled)
    local entry = EnsureEntry(root)
    local row = entry and entry.rows[tostring(rowId)]
    if not row then return end
    row.disabled = enabled == false
    ApplyRowFormat(row)
    if not IsValid(row.control) then return end
    if row.type == "toggle" then
        pcall(UICheckbox.SetEnabled, row.control, not row.disabled)
    else
        pcall(UIInput.SetEnabled, row.control, not row.disabled)
    end
end

function UISettingsForm.GetControl(root, rowId)
    local entry = EnsureEntry(root)
    local row = entry and entry.rows[tostring(rowId)]
    return row and row.control or nil
end

function UISettingsForm.Refresh(root)
    local entry = EnsureEntry(root)
    if not entry then return end
    Layout(entry)
    UpdateStatus(entry)
end

function UISettingsForm.Destroy(root)
    local entry = EnsureEntry(root)
    if not entry then return end
    entries[entry.id] = nil
    if IsValid(entry.root) then
        pcall(function() entry.root:DestroyWidget() end)
    end
end

Global("UISettingsForm", UISettingsForm)

-- Usage:
-- local form = UISettingsForm.Create(parent, "MySettingsForm", 16, 16, 812, {
--     statusSaved = Wide("Сохранено"),
--     statusDirty = Wide("Есть несохранённые изменения"),
--     saveLabel = Wide("Сохранить"),
--     resetLabel = Wide("Сбросить"),
--     sections = {
--         {
--             id = "notifications",
--             title = Wide("Уведомления"),
--             rows = {
--                 { id = "hints", type = "toggle", label = Wide("Показывать подсказки"),
--                   description = Wide("Подсказки во время боя."), value = true },
--                 { id = "profile", type = "input", label = Wide("Название профиля"),
--                   description = Wide("Используется в списке наборов."),
--                   value = "BossMarkers", placeholder = Wide("Мой профиль") },
--             },
--         },
--     },
--     onChange = function(id, value, values, root) end,
--     onSave = function(values, root) return true end,
--     onReset = function(values, root) end,
-- })
-- form = UISettingsForm.Create(...) -- returns root widget
-- UISettingsForm.GetValues(form) / GetValue(form, "hints")
-- UISettingsForm.SetValue(form, "hints", false)
-- UISettingsForm.IsDirty(form) / Save(form) / Reset(form)
-- UISettingsForm.SetSectionTitle / SetLabel / SetPlaceholder / SetStatusTexts / SetButtonLabels / Refresh / Destroy
