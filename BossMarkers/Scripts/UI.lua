-- BossMarkers: BooAddonsCore tab UI (elements list + selected element details).

local Core = BooAddonsCore
local UI = {}

local TAB_ID = "bossmarkers"

local state = {
    language = "ru",
    actions = {},
    root = nil,
    leftPanel = nil,
    rightPanel = nil,
    elementsList = nil,
    detailsTitle = nil,
    detailsZone = nil,
    markersList = nil,
    emptyHint = nil,
    placeholder = nil,
    closeButton = nil,
    loadButton = nil,
    clearButton = nil,
    shareButton = nil,
    settingsButton = nil,
    settings = {},
    settingsOpen = false,
    buttons = {},
    selectedId = nil,
    elementsById = {},
    markerRowTexts = {},
    layout = nil,
    visible = false,
    lastVisible = false,
    panelW = 600,
    panelH = 500,
}

local MARKER_IDS = BMStorage.MARKER_IDS
local COLOR_LABELS = {
    ru = {
        r = "красный",
        b = "синий",
        g = "зелёный",
        p = "фиолетовый",
        y = "жёлтый",
        o = "оранжевый",
    },
    en = {
        r = "red",
        b = "blue",
        g = "green",
        p = "purple",
        y = "yellow",
        o = "orange",
    },
}

local function Try(fn)
    if type(fn) ~= "function" then return nil end
    local ok, result = pcall(fn)
    if ok then return result end
    return nil
end

local function IsValid(widget)
    return widget ~= nil and Try(function()
        return widget:IsValid()
    end) == true
end

local function SetRect(widget, x, y, w, h)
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

local function SetWidgetText(widget, text)
    if not IsValid(widget) then return end
    pcall(function()
        widget:SetVal("value", Core.Wide(text or ""))
    end)
end

local function ShowWidget(widget, visible)
    if not IsValid(widget) then return end
    pcall(function()
        widget:Show(visible == true)
    end)
end

local function GetStrings()
    if state.language == "ru" then
        return {
            zonePrefix = "Зона: ",
            noMarkers = "В маркерах элемента пока ничего нет",
            placeholder = "Черновик текущей зоны. Выберите элемент слева или создайте новый из текущих маркеров.",
            load = "Загрузить",
            clear = "Очистить",
            share = "Поделиться",
            add = "Создать",
            markerWord = "Метка",
            settingsTitle = "Настройки",
            settingsReceivePrivate = "Получать коды маркеров из личных сообщений",
            settingsReceiveParty = "Получать коды маркеров из чата отряда и рейда",
            close = "Закрыть",
        }
    end
    return {
        zonePrefix = "Zone: ",
        noMarkers = "This element has no markers yet",
        placeholder = "Current zone draft. Select an element on the left or create a new one from current markers.",
        load = "Load",
        clear = "Clear",
        share = "Share",
        add = "Create",
        markerWord = "Marker",
        settingsTitle = "Settings",
        settingsReceivePrivate = "Receive marker codes from private messages",
        settingsReceiveParty = "Receive marker codes from party and raid chat",
        close = "Close",
    }
end

local function MarkerLabel(markerId)
    local color = COLOR_LABELS[state.language] and COLOR_LABELS[state.language][markerId]
        or COLOR_LABELS.ru[markerId]
    if color then
        return tostring(markerId) .. " — " .. color
    end
    return tostring(markerId)
end

local function ClearListItems(list)
    if not list then return end
    local order = {}
    for index, id in ipairs(list.order or {}) do
        order[index] = id
    end
    for _, id in ipairs(order) do
        list:RemoveItem(id)
    end
    list.selectedId = nil
    if list == state.markersList then
        state.markerRowTexts = {}
    end
end

local function OnButtonClick(params)
    if type(params) ~= "table" or params.active == false then return end
    local widget = params.widget
    if not IsValid(widget) then return end
    local id = Try(function() return widget:GetId() end)
    local callback = id and state.buttons[id]
    if callback then
        pcall(callback)
    end
end

local RenderDetails

local function AttachMarkerPreview(row, markerId, label)
    if not IsValid(row) then return end
    local preview = BMMarkers.CreatePreview(markerId, row, 6, 0, 26, 32)
    if not preview then return end
    SetWidgetText(row, "")
    local text = Core.CreateWidget(
        "BooCoreWidgets", "Text", row,
        "BMMarkerText_" .. Core.SafeId(markerId), 38, 0, 200, 32
    )
    if text then
        SetWidgetText(text, label)
        state.markerRowTexts[markerId] = text
    end
end

local function GetSuggestedName()
    local zoneKey, zoneDisplay = nil, nil
    if avatar.IsExist() then
        zoneKey, zoneDisplay = BMZone.GetCurrent()
    end
    local base = nil
    if zoneKey and zoneDisplay then
        if state.language == "ru" then
            base = "Маркеры: " .. zoneDisplay
        else
            base = "Markers: " .. zoneDisplay
        end
    else
        base = state.language == "ru" and "Маркеры" or "Markers"
    end
    return BMStorage.UniqueName(base)
end

local function OnCreateSubmitted(name)
    local action = state.actions.onCreate
    if type(action) == "function" then
        pcall(action, name)
    end
end

local function OnSelectElement(id)
    state.selectedId = id
    RenderDetails(id)
end

local function OnDeleteElement(id)
    local action = state.actions.onDelete
    if type(action) == "function" then
        pcall(action, id)
    end
    state.selectedId = nil
    UI.RefreshElements(false)
end

local function RegisterButton(widget, callback)
    if not widget then return end
    local id = Try(function() return widget:GetId() end)
    if id then
        state.buttons[id] = callback
    end
end

local function OnDraftClicked()
    local action = state.actions.onDraft
    if type(action) == "function" then
        pcall(action)
    end
    state.selectedId = nil
    if IsValid(state.elementsList) then
        state.elementsList.selectedId = nil
        state.elementsList:RefreshSelection()
    end
    RenderDetails(nil)
end

local function OnRenameSubmitted(id, name)
    local action = state.actions.onRename
    if type(action) == "function" then
        pcall(action, id, name)
    end
end

local function OnLoadClicked()
    local id = state.selectedId
    if not id then return end
    local element = BMStorage.GetElement(id)
    if not element then return end
    local action = state.actions.onLoad
    if type(action) == "function" then
        pcall(action, element.id)
    end
end

local function OnClearClicked()
    local action = state.actions.onClear
    if type(action) == "function" then
        pcall(action)
    end
end

local function OnMarkerToggled(markerId, checked)
    local id = state.selectedId
    if not id then return end
    local action = state.actions.onToggleMarker
    if type(action) == "function" then
        pcall(action, id, markerId, checked == true)
    end
end

local function OnMarkerDelete(markerId)
    local id = state.selectedId
    if not id then return end
    local action = state.actions.onDeleteMarker
    if type(action) == "function" then
        pcall(action, id, markerId)
    end
end

local function OnShareClicked()
    local id = state.selectedId
    if not id then return end
    local element = BMStorage.GetElement(id)
    if not element then return end
    local action = state.actions.onShare
    if type(action) == "function" then
        pcall(action, element)
    end
end

local function UpdateTextWidgets()
    local L = GetStrings()
    SetWidgetText(state.emptyHint, L.noMarkers)
    SetWidgetText(state.placeholder, L.placeholder)
    SetWidgetText(state.closeButton, "X")
    SetWidgetText(state.loadButton, L.load)
    SetWidgetText(state.clearButton, L.clear)
    SetWidgetText(state.shareButton, L.share)
end

-- Settings modal -------------------------------------------------------------

local CloseSettings

local function UpdateSettingsTexts()
    local s = state.settings
    local L = GetStrings()
    SetWidgetText(s.title, L.settingsTitle)
    SetWidgetText(s.privateLabel, L.settingsReceivePrivate)
    SetWidgetText(s.partyLabel, L.settingsReceiveParty)
    SetWidgetText(s.closeButton, L.close)
    if s.privateCheckbox and type(s.privateCheckbox.SetChecked) == "function" then
        s.privateCheckbox:SetChecked(BMSettings.GetReceivePrivate(), true)
    end
    if s.partyCheckbox and type(s.partyCheckbox.SetChecked) == "function" then
        s.partyCheckbox:SetChecked(BMSettings.GetReceiveParty(), true)
    end
end

local function PositionSettingsModal(width, height)
    local s = state.settings
    if not IsValid(s.backdrop) or not IsValid(s.panel) then return end
    local layout = state.layout
    local w = width or (layout and tonumber(layout.w)) or 976
    local h = height or (layout and tonumber(layout.h)) or 656
    if w <= 0 then w = 976 end
    if h <= 0 then h = 656 end
    SetRect(s.backdrop, 0, 0, w, h)
    local panelW, panelH = 520, 240
    SetRect(s.panel, math.floor((w - panelW) / 2), math.floor((h - panelH) / 2), panelW, panelH)
end

local function EnsureSettings()
    local s = state.settings
    if IsValid(s.backdrop) and IsValid(s.panel) then return true end
    if not IsValid(state.root) then return false end

    local backdrop = Core.CreateWidget(
        "BooCoreWidgets", "ModalBackdrop", state.root,
        "BMSettingsBackdrop", 0, 0, 976, 656
    )
    if not backdrop then return false end
    pcall(function() backdrop:SetPriority(9500) end)
    pcall(function() backdrop:Show(false) end)

    local panel = Core.CreateWidget(
        "BooCoreWidgets", "ModalPanel", backdrop,
        "BMSettingsPanel", 0, 0, 520, 240
    )
    if not panel then
        pcall(function() backdrop:DestroyWidget() end)
        return false
    end
    pcall(function()
        panel:SetTransparentInput(false)
        panel:SetPickChildrenOnly(true)
    end)
    s.backdrop = backdrop
    s.panel = panel
    s.title = Core.CreateWidget("BooCoreWidgets", "Text", panel, "BMSettingsTitle", 20, 14, 480, 28)
    s.privateLabel = Core.CreateWidget("BooCoreWidgets", "Text", panel, "BMSettingsReceivePrivateLabel", 64, 56, 436, 32)
    s.partyLabel = Core.CreateWidget("BooCoreWidgets", "Text", panel, "BMSettingsReceivePartyLabel", 64, 98, 436, 32)
    s.privateCheckbox = Core.CreateCheckbox(panel, {
        name = "BMSettingsReceivePrivate",
        x = 24, y = 56, size = 16,
        checked = BMSettings.GetReceivePrivate(),
        onChange = function(_, checked)
            BMSettings.SetReceivePrivate(checked == true)
        end,
    })
    s.partyCheckbox = Core.CreateCheckbox(panel, {
        name = "BMSettingsReceiveParty",
        x = 24, y = 98, size = 16,
        checked = BMSettings.GetReceiveParty(),
        onChange = function(_, checked)
            BMSettings.SetReceiveParty(checked == true)
        end,
    })
    s.closeButton = Core.CreateWidget("BooCoreWidgets", "Button", panel, "BMSettingsClose", 20, 180, 480, 34)
    if s.closeButton then
        RegisterButton(s.closeButton, function() CloseSettings() end)
    end
    UpdateSettingsTexts()
    PositionSettingsModal()
    return true
end

local function OnSettingsClicked()
    if not EnsureSettings() then return end
    UpdateSettingsTexts()
    PositionSettingsModal()
    pcall(function() state.settings.backdrop:Show(true) end)
    state.settingsOpen = true
end

CloseSettings = function()
    state.settingsOpen = false
    local s = state.settings
    if type(s) == "table" and IsValid(s.backdrop) then
        pcall(function() s.backdrop:Show(false) end)
    end
end

local function BuildUi()
    if IsValid(state.root) then return true end

    state.root = Core.CreateWidget(
        "BooCoreWidgets", "TabHost", nil,
        "BossMarkersTabRoot", 0, 0, 976, 656
    )
    if not state.root then return false end
    pcall(function() state.root:Show(false) end)

    state.leftPanel = Core.CreateCanvas(state.root, "BMElementsPanel", 8, 8, 280, 600)
    state.rightPanel = Core.CreateCanvas(state.root, "BMDetailsPanel", 300, 8, 660, 600)
    if not state.leftPanel or not state.rightPanel then
        return false
    end

    state.elementsList = Core.CreateList(state.root, {
        name = "BMElementsList",
        x = 8, y = 8, w = 280, h = 600,
        language = state.language,
        titleRu = "Элементы",
        titleEn = "Elements",
        addRu = "Создать",
        addEn = "Create",
        deleteRu = "Удалить",
        deleteEn = "Delete",
        renameRu = "Переименовать",
        renameEn = "Rename",
        cancelRu = "Отмена",
        cancelEn = "Cancel",
        modalTitleRu = "Название элемента",
        modalTitleEn = "Element name",
        onAdd = function(name) OnCreateSubmitted(name) end,
        onRename = function(id, name) OnRenameSubmitted(id, name) end,
        onSelect = function(id) OnSelectElement(id) end,
        onDelete = function(id) OnDeleteElement(id) end,
        getDefaultName = function() return GetSuggestedName() end,
    })

    state.placeholder = Core.CreateWidget(
        "BooCoreWidgets", "Text", state.rightPanel,
        "BMNoSelection", 20, 40, 600, 80
    )

    state.detailsTitle = Core.CreateWidget(
        "BooCoreWidgets", "Text", state.rightPanel,
        "BMElementTitle", 18, 14, 580, 32
    )
    state.detailsZone = Core.CreateWidget(
        "BooCoreWidgets", "Text", state.rightPanel,
        "BMElementZone", 18, 48, 580, 24
    )
    state.closeButton = Core.CreateWidget(
        "BooCoreWidgets", "Button", state.rightPanel,
        "BMCloseDetailsButton", 580, 14, 32, 30
    )
    RegisterButton(state.closeButton, OnDraftClicked)
    state.settingsButton = Core.CreateWidget(
        "BossMarkerWidgets", "SettingsButton", state.rightPanel,
        "BMSettingsButton", 620, 19, 20, 20
    )
    RegisterButton(state.settingsButton, OnSettingsClicked)
    state.markersList = Core.CreateList(state.rightPanel, {
        name = "BMMarkersList",
        x = 8, y = 82, w = 600, h = 338,
        language = state.language,
        titleRu = "Маркеры",
        titleEn = "Markers",
        addable = false,
        contextMenu = true,
        contextMenuAdd = false,
        contextMenuRename = false,
        contextMenuDelete = true,
        deleteRu = "Удалить маркер",
        deleteEn = "Delete marker",
        cancelRu = "Отмена",
        cancelEn = "Cancel",
        selectable = false,
        onSelect = nil,
        onDelete = function(markerId) OnMarkerDelete(markerId) end,
    })
    state.emptyHint = Core.CreateWidget(
        "BooCoreWidgets", "Text", state.rightPanel,
        "BMEmptyMarkersHint", 24, 150, 560, 40
    )
    state.loadButton = Core.CreateWidget(
        "BooCoreWidgets", "Button", state.rightPanel,
        "BMLoadButton", 250, 520, 180, 34
    )
    state.clearButton = Core.CreateWidget(
        "BooCoreWidgets", "Button", state.rightPanel,
        "BMClearButton", 350, 520, 180, 34
    )
    state.shareButton = Core.CreateWidget(
        "BooCoreWidgets", "Button", state.rightPanel,
        "BMShareButton", 450, 520, 180, 34
    )
    RegisterButton(state.loadButton, OnLoadClicked)
    RegisterButton(state.clearButton, OnClearClicked)
    RegisterButton(state.shareButton, OnShareClicked)

    if not state.elementsList or not state.markersList
        or not state.closeButton or not state.loadButton or not state.clearButton
        or not state.shareButton then
        Core.LogError("BossMarkers UI: failed to create required widgets")
        return false
    end

    UpdateTextWidgets()
    ShowWidget(state.placeholder, true)
    ShowWidget(state.detailsTitle, false)
    ShowWidget(state.detailsZone, false)
    ShowWidget(state.closeButton, false)
    ShowWidget(state.markersList.root, false)
    ShowWidget(state.emptyHint, false)
    ShowWidget(state.loadButton, false)
    ShowWidget(state.clearButton, false)
    ShowWidget(state.shareButton, false)
    ShowWidget(state.settingsButton, true)
    if not state.settingsButton then
        Core.LogError("BossMarkers UI: failed to create settings button")
    end
    return true
end

local function EnsureUi()
    if IsValid(state.root) then return true end
    return BuildUi()
end

local function UpdateDetailsLayout()
    local panelW = state.panelW
    local panelH = state.panelH

    SetRect(state.placeholder, 20, math.max(40, math.floor(panelH / 2) - 30), panelW - 40, 80)
    SetRect(state.detailsTitle, 18, 14, math.max(80, panelW - 106), 32)
    SetRect(state.detailsZone, 18, 48, panelW - 36, 24)
    SetRect(state.settingsButton, panelW - 78, 19, 20, 20)
    SetRect(state.closeButton, panelW - 50, 14, 32, 30)

    local listX, listY = 8, 82
    local listW = math.max(120, panelW - 16)
    local listH = math.max(90, panelH - listY - 54)
    if state.markersList then
        state.markersList:SetBounds(listX, listY, listW, listH)
        local rowW = math.max(60, listW - 16 - 28)
        local innerRowW = math.max(40, rowW - 36)
        local textW = math.max(20, innerRowW - 44)
        for _, text in pairs(state.markerRowTexts) do
            SetRect(text, 38, 0, textW, 32)
        end
    end
    SetRect(state.emptyHint, 24, listY + 68, listW - 32, 44)

    local gap = 10
    local buttonW = math.min(180, math.floor((panelW - 40 - gap * 2) / 3))
    if buttonW < 80 then buttonW = 80 end
    local totalW = buttonW * 3 + gap * 2
    local startX = math.max(12, panelW - 20 - totalW)
    local buttonY = panelH - 46
    SetRect(state.loadButton, startX, buttonY, buttonW, 34)
    SetRect(state.clearButton, startX + buttonW + gap, buttonY, buttonW, 34)
    SetRect(state.shareButton, startX + (buttonW + gap) * 2, buttonY, buttonW, 34)
end

local function ApplyLayout(layout)
    layout = layout or state.layout
    if not EnsureUi() then return end
    if not layout or layout.visible ~= true or layout.activeId ~= TAB_ID then
        if state.settingsOpen then CloseSettings() end
        ShowWidget(state.root, false)
        state.visible = false
        state.lastVisible = false
        return
    end

    Core.PlaceOverlay(state.root, layout)
    local w = math.max(480, tonumber(layout.w) or 976)
    local h = math.max(300, tonumber(layout.h) or 656)
    local leftW = math.floor(math.max(220, math.min(320, w * 0.28)))
    local panelH = math.max(240, h - 16)
    local rightX = 8 + leftW + 12
    local rightW = math.max(220, w - rightX - 8)

    SetRect(state.leftPanel, 8, 8, leftW, panelH)
    SetRect(state.rightPanel, rightX, 8, rightW, panelH)
    if state.elementsList then
        state.elementsList:SetBounds(8, 8, leftW, panelH)
    end
    state.panelW = rightW
    state.panelH = panelH
    UpdateDetailsLayout()
    if IsValid(state.settings.backdrop) then
        PositionSettingsModal(w, h)
    end

    ShowWidget(state.root, true)
    state.visible = true
    if not state.lastVisible then
        UI.RefreshElements()
    end
    state.lastVisible = true
end

RenderDetails = function(id)
    if not IsValid(state.root) then return end
    local element = id and BMStorage.GetElement(id) or nil
    if not element then
        state.selectedId = nil
        ShowWidget(state.placeholder, true)
        ShowWidget(state.detailsTitle, false)
        ShowWidget(state.detailsZone, false)
        ShowWidget(state.closeButton, false)
        if state.markersList then
            ClearListItems(state.markersList)
            ShowWidget(state.markersList.root, false)
        end
        ShowWidget(state.emptyHint, false)
        ShowWidget(state.loadButton, false)
        ShowWidget(state.clearButton, false)
        ShowWidget(state.shareButton, false)
        return
    end

    state.selectedId = element.id
    local L = GetStrings()
    ShowWidget(state.placeholder, false)
    ShowWidget(state.detailsTitle, true)
    ShowWidget(state.detailsZone, true)
    ShowWidget(state.closeButton, true)
    ShowWidget(state.markersList.root, true)
    ShowWidget(state.loadButton, true)
    ShowWidget(state.clearButton, true)
    ShowWidget(state.shareButton, true)

    SetWidgetText(state.detailsTitle, element.name)
    local zoneDisplay = element.zoneName
    if type(zoneDisplay) ~= "string" or zoneDisplay == "" or zoneDisplay == element.zoneKey then
        local resolved = BMZone.GetDisplayNameForKey(element.zoneKey)
        if type(resolved) == "string" and resolved ~= "" then
            zoneDisplay = resolved
        end
    end
    SetWidgetText(state.detailsZone, L.zonePrefix .. tostring(zoneDisplay or element.zoneKey or ""))

    ClearListItems(state.markersList)
    local count = 0
    for _, markerId in ipairs(MARKER_IDS) do
        local marker = element.markers[markerId]
        if type(marker) == "table" then
            count = count + 1
            local label = MarkerLabel(markerId)
            local row = state.markersList:AddItem(markerId, label, {
                checkable = true,
                checked = marker.enabled ~= false,
                onToggle = function(clickedId, checked)
                    OnMarkerToggled(clickedId, checked)
                end,
            })
            AttachMarkerPreview(row, markerId, label)
        end
    end
    ShowWidget(state.emptyHint, count == 0)
    UpdateDetailsLayout()
end

function UI.Init(actions)
    state.actions = type(actions) == "table" and actions or {}
    pcall(common.RegisterReactionHandler, OnButtonClick, "boo_button_click")
end

function UI.SetLanguage(language)
    if language ~= "ru" and language ~= "en" then return end
    state.language = language
    if state.elementsList then state.elementsList:SetLanguage(language) end
    if state.markersList then state.markersList:SetLanguage(language) end
    UpdateTextWidgets()
    UpdateSettingsTexts()
    if state.root then
        RenderDetails(state.selectedId)
    end
end

function UI.GetLanguage()
    return state.language
end

function UI.OnTabReady(params)
    if type(params) ~= "table" or params.id ~= TAB_ID then return end
    if type(params.language) == "string" then
        UI.SetLanguage(params.language)
    end
    if EnsureUi() then
        ApplyLayout()
    end
end

function UI.OnLayout(params)
    if type(params) ~= "table" then return end
    state.layout = {
        visible = params.visible == true,
        activeId = type(params.activeId) == "string" and params.activeId or "",
        x = tonumber(params.x) or 0,
        y = tonumber(params.y) or 0,
        w = tonumber(params.w) or 976,
        h = tonumber(params.h) or 656,
    }
    ApplyLayout(state.layout)
end

function UI.OnCoreReady(params)
    if type(params) == "table" and type(params.language) == "string" then
        UI.SetLanguage(params.language)
    end
end

function UI.RefreshElements(selectId)
    if not EnsureUi() then return end
    local target = nil
    if selectId == false then
        target = nil
    elseif type(selectId) == "string" then
        target = selectId
    else
        target = state.selectedId
    end

    local elements = BMStorage.ListElements()
    state.elementsById = {}
    ClearListItems(state.elementsList)
    for _, element in ipairs(elements) do
        state.elementsById[element.id] = element
        state.elementsList:AddItem(element.id, element.name)
    end

    if target and state.elementsById[target] then
        state.elementsList:Select(target)
    else
        state.selectedId = nil
        RenderDetails(nil)
    end
end

function UI.RefreshDetails()
    if not IsValid(state.root) then return end
    RenderDetails(state.selectedId)
end

function UI.Rebuild()
    if not EnsureUi() then return end
    ApplyLayout(state.layout)
end

function UI.ResetUi()
    local s = state.settings
    if type(s) == "table" and IsValid(s.backdrop) then
        pcall(function() s.backdrop:DestroyWidget() end)
    end
    state.root = nil
    state.leftPanel = nil
    state.rightPanel = nil
    state.elementsList = nil
    state.detailsTitle = nil
    state.detailsZone = nil
    state.markersList = nil
    state.emptyHint = nil
    state.placeholder = nil
    state.closeButton = nil
    state.loadButton = nil
    state.clearButton = nil
    state.shareButton = nil
    state.settingsButton = nil
    state.settings = {}
    state.settingsOpen = false
    state.buttons = {}
    state.visible = false
    state.lastVisible = false
    state.elementsById = {}
    state.markerRowTexts = {}
end

UI.TAB_ID = TAB_ID

Global("BMUI", UI)
