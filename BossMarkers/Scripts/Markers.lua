-- BossMarkers: 3D marker widgets in the world.

local Core = BooAddonsCore
local Common = BMCommon
local Markers = {}

local MARKER_IDS = BMStorage.MARKER_IDS
local NUMERIC_MARKERS = 12
local MARKER_SIZE = { sizeX = 1.2, sizeY = 4.8 }
local CUT_DISTANCE = 250
local MIN_SIZE_LIMIT = 0.5
local MAX_SIZE_LIMIT = 2.0

local function NewStyle(beamR, beamG, beamB, badgeR, badgeG, badgeB, digit)
    return {
        beam = { r = beamR, g = beamG, b = beamB, a = 0.95 },
        badge = { r = badgeR, g = badgeG, b = badgeB, a = 1.0 },
        digit = digit,
    }
end

local STYLES = {}
for i = 1, NUMERIC_MARKERS do
    STYLES[tostring(i)] = NewStyle(1.0, 1.0, 1.0, 1.0, 1.0, 1.0, i)
end
STYLES.r = NewStyle(1.0, 0.16, 0.16, 1.0, 0.22, 0.22)
STYLES.b = NewStyle(0.18, 0.50, 1.0, 0.28, 0.62, 1.0)
STYLES.g = NewStyle(0.18, 0.90, 0.30, 0.25, 1.0, 0.40)
STYLES.p = NewStyle(0.65, 0.25, 1.0, 0.74, 0.38, 1.0)
STYLES.y = NewStyle(1.0, 0.90, 0.15, 1.0, 0.95, 0.30)
STYLES.o = NewStyle(1.0, 0.50, 0.05, 1.0, 0.58, 0.15)

local addonForm = nil
local templateDesc = nil
local previewDesc = nil
local wtControl3D = nil
local activeWidgets = {}
local refreshCall = nil
local retryCall = nil
local retryCount = 0

local Refresh

local function ResolveMainForm()
    if not addonForm then
        addonForm = Core.GetConsumerForm()
        if not addonForm then
            local ok, result = pcall(common.GetAddonMainForm, "BossMarkers")
            if ok then addonForm = result end
        end
    end
    return addonForm
end

local function GetChild(widget, name)
    local child = nil
    pcall(function()
        child = widget:GetChildUnchecked(name, false)
    end)
    return child
end

local function ResolveTemplate()
    if templateDesc then return templateDesc end
    local form = ResolveMainForm()
    if not form then return nil end
    local widget = GetChild(form, "MarkerTemplate")
    if widget then
        pcall(function()
            templateDesc = widget:GetWidgetDesc()
        end)
    end
    return templateDesc
end

local function ResolvePreviewTemplate()
    if previewDesc then return previewDesc end
    local form = ResolveMainForm()
    if not form then return nil end
    local widget = GetChild(form, "MarkerPreview")
    if widget then
        pcall(function()
            previewDesc = widget:GetWidgetDesc()
        end)
    end
    return previewDesc
end

local function ResolveControl3D()
    if wtControl3D then return wtControl3D end
    local stateMainForm = rawget(_G, "stateMainForm")
    if not stateMainForm then return nil end
    local mainAddonForm = GetChild(stateMainForm, "MainAddonMainForm")
    if not mainAddonForm then return nil end
    wtControl3D = GetChild(mainAddonForm, "MainScreenControl3D")
    return wtControl3D
end

local function DestroyActiveWidget(id)
    local widget = activeWidgets[id]
    if not widget then return end
    activeWidgets[id] = nil
    local control3D = ResolveControl3D()
    if control3D then
        pcall(function()
            control3D:RemoveWidget3D(widget)
        end)
    end
    pcall(function()
        widget:DestroyWidget()
    end)
end

local function ClearActiveWidgets()
    local ids = {}
    for id in pairs(activeWidgets) do
        ids[#ids + 1] = id
    end
    for _, id in ipairs(ids) do
        DestroyActiveWidget(id)
    end
end

local function ApplyStyle(widget, id)
    local style = STYLES[id]
    if not style then return end
    pcall(function() widget:SetBackgroundColor(style.beam) end)

    local badge = GetChild(widget, "Badge")
    if badge then
        pcall(function() badge:SetBackgroundColor(style.badge) end)
        pcall(function() badge:Show(style.digit == nil) end)
    end

    for i = 1, NUMERIC_MARKERS do
        local digit = GetChild(widget, "Digit" .. tostring(i))
        if digit then
            pcall(function() digit:Show(style.digit == i) end)
        end
    end
end

local function ApplyPreviewLayout(widget)
    local badge = GetChild(widget, "Badge")
    if badge then
        Common.SetRect(badge, 2, 0, 22, 22)
    end
    for i = 1, NUMERIC_MARKERS do
        local digit = GetChild(widget, "Digit" .. tostring(i))
        if digit then
            Common.SetRect(digit, 2, 0, 22, 22)
        end
    end
end

function Markers.GetColor(id)
    local style = STYLES[tostring(id)]
    local color = style and style.badge or nil
    if not color then
        return { r = 1.0, g = 1.0, b = 1.0, a = 1.0 }
    end
    return { r = color.r, g = color.g, b = color.b, a = 1.0 }
end

function Markers.CreatePreview(id, parent, x, y, w, h)
    local form = ResolveMainForm()
    local desc = ResolvePreviewTemplate()
    if not form or not desc or not parent then return nil end

    local widget = nil
    local okCreate, createError = pcall(function()
        widget = form:CreateChildByDesc(desc)
    end)
    if not okCreate or not widget then
        Common.LogError("preview CreateChildByDesc failed: " .. tostring(createError))
        return nil
    end

    ApplyStyle(widget, id)
    ApplyPreviewLayout(widget)
    pcall(function()
        widget:SetName("BMMarkerPreview_" .. tostring(id):gsub("[^%w_]", "_"))
    end)
    pcall(function()
        parent:AddChild(widget)
    end)
    Common.SetRect(widget, x or 0, y or 0, w or 26, h or 32)
    pcall(function() widget:Show(true) end)
    return widget
end

local function CreateMarkerWidget(id, marker)
    local control3D = ResolveControl3D()
    local desc = ResolveTemplate()
    local form = ResolveMainForm()
    if not control3D or not desc or not form then
        Common.LogError(string.format(
            "marker UI is not ready: control3D=%s template=%s form=%s",
            tostring(control3D ~= nil), tostring(desc ~= nil), tostring(form ~= nil)
        ))
        return nil
    end

    local widget = nil
    local okCreate, createError = pcall(function()
        widget = form:CreateChildByDesc(desc)
    end)
    if not okCreate or not widget then
        Common.LogError("CreateChildByDesc failed: " .. tostring(createError))
        return nil
    end

    ApplyStyle(widget, id)

    local pos = { posX = marker.posX, posY = marker.posY, posZ = marker.posZ }
    local okAdd, addError = pcall(function()
        control3D:AddWidget3D(
            widget,
            MARKER_SIZE,
            pos,
            false,
            false,
            CUT_DISTANCE,
            WIDGET_3D_BIND_POINT_HIGH,
            MIN_SIZE_LIMIT,
            MAX_SIZE_LIMIT
        )
        control3D:SetWidget3DVisibleUnattached(widget, true)
        widget:Show(true)
    end)
    if not okAdd then
        Common.LogError("AddWidget3D failed: " .. tostring(addError))
        pcall(function() widget:DestroyWidget() end)
        return nil
    end

    activeWidgets[id] = widget
    return widget
end

local function Sync(markers)
    local ids = {}
    for id in pairs(activeWidgets) do
        ids[#ids + 1] = id
    end
    for _, id in ipairs(ids) do
        if not markers[id] then
            DestroyActiveWidget(id)
        end
    end

    local failed = false
    for _, id in ipairs(MARKER_IDS) do
        local marker = markers[id]
        if marker then
            local widget = activeWidgets[id]
            local updated = false
            if widget then
                local control3D = ResolveControl3D()
                if control3D then
                    updated = pcall(function()
                        control3D:SetWidget3DPos(widget, {
                            posX = marker.posX,
                            posY = marker.posY,
                            posZ = marker.posZ,
                        })
                        control3D:SetWidget3DVisibleUnattached(widget, true)
                        widget:Show(true)
                    end)
                end
            end
            if not updated then
                if widget then DestroyActiveWidget(id) end
                if not CreateMarkerWidget(id, marker) then
                    failed = true
                end
            end
        end
    end
    return not failed
end

local function CancelRefreshCall()
    if refreshCall then
        pcall(common.CancelDelayedCall, refreshCall)
        refreshCall = nil
    end
end

local function CancelRetryCall()
    if retryCall then
        pcall(common.CancelDelayedCall, retryCall)
        retryCall = nil
    end
end

local function ScheduleRetry()
    if retryCall or retryCount >= 10 then return end
    retryCount = retryCount + 1
    retryCall = common.DelayedCall(1000, function()
        retryCall = nil
        Refresh()
    end)
end

local function NotifyQuickMenuChanged()
    if BMQuickMenu and type(BMQuickMenu.Refresh) == "function" then
        pcall(BMQuickMenu.Refresh)
    end
end

Refresh = function()
    if not avatar.IsExist() then
        ClearActiveWidgets()
        NotifyQuickMenuChanged()
        return
    end
    local zoneKey = BMZone.GetKey()
    if not zoneKey then
        ClearActiveWidgets()
        ScheduleRetry()
        NotifyQuickMenuChanged()
        return
    end
    local control3D = ResolveControl3D()
    local desc = ResolveTemplate()
    local form = ResolveMainForm()
    if not control3D or not desc or not form then
        ClearActiveWidgets()
        ScheduleRetry()
        NotifyQuickMenuChanged()
        return
    end
    retryCount = 0
    local markers = BMStorage.GetDisplayMarkers(zoneKey)
    if not Sync(markers) then
        ScheduleRetry()
    end
    NotifyQuickMenuChanged()
end

function Markers.ScheduleRefresh(delayMs)
    CancelRefreshCall()
    refreshCall = common.DelayedCall(delayMs, function()
        refreshCall = nil
        Refresh()
    end)
end

function Markers.Refresh()
    Refresh()
end

function Markers.Clear()
    ClearActiveWidgets()
end

function Markers.ResetRetry()
    retryCount = 0
end

function Markers.ResetUi()
    CancelRefreshCall()
    CancelRetryCall()
    addonForm = nil
    templateDesc = nil
    previewDesc = nil
    wtControl3D = nil
    activeWidgets = {}
    retryCount = 0
    Markers.ScheduleRefresh(300)
end

function Markers.Init()
    ResolveMainForm()
    ResolveTemplate()
    Common.LogInfo("markers initialized")
end

Global("BMMarkers", Markers)
