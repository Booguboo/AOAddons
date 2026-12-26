-- BossCaller: movable fight HUD window (timer, boss HP, mechanic bars).

local Core = BooAddonsCore
local Common = BCCommon
local Locale = BCLocale
local Data = BCData
local FightPanel = {}

local WINDOW_WIDTH = 380
local WINDOW_HEIGHT = 340
local ROW_HEIGHT = 50
local ROW_BACK = { r = 0.085, g = 0.095, b = 0.115, a = 1 }
local DND_CONFIG_KEY = "BossCaller.FightWindow"
local TIMER_PLACEHOLDER = "00:00"
local HP_PLACEHOLDER = "100%"

local COLORS = {
    upcoming = { r = 0.16, g = 0.22, b = 0.32, a = 0.85 },
    cooldown = { r = 0.16, g = 0.17, b = 0.19, a = 0.95 },
    defaultActive = { r = 0.25, g = 0.55, b = 0.95, a = 0.82 },
}

local state = {
    root = nil,
    header = nil,
    mechanicsTitle = nil,
    mechanicsScroll = nil,
    placeholder = nil,
    positioning = false,
    dndHandle = nil,
    bossId = nil,
    timerText = TIMER_PLACEHOLDER,
    hpText = HP_PLACEHOLDER,
    mechanics = {},
    rows = {},
    order = {},
    rowW = 0,
    rowSeq = 0,
}

local function FormatTime(totalSeconds)
    local seconds = math.max(0, math.floor(tonumber(totalSeconds) or 0))
    local hours = math.floor(seconds / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    local secs = seconds % 60
    if hours > 0 then
        return string.format("%02d:%02d:%02d", hours, minutes, secs)
    end
    return string.format("%02d:%02d", minutes, secs)
end

local function UpdateMechanicsTexts()
    local boss = state.bossId and Data.GetBoss(state.bossId) or nil
    if boss then
        Common.SetWidgetText(state.mechanicsTitle, string.format(
            Locale.Get("mechanicsForBoss"), Locale.Get(boss.titleKey)
        ))
        Common.SetWidgetText(state.placeholder, Locale.Get("mechanicsEmpty"))
    else
        Common.SetWidgetText(state.mechanicsTitle, Locale.Get("mechanicsTitle"))
        Common.SetWidgetText(state.placeholder, Locale.Get("mechanicsSelectBoss"))
    end
end

local function ClearMechanicRows()
    for _, row in pairs(state.rows) do
        if Common.IsValid(row.root) then
            if Common.IsValid(state.mechanicsScroll) then
                pcall(function() state.mechanicsScroll:Remove(row.root) end)
            end
            pcall(function() row.root:DestroyWidget() end)
        end
    end
    state.rows = {}
    state.order = {}
end

local function ColorFor(item, stateName, color)
    if stateName == "cooldown" then
        return COLORS.cooldown
    elseif stateName == "active" then
        color = color or COLORS.defaultActive
        return {
            r = color.r or COLORS.defaultActive.r,
            g = color.g or COLORS.defaultActive.g,
            b = color.b or COLORS.defaultActive.b,
            a = color.a or COLORS.defaultActive.a,
        }
    end
    return COLORS.upcoming
end

local function UpdateMechanicRow(row, item, width)
    if not row or not Common.IsValid(row.root) then return end
    local progress = math.max(0, math.min(100, tonumber(item.progress) or 0))
    local fillW = math.floor(width * progress / 100 + 0.5)
    if progress > 0 and fillW < 1 then fillW = 1 end
    if fillW < 0 then fillW = 0 end
    if fillW > width then fillW = width end
    Common.SetRect(row.fill, 0, 0, fillW, ROW_HEIGHT)

    local color = ColorFor(item, item.state, item.color)
    if Common.IsValid(row.fill) then
        pcall(function() row.fill:SetBackgroundColor(color) end)
    end
    if Common.IsValid(row.root) then
        if item.state == "cooldown" then
            pcall(function() row.root:SetBackgroundColor({ r = 0.06, g = 0.065, b = 0.075, a = 1 }) end)
        else
            pcall(function() row.root:SetBackgroundColor(ROW_BACK) end)
        end
    end

    local title = item.text
    if not title and item.key then
        title = Locale.Get(item.key)
    elseif not title and item.titleKey then
        title = Locale.Get(item.titleKey)
    end
    Common.SetWidgetText(row.label, title or item.id or "")

    local rightText
    if item.state == "cooldown" then
        rightText = FormatTime(item.remainingSec or 0)
    else
        rightText = string.format("%d%%", math.floor(progress + 0.5))
    end
    Common.SetWidgetText(row.timer, rightText)
end

local function CreateMechanicRow(item, index, width)
    state.rowSeq = state.rowSeq + 1
    local seq = tostring(state.rowSeq)
    local safeId = Core.SafeId(item.id or ("step" .. seq))
    local root = Core.CreateWidget(
        "BossCallerWidgets", "SolidPanel", state.mechanicsScroll,
        "BCFightStep_" .. safeId .. "_" .. seq, 0, 0, width, ROW_HEIGHT
    )
    if not root then return nil end
    Common.SetRect(root, 0, 0, width, ROW_HEIGHT)
    pcall(function() root:SetBackgroundColor(ROW_BACK) end)

    local fill = Core.CreateWidget(
        "BossCallerWidgets", "SolidPanel", root,
        "BCFightFill_" .. safeId .. "_" .. seq, 0, 0, 0, ROW_HEIGHT
    )
    local label = Core.CreateWidget(
        "BooCoreWidgets", "Text", root,
        "BCFightStepText_" .. safeId .. "_" .. seq,
        10, 4, math.max(60, width - 98), ROW_HEIGHT - 8
    )
    local timer = Core.CreateWidget(
        "BooCoreWidgets", "Text", root,
        "BCFightStepTimer_" .. safeId .. "_" .. seq,
        math.max(60, width - 86), 5, 78, 20
    )
    if not fill or not label or not timer then
        pcall(function() root:DestroyWidget() end)
        return nil
    end
    local row = { id = item.id, root = root, fill = fill, label = label, timer = timer }
    UpdateMechanicRow(row, item, width)
    pcall(function() state.mechanicsScroll:PushBack(root) end)
    state.rows[item.id] = row
    state.order[index] = item.id
    return row
end

local function SameOrder(entries)
    if #entries ~= #state.order then return false end
    for index, item in ipairs(entries) do
        if state.order[index] ~= item.id or not state.rows[item.id] then
            return false
        end
    end
    return true
end

local function RenderMechanics()
    if not Common.IsValid(state.mechanicsScroll) then return end
    local entries = state.mechanics or {}
    Common.ShowWidget(state.placeholder, #entries == 0)

    local width = math.max(100, state.rowW > 0 and state.rowW or (WINDOW_WIDTH - 24 - 44))

    if not SameOrder(entries) then
        ClearMechanicRows()
        for index, item in ipairs(entries) do
            CreateMechanicRow(item, index, width)
        end
        pcall(function() state.mechanicsScroll:ForceReposition() end)
        Core.UpdateScrollBarVisibility(state.mechanicsScroll)
    else
        for _, item in ipairs(entries) do
            local row = state.rows[item.id]
            UpdateMechanicRow(row, item, width)
        end
    end
end

local function UpdateHeaderText()
    local headerText = string.format(
        Locale.Get("fightHeader"), state.timerText or TIMER_PLACEHOLDER,
        state.hpText or HP_PLACEHOLDER
    )
    Common.SetWidgetText(state.header, headerText)
end

local function UpdateTexts()
    UpdateHeaderText()
    UpdateMechanicsTexts()
    if Common.IsValid(state.mechanicsScroll) then
        RenderMechanics()
    end
end

local function EnsureWindow()
    if Common.IsValid(state.root) then return true end
    Common.InitReactions()

    local form = Core.GetConsumerForm()
    if not form then
        Common.LogError("fight window: consumer form not found")
        return false
    end

    local root = Core.CreateWidget(
        "BossCallerWidgets", "FightWindow", nil, "BossCallerFightRoot",
        0, 0, WINDOW_WIDTH, WINDOW_HEIGHT
    )
    if not root then
        Common.LogError("fight window: failed to create root")
        return false
    end
    pcall(function()
        root:SetPlacementPlain({
            alignX = WIDGET_ALIGN_CENTER,
            alignY = WIDGET_ALIGN_CENTER,
            posX = 0,
            posY = 120,
            highPosX = 0,
            highPosY = 120,
            sizeX = WINDOW_WIDTH,
            sizeY = WINDOW_HEIGHT,
        })
    end)

    local header = Core.CreateWidget(
        "BooCoreWidgets", "Button", root, "BossCallerFightHeader",
        12, 10, WINDOW_WIDTH - 24, 34
    )
    local mechanicsTitle = Core.CreateWidget(
        "BooCoreWidgets", "Text", root, "BossCallerFightMechanicsTitle",
        16, 50, WINDOW_WIDTH - 32, 24
    )
    local scrollW = WINDOW_WIDTH - 24 - 44
    local mechanicsScroll = Core.CreateWidget(
        "BooCoreWidgets", "Scroll", root, "BossCallerFightMechanicsScroll",
        12, 80, scrollW, WINDOW_HEIGHT - 92
    )
    local placeholder = Core.CreateWidget(
        "BooCoreWidgets", "Text", root, "BossCallerFightPlaceholder",
        26, 112, WINDOW_WIDTH - 52, 64
    )
    if not header or not mechanicsTitle or not mechanicsScroll or not placeholder then
        pcall(function() root:DestroyWidget() end)
        Common.LogError("fight window: failed to create widgets")
        return false
    end

    state.root = root
    state.header = header
    state.mechanicsTitle = mechanicsTitle
    state.mechanicsScroll = mechanicsScroll
    state.placeholder = placeholder
    state.rowW = scrollW
    UpdateTexts()

    if DnD and DnD.Init and Common.IsValid(header) then
        pcall(DnD.Init, root, header, DND_CONFIG_KEY, true)
        state.dndHandle = header
        pcall(DnD.Enable, header, false)
    else
        Common.LogError("fight window: LibDnD is not available")
    end

    pcall(function()
        root:SetPriority(95)
        root:Show(false)
    end)
    return true
end

function FightPanel.SetPositioning(enabled)
    enabled = enabled == true
    state.positioning = enabled
    if not EnsureWindow() then
        state.positioning = false
        return false
    end
    if enabled then
        pcall(function() state.root:SetPriority(200) end)
        Common.ShowWidget(state.root, true)
        Common.ShowWidget(state.header, true)
        if state.dndHandle and DnD and DnD.Enable then
            pcall(DnD.Enable, state.dndHandle, true)
        end
    else
        if state.dndHandle and DnD and DnD.Enable then
            pcall(DnD.Enable, state.dndHandle, false)
        end
        Common.ShowWidget(state.root, false)
    end
    return true
end

function FightPanel.IsPositioning()
    return state.positioning == true
end

function FightPanel.SetBoss(bossId)
    state.bossId = bossId
    if Common.IsValid(state.root) then
        UpdateMechanicsTexts()
    end
end

function FightPanel.SetTimerSeconds(seconds)
    state.timerText = FormatTime(seconds)
    if Common.IsValid(state.header) then
        UpdateHeaderText()
    end
end

function FightPanel.ResetTimer()
    state.timerText = TIMER_PLACEHOLDER
    if Common.IsValid(state.header) then
        UpdateHeaderText()
    end
end

function FightPanel.SetBossHpPercent(percent)
    if type(percent) == "number" then
        local value = math.max(0, math.min(100, math.floor(percent + 0.5)))
        state.hpText = string.format("%d%%", value)
    else
        state.hpText = HP_PLACEHOLDER
    end
    if Common.IsValid(state.header) then
        UpdateHeaderText()
    end
end

function FightPanel.SetMechanics(entries)
    state.mechanics = entries or {}
    if Common.IsValid(state.mechanicsScroll) then
        RenderMechanics()
    end
end

function FightPanel.UpdateTexts()
    UpdateTexts()
end

function FightPanel.ResetUi()
    if state.dndHandle then
        if DnD and DnD.Dragging and DnD.StopDragging then
            pcall(DnD.StopDragging, false)
        end
        if DnD and DnD.Remove then
            pcall(DnD.Remove, state.dndHandle)
        end
    end
    if Common.IsValid(state.root) then
        pcall(function() state.root:DestroyWidget() end)
    end
    state.root = nil
    state.header = nil
    state.mechanicsTitle = nil
    state.mechanicsScroll = nil
    state.placeholder = nil
    state.dndHandle = nil
    state.rows = {}
    state.order = {}
    state.positioning = false
end

Global("BCFightPanel", FightPanel)
