-- BossCaller: movable fight HUD window (timer, boss HP, boss mechanics).

local Core = BooAddonsCore
local Common = BCCommon
local Locale = BCLocale
local Data = BCData
local FightPanel = {}

local WINDOW_WIDTH = 380
local WINDOW_HEIGHT = 320
local DND_CONFIG_KEY = "BossCaller.FightWindow"
local TIMER_PLACEHOLDER = "00:00"
local HP_PLACEHOLDER = "100%"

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
    mechanicRows = {},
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

local function RenderMechanics()
    for _, row in ipairs(state.mechanicRows) do
        if Common.IsValid(row) then
            if Common.IsValid(state.mechanicsScroll) then
                pcall(function() state.mechanicsScroll:Remove(row) end)
            end
            pcall(function() row:DestroyWidget() end)
        end
    end
    state.mechanicRows = {}
    local entries = state.mechanics or {}
    Common.ShowWidget(state.placeholder, #entries == 0)
    if not Common.IsValid(state.mechanicsScroll) then return end

    local rowW = math.max(100, WINDOW_WIDTH - 24 - 44)
    for index, entry in ipairs(entries) do
        local row = Core.CreateWidget(
            "BooCoreWidgets", "ComponentRoot", state.mechanicsScroll,
            "BCFightStep" .. tostring(index), 0, 0, rowW, 44
        )
        if row then
            Common.SetRect(row, 0, 0, rowW, 44)
            local label = Core.CreateWidget(
                "BooCoreWidgets", "Text", row,
                "BCFightStepText" .. tostring(index), 10, 4, rowW - 20, 36
            )
            local text = entry.text
            if entry.key then
                text = Locale.Get(entry.key)
            end
            Common.SetWidgetText(label, text or entry.id or "")
            pcall(function() state.mechanicsScroll:PushBack(row) end)
            state.mechanicRows[#state.mechanicRows + 1] = row
        end
    end
    pcall(function() state.mechanicsScroll:ForceReposition() end)
    Core.UpdateScrollBarVisibility(state.mechanicsScroll)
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
    local mechanicsScroll = Core.CreateWidget(
        "BooCoreWidgets", "Scroll", root, "BossCallerFightMechanicsScroll",
        12, 80, WINDOW_WIDTH - 24, WINDOW_HEIGHT - 92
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
    state.mechanicRows = {}
    state.positioning = false
end

Global("BCFightPanel", FightPanel)
