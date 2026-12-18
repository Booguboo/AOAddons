-- BossMarkersV1: standalone main window (elements list + element details + settings).

local Common = BMCommon
local Locale = BMLocale
local UIKit = BMUIKit
local UI = {}

local WINDOW_W = 860
local WINDOW_H = 560
local LEFT_X = 16
local LEFT_Y = 52
local LEFT_W = 220
local LEFT_H = WINDOW_H - LEFT_Y - 16
local RIGHT_X = 248
local RIGHT_Y = 52
local RIGHT_W = WINDOW_W - RIGHT_X - 16
local RIGHT_H = LEFT_H
local DND_CFG_NAME = "BossMarkersV1.MainWindow"

local MARKER_IDS = BMStorage.MARKER_IDS

local state = {
    initialized = false,
    actions = {},
    window = nil,
    dragHandle = nil,
    title = nil,
    langButton = nil,
    closeButton = nil,
    leftPanel = nil,
    rightPanel = nil,
    elementsScroll = nil,
    elementRows = {},
    elementOrder = {},
    elementsById = {},
    createButton = nil,
    renameButton = nil,
    deleteButton = nil,
    placeholder = nil,
    detailsTitle = nil,
    detailsZone = nil,
    settingsButton = nil,
    markersScroll = nil,
    markerRows = {},
    emptyHint = nil,
    loadButton = nil,
    clearButton = nil,
    shareButton = nil,
    settings = {},
    settingsOpen = false,
    nameModal = {},
    nameModalOpen = false,
    nameMode = nil,
    nameElementId = nil,
    selectedId = nil,
    visible = false,
    contextMenu = nil,
    contextElementId = nil,
}

local function PlayAction(name, ...)
    local action = state.actions[name]
    if type(action) == "function" then
        local ok, result = pcall(action, ...)
        if ok then return result end
    end
    return nil
end

local function GetSuggestedName()
    local zoneKey, zoneDisplay = nil, nil
    if avatar.IsExist() then
        zoneKey, zoneDisplay = BMZone.GetCurrent()
    end
    local L = Locale.Table()
    local base
    if zoneKey and zoneDisplay then
        base = string.format(L.markersZoneName, zoneDisplay)
    else
        base = L.markersDefaultName
    end
    return BMStorage.UniqueName(base)
end

-- Name modal ----------------------------------------------------------------

local function SubmitNameModal()
    local m = state.nameModal
    if not Common.IsValid(m.panel) or not m.input then return end
    local name = m.input:GetText()
    if name == "" then
        Common.SetWidgetText(m.errorText, Locale.Get("errorEmptyName"))
        return
    end
    if state.nameMode == "create" or state.nameMode == "quickSave" then
        local element
        if state.nameMode == "create" then
            element = PlayAction("onCreate", name)
        else
            element = PlayAction("onSaveCurrent", name)
        end
        if not element then
            Common.SetWidgetText(m.errorText, Locale.Get("errorSaveFailed"))
            return
        end
        state.nameModalOpen = false
        Common.ShowWidget(m.overlay, false)
        state.selectedId = element.id
        UI.RefreshElements(element.id)
        return
    elseif state.nameMode == "rename" and state.nameElementId then
        PlayAction("onRename", state.nameElementId, name)
        local id = state.nameElementId
        state.nameModalOpen = false
        Common.ShowWidget(m.overlay, false)
        UI.RefreshElements(id)
    end
end

local function CloseNameModal()
    state.nameModalOpen = false
    state.nameMode = nil
    state.nameElementId = nil
    if Common.IsValid(state.nameModal.overlay) then
        Common.ShowWidget(state.nameModal.overlay, false)
    end
end

local function EnsureNameModal()
    local m = state.nameModal
    if Common.IsValid(m.overlay) and Common.IsValid(m.panel) then return true end
    local overlay, panel = UIKit.CreateOverlay("BMName", 520, 216, 9200)
    if not overlay then return false end
    m.overlay = overlay
    m.panel = panel
    m.title = UIKit.Text(panel, "BMNameTitle", 24, 14, 472, 28, nil, "title")
    m.label = UIKit.Text(panel, "BMNameLabel", 24, 50, 472, 24)
    m.input = UIKit.CreateInput(panel, {
        name = "BMNameInput",
        x = 24, y = 78, w = 472, h = 36,
        onEnter = function() SubmitNameModal() end,
        onEscape = function() CloseNameModal() end,
    })
    m.errorText = UIKit.Text(panel, "BMNameError", 24, 122, 472, 24)
    m.saveButton = UIKit.Button(panel, "BMNameSave", 24, 158, 226, 36, "", function() SubmitNameModal() end)
    m.cancelButton = UIKit.Button(panel, "BMNameCancel", 270, 158, 226, 36, "", function() CloseNameModal() end)
    return true
end

local function UpdateNameModalTexts()
    local m = state.nameModal
    if not Common.IsValid(m.panel) then return end
    local L = Locale.Table()
    local title = L.actionCreate
    if state.nameMode == "rename" then
        title = L.actionRename
    elseif state.nameMode == "quickSave" then
        title = L.actionSave
    end
    Common.SetWidgetText(m.title, title)
    Common.SetWidgetText(m.label, L.elementsNameTitle)
    Common.SetWidgetText(m.saveButton, state.nameMode == "rename" and L.actionRename or L.actionSave)
    Common.SetWidgetText(m.cancelButton, L.actionCancel)
end

local function OpenNameModal(mode, elementId, defaultName)
    if not EnsureNameModal() then return end
    state.nameMode = mode
    state.nameElementId = elementId
    state.nameModalOpen = true
    UpdateNameModalTexts()
    Common.SetWidgetText(state.nameModal.errorText, "")
    if state.nameModal.input then state.nameModal.input:SetText(defaultName or "") end
    Common.ShowWidget(state.nameModal.overlay, true)
    if state.nameModal.input then
        state.nameModal.input:Focus()
        pcall(common.DelayedCall, 60, function()
            if state.nameModalOpen and state.nameModal.input then
                state.nameModal.input:Focus()
            end
        end)
    end
end

-- Settings modal ------------------------------------------------------------

local function CloseSettings()
    state.settingsOpen = false
    if Common.IsValid(state.settings.overlay) then
        Common.ShowWidget(state.settings.overlay, false)
    end
end

local function UpdateSettingsTexts()
    local s = state.settings
    if not Common.IsValid(s.panel) then return end
    local L = Locale.Table()
    Common.SetWidgetText(s.title, L.settingsTitle)
    Common.SetWidgetText(s.privateLabel, L.settingsReceivePrivate)
    Common.SetWidgetText(s.partyLabel, L.settingsReceiveParty)
    Common.SetWidgetText(s.closeButton, L.actionClose)
    if s.privateCheckbox then s.privateCheckbox:SetChecked(BMSettings.GetReceivePrivate(), true) end
    if s.partyCheckbox then s.partyCheckbox:SetChecked(BMSettings.GetReceiveParty(), true) end
end

local function EnsureSettings()
    local s = state.settings
    if Common.IsValid(s.overlay) and Common.IsValid(s.panel) then return true end
    local overlay, panel = UIKit.CreateOverlay("BMSettings", 520, 228, 9500)
    if not overlay then return false end
    s.overlay = overlay
    s.panel = panel
    s.title = UIKit.Text(panel, "BMSettingsTitle", 24, 14, 472, 28, nil, "title")
    s.privateLabel = UIKit.Text(panel, "BMSettingsReceivePrivateLabel", 52, 58, 440, 30)
    s.partyLabel = UIKit.Text(panel, "BMSettingsReceivePartyLabel", 52, 98, 440, 30)
    s.privateCheckbox = UIKit.CreateCheckbox(panel, {
        name = "BMSettingsReceivePrivate",
        x = 24, y = 64, size = 16,
        checked = BMSettings.GetReceivePrivate(),
        onChange = function(_, checked) BMSettings.SetReceivePrivate(checked == true) end,
    })
    s.partyCheckbox = UIKit.CreateCheckbox(panel, {
        name = "BMSettingsReceiveParty",
        x = 24, y = 104, size = 16,
        checked = BMSettings.GetReceiveParty(),
        onChange = function(_, checked) BMSettings.SetReceiveParty(checked == true) end,
    })
    s.closeButton = UIKit.Button(panel, "BMSettingsClose", 20, 170, 480, 36, "", function() CloseSettings() end)
    return true
end

local function OpenSettings()
    if not EnsureSettings() then return end
    UpdateSettingsTexts()
    Common.ShowWidget(state.settings.overlay, true)
    state.settingsOpen = true
end

-- Elements list -------------------------------------------------------------

local function RowWidth(scrollW)
    return math.max(60, (scrollW or 204) - 28)
end

local function ClearElementRows()
    if Common.IsValid(state.elementsScroll) then
        for _, id in ipairs(state.elementOrder) do
            local row = state.elementRows[id]
            if row then
                UIKit.ScrollRemove(state.elementsScroll, row)
                if Common.IsValid(row) then pcall(function() row:DestroyWidget() end) end
            end
        end
        UIKit.ScrollReposition(state.elementsScroll)
    end
    state.elementRows = {}
    state.elementOrder = {}
end

local function UpdateElementSelection()
    for id, row in pairs(state.elementRows) do
        UIKit.SetSelected(row, id == state.selectedId)
    end
end

local function SelectElement(id)
    state.selectedId = id
    UpdateElementSelection()
    UI.RenderDetails(id)
end

local function CloseContextMenu()
    if Common.IsValid(state.contextMenu) then
        pcall(function() state.contextMenu:DestroyWidget() end)
    end
    state.contextMenu = nil
    state.contextElementId = nil
end

local function OpenElementContextMenu(elementId)
    CloseContextMenu()
    local element = BMStorage.GetElement(elementId)
    if not element or not Common.IsValid(state.window) then return end
    state.contextElementId = elementId
    local L = Locale.Table()
    local items = {
        { label = L.actionLoad, fn = function() PlayAction("onLoad", elementId) end },
        { label = L.actionRename, fn = function()
            OpenNameModal("rename", elementId, element.name)
        end },
        { label = L.actionShare, fn = function() PlayAction("onShare", element) end },
        { label = L.actionDelete, fn = function()
            PlayAction("onDelete", elementId)
            state.selectedId = nil
            UI.RefreshElements(false)
        end },
        { label = L.actionCancel, fn = function() end },
    }
    local menuW = 190
    local btnH, gap, pad = 28, 4, 10
    local menuH = pad * 2 + #items * btnH + (#items - 1) * gap
    local x, y = LEFT_X + 30, LEFT_Y + 30
    local row = state.elementRows[elementId]
    if Common.IsValid(row) then
        local rowRect = Common.Try(function() return row:GetRealRect() end)
        local winRect = Common.Try(function() return state.window:GetRealRect() end)
        local place = Common.Try(function() return state.window:GetPlacementPlain() end)
        if type(rowRect) == "table" and type(winRect) == "table" and type(place) == "table" then
            local rw = (tonumber(winRect.x2) or 0) - (tonumber(winRect.x1) or 0)
            local rh = (tonumber(winRect.y2) or 0) - (tonumber(winRect.y1) or 0)
            local sx = (rw > 0 and tonumber(place.sizeX)) and (tonumber(place.sizeX) / rw) or 1
            local sy = (rh > 0 and tonumber(place.sizeY)) and (tonumber(place.sizeY) / rh) or 1
            x = ((tonumber(rowRect.x2) or 0) - (tonumber(winRect.x1) or 0)) * sx + 4
            y = ((tonumber(rowRect.y1) or 0) - (tonumber(winRect.y1) or 0)) * sy
        end
    end
    if x < 8 then x = 8 end
    if y < 8 then y = 8 end
    if x > WINDOW_W - menuW - 8 then x = WINDOW_W - menuW - 8 end
    if y > WINDOW_H - menuH - 8 then y = WINDOW_H - menuH - 8 end
    local menu = UIKit.Panel(state.window, "BMElementsContextMenu", x, y, menuW, menuH)
    if not menu then return end
    pcall(function() menu:SetPriority(900) end)
    state.contextMenu = menu
    for index, item in ipairs(items) do
        UIKit.Button(menu, "BMElementsCtxButton_" .. tostring(index),
            pad, pad + (index - 1) * (btnH + gap), menuW - pad * 2, btnH, item.label,
            function()
                CloseContextMenu()
                item.fn()
            end)
    end
end

local function OnCreateClicked()
    OpenNameModal("create", nil, GetSuggestedName())
end

local function OnRenameClicked()
    local id = state.selectedId
    local element = id and BMStorage.GetElement(id) or nil
    if not element then return end
    OpenNameModal("rename", element.id, element.name)
end

local function OnDeleteClicked()
    local id = state.selectedId
    if not id then return end
    PlayAction("onDelete", id)
    state.selectedId = nil
    UI.RefreshElements(false)
end

local function OnLoadClicked()
    local id = state.selectedId
    local element = id and BMStorage.GetElement(id) or nil
    if not element then return end
    PlayAction("onLoad", element.id)
end

local function OnClearClicked()
    PlayAction("onClear")
end

local function OnShareClicked()
    local id = state.selectedId
    local element = id and BMStorage.GetElement(id) or nil
    if not element then return end
    PlayAction("onShare", element)
end

local function OnMarkerToggled(markerId, checked)
    local id = state.selectedId
    if not id then return end
    PlayAction("onToggleMarker", id, markerId, checked == true)
end

local function OnMarkerDelete(markerId)
    local id = state.selectedId
    if not id then return end
    PlayAction("onDeleteMarker", id, markerId)
    if state.selectedId == id then UI.RenderDetails(id) end
end

-- Markers list --------------------------------------------------------------

local function ClearMarkerRows()
    if Common.IsValid(state.markersScroll) then
        for _, row in ipairs(state.markerRows) do
            UIKit.ScrollRemove(state.markersScroll, row)
            if Common.IsValid(row) then pcall(function() row:DestroyWidget() end) end
        end
        UIKit.ScrollReposition(state.markersScroll)
    end
    state.markerRows = {}
end

local function AddMarkerRow(markerId, marker, rowW)
    local safe = Common.SafeId(markerId)
    local row = UIKit.Create("Row", state.markersScroll, "BMMarkerRow_" .. safe, 0, 0, rowW, 38)
    if not row then return end
    UIKit.CreateCheckbox(row, {
        name = "BMMarkerCheck_" .. safe,
        x = 6, y = 11, size = 16,
        checked = marker.enabled ~= false,
        onChange = function(_, checked) OnMarkerToggled(markerId, checked) end,
    })
    if BMMarkers and type(BMMarkers.CreatePreview) == "function" then
        BMMarkers.CreatePreview(markerId, row, 34, 3, 26, 32)
    end
    UIKit.Text(row, "BMMarkerText_" .. safe, 68, 3, math.max(40, rowW - 112), 32,
        Locale.MarkerUiLabel(markerId))
    local deleteButton = UIKit.Create("DeleteButton", row, "BMMarkerDelete_" .. safe,
        rowW - 36, 5, 28, 28)
    if deleteButton then
        Common.SetWidgetText(deleteButton, "X")
        Common.RegisterButton(deleteButton, function() OnMarkerDelete(markerId) end)
    end
    UIKit.ScrollPush(state.markersScroll, row)
    state.markerRows[#state.markerRows + 1] = row
end

-- Window construction -------------------------------------------------------

local function UpdateWindowTexts()
    local L = Locale.Table()
    if Common.IsValid(state.title) then
        Common.SetWidgetText(state.title, "BossMarkers v1.0")
    end
    if Common.IsValid(state.langButton) then
        Common.SetWidgetText(state.langButton, Locale.GetLanguage() == "ru" and "RU" or "EN")
    end
    Common.SetWidgetText(state.closeButton, "X")
    Common.SetWidgetText(state.placeholder, "")
    Common.SetWidgetText(state.emptyHint, L.noMarkers)
    Common.SetWidgetText(state.loadButton, L.actionLoad)
    Common.SetWidgetText(state.clearButton, L.actionClear)
    Common.SetWidgetText(state.shareButton, L.actionShare)
end

local function BuildWindow()
    if Common.IsValid(state.window) then return true end
    local screenW, screenH = Common.GetScreenSize()
    local x = math.floor((screenW - WINDOW_W) / 2)
    local y = math.floor((screenH - WINDOW_H) / 2)
    if x < 8 then x = 8 end
    if y < 8 then y = 8 end

    local window = UIKit.Create("Panel", nil, "BMMainWindow", x, y, WINDOW_W, WINDOW_H)
    if not window then return false end
    pcall(function() window:SetPriority(500) end)
    Common.ShowWidget(window, false)
    state.window = window

    state.dragHandle = UIKit.Create("DragHandle", window, "BMWindowDragHandle", 8, 6, WINDOW_W - 16, 36)
    state.title = UIKit.Text(window, "BMMainTitle", 18, 10, 300, 28, "BossMarkers v1.0", "title")
    state.langButton = UIKit.Button(window, "BMLanguageButton", WINDOW_W - 118, 10, 46, 28, "RU", function()
        PlayAction("onToggleLanguage")
    end)
    state.closeButton = UIKit.Button(window, "BMCloseWindowButton", WINDOW_W - 62, 10, 36, 28, "X", function()
        UI.Close()
    end)

    state.leftPanel = UIKit.Panel(window, "BMLeftPanel", LEFT_X, LEFT_Y, LEFT_W, LEFT_H, true)
    state.rightPanel = UIKit.Panel(window, "BMRightPanel", RIGHT_X, RIGHT_Y, RIGHT_W, RIGHT_H, true)
    if not state.leftPanel or not state.rightPanel then return false end

    local scrollW = LEFT_W - 16
    local scrollH = LEFT_H - 16
    state.elementsScroll = UIKit.CreateScroll(state.leftPanel, "BMElementsScroll", 8, 8, scrollW, scrollH)

    state.placeholder = UIKit.Text(state.rightPanel, "BMNoSelection", 20, 44, RIGHT_W - 40, 80, "")
    state.detailsTitle = UIKit.Text(state.rightPanel, "BMElementTitle", 16, 10, RIGHT_W - 70, 28, "", "title")
    state.detailsZone = UIKit.Text(state.rightPanel, "BMElementZone", 16, 40, RIGHT_W - 70, 24, "")
    state.settingsButton = UIKit.Create("SettingsButton", state.rightPanel, "BMSettingsButton",
        RIGHT_W - 40, 12, 22, 22)
    Common.RegisterButton(state.settingsButton, OpenSettings)

    local markersScrollW = RIGHT_W - 24
    local markersScrollH = RIGHT_H - 132
    state.markersScroll = UIKit.CreateScroll(state.rightPanel, "BMMarkersScroll",
        12, 72, markersScrollW, markersScrollH)
    state.emptyHint = UIKit.Text(state.rightPanel, "BMEmptyMarkersHint",
        24, 132, RIGHT_W - 48, 40, "")

    local gap = 8
    local buttonW = 150
    local totalW = buttonW * 3 + gap * 2
    local startX = math.max(12, RIGHT_W - 16 - totalW)
    local buttonY = RIGHT_H - 44
    state.loadButton = UIKit.Button(state.rightPanel, "BMLoadButton", startX, buttonY, buttonW, 34, "", OnLoadClicked)
    state.clearButton = UIKit.Button(state.rightPanel, "BMClearButton", startX + buttonW + gap, buttonY, buttonW, 34, "", OnClearClicked)
    state.shareButton = UIKit.Button(state.rightPanel, "BMShareButton", startX + (buttonW + gap) * 2, buttonY, buttonW, 34, "", OnShareClicked)

    if not state.elementsScroll or not state.markersScroll
        or not state.loadButton or not state.shareButton then
        Common.LogError("main window: failed to create required widgets")
        return false
    end

    if DnD and type(DnD.Init) == "function" then
        local ok, err = pcall(DnD.Init, window, state.dragHandle, DND_CFG_NAME, true)
        if not ok then Common.LogError("main window: DnD.Init failed: " .. tostring(err)) end
    end

    UpdateWindowTexts()
    Common.ShowWidget(state.placeholder, false)
    Common.ShowWidget(state.detailsTitle, false)
    Common.ShowWidget(state.detailsZone, false)
    Common.ShowWidget(state.markersScroll, false)
    Common.ShowWidget(state.emptyHint, false)
    Common.ShowWidget(state.loadButton, false)
    Common.ShowWidget(state.clearButton, false)
    Common.ShowWidget(state.shareButton, false)
    return true
end

local function EnsureUi()
    if Common.IsValid(state.window) then return true end
    return BuildWindow()
end

function UI.RenderDetails(id)
    if not Common.IsValid(state.window) then return end
    local element = id and BMStorage.GetElement(id) or nil
    if not element then
        state.selectedId = nil
        UpdateElementSelection()
        CloseNameModal()
        Common.ShowWidget(state.placeholder, false)
        Common.ShowWidget(state.detailsTitle, false)
        Common.ShowWidget(state.detailsZone, false)
        Common.ShowWidget(state.markersScroll, false)
        ClearMarkerRows()
        Common.ShowWidget(state.emptyHint, false)
        Common.ShowWidget(state.loadButton, false)
        Common.ShowWidget(state.clearButton, false)
        Common.ShowWidget(state.shareButton, false)
        return
    end

    state.selectedId = element.id
    UpdateElementSelection()
    local L = Locale.Table()
    Common.ShowWidget(state.placeholder, false)
    Common.ShowWidget(state.detailsTitle, true)
    Common.ShowWidget(state.detailsZone, true)
    Common.ShowWidget(state.markersScroll, true)
    Common.ShowWidget(state.loadButton, true)
    Common.ShowWidget(state.clearButton, true)
    Common.ShowWidget(state.shareButton, true)

    Common.SetWidgetText(state.detailsTitle, element.name)
    local zoneDisplay = element.zoneName
    if type(zoneDisplay) ~= "string" or zoneDisplay == "" or zoneDisplay == element.zoneKey then
        local resolved = BMZone.GetDisplayNameForKey(element.zoneKey)
        if type(resolved) == "string" and resolved ~= "" then zoneDisplay = resolved end
    end
    Common.SetWidgetText(state.detailsZone, L.zonePrefix .. tostring(zoneDisplay or element.zoneKey or ""))

    ClearMarkerRows()
    local count = 0
    local rowW = math.max(120, RIGHT_W - 24 - 30)
    for _, markerId in ipairs(MARKER_IDS) do
        local marker = element.markers[markerId]
        if type(marker) == "table" then
            count = count + 1
            AddMarkerRow(markerId, marker, rowW)
        end
    end
    Common.ShowWidget(state.emptyHint, count == 0)
end

function UI.PromptSaveCurrent()
    OpenNameModal("quickSave", nil, GetSuggestedName())
end

function UI.Open()
    if not EnsureUi() then return end
    CloseContextMenu()
    Common.ShowWidget(state.window, true)
    state.visible = true
    UpdateWindowTexts()
    UI.RefreshElements()
    if state.settingsOpen then UpdateSettingsTexts() end
end

function UI.Close()
    CloseContextMenu()
    CloseSettings()
    CloseNameModal()
    state.visible = false
    Common.ShowWidget(state.window, false)
end

function UI.IsOpen()
    return state.visible == true
end

function UI.Toggle()
    if state.visible then UI.Close() else UI.Open() end
end

function UI.Init(actions)
    state.actions = type(actions) == "table" and actions or {}
    state.initialized = true
    UIKit.Init()
    Common.InitButtons()
end

function UI.SetLanguage(language)
    if language ~= "ru" and language ~= "en" then return end
    Locale.SetLanguage(language)
    UpdateWindowTexts()
    UpdateSettingsTexts()
    UpdateNameModalTexts()
    if Common.IsValid(state.window) then
        UI.RenderDetails(state.selectedId)
    end
end

function UI.RefreshElements(selectId)
    if not EnsureUi() then return end
    local target
    if selectId == false then
        target = nil
    elseif type(selectId) == "string" then
        target = selectId
    else
        target = state.selectedId
    end
    local elements = BMStorage.ListElements()
    state.elementsById = {}
    CloseContextMenu()
    ClearElementRows()
    local scrollW = LEFT_W - 16
    local rowW = math.max(60, scrollW - 14)
    for _, element in ipairs(elements) do
        state.elementsById[element.id] = element
        local row = UIKit.Button(state.elementsScroll, "BMElementRow_" .. Common.SafeId(element.id),
            0, 0, rowW, 30, element.name, function()
                CloseContextMenu()
                SelectElement(element.id)
            end)
        if row then
            Common.SetRect(row, 0, 0, rowW, 30)
            Common.RegisterRightClick(row, function()
                CloseContextMenu()
                SelectElement(element.id)
                OpenElementContextMenu(element.id)
            end)
            UIKit.ScrollPush(state.elementsScroll, row)
            state.elementRows[element.id] = row
            state.elementOrder[#state.elementOrder + 1] = element.id
        end
    end
    if target and state.elementsById[target] then
        state.selectedId = target
        UpdateElementSelection()
        UI.RenderDetails(target)
    else
        state.selectedId = nil
        UpdateElementSelection()
        UI.RenderDetails(nil)
    end
end

function UI.ResetUi()
    CloseContextMenu()
    for _, modal in ipairs({ state.settings, state.nameModal }) do
        if type(modal) == "table" and Common.IsValid(modal.overlay) then
            pcall(function() modal.overlay:DestroyWidget() end)
        end
    end
    if Common.IsValid(state.window) then
        if DnD and type(DnD.Remove) == "function" then pcall(DnD.Remove, state.window) end
        pcall(function() state.window:DestroyWidget() end)
    end
    state.window = nil
    state.dragHandle = nil
    state.title = nil
    state.langButton = nil
    state.closeButton = nil
    state.leftPanel = nil
    state.rightPanel = nil
    state.elementsScroll = nil
    state.elementRows = {}
    state.elementOrder = {}
    state.elementsById = {}
    state.createButton = nil
    state.renameButton = nil
    state.deleteButton = nil
    state.placeholder = nil
    state.detailsTitle = nil
    state.detailsZone = nil
    state.settingsButton = nil
    state.markersScroll = nil
    state.markerRows = {}
    state.emptyHint = nil
    state.loadButton = nil
    state.clearButton = nil
    state.shareButton = nil
    state.settings = {}
    state.settingsOpen = false
    state.nameModal = {}
    state.nameModalOpen = false
    state.nameMode = nil
    state.nameElementId = nil
    state.selectedId = nil
    state.visible = false
    state.contextMenu = nil
    state.contextElementId = nil
end

Global("BMUI", UI)
