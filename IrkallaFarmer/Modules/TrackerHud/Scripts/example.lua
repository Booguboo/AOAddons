-- TrackerHud: compact tracker launcher + popup panel in the spirit of IrkallaFarmer.
-- Requires LibDnD (global DnD) for dragging the launcher button.

local GROUP = "IrkallaFarmerTrackerHud"
local REACTION_LAUNCHER = "IrkallaFarmerToggle"
local ADDON_NAME = "IrkallaFarmer"

local PANEL_WIDTH = 380
local PANEL_HEIGHT = 168
local BUTTON_SIZE = 32
local BUTTON_GAP = 10
local SCREEN_MARGIN = 8
local BUTTON_PRIORITY = 700
local PANEL_PRIORITY = 720

local TITLE_X, TITLE_Y, TITLE_W, TITLE_H = 14, 8, 206, 24
local BALANCE_X, BALANCE_Y, BALANCE_W, BALANCE_H = 222, 8, 144, 24
local EVENT_X, EVENT_Y, EVENT_W, EVENT_H = 14, 34, 352, 22
local DIVIDER_X, DIVIDER_Y, DIVIDER_W, DIVIDER_H = 14, 62, 352, 1
local ROW_H = 22
local DAILY_Y = 70
local LABEL_X, LABEL_W = 14, 220
local STATUS_X, STATUS_W = 242, 124
local STRIKE_Y, STRIKE_H = 81, 2
local WEEKLY_Y = 98
local WEEKLY_STRIKE_Y = WEEKLY_Y + 11
local PROGRESS_X, PROGRESS_Y, PROGRESS_W, PROGRESS_H = 14, 126, 352, 4
local NEXTRUN_Y, NEXTRUN_H = 140, 20

local REMINDER_WIDTH = 320
local REMINDER_HEIGHT = 32
local REMINDER_GAP = 8
local REMINDER_TEXT_PAD = 22
local REMINDER_TEXT_RIGHT_PAD = 10

local REMINDER_STATE_ALIASES = {
    soon = "soon",
    active = "active",
    info = "info",
    bad = "bad",
    warn = "soon",
    done = "active",
    todo = "soon",
}

local STATUS_COLORS = {
    done = "0xff8fe08a",
    todo = "0xffa9bbd0",
    warn = "0xffffdc7a",
    bad = "0xffff8a7a",
}

local REMINDER_COLORS = {
    soon = "0xffffe08a",
    active = "0xff8fe08a",
    info = "0xff58c8ea",
    bad = "0xffff8a7a",
    warn = "0xffffe08a",
    done = "0xff8fe08a",
    todo = "0xffa9bbd0",
}

local DEFAULT_DATA = {
    title = "Tracker",
    balance = "",
    event = "",
    dailyLabel = "Daily",
    dailyText = "",
    dailyState = "todo",
    dailyStrike = false,
    weeklyLabel = "Weekly",
    weeklyText = "",
    weeklyProgress = 0,
    weeklyState = "todo",
    weeklyStrike = false,
    nextRun = "",
    reminder = "",
    reminderState = "soon",
}

local handles = {}
local buttonsById = {}
local handlerRegistered = false
local layoutHookRegistered = false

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

local function GetScreenSize()
    local params = Try(common.GetPosConverterParams)
    if type(params) == "table" then
        local w = tonumber(params.fullVirtualSizeX) or 0
        local h = tonumber(params.fullVirtualSizeY) or 0
        if w > 0 and h > 0 then return w, h end
    end
    return 1600, 900
end

local function MakeRightFormat(color)
    return '<html fontname="AllodsSystem" fontsize="14" color="' .. tostring(color)
        .. '" outline="1" outlinecolor="0xff05080c" aligny="middle" alignx="right"><r name="value"/></html>'
end

local function ApplyStatusFormat(widget, state)
    if not IsValid(widget) then return end
    local color = STATUS_COLORS[tostring(state or "todo")] or STATUS_COLORS.todo
    pcall(function() widget:SetFormat(ToWide(MakeRightFormat(color))) end)
end

local function MakeReminderFormat(color)
    return '<html fontname="AllodsSystem" fontsize="14" color="' .. tostring(color)
        .. '" outline="1" outlinecolor="0xff05080c" aligny="middle" alignx="left"><r name="value"/></html>'
end

local function CloneData(data)
    local out = {}
    for key, value in pairs(data or {}) do out[key] = value end
    return out
end

local RefreshLayout

local function ApplyReminderVisibility(handle)
    local w = handle.widgets
    if not (w and IsValid(w.reminderPanel)) then return end
    local show = handle.visible ~= false and handle.open ~= true and HasText(handle.data.reminder)
    pcall(function() w.reminderPanel:Show(show) end)
    if show then RefreshLayout(handle) end
end

local function ApplyData(handle, patch, reset)
    local base = reset and {} or handle.data
    local merged = {}
    for key, value in pairs(DEFAULT_DATA) do
        if base[key] ~= nil then merged[key] = base[key] else merged[key] = value end
    end
    if not reset then
        for key, value in pairs(base) do
            if value ~= nil then merged[key] = value end
        end
    end
    if type(patch) == "table" then
        for key, value in pairs(patch) do
            if value ~= nil then merged[key] = value end
        end
    end

    local data = {
        title = ToWide(merged.title or ""),
        balance = ToWide(merged.balance or ""),
        event = ToWide(merged.event or ""),
        dailyLabel = ToWide(merged.dailyLabel or ""),
        dailyText = ToWide(merged.dailyText or ""),
        dailyState = string.lower(ToPlain(merged.dailyState or "todo")),
        dailyStrike = merged.dailyStrike == true,
        weeklyLabel = ToWide(merged.weeklyLabel or ""),
        weeklyText = ToWide(merged.weeklyText or ""),
        weeklyProgress = math.max(0, math.min(1, tonumber(merged.weeklyProgress) or 0)),
        weeklyState = string.lower(ToPlain(merged.weeklyState or "todo")),
        weeklyStrike = merged.weeklyStrike == true,
        nextRun = ToWide(merged.nextRun or ""),
        reminder = ToWide(merged.reminder or ""),
        reminderState = string.lower(ToPlain(merged.reminderState or "soon")),
    }
    handle.data = data

    local w = handle.widgets
    SetText(w.title, data.title)
    SetText(w.balance, data.balance)
    SetText(w.event, data.event)
    SetText(w.dailyLabel, data.dailyLabel)
    ApplyStatusFormat(w.dailyStatus, data.dailyState)
    SetText(w.dailyStatus, data.dailyText)
    if IsValid(w.strike) then pcall(function() w.strike:Show(data.dailyStrike) end) end
    SetText(w.weeklyLabel, data.weeklyLabel)
    ApplyStatusFormat(w.weeklyStatus, data.weeklyState)
    SetText(w.weeklyStatus, data.weeklyText)
    if IsValid(w.weeklyStrike) then pcall(function() w.weeklyStrike:Show(data.weeklyStrike) end) end
    SetText(w.nextRun, data.nextRun)

    local fillW = math.max(1, math.floor(PROGRESS_W * data.weeklyProgress + 0.5))
    SetPlacement(w.fill, PROGRESS_X, PROGRESS_Y, fillW, PROGRESS_H)
    if IsValid(w.fill) then pcall(function() w.fill:Show(data.weeklyProgress > 0) end) end

    local reminderCanonical = REMINDER_STATE_ALIASES[data.reminderState] or "soon"
    local reminderColor = REMINDER_COLORS[data.reminderState] or REMINDER_COLORS[reminderCanonical] or REMINDER_COLORS.soon
    if IsValid(w.reminderText) then
        pcall(function() w.reminderText:SetFormat(ToWide(MakeReminderFormat(reminderColor))) end)
    end
    if type(w.reminderAccents) == "table" then
        for key, accent in pairs(w.reminderAccents) do
            if IsValid(accent) then
                pcall(function() accent:Show(key == reminderCanonical) end)
            end
        end
    end
    SetText(w.reminderText, data.reminder)
    ApplyReminderVisibility(handle)
end

RefreshLayout = function(handle)
    if not handle then return end
    local button, panel = handle.button, handle.panel
    if not IsValid(button) or not IsValid(panel) then return end
    local screenW, screenH = GetScreenSize()
    local place = Try(function() return button:GetPlacementPlain() end)
    local bx = type(place) == "table" and tonumber(place.posX) or handle.x
    local by = type(place) == "table" and tonumber(place.posY) or handle.y
    bx = bx or 0
    by = by or 0

    local panelX
    if bx + BUTTON_SIZE / 2 <= screenW / 2 then
        panelX = bx + BUTTON_SIZE + BUTTON_GAP
    else
        panelX = bx - PANEL_WIDTH - BUTTON_GAP
    end
    local maxX = math.max(SCREEN_MARGIN, screenW - PANEL_WIDTH - SCREEN_MARGIN)
    panelX = Clamp(panelX, SCREEN_MARGIN, maxX)

    local panelY = by + math.floor((BUTTON_SIZE - PANEL_HEIGHT) / 2)
    local maxY = math.max(SCREEN_MARGIN, screenH - PANEL_HEIGHT - SCREEN_MARGIN)
    panelY = Clamp(panelY, SCREEN_MARGIN, maxY)
    SetPlacement(panel, panelX, panelY, PANEL_WIDTH, PANEL_HEIGHT)

    local reminderPanel = handle.widgets and handle.widgets.reminderPanel
    if IsValid(reminderPanel) then
        local reminderWidth = math.min(handle.reminderWidth or REMINDER_WIDTH,
            math.max(80, screenW - SCREEN_MARGIN * 2))
        local reminderX
        if bx + BUTTON_SIZE / 2 <= screenW / 2 then
            reminderX = bx + BUTTON_SIZE + REMINDER_GAP
        else
            reminderX = bx - reminderWidth - REMINDER_GAP
        end
        local maxRX = math.max(SCREEN_MARGIN, screenW - reminderWidth - SCREEN_MARGIN)
        reminderX = Clamp(reminderX, SCREEN_MARGIN, maxRX)

        local reminderY = by + math.floor((BUTTON_SIZE - REMINDER_HEIGHT) / 2)
        local maxRY = math.max(SCREEN_MARGIN, screenH - REMINDER_HEIGHT - SCREEN_MARGIN)
        reminderY = Clamp(reminderY, SCREEN_MARGIN, maxRY)
        SetPlacement(reminderPanel, reminderX, reminderY, reminderWidth, REMINDER_HEIGHT)
        SetPlacement(handle.widgets.reminderText, REMINDER_TEXT_PAD, 0,
            math.max(40, reminderWidth - REMINDER_TEXT_PAD - REMINDER_TEXT_RIGHT_PAD), REMINDER_HEIGHT)
    end
end

local function ApplyOpen(handle, open, silent)
    open = open == true
    local changed = handle.open ~= open
    handle.open = open
    if IsValid(handle.panel) then
        pcall(function() handle.panel:Show(open and handle.visible ~= false) end)
    end
    if IsValid(handle.button) then
        pcall(function() handle.button:SetVariant(open and 1 or 0) end)
    end
    ApplyReminderVisibility(handle)
    if open then RefreshLayout(handle) end
    if changed and not silent and type(handle.onToggle) == "function" then
        pcall(handle.onToggle, open, handle)
    end
end

local function RefreshOpenHandles()
    for handle in pairs(handles) do
        RefreshLayout(handle)
    end
end

local UITrackerHud = {}

function UITrackerHud.Create(opts)
    opts = opts or {}
    local form = rawget(_G, "mainForm") or Try(common.GetAddonMainForm, ADDON_NAME)
    if not form then return nil end
    local group = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    if not group then
        pcall(common.LogError, ADDON_NAME, "tracker: template group " .. GROUP .. " not found")
        return nil
    end
    local function Desc(templateName)
        return Try(function() return group:GetWidget(templateName) end)
    end

    local buttonDesc = Desc("TrackerButton")
    local buttonIconDesc = Desc("TrackerButtonIcon")
    local panelDesc = Desc("TrackerPanel")
    local dividerDesc = Desc("TrackerDivider")
    local strikeDesc = Desc("TrackerStrike")
    local trackDesc = Desc("TrackerProgressTrack")
    local fillDesc = Desc("TrackerProgressFill")
    local titleDesc = Desc("TrackerTitle")
    local balanceDesc = Desc("TrackerBalance")
    local eventDesc = Desc("TrackerEvent")
    local rowLabelDesc = Desc("TrackerRowLabel")
    local rowStatusDesc = Desc("TrackerRowStatus")
    local nextRunDesc = Desc("TrackerNextRun")
    local reminderDesc = Desc("TrackerReminder")
    local reminderTextDesc = Desc("TrackerReminderText")
    local reminderAccentSoonDesc = Desc("TrackerReminderAccentSoon")
    local reminderAccentActiveDesc = Desc("TrackerReminderAccentActive")
    local reminderAccentInfoDesc = Desc("TrackerReminderAccentInfo")
    local reminderAccentBadDesc = Desc("TrackerReminderAccentBad")
    if not (buttonDesc and buttonIconDesc and panelDesc and dividerDesc and strikeDesc and trackDesc and fillDesc
        and titleDesc and balanceDesc and eventDesc and rowLabelDesc and rowStatusDesc and nextRunDesc
        and reminderDesc and reminderTextDesc and reminderAccentSoonDesc and reminderAccentActiveDesc
        and reminderAccentInfoDesc and reminderAccentBadDesc) then
        pcall(common.LogError, ADDON_NAME, "tracker: required templates are missing")
        return nil
    end

    local screenW, screenH = GetScreenSize()
    local bx = Clamp(tonumber(opts.x) or 32, SCREEN_MARGIN,
        math.max(SCREEN_MARGIN, screenW - BUTTON_SIZE - SCREEN_MARGIN))
    local by = Clamp(tonumber(opts.y) or 190, SCREEN_MARGIN,
        math.max(SCREEN_MARGIN, screenH - BUTTON_SIZE - SCREEN_MARGIN))
    local name = opts.name or "UITrackerHud"

    local button = Try(function() return form:CreateChildByDesc(buttonDesc) end)
    if not button then return nil end
    pcall(function() button:SetName(name .. "Button") end)
    pcall(function() button:SetPriority(tonumber(opts.buttonPriority) or BUTTON_PRIORITY) end)
    SetPlacement(button, bx, by, BUTTON_SIZE, BUTTON_SIZE)
    pcall(function() button:Show(true) end)

    local buttonId = Try(function() return button:GetId() end)
    if not buttonId then
        pcall(function() button:DestroyWidget() end)
        return nil
    end
    local buttonText = Child(button, "TrackerButtonText")
    if buttonText then SetText(buttonText, opts.launcherText or "T") end

    local buttonIcon = Try(function() return form:CreateChildByDesc(buttonIconDesc) end)
    if not buttonIcon then
        pcall(function() button:DestroyWidget() end)
        pcall(common.LogError, ADDON_NAME, "tracker: failed to create launcher icon")
        return nil
    end
    pcall(function() button:AddChild(buttonIcon) end)
    pcall(function() buttonIcon:SetName(name .. "ButtonIcon") end)
    pcall(function() buttonIcon:SetPriority(6) end)
    SetPlacement(buttonIcon, 6, 6, 20, 20)
    pcall(function() buttonIcon:Show(false) end)

    local panel = Try(function() return form:CreateChildByDesc(panelDesc) end)
    if not panel then
        pcall(function() button:DestroyWidget() end)
        return nil
    end
    pcall(function() panel:SetName(name .. "Panel") end)
    pcall(function() panel:SetPriority(tonumber(opts.panelPriority) or PANEL_PRIORITY) end)
    SetPlacement(panel, 0, 0, PANEL_WIDTH, PANEL_HEIGHT)
    pcall(function() panel:Show(true) end)

    local panelId = Try(function() return panel:GetId() end)
    if not panelId then
        pcall(function() panel:DestroyWidget() end)
        pcall(function() button:DestroyWidget() end)
        return nil
    end

    local function Part(desc, partName, priority)
        local widget = Try(function() return form:CreateChildByDesc(desc) end)
        if not widget then return nil end
        pcall(function() panel:AddChild(widget) end)
        pcall(function() widget:SetName(name .. partName) end)
        if priority then pcall(function() widget:SetPriority(priority) end) end
        pcall(function() widget:Show(true) end)
        return widget
    end

    local w = {
        divider = Part(dividerDesc, "Divider", 1),
        title = Part(titleDesc, "Title", 5),
        balance = Part(balanceDesc, "Balance", 5),
        event = Part(eventDesc, "Event", 5),
        dailyLabel = Part(rowLabelDesc, "DailyLabel", 5),
        dailyStatus = Part(rowStatusDesc, "DailyStatus", 5),
        strike = Part(strikeDesc, "Strike", 6),
        weeklyLabel = Part(rowLabelDesc, "WeeklyLabel", 5),
        weeklyStatus = Part(rowStatusDesc, "WeeklyStatus", 5),
        weeklyStrike = Part(strikeDesc, "WeeklyStrike", 6),
        track = Part(trackDesc, "ProgressTrack", 1),
        fill = Part(fillDesc, "ProgressFill", 2),
        nextRun = Part(nextRunDesc, "NextRun", 5),
    }
    if not (w.divider and w.title and w.balance and w.event and w.dailyLabel and w.dailyStatus
        and w.strike and w.weeklyLabel and w.weeklyStatus and w.weeklyStrike and w.track and w.fill
        and w.nextRun) then
        pcall(function() panel:DestroyWidget() end)
        pcall(function() button:DestroyWidget() end)
        pcall(common.LogError, ADDON_NAME, "tracker: failed to create panel widgets")
        return nil
    end

    SetPlacement(w.divider, DIVIDER_X, DIVIDER_Y, DIVIDER_W, DIVIDER_H)
    SetPlacement(w.title, TITLE_X, TITLE_Y, TITLE_W, TITLE_H)
    SetPlacement(w.balance, BALANCE_X, BALANCE_Y, BALANCE_W, BALANCE_H)
    SetPlacement(w.event, EVENT_X, EVENT_Y, EVENT_W, EVENT_H)
    SetPlacement(w.dailyLabel, LABEL_X, DAILY_Y, LABEL_W, ROW_H)
    SetPlacement(w.dailyStatus, STATUS_X, DAILY_Y, STATUS_W, ROW_H)
    SetPlacement(w.strike, LABEL_X, STRIKE_Y, LABEL_W, STRIKE_H)
    SetPlacement(w.weeklyLabel, LABEL_X, WEEKLY_Y, LABEL_W, ROW_H)
    SetPlacement(w.weeklyStatus, STATUS_X, WEEKLY_Y, STATUS_W, ROW_H)
    SetPlacement(w.weeklyStrike, LABEL_X, WEEKLY_STRIKE_Y, LABEL_W, STRIKE_H)
    SetPlacement(w.track, PROGRESS_X, PROGRESS_Y, PROGRESS_W, PROGRESS_H)
    SetPlacement(w.fill, PROGRESS_X, PROGRESS_Y, 1, PROGRESS_H)
    SetPlacement(w.nextRun, LABEL_X, NEXTRUN_Y, PROGRESS_W, NEXTRUN_H)

    local reminderPanel = Try(function() return form:CreateChildByDesc(reminderDesc) end)
    local reminderText = reminderPanel and Try(function() return form:CreateChildByDesc(reminderTextDesc) end) or nil
    if not (reminderPanel and reminderText) then
        if reminderPanel and IsValid(reminderPanel) then
            pcall(function() reminderPanel:DestroyWidget() end)
        end
        pcall(function() panel:DestroyWidget() end)
        pcall(function() button:DestroyWidget() end)
        pcall(common.LogError, ADDON_NAME, "tracker: failed to create reminder widgets")
        return nil
    end
    pcall(function() reminderPanel:SetName(name .. "Reminder") end)
    pcall(function() reminderPanel:SetPriority((tonumber(opts.panelPriority) or PANEL_PRIORITY) + 5) end)
    SetPlacement(reminderPanel, 0, 0, REMINDER_WIDTH, REMINDER_HEIGHT)
    pcall(function() reminderPanel:AddChild(reminderText) end)
    pcall(function() reminderText:SetName(name .. "ReminderText") end)
    pcall(function() reminderText:SetPriority(5) end)
    pcall(function() reminderText:Show(true) end)
    SetPlacement(reminderText, REMINDER_TEXT_PAD, 0,
        REMINDER_WIDTH - REMINDER_TEXT_PAD - REMINDER_TEXT_RIGHT_PAD, REMINDER_HEIGHT)

    local function CreateReminderAccent(desc, suffix)
        local accent = Try(function() return form:CreateChildByDesc(desc) end)
        if not accent then return nil end
        pcall(function() reminderPanel:AddChild(accent) end)
        pcall(function() accent:SetName(name .. "ReminderAccent" .. suffix) end)
        pcall(function() accent:SetPriority(2) end)
        pcall(function() accent:Show(false) end)
        SetPlacement(accent, 10, 8, 3, 16)
        return accent
    end
    local reminderAccents = {
        soon = CreateReminderAccent(reminderAccentSoonDesc, "Soon"),
        active = CreateReminderAccent(reminderAccentActiveDesc, "Active"),
        info = CreateReminderAccent(reminderAccentInfoDesc, "Info"),
        bad = CreateReminderAccent(reminderAccentBadDesc, "Bad"),
    }
    if not (reminderAccents.soon and reminderAccents.active
        and reminderAccents.info and reminderAccents.bad) then
        pcall(function() reminderPanel:DestroyWidget() end)
        pcall(function() panel:DestroyWidget() end)
        pcall(function() button:DestroyWidget() end)
        pcall(common.LogError, ADDON_NAME, "tracker: failed to create reminder accents")
        return nil
    end

    pcall(function() reminderPanel:Show(true) end)
    w.reminderPanel = reminderPanel
    w.reminderText = reminderText
    w.reminderAccents = reminderAccents

    local handle = {
        name = name,
        button = button,
        panel = panel,
        buttonId = buttonId,
        panelId = panelId,
        widgets = w,
        buttonText = buttonText,
        buttonIcon = buttonIcon,
        iconKey = nil,
        visible = true,
        data = {},
        open = false,
        x = bx,
        y = by,
        dragKey = opts.dragKey or "IrkallaFarmer.TrackerHud",
        launcherText = opts.launcherText or "T",
        reminderWidth = math.max(80, tonumber(opts.reminderWidth) or REMINDER_WIDTH),
        onToggle = type(opts.onToggle) == "function" and opts.onToggle or nil,
    }
    handles[handle] = true
    buttonsById[buttonId] = handle

    ApplyData(handle, opts.data, true)
    RefreshLayout(handle)
    ApplyOpen(handle, opts.open == true, true)
    if opts.icon ~= nil then
        UITrackerHud.SetIcon(handle, opts.icon)
    end

    if DnD and type(DnD.Init) == "function" then
        local ok, err = pcall(DnD.Init, button, button, handle.dragKey, true)
        if not ok then
            pcall(common.LogError, ADDON_NAME, "tracker: DnD.Init failed: " .. tostring(err))
        end
    else
        pcall(common.LogError, ADDON_NAME, "tracker: LibDnD is not available, dragging is disabled")
    end
    RefreshLayout(handle)
    return handle
end

function UITrackerHud.SetData(handle, data)
    if not handles[handle] or type(data) ~= "table" then return false end
    ApplyData(handle, data, false)
    return true
end

function UITrackerHud.GetData(handle)
    if not handles[handle] then return nil end
    return CloneData(handle.data)
end

function UITrackerHud.SetTitle(handle, value)
    return UITrackerHud.SetData(handle, { title = value })
end

function UITrackerHud.SetBalance(handle, value)
    return UITrackerHud.SetData(handle, { balance = value })
end

function UITrackerHud.SetEvent(handle, value)
    return UITrackerHud.SetData(handle, { event = value })
end

function UITrackerHud.SetNextRun(handle, value)
    return UITrackerHud.SetData(handle, { nextRun = value })
end

function UITrackerHud.SetDaily(handle, label, text, state, strike)
    if not handles[handle] then return false end
    local patch = { dailyLabel = label, dailyText = text }
    if state ~= nil then
        local plainState = string.lower(ToPlain(state))
        patch.dailyState = plainState
        if strike == nil then patch.dailyStrike = (plainState == "done") end
    end
    if strike ~= nil then patch.dailyStrike = strike == true end
    return UITrackerHud.SetData(handle, patch)
end

function UITrackerHud.SetWeekly(handle, label, text, progress, state, strike)
    if not handles[handle] then return false end
    local patch = { weeklyLabel = label, weeklyText = text }
    if progress ~= nil then patch.weeklyProgress = tonumber(progress) or 0 end
    if state ~= nil then
        local plainState = string.lower(ToPlain(state))
        patch.weeklyState = plainState
        if strike == nil then patch.weeklyStrike = (plainState == "done") end
    end
    if strike ~= nil then patch.weeklyStrike = strike == true end
    return UITrackerHud.SetData(handle, patch)
end

function UITrackerHud.SetReminder(handle, text, state)
    if not handles[handle] then return false end
    if text == nil and state == nil then return false end
    local patch = {}
    if text ~= nil then patch.reminder = text end
    if state ~= nil then patch.reminderState = state end
    return UITrackerHud.SetData(handle, patch)
end

function UITrackerHud.SetLauncherText(handle, text)
    if not handles[handle] then return false end
    handle.launcherText = text or ""
    local buttonText = Child(handle.button, "TrackerButtonText")
    if buttonText then SetText(buttonText, handle.launcherText) end
    if handle.iconKey == nil then
        if IsValid(handle.buttonText) then pcall(function() handle.buttonText:Show(true) end) end
    end
    return true
end

function UITrackerHud.SetIcon(handle, texture)
    if not handles[handle] then return false end
    local icon = handle.buttonIcon
    local text = handle.buttonText
    if texture == nil then
        handle.iconKey = nil
        if IsValid(icon) then pcall(function() icon:Show(false) end) end
        if IsValid(text) then pcall(function() text:Show(true) end) end
        return true
    end
    local key = Try(function() return common.GetIntIdFromResource(texture) end)
    if type(key) ~= "number" then key = texture end
    if not IsValid(icon) then
        if IsValid(text) then pcall(function() text:Show(true) end) end
        return false
    end
    if handle.iconKey ~= key then
        local ok = pcall(function() icon:SetBackgroundTexture(texture) end)
        if not ok then
            handle.iconKey = nil
            pcall(function() icon:Show(false) end)
            if IsValid(text) then pcall(function() text:Show(true) end) end
            return false
        end
        handle.iconKey = key
    end
    pcall(function() icon:Show(true) end)
    if IsValid(text) then pcall(function() text:Show(false) end) end
    return true
end

function UITrackerHud.SetVisible(handle, visible)
    if not handles[handle] then return false end
    visible = visible == true
    handle.visible = visible
    if IsValid(handle.button) then pcall(function() handle.button:Show(visible) end) end
    if IsValid(handle.panel) then pcall(function() handle.panel:Show(visible and handle.open == true) end) end
    ApplyReminderVisibility(handle)
    return true
end

function UITrackerHud.Toggle(handle)
    if not handles[handle] then return end
    ApplyOpen(handle, not handle.open, false)
end

function UITrackerHud.Open(handle)
    if not handles[handle] then return end
    ApplyOpen(handle, true, false)
end

function UITrackerHud.Close(handle)
    if not handles[handle] then return end
    ApplyOpen(handle, false, false)
end

function UITrackerHud.IsOpen(handle)
    return handles[handle] ~= nil and handle.open == true
end

function UITrackerHud.RefreshLayout(handle)
    if handles[handle] then RefreshLayout(handle) end
end

function UITrackerHud.Destroy(handle)
    if not handle then return end
    handles[handle] = nil
    if handle.buttonId then buttonsById[handle.buttonId] = nil end
    if DnD and type(DnD.Remove) == "function" and IsValid(handle.button) then
        pcall(DnD.Remove, handle.button)
    end
    if handle.widgets and IsValid(handle.widgets.reminderPanel) then
        pcall(function() handle.widgets.reminderPanel:DestroyWidget() end)
    end
    if IsValid(handle.panel) then
        pcall(function() handle.panel:DestroyWidget() end)
    end
    if IsValid(handle.button) then
        pcall(function() handle.button:DestroyWidget() end)
    end
    handle.open = false
end

local function OnLauncherClick(params)
    if type(params) ~= "table" or params.active == false then return end
    if DnD and rawget(DnD, "JustDropped") then return end
    local widget = params.widget
    if not IsValid(widget) then return end
    local id = Try(function() return widget:GetId() end)
    local handle = id and buttonsById[id]
    if not handle then return end
    UITrackerHud.Toggle(handle)
end

if not handlerRegistered then
    handlerRegistered = true
    pcall(common.RegisterReactionHandler, OnLauncherClick, REACTION_LAUNCHER)
end

if not layoutHookRegistered then
    layoutHookRegistered = true
    pcall(common.RegisterEventHandler, function()
        RefreshOpenHandles()
    end, "EVENT_POS_CONVERTER_CHANGED")
    if DnD then
        local previousLayout = DnD.OnLayoutChanged
        DnD.OnLayoutChanged = function()
            if type(previousLayout) == "function" then pcall(previousLayout) end
            RefreshOpenHandles()
        end
    end
end

Global("UITrackerHud", UITrackerHud)

-- Usage:
-- local tracker = UITrackerHud.Create({
--     name = "MyTracker",
--     x = 32, y = 190,
--     launcherText = "T",
--     dragKey = "MyAddon.TrackerHud",
--     data = {
--         title = Wide("Иркалла"),
--         balance = Wide("12 345"),
--         event = Wide("Событие: Пылающая бездна"),
--         dailyLabel = Wide("Ежедневные задания"),
--         dailyText = Wide("Не выполнено"),
--         dailyState = "todo",      -- done | todo | warn | bad
--         weeklyLabel = Wide("Недельные задания"),
--         weeklyText = Wide("3 / 7"),
--         weeklyProgress = 3 / 7,   -- 0..1
--         weeklyState = "warn",
--         weeklyStrike = false,
--         nextRun = Wide("Сброс через 2 ч 15 мин"),
--         reminder = Wide("Событие через 15 мин"),
--         reminderState = "soon",   -- soon | active | info | bad
--     },
--     icon = nil,                   -- TextureId; nil = launcherText
--     onToggle = function(open, handle) end,
-- })
-- UITrackerHud.SetDaily(tracker, Wide("Ежедневные задания"), Wide("Выполнено"), "done")
-- UITrackerHud.SetWeekly(tracker, Wide("Недельные задания"), Wide("3 / 7"), 3 / 7, "warn", false)
-- UITrackerHud.SetReminder(tracker, Wide("Событие уже идёт"), "active")
-- UITrackerHud.SetIcon(tracker, texture) / SetVisible(tracker, true)
-- UITrackerHud.Toggle(tracker) / Open / Close / IsOpen / RefreshLayout / Destroy
