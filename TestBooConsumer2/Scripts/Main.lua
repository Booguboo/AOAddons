-- TestBooConsumer2: demonstration of BooAddonsCore UI components:
-- Canvas, List, Checkbox, TextBox, Scroll (overflow test in right column).

local ADDON_NAME = "TestBooConsumer2"
local TAB_ID = "second"
local INITIAL_ITEM_COUNT = 18
local OVERFLOW_COMPONENT_COUNT = 20

local state = {
    language = "ru",
    tabRoot = nil,
    layout = nil,
    title = nil,
    leftTitle = nil,
    rightTitle = nil,
    list = nil,
    itemTitle = nil,
    rightScroll = nil,
    textRow = nil,
    textLabel = nil,
    textBox = nil,
    numberRow = nil,
    numberLabel = nil,
    numberBox = nil,
    enabledRow = nil,
    enabledLabel = nil,
    enabledCheck = nil,
    sliderRow = nil,
    sliderLabel = nil,
    slider = nil,
    sliderValue = nil,
    resultRow = nil,
    result = nil,
    overflowRows = {},
    items = {},
    itemOrder = {},
    selectedId = nil,
    nextId = 0,
    lastKey = nil,
    contentX = 0,
    contentY = 0,
    contentW = 1000,
    contentH = 676,
    rightRowW = 480,
}

local function Log(message)
    pcall(common.LogInfo, ADDON_NAME, tostring(message))
end

local function LogError(message)
    pcall(common.LogError, ADDON_NAME, tostring(message))
end

local function Try(fn)
    if type(fn) ~= "function" then return nil end
    local ok, result = pcall(fn)
    if ok then return result end
    return nil
end

local function IsValid(widget)
    if not widget then return false end
    return Try(function()
        return widget:IsValid()
    end) == true
end

local function SetLabel(widget, text)
    if not IsValid(widget) then return end
    pcall(function()
        widget:SetVal("value", BooAddonsCore.Wide(text))
    end)
end

local function PlaceWidget(widget, x, y, w, h)
    if not IsValid(widget) then return end
    pcall(function()
        widget:SetPlacementPlain({
            alignX = WIDGET_ALIGN_LOW,
            alignY = WIDGET_ALIGN_LOW,
            posX = x,
            posY = y,
            sizeX = w,
            sizeY = h,
        })
    end)
end

local function IsRu()
    return state.language == "ru"
end

local function DefaultItemText(id)
    if IsRu() then
        return "Элемент " .. tostring(id)
    end
    return "Item " .. tostring(id)
end

local function ItemRowText(item)
    if item.text ~= nil and item.text ~= "" then
        return item.text
    end
    return "#" .. tostring(item.id)
end

local function GetSelectedItem()
    if state.selectedId == nil then return nil end
    return state.items[state.selectedId]
end

local function UpdateResult()
    local item = GetSelectedItem()
    if not item then
        SetLabel(state.result, IsRu() and "Элемент не выбран." or "No item selected.")
        return
    end
    local text = item.text or ""
    local numberRaw = tostring(item.number or "")
    local number = tonumber(numberRaw)
    local status
    if numberRaw == "" then
        status = IsRu() and "пусто" or "empty"
    elseif number == nil then
        status = IsRu() and "не является числом" or "not a number"
    else
        status = string.format("%g", number) .. (IsRu() and " — число OK" or " — number OK")
    end
    local enabled = item.enabled ~= false
    local enabledText
    if IsRu() then
        enabledText = enabled and "да" or "нет"
    else
        enabledText = enabled and "yes" or "no"
    end
    local message
    if IsRu() then
        message = "Текст: \"" .. text .. "\"\nЧисло: \"" .. numberRaw .. "\" — " .. status
            .. "\nВключён: " .. enabledText
    else
        message = "Text: \"" .. text .. "\"\nNumber: \"" .. numberRaw .. "\" — " .. status
            .. "\nEnabled: " .. enabledText
    end
    SetLabel(state.result, message)
end

local function UpdateSelectedTitle()
    local item = GetSelectedItem()
    if not item then
        SetLabel(state.itemTitle, IsRu() and "Элемент не выбран" or "No item selected")
        return
    end
    if IsRu() then
        SetLabel(state.itemTitle, "Выбран элемент #" .. tostring(item.id))
    else
        SetLabel(state.itemTitle, "Selected item #" .. tostring(item.id))
    end
end

local function UpdateTabText()
    SetLabel(state.title, IsRu() and "Второй потребитель" or "Second consumer")
    SetLabel(state.rightTitle, IsRu() and "Настройки элемента" or "Item settings")
    SetLabel(state.textLabel, IsRu() and "Текст:" or "Text:")
    SetLabel(state.numberLabel, IsRu() and "Число:" or "Number:")
    SetLabel(state.enabledLabel, IsRu() and "Включён" or "Enabled")
    SetLabel(state.sliderLabel, IsRu() and "Шкала:" or "Scale:")
    if state.list then
        state.list:SetLanguage(state.language)
    end
    UpdateSelectedTitle()
    UpdateResult()
end

local function OnListSelect(id)
    state.selectedId = id
    local item = GetSelectedItem()
    if item then
        if state.textBox then state.textBox:SetText(item.text or "") end
        if state.numberBox then state.numberBox:SetText(tostring(item.number or "")) end
        if state.enabledCheck then
            state.enabledCheck:SetChecked(item.enabled ~= false, true)
        end
    else
        if state.textBox then state.textBox:SetText("") end
        if state.numberBox then state.numberBox:SetText("") end
        if state.enabledCheck then state.enabledCheck:SetChecked(false, true) end
    end
    UpdateSelectedTitle()
    UpdateResult()
    Log("item selected: " .. tostring(id))
end

local function OnListAdd(name)
    state.nextId = state.nextId + 1
    local id = state.nextId
    local text = name
    if text == nil or text == "" then
        text = DefaultItemText(id)
    end
    local item = {
        id = id,
        text = text,
        number = tostring(id * 10),
        enabled = true,
    }
    state.items[id] = item
    state.itemOrder[#state.itemOrder + 1] = item
    if state.list then
        state.list:AddItem(id, ItemRowText(item))
        state.list:ScrollToEnd()
        state.list:Select(id)
    end
    Log("item added: #" .. tostring(id) .. " text=" .. tostring(item.text))
end

local function OnListDelete(id)
    state.items[id] = nil
    local newOrder = {}
    for _, entry in ipairs(state.itemOrder) do
        if entry.id ~= id then
            newOrder[#newOrder + 1] = entry
        end
    end
    state.itemOrder = newOrder
    Log("item deleted: #" .. tostring(id))
end

local function OnTextChanged(_, text)
    local item = GetSelectedItem()
    if not item then return end
    item.text = text
    if state.list then
        state.list:SetItemText(item.id, ItemRowText(item))
    end
    UpdateResult()
    Log("item #" .. tostring(item.id) .. " text changed: " .. tostring(item.text))
end

local function OnNumberChanged(_, text)
    local item = GetSelectedItem()
    if not item then return end
    item.number = text
    UpdateResult()
    Log("item #" .. tostring(item.id) .. " number changed: " .. tostring(item.number))
end

local function OnEnabledChanged(_, checked)
    local item = GetSelectedItem()
    if not item then return end
    item.enabled = checked == true
    UpdateResult()
    Log("item #" .. tostring(item.id) .. " enabled: " .. tostring(item.enabled))
end

local function OnSliderChanged(_, pos)
    if state.sliderValue then
        SetLabel(state.sliderValue, tostring(pos))
    end
    Log("slider changed: pos=" .. tostring(pos))
end

local function PlaceRow(row, width, height)
    if not IsValid(row) then return end
    PlaceWidget(row, 0, 0, width, height)
end

local function LayoutRightRows(rowW)
    state.rightRowW = rowW
    if IsValid(state.textRow) then
        PlaceRow(state.textRow, rowW, 56)
        PlaceWidget(state.textLabel, 16, 16, 100, 24)
        if state.textBox then state.textBox:SetBounds(116, 8, math.max(120, rowW - 132), 40) end
    end
    if IsValid(state.numberRow) then
        PlaceRow(state.numberRow, rowW, 56)
        PlaceWidget(state.numberLabel, 16, 16, 100, 24)
        if state.numberBox then state.numberBox:SetBounds(116, 8, math.min(240, math.max(120, rowW - 132)), 40) end
    end
    if IsValid(state.enabledRow) then
        PlaceRow(state.enabledRow, rowW, 56)
        if state.enabledCheck then state.enabledCheck:SetBounds(12, 10, 20) end
        PlaceWidget(state.enabledLabel, 56, 16, 260, 24)
    end
    if IsValid(state.sliderRow) then
        PlaceRow(state.sliderRow, rowW, 56)
        PlaceWidget(state.sliderLabel, 16, 16, 100, 24)
        if state.slider then
            state.slider:SetBounds(116, 8, math.max(120, rowW - 196), 40)
        end
        PlaceWidget(state.sliderValue, math.max(132, rowW - 72), 16, 56, 24)
    end
    if IsValid(state.resultRow) then
        PlaceRow(state.resultRow, rowW, 100)
        PlaceWidget(state.result, 16, 12, math.max(120, rowW - 32), 80)
    end
    for _, entry in ipairs(state.overflowRows) do
        PlaceRow(entry.row, rowW, 56)
        PlaceWidget(entry.label, 12, 16, 92, 24)
        if entry.checkbox then entry.checkbox:SetBounds(108, 10, 20) end
        if entry.textBox then
            entry.textBox:SetBounds(152, 8, math.max(120, rowW - 168), 40)
        end
    end
    if IsValid(state.rightScroll) then
        pcall(function() state.rightScroll:ForceReposition() end)
        if BooAddonsCore.UpdateScrollBarVisibility then
            BooAddonsCore.UpdateScrollBarVisibility(state.rightScroll)
        end
    end
end

local LayoutWidgets

local function ApplyLayout()
    local root = state.tabRoot
    if not IsValid(root) then return end
    local layout = state.layout
    if layout then
        local key = tostring(layout.w) .. "|" .. tostring(layout.h)
            .. "|" .. tostring(layout.contentX) .. "|" .. tostring(layout.contentY)
            .. "|" .. tostring(layout.contentW) .. "|" .. tostring(layout.contentH)
        if key ~= state.lastKey then
            state.lastKey = key
            LayoutWidgets(layout)
        end
    end
    if not layout or layout.visible ~= true or layout.activeId ~= TAB_ID then
        pcall(function() root:Show(false) end)
        return
    end
    BooAddonsCore.PlaceOverlay(root, layout)
    pcall(function() root:Show(true) end)
end

local function ScheduleLayoutLog()
    local token = {}
    state.layoutLogToken = token
    common.DelayedCall(180, function()
        if state.layoutLogToken ~= token then return end
        state.layoutLogToken = nil
        local l = state.layout
        local place = IsValid(state.tabRoot) and Try(function()
            return state.tabRoot:GetPlacementPlain()
        end) or nil
        Log(string.format(
            "layout applied: in=(%.0f,%.0f %.0fx%.0f) root=(%.0f,%.0f %.0fx%.0f) rightScrollW=%.0f",
            l and tonumber(l.x) or -1, l and tonumber(l.y) or -1,
            l and tonumber(l.w) or -1, l and tonumber(l.h) or -1,
            tonumber(place and place.posX) or -1, tonumber(place and place.posY) or -1,
            tonumber(place and place.sizeX) or -1, tonumber(place and place.sizeY) or -1,
            tonumber(state.rightRowW) or -1
        ))
    end)
end

LayoutWidgets = function(layout)
    local ww = tonumber(layout and layout.w) or 1000
    local wh = tonumber(layout and layout.h) or 676
    local cx = tonumber(layout and layout.contentX) or 0
    local cy = tonumber(layout and layout.contentY) or 0
    local cw = tonumber(layout and layout.contentW) or ww
    local ch = tonumber(layout and layout.contentH) or wh
    state.contentX, state.contentY, state.contentW, state.contentH = cx, cy, cw, ch

    local margin = 16
    local leftX = cx + margin
    local leftW = 300
    local rightX = leftX + leftW + 20
    local rightW = math.max(240, cx + cw - margin - rightX)
    local top = cy + margin
    local bottom = cy + ch - margin
    -- Root's visible card starts 8px inside its bounds, so top+22 aligns the
    -- List header with the right column title at top+30.
    local listY = top + 22
    local listH = math.max(180, bottom - listY)

    PlaceWidget(state.title, leftX, top + 2, math.max(200, cw - margin * 2), 26)
    if state.list then
        state.list:SetBounds(leftX, listY, leftW, listH)
    end

    PlaceWidget(state.rightTitle, rightX, top + 30, rightW, 24)
    PlaceWidget(state.itemTitle, rightX, top + 58, rightW, 28)
    local scrollY = top + 90
    local scrollH = math.max(120, bottom - scrollY)
    PlaceWidget(state.rightScroll, rightX, scrollY, rightW, scrollH)
    local rowW = math.max(220, rightW - 48)
    if rowW ~= state.rightRowW then
        LayoutRightRows(rowW)
    end
end

local function CreateRow(name, width, height)
    local row = BooAddonsCore.CreateWidget(
        "BooCoreWidgets", "TabHost", state.rightScroll, name, 0, 0, width, height
    )
    if not row then return nil end
    pcall(function() state.rightScroll:PushBack(row) end)
    return row
end

local function BuildRightColumn()
    local rowW = math.max(220, state.rightRowW)

    state.textRow = CreateRow("TestBoo2TextRow", rowW, 56)
    state.textLabel = BooAddonsCore.CreateWidget(
        "BooCoreWidgets", "Text", state.textRow, "TestBoo2TextLabel", 16, 16, 100, 24
    )
    state.textBox = BooAddonsCore.CreateTextBox(state.textRow, {
        name = "TestBoo2TextBox",
        x = 116, y = 8, w = math.max(120, rowW - 132), h = 40,
        onChanged = OnTextChanged,
    })

    state.numberRow = CreateRow("TestBoo2NumberRow", rowW, 56)
    state.numberLabel = BooAddonsCore.CreateWidget(
        "BooCoreWidgets", "Text", state.numberRow, "TestBoo2NumberLabel", 16, 16, 100, 24
    )
    state.numberBox = BooAddonsCore.CreateTextBox(state.numberRow, {
        name = "TestBoo2NumberBox",
        x = 116, y = 8, w = math.min(240, math.max(120, rowW - 132)), h = 40,
        onChanged = OnNumberChanged,
    })

    state.enabledRow = CreateRow("TestBoo2EnabledRow", rowW, 56)
    state.enabledCheck = BooAddonsCore.CreateCheckbox(state.enabledRow, {
        name = "TestBoo2EnabledCheck",
        x = 12, y = 10, checked = true,
        onChange = OnEnabledChanged,
    })
    state.enabledLabel = BooAddonsCore.CreateWidget(
        "BooCoreWidgets", "Text", state.enabledRow, "TestBoo2EnabledLabel", 56, 16, 260, 24
    )

    state.sliderRow = CreateRow("TestBoo2SliderRow", rowW, 56)
    state.sliderLabel = BooAddonsCore.CreateWidget(
        "BooCoreWidgets", "Text", state.sliderRow, "TestBoo2SliderLabel", 16, 16, 100, 24
    )
    state.slider = BooAddonsCore.CreateSlider(state.sliderRow, {
        name = "TestBoo2Slider",
        x = 116, y = 8, w = math.max(120, rowW - 196), h = 40,
        stepsCount = 10,
        pos = 5,
        onChange = OnSliderChanged,
    })
    state.sliderValue = BooAddonsCore.CreateWidget(
        "BooCoreWidgets", "Text", state.sliderRow, "TestBoo2SliderValue",
        math.max(132, rowW - 72), 16, 56, 24
    )
    SetLabel(state.sliderValue, "5")

    state.resultRow = CreateRow("TestBoo2ResultRow", rowW, 100)
    state.result = BooAddonsCore.CreateWidget(
        "BooCoreWidgets", "Text", state.resultRow, "TestBoo2Result", 16, 12, math.max(120, rowW - 32), 80
    )

    state.overflowRows = {}
    for index = 1, OVERFLOW_COMPONENT_COUNT do
        local row = CreateRow("TestBoo2OverflowRow" .. tostring(index), rowW, 56)
        local label = BooAddonsCore.CreateWidget(
            "BooCoreWidgets", "Text", row,
            "TestBoo2OverflowLabel" .. tostring(index), 12, 16, 92, 24
        )
        SetLabel(label, (IsRu() and "Тест " or "Test ") .. tostring(index))
        local checkbox = BooAddonsCore.CreateCheckbox(row, {
            name = "TestBoo2OverflowCheck" .. tostring(index),
            x = 108, y = 10, checked = (index % 2 == 0),
            onChange = function(cb, checked)
                Log("overflow checkbox #" .. tostring(index) .. " = " .. tostring(checked))
            end,
        })
        local textBox = BooAddonsCore.CreateTextBox(row, {
            name = "TestBoo2OverflowInput" .. tostring(index),
            x = 152, y = 8, w = math.max(120, rowW - 168), h = 40,
            text = (IsRu() and "Значение " or "Value ") .. tostring(index),
            onChanged = function(_, text)
                Log("overflow input #" .. tostring(index) .. " changed: " .. tostring(text))
            end,
        })
        state.overflowRows[#state.overflowRows + 1] = {
            row = row,
            label = label,
            checkbox = checkbox,
            textBox = textBox,
        }
    end
    LayoutRightRows(rowW)
end

local function InitItems()
    if #state.itemOrder > 0 or not state.list then return end
    for index = 1, INITIAL_ITEM_COUNT do
        state.nextId = index
        local item = {
            id = index,
            text = DefaultItemText(index),
            number = tostring(index * 10),
            enabled = true,
        }
        state.items[index] = item
        state.itemOrder[#state.itemOrder + 1] = item
        state.list:AddItem(index, ItemRowText(item))
    end
    state.list:ScrollToTop()
    state.list:Select(state.itemOrder[1].id)
    Log("initial items created: " .. tostring(#state.itemOrder))
end

local function LogStatus()
    Log("status: canvas=" .. tostring(IsValid(state.tabRoot))
        .. " list=" .. tostring(state.list ~= nil)
        .. " textBox=" .. tostring(state.textBox ~= nil)
        .. " checkbox=" .. tostring(state.enabledCheck ~= nil)
        .. " rightScroll=" .. tostring(IsValid(state.rightScroll))
        .. " overflowRows=" .. tostring(#state.overflowRows)
        .. " items=" .. tostring(#state.itemOrder))
end

local function AttachTab(params)
    if type(params) == "table" and type(params.language) == "string" then
        state.language = params.language
    end
    if IsValid(state.tabRoot) and state.list and state.textBox and state.numberBox then
        UpdateTabText()
        ApplyLayout()
        return
    end

    state.tabRoot = BooAddonsCore.CreateCanvas(nil, "TestBoo2Canvas", 0, 0, 1000, 676)
    if not state.tabRoot then
        LogError("canvas creation failed")
        return
    end
    pcall(function() state.tabRoot:Show(false) end)

    state.title = BooAddonsCore.CreateWidget(
        "BooCoreWidgets", "Text", state.tabRoot, "TestBoo2Title", 8, 8, 900, 26
    )
    state.rightTitle = BooAddonsCore.CreateWidget(
        "BooCoreWidgets", "Text", state.tabRoot, "TestBoo2RightTitle", 328, 38, 600, 24
    )
    state.itemTitle = BooAddonsCore.CreateWidget(
        "BooCoreWidgets", "Text", state.tabRoot, "TestBoo2ItemTitle", 328, 66, 600, 28
    )
    state.rightScroll = BooAddonsCore.CreateWidget(
        "BooCoreWidgets", "Scroll", state.tabRoot, "TestBoo2RightScroll", 328, 98, 600, 500
    )

    state.list = BooAddonsCore.CreateList(state.tabRoot, {
        name = "TestBoo2List",
        titleRu = "Элементы",
        titleEn = "Items",
        language = state.language,
        onAdd = OnListAdd,
        onDelete = OnListDelete,
        onSelect = OnListSelect,
        getDefaultName = function()
            return DefaultItemText(state.nextId + 1)
        end,
    })
    if not state.list then
        LogError("list creation failed")
        return
    end

    BuildRightColumn()
    InitItems()
    UpdateTabText()
    LayoutWidgets(state.layout)
    ApplyLayout()
    LogStatus()
    Log("tab attached using core UI components")
end

local function RegisterTab()
    BooAddonsCore.RegisterTab({
        id = TAB_ID,
        owner = common.GetAddonSysName(),
        titleRu = "Второй",
        titleEn = "Second",
        order = 20,
    })
    Log("tab registration sent: " .. TAB_ID)
end

local function OnCoreReady()
    Log("core ready event received, re-registering tab")
    RegisterTab()
end

local function OnTabReady(params)
    if type(params) ~= "table" then return end
    if params.id ~= TAB_ID then return end
    AttachTab(params)
end

local function OnLanguageChanged(params)
    if type(params) ~= "table" or type(params.language) ~= "string" then return end
    state.language = params.language
    for index, entry in ipairs(state.overflowRows) do
        SetLabel(entry.label, (IsRu() and "Тест " or "Test ") .. tostring(index))
    end
    UpdateTabText()
    Log("language changed: " .. state.language)
end

local function OnLayout(params)
    if type(params) ~= "table" then return end
    state.layout = {
        visible = params.visible == true,
        activeId = type(params.activeId) == "string" and params.activeId or "",
        x = tonumber(params.x) or 0,
        y = tonumber(params.y) or 0,
        w = tonumber(params.w) or 0,
        h = tonumber(params.h) or 0,
        contentX = tonumber(params.contentX) or 0,
        contentY = tonumber(params.contentY) or 0,
        contentW = tonumber(params.contentW) or 976,
        contentH = tonumber(params.contentH) or 656,
    }
    ApplyLayout()
    ScheduleLayoutLog()
end

local function Init()
    if not BooAddonsCore then
        LogError("shared library is not available")
        return
    end
    Log("init: version=" .. tostring(BooAddonsCore.GetVersion()))

    pcall(common.RegisterEventHandler, OnCoreReady, BooAddonsCore.EVENTS.CORE_READY)
    pcall(common.RegisterEventHandler, OnTabReady, BooAddonsCore.EVENTS.TAB_READY)
    pcall(common.RegisterEventHandler, OnLanguageChanged, BooAddonsCore.EVENTS.LANGUAGE_CHANGED)
    pcall(common.RegisterEventHandler, OnLayout, BooAddonsCore.EVENTS.LAYOUT)

    RegisterTab()
    Log("init: done")
end

Init()
