-- BossMarkers: shared-marker popups, conflict actions and "save as" dialog.

local Core = BooAddonsCore
local Dialogs = {}

local state = {
    language = "ru",
    confirm = {},
    conflict = {},
    saveAs = {},
    buttons = {},
    queue = {},
    current = nil,
    conflictExisting = nil,
    saveAsOffer = nil,
    handlers = {},
    resetToken = nil,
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

local function SetWidgetText(widget, text)
    if not IsValid(widget) then return end
    pcall(function()
        widget:SetVal("value", Core.Wide(text or ""))
    end)
end

local function GetScreenSize()
    local params = Try(function()
        return common.GetPosConverterParams()
    end)
    if type(params) == "table" then
        return tonumber(params.fullVirtualSizeX) or 1600,
            tonumber(params.fullVirtualSizeY) or 900
    end
    return 1600, 900
end

local function GetStrings()
    if state.language == "ru" then
        return {
            title = "Общие маркеры",
            body = "Вы хотите сохранить маркеры?",
            detailZone = "Зона: ",
            detailCount = "Маркеров: ",
            save = "Сохранить",
            cancel = "Отмена",
            conflictTitle = "Элемент уже существует",
            conflictBody = "Элемент «%s» уже есть в списке. Что сделать с полученными маркерами?",
            load = "Загрузить",
            overwrite = "Перезаписать",
            saveAs = "Сохранить как",
            saveAsTitle = "Сохранить как",
            saveAsLabel = "Введите новое имя элемента:",
            saveAsError = "Не удалось сохранить элемент под этим именем.",
        }
    end
    return {
        title = "Shared markers",
        body = "Do you want to save the markers?",
        detailZone = "Zone: ",
        detailCount = "Markers: ",
        save = "Save",
        cancel = "Cancel",
        conflictTitle = "Element already exists",
        conflictBody = "An element named \"%s\" already exists. What should be done with the received markers?",
        load = "Load",
        overwrite = "Overwrite",
        saveAs = "Save as",
        saveAsTitle = "Save as",
        saveAsLabel = "Enter a new element name:",
        saveAsError = "Could not save the element with this name.",
    }
end

local function CountOfferMarkers(offer)
    local count = 0
    if type(offer) == "table" and type(offer.markers) == "table" then
        for _ in pairs(offer.markers) do count = count + 1 end
    end
    return count
end

local function OfferZoneName(offer)
    local zoneDisplay = offer and offer.zoneDisplay or ""
    if type(zoneDisplay) ~= "string" or zoneDisplay == "" then
        zoneDisplay = offer and offer.zoneKey or ""
    end
    return tostring(zoneDisplay or "")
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

local function MakeButton(parent, name, x, y, w, h, label, callback)
    local button = Core.CreateWidget(
        "BooCoreWidgets", "Button", parent, name, x, y, w, h
    )
    if not button then return nil end
    SetWidgetText(button, label)
    local id = Try(function() return button:GetId() end)
    if id then
        state.buttons[id] = callback
    end
    return button
end

local function CreateModal(prefix, width, height)
    local screenW, screenH = GetScreenSize()
    local backdrop = Core.CreateWidget(
        "BooCoreWidgets", "ModalBackdrop", nil,
        prefix .. "Backdrop", 0, 0, screenW, screenH
    )
    if not backdrop then return nil, nil end
    pcall(function() backdrop:SetPriority(9100) end)
    pcall(function() backdrop:Show(false) end)

    local panel = Core.CreateWidget(
        "BooCoreWidgets", "ModalPanel", backdrop,
        prefix .. "Panel",
        math.floor((screenW - width) / 2),
        math.floor((screenH - height) / 2),
        width, height
    )
    if not panel then
        pcall(function() backdrop:DestroyWidget() end)
        return nil, nil
    end
    pcall(function()
        panel:SetTransparentInput(false)
        panel:SetPickChildrenOnly(true)
    end)
    return backdrop, panel
end

local function HideModal(modal)
    if modal and IsValid(modal.backdrop) then
        pcall(function() modal.backdrop:Show(false) end)
    end
end

local function ShowModal(modal)
    if modal and IsValid(modal.backdrop) then
        pcall(function() modal.backdrop:Show(true) end)
    end
end

-- Confirm popup -------------------------------------------------------------

local function UpdateConfirmTexts()
    local m = state.confirm
    if not IsValid(m.panel) then return end
    local L = GetStrings()
    SetWidgetText(m.title, L.title)
    SetWidgetText(m.body, L.body)
    SetWidgetText(m.saveButton, L.save)
    SetWidgetText(m.cancelButton, L.cancel)
    local detail = ""
    local offer = state.current
    if type(offer) == "table" then
        detail = L.detailZone .. OfferZoneName(offer)
            .. "\n" .. L.detailCount .. tostring(CountOfferMarkers(offer))
    end
    SetWidgetText(m.detail, detail)
end

local function EnsureConfirm()
    local m = state.confirm
    if IsValid(m.backdrop) and IsValid(m.panel) then
        return true
    end
    local backdrop, panel = CreateModal("BMConfirm", 500, 220)
    if not backdrop then return false end
    m.backdrop = backdrop
    m.panel = panel
    m.title = Core.CreateWidget("BooCoreWidgets", "Text", panel, "BMConfirmTitle", 20, 14, 460, 28)
    m.body = Core.CreateWidget("BooCoreWidgets", "Text", panel, "BMConfirmBody", 20, 46, 460, 32)
    m.detail = Core.CreateWidget("BooCoreWidgets", "Text", panel, "BMConfirmDetail", 20, 82, 460, 54)
    m.saveButton = MakeButton(panel, "BMConfirmSave", 20, 156, 220, 36, "",
        function() Dialogs.SaveCurrent() end)
    m.cancelButton = MakeButton(panel, "BMConfirmCancel", 260, 156, 220, 36, "",
        function() Dialogs.CancelCurrent() end)
    UpdateConfirmTexts()
    return true
end

-- Conflict popup ------------------------------------------------------------

local function UpdateConflictTexts()
    local m = state.conflict
    if not IsValid(m.panel) then return end
    local L = GetStrings()
    local existing = state.conflictExisting
    local existingName = existing and existing.name or ""
    SetWidgetText(m.title, L.conflictTitle)
    SetWidgetText(m.body, string.format(L.conflictBody, tostring(existingName)))
    SetWidgetText(m.detail, L.detailZone .. OfferZoneName(state.current)
        .. "\n" .. L.detailCount .. tostring(CountOfferMarkers(state.current)))
    SetWidgetText(m.loadButton, L.load)
    SetWidgetText(m.overwriteButton, L.overwrite)
    SetWidgetText(m.saveAsButton, L.saveAs)
    SetWidgetText(m.cancelButton, L.cancel)
end

local function EnsureConflict()
    local m = state.conflict
    if IsValid(m.backdrop) and IsValid(m.panel) then
        return true
    end
    local backdrop, panel = CreateModal("BMConflict", 660, 250)
    if not backdrop then return false end
    m.backdrop = backdrop
    m.panel = panel
    m.title = Core.CreateWidget("BooCoreWidgets", "Text", panel, "BMConflictTitle", 20, 14, 620, 28)
    m.body = Core.CreateWidget("BooCoreWidgets", "Text", panel, "BMConflictBody", 20, 46, 620, 56)
    m.detail = Core.CreateWidget("BooCoreWidgets", "Text", panel, "BMConflictDetail", 20, 108, 620, 48)
    local gap, bw = 10, 142
    local startX = 20
    m.loadButton = MakeButton(panel, "BMConflictLoad", startX, 190, bw, 36, "",
        function() Dialogs.ConflictLoad() end)
    m.overwriteButton = MakeButton(panel, "BMConflictOverwrite", startX + (bw + gap), 190, bw, 36, "",
        function() Dialogs.ConflictOverwrite() end)
    m.saveAsButton = MakeButton(panel, "BMConflictSaveAs", startX + (bw + gap) * 2, 190, bw, 36, "",
        function() Dialogs.ConflictSaveAs() end)
    m.cancelButton = MakeButton(panel, "BMConflictCancel", startX + (bw + gap) * 3, 190, bw, 36, "",
        function() Dialogs.ResolveCurrent() end)
    UpdateConflictTexts()
    return true
end

-- Save as popup -------------------------------------------------------------

local function UpdateSaveAsTexts()
    local m = state.saveAs
    if not IsValid(m.panel) then return end
    local L = GetStrings()
    SetWidgetText(m.title, L.saveAsTitle)
    SetWidgetText(m.label, L.saveAsLabel)
    SetWidgetText(m.saveButton, L.save)
    SetWidgetText(m.cancelButton, L.cancel)
end

local function EnsureSaveAs()
    local m = state.saveAs
    if IsValid(m.backdrop) and IsValid(m.panel) then
        return true
    end
    local backdrop, panel = CreateModal("BMSaveAs", 520, 220)
    if not backdrop then return false end
    m.backdrop = backdrop
    m.panel = panel
    m.title = Core.CreateWidget("BooCoreWidgets", "Text", panel, "BMSaveAsTitle", 20, 14, 480, 28)
    m.label = Core.CreateWidget("BooCoreWidgets", "Text", panel, "BMSaveAsLabel", 20, 52, 480, 24)
    m.input = Core.CreateTextBox(panel, {
        name = "BMSaveAsInput",
        x = 20, y = 80, w = 480, h = 40,
        onEnter = function()
            Dialogs.SubmitSaveAs()
        end,
        onEscape = function()
            Dialogs.CancelSaveAs()
        end,
    })
    m.errorText = Core.CreateWidget("BooCoreWidgets", "Text", panel, "BMSaveAsError", 20, 124, 480, 24)
    m.saveButton = MakeButton(panel, "BMSaveAsSubmit", 20, 162, 230, 36, "",
        function() Dialogs.SubmitSaveAs() end)
    m.cancelButton = MakeButton(panel, "BMSaveAsCancel", 270, 162, 230, 36, "",
        function() Dialogs.CancelSaveAs() end)
    UpdateSaveAsTexts()
    return true
end

local function FocusSaveAsInput()
    local m = state.saveAs
    if not m.input then return end
    local offer = state.saveAsOffer
    m.input:Focus()
    pcall(common.DelayedCall, 60, function()
        if state.saveAsOffer == offer and IsValid(state.saveAs.backdrop) then
            if state.saveAs.input then state.saveAs.input:Focus() end
        end
    end)
end

-- Queue and actions ---------------------------------------------------------

local function HideAllPopups()
    HideModal(state.confirm)
    HideModal(state.conflict)
    HideModal(state.saveAs)
end

local function ShowNext()
    if state.current == nil then
        if #state.queue == 0 then
            HideAllPopups()
            return
        end
        state.current = table.remove(state.queue, 1)
    end
    state.conflictExisting = nil
    state.saveAsOffer = nil
    HideModal(state.conflict)
    HideModal(state.saveAs)
    if not EnsureConfirm() then
        state.current = nil
        return
    end
    UpdateConfirmTexts()
    ShowModal(state.confirm)
end

function Dialogs.SetLanguage(language)
    if language == "ru" or language == "en" then
        state.language = language
    end
    UpdateConfirmTexts()
    UpdateConflictTexts()
    UpdateSaveAsTexts()
end

function Dialogs.SetHandlers(handlers)
    if type(handlers) == "table" then
        state.handlers = handlers
    end
end

function Dialogs.SetSaveHandler(handler)
    state.handlers.onAccept = handler
end

function Dialogs.EnqueueShared(offer)
    if type(offer) ~= "table" then return end
    if type(offer.markers) ~= "table" or next(offer.markers) == nil then return end
    state.queue[#state.queue + 1] = offer
    if state.current == nil then
        ShowNext()
    end
end

function Dialogs.ResolveCurrent()
    state.current = nil
    state.conflictExisting = nil
    state.saveAsOffer = nil
    HideAllPopups()
    ShowNext()
end

function Dialogs.SaveCurrent()
    local offer = state.current
    if not offer then return end
    HideModal(state.confirm)
    local handler = state.handlers.onAccept
    if type(handler) == "function" then
        local ok = pcall(handler, offer)
        if not ok then
            Dialogs.ResolveCurrent()
        end
    else
        Dialogs.ResolveCurrent()
    end
end

function Dialogs.CancelCurrent()
    Dialogs.ResolveCurrent()
end

function Dialogs.PromptConflict(offer, existing)
    if type(offer) ~= "table" or type(existing) ~= "table" then
        Dialogs.ResolveCurrent()
        return
    end
    state.current = offer
    state.conflictExisting = existing
    state.saveAsOffer = nil
    HideModal(state.confirm)
    HideModal(state.saveAs)
    if not EnsureConflict() then
        Dialogs.ResolveCurrent()
        return
    end
    UpdateConflictTexts()
    ShowModal(state.conflict)
end

function Dialogs.ConflictLoad()
    local offer = state.current
    local existing = state.conflictExisting
    HideModal(state.conflict)
    local handler = state.handlers.onLoadExisting
    if offer and existing and type(handler) == "function" then
        pcall(handler, offer, existing)
    end
    Dialogs.ResolveCurrent()
end

function Dialogs.ConflictOverwrite()
    local offer = state.current
    local existing = state.conflictExisting
    HideModal(state.conflict)
    local handler = state.handlers.onOverwrite
    if offer and existing and type(handler) == "function" then
        pcall(handler, offer, existing)
    end
    Dialogs.ResolveCurrent()
end

function Dialogs.ConflictSaveAs()
    local offer = state.current
    if not offer then
        Dialogs.ResolveCurrent()
        return
    end
    HideModal(state.conflict)
    state.saveAsOffer = offer
    if not EnsureSaveAs() then
        Dialogs.ResolveCurrent()
        return
    end
    UpdateSaveAsTexts()
    SetWidgetText(state.saveAs.errorText, "")
    local defaultName = nil
    local provider = state.handlers.getSaveAsDefault
    if type(provider) == "function" then
        local ok, result = pcall(provider, offer)
        if ok and type(result) == "string" then
            defaultName = result
        end
    end
    if not defaultName or defaultName == "" then
        local base = offer.name or (OfferZoneName(offer) .. " — получено")
        defaultName = BMStorage.UniqueName(base)
    end
    if state.saveAs.input then
        state.saveAs.input:SetText(defaultName)
    end
    ShowModal(state.saveAs)
    FocusSaveAsInput()
end

function Dialogs.CancelSaveAs()
    HideModal(state.saveAs)
    state.saveAsOffer = nil
    Dialogs.ResolveCurrent()
end

function Dialogs.SubmitSaveAs()
    local offer = state.saveAsOffer or state.current
    if not offer then
        Dialogs.ResolveCurrent()
        return
    end
    local text = ""
    if state.saveAs.input then
        text = state.saveAs.input:GetText()
    end
    local handler = state.handlers.onSaveAs
    if type(handler) ~= "function" then
        Dialogs.ResolveCurrent()
        return
    end
    local callOk, success, errorMessage = pcall(handler, offer, text)
    if not callOk then
        SetWidgetText(state.saveAs.errorText, tostring(success or ""))
        return
    end
    if not success then
        local L = GetStrings()
        SetWidgetText(state.saveAs.errorText, errorMessage or L.saveAsError)
        return
    end
    HideModal(state.saveAs)
    state.saveAsOffer = nil
    Dialogs.ResolveCurrent()
end

function Dialogs.ResetUi()
    local function DestroyModal(modal)
        if modal and IsValid(modal.backdrop) then
            pcall(function() modal.backdrop:DestroyWidget() end)
        end
    end
    DestroyModal(state.confirm)
    DestroyModal(state.conflict)
    DestroyModal(state.saveAs)
    state.confirm = {}
    state.conflict = {}
    state.saveAs = {}
    state.buttons = {}
    if state.current ~= nil or #state.queue > 0 then
        local token = {}
        state.resetToken = token
        common.DelayedCall(300, function()
            if state.resetToken == token then
                state.resetToken = nil
                ShowNext()
            end
        end)
    end
end

function Dialogs.Init()
    pcall(common.RegisterReactionHandler, OnButtonClick, "boo_button_click")
end

Global("BMDialogs", Dialogs)
