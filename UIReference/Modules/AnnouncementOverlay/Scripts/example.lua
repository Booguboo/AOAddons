-- AnnouncementOverlay: center-screen boss/event announcement with kind accent and FIFO queue.
-- Self-contained helper (no other module dependency).

local GROUP = "UIRefAnnouncement"
local ADDON_NAME = "UIReference"

local DEFAULT_WIDTH = 560
local DEFAULT_MARGIN = 36
local DEFAULT_DURATION = 3500
local PRIORITY = 900
local ACCENT_WIDTH = 48
local ACCENT_HEIGHT = 2
local ACCENT_Y = 5
local TEXT_PAD_X = 24
local TITLE_Y_BOTH = 13
local TITLE_H_BOTH = 36
local MESSAGE_Y_BOTH = 50
local MESSAGE_BOTTOM_PAD = 12
local MIN_WIDTH = 320
local LONG_MESSAGE_LIMIT = 60
local DEFAULT_HEIGHT_BOTH = 88
local LONG_HEIGHT_BOTH = 110
local HEIGHT_TITLE_ONLY = 62
local HEIGHT_MESSAGE_ONLY = 60
local MIN_HEIGHT = 48
local TITLE_FONT_SIZE = 26
local MESSAGE_FONT_SIZE = 14
local OUTLINE_COLOR = "0xff05080c"

local KIND_COLORS = {
    info = { title = "0xff58c8ea", message = "0xffb9ebf7" },
    success = { title = "0xff6fd98a", message = "0xffbff0cc" },
    warning = { title = "0xffe6b85c", message = "0xfff0d9a6" },
    danger = { title = "0xffe06c75", message = "0xfff2b8be" },
}

local function MakeFormat(fontSize, color)
    return '<html fontname="AllodsSystem" fontsize="' .. tostring(fontSize)
        .. '" color="' .. tostring(color)
        .. '" outline="1" outlinecolor="' .. OUTLINE_COLOR
        .. '" aligny="middle" alignx="center"><r name="value"/></html>'
end

local ACCENT_TEMPLATES = {
    info = "AnnouncementAccentInfo",
    success = "AnnouncementAccentSuccess",
    warning = "AnnouncementAccentWarning",
    danger = "AnnouncementAccentDanger",
}

local KIND_ALIASES = {
    info = "info",
    success = "success",
    warning = "warning",
    danger = "danger",
    error = "danger",
}

local queue = {}       -- pending normalized items (FIFO)
local active = nil     -- current entry
local counter = 0
local config = {
    anchor = "top-center",
    margin = DEFAULT_MARGIN,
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

local function NormalizeItem(opts)
    opts = opts or {}
    local rawKind = tostring(opts.kind or "warning")
    local kind = KIND_ALIASES[rawKind] or "warning"
    local titleWide = ToWide(opts.title or "")
    local messageWide = ToWide(opts.message or "")
    local hasTitle = HasText(opts.title)
    local hasMessage = HasText(opts.message)
    if not hasTitle and not hasMessage then return nil end

    local width = math.max(MIN_WIDTH, tonumber(opts.width) or tonumber(config.width) or DEFAULT_WIDTH)
    local height
    if opts.height ~= nil then
        height = math.max(MIN_HEIGHT, tonumber(opts.height) or DEFAULT_HEIGHT_BOTH)
    elseif hasTitle and hasMessage then
        height = (#ToPlain(messageWide) > LONG_MESSAGE_LIMIT) and LONG_HEIGHT_BOTH or DEFAULT_HEIGHT_BOTH
    elseif hasTitle then
        height = HEIGHT_TITLE_ONLY
    else
        height = HEIGHT_MESSAGE_ONLY
    end

    local duration = opts.duration
    if duration == nil then
        duration = DEFAULT_DURATION
    else
        duration = tonumber(duration) or 0
    end
    if duration < 0 then duration = 0 end

    return {
        kind = kind,
        titleWide = titleWide,
        messageWide = messageWide,
        hasTitle = hasTitle,
        hasMessage = hasMessage,
        width = width,
        height = height,
        duration = duration,
        name = opts.name,
        priority = tonumber(opts.priority) or PRIORITY,
        onShow = type(opts.onShow) == "function" and opts.onShow or nil,
        onHide = type(opts.onHide) == "function" and opts.onHide or nil,
    }
end

local function ApplyLayout(entry)
    local item = entry.item
    local width, height = entry.width, entry.height
    SetPlacement(entry.accent, math.floor((width - ACCENT_WIDTH) / 2), ACCENT_Y, ACCENT_WIDTH, ACCENT_HEIGHT)

    local textW = math.max(80, width - TEXT_PAD_X * 2)
    if IsValid(entry.titleWidget) then
        if item.hasTitle then
            local titleY, titleH
            if item.hasMessage then
                titleY, titleH = TITLE_Y_BOTH, TITLE_H_BOTH
            else
                titleY, titleH = 10, math.max(30, height - 20)
            end
            SetPlacement(entry.titleWidget, TEXT_PAD_X, titleY, textW, titleH)
        end
        pcall(function() entry.titleWidget:Show(item.hasTitle) end)
    end
    if IsValid(entry.messageWidget) then
        if item.hasMessage then
            local messageY, messageH
            if item.hasTitle then
                messageY = MESSAGE_Y_BOTH
                messageH = math.max(24, height - MESSAGE_Y_BOTH - MESSAGE_BOTTOM_PAD)
            else
                messageY = 8
                messageH = math.max(24, height - 16)
            end
            SetPlacement(entry.messageWidget, TEXT_PAD_X, messageY, textW, messageH)
        end
        pcall(function() entry.messageWidget:Show(item.hasMessage) end)
    end
end

local function PositionActive(entry)
    local screenW, screenH = GetScreenSize()
    local anchor = tostring(config.anchor or "top-center")
    local margin = math.max(0, tonumber(config.margin) or DEFAULT_MARGIN)
    local x = math.floor((screenW - entry.width) / 2)
    local y
    if anchor == "center" then
        y = math.floor((screenH - entry.height) / 2)
    elseif anchor == "bottom-center" then
        y = screenH - margin - entry.height
    else
        y = margin
    end
    x = math.max(8, math.min(x, math.max(8, screenW - entry.width - 8)))
    y = math.max(8, math.min(y, math.max(8, screenH - entry.height - 8)))
    SetPlacement(entry.root, x, y, entry.width, entry.height)
end

local Present

local function HideActive(reason, silent, advance)
    local entry = active
    if not entry then return false end
    active = nil
    entry.timerToken = nil
    if IsValid(entry.root) then
        pcall(function() entry.root:DestroyWidget() end)
    end
    if not silent and type(entry.item.onHide) == "function" then
        pcall(entry.item.onHide, entry.root, reason or "dismiss")
    end
    if advance and active == nil then
        local nextItem = table.remove(queue, 1)
        if nextItem then Present(nextItem) end
    end
    return true
end

Present = function(item)
    local form = rawget(_G, "mainForm") or Try(common.GetAddonMainForm, ADDON_NAME)
    if not form then return false end
    local group = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    if not group then
        pcall(common.LogError, ADDON_NAME, "announcement: template group UIRefAnnouncement not found")
        return false
    end
    local function Desc(templateName)
        return Try(function() return group:GetWidget(templateName) end)
    end

    local cardDesc = Desc("AnnouncementCard")
    local titleDesc = Desc("AnnouncementTitle")
    local messageDesc = Desc("AnnouncementMessage")
    local accentDesc = Desc(ACCENT_TEMPLATES[item.kind] or ACCENT_TEMPLATES.warning)
    if not (cardDesc and titleDesc and messageDesc and accentDesc) then
        pcall(common.LogError, ADDON_NAME, "announcement: required templates are missing")
        return false
    end

    counter = counter + 1
    local name = item.name or ("UIAnnouncement" .. tostring(counter))
    local root = Try(function() return form:CreateChildByDesc(cardDesc) end)
    if not root then return false end
    pcall(function() root:SetName(name) end)
    pcall(function() root:SetPriority(item.priority or PRIORITY) end)
    SetPlacement(root, 0, 0, item.width, item.height)
    pcall(function() root:Show(true) end)

    local rootId = Try(function() return root:GetId() end)
    if not rootId then
        pcall(function() root:DestroyWidget() end)
        return false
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
    local colors = KIND_COLORS[item.kind] or KIND_COLORS.warning
    if titleWidget then
        pcall(function()
            titleWidget:SetFormat(ToWide(MakeFormat(TITLE_FONT_SIZE, colors.title)))
        end)
        if item.hasTitle then SetText(titleWidget, item.titleWide) end
    end
    if messageWidget then
        pcall(function()
            messageWidget:SetFormat(ToWide(MakeFormat(MESSAGE_FONT_SIZE, colors.message)))
        end)
        if item.hasMessage then SetText(messageWidget, item.messageWide) end
    end

    local entry = {
        id = rootId,
        root = root,
        name = name,
        item = item,
        width = item.width,
        height = item.height,
        accent = accent,
        titleWidget = titleWidget,
        messageWidget = messageWidget,
        timerToken = nil,
    }
    active = entry
    ApplyLayout(entry)
    PositionActive(entry)

    if item.duration > 0 then
        local token = {}
        entry.timerToken = token
        local ok = pcall(common.DelayedCall, item.duration, function()
            if active ~= entry or entry.timerToken ~= token then return end
            entry.timerToken = nil
            HideActive("timeout", false, true)
        end)
        if not ok then
            entry.timerToken = nil
            pcall(common.LogError, ADDON_NAME, "announcement: DelayedCall failed")
        end
    end

    if type(item.onShow) == "function" then
        pcall(item.onShow, root)
    end
    return true
end

local UIAnnouncement = {}

function UIAnnouncement.Configure(opts)
    opts = opts or {}
    if opts.anchor ~= nil then
        local anchor = tostring(opts.anchor)
        if anchor == "top" then anchor = "top-center" end
        if anchor == "top-center" or anchor == "center" or anchor == "bottom-center" then
            config.anchor = anchor
        end
    end
    if opts.margin ~= nil then
        config.margin = math.max(0, tonumber(opts.margin) or DEFAULT_MARGIN)
    end
    if opts.width ~= nil then
        config.width = math.max(MIN_WIDTH, tonumber(opts.width) or DEFAULT_WIDTH)
    end
    if active then
        ApplyLayout(active)
        PositionActive(active)
    end
end

function UIAnnouncement.GetConfig()
    return {
        anchor = config.anchor,
        margin = config.margin,
        width = config.width,
    }
end

function UIAnnouncement.Show(opts)
    if type(opts) == "string" then
        opts = { message = opts }
    end
    opts = opts or {}
    local item = NormalizeItem(opts)
    if not item then
        pcall(common.LogError, ADDON_NAME, "announcement: title or message is required")
        return false
    end

    if opts.queue == false then
        queue = {}
        if active then
            local old = active
            active = nil
            old.timerToken = nil
            if IsValid(old.root) then
                pcall(function() old.root:DestroyWidget() end)
            end
            if type(old.item.onHide) == "function" then
                pcall(old.item.onHide, old.root, "replace")
            end
        end
    end

    if active then
        queue[#queue + 1] = item
        return true
    end
    return Present(item)
end

function UIAnnouncement.Dismiss(reason)
    if not active then return false end
    return HideActive(reason or "dismiss", false, true)
end

function UIAnnouncement.Clear(silent)
    queue = {}
    if active then
        HideActive("clear", silent == true, false)
    end
    queue = {}
end

function UIAnnouncement.Count()
    return (active and 1 or 0) + #queue
end

function UIAnnouncement.IsActive()
    return active ~= nil
end

function UIAnnouncement.Refresh()
    if active then
        ApplyLayout(active)
        PositionActive(active)
    end
end

Global("UIAnnouncement", UIAnnouncement)

-- Usage:
-- UIAnnouncement.Configure({ anchor = "top-center", margin = 36, width = 560 })
-- UIAnnouncement.Show({
--     kind = "danger", -- info | success | warning | danger (error -> danger)
--     title = Wide("Опасность"),
--     message = Wide("Лужа под ногами — отойдите!"),
--     duration = 3500, -- ms; 0 = держать до Dismiss/замены
--     queue = true,    -- false = заменить текущее и очистить очередь
--     onShow = function(root) end,
--     onHide = function(root, reason) end, -- timeout | dismiss | replace | clear
-- })
-- UIAnnouncement.Dismiss() / Clear(silent) / Count() / IsActive() / Refresh()
