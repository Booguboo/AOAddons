-- Tooltip: hover help icon / transparent hover area + floating tooltip panel.
-- Self-contained helper; copy together with Modules/Tooltip.

local GROUP = "UIRefTooltip"
local REACTION_POINTING = "ui_tooltip_pointing"
local ADDON_NAME = "UIReference"

local DEFAULT_WIDTH = 280
local MIN_WIDTH = 180
local MARGIN = 8
local DEFAULT_OFFSET = 8
local DEFAULT_DELAY = 350
local TRIGGER_PRIORITY = 500
local PRIORITY = 950
local TITLE_X = 12
local TITLE_Y = 8
local TITLE_H = 20
local TITLE_GAP = 2
local MESSAGE_X = 12
local MESSAGE_ONLY_Y = 8
local MESSAGE_BOTTOM_PAD = 8
local TEXT_INSET = 24
local LINE_HEIGHT = 16
local TITLE_ONLY_HEIGHT = 36
local HELP_SIZE = 20

local triggersById = {}   -- trigger widget id -> trigger entry
local triggersByName = {} -- trigger name -> trigger entry
local pending = nil       -- { source = trigger or nil, opts = opts }
local active = nil        -- { panel = popup, source = trigger or nil, opts = opts }
local handlerRegistered = false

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
    if not IsValid(widget) then return end
    pcall(function() widget:SetVal("value", ToWide(value or "")) end)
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
            sizeY = h or 20,
        })
    end)
end

local function Clamp(value, low, high)
    if value < low then return low end
    if value > high then return high end
    return value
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

local function GetWidgetRect(widget)
    if not IsValid(widget) then return nil end
    local params = Try(common.GetPosConverterParams)
    local rect = Try(function() return widget:GetRealRect() end)
    if type(params) ~= "table" or type(rect) ~= "table" then return nil end
    local realW = tonumber(params.realSizeX)
    local realH = tonumber(params.realSizeY)
    if not realW or not realH or realW <= 0 or realH <= 0 then return nil end
    local sx = (tonumber(params.fullVirtualSizeX) or 0) / realW
    local sy = (tonumber(params.fullVirtualSizeY) or 0) / realH
    local x1 = tonumber(rect.x1) or 0
    local y1 = tonumber(rect.y1) or 0
    local x2 = tonumber(rect.x2) or x1
    local y2 = tonumber(rect.y2) or y1
    return { x = x1 * sx, y = y1 * sy, w = (x2 - x1) * sx, h = (y2 - y1) * sy }
end

local function EstimateLines(value, innerWidth)
    local plain = ToPlain(value)
    if plain == "" then return 1 end
    local charsPerLine = math.max(10, math.floor(innerWidth / 6.4))
    local total = 0
    local start = 1
    while true do
        local nl = string.find(plain, "\n", start, true)
        local segment
        if nl then
            segment = string.sub(plain, start, nl - 1)
        else
            segment = string.sub(plain, start)
        end
        total = total + math.max(1, math.ceil(#segment / charsPerLine))
        if not nl then break end
        start = nl + 1
    end
    return math.max(1, total)
end

local function CopyOpts(opts)
    local out = {}
    if type(opts) == "table" then
        for key, value in pairs(opts) do out[key] = value end
    end
    return out
end

local function FindTrigger(widget)
    if not IsValid(widget) then return nil end
    local id = Try(function() return widget:GetId() end)
    return id and triggersById[id] or nil
end

local function CloseActive()
    if not active then return end
    local panel = active.panel
    active = nil
    if IsValid(panel) then
        pcall(function() panel:DestroyWidget() end)
    end
end

local function HideAll()
    pending = nil
    CloseActive()
end

local function PositionPopup(panel, opts, source, width, height)
    local screenW, screenH = GetScreenSize()
    local maxX = math.max(MARGIN, screenW - width - MARGIN)
    local maxY = math.max(MARGIN, screenH - height - MARGIN)

    local anchor = opts.anchor
    if not IsValid(anchor) and source then anchor = source.root end
    local rect = GetWidgetRect(anchor)
    if not rect and type(opts.rect) == "table" then
        rect = {
            x = tonumber(opts.rect.x) or 0,
            y = tonumber(opts.rect.y) or 0,
            w = tonumber(opts.rect.w) or tonumber(opts.rect.width) or 0,
            h = tonumber(opts.rect.h) or tonumber(opts.rect.height) or 0,
        }
    end
    if not rect and opts.x ~= nil and opts.y ~= nil then
        rect = { x = tonumber(opts.x) or 0, y = tonumber(opts.y) or 0, w = 0, h = 0 }
    end

    if not rect then
        local x = Clamp(math.floor((screenW - width) / 2), MARGIN, maxX)
        local y = Clamp(math.floor((screenH - height) / 2), MARGIN, maxY)
        SetPlacement(panel, x, y, width, height)
        return
    end

    local side = tostring(opts.side or "top")
    local offset = tonumber(opts.offset) or DEFAULT_OFFSET
    local x, y

    if side == "bottom" then
        x = rect.x + (rect.w - width) / 2
        y = rect.y + rect.h + offset
        if y + height > screenH - MARGIN then
            local up = rect.y - height - offset
            if up >= MARGIN then y = up end
        end
    elseif side == "left" then
        x = rect.x - width - offset
        y = rect.y + (rect.h - height) / 2
        if x < MARGIN then
            local right = rect.x + rect.w + offset
            if right + width <= screenW - MARGIN then x = right end
        end
    elseif side == "right" then
        x = rect.x + rect.w + offset
        y = rect.y + (rect.h - height) / 2
        if x + width > screenW - MARGIN then
            local left = rect.x - width - offset
            if left >= MARGIN then x = left end
        end
    else
        x = rect.x + (rect.w - width) / 2
        y = rect.y - height - offset
        if y < MARGIN then
            local down = rect.y + rect.h + offset
            if down + height <= screenH - MARGIN then y = down end
        end
    end

    x = Clamp(x, MARGIN, maxX)
    y = Clamp(y, MARGIN, maxY)
    SetPlacement(panel, x, y, width, height)
end

local function OpenPopup(opts, source)
    if type(opts) ~= "table" then return nil end
    local form = GetForm()
    if not form then return nil end
    local group = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    if not group then
        pcall(common.LogError, ADDON_NAME, "tooltip: template group UIRefTooltip not found")
        return nil
    end
    local function Desc(templateName)
        return Try(function() return group:GetWidget(templateName) end)
    end
    local popupDesc = Desc("TooltipPopup")
    local titleDesc = Desc("TooltipTitle")
    local messageDesc = Desc("TooltipMessage")
    if not (popupDesc and titleDesc and messageDesc) then
        pcall(common.LogError, ADDON_NAME, "tooltip: required templates are missing")
        return nil
    end

    local hasTitle = HasText(opts.title)
    local hasMessage = HasText(opts.message)
    if not hasTitle and not hasMessage then return nil end

    local width = math.max(MIN_WIDTH, tonumber(opts.width) or DEFAULT_WIDTH)
    local innerW = width - TEXT_INSET
    local height = tonumber(opts.height)
    if height then
        height = math.max(32, height)
    elseif hasMessage then
        local lines = EstimateLines(opts.message, innerW)
        local msgY = hasTitle and (TITLE_Y + TITLE_H + TITLE_GAP) or MESSAGE_ONLY_Y
        local msgH = math.max(18, lines * LINE_HEIGHT)
        height = msgY + msgH + MESSAGE_BOTTOM_PAD
    else
        height = TITLE_ONLY_HEIGHT
    end

    local panel = Try(function() return form:CreateChildByDesc(popupDesc) end)
    if not panel then return nil end
    pcall(function() panel:SetName(opts.name or "UITooltip") end)
    pcall(function() panel:SetPriority(tonumber(opts.priority) or PRIORITY) end)
    pcall(function() panel:Show(true) end)

    local titleWidget = Try(function() return form:CreateChildByDesc(titleDesc) end)
    local messageWidget = Try(function() return form:CreateChildByDesc(messageDesc) end)
    if not (titleWidget and messageWidget) then
        if IsValid(titleWidget) then pcall(function() titleWidget:DestroyWidget() end) end
        if IsValid(messageWidget) then pcall(function() messageWidget:DestroyWidget() end) end
        pcall(function() panel:DestroyWidget() end)
        return nil
    end
    pcall(function() panel:AddChild(titleWidget) end)
    pcall(function() panel:AddChild(messageWidget) end)
    pcall(function() titleWidget:SetName("TooltipTitle") end)
    pcall(function() messageWidget:SetName("TooltipMessage") end)
    pcall(function() titleWidget:SetPriority(5) end)
    pcall(function() messageWidget:SetPriority(5) end)
    pcall(function() titleWidget:Show(hasTitle) end)
    pcall(function() messageWidget:Show(hasMessage) end)

    SetPlacement(titleWidget, TITLE_X, TITLE_Y, math.max(40, innerW), TITLE_H)
    SetText(titleWidget, opts.title)
    local msgY = hasTitle and (TITLE_Y + TITLE_H + TITLE_GAP) or MESSAGE_ONLY_Y
    SetPlacement(messageWidget, MESSAGE_X, msgY, math.max(40, innerW), math.max(16, height - msgY - MESSAGE_BOTTOM_PAD))
    SetText(messageWidget, opts.message)

    PositionPopup(panel, opts, source, width, height)
    pcall(function() panel:Show(true) end)
    active = { panel = panel, source = source, opts = opts, width = width, height = height }
    return panel
end

local function ShowInternal(opts, source)
    HideAll()
    local delay = tonumber(opts.delay)
    if delay == nil then
        delay = source and DEFAULT_DELAY or 0
    end
    if delay < 0 then delay = 0 end
    if delay > 0 then
        local record = { source = source, opts = opts }
        pending = record
        local ok = pcall(common.DelayedCall, delay, function()
            if pending ~= record then return end
            pending = nil
            OpenPopup(record.opts, record.source)
        end)
        if not ok then
            pending = nil
            pcall(common.LogError, ADDON_NAME, "tooltip: DelayedCall failed")
        end
    else
        OpenPopup(opts, source)
    end
end

local UITooltip = {}

function UITooltip.Show(opts)
    if type(opts) ~= "table" then return end
    ShowInternal(opts, nil)
end

function UITooltip.Hide()
    HideAll()
end

function UITooltip.IsVisible()
    return active ~= nil
end

function UITooltip.CreateHelp(parent, name, x, y, opts)
    local form = GetForm()
    if not form then return nil end
    local group = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    local desc = group and Try(function() return group:GetWidget("TooltipHelp") end)
    if not desc then return nil end
    local root = Try(function() return form:CreateChildByDesc(desc) end)
    if not root then return nil end
    if parent then pcall(function() parent:AddChild(root) end) end
    pcall(function() root:SetName(name) end)
    pcall(function() root:SetPriority(tonumber(opts and opts.priority) or TRIGGER_PRIORITY) end)
    SetPlacement(root, x or 0, y or 0, HELP_SIZE, HELP_SIZE)
    pcall(function() root:Show(true) end)
    local rootId = Try(function() return root:GetId() end)
    if not rootId then
        pcall(function() root:DestroyWidget() end)
        return nil
    end
    local copy = CopyOpts(opts)
    local glyph = Child(root, "TooltipHelpGlyph")
    SetText(glyph, copy.glyph or "?")
    local entry = { id = rootId, root = root, name = name, kind = "help", opts = copy }
    triggersById[rootId] = entry
    triggersByName[name] = entry
    return root
end

function UITooltip.CreateArea(parent, name, x, y, width, height, opts)
    local form = GetForm()
    if not form then return nil end
    local group = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    local desc = group and Try(function() return group:GetWidget("TooltipArea") end)
    if not desc then return nil end
    local root = Try(function() return form:CreateChildByDesc(desc) end)
    if not root then return nil end
    if parent then pcall(function() parent:AddChild(root) end) end
    pcall(function() root:SetName(name) end)
    pcall(function() root:SetPriority(tonumber(opts and opts.priority) or TRIGGER_PRIORITY) end)
    SetPlacement(root, x or 0, y or 0, math.max(8, tonumber(width) or 32), math.max(8, tonumber(height) or 32))
    pcall(function() root:Show(true) end)
    local rootId = Try(function() return root:GetId() end)
    if not rootId then
        pcall(function() root:DestroyWidget() end)
        return nil
    end
    local entry = { id = rootId, root = root, name = name, kind = "area", opts = CopyOpts(opts) }
    triggersById[rootId] = entry
    triggersByName[name] = entry
    return root
end

function UITooltip.SetContent(handle, opts)
    local entry = FindTrigger(handle)
    if not entry or type(opts) ~= "table" then return false end
    for key, value in pairs(opts) do
        entry.opts[key] = value
    end
    if entry.kind == "help" and opts.glyph ~= nil then
        SetText(Child(entry.root, "TooltipHelpGlyph"), opts.glyph)
    end
    if active and active.source == entry then
        CloseActive()
        OpenPopup(entry.opts, entry)
    end
    return true
end

function UITooltip.Destroy(handle)
    local entry = FindTrigger(handle)
    if not entry then return end
    if pending and pending.source == entry then pending = nil end
    if active and active.source == entry then CloseActive() end
    triggersById[entry.id] = nil
    if entry.name then triggersByName[entry.name] = nil end
    if IsValid(entry.root) then
        pcall(function() entry.root:DestroyWidget() end)
    end
end

local function OnPointing(params)
    if type(params) ~= "table" then return end
    local widget = params.widget
    local entry = FindTrigger(widget)
    if not entry and type(params.sender) == "string" then
        entry = triggersByName[params.sender]
    end
    if not entry then return end

    if params.active == true then
        if active and active.source == entry then return end
        if pending and pending.source == entry then return end
        ShowInternal(entry.opts, entry)
    else
        if pending and pending.source == entry then pending = nil end
        if active and active.source == entry then CloseActive() end
    end
end

if not handlerRegistered then
    handlerRegistered = true
    pcall(common.RegisterReactionHandler, OnPointing, REACTION_POINTING)
end

Global("UITooltip", UITooltip)

-- Usage:
-- local help = UITooltip.CreateHelp(parent, "HelpButton", 24, 24, {
--     title = Wide("Подсказка"),
--     message = Wide("Короткий текст подсказки."),
--     side = "top",      -- top | bottom | left | right
--     delay = 350,       -- ms
--     width = 280,
-- })
-- local area = UITooltip.CreateArea(parent, "HoverArea", 24, 80, 200, 40, {
--     title = Wide("Зона"),
--     message = Wide("Наведите курсор на зону."),
--     side = "bottom",
-- })
-- UITooltip.SetContent(help, { title = Wide("Новое имя"), message = Wide("Новый текст.") })
-- UITooltip.Show({ anchor = someWidget, title = Wide("..."), message = Wide("...") })
-- UITooltip.Hide() / IsVisible() / Destroy(handle)
