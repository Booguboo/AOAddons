-- BossMarkersV1: standalone shared-marker popups, conflict actions and save-as dialog.

local Core = BMCommon
local Common = BMCommon
local Locale = BMLocale
local UIKit = BMUIKit
local Dialogs = {}

local state = {
    confirm = {},
    conflict = {},
    saveAs = {},
    queue = {},
    current = nil,
    conflictExisting = nil,
    saveAsOffer = nil,
    handlers = {},
    resetToken = nil,
}

local function OfferZoneName(offer)
    local zoneDisplay = offer and offer.zoneDisplay or ""
    if type(zoneDisplay) ~= "string" or zoneDisplay == "" then
        zoneDisplay = offer and offer.zoneKey or ""
    end
    return tostring(zoneDisplay or "")
end

local function CountOfferMarkers(offer)
    local count = 0
    if type(offer) == "table" and type(offer.markers) == "table" then
        for _ in pairs(offer.markers) do count = count + 1 end
    end
    return count
end

local function MakeButton(parent, name, x, y, w, h, label, callback)
    return UIKit.Button(parent, name, x, y, w, h, label, callback)
end

local function CreateModal(prefix, width, height)
    return UIKit.CreateOverlay(prefix, width, height, 9100)
end

local function HideModal(modal)
    if modal and Common.IsValid(modal.backdrop) then
        pcall(function() modal.backdrop:Show(false) end)
    end
end

local function ShowModal(modal)
    if modal and Common.IsValid(modal.backdrop) then
        pcall(function() modal.backdrop:Show(true) end)
    end
end

local function EnsureConfirm()
    local m = state.confirm
    if Common.IsValid(m.backdrop) and Common.IsValid(m.panel) then return true end
    local backdrop, panel = CreateModal("BMConfirm", 500, 220)
    if not backdrop then return false end
    m.backdrop = backdrop
    m.panel = panel
    m.title = UIKit.Text(panel, "BMConfirmTitle", 24, 14, 452, 28, nil, "title")
    m.body = UIKit.Text(panel, "BMConfirmBody", 24, 48, 452, 32)
    m.detail = UIKit.Text(panel, "BMConfirmDetail", 24, 84, 452, 54)
    m.saveButton = MakeButton(panel, "BMConfirmSave", 24, 158, 216, 36, "", function() Dialogs.SaveCurrent() end)
    m.cancelButton = MakeButton(panel, "BMConfirmCancel", 260, 158, 216, 36, "", function() Dialogs.CancelCurrent() end)
    return true
end

local function UpdateConfirmTexts()
    local m = state.confirm
    if not Common.IsValid(m.panel) then return end
    local L = Locale.Table()
    Common.SetWidgetText(m.title, L.dialogTitle)
    Common.SetWidgetText(m.body, L.dialogBody)
    Common.SetWidgetText(m.saveButton, L.actionSave)
    Common.SetWidgetText(m.cancelButton, L.actionCancel)
    local detail = ""
    local offer = state.current
    if type(offer) == "table" then
        detail = L.zonePrefix .. OfferZoneName(offer)
            .. "\n" .. L.markersCountPrefix .. tostring(CountOfferMarkers(offer))
    end
    Common.SetWidgetText(m.detail, detail)
end

local function EnsureConflict()
    local m = state.conflict
    if Common.IsValid(m.backdrop) and Common.IsValid(m.panel) then return true end
    local backdrop, panel = CreateModal("BMConflict", 680, 250)
    if not backdrop then return false end
    m.backdrop = backdrop
    m.panel = panel
    m.title = UIKit.Text(panel, "BMConflictTitle", 24, 14, 640, 28, nil, "title")
    m.body = UIKit.Text(panel, "BMConflictBody", 24, 48, 640, 56)
    m.detail = UIKit.Text(panel, "BMConflictDetail", 24, 110, 640, 48)
    local gap, bw = 10, 150
    local startX = 24
    m.loadButton = MakeButton(panel, "BMConflictLoad", startX, 190, bw, 36, "", function() Dialogs.ConflictLoad() end)
    m.overwriteButton = MakeButton(panel, "BMConflictOverwrite", startX + (bw + gap), 190, bw, 36, "", function() Dialogs.ConflictOverwrite() end)
    m.saveAsButton = MakeButton(panel, "BMConflictSaveAs", startX + (bw + gap) * 2, 190, bw, 36, "", function() Dialogs.ConflictSaveAs() end)
    m.cancelButton = MakeButton(panel, "BMConflictCancel", startX + (bw + gap) * 3, 190, bw, 36, "", function() Dialogs.ResolveCurrent() end)
    return true
end

local function UpdateConflictTexts()
    local m = state.conflict
    if not Common.IsValid(m.panel) then return end
    local L = Locale.Table()
    local existing = state.conflictExisting
    local existingName = existing and existing.name or ""
    Common.SetWidgetText(m.title, L.conflictTitle)
    Common.SetWidgetText(m.body, string.format(L.conflictBody, tostring(existingName)))
    Common.SetWidgetText(m.detail, L.zonePrefix .. OfferZoneName(state.current)
        .. "\n" .. L.markersCountPrefix .. tostring(CountOfferMarkers(state.current)))
    Common.SetWidgetText(m.loadButton, L.actionLoad)
    Common.SetWidgetText(m.overwriteButton, L.actionOverwrite)
    Common.SetWidgetText(m.saveAsButton, L.actionSaveAs)
    Common.SetWidgetText(m.cancelButton, L.actionCancel)
end

local function EnsureSaveAs()
    local m = state.saveAs
    if Common.IsValid(m.backdrop) and Common.IsValid(m.panel) then return true end
    local backdrop, panel = CreateModal("BMSaveAs", 520, 220)
    if not backdrop then return false end
    m.backdrop = backdrop
    m.panel = panel
    m.title = UIKit.Text(panel, "BMSaveAsTitle", 24, 14, 472, 28, nil, "title")
    m.label = UIKit.Text(panel, "BMSaveAsLabel", 24, 54, 472, 24)
    m.input = UIKit.CreateInput(panel, {
        name = "BMSaveAsInput",
        x = 24, y = 82, w = 472, h = 36,
        onEnter = function() Dialogs.SubmitSaveAs() end,
        onEscape = function() Dialogs.CancelSaveAs() end,
    })
    m.errorText = UIKit.Text(panel, "BMSaveAsError", 24, 126, 472, 24)
    m.saveButton = MakeButton(panel, "BMSaveAsSubmit", 24, 162, 226, 36, "", function() Dialogs.SubmitSaveAs() end)
    m.cancelButton = MakeButton(panel, "BMSaveAsCancel", 270, 162, 226, 36, "", function() Dialogs.CancelSaveAs() end)
    return true
end

local function UpdateSaveAsTexts()
    local m = state.saveAs
    if not Common.IsValid(m.panel) then return end
    local L = Locale.Table()
    Common.SetWidgetText(m.title, L.actionSaveAs)
    Common.SetWidgetText(m.label, L.saveAsLabel)
    Common.SetWidgetText(m.saveButton, L.actionSave)
    Common.SetWidgetText(m.cancelButton, L.actionCancel)
end

local function FocusSaveAsInput()
    local m = state.saveAs
    if not m.input then return end
    local offer = state.saveAsOffer
    m.input:Focus()
    pcall(common.DelayedCall, 60, function()
        if state.saveAsOffer == offer and Common.IsValid(state.saveAs.backdrop) then
            if state.saveAs.input then state.saveAs.input:Focus() end
        end
    end)
end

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
    Locale.SetLanguage(language)
    UpdateConfirmTexts()
    UpdateConflictTexts()
    UpdateSaveAsTexts()
end

function Dialogs.SetHandlers(handlers)
    if type(handlers) == "table" then state.handlers = handlers end
end

function Dialogs.EnqueueShared(offer)
    if type(offer) ~= "table" then return end
    if type(offer.markers) ~= "table" or next(offer.markers) == nil then return end
    state.queue[#state.queue + 1] = offer
    if state.current == nil then ShowNext() end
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
        if not ok then Dialogs.ResolveCurrent() end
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
    Common.SetWidgetText(state.saveAs.errorText, "")
    local defaultName = nil
    local provider = state.handlers.getSaveAsDefault
    if type(provider) == "function" then
        local ok, result = pcall(provider, offer)
        if ok and type(result) == "string" then defaultName = result end
    end
    if not defaultName or defaultName == "" then
        local fallback = string.format(Locale.Get("sharedFallbackName"), OfferZoneName(offer))
        local base = offer.name or fallback
        defaultName = BMStorage.UniqueName(base)
    end
    if state.saveAs.input then state.saveAs.input:SetText(defaultName) end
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
    if state.saveAs.input then text = state.saveAs.input:GetText() end
    local handler = state.handlers.onSaveAs
    if type(handler) ~= "function" then
        Dialogs.ResolveCurrent()
        return
    end
    local callOk, success, errorMessage = pcall(handler, offer, text)
    if not callOk then
        Common.SetWidgetText(state.saveAs.errorText, tostring(success or ""))
        return
    end
    if not success then
        Common.SetWidgetText(state.saveAs.errorText, errorMessage or Locale.Get("saveAsError"))
        return
    end
    HideModal(state.saveAs)
    state.saveAsOffer = nil
    Dialogs.ResolveCurrent()
end

function Dialogs.ResetUi()
    local function DestroyModal(modal)
        if modal and Common.IsValid(modal.backdrop) then
            pcall(function() modal.backdrop:DestroyWidget() end)
        end
    end
    DestroyModal(state.confirm)
    DestroyModal(state.conflict)
    DestroyModal(state.saveAs)
    state.confirm = {}
    state.conflict = {}
    state.saveAs = {}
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
    UIKit.Init()
end

Global("BMDialogs", Dialogs)
