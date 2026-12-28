-- Toast: stacked screen notifications with kind accents, auto-hide timer and close button.
-- Self-contained helper (no other module dependency).

local GROUP = "UIRefToast"
local REACTION_CLOSE = "ui_toast_close_click"
local ADDON_NAME = "UIReference"

local DEFAULT_WIDTH = 340
local DEFAULT_MARGIN = 16
local DEFAULT_GAP = 8
local DEFAULT_DURATION = 5000
local PRIORITY = 850

local PAD_LEFT = 18
local PAD_RIGHT_NO_CLOSE = 16
local CLOSE_SIZE = 24
local CLOSE_RIGHT = 8
local CLOSE_Y = 6
local CLOSE_TEXT_GAP = 4
local TITLE_Y = 10
local TITLE_H = 36
local MESSAGE_Y = 48
local MESSAGE_ONLY_Y = 10
local MESSAGE_BOTTOM_PAD = 10
local ACCENT_X = 6
local ACCENT_Y = 10
local ACCENT_W = 3
local TITLE_FONT_SIZE = 26
local MESSAGE_FONT_SIZE = 14
local OUTLINE_COLOR = "0xff05080c"
local LONG_MESSAGE_LIMIT = 36
local DEFAULT_HEIGHT_BOTH = 90
local LONG_HEIGHT_BOTH = 114
local HEIGHT_TITLE_ONLY = 58
local HEIGHT_MESSAGE_ONLY = 58
local MIN_HEIGHT = 48

local KIND_COLORS = {
    info = { title = "0xff58c8ea", message = "0xffb9ebf7" },
    success = { title = "0xff6fd98a", message = "0xffbff0cc" },
    warning = { title = "0xffe6b85c", message = "0xfff0d9a6" },
    error = { title = "0xffe06c75", message = "0xfff2b8be" },
}

local function MakeFormat(fontSize, color, alignY)
    return '<html fontname="AllodsSystem" fontsize="' .. tostring(fontSize)
        .. '" color="' .. tostring(color)
        .. '" outline="1" outlinecolor="' .. OUTLINE_COLOR
        .. '" aligny="' .. tostring(alignY or "middle")
        .. '" alignx="left"><r name="value"/></html>'
end

local ACCENT_TEMPLATES = {
    info = "ToastAccentInfo",
    success = "ToastAccentSuccess",
    warning = "ToastAccentWarning",
    error = "ToastAccentError",
}

local toasts = {}     -- root widget id -> entry
local order = {}      -- newest first
local closeById = {}  -- close button widget id -> entry
local handlerRegistered = false
local counter = 0

local config = {
    anchor = "top-right",
    margin = DEFAULT_MARGIN,
    gap = DEFAULT_GAP,
    width = DEFAULT_WIDTH,
}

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

local function Child(widget, name)
    if not IsValid(widget) then return nil end
    return Try(function() return widget:GetChildChecked(name, false) end)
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
            sizeX = w or DEFAULT_WIDTH,
            sizeY = h or DEFAULT_HEIGHT_BOTH,
        })
    end)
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

local function EnsureEntry(root)
    if not IsValid(root) then return nil end
    local id = Try(function() return root:GetId() end)
    if not id then return nil end
    local entry = toasts[id]
    if not entry or entry.root ~= root or not IsValid(entry.root) then
        return nil
    end
    return entry
end

local function ClearCloseRef(entry)
    if not entry.closeButton then return end
    local closeId = Try(function() return entry.closeButton:GetId() end)
    if closeId then closeById[closeId] = nil end
end

local function Layout()
    local valid = {}
    for _, entry in ipairs(order) do
        if IsValid(entry.root) then
            valid[#valid + 1] = entry
        else
            toasts[entry.id] = nil
            ClearCloseRef(entry)
            entry.timerToken = nil
        end
    end
    order = valid

    local screenW, screenH = GetScreenSize()
    local anchor = tostring(config.anchor or "top-right")
    local isLeft = string.find(anchor, "left", 1, true) ~= nil
    local isBottom = string.find(anchor, "bottom", 1, true) ~= nil
    local margin = math.max(0, tonumber(config.margin) or DEFAULT_MARGIN)
    local gap = math.max(0, tonumber(config.gap) or DEFAULT_GAP)
    local cursor = margin

    for _, entry in ipairs(order) do
        local x
        if isLeft then
            x = margin
        else
            x = math.max(margin, screenW - margin - entry.width)
        end
        local y
        if isBottom then
            y = math.max(margin, screenH - cursor - entry.height)
            cursor = cursor + entry.height + gap
        else
            y = cursor
            cursor = cursor + entry.height + gap
        end
        entry.x = x
        entry.y = y
        SetPlacement(entry.root, x, y, entry.width, entry.height)
    end
end

local function ApplyEntryLayout(entry)
    local width, height = entry.width, entry.height
    SetPlacement(entry.accent, ACCENT_X, ACCENT_Y, ACCENT_W, math.max(8, height - ACCENT_Y * 2))

    local textRight = entry.closeButton and (CLOSE_RIGHT + CLOSE_SIZE + CLOSE_TEXT_GAP) or PAD_RIGHT_NO_CLOSE
    local textW = math.max(60, width - PAD_LEFT - textRight)

    if IsValid(entry.titleWidget) then
        if entry.hasTitle then
            if entry.hasMessage then
                SetPlacement(entry.titleWidget, PAD_LEFT, TITLE_Y, textW, TITLE_H)
            else
                SetPlacement(entry.titleWidget, PAD_LEFT, 10, textW, math.max(30, height - 20))
            end
        end
        pcall(function() entry.titleWidget:Show(entry.hasTitle) end)
    end
    if IsValid(entry.messageWidget) then
        if entry.hasMessage then
            local msgY = entry.hasTitle and MESSAGE_Y or MESSAGE_ONLY_Y
            local msgH = math.max(24, height - msgY - MESSAGE_BOTTOM_PAD)
            SetPlacement(entry.messageWidget, PAD_LEFT, msgY, textW, msgH)
        end
        pcall(function() entry.messageWidget:Show(entry.hasMessage) end)
    end
    if IsValid(entry.closeButton) then
        SetPlacement(entry.closeButton, width - CLOSE_RIGHT - CLOSE_SIZE, CLOSE_Y, CLOSE_SIZE, CLOSE_SIZE)
    end
end

local function RemoveEntry(entry, reason, silent)
    if not entry then return end
    if toasts[entry.id] == entry then
        toasts[entry.id] = nil
    end
    for index = #order, 1, -1 do
        if order[index] == entry then
            table.remove(order, index)
        end
    end
    ClearCloseRef(entry)
    entry.timerToken = nil
    local root = entry.root
    if IsValid(root) then
        pcall(function() root:DestroyWidget() end)
    end
    Layout()
    if not silent and type(entry.onClose) == "function" then
        pcall(entry.onClose, root, reason or "dismiss")
    end
end

local UIToast = {}

function UIToast.Configure(opts)
    opts = opts or {}
    if opts.anchor ~= nil then
        local anchor = tostring(opts.anchor)
        if anchor == "top-right" or anchor == "top-left"
            or anchor == "bottom-right" or anchor == "bottom-left" then
            config.anchor = anchor
        end
    end
    if opts.margin ~= nil then
        config.margin = math.max(0, tonumber(opts.margin) or DEFAULT_MARGIN)
    end
    if opts.gap ~= nil then
        config.gap = math.max(0, tonumber(opts.gap) or DEFAULT_GAP)
    end
    if opts.width ~= nil then
        config.width = math.max(240, tonumber(opts.width) or DEFAULT_WIDTH)
    end
    Layout()
end

function UIToast.GetConfig()
    return {
        anchor = config.anchor,
        margin = config.margin,
        gap = config.gap,
        width = config.width,
    }
end

function UIToast.Show(opts)
    if type(opts) == "string" then
        opts = { message = opts }
    end
    opts = opts or {}
    local form = rawget(_G, "mainForm") or Try(common.GetAddonMainForm, ADDON_NAME)
    if not form then return nil end
    local group = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    if not group then
        pcall(common.LogError, ADDON_NAME, "toast: template group UIRefToast not found")
        return nil
    end
    local function Desc(templateName)
        return Try(function() return group:GetWidget(templateName) end)
    end

    local kind = tostring(opts.kind or "info")
    local accentTemplate = ACCENT_TEMPLATES[kind]
    if not accentTemplate then
        kind = "info"
        accentTemplate = ACCENT_TEMPLATES[kind]
    end

    local cardDesc = Desc("ToastCard")
    local titleDesc = Desc("ToastTitle")
    local messageDesc = Desc("ToastMessage")
    local closeDesc = Desc("ToastCloseButton")
    local accentDesc = Desc(accentTemplate)
    if not (cardDesc and titleDesc and messageDesc and closeDesc and accentDesc) then
        pcall(common.LogError, ADDON_NAME, "toast: required templates are missing")
        return nil
    end

    local titleWide = ToWide(opts.title or "")
    local messageWide = ToWide(opts.message or "")
    local hasTitle = HasText(opts.title)
    local hasMessage = HasText(opts.message)
    local width = math.max(240, tonumber(opts.width) or tonumber(config.width) or DEFAULT_WIDTH)
    local defaultHeight
    if hasTitle and hasMessage then
        defaultHeight = (#ToPlain(messageWide) > LONG_MESSAGE_LIMIT) and LONG_HEIGHT_BOTH or DEFAULT_HEIGHT_BOTH
    elseif hasTitle then
        defaultHeight = HEIGHT_TITLE_ONLY
    else
        defaultHeight = HEIGHT_MESSAGE_ONLY
    end
    local height = math.max(MIN_HEIGHT, tonumber(opts.height) or defaultHeight)
    local closable = opts.closable ~= false
    local duration = opts.duration
    if duration == nil then
        duration = DEFAULT_DURATION
    else
        duration = tonumber(duration) or 0
    end
    if duration < 0 then duration = 0 end

    counter = counter + 1
    local name = opts.name or ("UIToast" .. tostring(counter))
    local root = Try(function() return form:CreateChildByDesc(cardDesc) end)
    if not root then return nil end
    pcall(function() root:SetName(name) end)
    pcall(function() root:SetPriority(opts.priority or PRIORITY) end)
    SetPlacement(root, 0, 0, width, height)
    pcall(function() root:Show(true) end)

    local rootId = Try(function() return root:GetId() end)
    if not rootId then
        pcall(function() root:DestroyWidget() end)
        return nil
    end

    local function Part(desc, partName, priority)
        local widget = Try(function() return form:CreateChildByDesc(desc) end)
        if not widget then return nil end
        pcall(function() root:AddChild(widget) end)
        pcall(function() widget:SetName(name .. partName) end)
        if priority then pcall(function() widget:SetPriority(priority) end) end
        pcall(function() widget:Show(true) end)
        return widget
    end

    local accent = Part(accentDesc, "Accent", 2)
    local titleWidget = Part(titleDesc, "Title", 5)
    local messageWidget = Part(messageDesc, "Message", 5)
    local closeButton = closable and Part(closeDesc, "Close", 10) or nil

    local colors = KIND_COLORS[kind] or KIND_COLORS.info
    if titleWidget then
        pcall(function()
            titleWidget:SetFormat(ToWide(MakeFormat(TITLE_FONT_SIZE, colors.title, "middle")))
        end)
        SetText(titleWidget, titleWide)
    end
    if messageWidget then
        pcall(function()
            messageWidget:SetFormat(ToWide(MakeFormat(MESSAGE_FONT_SIZE, colors.message, "top")))
        end)
        SetText(messageWidget, messageWide)
    end
    if closeButton then
        local glyph = Child(closeButton, "ToastCloseGlyph")
        if glyph then
            SetText(glyph, opts.closeGlyph or "X")
        end
    end

    local entry = {
        id = rootId,
        root = root,
        name = name,
        kind = kind,
        width = width,
        height = height,
        x = 0,
        y = 0,
        accent = accent,
        titleWidget = titleWidget,
        messageWidget = messageWidget,
        closeButton = closeButton,
        hasTitle = hasTitle,
        hasMessage = hasMessage,
        titleWide = titleWide,
        messageWide = messageWide,
        closable = closable,
        duration = duration,
        timerToken = nil,
        onClose = type(opts.onClose) == "function" and opts.onClose or nil,
    }
    toasts[rootId] = entry
    table.insert(order, 1, entry)

    if closeButton then
        local closeId = Try(function() return closeButton:GetId() end)
        if closeId then closeById[closeId] = entry end
    end

    ApplyEntryLayout(entry)
    Layout()

    if duration > 0 then
        local token = {}
        entry.timerToken = token
        local ok = pcall(common.DelayedCall, duration, function()
            if entry.timerToken ~= token then return end
            entry.timerToken = nil
            if IsValid(entry.root) then
                UIToast.Dismiss(entry.root, "timeout")
            end
        end)
        if not ok then
            entry.timerToken = nil
            pcall(common.LogError, ADDON_NAME, "toast: DelayedCall failed")
        end
    end

    return root
end

function UIToast.Dismiss(root, reason)
    local entry = EnsureEntry(root)
    if not entry then return false end
    RemoveEntry(entry, reason or "dismiss", false)
    return true
end

function UIToast.Clear(silent)
    local copy = {}
    for index = 1, #order do
        copy[#copy + 1] = order[index]
    end
    for _, entry in ipairs(copy) do
        RemoveEntry(entry, "clear", silent == true)
    end
    order = {}
end

function UIToast.Count()
    return #order
end

function UIToast.Refresh()
    for _, entry in ipairs(order) do
        if IsValid(entry.root) then
            ApplyEntryLayout(entry)
        end
    end
    Layout()
end

local function OnCloseClick(params)
    if type(params) ~= "table" or params.active == false then return end
    local widget = params.widget
    if not IsValid(widget) then return end
    local id = Try(function() return widget:GetId() end)
    local entry = id and closeById[id]
    if not entry then return end
    UIToast.Dismiss(entry.root, "close")
end

if not handlerRegistered then
    handlerRegistered = true
    pcall(common.RegisterReactionHandler, OnCloseClick, REACTION_CLOSE)
end

Global("UIToast", UIToast)

-- Usage:
-- UIToast.Configure({ anchor = "top-right", margin = 16, gap = 8, width = 340 })
-- local toast = UIToast.Show({
--     kind = "info", -- info | success | warning | error
--     title = Wide("Подсказка"),
--     message = Wide("Маркер установлен."),
--     duration = 5000, -- ms; 0 = не закрывать по таймеру
--     closable = true,
--     onClose = function(root, reason) end, -- reason: close | timeout | dismiss | clear
-- })
-- UIToast.Dismiss(toast) / UIToast.Clear() / UIToast.Count() / UIToast.Refresh()
