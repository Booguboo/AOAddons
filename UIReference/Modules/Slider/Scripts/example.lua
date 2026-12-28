-- Slider: labeled numeric slider on top of WidgetDiscreteSlider.
-- Self-contained helper; copy together with Modules/Slider.

local GROUP = "UIRefSlider"
local REACTION_CHANGED = "ui_slider_changed"
local ADDON_NAME = "UIReference"

local DEFAULT_WIDTH = 360
local MIN_WIDTH = 120
local ROOT_HEIGHT = 52
local LABEL_Y = 0
local LABEL_H = 22
local VALUE_W = 80
local VALUE_Y = 0
local VALUE_H = 22
local LABEL_VALUE_GAP = 6
local CONTROL_Y = 28
local CONTROL_H = 22
local DISABLED_FADE = 0.4

local LABEL_FORMAT = '<html fontname="AllodsSystem" fontsize="14" color="0xffe8f6ff" outline="1" outlinecolor="0xff05080c" aligny="middle" alignx="left"><r name="value"/></html>'
local LABEL_DISABLED_FORMAT = '<html fontname="AllodsSystem" fontsize="14" color="0xff7f95aa" outline="1" outlinecolor="0xff05080c" aligny="middle" alignx="left"><r name="value"/></html>'
local VALUE_FORMAT = '<html fontname="AllodsSystem" fontsize="14" color="0xffffdc7a" outline="1" outlinecolor="0xff05080c" aligny="middle" alignx="right"><r name="value"/></html>'
local VALUE_DISABLED_FORMAT = '<html fontname="AllodsSystem" fontsize="14" color="0xff7f95aa" outline="1" outlinecolor="0xff05080c" aligny="middle" alignx="right"><r name="value"/></html>'

local entries = {}       -- root widget id -> entry
local slidersById = {}   -- slider control widget id -> entry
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
            sizeY = h or 22,
        })
    end)
end

local function Clamp(value, low, high)
    if value < low then return low end
    if value > high then return high end
    return value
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

local function ComputeSteps(minValue, maxValue, step, stepsOpt)
    local stepsValue = tonumber(stepsOpt)
    if stepsValue ~= nil and stepsValue > 0 then
        local steps = math.max(1, math.floor(stepsValue))
        return steps, (maxValue - minValue) / steps
    end
    local stepSize = tonumber(step) or 1
    if stepSize <= 0 then stepSize = 1 end
    local count = math.floor((maxValue - minValue) / stepSize + 1e-7)
    if count < 1 then count = 1 end
    return count, stepSize
end

local function PosToValue(entry, pos)
    local value = entry.min + entry.stepValue * pos
    if value > entry.max then value = entry.max end
    if value < entry.min then value = entry.min end
    return value
end

local function ValueToPos(entry, value)
    local clamped = Clamp(tonumber(value) or entry.min, entry.min, entry.max)
    if entry.stepValue <= 0 then return 0 end
    local pos = math.floor((clamped - entry.min) / entry.stepValue + 0.5)
    return Clamp(pos, 0, entry.steps)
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
    if IsValid(entry.control) then
        pcall(function()
            entry.control:SetFade(entry.disabled and DISABLED_FADE or 1)
        end)
    end
end

local function FormatValue(entry)
    if type(entry.formatter) == "function" then
        local ok, result = pcall(entry.formatter, entry.value, entry.pos)
        if ok and result ~= nil then return result end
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
    SetText(entry.valueWidget, FormatValue(entry))
end

local function ApplyControlPos(entry)
    if not IsValid(entry.control) then return end
    entry.applying = true
    pcall(function() entry.control:SetPos(entry.pos) end)
    entry.applying = false
end

local function HandleChanged(entry, silent)
    local rawPos = Try(function() return entry.control:GetPos() end)
    local pos = tonumber(rawPos) or entry.pos
    pos = Clamp(math.floor(pos + 0.5), 0, entry.steps)
    local value = PosToValue(entry, pos)
    local changed = pos ~= entry.pos or value ~= entry.value
    entry.pos = pos
    entry.value = value
    UpdateValueText(entry)
    if changed and not silent and type(entry.onChange) == "function" then
        pcall(entry.onChange, entry.root, entry.value, entry.pos)
    end
end

local UISlider = {}

function UISlider.Create(parent, name, x, y, width, opts)
    opts = opts or {}
    local form = rawget(_G, "mainForm") or Try(common.GetAddonMainForm, ADDON_NAME)
    if not form then return nil end
    local group = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    if not group then
        pcall(common.LogError, ADDON_NAME, "slider: template group UIRefSlider not found")
        return nil
    end
    local function Desc(templateName)
        return Try(function() return group:GetWidget(templateName) end)
    end

    local rootDesc = Desc("SliderRoot")
    local labelDesc = Desc("SliderLabel")
    local valueDesc = Desc("SliderValue")
    local controlDesc = Desc("SliderControl")
    if not (rootDesc and labelDesc and valueDesc and controlDesc) then
        pcall(common.LogError, ADDON_NAME, "slider: required templates are missing")
        return nil
    end

    local w = math.max(MIN_WIDTH, tonumber(width) or DEFAULT_WIDTH)
    local root = Try(function() return form:CreateChildByDesc(rootDesc) end)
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

    local labelWidget = Try(function() return form:CreateChildByDesc(labelDesc) end)
    local valueWidget = Try(function() return form:CreateChildByDesc(valueDesc) end)
    local control = Try(function() return form:CreateChildByDesc(controlDesc) end)
    if not (labelWidget and valueWidget and control) then
        if IsValid(control) then pcall(function() control:DestroyWidget() end) end
        if IsValid(valueWidget) then pcall(function() valueWidget:DestroyWidget() end) end
        if IsValid(labelWidget) then pcall(function() labelWidget:DestroyWidget() end) end
        pcall(function() root:DestroyWidget() end)
        return nil
    end
    pcall(function() root:AddChild(labelWidget) end)
    pcall(function() root:AddChild(valueWidget) end)
    pcall(function() root:AddChild(control) end)
    pcall(function() labelWidget:SetName(name .. "Label") end)
    pcall(function() valueWidget:SetName(name .. "Value") end)
    pcall(function() control:SetName(name .. "Control") end)
    pcall(function() labelWidget:SetPriority(5) end)
    pcall(function() valueWidget:SetPriority(5) end)
    pcall(function() control:SetPriority(10) end)
    pcall(function() labelWidget:Show(true) end)
    pcall(function() valueWidget:Show(true) end)
    pcall(function() control:Show(true) end)

    local labelW = math.max(20, w - VALUE_W - LABEL_VALUE_GAP)
    SetPlacement(labelWidget, 0, LABEL_Y, labelW, LABEL_H)
    SetPlacement(valueWidget, w - VALUE_W, VALUE_Y, VALUE_W, VALUE_H)
    SetPlacement(control, 0, CONTROL_Y, w, CONTROL_H)

    local controlId = Try(function() return control:GetId() end)
    if not controlId then
        pcall(function() root:DestroyWidget() end)
        return nil
    end

    local minValue = tonumber(opts.min) or 0
    local maxValue = tonumber(opts.max) or 100
    if maxValue <= minValue then maxValue = minValue + 1 end
    local steps, stepValue = ComputeSteps(minValue, maxValue, opts.step, opts.steps)
    local initialValue = tonumber(opts.value) or minValue
    initialValue = Clamp(initialValue, minValue, maxValue)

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
        step = stepValue,
        steps = steps,
        stepValue = stepValue,
        pos = 0,
        value = initialValue,
        decimals = math.max(0, math.min(4, math.floor(tonumber(opts.decimals) or 0))),
        suffix = opts.suffix or "",
        formatter = type(opts.format) == "function" and opts.format or nil,
        labelWidget = labelWidget,
        valueWidget = valueWidget,
        control = control,
        controlId = controlId,
        disabled = opts.disabled == true,
        applying = false,
        onChange = type(opts.onChange) == "function" and opts.onChange or nil,
    }
    entry.pos = ValueToPos(entry, initialValue)
    entry.value = PosToValue(entry, entry.pos)

    entries[rootId] = entry
    slidersById[controlId] = entry

    SetText(labelWidget, opts.label or "")
    ApplyFormats(entry)
    UpdateValueText(entry)
    pcall(function() control:SetStepsCount(entry.steps) end)
    ApplyControlPos(entry)
    if entry.disabled then
        pcall(function() control:Enable(false) end)
    end
    return root
end

function UISlider.GetValue(root)
    local entry = EnsureEntry(root)
    return entry and entry.value or nil
end

function UISlider.GetPos(root)
    local entry = EnsureEntry(root)
    return entry and entry.pos or nil
end

function UISlider.GetRange(root)
    local entry = EnsureEntry(root)
    if not entry then return nil end
    return {
        min = entry.min,
        max = entry.max,
        step = entry.stepValue,
        steps = entry.steps,
    }
end

function UISlider.SetValue(root, value, silent)
    local entry = EnsureEntry(root)
    if not entry then return nil end
    local pos = ValueToPos(entry, value)
    local newValue = PosToValue(entry, pos)
    local changed = pos ~= entry.pos or newValue ~= entry.value
    entry.pos = pos
    entry.value = newValue
    ApplyControlPos(entry)
    UpdateValueText(entry)
    if changed and not silent and type(entry.onChange) == "function" then
        pcall(entry.onChange, entry.root, entry.value, entry.pos)
    end
    return entry.value
end

function UISlider.SetRange(root, minValue, maxValue, step)
    local entry = EnsureEntry(root)
    if not entry then return false end
    local minV = tonumber(minValue) or entry.min
    local maxV = tonumber(maxValue) or entry.max
    if maxV <= minV then maxV = minV + 1 end
    local steps, stepValue = ComputeSteps(minV, maxV, step or entry.stepValue, nil)
    entry.min = minV
    entry.max = maxV
    entry.steps = steps
    entry.stepValue = stepValue
    entry.step = stepValue
    entry.value = Clamp(entry.value, entry.min, entry.max)
    entry.pos = ValueToPos(entry, entry.value)
    entry.value = PosToValue(entry, entry.pos)
    if IsValid(entry.control) then
        pcall(function() entry.control:SetStepsCount(entry.steps) end)
    end
    ApplyControlPos(entry)
    UpdateValueText(entry)
    return true
end

function UISlider.SetLabel(root, text)
    local entry = EnsureEntry(root)
    if not entry then return false end
    SetText(entry.labelWidget, text or "")
    return true
end

function UISlider.SetSuffix(root, suffix)
    local entry = EnsureEntry(root)
    if not entry then return false end
    entry.suffix = suffix or ""
    UpdateValueText(entry)
    return true
end

function UISlider.SetEnabled(root, enabled)
    local entry = EnsureEntry(root)
    if not entry then return false end
    entry.disabled = enabled == false
    if IsValid(entry.control) then
        pcall(function() entry.control:Enable(not entry.disabled) end)
    end
    ApplyFormats(entry)
    return true
end

function UISlider.IsEnabled(root)
    local entry = EnsureEntry(root)
    return entry ~= nil and entry.disabled ~= true
end

function UISlider.Refresh(root)
    local entry = EnsureEntry(root)
    if not entry then return end
    ApplyFormats(entry)
    UpdateValueText(entry)
    ApplyControlPos(entry)
end

function UISlider.Destroy(root)
    local entry = EnsureEntry(root)
    if not entry then return end
    entries[entry.id] = nil
    if entry.controlId then slidersById[entry.controlId] = nil end
    if IsValid(entry.root) then
        pcall(function() entry.root:DestroyWidget() end)
    end
end

local function OnSliderChanged(params)
    if type(params) ~= "table" then return end
    local widget = params.widget
    if not IsValid(widget) then return end
    local id = Try(function() return widget:GetId() end)
    local entry = id and slidersById[id]
    if not entry then return end
    if entry.applying or entry.disabled then return end
    HandleChanged(entry, false)
end

if not handlerRegistered then
    handlerRegistered = true
    pcall(common.RegisterReactionHandler, OnSliderChanged, REACTION_CHANGED)
end

Global("UISlider", UISlider)

-- Usage:
-- local slider = UISlider.Create(parent, "VolumeSlider", 16, 16, 360, {
--     label = Wide("Громкость"),
--     min = 0, max = 100, step = 5, value = 60,
--     suffix = "%", decimals = 0,
--     onChange = function(root, value, pos) end,
-- })
-- UISlider.SetValue(slider, 80)
-- UISlider.GetValue(slider) / GetPos(slider) / GetRange(slider)
-- UISlider.SetLabel(slider, Wide("Звук"))
-- UISlider.SetEnabled(slider, false) / IsEnabled(slider) / SetRange / Refresh / Destroy
