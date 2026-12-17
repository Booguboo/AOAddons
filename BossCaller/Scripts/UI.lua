-- BossCaller: BooAddonsCore tab UI (boss tree + notifications panel).

local Core = BooAddonsCore
local Common = BCCommon
local Locale = BCLocale
local Data = BCData
local Settings = BCSettings
local Sound = BCSound
local Panel = BCPanel
local FightPanel = BCFightPanel
local Encounter = BCEncounter
local UI = {}

local TAB_ID = "bosscaller"

local state = {
    root = nil,
    leftPanel = nil,
    rightPanel = nil,
    treeScroll = nil,
    bossTitle = nil,
    showPanelCheck = nil,
    showPanelLabel = nil,
    showFightCheck = nil,
    showFightLabel = nil,
    notifTitle = nil,
    notifScroll = nil,
    placeholder = nil,
    selectedBossId = nil,
    expanded = {},
    treeRows = {},
    notifRows = {},
    treeSeq = 0,
    notifSeq = 0,
    treeW = 0,
    notifW = 0,
    notifRowW = 0,
    layout = nil,
    visible = false,
}

local function ClearTreeRows()
    for _, entry in ipairs(state.treeRows) do
        local row = entry.row
        if Common.IsValid(row) then
            if Common.IsValid(state.treeScroll) then
                pcall(function() state.treeScroll:Remove(row) end)
            end
            pcall(function() row:DestroyWidget() end)
        end
    end
    state.treeRows = {}
end

local function ClearNotificationRows()
    for _, entry in ipairs(state.notifRows) do
        local row = entry.root
        if Common.IsValid(row) then
            if Common.IsValid(state.notifScroll) then
                pcall(function() state.notifScroll:Remove(row) end)
            end
            pcall(function() row:DestroyWidget() end)
        end
    end
    state.notifRows = {}
end

local function UpdateTreeSelection()
    for _, entry in ipairs(state.treeRows) do
        if Common.IsValid(entry.row) then
            local selected = entry.node.kind == "boss" and entry.node.id == state.selectedBossId
            pcall(function()
                entry.row:SetVariant(selected and 1 or 0)
            end)
        end
    end
end

local RenderTree
local RenderNotifications
local RefreshNotificationTexts

local function OnTreeRowClick(node)
    if node.kind == "boss" then
        state.selectedBossId = node.id
        UpdateTreeSelection()
        RenderNotifications()
        Common.LogInfo("boss selected: " .. tostring(node.id))
    else
        state.expanded[node.id] = not state.expanded[node.id]
        common.DelayedCall(1, function()
            if Common.IsValid(state.root) then
                RenderTree()
            end
        end)
    end
end

local function AddTreeNode(node, depth)
    local hasChildren = type(node.children) == "table" and #node.children > 0
    local label = Locale.Get(node.titleKey)
    if hasChildren then
        label = (state.expanded[node.id] and "[-] " or "[+] ") .. label
    end

    local indent = 8 + depth * 16
    local rowW = math.max(80, (state.treeW or 200) - indent - 36)
    state.treeSeq = state.treeSeq + 1
    local row = Core.CreateWidget(
        "BooCoreWidgets", "ListRow", state.treeScroll,
        "BCTreeRow" .. tostring(state.treeSeq), 0, 0, rowW, 32
    )
    if not row then return end
    pcall(function() state.treeScroll:PushBack(row) end)
    Common.SetRect(row, indent, 0, rowW, 32)
    local selected = node.kind == "boss" and node.id == state.selectedBossId
    pcall(function() row:SetVariant(selected and 1 or 0) end)
    Common.SetWidgetText(row, label)
    Common.RegisterRow(row, function() OnTreeRowClick(node) end)
    state.treeRows[#state.treeRows + 1] = { row = row, node = node }

    if hasChildren and state.expanded[node.id] then
        for _, child in ipairs(node.children) do
            AddTreeNode(child, depth + 1)
        end
    end
end

RenderTree = function()
    if not Common.IsValid(state.treeScroll) then return end
    ClearTreeRows()
    for _, node in ipairs(Data.tree) do
        AddTreeNode(node, 0)
    end
    pcall(function() state.treeScroll:ForceReposition() end)
    Core.UpdateScrollBarVisibility(state.treeScroll)
end

local function LayoutNotificationRows(rowW)
    state.notifRowW = rowW
    for _, entry in ipairs(state.notifRows) do
        if Common.IsValid(entry.root) then
            Common.SetRect(entry.root, 0, 0, rowW, 48)
            if entry.checkbox then
                entry.checkbox:SetBounds(4, 5, 18)
            end
            Common.SetRect(entry.label, 46, 12, math.max(60, rowW - 166), 24)
            Common.SetRect(entry.button, math.max(120, rowW - 114), 8, 104, 32)
        end
    end
    if Common.IsValid(state.notifScroll) then
        pcall(function() state.notifScroll:ForceReposition() end)
        Core.UpdateScrollBarVisibility(state.notifScroll)
    end
end

RefreshNotificationTexts = function()
    for _, entry in ipairs(state.notifRows) do
        Common.SetWidgetText(entry.label, Locale.Get(entry.titleKey))
        Common.SetWidgetText(entry.button, Locale.Get("playSound"))
    end
end

RenderNotifications = function()
    if not Common.IsValid(state.notifScroll) then return end
    ClearNotificationRows()
    local boss = state.selectedBossId and Data.GetBoss(state.selectedBossId) or nil
    Encounter.SetSelectedBoss(boss and boss.id or nil)
    if not boss then
        Common.SetWidgetText(state.bossTitle, Locale.Get("selectBoss"))
        Common.ShowWidget(state.notifTitle, false)
        Common.ShowWidget(state.notifScroll, false)
        Common.ShowWidget(state.placeholder, true)
        return
    end

    Common.SetWidgetText(state.bossTitle, Locale.Get(boss.titleKey))
    Common.SetWidgetText(state.notifTitle, Locale.Get("notificationsTitle"))
    Common.ShowWidget(state.placeholder, false)
    Common.ShowWidget(state.notifTitle, true)
    Common.ShowWidget(state.notifScroll, true)

    local items = Data.GetMechanics(boss.id) or Data.notifications
    local rowW = state.notifRowW > 0 and state.notifRowW or 400
    for _, item in ipairs(items) do
        state.notifSeq = state.notifSeq + 1
        local rowRoot = Core.CreateWidget(
            "BooCoreWidgets", "ComponentRoot", state.notifScroll,
            "BCNotifRow" .. tostring(state.notifSeq), 0, 0, rowW, 48
        )
        if rowRoot then
            pcall(function() state.notifScroll:PushBack(rowRoot) end)
            local entry = {
                root = rowRoot,
                bossId = boss.id,
                itemId = item.id,
                titleKey = item.titleKey,
                sound = item.sound,
            }
            entry.checkbox = Common.CreateCheckbox(rowRoot, {
                name = "BCNotifCheck" .. tostring(state.notifSeq),
                x = 4, y = 5, size = 18,
                checked = Settings.IsNotificationEnabled(boss.id, item.id),
                onChange = function(checked)
                    Settings.SetNotificationEnabled(boss.id, item.id, checked)
                    Encounter.OnSettingsChanged()
                    Common.LogInfo(string.format(
                        "notification %s/%s = %s",
                        tostring(boss.id), tostring(item.id), tostring(checked)
                    ))
                end,
            })
            entry.label = Core.CreateWidget(
                "BooCoreWidgets", "Text", rowRoot,
                "BCNotifLabel" .. tostring(state.notifSeq),
                46, 12, math.max(60, rowW - 166), 24
            )
            entry.button = Core.CreateWidget(
                "BooCoreWidgets", "Button", rowRoot,
                "BCNotifPlay" .. tostring(state.notifSeq),
                math.max(120, rowW - 114), 8, 104, 32
            )
            Common.SetWidgetText(entry.label, Locale.Get(item.titleKey))
            Common.SetWidgetText(entry.button, Locale.Get("playSound"))
            Common.RegisterButton(entry.button, function()
                Sound.Play(item.sound)
                Common.LogInfo(string.format(
                    "sound preview %s (%s) for %s",
                    tostring(item.id), tostring(item.sound), tostring(boss.id)
                ))
            end)
            state.notifRows[#state.notifRows + 1] = entry
        end
    end
    LayoutNotificationRows(rowW)
end

local function UpdateStaticTexts()
    Common.SetWidgetText(state.showPanelLabel, Locale.Get("showPanel"))
    Common.SetWidgetText(state.showFightLabel, Locale.Get("showFightWindow"))
    Common.SetWidgetText(state.placeholder, Locale.Get("selectBoss"))
    if state.selectedBossId then
        local boss = Data.GetBoss(state.selectedBossId)
        if boss then
            Common.SetWidgetText(state.bossTitle, Locale.Get(boss.titleKey))
        end
        Common.SetWidgetText(state.notifTitle, Locale.Get("notificationsTitle"))
    else
        Common.SetWidgetText(state.bossTitle, Locale.Get("selectBoss"))
    end
    RefreshNotificationTexts()
end

local function ApplyPanelPositioning(enabled)
    enabled = enabled == true
    Panel.SetPositioning(enabled)
    if state.showPanelCheck then
        state.showPanelCheck:SetChecked(Panel.IsPositioning(), true)
    end
end

local function ApplyFightPositioning(enabled)
    enabled = enabled == true
    FightPanel.SetPositioning(enabled)
    if state.showFightCheck then
        state.showFightCheck:SetChecked(FightPanel.IsPositioning(), true)
    end
end

local function DisableOverlayPositioning()
    if Panel.IsPositioning() then
        ApplyPanelPositioning(false)
    end
end

function UI.SetPanelPositioning(enabled)
    ApplyPanelPositioning(enabled)
end

function UI.SetFightPositioning(enabled)
    ApplyFightPositioning(enabled)
end

local function BuildUi()
    if Common.IsValid(state.root) then return true end
    Common.InitReactions()

    state.root = Core.CreateWidget(
        "BooCoreWidgets", "TabHost", nil,
        "BossCallerTabRoot", 0, 0, 976, 656
    )
    if not state.root then return false end
    pcall(function() state.root:Show(false) end)

    state.leftPanel = Core.CreateCanvas(state.root, "BCLeftPanel", 8, 8, 280, 600)
    state.rightPanel = Core.CreateCanvas(state.root, "BCRightPanel", 300, 8, 660, 600)
    if not state.leftPanel or not state.rightPanel then
        return false
    end

    state.treeScroll = Core.CreateWidget(
        "BooCoreWidgets", "Scroll", state.leftPanel,
        "BCTreeScroll", 8, 8, 264, 584
    )
    state.showPanelCheck = Common.CreateCheckbox(state.leftPanel, {
        name = "BCShowPanelCheck",
        x = 0, y = 0, size = 18,
        checked = Panel.IsPositioning(),
        onChange = function(checked)
            ApplyPanelPositioning(checked)
            Common.LogInfo("show panel = " .. tostring(checked))
        end,
    })
    state.showPanelLabel = Core.CreateWidget(
        "BooCoreWidgets", "Text", state.leftPanel,
        "BCShowPanelLabel", 42, 0, 180, 24
    )
    state.showFightCheck = Common.CreateCheckbox(state.leftPanel, {
        name = "BCShowFightCheck",
        x = 0, y = 0, size = 18,
        checked = FightPanel.IsPositioning(),
        onChange = function(checked)
            Settings.SetFightWindowVisible(checked)
            ApplyFightPositioning(checked)
            Common.LogInfo("show fight window = " .. tostring(checked))
        end,
    })
    state.showFightLabel = Core.CreateWidget(
        "BooCoreWidgets", "Text", state.leftPanel,
        "BCShowFightLabel", 42, 0, 180, 24
    )
    state.bossTitle = Core.CreateWidget(
        "BooCoreWidgets", "Text", state.rightPanel,
        "BCBossTitle", 18, 12, 400, 32
    )
    state.notifTitle = Core.CreateWidget(
        "BooCoreWidgets", "Text", state.rightPanel,
        "BCNotificationsTitle", 18, 54, 400, 26
    )
    state.notifScroll = Core.CreateWidget(
        "BooCoreWidgets", "Scroll", state.rightPanel,
        "BCNotificationsScroll", 8, 88, 644, 504
    )
    state.placeholder = Core.CreateWidget(
        "BooCoreWidgets", "Text", state.rightPanel,
        "BCPlaceholder", 20, 140, 620, 64
    )

    if not state.treeScroll or not state.bossTitle or not state.showPanelCheck
        or not state.showPanelLabel or not state.showFightCheck
        or not state.showFightLabel or not state.notifTitle
        or not state.notifScroll or not state.placeholder then
        Core.LogError("BossCaller UI: failed to create required widgets")
        return false
    end

    UpdateStaticTexts()
    RenderTree()
    RenderNotifications()
    return true
end

local function EnsureUi()
    if Common.IsValid(state.root) then return true end
    return BuildUi()
end

local function ApplyLayout(layout)
    layout = layout or state.layout
    if not EnsureUi() then return end
    if not layout or layout.visible ~= true or layout.activeId ~= TAB_ID then
        DisableOverlayPositioning()
        Common.ShowWidget(state.root, false)
        state.visible = false
        return
    end

    Core.PlaceOverlay(state.root, layout)
    Common.ShowWidget(state.root, true)
    state.visible = true

    local w = math.max(480, tonumber(layout.w) or 976)
    local h = math.max(300, tonumber(layout.h) or 656)
    local leftW = math.floor(math.max(220, math.min(320, w * 0.28)))
    local panelH = math.max(240, h - 16)
    local rightX = 8 + leftW + 12
    local rightW = math.max(220, w - rightX - 8)

    Common.SetRect(state.leftPanel, 8, 8, leftW, panelH)
    Common.SetRect(state.rightPanel, rightX, 8, rightW, panelH)

    local treeW = math.max(100, leftW - 16)
    Common.SetRect(state.treeScroll, 8, 8, treeW, math.max(80, panelH - 70))
    if treeW ~= state.treeW then
        state.treeW = treeW
        RenderTree()
    end
    if state.showPanelCheck then
        state.showPanelCheck:SetBounds(0, panelH - 62, 18)
    end
    Common.SetRect(state.showPanelLabel, 42, panelH - 54, math.max(80, leftW - 48), 24)
    if state.showFightCheck then
        state.showFightCheck:SetBounds(0, panelH - 34, 18)
    end
    Common.SetRect(state.showFightLabel, 42, panelH - 26, math.max(80, leftW - 48), 24)

    Common.SetRect(state.bossTitle, 18, 12, math.max(120, rightW - 36), 32)
    Common.SetRect(state.notifTitle, 18, 54, math.max(120, rightW - 36), 26)
    local notifW = math.max(120, rightW - 16)
    local notifH = math.max(80, panelH - 96)
    Common.SetRect(state.notifScroll, 8, 88, notifW, notifH)
    Common.SetRect(state.placeholder, 20, 140, math.max(120, rightW - 40), 64)

    local rowW = math.max(180, notifW - 36)
    if state.notifW ~= notifW then
        state.notifW = notifW
    end
    if rowW ~= state.notifRowW then
        LayoutNotificationRows(rowW)
    end
end

function UI.Init()
    Common.InitReactions()
end

function UI.SetLanguage(language)
    Locale.SetLanguage(language)
    Panel.UpdateTexts()
    FightPanel.UpdateTexts()
    UpdateStaticTexts()
    if Common.IsValid(state.treeScroll) then
        RenderTree()
    end
end

function UI.OnLayout(params)
    if type(params) ~= "table" then return end
    state.layout = {
        visible = params.visible == true,
        activeId = params.activeId,
        x = params.x,
        y = params.y,
        w = params.w,
        h = params.h,
        contentX = params.contentX,
        contentY = params.contentY,
        contentW = params.contentW,
        contentH = params.contentH,
    }
    ApplyLayout(state.layout)
end

function UI.OnTabReady(params)
    if type(params) ~= "table" or params.id ~= TAB_ID then return end
    ApplyLayout(state.layout)
end

function UI.OnTabChanged(params)
    if type(params) ~= "table" then return end
    if params.activeId ~= TAB_ID then
        DisableOverlayPositioning()
    end
end

function UI.ResetUi()
    ClearTreeRows()
    ClearNotificationRows()
    if Common.IsValid(state.root) then
        pcall(function() state.root:DestroyWidget() end)
    end
    state.root = nil
    state.leftPanel = nil
    state.rightPanel = nil
    state.treeScroll = nil
    state.bossTitle = nil
    state.showPanelCheck = nil
    state.showPanelLabel = nil
    state.showFightCheck = nil
    state.showFightLabel = nil
    state.notifTitle = nil
    state.notifScroll = nil
    state.placeholder = nil
    state.treeW = 0
    state.notifW = 0
    state.notifRowW = 0
    state.visible = false
    Common.ClearAllReactions()
end

function UI.Rebuild()
    ApplyLayout(state.layout)
end

Global("BCUI", UI)
