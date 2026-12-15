-- BooAddonsCore service: main menu window, tabs and language switch.
-- Dock/window style adapted from Alerts.

local CORE_NAME = "BooAddonsCore"
local CONFIG_SECTION = "BooAddonsCore_Settings"

local state = {
    form = nil,
    widgetGroup = nil,
    textGroup = nil,
    window = nil,
    header = nil,
    title = nil,
    languageButton = nil,
    closeButton = nil,
    tabsBar = nil,
    content = nil,
    launcher = nil,
    windowVisible = false,
    language = "ru",
    tabs = {},
    tabOrder = {},
    tabWidgets = {},
    tabHosts = {},
    buttons = {},
    buttonToTab = {},
    activeId = nil,
    launcherPanel = nil,
    lastLayoutKey = nil,
    lastLayoutCheckMs = -1000,
}

local function Log(message)
    pcall(common.LogInfo, CORE_NAME, tostring(message))
end

local function LogError(message)
    pcall(common.LogError, CORE_NAME, tostring(message))
end

local function Try(fn)
    if type(fn) ~= "function" then return nil end
    local ok, result = pcall(fn)
    if ok then return result end
    return nil
end

local function IsValid(widget)
    if not widget then return false end
    return Try(function()
        return widget:IsValid()
    end) == true
end

local function LoadLanguage()
    local cfg = Try(function()
        return userMods.GetGlobalConfigSection(CONFIG_SECTION)
    end)
    local lang = type(cfg) == "table" and cfg.language or nil
    if lang ~= "ru" and lang ~= "en" then
        local locale = Try(function()
            return common.GetLocale()
        end)
        lang = (locale == "ru") and "ru" or "en"
    end
    return lang
end

local function SaveLanguage()
    pcall(userMods.SetGlobalConfigSection, CONFIG_SECTION, { language = state.language })
end

local function FindWidget(name)
    if not state.form then return nil end
    local widget = nil
    pcall(function()
        widget = state.form:GetChildUnchecked(name, true)
    end)
    return widget
end

local function SetWidgetText(widget, text)
    if not IsValid(widget) then return end
    pcall(function()
        widget:SetVal("value", text)
    end)
end

local function UpdateChrome()
    local titleKey = state.language == "ru" and "WindowTitleRu" or "WindowTitleEn"
    local titleText = nil
    if state.textGroup then
        titleText = Try(function()
            return state.textGroup:GetText(titleKey)
        end)
    end
    if titleText == nil then
        titleText = BooAddonsCore.Wide(state.language == "ru" and "BooAddonsCore — меню" or "BooAddonsCore — menu")
    end
    SetWidgetText(state.title, titleText)
    SetWidgetText(state.languageButton, BooAddonsCore.Wide(state.language == "ru" and "RU" or "EN"))
    SetWidgetText(state.launcher, BooAddonsCore.Wide("B"))
end

local function CreateFromTemplate(templateName, parent, name, x, y, w, h)
    if not state.widgetGroup then
        LogError("widget group BooCoreWidgets is missing")
        return nil
    end
    local desc = Try(function()
        return state.widgetGroup:GetWidget(templateName)
    end)
    if not desc then
        LogError("template missing: " .. tostring(templateName))
        return nil
    end
    local widget = Try(function()
        return state.form:CreateChildByDesc(desc)
    end)
    if not widget then
        LogError("cannot create widget: " .. tostring(templateName))
        return nil
    end
    if parent then
        pcall(function()
            parent:AddChild(widget)
        end)
    end
    if name then
        pcall(function()
            widget:SetName(name)
        end)
    end
    pcall(function()
        widget:SetPlacementPlain({
            alignX = WIDGET_ALIGN_LOW,
            alignY = WIDGET_ALIGN_LOW,
            posX = x or 0,
            posY = y or 0,
            sizeX = w or 300,
            sizeY = h or 32,
        })
    end)
    pcall(function()
        widget:Show(true)
    end)
    return widget
end

local function SortedTabIds()
    local ids = {}
    for id in pairs(state.tabs) do
        ids[#ids + 1] = id
    end
    table.sort(ids, function(left, right)
        local a = state.tabs[left]
        local b = state.tabs[right]
        if a.order ~= b.order then return a.order < b.order end
        return left < right
    end)
    return ids
end

local function TabTitle(tab)
    if state.language == "ru" then
        return tab.titleRu or tab.titleEn or tab.id
    end
    return tab.titleEn or tab.titleRu or tab.id
end

local function RebuildTabButtons()
    for _, button in pairs(state.buttons) do
        if IsValid(button) then
            pcall(function() button:DestroyWidget() end)
        end
    end
    state.buttons = {}
    state.buttonToTab = {}
    state.tabOrder = SortedTabIds()
    if not state.tabsBar then return end

    for index, id in ipairs(state.tabOrder) do
        local tab = state.tabs[id]
        local safe = BooAddonsCore.SafeId(id)
        local button = CreateFromTemplate(
            "TabButton", state.tabsBar, "BooTabButton_" .. safe,
            (index - 1) * 168, 0, 164, 34
        )
        if button then
            pcall(function()
                button:SetVariant(tab.id == state.activeId and 1 or 0)
            end)
            SetWidgetText(button, BooAddonsCore.Wide(TabTitle(tab)))
            local widgetId = Try(function() return button:GetId() end)
            if widgetId then
                state.buttonToTab[widgetId] = id
            end
            state.buttons[id] = button
        else
            LogError("cannot create tab button for " .. tostring(id))
        end
    end
end

local CONTENT_TOP = 80
-- Inset consumer content from the window edges. Besides looking like a frame,
-- this keeps the bottom-right resize corner reachable: consumer widgets live on
-- a higher-priority addon form and would otherwise cover the corner.
local CONTENT_PADDING = 30
local MIN_WINDOW_WIDTH = 800
local MIN_WINDOW_HEIGHT = 600

local function GetVirtualScreenSize()
    local params = Try(function()
        return common.GetPosConverterParams()
    end)
    if type(params) == "table" then
        return tonumber(params.fullVirtualSizeX) or 1600,
            tonumber(params.fullVirtualSizeY) or 900
    end
    return 1600, 900
end

local function GetLayoutData()
    if not IsValid(state.window) then
        return nil
    end
    -- Use placement (virtual UI coordinates) immediately after SetPlacementPlain.
    -- GetRealRect() may still contain the previous frame's rectangle here.
    local place = Try(function()
        return state.window:GetPlacementPlain()
    end)
    if type(place) ~= "table" then
        return nil
    end
    local windowW = tonumber(place.sizeX) or 1000
    local windowH = tonumber(place.sizeY) or 756
    local posX = tonumber(place.posX) or 0
    local posY = tonumber(place.posY) or 0
    local screenW, screenH = GetVirtualScreenSize()
    local left = math.floor((screenW - windowW) / 2 + posX)
    local top = math.floor((screenH - windowH) / 2 + posY)
    local contentH = math.max(0, windowH - CONTENT_TOP)
    local innerW = math.max(0, windowW - CONTENT_PADDING * 2)
    local innerH = math.max(0, contentH - CONTENT_PADDING * 2)
    -- Module canvas: the area below the header and tab strip, inset by a small
    -- frame on all sides, in virtual UI coordinates.
    return {
        visible = state.windowVisible == true,
        activeId = state.activeId or "",
        x = left + CONTENT_PADDING,
        y = top + CONTENT_TOP + CONTENT_PADDING,
        w = innerW,
        h = innerH,
        contentX = 0,
        contentY = 0,
        contentW = innerW,
        contentH = innerH,
    }
end

local function LogLayoutSettled()
    local layout = GetLayoutData()
    if not layout then return end
    local place = Try(function() return state.window:GetPlacementPlain() end)
    local screenW, screenH = GetVirtualScreenSize()
    Log(string.format(
        "layout settled: screen=%.0fx%.0f window=%.0fx%.0f pos=(%.0f,%.0f) content=(%.0f,%.0f %.0fx%.0f)",
        screenW, screenH,
        tonumber(place and place.sizeX) or 0, tonumber(place and place.sizeY) or 0,
        tonumber(place and place.posX) or 0, tonumber(place and place.posY) or 0,
        layout.x, layout.y, layout.w, layout.h
    ))
end

local function ScheduleLayoutLog()
    local token = {}
    state.layoutLogToken = token
    common.DelayedCall(150, function()
        if state.layoutLogToken == token then
            state.layoutLogToken = nil
            LogLayoutSettled()
        end
    end)
end

local function BroadcastLayout(force)
    local layout = GetLayoutData()
    if not layout then return end
    local key = tostring(layout.visible) .. "|" .. tostring(layout.activeId)
        .. "|" .. tostring(layout.x) .. "|" .. tostring(layout.y)
        .. "|" .. tostring(layout.w) .. "|" .. tostring(layout.h)
    if not force and key == state.lastLayoutKey then
        return
    end
    state.lastLayoutKey = key
    pcall(common.SendEvent, BooAddonsCore.EVENTS.LAYOUT, layout)
end

local function RefreshTabButtons()
    for id, button in pairs(state.buttons) do
        if IsValid(button) then
            local tab = state.tabs[id]
            if tab then
                pcall(function()
                    button:SetVariant(id == state.activeId and 1 or 0)
                end)
                SetWidgetText(button, BooAddonsCore.Wide(TabTitle(tab)))
            end
        end
    end
end

local function Broadcast(eventName, data)
    pcall(common.SendEvent, eventName, data or {})
end

local function SetActiveTab(id)
    if id == nil or state.tabs[id] == nil then return false end
    if state.activeId == id then
        RefreshTabButtons()
        BroadcastLayout(true)
        return true
    end
    state.activeId = id
    RefreshTabButtons()
    Broadcast(BooAddonsCore.EVENTS.TAB_CHANGED, { activeId = id })
    BroadcastLayout(true)
    Log("active tab changed: " .. tostring(id))
    return true
end

local function RegisterTab(params)
    if type(params) ~= "table" then return end
    local id = params.id
    if type(id) ~= "string" or id == "" then return end

    local titleRu = type(params.titleRu) == "string" and params.titleRu or id
    local titleEn = type(params.titleEn) == "string" and params.titleEn or titleRu
    local order = tonumber(params.order) or 100
    local owner = type(params.owner) == "string" and params.owner or ""

    local tab = state.tabs[id]
    local isNew = tab == nil
    if isNew then
        tab = { id = id }
        state.tabs[id] = tab
    end
    tab.owner = owner
    tab.titleRu = titleRu
    tab.titleEn = titleEn
    tab.order = order

    if state.activeId == nil then
        state.activeId = id
        Broadcast(BooAddonsCore.EVENTS.TAB_CHANGED, { activeId = state.activeId })
    end
    RebuildTabButtons()

    Broadcast(BooAddonsCore.EVENTS.TAB_READY, {
        id = id,
        language = state.language,
    })
    BroadcastLayout(true)
    Log("tab registered: " .. tostring(id) .. " owner=" .. tostring(owner) .. " new=" .. tostring(isNew))
end

local function UnregisterTab(id)
    local tab = state.tabs[id]
    if not tab then return end
    state.tabs[id] = nil

    if state.activeId == id then
        state.activeId = nil
        local ids = SortedTabIds()
        state.activeId = ids[1]
    end
    RebuildTabButtons()
    Broadcast(BooAddonsCore.EVENTS.TAB_CHANGED, { activeId = state.activeId })
    BroadcastLayout(true)
    Log("tab unregistered: " .. tostring(id))
end

local function RemoveTabsByOwner(owner)
    if not owner then return end
    local toRemove = {}
    for id, tab in pairs(state.tabs) do
        if tab.owner == owner then
            toRemove[#toRemove + 1] = id
        end
    end
    for _, id in ipairs(toRemove) do
        UnregisterTab(id)
    end
end

local function OpenWindow()
    if not IsValid(state.window) then return end
    state.windowVisible = true
    pcall(function()
        state.window:Enable(true)
    end)
    pcall(function()
        state.window:Show(true)
    end)
    BroadcastLayout(true)
end

local function CloseWindow()
    if not IsValid(state.window) then return end
    state.windowVisible = false
    pcall(function()
        state.window:Show(false)
    end)
    BroadcastLayout(true)
end

local function ToggleWindow()
    if state.windowVisible then
        CloseWindow()
    else
        OpenWindow()
    end
end

local function ToggleLanguage()
    state.language = state.language == "ru" and "en" or "ru"
    SaveLanguage()
    UpdateChrome()
    RefreshTabButtons()
    Broadcast(BooAddonsCore.EVENTS.LANGUAGE_CHANGED, { language = state.language })
    Log("language changed: " .. state.language)
end

local function OnTabClick(params)
    if type(params) ~= "table" then return end
    if params.active == false then return end
    local widget = params.widget
    if not IsValid(widget) then return end
    local widgetId = Try(function() return widget:GetId() end)
    local tabId = widgetId and state.buttonToTab[widgetId]
    if tabId then
        SetActiveTab(tabId)
    end
end

local function OnLanguageClick(params)
    if type(params) ~= "table" then return end
    if params.active == false then return end
    ToggleLanguage()
end

local function OnCloseClick(params)
    if type(params) ~= "table" then return end
    if params.active == false then return end
    CloseWindow()
end

local function OnLauncherClick(params)
    if type(params) ~= "table" then return end
    if params.active == false then return end
    if rawget(DnD, "JustDropped") then return end
    ToggleWindow()
end

local function OnSlashCommand(params)
    if type(params) ~= "table" then return end
    local raw = Try(function()
        return userMods.FromWString(params.text)
    end)
    if type(raw) ~= "string" then return end
    local command, args = string.match(raw, "^[/\\](%S+)%s*(.*)$")
    if not command then return end
    command = string.lower(command)
    if command ~= "boo" and command ~= "boocore" then return end

    local arg, rest = string.match(args or "", "^(%S+)%s*(.*)$")
    arg = arg and string.lower(arg) or ""
    if arg == "" then
        ToggleWindow()
    elseif arg == "open" then
        OpenWindow()
    elseif arg == "close" then
        CloseWindow()
    elseif arg == "lang" then
        ToggleLanguage()
    elseif arg == "tab" then
        if rest and rest ~= "" then
            if SetActiveTab(rest) then
                OpenWindow()
            else
                Log("unknown tab: " .. rest)
            end
        end
    else
        Log("usage: /boo [open|close|lang|tab <id>]")
    end
end

local function OnCoreReady()
    if BooAddonsCore then
        BooAddonsCore.Log("ready event sent, language=" .. state.language)
    end
end

local function SetRect(widget, x, y, w, h)
    if not IsValid(widget) then return end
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

local function OnWindowResized()
    if not IsValid(state.window) then return end
    local place = Try(function()
        return state.window:GetPlacementPlain()
    end)
    if type(place) ~= "table" then return end
    local w = tonumber(place.sizeX) or 1000
    local h = tonumber(place.sizeY) or 756
    SetRect(state.header, 0, 0, w, 35)
    SetRect(state.title, 18, 2, math.max(160, w - 240), 32)
    SetRect(state.languageButton, w - 100, 2, 48, 30)
    SetRect(state.closeButton, w - 47, 1, 46, 33)
    SetRect(state.tabsBar, 12, 42, math.max(120, w - 24), 38)
    SetRect(state.content, 0, CONTENT_TOP, w, math.max(120, h - CONTENT_TOP))
    BroadcastLayout(true)
    ScheduleLayoutLog()
end

local function InitResizer()
    if Resizer and Resizer.Init then
        pcall(
            Resizer.Init,
            101,
            state.window,
            nil,
            true,
            true,
            { MIN_WINDOW_WIDTH, MIN_WINDOW_HEIGHT },
            { 4, 6 },
            nil,
            OnWindowResized
        )
        Log("Resizer initialized min=" .. tostring(MIN_WINDOW_WIDTH) .. "x" .. tostring(MIN_WINDOW_HEIGHT))
    else
        LogError("LibResize is not available")
    end
end

local function InitWindow()
    state.form = rawget(_G, "mainForm") or Try(function()
        return common.GetAddonMainForm(CORE_NAME)
    end)
    if not state.form then
        state.form = Try(function()
            return common.GetAddonMainForm("UserAddon/" .. CORE_NAME)
        end)
    end
    if not state.form then
        LogError("main form not found")
        return false
    end

    state.widgetGroup = Try(function()
        return common.GetAddonRelatedWidgetGroup("BooCoreWidgets", true)
    end)
    state.textGroup = Try(function()
        return common.GetAddonRelatedTextGroup("BooCoreTexts", true)
    end)

    state.window = FindWidget("CoreWindow")
    state.header = FindWidget("CoreHeader")
    state.title = FindWidget("CoreTitle")
    state.languageButton = FindWidget("CoreLanguage")
    state.closeButton = FindWidget("CoreClose")
    state.tabsBar = FindWidget("CoreTabs")
    state.content = FindWidget("CoreContent")
    state.launcherPanel = FindWidget("CoreLauncherPanel")
    state.launcher = FindWidget("CoreLauncher")

    if not state.window then
        LogError("CoreWindow widget not found")
        return false
    end

    pcall(function()
        state.window:SetPlacementPlain({
            alignX = WIDGET_ALIGN_CENTER,
            alignY = WIDGET_ALIGN_CENTER,
            posX = 0,
            posY = 0,
            highPosX = 0,
            highPosY = 0,
            sizeX = 1000,
            sizeY = 756,
        })
        state.window:SetPriority(60)
        state.window:Show(false)
    end)

    if state.header then
        pcall(function() state.header:SetTransparentInput(false) end)
        pcall(function() state.header:SetPickChildrenOnly(false) end)
    end

    UpdateChrome()

    -- Restore the saved size before LibDnD initializes, so LibDnD clamps the
    -- restored window position against the actual resized dimensions.
    InitResizer()

    if DnD and DnD.Init then
        if state.window and state.header then
            pcall(DnD.Init, state.window, state.header, "BooAddonsCore.Window", true)
        end
        if state.launcherPanel then
            pcall(DnD.Init, state.launcherPanel, state.launcher or state.launcherPanel, "BooAddonsCore.Launcher", true)
        else
            pcall(DnD.Init, state.launcher, state.launcher, "BooAddonsCore.Launcher", true)
        end
        Log("DnD initialized for window and launcher")
    else
        LogError("LibDnD is not available")
    end
    OnWindowResized()
    return true
end

local function InitEvents()
    pcall(common.RegisterReactionHandler, OnTabClick, "boo_tab_click")
    pcall(common.RegisterReactionHandler, OnLanguageClick, "boo_lang_click")
    pcall(common.RegisterReactionHandler, OnCloseClick, "boo_close_click")
    pcall(common.RegisterReactionHandler, OnLauncherClick, "boo_launcher_click")

    pcall(common.RegisterEventHandler, function(params)
        RegisterTab(params)
    end, BooAddonsCore.EVENTS.REGISTER_TAB)

    pcall(common.RegisterEventHandler, function(params)
        if type(params) == "table" then
            UnregisterTab(params.id)
        end
    end, BooAddonsCore.EVENTS.UNREGISTER_TAB)

    pcall(common.RegisterEventHandler, function(params)
        if type(params) == "table" and type(params.id) == "string" then
            if SetActiveTab(params.id) then
                OpenWindow()
            end
        end
    end, BooAddonsCore.EVENTS.ACTIVATE_TAB)

    pcall(common.RegisterEventHandler, function(params)
        if type(params) ~= "table" then return end
        local stateValue = params.state
        if stateValue == ADDON_STATE_UNLOADING or stateValue == ADDON_STATE_RELOADING
            or stateValue == ADDON_STATE_NOT_LOADED or stateValue == ADDON_STATE_NOT_INITED then
            if params.name and params.name ~= CORE_NAME and params.name ~= "UserAddon/" .. CORE_NAME then
                RemoveTabsByOwner(params.name)
            end
        end
    end, "EVENT_ADDON_LOAD_STATE_CHANGED")

    pcall(common.RegisterEventHandler, OnSlashCommand, "EVENT_UNKNOWN_SLASH_COMMAND")
end

local function Init()
    state.language = LoadLanguage()

    if not InitWindow() then
        return
    end

    InitEvents()

    if DnD then
        DnD.OnLayoutChanged = function()
            BroadcastLayout(true)
            ScheduleLayoutLog()
        end
    end

    if BooAddonsCore then
        BooAddonsCore.Log("service started v" .. tostring(BooAddonsCore.GetVersion())
            .. " language=" .. tostring(state.language))
    end

    Broadcast(BooAddonsCore.EVENTS.CORE_READY, { language = state.language })
    OnCoreReady()
end

Init()
