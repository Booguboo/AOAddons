-- FarmTracker: compact transparent HUD (BossMarkersV1 style).

local FT = FarmTracker
local U = FT.Util

local UI = {}
FT.UI = UI

local ADDON_NAME = "FarmTracker"
local CONFIG_SECTION = "FarmTracker"
local EXPANDED_HEIGHT = 152
local COLLAPSED_HEIGHT = 36
local ALERT_DURATION_MS = 5000

local ui = {
    panel = nil,
    panelRaw = nil,
    timer = nil,
    reset = nil,
    title = nil,
    balance = nil,
    currencyIcon = nil,
    gainLabel = nil,
    gainValue = nil,
    gainIcon = nil,
    mobs = nil,
    rareLabel = nil,
    rareValue = nil,
    chestIcon = nil,
    statsTitle = nil,
    total = nil,
    toggle = nil,
    clear = nil,
    alert = nil,
    collapsed = false,
    clearArmed = false,
    clearToken = nil,
    alertUntil = 0,
    retryScheduled = false,
    appliedIconIds = {},
}

local function ResetBindings()
    ui.panel = nil
    ui.panelRaw = nil
    ui.timer = nil
    ui.reset = nil
    ui.title = nil
    ui.balance = nil
    ui.currencyIcon = nil
    ui.gainLabel = nil
    ui.gainValue = nil
    ui.gainIcon = nil
    ui.mobs = nil
    ui.rareLabel = nil
    ui.rareValue = nil
    ui.chestIcon = nil
    ui.statsTitle = nil
    ui.total = nil
    ui.toggle = nil
    ui.clear = nil
    ui.alert = nil
    ui.clearArmed = false
    ui.clearToken = nil
    ui.alertUntil = 0
    ui.appliedIconIds = {}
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

local function LoadCollapsed()
    local cfg = U.Try(function() return userMods.GetGlobalConfigSection(CONFIG_SECTION) end)
    if type(cfg) == "table" and cfg.collapsed ~= nil then
        ui.collapsed = cfg.collapsed == true
    end
end

local function SaveCollapsed()
    local cfg = U.Try(function() return userMods.GetGlobalConfigSection(CONFIG_SECTION) end)
    if type(cfg) ~= "table" then cfg = {} end
    cfg.collapsed = ui.collapsed == true
    pcall(userMods.SetGlobalConfigSection, CONFIG_SECTION, cfg)
end

local function SetContentVisible(visible)
    local widgets = {
        ui.timer, ui.reset, ui.gainLabel, ui.gainValue, ui.mobs,
        ui.rareLabel, ui.rareValue, ui.chestIcon, ui.statsTitle, ui.total, ui.clear,
    }
    for _, widget in pairs(widgets) do
        U.Show(widget, visible)
    end
    if not visible then
        U.Show(ui.gainIcon, false)
    end
end

local function SetClearVariant(variant)
    if not U.IsValid(ui.clear) then return end
    pcall(function() ui.clear:SetVariant(variant) end)
end

local function ApplyCollapsed()
    if not U.IsValid(ui.panel) then return end
    local collapsed = ui.collapsed == true
    if U.IsValid(ui.panelRaw) then
        pcall(function()
            ui.panelRaw:SetPlacementPlain({ sizeY = collapsed and COLLAPSED_HEIGHT or EXPANDED_HEIGHT })
        end)
    end
    SetContentVisible(not collapsed)
    -- Header (title, balance, currency icon, toggle) stays visible when collapsed.
    U.Show(ui.title, true)
    U.Show(ui.balance, true)
    U.Show(ui.toggle, true)
    U.SetText(ui.toggle, collapsed and "+" or "-")
    SetClearVariant(ui.clearArmed and 1 or 0)
end

function UI.Bind()
    ResetBindings()
    local form = GetForm()
    if not form then return false end

    local panel = U.Try(function() return form:GetChildChecked("Hud", false) end)
    if not panel then return false end

    ui.panel = panel
    ui.panelRaw = GetRawWidget(panel)
    ui.alert = U.Try(function() return form:GetChildChecked("RareAlert", false) end)

    local function child(name)
        return U.Try(function() return panel:GetChildChecked(name, false) end)
    end

    ui.timer = child("HudTimer")
    ui.reset = child("HudReset")
    ui.title = child("HudTitle")
    ui.balance = child("HudBalance")
    ui.currencyIcon = child("HudCurrencyIcon")
    ui.gainLabel = child("HudGainLabel")
    ui.gainValue = child("HudGainValue")
    ui.gainIcon = child("HudGainIcon")
    ui.mobs = child("HudMobs")
    ui.rareLabel = child("HudRareLabel")
    ui.rareValue = child("HudRareValue")
    ui.chestIcon = child("HudChestIcon")
    ui.statsTitle = child("HudStatsTitle")
    ui.total = child("HudTotal")
    ui.toggle = child("HudToggle")
    ui.clear = child("HudClear")

    if not ui.panelRaw or not ui.timer or not ui.reset or not ui.title or not ui.balance
        or not ui.currencyIcon or not ui.gainLabel or not ui.gainValue or not ui.gainIcon
        or not ui.mobs or not ui.rareLabel or not ui.rareValue or not ui.chestIcon
        or not ui.statsTitle or not ui.total or not ui.toggle or not ui.clear or not ui.alert then
        U.Log("HUD binding failed: one or more widgets are missing")
        ResetBindings()
        return false
    end
    U.Show(ui.alert, false)
    return true
end

function UI.InitDnd()
    if not DnD or not DnD.Init then
        U.Log("DnD library is not loaded, dragging is disabled")
        return
    end
    if not ui.panelRaw then return end
    local ok, err = pcall(DnD.Init, ui.panelRaw, ui.panelRaw, "Hud", true)
    if not ok then
        U.Log("DnD.Init failed: " .. tostring(err))
    end
end

local function HasAvatar()
    local ok, exists = pcall(function() return avatar.IsExist() end)
    return ok and exists == true
end

function UI.ToggleCollapsed()
    ui.collapsed = not ui.collapsed
    if ui.collapsed then
        ui.clearArmed = false
        ui.clearToken = nil
    end
    ApplyCollapsed()
    SaveCollapsed()
    UI.Refresh()
    U.Log("collapsed=" .. tostring(ui.collapsed))
end

local function OnToggleReaction(params)
    if type(params) ~= "table" or params.active == false then return end
    UI.ToggleCollapsed()
end

local function ClearArmedLabel()
    ui.clearArmed = false
    ui.clearToken = nil
    SetClearVariant(0)
end

local function OnClearReaction(params)
    if type(params) ~= "table" or params.active == false then return end
    if not (common and common.DelayedCall) then
        ClearArmedLabel()
        FT.Tracker.ClearAll()
        return
    end
    if not ui.clearArmed then
        ui.clearArmed = true
        SetClearVariant(1)
        local token = {}
        ui.clearToken = token
        U.Log("clear armed")
        local ok = pcall(common.DelayedCall, 3000, function()
            if ui.clearToken ~= token then return end
            ui.clearArmed = false
            ui.clearToken = nil
            SetClearVariant(0)
        end)
        if not ok then
            ClearArmedLabel()
            FT.Tracker.ClearAll()
        end
    else
        ClearArmedLabel()
        FT.Tracker.ClearAll()
    end
end

pcall(common.RegisterReactionHandler, OnToggleReaction, "FarmTrackerToggle")
pcall(common.RegisterReactionHandler, OnClearReaction, "FarmTrackerClear")

function UI.ShowRareAlert(name)
    if not HasAvatar() then return end
    if not U.IsValid(ui.alert) then
        if not UI.Bind() then return end
    end
    U.SetText(ui.alert, "Выпал: " .. tostring(name or FT.Tracker.RARE_DROP_NAME or "Древний потускневший ларец"))
    U.Show(ui.alert, true)
    ui.alertUntil = U.NowMs() + ALERT_DURATION_MS
end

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

function UI.Refresh()
    local rebound = false
    if not U.IsValid(ui.panel) then
        if not UI.Bind() then return end
        rebound = true
    end
    if rebound then
        ApplyCollapsed()
    end

    if not HasAvatar() then
        U.Show(ui.panel, false)
        U.Show(ui.alert, false)
        ui.alertUntil = 0
        return
    end
    U.Show(ui.panel, true)

    if ui.alertUntil > 0 then
        if U.NowMs() >= ui.alertUntil then
            ui.alertUntil = 0
            U.Show(ui.alert, false)
        else
            U.Show(ui.alert, true)
        end
    end

    local view = FT.Tracker.GetView()

    local timerText, resetText = "", ""
    if view.status == "active" then
        timerText = "Таймер: " .. U.FormatTime(view.elapsedMs)
        resetText = "сброс " .. U.FormatTime(view.remainingMs)
    elseif view.status == "ended" then
        timerText = "Сессия завершена"
    else
        timerText = "Сессия не начата"
    end
    U.SetText(ui.timer, timerText)
    U.SetText(ui.reset, resetText)

    U.SetText(ui.title, view.title or "Жетоны Героя")
    U.SetText(ui.balance, view.balance ~= nil and U.FormatNumber(view.balance) or "—")
    U.SetText(ui.gainLabel, "Прирост:")
    U.SetText(ui.gainValue, "+" .. U.FormatNumber(view.currency))
    U.SetText(ui.mobs, "Мобов: " .. U.FormatNumber(view.kills))
    U.SetText(ui.rareLabel, "Ларец:")
    U.SetText(ui.rareValue, "+" .. U.FormatNumber(view.rareDrops or 0))
    U.SetText(ui.statsTitle, "Общая статистика")
    U.SetText(ui.total, "+" .. U.FormatNumber(view.statsCurrency)
        .. " · " .. U.FormatNumber(view.statsKills) .. " моб."
        .. " · ларец " .. U.FormatNumber(view.statsRareDrops or 0))

    -- Currency icon stays in the header (also when collapsed).
    ApplyIcon(ui.currencyIcon, view.currencyIcon)
    if ui.collapsed ~= true then
        ApplyIcon(ui.gainIcon, view.currencyIcon)
    else
        U.Show(ui.gainIcon, false)
    end
end

function UI.Init()
    if DnD and DnD.Clear then
        pcall(DnD.Clear)
    end
    LoadCollapsed()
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
    ApplyCollapsed()
    UI.Refresh()
    U.Log("HUD initialized")
    return true
end

function UI.ResetForAvatar()
    UI.Refresh()
end

function UI.IsCollapsed()
    return ui.collapsed == true
end
