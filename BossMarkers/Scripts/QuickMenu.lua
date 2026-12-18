-- BossMarkers: floating quick-marker button and icon menu.

local Core = BooAddonsCore
local Common = BMCommon
local Locale = BMLocale
local QuickMenu = {}

local MARKER_IDS = BMStorage.MARKER_IDS

local DEFAULT_X = 1000
local DEFAULT_Y = 400
local BUTTON_SIZE = 30
local SLOT_SIZE = 40
local SLOT_GAP = 10
local GRID_COLS = 6
local GRID_ROWS = 3
local MENU_PAD_X = 24
local MENU_PAD_TOP = 18
local MENU_PAD_BOTTOM = 34
local MENU_GAP = 10
local SCREEN_MARGIN = 8
local ACTION_BUTTON_H = 28
local ACTION_GAP = 8
local GRID_ACTIONS_GAP = 10
local DND_CFG_NAME = "BossMarkers.QuickButton"

local MENU_CONTENT_W = GRID_COLS * SLOT_SIZE + (GRID_COLS - 1) * SLOT_GAP
local MENU_CONTENT_H = GRID_ROWS * SLOT_SIZE + (GRID_ROWS - 1) * SLOT_GAP
local MENU_W = MENU_CONTENT_W + MENU_PAD_X * 2
local MENU_H = MENU_PAD_TOP + MENU_CONTENT_H + GRID_ACTIONS_GAP + ACTION_BUTTON_H + MENU_PAD_BOTTOM

local state = {
    initialized = false,
    actions = {},
    button = nil,
    menu = nil,
    saveButton = nil,
    shareButton = nil,
    markerButtons = {},
    slots = {},
    open = false,
    rebuildToken = nil,
}

local function GetButtonPosition()
    if not Common.IsValid(state.button) then return nil, nil end
    local place = Common.Try(function()
        return state.button:GetPlacementPlain()
    end)
    if type(place) ~= "table" then return nil, nil end
    local x = tonumber(place.posX)
    local y = tonumber(place.posY)
    if not x or not y then return nil, nil end
    return x, y
end

local function DropWidgets()
    if Common.IsValid(state.button) then
        if DnD and type(DnD.Remove) == "function" then
            pcall(DnD.Remove, state.button)
        end
        pcall(function() state.button:DestroyWidget() end)
    end
    if Common.IsValid(state.menu) then
        pcall(function() state.menu:DestroyWidget() end)
    end
    state.button = nil
    state.menu = nil
    state.saveButton = nil
    state.shareButton = nil
    state.markerButtons = {}
    state.slots = {}
    state.open = false
end

local function LayoutMenu()
    if not Common.IsValid(state.button) or not Common.IsValid(state.menu) then return end
    local screenW, screenH = Common.GetScreenSize()

    local buttonX, buttonY = GetButtonPosition()
    if not buttonX then
        buttonX, buttonY = DEFAULT_X, DEFAULT_Y
        Common.SetRect(state.button, buttonX, buttonY, BUTTON_SIZE, BUTTON_SIZE)
    end

    local buttonCenterX = buttonX + BUTTON_SIZE / 2
    local menuX
    if buttonCenterX <= screenW / 2 then
        menuX = buttonX + BUTTON_SIZE + MENU_GAP
    else
        menuX = buttonX - MENU_W - MENU_GAP
    end
    local maxX = screenW - MENU_W - SCREEN_MARGIN
    if maxX < SCREEN_MARGIN then maxX = SCREEN_MARGIN end
    if menuX < SCREEN_MARGIN then menuX = SCREEN_MARGIN end
    if menuX > maxX then menuX = maxX end

    local menuY = buttonY + math.floor((BUTTON_SIZE - MENU_H) / 2)
    local maxY = screenH - MENU_H - SCREEN_MARGIN
    if maxY < SCREEN_MARGIN then maxY = SCREEN_MARGIN end
    if menuY < SCREEN_MARGIN then menuY = SCREEN_MARGIN end
    if menuY > maxY then menuY = maxY end
    Common.SetRect(state.menu, menuX, menuY, MENU_W, MENU_H)
end

local function CreateSlot(markerId, index)
    local column = (index - 1) % GRID_COLS
    local row = math.floor((index - 1) / GRID_COLS)
    local x = MENU_PAD_X + column * (SLOT_SIZE + SLOT_GAP)
    local y = MENU_PAD_TOP + row * (SLOT_SIZE + SLOT_GAP)
    local safe = Core.SafeId(markerId)

    local button = Core.CreateWidget(
        "BossMarkerWidgets", "QuickMarkerButton", state.menu,
        "BMQuickMarker_" .. safe, x, y, SLOT_SIZE, SLOT_SIZE
    )
    if not button then return nil end

    local buttonId = Common.Try(function() return button:GetId() end)
    if buttonId then
        state.markerButtons[buttonId] = markerId
    end

    if BMMarkers and type(BMMarkers.CreatePreview) == "function" then
        BMMarkers.CreatePreview(
            markerId, button,
            math.floor((SLOT_SIZE - 26) / 2),
            math.floor((SLOT_SIZE - 32) / 2),
            26, 32
        )
    end

    local edgeSpecs = {
        { x - 2, y - 2, SLOT_SIZE + 4, 2 },
        { x - 2, y + SLOT_SIZE, SLOT_SIZE + 4, 2 },
        { x - 2, y, 2, SLOT_SIZE },
        { x + SLOT_SIZE, y, 2, SLOT_SIZE },
    }
    local edges = {}
    for edgeIndex, spec in ipairs(edgeSpecs) do
        local edge = Core.CreateWidget(
            "BossMarkerWidgets", "QuickSlotEdge", state.menu,
            "BMQuickEdge_" .. safe .. "_" .. tostring(edgeIndex),
            spec[1], spec[2], spec[3], spec[4]
        )
        if edge then
            Common.ShowWidget(edge, false)
            edges[#edges + 1] = edge
        end
    end

    Common.ShowWidget(button, true)
    return { button = button, edges = edges }
end

local function UpdateActionTexts()
    Common.SetWidgetText(state.saveButton, Locale.Get("actionSave"))
    Common.SetWidgetText(state.shareButton, Locale.Get("actionShare"))
end

local function EnsureUi()
    if Common.IsValid(state.button) and Common.IsValid(state.menu) then return true end
    DropWidgets()

    local button = Core.CreateWidget(
        "BossMarkerWidgets", "QuickToggleButton", nil,
        "BMQuickToggleButton", DEFAULT_X, DEFAULT_Y, BUTTON_SIZE, BUTTON_SIZE
    )
    if not button then
        Common.LogError("quick menu: failed to create toggle button")
        return false
    end
    Common.SetRect(button, DEFAULT_X, DEFAULT_Y, BUTTON_SIZE, BUTTON_SIZE)
    pcall(function() button:SetPriority(200) end)
    pcall(function() button:Show(true) end)
    state.button = button

    Common.InitButtons()
    Common.RegisterButton(button, function()
        if DnD and rawget(DnD, "JustDropped") then return end
        if state.open then
            state.open = false
            Common.ShowWidget(state.menu, false)
        else
            QuickMenu.Open()
        end
    end)

    if DnD and type(DnD.Init) == "function" then
        local ok, err = pcall(DnD.Init, button, button, DND_CFG_NAME, true)
        if not ok then
            Common.LogError("quick menu: DnD.Init failed: " .. tostring(err))
        end
    end

    local menu = Core.CreateWidget(
        "BooCoreWidgets", "ContextMenu", nil,
        "BMQuickMenu", 0, 0, MENU_W, MENU_H
    )
    if not menu then
        Common.LogError("quick menu: failed to create menu")
        DropWidgets()
        return false
    end
    pcall(function() menu:SetPriority(201) end)
    Common.ShowWidget(menu, false)
    state.menu = menu

    for index, markerId in ipairs(MARKER_IDS) do
        local slot = CreateSlot(markerId, index)
        if slot then
            state.slots[markerId] = slot
        end
    end

    local actionW = math.floor((MENU_CONTENT_W - ACTION_GAP) / 2)
    local actionY = MENU_PAD_TOP + MENU_CONTENT_H + GRID_ACTIONS_GAP
    state.saveButton = Core.CreateWidget(
        "BooCoreWidgets", "Button", menu,
        "BMQuickSaveButton", MENU_PAD_X, actionY, actionW, ACTION_BUTTON_H
    )
    if state.saveButton then
        Common.RegisterButton(state.saveButton, function()
            local action = state.actions.onSave
            if type(action) == "function" then
                pcall(action)
            end
        end)
    end
    state.shareButton = Core.CreateWidget(
        "BooCoreWidgets", "Button", menu,
        "BMQuickShareButton", MENU_PAD_X + actionW + ACTION_GAP, actionY, actionW, ACTION_BUTTON_H
    )
    if state.shareButton then
        Common.RegisterButton(state.shareButton, function()
            local action = state.actions.onShare
            if type(action) == "function" then
                pcall(action)
            end
        end)
    end
    UpdateActionTexts()

    LayoutMenu()
    Common.LogInfo("quick menu created at " .. tostring(DEFAULT_X) .. "," .. tostring(DEFAULT_Y))
    return true
end

local function RefreshHighlights()
    local placed = {}
    if avatar.IsExist() then
        local zoneKey = BMZone.GetKey()
        if zoneKey then
            placed = BMStorage.GetDisplayMarkers(zoneKey)
        end
    end
    for markerId, slot in pairs(state.slots) do
        local active = placed[markerId] ~= nil
        for _, edge in ipairs(slot.edges or {}) do
            Common.ShowWidget(edge, active)
        end
    end
end

local function FindButtonMarkerId(widget)
    if not Common.IsValid(widget) then return nil end
    local id = Common.Try(function() return widget:GetId() end)
    return id and state.markerButtons[id] or nil
end

local function OnMarkerClick(params)
    if type(params) ~= "table" or params.active == false then return end
    local markerId = FindButtonMarkerId(params.widget)
    if not markerId then return end
    local action = state.actions.onMarker
    if type(action) == "function" then
        pcall(action, markerId)
    end
    RefreshHighlights()
end

local function OnLayoutChanged()
    LayoutMenu()
end

function QuickMenu.Open()
    if not avatar.IsExist() then return end
    if not EnsureUi() then return end
    state.open = true
    LayoutMenu()
    RefreshHighlights()
    Common.ShowWidget(state.button, true)
    Common.ShowWidget(state.menu, true)
end

function QuickMenu.Close()
    state.open = false
    Common.ShowWidget(state.menu, false)
end

function QuickMenu.Init(actions)
    state.actions = type(actions) == "table" and actions or {}
    if not state.initialized then
        state.initialized = true
        pcall(common.RegisterReactionHandler, OnMarkerClick, "bm_quick_marker")
        pcall(common.RegisterEventHandler, OnLayoutChanged, "EVENT_POS_CONVERTER_CHANGED")
        if DnD then
            DnD.OnLayoutChanged = OnLayoutChanged
        end
    end
    QuickMenu.Refresh()
end

function QuickMenu.SetLanguage(language)
    UpdateActionTexts()
end

function QuickMenu.Refresh()
    if not state.initialized then return end
    if not avatar.IsExist() then
        QuickMenu.Close()
        Common.ShowWidget(state.button, false)
        return
    end
    if not EnsureUi() then return end
    Common.ShowWidget(state.button, true)
    LayoutMenu()
    RefreshHighlights()
    if state.open then
        Common.ShowWidget(state.menu, true)
    else
        Common.ShowWidget(state.menu, false)
    end
end

function QuickMenu.ResetUi()
    DropWidgets()
    local token = {}
    state.rebuildToken = token
    if common.DelayedCall then
        common.DelayedCall(400, function()
            if state.rebuildToken == token then
                state.rebuildToken = nil
                QuickMenu.Refresh()
            end
        end)
    end
end

function QuickMenu.IsOpen()
    return state.open == true
end

Global("BMQuickMenu", QuickMenu)
