-- ModalDialog: centered modal over a dark fullscreen backdrop.
-- Depends on modules Input (UIInput) and TextButton (UITextButton).

local GROUP = "UIRefModal"
local ADDON_NAME = "UIReference"
local PAD = 24
local BUTTON_GAP = 12
local BUTTON_HEIGHT = 32
local TITLE_Y = 14
local TITLE_HEIGHT = 28

local active = nil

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

local function LogError(message)
    pcall(common.LogError, ADDON_NAME, tostring(message))
end

local function GetForm()
    local form = rawget(_G, "mainForm")
    if form then return form end
    return Try(common.GetAddonMainForm, ADDON_NAME)
end

local function GetScreenSize()
    local params = Try(common.GetPosConverterParams)
    if type(params) == "table" then
        local w = tonumber(params.fullVirtualSizeX) or 0
        local h = tonumber(params.fullVirtualSizeY) or 0
        if w > 0 and h > 0 then return w, h end
    end
    return 1600, 900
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

local function SetText(widget, value)
    if not IsValid(widget) or value == nil then return end
    local text = value
    if type(text) == "string" then
        local ok, wide = pcall(userMods.ToWString, text)
        if ok and wide ~= nil then text = wide end
    end
    pcall(function() widget:SetVal("value", text) end)
end

local function CloseModal(modal)
    if not modal or not modal.alive then return end
    modal.alive = false
    if active == modal then active = nil end
    if IsValid(modal.overlay) then
        pcall(function() modal.overlay:DestroyWidget() end)
    end
end

local function Submit(modal)
    if not modal or not modal.alive then return end
    local text = nil
    if modal.input then text = UIInput.GetText(modal.input) end
    if type(modal.onConfirm) == "function" then
        local ok, result = pcall(modal.onConfirm, modal, text)
        if not ok then
            LogError("modal: onConfirm failed: " .. tostring(result))
            return
        end
        if result == false then return end -- validation keeps the modal open
    end
    CloseModal(modal)
end

local function Cancel(modal)
    if not modal or not modal.alive then return end
    if type(modal.onCancel) == "function" then
        pcall(modal.onCancel, modal)
    end
    CloseModal(modal)
end

local UIModal = {}

function UIModal.Open(opts)
    opts = opts or {}
    if active then CloseModal(active) end

    local form = GetForm()
    if not form then
        LogError("modal: main form not found")
        return nil
    end
    local group = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    if not group then
        LogError("modal: template group UIRefModal not found")
        return nil
    end
    local function GetDesc(name)
        return Try(function() return group:GetWidget(name) end)
    end
    local overlayDesc = GetDesc("ModalOverlay")
    local panelDesc = GetDesc("ModalPanel")
    local titleDesc = GetDesc("ModalTitle")
    local textDesc = GetDesc("ModalText")
    local errorDesc = GetDesc("ModalError")
    if not (overlayDesc and panelDesc and titleDesc and textDesc and errorDesc) then
        LogError("modal: required templates are missing")
        return nil
    end
    if not (UIInput and UITextButton) then
        LogError("modal: UIInput/UITextButton helpers are not loaded")
        return nil
    end

    local kind = opts.kind == "confirm" and "confirm" or "prompt"
    local width = math.max(320, tonumber(opts.width) or 520)
    local height = math.max(140, tonumber(opts.height) or (kind == "prompt" and 216 or 184))
    local screenW, screenH = GetScreenSize()

    local overlay = Try(function() return form:CreateChildByDesc(overlayDesc) end)
    if not overlay then
        LogError("modal: cannot create overlay")
        return nil
    end
    pcall(function() overlay:SetName((opts.name or "UIReferenceModal") .. "Overlay") end)
    pcall(function() overlay:SetPriority(opts.priority or 9200) end)
    SetPlacement(overlay, 0, 0, screenW, screenH)
    pcall(function() overlay:Show(false) end)

    local panel = Try(function() return form:CreateChildByDesc(panelDesc) end)
    if not panel then
        pcall(function() overlay:DestroyWidget() end)
        LogError("modal: cannot create panel")
        return nil
    end
    pcall(function() overlay:AddChild(panel) end)
    pcall(function() panel:SetName((opts.name or "UIReferenceModal") .. "Panel") end)
    local panelX = math.floor((screenW - width) / 2)
    local panelY = math.floor((screenH - height) / 2)
    SetPlacement(panel, panelX, panelY, width, height)
    pcall(function() panel:Show(true) end)

    local function CreatePart(desc, name, x, y, w, h)
        local widget = Try(function() return form:CreateChildByDesc(desc) end)
        if not widget then return nil end
        pcall(function() panel:AddChild(widget) end)
        pcall(function() widget:SetName(name) end)
        SetPlacement(widget, x, y, w, h)
        pcall(function() widget:Show(true) end)
        return widget
    end

    local title = CreatePart(titleDesc, "UIRefModalTitle", PAD, TITLE_Y, width - PAD * 2, TITLE_HEIGHT)
    local message = CreatePart(textDesc, "UIRefModalMessage", PAD, 0, width - PAD * 2, 24)
    if not title or not message then
        pcall(function() overlay:DestroyWidget() end)
        return nil
    end
    SetText(title, opts.title or "")
    SetText(message, opts.message or "")

    local buttonsY = height - PAD - BUTTON_HEIGHT
    local buttonW = math.floor((width - PAD * 2 - BUTTON_GAP) / 2)
    local leftX = PAD
    local rightX = PAD + buttonW + BUTTON_GAP

    local modal = {
        kind = kind,
        alive = true,
        overlay = overlay,
        panel = panel,
        title = title,
        message = message,
        onConfirm = type(opts.onConfirm) == "function" and opts.onConfirm or nil,
        onCancel = type(opts.onCancel) == "function" and opts.onCancel or nil,
        cancelLabel = opts.cancelLabel or "Cancel",
        confirmLabel = opts.confirmLabel or "OK",
    }

    if kind == "prompt" then
        SetPlacement(message, PAD, 48, width - PAD * 2, 24)
        modal.input = UIInput.Create(panel, "UIRefModalInput", PAD, 80, width - PAD * 2, {
            placeholder = opts.placeholder,
            text = opts.value or "",
        })
        modal.error = CreatePart(errorDesc, "UIRefModalError", PAD, 116, width - PAD * 2, 22)
        if modal.error then
            pcall(function() modal.error:Show(false) end)
        end
        if modal.input then
            UIInput.BindEnter(modal.input, function() Submit(modal) end)
            UIInput.BindEscape(modal.input, function() Cancel(modal) end)
        end
    else
        local messageH = math.max(24, buttonsY - 52 - 8)
        SetPlacement(message, PAD, 52, width - PAD * 2, messageH)
    end

    modal.cancelButton = UITextButton.Create(panel, "UIRefModalCancel", leftX, buttonsY, buttonW, {
        label = modal.cancelLabel,
    })
    modal.confirmButton = UITextButton.Create(panel, "UIRefModalConfirm", rightX, buttonsY, buttonW, {
        label = modal.confirmLabel,
        selected = true,
    })
    if not modal.cancelButton or not modal.confirmButton then
        pcall(function() overlay:DestroyWidget() end)
        return nil
    end
    UITextButton.BindClick(modal.cancelButton, function() Cancel(modal) end)
    UITextButton.BindClick(modal.confirmButton, function() Submit(modal) end)

    active = modal
    pcall(function() overlay:Show(true) end)

    if modal.input then
        UIInput.Focus(modal.input)
        local token = {}
        modal.focusToken = token
        pcall(common.DelayedCall, 60, function()
            if modal.alive and modal.focusToken == token and active == modal and modal.input then
                UIInput.Focus(modal.input)
            end
        end)
    end

    return modal
end

function UIModal.Close(modal)
    CloseModal(modal)
end

function UIModal.IsOpen(modal)
    return modal ~= nil and modal.alive == true
end

function UIModal.GetText(modal)
    if not modal or not modal.alive or not modal.input then return nil end
    return UIInput.GetText(modal.input)
end

function UIModal.SetText(modal, value)
    if not modal or not modal.alive or not modal.input then return end
    UIInput.SetText(modal.input, value)
end

function UIModal.SetError(modal, value)
    if not modal or not modal.alive or not modal.error then return end
    if value == nil or value == "" then
        SetText(modal.error, "")
        pcall(function() modal.error:Show(false) end)
        return
    end
    SetText(modal.error, value)
    pcall(function() modal.error:Show(true) end)
end

function UIModal.SetTitle(modal, value)
    if not modal or not modal.alive then return end
    SetText(modal.title, value)
end

Global("UIModal", UIModal)

-- Usage:
-- local modal = UIModal.Open({
--     kind = "prompt",                  -- or "confirm"
--     title = Wide("Введите имя"),
--     message = Wide("Имя набора:"),
--     value = Wide("Мой набор"),
--     placeholder = Wide("Введите имя"),
--     confirmLabel = Wide("Сохранить"),
--     cancelLabel = Wide("Отмена"),
--     onConfirm = function(modal, text)
--         -- return false + UIModal.SetError(modal, Wide("Ошибка")) to keep open
--     end,
--     onCancel = function(modal) end,
-- })
-- UIModal.GetText(modal) / SetText(modal, ...) / SetError(modal, ...) / Close(modal)
