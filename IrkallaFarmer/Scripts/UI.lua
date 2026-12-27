-- IrkallaFarmer: currency-icon toggle button and popup menu.
-- Popup positioning/toggle behaviour follows BossMarkersV1 QuickMenu.

local IF = IrkallaFarmer
local U = IF.Util

local UI = {}
IF.UI = UI

local ADDON_NAME = "IrkallaFarmer"

local MENU_WIDTH = 380
local MENU_BASE_HEIGHT = 148
local MENU_REMINDER_SHIFT = 24
local BUTTON_SIZE = 30
local MENU_GAP = 10
local SCREEN_MARGIN = 8
local BUTTON_REMINDER_WIDTH = 340
local BUTTON_REMINDER_HEIGHT = 26
local BUTTON_REMINDER_GAP = 8

local TITLE_TEXT = "Иркалла"
local WEEKLY_LABEL_TEXT = "Воля Иркаллы"

local BODY_POSITIONS = {
    { field = "eventText", y = 38 },
    { field = "nextRunText", y = 62 },
    { field = "dailyLabel", y = 88 },
    { field = "dailyTaken", y = 88 },
    { field = "dailyNotTaken", y = 88 },
    { field = "dailyUnknown", y = 88 },
    { field = "dailyStrike", y = 98 },
    { field = "weeklyLabel", y = 114 },
    { field = "weeklyProgress", y = 114 },
    { field = "weeklyTaken", y = 114 },
    { field = "weeklyNotTaken", y = 114 },
    { field = "weeklyStrike", y = 124 },
}

local ui = {
    menu = nil,
    menuRaw = nil,
    button = nil,
    buttonRaw = nil,
    buttonIcon = nil,
    title = nil,
    balance = nil,
    reminderSoon = nil,
    reminderActive = nil,
    buttonReminderPanel = nil,
    buttonReminderSoon = nil,
    buttonReminderActive = nil,
    eventText = nil,
    nextRunText = nil,
    dailyLabel = nil,
    dailyTaken = nil,
    dailyNotTaken = nil,
    dailyUnknown = nil,
    dailyStrike = nil,
    weeklyLabel = nil,
    weeklyProgress = nil,
    weeklyTaken = nil,
    weeklyNotTaken = nil,
    weeklyStrike = nil,
    bodyRaw = {},
    open = false,
    layoutReminder = false,
    appliedIconIds = {},
    retryScheduled = false,
}

local function ResetBindings()
    ui.menu = nil
    ui.menuRaw = nil
    ui.button = nil
    ui.buttonRaw = nil
    ui.buttonIcon = nil
    ui.title = nil
    ui.balance = nil
    ui.reminderSoon = nil
    ui.reminderActive = nil
    ui.buttonReminderPanel = nil
    ui.buttonReminderSoon = nil
    ui.buttonReminderActive = nil
    ui.eventText = nil
    ui.nextRunText = nil
    ui.dailyLabel = nil
    ui.dailyTaken = nil
    ui.dailyNotTaken = nil
    ui.dailyUnknown = nil
    ui.dailyStrike = nil
    ui.weeklyLabel = nil
    ui.weeklyProgress = nil
    ui.weeklyTaken = nil
    ui.weeklyNotTaken = nil
    ui.weeklyStrike = nil
    ui.bodyRaw = {}
    ui.appliedIconIds = {}
    ui.layoutReminder = false
end

local function GetForm()
    local form = rawget(_G, "mainForm")
    if form then return form end
    local ok, res = pcall(common.GetAddonMainForm, ADDON_NAME)
    if ok and res then return res end
    return nil
end

local function GetRawWidget(widget)
    if not widget then return nil end
    local ok, raw = pcall(function()
        if widget.GetRaw then
            return widget:GetRaw()
        end
    end)
    if ok and raw then return raw end
    return widget
end

local function HasAvatar()
    local ok, exists = pcall(function() return avatar.IsExist() end)
    return ok and exists == true
end

local function Clamp(value, low, high)
    if value < low then return low end
    if value > high then return high end
    return value
end

local function GetScreenSize()
    local params = U.Try(function() return common.GetPosConverterParams() end)
    if type(params) == "table" then
        return tonumber(params.fullVirtualSizeX) or 1600,
            tonumber(params.fullVirtualSizeY) or 900
    end
    return 1600, 900
end

local function GetButtonPosition()
    if not U.IsValid(ui.buttonRaw) then return nil, nil end
    local place = U.Try(function() return ui.buttonRaw:GetPlacementPlain() end)
    if type(place) ~= "table" then return nil, nil end
    local x = tonumber(place.posX)
    local y = tonumber(place.posY)
    if not x or not y then return nil, nil end
    return x, y
end

local function SetRect(widget, x, y, width, height)
    if not U.IsValid(widget) then return end
    pcall(function()
        widget:SetPlacementPlain({
            alignX = WIDGET_ALIGN_LOW,
            alignY = WIDGET_ALIGN_LOW,
            posX = x,
            posY = y,
            highPosX = 0,
            highPosY = 0,
            sizeX = width,
            sizeY = height,
        })
    end)
end

local function PositionButtonReminders()
    if not U.IsValid(ui.buttonReminderPanel) then return end
    local buttonX, buttonY = GetButtonPosition()
    if not buttonX then return end

    local screenW, screenH = GetScreenSize()
    local width = math.min(BUTTON_REMINDER_WIDTH, math.max(80, screenW - SCREEN_MARGIN * 2))

    -- Keep the reminder panel on the same side the menu would open, vertically
    -- centered with the button, and inside the screen bounds.
    local x
    if buttonX + BUTTON_SIZE / 2 <= screenW / 2 then
        x = buttonX + BUTTON_SIZE + BUTTON_REMINDER_GAP
    else
        x = buttonX - width - BUTTON_REMINDER_GAP
    end
    local maxX = math.max(SCREEN_MARGIN, screenW - width - SCREEN_MARGIN)
    x = Clamp(x, SCREEN_MARGIN, maxX)

    local y = buttonY + math.floor((BUTTON_SIZE - BUTTON_REMINDER_HEIGHT) / 2)
    local maxY = math.max(SCREEN_MARGIN, screenH - BUTTON_REMINDER_HEIGHT - SCREEN_MARGIN)
    y = Clamp(y, SCREEN_MARGIN, maxY)

    SetRect(ui.buttonReminderPanel, x, y, width, BUTTON_REMINDER_HEIGHT)
end

-- Places the popup beside the button: right on the left half of the screen,
-- left on the right half, clamped to screen bounds. Same logic as BM QuickMenu.
local function ApplyMenuLayout(reminderVisible)
    local shift = reminderVisible and MENU_REMINDER_SHIFT or 0
    local menuHeight = MENU_BASE_HEIGHT + shift

    local buttonX, buttonY = GetButtonPosition()
    if buttonX and U.IsValid(ui.menuRaw) then
        local screenW, screenH = GetScreenSize()
        local menuX
        if buttonX + BUTTON_SIZE / 2 <= screenW / 2 then
            menuX = buttonX + BUTTON_SIZE + MENU_GAP
        else
            menuX = buttonX - MENU_WIDTH - MENU_GAP
        end
        local maxX = math.max(SCREEN_MARGIN, screenW - MENU_WIDTH - SCREEN_MARGIN)
        menuX = Clamp(menuX, SCREEN_MARGIN, maxX)

        local menuY = buttonY + math.floor((BUTTON_SIZE - menuHeight) / 2)
        local maxY = math.max(SCREEN_MARGIN, screenH - menuHeight - SCREEN_MARGIN)
        menuY = Clamp(menuY, SCREEN_MARGIN, maxY)

        SetRect(ui.menuRaw, menuX, menuY, MENU_WIDTH, menuHeight)
    end

    for _, item in ipairs(ui.bodyRaw) do
        if item.raw ~= nil then
            pcall(function()
                item.raw:SetPlacementPlain({ posY = item.y + shift })
            end)
        end
    end

    PositionButtonReminders()
    ui.layoutReminder = reminderVisible == true
end

local function ApplyContentVisibility(view, showBody)
    U.Show(ui.eventText, showBody)
    U.Show(ui.nextRunText, showBody)
    U.Show(ui.dailyLabel, showBody)
    U.Show(ui.weeklyLabel, showBody)
    U.Show(ui.weeklyProgress, showBody)

    local dailyKnown = view.dailyKnown == true
    local dailyTaken = view.dailyTaken == true
    local dailyDone = view.dailyDone == true
    U.Show(ui.dailyTaken, showBody and dailyKnown and (dailyDone or dailyTaken))
    U.Show(ui.dailyNotTaken, showBody and dailyKnown and not dailyDone and not dailyTaken)
    U.Show(ui.dailyUnknown, showBody and not dailyKnown)
    U.Show(ui.dailyStrike, showBody and dailyDone)

    local weeklyTaken = view.weeklyTaken == true
    local weeklyReady = view.weeklyReady == true
    local weeklyDone = view.weeklyDone == true
    local weeklyGreen = weeklyDone or weeklyReady or weeklyTaken
    U.Show(ui.weeklyTaken, showBody and weeklyGreen)
    U.Show(ui.weeklyNotTaken, showBody and not weeklyGreen)
    U.Show(ui.weeklyStrike, showBody and weeklyDone)
end

function UI.Bind()
    ResetBindings()
    local form = GetForm()
    if not form then return false end

    local button = U.Try(function() return form:GetChildChecked("HudButton", false) end)
    local menu = U.Try(function() return form:GetChildChecked("Hud", false) end)
    if not button or not menu then return false end

    ui.button = button
    ui.buttonRaw = GetRawWidget(button)
    ui.menu = menu
    ui.menuRaw = GetRawWidget(menu)
    ui.buttonIcon = U.Try(function() return button:GetChildChecked("HudButtonIcon", false) end)
    ui.buttonReminderPanel = U.Try(function() return form:GetChildChecked("ButtonReminder", false) end)
    if ui.buttonReminderPanel then
        ui.buttonReminderSoon = U.Try(function() return ui.buttonReminderPanel:GetChildChecked("ButtonReminderSoon", false) end)
        ui.buttonReminderActive = U.Try(function() return ui.buttonReminderPanel:GetChildChecked("ButtonReminderActive", false) end)
    end

    local function child(name)
        return U.Try(function() return menu:GetChildChecked(name, false) end)
    end

    ui.title = child("HudTitle")
    ui.balance = child("HudBalance")
    ui.reminderSoon = child("HudReminderSoon")
    ui.reminderActive = child("HudReminderActive")
    ui.eventText = child("HudEvent")
    ui.nextRunText = child("HudNextRun")
    ui.dailyLabel = child("HudDailyLabel")
    ui.dailyTaken = child("HudDailyTaken")
    ui.dailyNotTaken = child("HudDailyNotTaken")
    ui.dailyUnknown = child("HudDailyUnknown")
    ui.dailyStrike = child("HudDailyStrike")
    ui.weeklyLabel = child("HudWeeklyLabel")
    ui.weeklyProgress = child("HudWeeklyProgress")
    ui.weeklyTaken = child("HudWeeklyTaken")
    ui.weeklyNotTaken = child("HudWeeklyNotTaken")
    ui.weeklyStrike = child("HudWeeklyStrike")

    local required = {
        "button", "buttonRaw", "buttonIcon", "menu", "menuRaw",
        "buttonReminderPanel", "buttonReminderSoon", "buttonReminderActive",
        "title", "balance", "reminderSoon", "reminderActive",
        "eventText", "nextRunText", "dailyLabel", "dailyTaken", "dailyNotTaken",
        "dailyUnknown", "dailyStrike", "weeklyLabel", "weeklyProgress", "weeklyTaken",
        "weeklyNotTaken", "weeklyStrike",
    }
    local missing = nil
    for _, field in ipairs(required) do
        if ui[field] == nil then
            missing = field
            break
        end
    end
    if missing ~= nil then
        U.Log("HUD binding failed: missing " .. tostring(missing))
        ResetBindings()
        return false
    end

    ui.bodyRaw = {}
    for _, item in ipairs(BODY_POSITIONS) do
        ui.bodyRaw[#ui.bodyRaw + 1] = {
            raw = GetRawWidget(ui[item.field]),
            y = item.y,
            field = item.field,
        }
    end

    U.Show(ui.reminderSoon, false)
    U.Show(ui.reminderActive, false)
    U.Show(ui.buttonReminderSoon, false)
    U.Show(ui.buttonReminderActive, false)
    U.Show(ui.buttonReminderPanel, false)
    return true
end

function UI.InitDnd()
    if not DnD or not DnD.Init then
        U.Log("DnD library is not loaded, dragging is disabled")
        return
    end
    if not ui.buttonRaw then return end
    local ok, err = pcall(DnD.Init, ui.buttonRaw, ui.buttonRaw, "Hud", true)
    if not ok then
        U.Log("DnD.Init failed: " .. tostring(err))
    end
    DnD.OnLayoutChanged = function()
        UI.OnLayoutChanged()
    end
end

function UI.OnLayoutChanged()
    if U.IsValid(ui.menuRaw) or U.IsValid(ui.buttonReminderPanel) then
        ApplyMenuLayout(ui.layoutReminder)
    end
end

function UI.ToggleOpen()
    ui.open = not ui.open
    ApplyMenuLayout(ui.layoutReminder)
    U.Log(ui.open and "menu open" or "menu closed")
    UI.Refresh()
end

local function OnToggleReaction(params)
    if type(params) ~= "table" or params.active == false then return end
    if DnD and rawget(DnD, "JustDropped") then return end
    UI.ToggleOpen()
end

pcall(common.RegisterReactionHandler, OnToggleReaction, "IrkallaFarmerToggle")

local function TextureKey(texture)
    if texture == nil then return nil end
    local intId = U.Try(function() return common.GetIntIdFromResource(texture) end)
    if type(intId) == "number" then return intId end
    return texture
end

local function ApplyIcon(widget, texture)
    if not U.IsValid(widget) then return end
    if texture == nil then
        ui.appliedIconIds[widget] = nil
        U.Show(widget, false)
        return
    end
    local key = TextureKey(texture)
    if ui.appliedIconIds[widget] == key then
        U.Show(widget, true)
        return
    end
    local ok = pcall(function() widget:SetBackgroundTexture(texture) end)
    if ok then
        ui.appliedIconIds[widget] = key
    end
    U.Show(widget, ok)
end

local function SetReminderText(widget, view, active)
    if active then
        U.SetText(widget, view.eventName .. " идёт сейчас")
    else
        U.SetText(widget, view.eventName .. " начнётся через "
            .. U.FormatCountdown(view.reminderMs))
    end
end

function UI.Refresh()
    if not U.IsValid(ui.menu) or not U.IsValid(ui.button) then
        if not UI.Bind() then return end
        ApplyMenuLayout(false)
    end

    if not HasAvatar() then
        U.Show(ui.menu, false)
        U.Show(ui.button, false)
        U.Show(ui.reminderSoon, false)
        U.Show(ui.reminderActive, false)
        U.Show(ui.buttonReminderSoon, false)
        U.Show(ui.buttonReminderActive, false)
        U.Show(ui.buttonReminderPanel, false)
        return
    end

    local view = IF.Model.GetView()
    local reminderMode = view.reminderMode
    local reminderVisible = reminderMode ~= nil and view.eventName ~= nil
    if ui.layoutReminder ~= reminderVisible then
        ApplyMenuLayout(reminderVisible)
    else
        PositionButtonReminders()
    end

    U.Show(ui.button, true)
    ApplyIcon(ui.buttonIcon, view.currencyIcon)
    U.Show(ui.menu, ui.open == true)

    U.SetText(ui.title, TITLE_TEXT)
    U.SetText(ui.weeklyLabel, WEEKLY_LABEL_TEXT)
    U.SetText(ui.dailyTaken, view.dailyDone and "СДЕЛАНО" or "ВЗЯТ")
    U.SetText(ui.dailyNotTaken, "НЕ ВЗЯТ")
    U.SetText(ui.dailyUnknown, "—")
    U.SetText(ui.weeklyNotTaken, "НЕ ВЗЯТ")
    local weeklyStateText = "ВЗЯТ"
    if view.weeklyDone then
        weeklyStateText = "СДЕЛАНО"
    elseif view.weeklyReady then
        weeklyStateText = "ГОТОВ"
    end
    U.SetText(ui.weeklyTaken, weeklyStateText)
    U.SetText(ui.weeklyProgress, tostring(view.weeklyBest or 0) .. "/3")

    if view.currencyValue ~= nil then
        U.SetText(ui.balance, U.FormatNumber(view.currencyValue))
    else
        U.SetText(ui.balance, "—")
    end

    if view.hasAnchor and view.eventName then
        U.SetText(ui.eventText, "Сегодня: " .. view.eventName)
        U.SetText(ui.dailyLabel, "Указ Иркаллы: " .. view.eventName)
    else
        U.SetText(ui.eventText, "Сегодня: ивент не определён")
        U.SetText(ui.dailyLabel, "Указ Иркаллы: —")
    end

    if not view.hasAnchor then
        U.SetText(ui.nextRunText, "Ближайший запуск: —")
    elseif view.nextStartClock then
        U.SetText(ui.nextRunText, "Ближайший запуск: " .. view.nextStartClock)
    else
        U.SetText(ui.nextRunText, "На сегодня запусков больше нет")
    end

    local menuSoon = ui.open == true and reminderVisible and reminderMode == "soon"
    local menuActive = ui.open == true and reminderVisible and reminderMode == "active"
    local buttonSoon = ui.open ~= true and reminderVisible and reminderMode == "soon"
    local buttonActive = ui.open ~= true and reminderVisible and reminderMode == "active"

    if menuSoon then SetReminderText(ui.reminderSoon, view, false) end
    if menuActive then SetReminderText(ui.reminderActive, view, true) end
    U.Show(ui.reminderSoon, menuSoon)
    U.Show(ui.reminderActive, menuActive)

    if buttonSoon then SetReminderText(ui.buttonReminderSoon, view, false) end
    if buttonActive then SetReminderText(ui.buttonReminderActive, view, true) end
    U.Show(ui.buttonReminderSoon, buttonSoon)
    U.Show(ui.buttonReminderActive, buttonActive)
    U.Show(ui.buttonReminderPanel, buttonSoon or buttonActive)

    ApplyContentVisibility(view, ui.open == true)
end

function UI.Init()
    if DnD and DnD.Clear then
        pcall(DnD.Clear)
    end
    ui.open = false
    if not UI.Bind() then
        if not ui.retryScheduled and common and common.DelayedCall then
            ui.retryScheduled = true
            local ok = pcall(common.DelayedCall, 500, function()
                ui.retryScheduled = false
                UI.Init()
            end)
            if not ok then ui.retryScheduled = false end
        end
        return false
    end

    UI.InitDnd()
    ApplyMenuLayout(false)
    UI.Refresh()
    U.Log("HUD initialized")
    return true
end

function UI.ResetForAvatar()
    UI.Refresh()
end
