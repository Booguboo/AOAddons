-- IrkallaFarmer: HUD built on the UIReference TrackerHud templates.

local IF = IrkallaFarmer
local U = IF.Util

local UI = {}
IF.UI = UI

local TRACKER_DRAG_KEY = "Hud"

local TITLE_TEXT = "Иркалла"
local DAILY_LABEL_TEXT = "Указ Иркаллы"
local WEEKLY_LABEL_TEXT = "Воля Иркаллы"
local WEEKLY_TARGET = 3

local ui = {
    tracker = nil,
    badge = nil,
    dndLayoutHooked = false,
    badgeCreateLogged = false,
    retryScheduled = false,
    retryToken = nil,
    retryCallId = nil,
    loggedModuleMissing = false,
    loggedCreateFailure = false,
    layerPriorityApplied = false,
    layerPriorityLogged = false,
}

local function HasAvatar()
    local ok, exists = pcall(function() return avatar.IsExist() end)
    return ok and exists == true
end

local function GetTrackerApi()
    return rawget(_G, "UITrackerHud")
end

local function GetBadgeApi()
    return rawget(_G, "UIBadge")
end

local function GetMainForm()
    local form = rawget(_G, "mainForm")
    if form then return form end
    local ok, res = pcall(common.GetAddonMainForm, "IrkallaFarmer")
    if ok and res then return res end
    return nil
end

local function ReadPriority(widget)
    if not widget then return nil end
    local ok, value = pcall(function() return widget:GetPriority() end)
    if not ok then return nil end
    value = tonumber(value)
    return value
end

local function FindStateChild(names)
    local stateForm = rawget(_G, "stateMainForm")
    if not stateForm then return nil end
    for _, name in ipairs(names) do
        local widget = U.Try(function() return stateForm:GetChildUnchecked(name, false) end)
        if widget then return widget end
        widget = U.Try(function() return stateForm:GetChildChecked(name, false) end)
        if widget then return widget end
    end
    return nil
end

-- Places the addon form between the minimap (below) and the bag window (above).
local function ResolveLayerPriority()
    local stateForm = rawget(_G, "stateMainForm")
    if not stateForm then return nil end

    local minimap = FindStateChild({ "Minimap", "ContextOverlayMap" })
    local lower = ReadPriority(minimap)

    local bag = FindStateChild({ "ContextBag" })
    if not bag then
        bag = U.Try(function() return common.GetAddonMainForm("ContextBag") end)
    end
    local upper = ReadPriority(bag)

    local target = nil
    if lower and upper and upper - lower >= 2 then
        target = math.floor((lower + upper) / 2)
        if target <= lower then target = lower + 1 end
        if target >= upper then target = upper - 1 end
    elseif upper and not lower then
        target = upper - 1
    elseif lower and not upper then
        target = lower + 1
    end
    return target, lower, upper
end

local function ApplyLayerPriority()
    if ui.layerPriorityApplied then return true end
    local form = GetMainForm()
    if not form then return false end
    local target, lower, upper = ResolveLayerPriority()
    if not target then return false end
    local current = ReadPriority(form)
    if current ~= target then
        local ok = pcall(function() form:SetPriority(target) end)
        if not ok then return false end
        if not ui.layerPriorityLogged then
            ui.layerPriorityLogged = true
            U.Log("layer priority: " .. tostring(current) .. " -> " .. tostring(target)
                .. " (minimap=" .. tostring(lower) .. ", bag=" .. tostring(upper) .. ")")
        end
    end
    ui.layerPriorityApplied = true
    return true
end

local function ClearInitRetry()
    if not ui.retryScheduled then return end
    ui.retryScheduled = false
    ui.retryToken = nil
    if ui.retryCallId ~= nil and common and common.CancelDelayedCall then
        pcall(common.CancelDelayedCall, ui.retryCallId)
    end
    ui.retryCallId = nil
end

local function ScheduleInitRetry()
    if ui.retryScheduled then return end
    if not (common and common.DelayedCall) then return end
    ui.retryScheduled = true
    local token = {}
    ui.retryToken = token
    local function Run()
        if ui.retryToken ~= token then return end
        ui.retryToken = nil
        ui.retryScheduled = false
        ui.retryCallId = nil
        UI.Init()
    end
    local ok, callId = pcall(common.DelayedCall, 500, Run)
    if not ok then
        ui.retryToken = nil
        ui.retryScheduled = false
        ui.retryCallId = nil
    else
        ui.retryCallId = callId
    end
end

-- Daily-quest badge (UIReference Badge module) --------------------------------

local function DestroyBadge()
    local api = GetBadgeApi()
    if api and ui.badge then
        pcall(api.Destroy, ui.badge)
    end
    ui.badge = nil
end

local function EnsureLayoutHook()
    if ui.dndLayoutHooked or not DnD then return end
    ui.dndLayoutHooked = true
    local previous = DnD.OnLayoutChanged
    DnD.OnLayoutChanged = function()
        if type(previous) == "function" then pcall(previous) end
        local api = GetBadgeApi()
        if api and ui.badge and U.IsValid(ui.badge) then
            pcall(api.Reposition, ui.badge)
        end
    end
end

local function EnsureBadge()
    local api = GetBadgeApi()
    if not api or not ui.tracker or not U.IsValid(ui.tracker.button) then
        return nil
    end
    if ui.badge and U.IsValid(ui.badge) then
        return ui.badge
    end

    ui.badge = nil
    local ok, badge = pcall(api.Attach, ui.tracker.button, {
        name = "IrkallaFarmerDailyBadge",
        mode = "dot",
        kind = "danger",
        corner = "top-right",
        offsetX = -6,
        offsetY = 2,
        priority = 840,
    })
    if ok and badge then
        ui.badge = badge
        ui.badgeCreateLogged = false
        return badge
    end

    if not ui.badgeCreateLogged then
        ui.badgeCreateLogged = true
        U.Log("daily badge create failed")
    end
    return nil
end

local function RepositionBadge()
    local api = GetBadgeApi()
    if api and ui.badge and U.IsValid(ui.badge) then
        pcall(api.Reposition, ui.badge)
    end
end

local function SetBadgeVisible(visible)
    local api = GetBadgeApi()
    if not api or not ui.badge then return end
    if visible then
        RepositionBadge()
    end
    pcall(api.SetVisible, ui.badge, visible == true)
end

local function IsDailyBadgeNeeded(view)
    if not view or not ui.tracker then return false end
    if ui.tracker.open == true then return false end
    if not (view.hasAnchor and view.dailyKnown) then return false end
    return view.dailyTaken ~= true and view.dailyDone ~= true
end

local function UpdateBadge(view)
    if not EnsureBadge() then return end
    SetBadgeVisible(IsDailyBadgeNeeded(view))
end

function UI.OnTrackerToggle(open, handle)
    if open == true then
        SetBadgeVisible(false)
        return
    end
    local model = IF.Model
    local view = model and model.GetView and model.GetView() or nil
    if view then
        UpdateBadge(view)
    else
        SetBadgeVisible(false)
    end
end

pcall(common.RegisterEventHandler, function()
    RepositionBadge()
end, "EVENT_POS_CONVERTER_CHANGED")

local function CreateTracker()
    local api = GetTrackerApi()
    if not api then
        if not ui.loggedModuleMissing then
            ui.loggedModuleMissing = true
            U.Log("TrackerHud module is not loaded")
        end
        return nil
    end
    local ok, handle = pcall(api.Create, {
        name = "IrkallaFarmerTracker",
        x = 32,
        y = 190,
        launcherText = "T",
        dragKey = TRACKER_DRAG_KEY,
        reminderWidth = 320,
        onToggle = function(open, handle)
            UI.OnTrackerToggle(open, handle)
        end,
        data = {
            title = U.Wide(TITLE_TEXT),
            dailyLabel = U.Wide(DAILY_LABEL_TEXT),
            weeklyLabel = U.Wide(WEEKLY_LABEL_TEXT),
        },
    })
    if ok and handle then
        ui.loggedCreateFailure = false
        return handle
    end
    if not ui.loggedCreateFailure then
        ui.loggedCreateFailure = true
        U.Log("TrackerHud create failed")
    end
    return nil
end

local function BuildDaily(view)
    if not view.dailyKnown then
        return "-", "todo", false
    end
    if view.dailyDone then
        return "СДЕЛАНО", "done", true
    end
    if view.dailyTaken then
        return "ВЗЯТО", "done", false
    end
    return "НЕ ВЗЯТО", "bad", false
end

local function BuildWeekly(view)
    if view.weeklyDone then
        return "СДЕЛАНО", "done", true
    end
    if view.weeklyReady then
        return "ГОТОВО", "done", false
    end
    if view.weeklyTaken then
        return "ВЗЯТО", "done", false
    end
    return "НЕ ВЗЯТО", "bad", false
end

local function BuildWeeklyLabel(view)
    local best = math.floor(tonumber(view.weeklyBest) or 0)
    return WEEKLY_LABEL_TEXT .. " " .. tostring(best) .. "/" .. tostring(WEEKLY_TARGET)
end

local function BuildEventText(view)
    if not (view.hasAnchor and view.eventName) then
        return "Сегодня: ивент не определён"
    end
    local text = "Сегодня: " .. view.eventName
    if view.reminderMode == "soon" then
        return text .. " · через " .. U.FormatCountdown(view.reminderMs)
    end
    if view.reminderMode == "active" then
        return text .. " · идёт сейчас"
    end
    return text
end

local function BuildNextRunText(view)
    if not view.hasAnchor then
        return "Ближайший запуск: -"
    end
    if view.nextStartClock then
        return "Ближайший запуск: " .. view.nextStartClock
    end
    return "На сегодня запусков больше нет"
end

local function BuildReminder(view)
    if view.hasAnchor and view.eventName then
        if view.reminderMode == "soon" then
            return U.Wide(view.eventName .. " через " .. U.FormatCountdown(view.reminderMs)), "soon"
        end
        if view.reminderMode == "active" then
            return U.Wide(view.eventName .. " идёт сейчас"), "active"
        end
    end
    return U.Wide(""), "soon"
end

function UI.Bind()
    local api = GetTrackerApi()
    if ui.tracker and api then
        if U.IsValid(ui.tracker.button) and U.IsValid(ui.tracker.panel) then
            ClearInitRetry()
            EnsureLayoutHook()
            EnsureBadge()
            SetBadgeVisible(false)
            return true
        end
        DestroyBadge()
        pcall(api.Destroy, ui.tracker)
        ui.tracker = nil
    end

    ui.tracker = CreateTracker()
    if not ui.tracker then return false end

    ClearInitRetry()
    EnsureLayoutHook()
    EnsureBadge()
    SetBadgeVisible(false)
    if not HasAvatar() and api then
        pcall(api.SetVisible, ui.tracker, false)
    end
    return true
end

function UI.Refresh()
    ApplyLayerPriority()
    local api = GetTrackerApi()
    if not HasAvatar() then
        if api and ui.tracker and U.IsValid(ui.tracker.button) then
            pcall(api.SetVisible, ui.tracker, false)
        end
        SetBadgeVisible(false)
        return
    end

    local view = IF.Model.GetView()

    if not api then return end
    if not ui.tracker or not U.IsValid(ui.tracker.button) or not U.IsValid(ui.tracker.panel) then
        if not UI.Bind() then return end
        api = GetTrackerApi()
        if not api then return end
    end
    pcall(api.SetVisible, ui.tracker, true)

    local dailyText, dailyState, dailyStrike = BuildDaily(view)
    local weeklyText, weeklyState, weeklyStrike = BuildWeekly(view)
    local reminderText, reminderState = BuildReminder(view)

    local balanceText = "-"
    if view.currencyValue ~= nil then
        balanceText = U.FormatNumber(view.currencyValue)
    end

    pcall(api.SetData, ui.tracker, {
        title = U.Wide(TITLE_TEXT),
        balance = U.Wide(balanceText),
        event = U.Wide(BuildEventText(view)),
        dailyLabel = U.Wide(DAILY_LABEL_TEXT),
        dailyText = U.Wide(dailyText),
        dailyState = dailyState,
        dailyStrike = dailyStrike,
        weeklyLabel = U.Wide(BuildWeeklyLabel(view)),
        weeklyText = U.Wide(weeklyText),
        weeklyProgress = (tonumber(view.weeklyBest) or 0) / WEEKLY_TARGET,
        weeklyState = weeklyState,
        weeklyStrike = weeklyStrike,
        nextRun = U.Wide(BuildNextRunText(view)),
        reminder = reminderText,
        reminderState = reminderState,
    })
    pcall(api.SetIcon, ui.tracker, view.currencyIcon)
    UpdateBadge(view)
end

function UI.Init()
    ClearInitRetry()
    ui.layerPriorityApplied = false
    local api = GetTrackerApi()
    DestroyBadge()
    if ui.tracker and api then
        pcall(api.Destroy, ui.tracker)
    end
    ui.tracker = nil
    if DnD and DnD.Clear then
        pcall(DnD.Clear)
    end

    if not UI.Bind() then
        ScheduleInitRetry()
        return false
    end

    UI.Refresh()
    U.Log("HUD initialized")
    return true
end

function UI.ResetForAvatar()
    UI.Refresh()
end
