-- BossMarkers: BooAddonsCore tab UI (elements list + selected element details).

local Core = BooAddonsCore
local Common = BMCommon
local Locale = BMLocale
local UI = {}

local TAB_ID = "bossmarkers"

local state = {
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

local RenderDetails

local function AttachMarkerPreview(row, markerId, label)
    if not Common.IsValid(row) then return end
    local preview = BMMarkers.CreatePreview(markerId, row, 6, 0, 26, 32)
    if not preview then return end
    Common.SetWidgetText(row, "")
    local text = Core.CreateWidget(
        "BooCoreWidgets", "Text", row,
        "BMMarkerText_" .. Core.SafeId(markerId), 38, 0, 200, 32
    )
    if text then
        Common.SetWidgetText(text, label)
        state.markerRowTexts[markerId] = text
    end
end

local function GetSuggestedName()
    local zoneKey, zoneDisplay = nil, nil
    if avatar.IsExist() then
        zoneKey, zoneDisplay = BMZone.GetCurrent()
    end
    local L = Locale.Table()
    local base = nil
    if zoneKey and zoneDisplay then
        base = string.format(L.markersZoneName, zoneDisplay)
    else
        base = L.markersDefaultName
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

local function OnDraftClicked()
    local action = state.actions.onDraft
    if type(action) == "function" then
        pcall(action)
    end
    state.selectedId = nil
    if Common.IsValid(state.elementsList) then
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
    local L = Locale.Table()
    Common.SetWidgetText(state.emptyHint, L.noMarkers)
    Common.SetWidgetText(state.placeholder, L.placeholder)
    Common.SetWidgetText(state.closeButton, "X")
    Common.SetWidgetText(state.loadButton, L.actionLoad)
    Common.SetWidgetText(state.clearButton, L.actionClear)
    Common.SetWidgetText(state.shareButton, L.actionShare)
end

-- Settings modal -------------------------------------------------------------

local CloseSettings

local function UpdateSettingsTexts()
    local s = state.settings
    local L = Locale.Table()
    Common.SetWidgetText(s.title, L.settingsTitle)
    Common.SetWidgetText(s.privateLabel, L.settingsReceivePrivate)
    Common.SetWidgetText(s.partyLabel, L.settingsReceiveParty)
    Common.SetWidgetText(s.closeButton, L.actionClose)
    if s.privateCheckbox and type(s.privateCheckbox.SetChecked) == "function" then
        s.privateCheckbox:SetChecked(BMSettings.GetReceivePrivate(), true)
    end
    if s.partyCheckbox and type(s.partyCheckbox.SetChecked) == "function" then
        s.partyCheckbox:SetChecked(BMSettings.GetReceiveParty(), true)
    end
end

local function PositionSettingsModal(width, height)
    local s = state.settings
    if not Common.IsValid(s.backdrop) or not Common.IsValid(s.panel) then return end
    local layout = state.layout
    local w = width or (layout and tonumber(layout.w)) or 976
    local h = height or (layout and tonumber(layout.h)) or 656
    if w <= 0 then w = 976 end
    if h <= 0 then h = 656 end
    Common.SetRect(s.backdrop, 0, 0, w, h)
    local panelW, panelH = 520, 240
    Common.SetRect(s.panel, math.floor((w - panelW) / 2), math.floor((h - panelH) / 2), panelW, panelH)
end

local function EnsureSettings()
    local s = state.settings
    if Common.IsValid(s.backdrop) and Common.IsValid(s.panel) then return true end
    if not Common.IsValid(state.root) then return false end

    local backdrop, panel = Common.CreateModal({
        parent = state.root,
        prefix = "BMSettings",
        x = 0,
        y = 0,
        w = 976,
        h = 656,
        panelW = 520,
        panelH = 240,
        priority = 9500,
    })
    if not backdrop then return false end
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
        Common.RegisterButton(s.closeButton, function() CloseSettings() end)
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
    if type(s) == "table" and Common.IsValid(s.backdrop) then
        pcall(function() s.backdrop:Show(false) end)
    end
end

-- UI construction -----------------------------------------------------------

local function BuildElementsList()
    local language = Locale.GetLanguage()
    state.elementsList = Core.CreateList(state.root, {
        name = "BMElementsList",
        x = 8, y = 8, w = 280, h = 600,
        language = language,
        titleRu = Locale.GetIn("ru", "elementsTitle"),
        titleEn = Locale.GetIn("en", "elementsTitle"),
        addRu = Locale.GetIn("ru", "actionCreate"),
        addEn = Locale.GetIn("en", "actionCreate"),
        deleteRu = Locale.GetIn("ru", "actionDelete"),
        deleteEn = Locale.GetIn("en", "actionDelete"),
        renameRu = Locale.GetIn("ru", "actionRename"),
        renameEn = Locale.GetIn("en", "actionRename"),
        cancelRu = Locale.GetIn("ru", "actionCancel"),
        cancelEn = Locale.GetIn("en", "actionCancel"),
        modalTitleRu = Locale.GetIn("ru", "elementsNameTitle"),
        modalTitleEn = Locale.GetIn("en", "elementsNameTitle"),
        onAdd = function(name) OnCreateSubmitted(name) end,
        onRename = function(id, name) OnRenameSubmitted(id, name) end,
        onSelect = function(id) OnSelectElement(id) end,
        onDelete = function(id) OnDeleteElement(id) end,
        getDefaultName = function() return GetSuggestedName() end,
    })
end

local function BuildDetailsPanel()
    local language = Locale.GetLanguage()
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
    Common.RegisterButton(state.closeButton, OnDraftClicked)
    state.settingsButton = Core.CreateWidget(
        "BossMarkerWidgets", "SettingsButton", state.rightPanel,
        "BMSettingsButton", 620, 19, 20, 20
    )
    Common.RegisterButton(state.settingsButton, OnSettingsClicked)
    state.markersList = Core.CreateList(state.rightPanel, {
        name = "BMMarkersList",
        x = 8, y = 82, w = 600, h = 338,
        language = language,
        titleRu = Locale.GetIn("ru", "markersTitle"),
        titleEn = Locale.GetIn("en", "markersTitle"),
        addable = false,
        contextMenu = true,
        contextMenuAdd = false,
        contextMenuRename = false,
        contextMenuDelete = true,
        deleteRu = Locale.GetIn("ru", "actionDeleteMarker"),
        deleteEn = Locale.GetIn("en", "actionDeleteMarker"),
        cancelRu = Locale.GetIn("ru", "actionCancel"),
        cancelEn = Locale.GetIn("en", "actionCancel"),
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
    Common.RegisterButton(state.loadButton, OnLoadClicked)
    Common.RegisterButton(state.clearButton, OnClearClicked)
    Common.RegisterButton(state.shareButton, OnShareClicked)
end

local function BuildUi()
    if Common.IsValid(state.root) then return true end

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

    BuildElementsList()
    BuildDetailsPanel()

    if not state.elementsList or not state.markersList
        or not state.closeButton or not state.loadButton or not state.clearButton
        or not state.shareButton then
        Core.LogError("BossMarkers UI: failed to create required widgets")
        return false
    end

    UpdateTextWidgets()
    Common.ShowWidget(state.placeholder, true)
    Common.ShowWidget(state.detailsTitle, false)
    Common.ShowWidget(state.detailsZone, false)
    Common.ShowWidget(state.closeButton, false)
    Common.ShowWidget(state.markersList.root, false)
    Common.ShowWidget(state.emptyHint, false)
    Common.ShowWidget(state.loadButton, false)
    Common.ShowWidget(state.clearButton, false)
    Common.ShowWidget(state.shareButton, false)
    Common.ShowWidget(state.settingsButton, true)
    if not state.settingsButton then
        Core.LogError("BossMarkers UI: failed to create settings button")
    end
    return true
end

local function EnsureUi()
    if Common.IsValid(state.root) then return true end
    return BuildUi()
end

local function UpdateDetailsLayout()
    local panelW = state.panelW
    local panelH = state.panelH

    Common.SetRect(state.placeholder, 20, math.max(40, math.floor(panelH / 2) - 30), panelW - 40, 80)
    Common.SetRect(state.detailsTitle, 18, 14, math.max(80, panelW - 106), 32)
    Common.SetRect(state.detailsZone, 18, 48, panelW - 36, 24)
    Common.SetRect(state.settingsButton, panelW - 78, 19, 20, 20)
    Common.SetRect(state.closeButton, panelW - 50, 14, 32, 30)

    local listX, listY = 8, 82
    local listW = math.max(120, panelW - 16)
    local listH = math.max(90, panelH - listY - 54)
    if state.markersList then
        state.markersList:SetBounds(listX, listY, listW, listH)
        local rowW = math.max(60, listW - 16 - 28)
        local innerRowW = math.max(40, rowW - 36)
        local textW = math.max(20, innerRowW - 44)
        for _, text in pairs(state.markerRowTexts) do
            Common.SetRect(text, 38, 0, textW, 32)
        end
    end
    Common.SetRect(state.emptyHint, 24, listY + 68, listW - 32, 44)

    local gap = 10
    local buttonW = math.min(180, math.floor((panelW - 40 - gap * 2) / 3))
    if buttonW < 80 then buttonW = 80 end
    local totalW = buttonW * 3 + gap * 2
    local startX = math.max(12, panelW - 20 - totalW)
    local buttonY = panelH - 46
    Common.SetRect(state.loadButton, startX, buttonY, buttonW, 34)
    Common.SetRect(state.clearButton, startX + buttonW + gap, buttonY, buttonW, 34)
    Common.SetRect(state.shareButton, startX + (buttonW + gap) * 2, buttonY, buttonW, 34)
end

local function ApplyLayout(layout)
    layout = layout or state.layout
    if not EnsureUi() then return end
    if not layout or layout.visible ~= true or layout.activeId ~= TAB_ID then
        if state.settingsOpen then CloseSettings() end
        Common.ShowWidget(state.root, false)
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

    Common.SetRect(state.leftPanel, 8, 8, leftW, panelH)
    Common.SetRect(state.rightPanel, rightX, 8, rightW, panelH)
    if state.elementsList then
        state.elementsList:SetBounds(8, 8, leftW, panelH)
    end
    state.panelW = rightW
    state.panelH = panelH
    UpdateDetailsLayout()
    if Common.IsValid(state.settings.backdrop) then
        PositionSettingsModal(w, h)
    end

    Common.ShowWidget(state.root, true)
    state.visible = true
    if not state.lastVisible then
        UI.RefreshElements()
    end
    state.lastVisible = true
end

RenderDetails = function(id)
    if not Common.IsValid(state.root) then return end
    local element = id and BMStorage.GetElement(id) or nil
    if not element then
        state.selectedId = nil
        Common.ShowWidget(state.placeholder, true)
        Common.ShowWidget(state.detailsTitle, false)
        Common.ShowWidget(state.detailsZone, false)
        Common.ShowWidget(state.closeButton, false)
        if state.markersList then
            ClearListItems(state.markersList)
            Common.ShowWidget(state.markersList.root, false)
        end
        Common.ShowWidget(state.emptyHint, false)
        Common.ShowWidget(state.loadButton, false)
        Common.ShowWidget(state.clearButton, false)
        Common.ShowWidget(state.shareButton, false)
        return
    end

    state.selectedId = element.id
    local L = Locale.Table()
    Common.ShowWidget(state.placeholder, false)
    Common.ShowWidget(state.detailsTitle, true)
    Common.ShowWidget(state.detailsZone, true)
    Common.ShowWidget(state.closeButton, true)
    Common.ShowWidget(state.markersList.root, true)
    Common.ShowWidget(state.loadButton, true)
    Common.ShowWidget(state.clearButton, true)
    Common.ShowWidget(state.shareButton, true)

    Common.SetWidgetText(state.detailsTitle, element.name)
    local zoneDisplay = element.zoneName
    if type(zoneDisplay) ~= "string" or zoneDisplay == "" or zoneDisplay == element.zoneKey then
        local resolved = BMZone.GetDisplayNameForKey(element.zoneKey)
        if type(resolved) == "string" and resolved ~= "" then
            zoneDisplay = resolved
        end
    end
    Common.SetWidgetText(state.detailsZone, L.zonePrefix .. tostring(zoneDisplay or element.zoneKey or ""))

    ClearListItems(state.markersList)
    local count = 0
    for _, markerId in ipairs(MARKER_IDS) do
        local marker = element.markers[markerId]
        if type(marker) == "table" then
            count = count + 1
            local label = Locale.MarkerUiLabel(markerId)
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
    Common.ShowWidget(state.emptyHint, count == 0)
    UpdateDetailsLayout()
end

function UI.Init(actions)
    state.actions = type(actions) == "table" and actions or {}
    Common.InitButtons()
end

function UI.SetLanguage(language)
    if language ~= "ru" and language ~= "en" then return end
    Locale.SetLanguage(language)
    if state.elementsList then state.elementsList:SetLanguage(language) end
    if state.markersList then state.markersList:SetLanguage(language) end
    UpdateTextWidgets()
    UpdateSettingsTexts()
    if state.root then
        RenderDetails(state.selectedId)
    end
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

function UI.Rebuild()
    if not EnsureUi() then return end
    ApplyLayout(state.layout)
end

function UI.ResetUi()
    local s = state.settings
    if type(s) == "table" and Common.IsValid(s.backdrop) then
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
    Common.ClearButtons()
    state.visible = false
    state.lastVisible = false
    state.elementsById = {}
    state.markerRowTexts = {}
end

UI.TAB_ID = TAB_ID

Global("BMUI", UI)
