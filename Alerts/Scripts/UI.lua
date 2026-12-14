local A = AlertsAddon
local UI = A.UI

local selectedRule = nil
local lastRenderedRule = nil
local collapsed = {}

local function T(key, ...)
    return A.T(key, ...)
end

local function OnModalClosed(fn)
    UI.OnScopeClear("modal", "AlertsModalClosed", function()
        UI.OnScopeClear("modal", "AlertsModalClosed", nil)
        if UI.windowVisible then
            UI.RenderBody()
        end
    end)
end

local function UpdateRuleField(rule, field, value, redraw)
    if not A.Settings() or not A.Settings().enabled then return false end
    if A.Update(rule, field, value) then
        if field == "textEnabled" then
            if rule.textEnabled then
                A.Display.OpenPreview(rule)
            else
                A.Display.ClosePreview()
            end
        else
            A.Display.RefreshPreview(rule)
        end
        if redraw then
            UI.RenderBody()
        end
        return true
    end
    return false
end

local function CreateListManager(scroll, scope)
    local rows = {}
    local function clear()
        for _, widget in ipairs(rows) do
            if A.IsValidWidget(widget) then
                pcall(function() scroll:Remove(widget) end)
            end
            local ok, id = pcall(function() return widget:GetId() end)
            if ok and id and UI.scopes[scope] and UI.scopes[scope].widgets then
                UI.scopes[scope].widgets[id] = nil
            end
            A.DestroyWidget(widget)
        end
        rows = {}
    end
    local function add(widget)
        rows[#rows + 1] = widget
        if widget then
            pcall(function() scroll:PushBack(widget) end)
        end
        return widget
    end
    local function finish(offset)
        pcall(function() scroll:ForceReposition() end)
        pcall(function() scroll:SetContainerOffset(offset or 0) end)
    end
    return clear, add, finish
end

local function RowWidth(scroll)
    return scroll:GetPlacementPlain().sizeX - 48
end

local function AddRuleColorRow(row, width, labelText, rule, rKey, gKey, bKey, prefix)
    local colorObj = {
        red = rule[rKey],
        green = rule[gKey],
        blue = rule[bKey],
    }
    local defaultColor = {
        red = A.Defaults[rKey],
        green = A.Defaults[gKey],
        blue = A.Defaults[bKey],
    }
    local labelWidth = math.min(190, math.max(108, width - 294))
    UI.Label(row, labelText, 4, 0, labelWidth, 28, "body")
    local swatchX = labelWidth + 8
    local swatch = UI.Divider(row, swatchX, 5, 18, 18, "body")
    local function updateSwatch()
        if A.IsValidWidget(swatch) then
            swatch:SetBackgroundColor({
                a = 1,
                r = colorObj.red / 255,
                g = colorObj.green / 255,
                b = colorObj.blue / 255,
            })
        end
    end
    updateSwatch()
    local keys = { "red", "green", "blue" }
    local labels = { "R", "G", "B" }
    local inputs = {}
    local function commitColor()
        rule[rKey] = colorObj.red
        rule[gKey] = colorObj.green
        rule[bKey] = colorObj.blue
        A.Changed(false, rule)
        A.Display.RefreshPreview(rule)
    end
    for index, colorKey in ipairs(keys) do
        local rx = swatchX + 34 + (index - 1) * 68
        UI.Label(row, labels[index], rx, 0, 16, 28, "body")
        local input = UI.IntegerInput(row, colorObj[colorKey], rx + 18, 0, 44, 0, 255, "body", function(value)
            colorObj[colorKey] = value
            updateSwatch()
            commitColor()
        end)
        if input then
            input:SetName(prefix .. "_" .. colorKey)
            pcall(function() input:SetPlacementPlain({ sizeY = 28 }) end)
        end
        inputs[colorKey] = input
    end
    local reset = UI.Button(row, "", swatchX + 242, 0, 28, nil, "body", "Button", 28)
    if reset then
        reset:SetName(prefix .. "_reset")
        local icon = UI.New("Icon", reset, nil, 4, 4, 20, 20, "body")
        if icon then
            local textureGroup = UI.GetTextureGroup("AlertsIcons")
            if textureGroup then
                local texture = textureGroup:GetTexture("Reset")
                if texture then icon:SetBackgroundTexture(texture) end
            end
            pcall(function() icon:SetTransparentInput(true) end)
        end
        UI.Bind(reset, function()
            for _, colorKey in ipairs(keys) do
                colorObj[colorKey] = defaultColor[colorKey]
                if inputs[colorKey] then
                    UI.SetInputText(inputs[colorKey], tostring(colorObj[colorKey]))
                end
            end
            updateSwatch()
            commitColor()
        end)
    end
end

local OpenNamePicker
local OpenSoundPicker
local OpenPanelPicker
local OpenPanelManager
local OpenContextMenu

local function OpenAddAlertModal()
    local modal = UI.DarkModal(T("addAlert"), 460, 200)
    if not modal then return end
    UI.Label(modal, T("alertName"), 20, 46, 420, 26, "modal")
    local input = UI.Input(modal, "", 20, 76, 420, "modal")
    if input then input:SetName("AlertsNewName") end
    local addButton
    local function submit()
        if A.unloading then return end
        local name = UI.Read(input)
        if name == "" then return end
        local rule = A.Add(name)
        if rule then selectedRule = rule end
        UI.CloseModal()
    end
    addButton = UI.Button(modal, T("add"), 20, 136, 160, submit, "modal", "BlackGoldButton", 30)
    if addButton then
        addButton:SetName("AlertsCreate")
        addButton:Enable(false)
    end
    if input then
        UI.BindText(input, function()
            local text = UI.Read(input)
            if addButton then addButton:Enable(text ~= "") end
        end)
        UI.BindEnter(input, function()
            if UI.Read(input) ~= "" then submit() end
        end)
        pcall(function() input:SetFocus(true) end)
        pcall(function() input:SetCursorPos(0) end)
    end
    UI.Button(modal, T("cancel"), 280, 136, 160, function() UI.CloseModal() end, "modal", "BlackGoldButton", 30)
    OnModalClosed()
end

local function OpenRenameModal(rule)
    local modal = UI.DarkModal(T("rename"), 460, 180)
    if not modal then return end
    local input = UI.Input(modal, rule.name, 20, 52, 420, "modal")
    if input then input:SetName("AlertsRename") end
    local function save()
        local name = UI.Read(input)
        if name == "" then return end
        if rule.name ~= name then
            A.Update(rule, "name", name)
        end
        UI.CloseModal()
    end
    UI.Button(modal, T("save"), 20, 112, 130, save, "modal", "Button", 30)
    UI.Button(modal, T("cancel"), 170, 112, 130, function() UI.CloseModal() end, "modal", "Button", 30)
    if input then
        UI.BindEnter(input, save)
        pcall(function() input:SetFocus(true) end)
        pcall(function() input:SetCursorPos(0) end)
    end
    OnModalClosed()
end

OpenPanelPicker = function(rule)
    local modal = UI.DarkModal(T("panelSelect"), 440, 430)
    if not modal then return end
    local search = UI.Input(modal, "", 16, 48, 408, "modal")
    if search then search:SetName("AlertsPanelPickerSearch") end
    local scroll = UI.Scroll(modal, "AlertsPanelPicker", 16, 90, 408, 324, "modal")
    local clearList, addRow, finishList = CreateListManager(scroll, "modal")
    local function rebuild()
        clearList()
        local query = search and A.Strings.Folded(UI.Read(search)) or ""
        local width = RowWidth(scroll)
        for _, panel in ipairs(A.Settings().panels) do
            if query == "" or A.Strings.Folded(panel.name):find(query, 1, true) then
                local row = UI.New("Panel", scroll, nil, 0, 0, width, 34, "modal")
                if row then
                    local button = UI.Button(row, panel.name, 4, 0, width - 8, function()
                        if A.Update(rule, "panelId", panel.id) then
                            UI.CloseModal()
                        end
                    end, "modal", "RowButton", 30)
                    if button then
                        button:SetName("AlertsPanelChoice_" .. panel.id)
                        button:SetVariant(rule.panelId == panel.id and 1 or 0)
                    end
                    addRow(row)
                end
            end
        end
        finishList(0)
    end
    if search then UI.BindText(search, rebuild) end
    rebuild()
    OnModalClosed()
end

OpenSoundPicker = function(rule)
    local height = math.min(386, 56 + #A.SoundNames * 30)
    local modal = UI.DarkModal(T("soundName"), 240, height)
    if not modal then return end
    local scroll = UI.Scroll(modal, "AlertsSoundList", 8, 40, 224, height - 48, "modal")
    local _, addRow, finishList = CreateListManager(scroll, "modal")
    local width = RowWidth(scroll)
    for _, soundName in ipairs(A.SoundNames) do
        local button = UI.Button(scroll, A.SoundLabel(soundName), 0, 0, width, function()
            if rule.sound and rule.soundName ~= soundName then
                UpdateRuleField(rule, "soundName", soundName, false)
            end
            UI.CloseModal()
        end, "modal", "RowButton", 30)
        if button then
            button:SetName("AlertsSoundChoice_" .. soundName)
            button:SetVariant(rule.soundName == soundName and 1 or 0)
            pcall(function() button:SetPlacementPlain({ sizeY = 30 }) end)
            addRow(button)
        end
    end
    finishList(0)
    OnModalClosed()
end

OpenNamePicker = function(rule, fieldName, titleText)
    local modal = UI.DarkModal(titleText, 520, 530)
    if not modal then return end

    local function getList()
        local list = rule[fieldName]
        if type(list) ~= "table" then
            list = {}
            rule[fieldName] = list
        end
        return list
    end

    local pool = {}
    local seen = {}
    local function addToPool(value)
        local text = A.Trim(value)
        if text == "" then return end
        local key = A.Strings.Folded(text)
        if not seen[key] then
            seen[key] = true
            pool[#pool + 1] = text
        end
    end
    for _, item in ipairs(getList()) do addToPool(item) end
    if rule.matchName and rule.matchName ~= "" then addToPool(rule.matchName) end
    for _, otherRule in ipairs(A.Settings().rules) do
        if otherRule.matchName and otherRule.matchName ~= "" then addToPool(otherRule.matchName) end
        for _, name in ipairs(otherRule.combineNames or {}) do addToPool(name) end
        for _, name in ipairs(otherRule.unlessNames or {}) do addToPool(name) end
    end
    local function scanBuffs(id)
        if not id then return end
        local buffs = A.SafeCall(object.GetBuffs, id)
        for _, buffId in pairs(buffs or {}) do
            local info = A.SafeCall(object.GetBuffInfo, buffId)
            if info and info.name then addToPool(A.Text(info.name)) end
        end
    end
    if avatar.IsExist() then
        scanBuffs(avatar.GetId())
        scanBuffs(A.SafeCall(avatar.GetTarget))
        local units = A.SafeCall(avatar.GetUnitList) or {}
        for _, id in pairs(units) do scanBuffs(id) end
    end

    local search = UI.Input(modal, "", 16, 48, 488, "modal")
    local scroll = UI.Scroll(modal, "AlertsNameList", 16, 90, 488, 348, "modal")
    local clearList, addRow, finishList = CreateListManager(scroll, "modal")

    local function containsName(list, value)
        for _, item in ipairs(list) do
            if item == value then return true end
        end
        return false
    end

    local function rebuild()
        clearList()
        local query = search and A.Strings.Folded(UI.Read(search)) or ""
        local list = getList()
        local width = RowWidth(scroll)
        for _, name in ipairs(pool) do
            if query == "" or A.Strings.Folded(name):find(query, 1, true) then
                local row = UI.New("Panel", scroll, nil, 0, 0, width, 34, "modal")
                if row then
                    local function toggle()
                        local target = getList()
                        local index = nil
                        for i, item in ipairs(target) do
                            if item == name then index = i; break end
                        end
                        if index then
                            table.remove(target, index)
                        else
                            target[#target + 1] = name
                        end
                        A.Changed(true, rule)
                        local checkbox = row:GetChildChecked("AlertsNameCheck", false)
                        if checkbox and A.IsValidWidget(checkbox) then
                            checkbox:SetVariant(containsName(target, name) and 1 or 0)
                        end
                    end
                    local checkbox = UI.New("Checkbox", row, "AlertsNameCheck", 4, 7, 18, 18, "modal")
                    if checkbox then
                        checkbox:SetVariant(containsName(list, name) and 1 or 0)
                        UI.Bind(checkbox, toggle)
                    end
                    UI.Button(row, name, 30, 0, width - 34, toggle, "modal", "RowButton", 30)
                    addRow(row)
                end
            end
        end
        finishList(0)
    end

    if search then UI.BindText(search, rebuild) end
    rebuild()

    local addInput = UI.Input(modal, "", 16, 448, 360, "modal")
    if addInput then addInput:SetName("AlertsNameAddInput") end
    local function addNewName()
        local value = UI.Read(addInput)
        if value == "" then return end
        local list = getList()
        if not containsName(list, value) then
            list[#list + 1] = value
            A.Changed(true, rule)
        end
        addToPool(value)
        UI.SetInputText(addInput, "")
        rebuild()
    end
    local addButton = UI.Button(modal, T("add"), 384, 448, 120, addNewName, "modal", "BlackGoldButton", 30)
    if addInput then UI.BindEnter(addInput, addNewName) end
    UI.Button(modal, T("cancel"), 16, 486, 120, function() UI.CloseModal() end, "modal", "Button", 30)
    OnModalClosed()
end

OpenPanelManager = function()
    local modal = UI.DarkModal(T("panelsTitle"), 620, 540)
    if not modal then return end

    local backdrop = UI.New("Divider", modal, "AlertsPanelEditBackdrop", 244, 40, 364, 490, "modal")
    if backdrop then
        backdrop:SetBackgroundColor({ a = 1, r = 0.13, g = 0.14, b = 0.16 })
        pcall(function() backdrop:SetTransparentInput(true) end)
    end

    local settings = A.Settings()
    local selectedPanel = settings.panels[1]
    local search = UI.Input(modal, "", 16, 48, 216, "modal")
    if search then search:SetName("AlertsPanelSearch") end
    local listScroll = UI.Scroll(modal, "AlertsPanelList", 12, 90, 224, 358, "modal")
    local detailScroll = UI.Scroll(modal, "AlertsPanelDetails", 248, 48, 360, 448, "modal")
    local clearList, addListRow, finishList = CreateListManager(listScroll, "modal")
    local clearDetails, addDetailRow, finishDetails = CreateListManager(detailScroll, "modal")
    local listRows = {}
    local RebuildDetails

    local function RebuildList()
        clearList()
        listRows = {}
        local query = search and A.Strings.Folded(UI.Read(search)) or ""
        local width = RowWidth(listScroll)
        for _, panel in ipairs(A.Settings().panels) do
            if query == "" or A.Strings.Folded(panel.name):find(query, 1, true) then
                local row = UI.New("Panel", listScroll, nil, 0, 0, width, 34, "modal")
                if row then
                    local checkbox = UI.New("Checkbox", row, "AlertsPanelEnabled_" .. panel.id, 4, 7, 18, 18, "modal")
                    if checkbox then
                        checkbox:SetVariant(panel.enabled and 1 or 0)
                        UI.Bind(checkbox, function()
                            if A.UpdatePanel(panel, "enabled", not panel.enabled) then
                                checkbox:SetVariant(panel.enabled and 1 or 0)
                            end
                        end)
                    end
                    local hit = UI.Button(row, panel.name, 28, 0, width - 32, function()
                        selectedPanel = panel
                        RebuildList()
                        RebuildDetails()
                    end, "modal", "RowButton", 30)
                    if hit then
                        hit:SetName("AlertsPanelRow_" .. panel.id)
                        hit:SetVariant(selectedPanel == panel and 1 or 0)
                    end
                    listRows[panel.id] = { hit = hit, panel = panel }
                    addListRow(row)
                end
            end
        end
        finishList(0)
    end

    RebuildDetails = function()
        clearDetails()
        local panels = A.Settings().panels
        if not selectedPanel or not A.ContainsPanel(selectedPanel) then
            selectedPanel = panels[1]
        end
        if not selectedPanel then
            finishDetails(0)
            return
        end
        local width = RowWidth(detailScroll)
        local panel = selectedPanel

        local nameRow = UI.New("Panel", detailScroll, nil, 0, 0, width, 66, "modal")
        if nameRow then
            UI.Label(nameRow, T("panelName"), 4, 0, width - 8, 28, "modal")
            local nameInput = UI.Input(nameRow, panel.name, 4, 30, width - 8, "modal")
            if nameInput then
                nameInput:SetName("AlertsPanelName")
                UI.BindText(nameInput, function()
                    local text = UI.Read(nameInput)
                    if text ~= "" and text ~= panel.name and A.UpdatePanel(panel, "name", text) then
                        local info = listRows[panel.id]
                        if info and info.hit and A.IsValidWidget(info.hit) then
                            UI.Text(info.hit, text)
                        end
                    end
                end)
            end
            addDetailRow(nameRow)
        end

        local function AddNumericPanelRow(field, labelKey, minValue, maxValue)
            local row = UI.New("Panel", detailScroll, nil, 0, 0, width, 38, "modal")
            if row then
                UI.Label(row, T(labelKey), 4, 0, width - 88, 30, "modal")
                local input = UI.IntegerInput(row, panel[field], width - 80, 0, 72, minValue, maxValue, "modal", function(value)
                    A.UpdatePanel(panel, field, value)
                end)
                if input then input:SetName("AlertsPanel_" .. field) end
                addDetailRow(row)
            end
        end
        AddNumericPanelRow("width", "width", 180, 1200)
        AddNumericPanelRow("maxLines", "maxLines", 1, 12)

        local upRow = UI.New("Panel", detailScroll, nil, 0, 0, width, 38, "modal")
        if upRow then
            local upCheckbox
            upCheckbox = UI.Checkbox(upRow, T("upward"), panel.upward, 4, 0, width - 8, function()
                if A.UpdatePanel(panel, "upward", not panel.upward) then
                    if upCheckbox then upCheckbox:SetVariant(panel.upward and 1 or 0) end
                end
            end, "modal")
            if upCheckbox then upCheckbox:SetName("AlertsPanel_upward") end
            addDetailRow(upRow)
        end

        local deleteRow = UI.New("Panel", detailScroll, nil, 0, 0, width, 42, "modal")
        if deleteRow then
            local deleteButton = UI.Button(deleteRow, T("delete"), 4, 6, 150, function()
                if A.DeletePanel(panel) then
                    selectedPanel = A.Settings().panels[1]
                    RebuildList()
                    RebuildDetails()
                end
            end, "modal", "BlackGoldButton", 30)
            if deleteButton then
                deleteButton:SetName("AlertsPanelDelete")
                deleteButton:Enable(panel.id ~= 1)
            end
            addDetailRow(deleteRow)
        end
        finishDetails(0)
    end

    if search then UI.BindText(search, RebuildList) end
    RebuildList()
    RebuildDetails()

    UI.Button(modal, T("addPanel"), 16, 454, 208, function()
        local number = #A.Settings().panels + 1
        local name = T("addPanelName") .. " " .. tostring(number)
        local function exists(candidate)
            for _, panel in ipairs(A.Settings().panels) do
                if panel.name == candidate then return true end
            end
            return false
        end
        while exists(name) do
            number = number + 1
            name = T("addPanelName") .. " " .. tostring(number)
        end
        local panel = A.AddPanel(name)
        if panel then
            selectedPanel = panel
            RebuildList()
            RebuildDetails()
        end
    end, "modal", "Button", 30):SetName("AlertsAddPanel")

    local showPanel = UI.New("Panel", modal, "AlertsShowControl", 16, 498, 220, 32, "modal")
    local showCheckbox
    if showPanel then
        showCheckbox = UI.Checkbox(showPanel, T("showPanels"), A.Display.IsPositioning(), 0, 0, 220, function()
            local now = not A.Display.IsPositioning()
            A.Display.SetPositioning(now, modal)
            if showCheckbox then showCheckbox:SetVariant(now and 1 or 0) end
        end, "modal")
        if showCheckbox then showCheckbox:SetName("AlertsShowPanels") end
    end

    UI.OnScopeClear("modal", "AlertsPanelManager", function()
        A.Display.SetPositioning(false)
        UI.OnScopeClear("modal", "AlertsPanelManager", nil)
    end)
    OnModalClosed()
end

OpenContextMenu = function(rule, button)
    UI.ClearScope("alertContext")
    local window = UI.Window()
    if not window or not A.IsValidWidget(button) then return end
    local rowRect = button:GetRealRect()
    local winRect = window:GetRealRect()
    local place = window:GetPlacementPlain()
    local x = math.max(8, math.min(
        (rowRect.x2 - winRect.x1) / ((winRect.x2 - winRect.x1) / place.sizeX),
        place.sizeX - 140))
    local y = math.max(36, math.min(
        (rowRect.y1 - winRect.y1) / ((winRect.y2 - winRect.y1) / place.sizeY),
        place.sizeY - 180))
    local menu = UI.New("Context", window, "AlertsContext", x, y, 132, 168, "alertContext")
    if not menu then return end
    menu:SetPlacementPlain({
        alignX = WIDGET_ALIGN_LOW,
        alignY = WIDGET_ALIGN_LOW,
        posX = x,
        posY = y,
        sizeX = 132,
        sizeY = 168,
    })
    menu:SetPriority(100)
    for _, rect in ipairs({ { 0, 0, 132, 1 }, { 0, 167, 132, 1 }, { 0, 0, 1, 168 }, { 131, 0, 1, 168 } }) do
        local divider = UI.Divider(menu, rect[1], rect[2], rect[3], rect[4], "alertContext")
        if divider then
            divider:SetBackgroundColor({ a = 1, r = 0.93, g = 0.8, b = 0.34 })
        end
    end
    local items = {
        { T("test"), function()
            UI.ClearScope("alertContext")
            A.Display.Test(rule)
        end },
        { T("duplicate"), function()
            local copy = A.Duplicate(rule)
            UI.ClearScope("alertContext")
            if copy then
                selectedRule = copy
                UI.RenderBody()
            end
        end },
        { T("delete"), function()
            if A.Delete(rule) then
                if selectedRule == rule then selectedRule = nil end
                UI.ClearScope("alertContext")
                UI.RenderBody()
            end
        end },
        { T("cancel"), function()
            UI.ClearScope("alertContext")
        end },
    }
    for index, item in ipairs(items) do
        UI.Button(menu, item[1], 8, 8 + (index - 1) * 40, 116, item[2], "alertContext", "BlackGoldButton", 30)
    end
end

function UI.RenderBody()
    if not UI.windowVisible then return end
    local window = UI.Window()
    if not window then return end
    local settings = A.Settings()
    if not settings then return end
    if selectedRule and not A.Contains(selectedRule) then
        selectedRule = nil
    end
    local resetDetail = selectedRule ~= lastRenderedRule
    lastRenderedRule = selectedRule
    UI.ClearScope("body")
    UI.ClearScope("alertContext")
    UI.savedScroll["body"] = UI.savedScroll["body"] or {}
    if resetDetail then
        UI.savedScroll["body"]["AlertsDetail"] = 0
    end

    local body = UI.New("Panel", window, "AlertsBody", 12, 44, UI.BodyWidth(), UI.BodyHeight(), "body")
    if not body then return end
    local listScroll = UI.Scroll(body, "AlertsList", 0, 0, 250, UI.BodyHeight() - 40, "body", "AlertsList")
    if not listScroll then return end

    local viewRow, viewWidth = UI.Row(listScroll, 38, "body")
    if viewRow then
        UI.Button(viewRow, T("viewPanels"), 4, 0, math.min(198, viewWidth - 8), function()
            OpenPanelManager()
        end, "body", "Button", 30):SetName("AlertsViewPanels")
    end
    UI.Section(listScroll, T("notifications"), "body")

    for _, rule in ipairs(settings.rules) do
        local row, width = UI.Row(listScroll, 34, "body")
        if row then
            local checkbox = UI.New("Checkbox", row, "AlertsEnabled_" .. rule.id, 4, 7, 18, 18, "body")
            if checkbox then
                checkbox:SetVariant(rule.enabled and 1 or 0)
                UI.Bind(checkbox, function()
                    A.Update(rule, "enabled", not rule.enabled)
                    UI.RenderBody()
                end)
            end
            local hit = UI.Button(row, rule.name, 30, 0, width - 34, function()
                if selectedRule ~= rule then
                    A.Display.ClosePreview()
                end
                selectedRule = rule
                UI.RenderBody()
            end, "body", "DoubleClickRow", 30)
            if hit then
                hit:SetName("AlertsName_" .. rule.id)
                hit:SetVariant(selectedRule == rule and 1 or 0)
                UI.BindDouble(hit, function()
                    OpenRenameModal(rule)
                end)
                UI.BindRight(hit, function()
                    OpenContextMenu(rule, hit)
                end)
            end
        end
    end
    UI.FinishScroll(listScroll)

    UI.Button(body, T("add"), 4, UI.BodyHeight() - 34, 232, function()
        OpenAddAlertModal()
    end, "body", "Button", 30):SetName("AlertsAdd")

    local details = UI.Scroll(body, "AlertsDetail", 264, 0, UI.BodyWidth() - 264, UI.BodyHeight(), "body", "AlertsDetail")
    if details then
        if not selectedRule then
            local row, width = UI.Row(details, 48, "body")
            if row then
                UI.Label(row, T("choose"), 4, 0, width - 8, 46, "body")
            end
        else
            local function BuildDetails(detailsScroll, rule)
                local currentRows = nil

                local function CreateRow(height)
                    local panel, width = UI.Row(detailsScroll, height, "body")
                    if currentRows and panel then
                        currentRows[#currentRows + 1] = panel
                    end
                    return panel, width
                end

                local function AddDividerRow()
                    local row, width = UI.Row(detailsScroll, 14, "body")
                    if row then UI.Divider(row, 4, 6, width - 4, 2, "body") end
                end

                local function AddStaticSection(title)
                    AddDividerRow()
                    UI.Section(detailsScroll, title, "body")
                end

                local ruleCollapsed = collapsed[rule.id]
                if not ruleCollapsed then
                    ruleCollapsed = {}
                    collapsed[rule.id] = ruleCollapsed
                end
                local function IsCollapsed(key)
                    return ruleCollapsed[key] == true
                end
                local function AddAccordion(key, title)
                    local expanded = not IsCollapsed(key)
                    local row, width = UI.Row(detailsScroll, 36, "body")
                    if row then
                        local button = UI.Button(row, (expanded and "- " or "+ ") .. title, 4, 0, width - 8, function()
                            ruleCollapsed[key] = not IsCollapsed(key)
                            UI.RenderBody()
                        end, "body", "Accordion", 30)
                        if button then
                            button:SetName("AlertsSection_" .. key)
                            button:SetVariant(expanded and 1 or 0)
                        end
                    end
                    return expanded
                end

                local function AddCheckboxRow(field, labelOverride)
                    local row, width = CreateRow(32)
                    if not row then return nil end
                    local checkbox = UI.Checkbox(row, labelOverride or T(field), rule[field], 4, 0, width - 8, function()
                        UpdateRuleField(rule, field, not rule[field], true)
                    end, "body")
                    if checkbox then checkbox:SetName("AlertsOption_" .. field) end
                    return checkbox
                end

                local function AddTextRow(field, labelText)
                    local row, width = CreateRow(36)
                    if not row then return nil end
                    local labelWidth = A.Language == "ru" and 184 or 146
                    UI.Label(row, labelText, 4, 0, labelWidth - 8, 32, "body")
                    local input
                    input = UI.Input(row, rule[field], labelWidth, 0, width - labelWidth - 4, "body", function()
                        local value = UI.Read(input)
                        if rule[field] ~= value then
                            UpdateRuleField(rule, field, value, false)
                        end
                    end)
                    if input then input:SetName("AlertsField_" .. field) end
                    return input
                end

                local function AddNumberRow(field, labelOverride, disabled)
                    local row, width = CreateRow(34)
                    if not row then return nil end
                    local range = A.Numbers[field]
                    local labelWidth = math.min(field == "soundVolume" and 142 or 198, width - 80)
                    UI.Label(row, labelOverride or T(field), 4, 0, labelWidth - 8, 30, "body")
                    local input = UI.IntegerInput(row, rule[field], labelWidth, 0, 72, range[1], range[2], "body", function(value)
                        return UpdateRuleField(rule, field, value, false)
                    end)
                    if input then input:SetName("AlertsField_" .. field) end
                    if disabled then
                        UI.SetEnabledTree(row, false)
                    end
                    return input
                end

                local function AddCheckNumberRow(checkField, numberField, labelOverride)
                    local row, width = CreateRow(34)
                    if not row then return end
                    local range = A.Numbers[numberField]
                    local labelWidth = math.min(
                        numberField == "seconds" and 280 or (A.Language == "ru" and 218 or 176),
                        width - 80)
                    local checkbox = UI.Checkbox(row, labelOverride or T(checkField), rule[checkField], 4, 0, labelWidth - 8, function()
                        UpdateRuleField(rule, checkField, not rule[checkField], true)
                    end, "body")
                    if checkbox then checkbox:SetName("AlertsOption_" .. checkField) end
                    local input = UI.IntegerInput(row, rule[numberField], labelWidth, 0, 72, range[1], range[2], "body", function(value)
                        if not rule.enabled or not rule[checkField] then return false end
                        return UpdateRuleField(rule, numberField, value, false)
                    end)
                    if input then
                        input:SetName("AlertsField_" .. numberField)
                        local enabled = rule[checkField] == true
                        pcall(function() input:Enable(enabled) end)
                        pcall(function() input:SetFade(enabled and 1 or 0.4) end)
                    end
                    if checkField == "remainingEnabled" and rule.persistent then
                        UI.SetEnabledTree(row, false)
                    end
                end

                local function AddCycleRow(field, choices, labelOverride)
                    local row, width = CreateRow(36)
                    if not row then return end
                    local boxWidth = 196
                    local boxX = width - boxWidth - 4
                    UI.Label(row, labelOverride or T(field), 4, 0, boxX - 8, 30, "body")
                    local currentIndex = 1
                    for index, choice in ipairs(choices) do
                        if choice[1] == rule[field] then currentIndex = index; break end
                    end
                    UI.New("Inset", row, nil, boxX, 0, boxWidth, 30, "body")
                    UI.Label(row, choices[currentIndex][2], boxX + 32, 0, boxWidth - 64, 30, "body", "CenterText")
                    local left = UI.Button(row, "<", boxX, 0, 32, function()
                        local index = ((currentIndex - 2) % #choices) + 1
                        UpdateRuleField(rule, field, choices[index][1], true)
                    end, "body", "Button", 30)
                    if left then left:SetName("AlertsCycle_" .. field .. "_-1") end
                    local right = UI.Button(row, ">", boxX + boxWidth - 32, 0, 32, function()
                        local index = (currentIndex % #choices) + 1
                        UpdateRuleField(rule, field, choices[index][1], true)
                    end, "body", "Button", 30)
                    if right then right:SetName("AlertsCycle_" .. field .. "_1") end
                end

                local function AddHintRow(text, optional)
                    local row, width = UI.Row(detailsScroll, optional and 28 or 48, "body")
                    if not row then return end
                    local label = UI.Label(row, "", 4, 0, width - 8, optional and 28 or 46, "body")
                    if label then
                        if optional then
                            label:SetFormat(A.Wide("<html color=\"0xffff9140\"><r name=\"value\"/></html>"))
                        end
                        UI.Text(label, text)
                    end
                end

                local function AddNameListSection(fieldName, titleText)
                    local headerRow, headerWidth = CreateRow(40)
                    if headerRow then
                        UI.Label(headerRow, titleText, 4, 0, headerWidth - 8, 34, "body", "Section")
                    end
                    local buttonRow, buttonWidth = CreateRow(38)
                    if buttonRow then
                        local button = UI.Button(buttonRow, T("addRemove"), 4, 0, 180, function()
                            OpenNamePicker(rule, fieldName, titleText)
                        end, "body", "BlackGoldButton", 30)
                        if button then button:SetName("Alerts" .. fieldName .. "AddRemove") end
                    end
                    for index, name in ipairs(rule[fieldName] or {}) do
                        local row, width = CreateRow(32)
                        if row then
                            local texture = A.Icons.Get(name)
                            local textX = 4
                            if texture then
                                local icon = UI.New("Icon", row, nil, 4, 3, 26, 26, "body")
                                if icon then icon:SetBackgroundTexture(texture) end
                                textX = 38
                            end
                            UI.Label(row, name, textX, 0, width - textX - 4, 30, "body")
                        end
                    end
                end

                local settingsNow = A.Settings()
                local panelName = T("choosePanel")
                for _, panel in ipairs(settingsNow.panels) do
                    if panel.id == rule.panelId then
                        panelName = panel.name
                        break
                    end
                end

                local panelRow, panelWidth = CreateRow(36)
                if panelRow then
                    UI.Label(panelRow, T("displayPanel"), 4, 0, 90, 30, "body")
                    local panelButton = UI.Button(panelRow, panelName, 102, 0, math.min(250, panelWidth - 106), function()
                        OpenPanelPicker(rule)
                    end, "body", "Button", 30)
                    if panelButton then panelButton:SetName("AlertsPanelSelect") end
                end

                AddCycleRow("kind", {
                    { "spell", T("spell") },
                    { "buff", T("buff") },
                    { "casting", T("casting") },
                }, T("notificationType"))

                AddStaticSection(T("watch"))
                local watchList = rule.kind == "casting" and
                    { "castingAllies", "castingEnemies", "selectedOnly", "combatOnly" } or
                    { "onSelf", "onAllies", "onEnemies", "playersOnly", "mobsOnly", "selectedOnly", "combatOnly" }
                for _, field in ipairs(watchList) do
                    AddCheckboxRow(field)
                end

                if rule.kind == "buff" then
                    AddStaticSection(T("creators"))
                    for _, field in ipairs({ "creatorSelf", "creatorAllies", "creatorEnemies" }) do
                        AddCheckboxRow(field)
                    end
                end

                if rule.kind == "casting" then
                    AddTextRow("matchName", T("exactSpell"))
                else
                    if AddAccordion("alertingConditions", T("alertingConditions")) then
                        AddTextRow("matchName", T(rule.kind == "buff" and "exactBuff" or "exactSpell"))
                        if rule.kind == "buff" then
                            AddCheckboxRow("appears")
                            AddCheckboxRow("expires")
                        end
                        AddNumberRow("repeatSeconds")
                        AddHintRow(T(rule.kind == "buff" and "buffRepeatDescription" or "repeatDescription"))
                        AddStaticSection(T("conditions"))
                        AddHintRow(T("optionalConditions"), true)
                        AddCheckNumberRow("healthAbove", "healthAbovePercent")
                        AddCheckNumberRow("healthBelow", "healthPercent")
                        if rule.kind == "buff" then
                            AddCheckNumberRow("minStacksEnabled", "stacks")
                            AddCheckNumberRow("remainingEnabled", "seconds")
                            AddCheckboxRow("combine")
                            if rule.combine then
                                AddNumberRow("combineSeconds")
                                AddNameListSection("combineNames", T("combineNames"))
                            end
                        end
                        AddCheckboxRow("unlessEnabled")
                        if rule.unlessEnabled then
                            AddNameListSection("unlessNames", T("unlessNames"))
                        end
                    end
                end

                if AddAccordion("soundTitle", T("soundTitle")) then
                    AddCheckboxRow("sound")
                    currentRows = {}
                    AddNumberRow("soundVolume")
                    local soundRow, soundWidth = CreateRow(36)
                    if soundRow then
                        UI.Label(soundRow, T("soundName"), 4, 0, 98, 30, "body")
                        local soundButton = UI.Button(soundRow, A.SoundLabel(rule.soundName), 106, 0,
                            math.min(250, soundWidth - 110), function()
                                OpenSoundPicker(rule)
                            end, "body", "Button", 30)
                        if soundButton then soundButton:SetName("AlertsSoundSelect") end
                    end
                    local previewRow, previewWidth = CreateRow(36)
                    if previewRow then
                        local previewButton = UI.Button(previewRow, T("previewSound"), 4, 0,
                            math.min(220, previewWidth - 8), function()
                                A.Display.PlaySound(rule.soundName, rule.soundVolume)
                            end, "body", "Button", 30)
                        if previewButton then previewButton:SetName("AlertsPreviewSound") end
                    end
                    local soundRows = currentRows
                    currentRows = nil
                    if not rule.sound then
                        for _, widget in ipairs(soundRows) do
                            UI.SetEnabledTree(widget, false)
                        end
                    end
                end

                if AddAccordion("textTitle", T("textTitle")) then
                    AddCheckboxRow("textEnabled")
                    currentRows = {}
                    local previewRow, previewWidth = CreateRow(36)
                    if previewRow then
                        local previewButton = UI.Button(previewRow, T("livePreview"), 4, 0,
                            math.min(220, previewWidth - 8), function()
                                if A.Display.IsPreviewOpen(rule) then
                                    A.Display.ClosePreview()
                                else
                                    A.Display.OpenPreview(rule)
                                end
                            end, "body", "Button", 30)
                        if previewButton then previewButton:SetName("AlertsLivePreview") end
                    end
                    AddStaticSection(T("messages"))
                    if rule.kind == "buff" then
                        AddCheckboxRow("persistent")
                    end
                    AddNumberRow("duration", nil, rule.kind == "buff" and rule.persistent)
                    AddHintRow(T("tokens"))
                    local roles = rule.kind == "casting" and { "ally", "enemy" } or { "self", "ally", "enemy" }
                    for _, role in ipairs(roles) do
                        local labelKey = role .. (rule.kind == "casting" and "Casting" or rule.kind == "spell" and "Spell" or "Appear")
                        AddTextRow(role .. "Appear", T(labelKey))
                        if rule.kind == "buff" then
                            AddTextRow(role .. "Expire", T(role .. "Expire"))
                        end
                    end
                    AddCheckboxRow("showPlayerName", T(rule.kind == "casting" and "showUnitName" or "showPlayerName"))
                    if rule.kind == "buff" then
                        AddCheckboxRow("showCounter", T(rule.trigger == "time" and "showRemaining" or "showCounter"))
                    end
                    AddStaticSection(T("appearance"))
                    AddCheckboxRow("showIcon", T(rule.kind == "buff" and "showIcon" or "showSpellIcon"))
                    local fontChoices = {}
                    for _, font in ipairs(A.Fonts) do
                        fontChoices[#fontChoices + 1] = { font, font }
                    end
                    AddCycleRow("fontType", fontChoices)
                    local effectChoices = {}
                    for i = 0, 11 do
                        effectChoices[#effectChoices + 1] = { i, T("effect" .. i) }
                    end
                    AddCycleRow("effect", effectChoices)
                    AddCycleRow("textAlign", {
                        { 1, T("left") },
                        { 2, T("center") },
                        { 3, T("right") },
                    })
                    AddCycleRow("iconSide", {
                        { 1, T("left") },
                        { 2, T("right") },
                    })
                    AddCheckboxRow("shadow")
                    for _, field in ipairs({ "fontSize", "opacity", "iconSize", "iconGap", "outlineSize" }) do
                        AddNumberRow(field)
                    end
                    AddStaticSection(T("colors"))
                    local colorRow = CreateRow(32)
                    if colorRow then
                        AddRuleColorRow(colorRow, RowWidth(detailsScroll), T("colorText"), rule, "r", "g", "b", "AlertsColor_colorText")
                    end
                    colorRow = CreateRow(32)
                    if colorRow then
                        AddRuleColorRow(colorRow, RowWidth(detailsScroll), T("colorOutline"), rule, "outlineR", "outlineG", "outlineB", "AlertsColor_colorOutline")
                    end
                    colorRow = CreateRow(32)
                    if colorRow then
                        AddRuleColorRow(colorRow, RowWidth(detailsScroll), T("colorShadow"), rule, "shadowR", "shadowG", "shadowB", "AlertsColor_colorShadow")
                    end
                    local textRows = currentRows
                    currentRows = nil
                    if not rule.textEnabled then
                        for _, widget in ipairs(textRows) do
                            UI.SetEnabledTree(widget, false)
                        end
                    end
                end
            end

            BuildDetails(details, selectedRule)
        end
        UI.FinishScroll(details)
    end
end

A.OnUnload("AlertsSettingsUI", function()
    if UI.scopes then
        UI.ClearScope("alertContext")
        UI.ClearScope("body")
    end
end)

A.On("EVENT_AVATAR_CREATED", function()
    selectedRule = nil
    lastRenderedRule = nil
    collapsed = {}
    A.UI.ResetSavedScroll("body")
    if A.UI.windowVisible then
        A.UI.RenderBody()
    end
end)
