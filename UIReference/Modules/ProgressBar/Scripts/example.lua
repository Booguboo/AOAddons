-- ProgressBar: labeled horizontal progress bar with status fill and smooth resize.
-- Self-contained helper; copy together with Modules/ProgressBar.

local GROUP = "UIRefProgressBar"
local ADDON_NAME = "UIReference"

local DEFAULT_WIDTH = 360
local MIN_WIDTH = 120
local ROOT_HEIGHT = 56
local LABEL_Y = 0
local LABEL_H = 22
local VALUE_W = 80
local LABEL_VALUE_GAP = 6
local TRACK_Y = 28
local TRACK_H = 28
local FILL_INSET = 3
local FILL_Y = TRACK_Y + FILL_INSET
local FILL_H = TRACK_H - FILL_INSET * 2
local DISABLED_FADE = 0.4
local DEFAULT_ANIMATE_MS = 180

local LABEL_FORMAT = '<html fontname="AllodsSystem" fontsize="14" color="0xffe8f6ff" outline="1" outlinecolor="0xff05080c" aligny="middle" alignx="left"><r name="value"/></html>'
local LABEL_DISABLED_FORMAT = '<html fontname="AllodsSystem" fontsize="14" color="0xff7f95aa" outline="1" outlinecolor="0xff05080c" aligny="middle" alignx="left"><r name="value"/></html>'
local VALUE_FORMAT = '<html fontname="AllodsSystem" fontsize="14" color="0xffffdc7a" outline="1" outlinecolor="0xff05080c" aligny="middle" alignx="right"><r name="value"/></html>'
local VALUE_DISABLED_FORMAT = '<html fontname="AllodsSystem" fontsize="14" color="0xff7f95aa" outline="1" outlinecolor="0xff05080c" aligny="middle" alignx="right"><r name="value"/></html>'

local STATUS_ALIASES = {
    info = "info",
    success = "success",
    warning = "warning",
    warn = "warning",
    danger = "danger",
    error = "danger",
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
            sizeY = h or LABEL_H,
        })
    end)
end

local function Clamp(value, low, high)
    if value < low then return low end
    if value > high then return high end
    return value
end

local function NormalizeStatus(value, fallback)
    local key = string.lower(tostring(value or ""))
    return STATUS_ALIASES[key] or fallback or "info"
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

local function ApplyFormats(entry)
    if IsValid(entry.labelWidget) then
        pcall(function()
            entry.labelWidget:SetFormat(ToWide(entry.disabled and LABEL_DISABLED_FORMAT or LABEL_FORMAT))
        end)
    end
    if IsValid(entry.valueWidget) then
        pcall(function()
            entry.valueWidget:SetFormat(ToWide(entry.disabled and VALUE_DISABLED_FORMAT or VALUE_FORMAT))
        end)
    end
    local fade = entry.disabled and DISABLED_FADE or 1
    if IsValid(entry.trackWidget) then
        pcall(function() entry.trackWidget:SetFade(fade) end)
    end
    for _, fill in pairs(entry.fills) do
        if IsValid(fill) then
            pcall(function() fill:SetFade(fade) end)
        end
    end
end

local function FormatValue(entry)
    if type(entry.formatter) == "function" then
        local ok, result = pcall(entry.formatter, entry.value, entry.percent, entry)
        if ok and result ~= nil then return result end
    end
    if entry.showPercent then
        return string.format("%.0f%%", entry.percent * 100)
    end
    local base
    if entry.decimals > 0 then
        base = string.format("%." .. tostring(entry.decimals) .. "f", entry.value)
    else
        base = string.format("%.0f", entry.value)
    end
    return base .. (entry.suffix or "")
end

local function UpdateValueText(entry)
    if entry.showValue then
        SetText(entry.valueWidget, FormatValue(entry))
    end
end

local function ComputeFillWidth(entry)
    local innerW = math.max(1, entry.width - FILL_INSET * 2)
    local width = math.floor(innerW * entry.percent + 0.5)
    if entry.percent > 0 and width < 1 then width = 1 end
    return Clamp(width, 0, innerW)
end

local function ApplyFill(entry, animate)
    local targetW = ComputeFillWidth(entry)
    local active = entry.fills[entry.status]

    for _, fill in pairs(entry.fills) do
        if fill ~= active and IsValid(fill) then
            pcall(function() fill:FinishResizeEffect() end)
            pcall(function() fill:Show(false) end)
        end
    end
    if not IsValid(active) then
        entry.visibleFill = nil
        return
    end

    local sameFill = entry.visibleFill == active
    pcall(function() active:FinishResizeEffect() end)

    if targetW <= 0 then
        pcall(function() active:Show(false) end)
        SetPlacement(active, FILL_INSET, FILL_Y, 1, FILL_H)
        return
    end

    pcall(function() active:Show(true) end)
    if animate and sameFill and entry.animateMs > 0 then
        local ok = pcall(function()
            active:PlayResizeEffect(nil, { sizeX = targetW }, entry.animateMs, EA_MONOTONOUS_INCREASE)
        end)
        if not ok then
            SetPlacement(active, FILL_INSET, FILL_Y, targetW, FILL_H)
        end
    else
        SetPlacement(active, FILL_INSET, FILL_Y, targetW, FILL_H)
    end
    entry.visibleFill = active
end

local function ResolveAnimate(entry, animate)
    if animate == nil then return entry.animate == true end
    return animate == true
end

local UIProgressBar = {}

function UIProgressBar.Create(parent, name, x, y, width, opts)
    opts = opts or {}
    local form = rawget(_G, "mainForm") or Try(common.GetAddonMainForm, ADDON_NAME)
    if not form then return nil end
    local group = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    if not group then
        pcall(common.LogError, ADDON_NAME, "progressbar: template group UIRefProgressBar not found")
        return nil
    end
    local function Desc(templateName)
        return Try(function() return group:GetWidget(templateName) end)
    end

    local descs = {
        root = Desc("ProgressRoot"),
        label = Desc("ProgressLabel"),
        value = Desc("ProgressValue"),
        track = Desc("ProgressTrack"),
        fillInfo = Desc("ProgressFillInfo"),
        fillSuccess = Desc("ProgressFillSuccess"),
        fillWarning = Desc("ProgressFillWarning"),
        fillDanger = Desc("ProgressFillDanger"),
    }
    if not (descs.root and descs.label and descs.value and descs.track
        and descs.fillInfo and descs.fillSuccess and descs.fillWarning and descs.fillDanger) then
        pcall(common.LogError, ADDON_NAME, "progressbar: required templates are missing")
        return nil
    end

    local w = math.max(MIN_WIDTH, tonumber(width) or DEFAULT_WIDTH)
    local root = Try(function() return form:CreateChildByDesc(descs.root) end)
    if not root then return nil end
    if parent then pcall(function() parent:AddChild(root) end) end
    pcall(function() root:SetName(name) end)
    pcall(function() root:SetPriority(tonumber(opts.priority) or 10) end)
    SetPlacement(root, x or 0, y or 0, w, ROOT_HEIGHT)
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
        return widget
    end

    local labelWidget = CreatePart(descs.label, "Label", 5)
    local valueWidget = CreatePart(descs.value, "Value", 5)
    local trackWidget = CreatePart(descs.track, "Track", 1)
    local fills = {
        info = CreatePart(descs.fillInfo, "FillInfo", 2),
        success = CreatePart(descs.fillSuccess, "FillSuccess", 2),
        warning = CreatePart(descs.fillWarning, "FillWarning", 2),
        danger = CreatePart(descs.fillDanger, "FillDanger", 2),
    }
    if not (labelWidget and valueWidget and trackWidget
        and fills.info and fills.success and fills.warning and fills.danger) then
        pcall(function() root:DestroyWidget() end)
        return nil
    end

    local showValue = opts.showValue ~= false
    local labelW = showValue and math.max(20, w - VALUE_W - LABEL_VALUE_GAP) or w
    SetPlacement(labelWidget, 0, LABEL_Y, labelW, LABEL_H)
    SetPlacement(valueWidget, w - VALUE_W, LABEL_Y, VALUE_W, LABEL_H)
    SetPlacement(trackWidget, 0, TRACK_Y, w, TRACK_H)
    pcall(function() labelWidget:Show(true) end)
    pcall(function() valueWidget:Show(showValue) end)
    pcall(function() trackWidget:Show(true) end)
    for _, fill in pairs(fills) do
        SetPlacement(fill, FILL_INSET, FILL_Y, 1, FILL_H)
        pcall(function() fill:Show(false) end)
    end

    local minValue = tonumber(opts.min) or 0
    local maxValue = tonumber(opts.max) or 100
    if maxValue <= minValue then maxValue = minValue + 1 end
    local initialValue = Clamp(tonumber(opts.value) or minValue, minValue, maxValue)
    local percent = (initialValue - minValue) / (maxValue - minValue)

    local entry = {
        id = rootId,
        root = root,
        form = form,
        name = name,
        x = x or 0,
        y = y or 0,
        width = w,
        min = minValue,
        max = maxValue,
        value = initialValue,
        percent = percent,
        status = NormalizeStatus(opts.status, "info"),
        fills = fills,
        fillIds = {},
        trackWidget = trackWidget,
        labelWidget = labelWidget,
        valueWidget = valueWidget,
        visibleFill = nil,
        disabled = opts.disabled == true,
        showValue = showValue,
        showPercent = opts.showPercent ~= false,
        decimals = math.max(0, math.min(4, math.floor(tonumber(opts.decimals) or 0))),
        suffix = opts.suffix or "",
        formatter = type(opts.format) == "function" and opts.format or nil,
        animate = opts.animate ~= false,
        animateMs = math.max(0, tonumber(opts.animateMs) or DEFAULT_ANIMATE_MS),
        onChange = type(opts.onChange) == "function" and opts.onChange or nil,
    }
    entries[rootId] = entry

    SetText(labelWidget, opts.label or "")
    ApplyFormats(entry)
    UpdateValueText(entry)
    ApplyFill(entry, false)
    return root
end

function UIProgressBar.GetValue(root)
    local entry = EnsureEntry(root)
    return entry and entry.value or nil
end

function UIProgressBar.GetPercent(root)
    local entry = EnsureEntry(root)
    return entry and entry.percent or nil
end

function UIProgressBar.GetRange(root)
    local entry = EnsureEntry(root)
    if not entry then return nil end
    return { min = entry.min, max = entry.max }
end

function UIProgressBar.SetValue(root, value, animate)
    local entry = EnsureEntry(root)
    if not entry then return nil end
    local numeric = tonumber(value)
    if numeric == nil then return entry.value end
    numeric = Clamp(numeric, entry.min, entry.max)
    local percent = (numeric - entry.min) / (entry.max - entry.min)
    local changed = numeric ~= entry.value or percent ~= entry.percent
    entry.value = numeric
    entry.percent = percent
    UpdateValueText(entry)
    ApplyFill(entry, ResolveAnimate(entry, animate))
    if changed and type(entry.onChange) == "function" then
        pcall(entry.onChange, entry.root, entry.value, entry.percent)
    end
    return entry.value
end

function UIProgressBar.SetRange(root, minValue, maxValue)
    local entry = EnsureEntry(root)
    if not entry then return false end
    local minV = tonumber(minValue) or entry.min
    local maxV = tonumber(maxValue) or entry.max
    if maxV <= minV then maxV = minV + 1 end
    entry.min = minV
    entry.max = maxV
    entry.value = Clamp(entry.value, entry.min, entry.max)
    entry.percent = (entry.value - entry.min) / (entry.max - entry.min)
    UpdateValueText(entry)
    ApplyFill(entry, false)
    return true
end

function UIProgressBar.SetLabel(root, text)
    local entry = EnsureEntry(root)
    if not entry then return false end
    SetText(entry.labelWidget, text or "")
    return true
end

function UIProgressBar.SetSuffix(root, suffix)
    local entry = EnsureEntry(root)
    if not entry then return false end
    entry.suffix = suffix or ""
    UpdateValueText(entry)
    return true
end

function UIProgressBar.SetStatus(root, status)
    local entry = EnsureEntry(root)
    if not entry then return false end
    local newStatus = NormalizeStatus(status, entry.status)
    if newStatus == entry.status then return true end
    entry.status = newStatus
    ApplyFill(entry, ResolveAnimate(entry, true))
    return true
end

function UIProgressBar.SetEnabled(root, enabled)
    local entry = EnsureEntry(root)
    if not entry then return false end
    entry.disabled = enabled == false
    ApplyFormats(entry)
    return true
end

function UIProgressBar.IsEnabled(root)
    local entry = EnsureEntry(root)
    return entry ~= nil and entry.disabled ~= true
end

function UIProgressBar.Refresh(root)
    local entry = EnsureEntry(root)
    if not entry then return end
    ApplyFormats(entry)
    UpdateValueText(entry)
    ApplyFill(entry, false)
end

function UIProgressBar.Destroy(root)
    local entry = EnsureEntry(root)
    if not entry then return end
    entries[entry.id] = nil
    if IsValid(entry.root) then
        pcall(function() entry.root:DestroyWidget() end)
    end
end

Global("UIProgressBar", UIProgressBar)

-- Usage:
-- local progress = UIProgressBar.Create(parent, "LoadProgress", 16, 16, 360, {
--     label = Wide("Загрузка"),
--     value = 65,
--     min = 0,
--     max = 100,
--     status = "info",          -- info | success | warning | danger
--     animate = true,
--     animateMs = 180,
--     disabled = false,
--     showPercent = true,       -- false: отображать value + decimals + suffix
--     suffix = "%",
--     onChange = function(root, value, percent) end,
-- })
-- UIProgressBar.SetValue(progress, 80)         -- плавно
-- UIProgressBar.SetValue(progress, 100, false) -- сразу
-- UIProgressBar.SetStatus(progress, "success")
-- UIProgressBar.SetLabel(progress, Wide("Готово"))
-- UIProgressBar.SetEnabled(progress, false)
-- UIProgressBar.GetValue / GetPercent / GetRange / SetRange / SetSuffix / IsEnabled / Refresh / Destroy
