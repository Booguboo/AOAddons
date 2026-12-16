-- BossMarkers: 3D marker widgets in the world.

local Markers = {}

local MARKER_IDS = BMStorage.MARKER_IDS
local MARKER_SIZE = { sizeX = 1.2, sizeY = 4.8 }
local CUT_DISTANCE = 250
local MIN_SIZE_LIMIT = 0.5
local MAX_SIZE_LIMIT = 2.0

local STYLES = {}
for i = 1, 12 do
    STYLES[tostring(i)] = {
        beam = { r = 1.0, g = 1.0, b = 1.0, a = 0.95 },
        badge = { r = 1.0, g = 1.0, b = 1.0, a = 1.0 },
        digit = i,
        digitColor = { r = 0.04, g = 0.04, b = 0.04, a = 1.0 },
    }
end
STYLES.r = {
    beam = { r = 1.0, g = 0.16, b = 0.16, a = 0.95 },
    badge = { r = 1.0, g = 0.22, b = 0.22, a = 1.0 },
}
STYLES.b = {
    beam = { r = 0.18, g = 0.50, b = 1.0, a = 0.95 },
    badge = { r = 0.28, g = 0.62, b = 1.0, a = 1.0 },
}
STYLES.g = {
    beam = { r = 0.18, g = 0.90, b = 0.30, a = 0.95 },
    badge = { r = 0.25, g = 1.0, b = 0.40, a = 1.0 },
}
STYLES.p = {
    beam = { r = 0.65, g = 0.25, b = 1.0, a = 0.95 },
    badge = { r = 0.74, g = 0.38, b = 1.0, a = 1.0 },
}
STYLES.y = {
    beam = { r = 1.0, g = 0.90, b = 0.15, a = 0.95 },
    badge = { r = 1.0, g = 0.95, b = 0.30, a = 1.0 },
}
STYLES.o = {
    beam = { r = 1.0, g = 0.50, b = 0.05, a = 0.95 },
    badge = { r = 1.0, g = 0.58, b = 0.15, a = 1.0 },
}

local addonForm = nil
local templateDesc = nil
local previewDesc = nil
local wtControl3D = nil
local activeWidgets = {}
local refreshCall = nil
local retryCall = nil
local retryCount = 0

local Refresh
local ScheduleRetry

local function LogInfo(message)
    pcall(common.LogInfo, "BossMarkers", tostring(message))
end

local function LogError(message)
    pcall(common.LogError, "BossMarkers", tostring(message))
end

local function ResolveMainForm()
    if not addonForm then
        local form = rawget(_G, "mainForm")
        if form then
            addonForm = form
        else
            local ok, result = pcall(common.GetAddonMainForm, "BossMarkers")
            if ok then addonForm = result end
        end
    end
    return addonForm
end

local function ResolveTemplate()
    if templateDesc then return templateDesc end
    local form = ResolveMainForm()
    if not form then return nil end
    local widget = nil
    pcall(function()
        widget = form:GetChildUnchecked("MarkerTemplate", false)
    end)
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
    local widget = nil
    pcall(function()
        widget = form:GetChildUnchecked("MarkerPreview", false)
    end)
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
    local mainAddonForm = nil
    pcall(function()
        mainAddonForm = stateMainForm:GetChildUnchecked("MainAddonMainForm", false)
    end)
    if not mainAddonForm then return nil end
    pcall(function()
        wtControl3D = mainAddonForm:GetChildUnchecked("MainScreenControl3D", false)
    end)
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

    local badge = nil
    pcall(function() badge = widget:GetChildUnchecked("Badge", false) end)
    if badge then
        pcall(function() badge:SetBackgroundColor(style.badge) end)
    end

    for i = 1, 12 do
        local digit = nil
        pcall(function()
            digit = widget:GetChildUnchecked("Digit" .. tostring(i), false)
        end)
        if digit then
            pcall(function() digit:Show(style.digit == i) end)
            if style.digitColor then
                pcall(function() digit:SetBackgroundColor(style.digitColor) end)
            end
        end
    end
end

local function SetLowRect(widget, x, y, w, h)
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

local function ApplyPreviewLayout(widget)
    local badge = nil
    pcall(function() badge = widget:GetChildUnchecked("Badge", false) end)
    if badge then
        SetLowRect(badge, 2, 0, 22, 22)
    end
    for i = 1, 12 do
        local digit = nil
        pcall(function()
            digit = widget:GetChildUnchecked("Digit" .. tostring(i), false)
        end)
        if digit then
            SetLowRect(digit, 5, 3, 16, 16)
        end
    end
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
        LogError("preview CreateChildByDesc failed: " .. tostring(createError))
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
    SetLowRect(widget, x or 0, y or 0, w or 26, h or 32)
    pcall(function() widget:Show(true) end)
    return widget
end

local function CreateMarkerWidget(id, marker)
    local control3D = ResolveControl3D()
    local desc = ResolveTemplate()
    local form = ResolveMainForm()
    if not control3D or not desc or not form then
        LogError(string.format(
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
        LogError("CreateChildByDesc failed: " .. tostring(createError))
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
        LogError("AddWidget3D failed: " .. tostring(addError))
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

Refresh = function()
    if not avatar.IsExist() then
        ClearActiveWidgets()
        return
    end
    local zoneKey = BMZone.GetKey()
    if not zoneKey then
        ClearActiveWidgets()
        ScheduleRetry()
        return
    end
    local control3D = ResolveControl3D()
    local desc = ResolveTemplate()
    local form = ResolveMainForm()
    if not control3D or not desc or not form then
        ClearActiveWidgets()
        ScheduleRetry()
        return
    end
    retryCount = 0
    local markers = BMStorage.GetDisplayMarkers(zoneKey)
    if not Sync(markers) then
        ScheduleRetry()
    end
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

function Markers.ScheduleRefresh(delayMs)
    CancelRefreshCall()
    refreshCall = common.DelayedCall(delayMs, function()
        refreshCall = nil
        Refresh()
    end)
end

ScheduleRetry = function()
    if retryCall or retryCount >= 10 then return end
    retryCount = retryCount + 1
    retryCall = common.DelayedCall(1000, function()
        retryCall = nil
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

function Markers.Shutdown()
    CancelRefreshCall()
    CancelRetryCall()
    ClearActiveWidgets()
    addonForm = nil
    templateDesc = nil
    previewDesc = nil
    wtControl3D = nil
    retryCount = 0
end

function Markers.Init()
    ResolveMainForm()
    ResolveTemplate()
    LogInfo("markers initialized")
end

Global("BMMarkers", Markers)
