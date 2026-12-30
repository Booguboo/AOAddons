-- Badge: click-through counter / dot / text label with optional anchor to a widget.
-- Self-contained helper; copy together with Modules/Badge.

local GROUP = "IrkallaFarmerBadge"
local ADDON_NAME = "IrkallaFarmer"

local CHIP_HEIGHT = 18
local DOT_SIZE = 10
local MIN_WIDTH = 18
local TEXT_PAD = 10
local CHAR_WIDTH = 7.0
local DEFAULT_MAX = 99
local DEFAULT_PRIORITY = 840
local CORNER_OVERLAP_X = 6

local TEXT_LIGHT_FORMAT = '<html fontname="AllodsSystem" fontsize="12" color="0xfff4f8ff" aligny="middle" alignx="center"><r name="value"/></html>'
local TEXT_DARK_FORMAT = '<html fontname="AllodsSystem" fontsize="12" color="0xff061218" aligny="middle" alignx="center"><r name="value"/></html>'

local KINDS = { "neutral", "info", "success", "warning", "danger" }
local KIND_SUFFIX = {
    neutral = "Neutral",
    info = "Info",
    success = "Success",
    warning = "Warning",
    danger = "Danger",
}
local KIND_ALIASES = {
    neutral = "neutral",
    default = "neutral",
    gray = "neutral",
    grey = "neutral",
    info = "info",
    success = "success",
    ok = "success",
    warning = "warning",
    warn = "warning",
    danger = "danger",
    error = "danger",
}
local CORNER_ALIASES = {
    ["top-right"] = "top-right",
    tr = "top-right",
    right = "top-right",
    ["top-left"] = "top-left",
    tl = "top-left",
    left = "top-left",
    ["bottom-right"] = "bottom-right",
    br = "bottom-right",
    ["bottom-left"] = "bottom-left",
    bl = "bottom-left",
}

local entries = {} -- root widget id -> entry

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
            sizeX = w or MIN_WIDTH,
            sizeY = h or CHIP_HEIGHT,
        })
    end)
end

local function Clamp(value, low, high)
    if value < low then return low end
    if value > high then return high end
    return value
end

local function NormalizeKind(value, fallback)
    local key = string.lower(tostring(value or ""))
    return KIND_ALIASES[key] or fallback or "neutral"
end

local function NormalizeCorner(value, fallback)
    local key = string.lower(tostring(value or ""))
    return CORNER_ALIASES[key] or fallback or "top-right"
end

local function CopyOpts(opts)
    local out = {}
    if type(opts) == "table" then
        for key, value in pairs(opts) do out[key] = value end
    end
    return out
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

local function GetWidgetVirtualRect(widget)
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

local function GetLocalRect(target, parent)
    if not IsValid(target) or not IsValid(parent) then return nil end
    local targetParent = Try(function() return target:GetParent() end)
    if targetParent == parent then
        local placement = Try(function() return target:GetPlacementPlain() end)
        if type(placement) == "table" then
            local w = tonumber(placement.sizeX) or 0
            local h = tonumber(placement.sizeY) or 0
            if w > 0 and h > 0 then
                return {
                    x = tonumber(placement.posX) or 0,
                    y = tonumber(placement.posY) or 0,
                    w = w,
                    h = h,
                }
            end
        end
    end
    local targetRect = GetWidgetVirtualRect(target)
    local parentRect = GetWidgetVirtualRect(parent)
    if targetRect and parentRect then
        return {
            x = targetRect.x - parentRect.x,
            y = targetRect.y - parentRect.y,
            w = targetRect.w,
            h = targetRect.h,
        }
    end
    return nil
end

local function EnsureEntry(root)
    if not IsValid(root) then return nil end
    local id = Try(function() return root:GetId() end)
    if not id then return nil end
    local entry = entries[id]
    if not entry or entry.root ~= root or not IsValid(entry.root) then
        return nil
    end
    return entry
end

local function ComputeDisplay(entry)
    if entry.mode == "dot" then return "" end
    if entry.mode == "text" then return entry.text or "" end
    local count = math.max(0, math.floor(tonumber(entry.count) or 0))
    if count > entry.max then return tostring(entry.max) .. "+" end
    return tostring(count)
end

local function ComputeVisible(entry)
    if entry.hidden then return false end
    if entry.mode == "dot" then return true end
    if entry.mode == "text" then return ToPlain(entry.text or "") ~= "" end
    return (tonumber(entry.count) or 0) > 0 or entry.showZero == true
end

local function ComputeSize(entry, display)
    if entry.mode == "dot" then return DOT_SIZE, DOT_SIZE end
    local plain = ToPlain(display)
    local width = math.max(MIN_WIDTH, math.ceil(#plain * CHAR_WIDTH + TEXT_PAD))
    return width, CHIP_HEIGHT
end

local function ComputePosition(entry, width, height)
    if entry.anchor and IsValid(entry.anchor) then
        local rect
        if entry.isScreenRoot then
            rect = GetWidgetVirtualRect(entry.anchor)
        else
            rect = GetLocalRect(entry.anchor, entry.parentWidget)
        end
        if rect then
            local x, y
            local corner = entry.corner
            if corner == "top-left" then
                x = rect.x - CORNER_OVERLAP_X
                y = rect.y - height / 2
            elseif corner == "bottom-right" then
                x = rect.x + rect.w - width + CORNER_OVERLAP_X
                y = rect.y + rect.h - height / 2
            elseif corner == "bottom-left" then
                x = rect.x - CORNER_OVERLAP_X
                y = rect.y + rect.h - height / 2
            else
                x = rect.x + rect.w - width + CORNER_OVERLAP_X
                y = rect.y - height / 2
            end
            x = x + entry.offsetX
            y = y + entry.offsetY
            if entry.isScreenRoot then
                local screenW, screenH = GetScreenSize()
                x = Clamp(x, 0, math.max(0, screenW - width))
                y = Clamp(y, 0, math.max(0, screenH - height))
            end
            return math.floor(x + 0.5), math.floor(y + 0.5)
        end
    end
    return math.floor((entry.x or 0) + 0.5), math.floor((entry.y or 0) + 0.5)
end

local function Apply(entry)
    local display = ComputeDisplay(entry)
    local visible = ComputeVisible(entry)
    local width, height = ComputeSize(entry, display)
    local x, y = ComputePosition(entry, width, height)
    entry.width = width
    entry.height = height
    entry.visible = visible

    SetPlacement(entry.root, x, y, width, height)
    pcall(function() entry.root:Show(visible) end)

    for kind, panel in pairs(entry.bgPanels) do
        local show = visible and entry.mode ~= "dot" and kind == entry.kind
        if show then SetPlacement(panel, 0, 0, width, height) end
        if IsValid(panel) then pcall(function() panel:Show(show) end) end
    end

    for kind, panel in pairs(entry.dotPanels) do
        local show = visible and entry.mode == "dot" and kind == entry.kind
        if show then SetPlacement(panel, 0, 0, DOT_SIZE, DOT_SIZE) end
        if IsValid(panel) then pcall(function() panel:Show(show) end) end
    end

    local showLabel = visible and entry.mode ~= "dot"
    if IsValid(entry.labelWidget) then
        if showLabel then
            SetPlacement(entry.labelWidget, 0, 0, width, height)
            SetText(entry.labelWidget, display)
            local format = entry.kind == "neutral" and TEXT_LIGHT_FORMAT or TEXT_DARK_FORMAT
            pcall(function() entry.labelWidget:SetFormat(ToWide(format)) end)
        end
        pcall(function() entry.labelWidget:Show(showLabel) end)
    end
end

local UIBadge = {}

function UIBadge.Create(parent, name, x, y, opts)
    opts = opts or {}
    local form = GetForm()
    if not form then return nil end
    local group = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    if not group then
        pcall(common.LogError, ADDON_NAME, "badge: template group " .. GROUP .. " not found")
        return nil
    end
    local function Desc(templateName)
        return Try(function() return group:GetWidget(templateName) end)
    end

    local descs = {
        root = Desc("BadgeRoot"),
        label = Desc("BadgeLabel"),
        bgPanels = {},
        dotPanels = {},
    }
    for _, kind in ipairs(KINDS) do
        local suffix = KIND_SUFFIX[kind]
        descs.bgPanels[kind] = Desc("BadgeBg" .. suffix)
        descs.dotPanels[kind] = Desc("BadgeDot" .. suffix)
    end
    if not (descs.root and descs.label) then
        pcall(common.LogError, ADDON_NAME, "badge: required templates are missing")
        return nil
    end
    for _, kind in ipairs(KINDS) do
        if not (descs.bgPanels[kind] and descs.dotPanels[kind]) then
            pcall(common.LogError, ADDON_NAME, "badge: status templates are missing")
            return nil
        end
    end

    local mode = opts.mode
    if mode == nil then
        if opts.dot == true then
            mode = "dot"
        elseif opts.text ~= nil and opts.count == nil and opts.value == nil then
            mode = "text"
        else
            mode = "count"
        end
    end
    if mode ~= "count" and mode ~= "dot" and mode ~= "text" then mode = "count" end

    local root = Try(function() return form:CreateChildByDesc(descs.root) end)
    if not root then return nil end
    if parent then pcall(function() parent:AddChild(root) end) end
    pcall(function() root:SetName(name) end)
    pcall(function() root:SetPriority(tonumber(opts.priority) or DEFAULT_PRIORITY) end)
    SetPlacement(root, x or 0, y or 0, MIN_WIDTH, CHIP_HEIGHT)
    pcall(function() root:Show(true) end)

    local rootId = Try(function() return root:GetId() end)
    if not rootId then
        pcall(function() root:DestroyWidget() end)
        return nil
    end

    local function CreatePart(desc, partName, priority)
        local widget = Try(function() return form:CreateChildByDesc(desc) end)
        if not widget then return nil end
        pcall(function() root:AddChild(widget) end)
        pcall(function() widget:SetName(name .. partName) end)
        if priority then pcall(function() widget:SetPriority(priority) end) end
        pcall(function() widget:Show(false) end)
        return widget
    end

    local labelWidget = CreatePart(descs.label, "Label", 5)
    if not labelWidget then
        pcall(function() root:DestroyWidget() end)
        return nil
    end

    local bgPanels = {}
    local dotPanels = {}
    for _, kind in ipairs(KINDS) do
        local suffix = KIND_SUFFIX[kind]
        local bg = CreatePart(descs.bgPanels[kind], "Bg" .. suffix, 1)
        local dot = CreatePart(descs.dotPanels[kind], "Dot" .. suffix, 1)
        if not (bg and dot) then
            pcall(function() root:DestroyWidget() end)
            return nil
        end
        bgPanels[kind] = bg
        dotPanels[kind] = dot
    end

    local offsetX = tonumber(opts.offsetX) or 0
    local offsetY = tonumber(opts.offsetY) or 0
    if type(opts.offset) == "table" then
        offsetX = tonumber(opts.offset.x) or offsetX
        offsetY = tonumber(opts.offset.y) or offsetY
    end

    local anchor = opts.anchor
    if anchor ~= nil and not IsValid(anchor) then anchor = nil end

    local entry = {
        id = rootId,
        root = root,
        form = form,
        name = name,
        parentWidget = parent or form,
        isScreenRoot = (parent == nil) or (parent == form),
        x = x or 0,
        y = y or 0,
        mode = mode,
        kind = NormalizeKind(opts.kind, "neutral"),
        count = math.max(0, math.floor(tonumber(opts.count or opts.value) or 0)),
        max = math.max(1, math.floor(tonumber(opts.max) or DEFAULT_MAX)),
        text = opts.text or "",
        showZero = opts.showZero == true,
        hidden = opts.visible == false,
        anchor = anchor,
        corner = NormalizeCorner(opts.corner, "top-right"),
        offsetX = offsetX,
        offsetY = offsetY,
        bgPanels = bgPanels,
        dotPanels = dotPanels,
        labelWidget = labelWidget,
        width = MIN_WIDTH,
        height = CHIP_HEIGHT,
        visible = false,
    }
    entries[rootId] = entry
    Apply(entry)
    return root
end

function UIBadge.Attach(target, opts)
    if not IsValid(target) then return nil end
    local copy = CopyOpts(opts)
    if copy.name == nil then
        local targetId = Try(function() return target:GetId() end)
        copy.name = "UIBadge_" .. tostring(targetId or "Target")
    end
    copy.anchor = target
    local parent = copy.parent
    local x = tonumber(copy.x) or 0
    local y = tonumber(copy.y) or 0
    return UIBadge.Create(parent, copy.name, x, y, copy)
end

function UIBadge.SetCount(root, count)
    local entry = EnsureEntry(root)
    if not entry then return nil end
    entry.mode = "count"
    entry.count = math.max(0, math.floor(tonumber(count) or 0))
    Apply(entry)
    return entry.count
end

function UIBadge.SetMax(root, max)
    local entry = EnsureEntry(root)
    if not entry then return false end
    entry.max = math.max(1, math.floor(tonumber(max) or entry.max))
    Apply(entry)
    return true
end

function UIBadge.SetText(root, text)
    local entry = EnsureEntry(root)
    if not entry then return false end
    entry.mode = "text"
    entry.text = text or ""
    Apply(entry)
    return true
end

function UIBadge.SetMode(root, mode)
    local entry = EnsureEntry(root)
    if not entry then return false end
    if mode ~= "count" and mode ~= "dot" and mode ~= "text" then return false end
    entry.mode = mode
    Apply(entry)
    return true
end

function UIBadge.SetDot(root, dot)
    local entry = EnsureEntry(root)
    if not entry then return false end
    if dot == false then
        if entry.mode == "dot" then entry.mode = "count" end
    else
        entry.mode = "dot"
    end
    Apply(entry)
    return true
end

function UIBadge.SetKind(root, kind)
    local entry = EnsureEntry(root)
    if not entry then return false end
    entry.kind = NormalizeKind(kind, entry.kind)
    Apply(entry)
    return true
end

function UIBadge.SetVisible(root, visible)
    local entry = EnsureEntry(root)
    if not entry then return false end
    entry.hidden = visible == false
    Apply(entry)
    return true
end

function UIBadge.IsVisible(root)
    local entry = EnsureEntry(root)
    return entry ~= nil and entry.visible == true
end

function UIBadge.SetAnchor(root, target)
    local entry = EnsureEntry(root)
    if not entry then return false end
    entry.anchor = IsValid(target) and target or nil
    Apply(entry)
    return true
end

function UIBadge.SetCorner(root, corner)
    local entry = EnsureEntry(root)
    if not entry then return false end
    entry.corner = NormalizeCorner(corner, entry.corner)
    Apply(entry)
    return true
end

function UIBadge.SetOffset(root, offsetX, offsetY)
    local entry = EnsureEntry(root)
    if not entry then return false end
    entry.offsetX = tonumber(offsetX) or 0
    entry.offsetY = tonumber(offsetY) or 0
    Apply(entry)
    return true
end

function UIBadge.GetSize(root)
    local entry = EnsureEntry(root)
    if not entry then return nil end
    return entry.width, entry.height
end

function UIBadge.Reposition(root)
    local entry = EnsureEntry(root)
    if not entry then return end
    Apply(entry)
end

function UIBadge.Refresh(root)
    local entry = EnsureEntry(root)
    if not entry then return end
    Apply(entry)
end

function UIBadge.Destroy(root)
    local entry = EnsureEntry(root)
    if not entry then return end
    entries[entry.id] = nil
    if IsValid(entry.root) then
        pcall(function() entry.root:DestroyWidget() end)
    end
end

Global("UIBadge", UIBadge)

-- Usage:
-- local badge = UIBadge.Attach(iconButton, {
--     count = 5,
--     max = 99,                 -- 120 -> "99+"
--     kind = "info",            -- neutral | info | success | warning | danger
--     corner = "top-right",     -- top-left | top-right | bottom-left | bottom-right
--     offsetX = 0, offsetY = 0,
--     priority = 840,
-- })
-- UIBadge.SetCount(badge, 120)
-- UIBadge.SetKind(badge, "danger")
-- UIBadge.SetText(badge, Wide("NEW"))
-- UIBadge.SetDot(badge, true)
-- UIBadge.SetVisible(badge, false)
--
-- Attach creates a screen-level badge on mainForm; pass parent = someCard to anchor inside that container:
-- local localBadge = UIBadge.Attach(cardButton, { parent = card, count = 3, kind = "success" })
-- UIBadge.Reposition(badge) -- call after the target/parent moves or resizes
