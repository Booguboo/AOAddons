-- TestBooConsumer: consumer addon for BooAddonsCore resources and its tabbed UI.

local ADDON_NAME = "TestBooConsumer"
local TAB_ID = "test"
local LIB_FILE = "/Mods/Addons/BooAddonsCore/Lib/Core.lua"

local state = {
    widgetGroup = nil,
    textureGroup = nil,
    textGroup = nil,
    soundGroup = nil,
    sound = nil,
    language = "ru",
    tabRoot = nil,
    tabTitle = nil,
    tabBody = nil,
    tabButton = nil,
    tabButtonId = nil,
    layout = nil,
}

local function Log(message)
    pcall(common.LogInfo, ADDON_NAME, tostring(message))
end

local function LogError(message)
    pcall(common.LogError, ADDON_NAME, tostring(message))
end

local function Try(fn)
    if type(fn) ~= "function" then
        return nil
    end
    local ok, result = pcall(fn)
    if ok then
        return result
    end
    return nil
end

local function IsValid(widget)
    if not widget then return false end
    return Try(function()
        return widget:IsValid()
    end) == true
end

local function ToPlainText(value)
    if value == nil then
        return "<nil>"
    end
    if type(value) == "string" then
        return value
    end
    local plain = Try(function()
        return userMods.FromWString(value)
    end)
    if type(plain) == "string" then
        return plain
    end
    return tostring(value)
end

local function ResolveGroups()
    state.widgetGroup = Try(function()
        return common.GetAddonRelatedWidgetGroup("BooCoreWidgets", true)
    end)
    state.textureGroup = Try(function()
        return common.GetAddonRelatedTextureGroup("BooCoreTextures", true)
    end)
    state.textGroup = Try(function()
        return common.GetAddonRelatedTextGroup("BooCoreTexts", true)
    end)
    state.soundGroup = Try(function()
        return common.GetAddonRelatedSoundGroup("BooCoreSounds", true)
    end)
end

local function GetSharedText(key)
    if not state.textGroup then
        return nil
    end
    return Try(function()
        return state.textGroup:GetText(key)
    end)
end

local function SetLabel(widget, text)
    if not IsValid(widget) then return end
    pcall(function()
        widget:SetVal("value", BooAddonsCore.Wide(text))
    end)
end

local function UpdateTabText()
    local title
    local body
    if state.language == "ru" then
        title = "Тест BooAddonsCore"
        body = "Это вкладка аддона TestBooConsumer внутри окна BooAddonsCore.\n"
            .. "Общие функции, тексты, звук и шаблоны работают."
    else
        title = "BooAddonsCore Test"
        body = "This is the TestBooConsumer addon tab inside the BooAddonsCore window.\n"
            .. "Shared functions, texts, sound and templates work."
    end
    SetLabel(state.tabTitle, title)
    SetLabel(state.tabBody, body)
    SetLabel(state.tabButton, state.language == "ru" and "Проверить звук" or "Test sound")
end

local function PlaceChild(widget, x, y, w, h)
    if not IsValid(widget) then return end
    pcall(function()
        widget:SetPlacementPlain({
            alignX = WIDGET_ALIGN_LOW,
            alignY = WIDGET_ALIGN_LOW,
            posX = x,
            posY = y,
            sizeX = w,
            sizeY = h,
        })
    end)
end

local function RepositionContent(layout)
    if not IsValid(state.tabRoot) then return end
    local cx = tonumber(layout and layout.contentX) or 12
    local cy = tonumber(layout and layout.contentY) or 86
    local cw = tonumber(layout and layout.contentW) or 976
    PlaceChild(state.tabTitle, cx + 24, cy + 20, math.max(200, cw - 48), 44)
    PlaceChild(state.tabBody, cx + 24, cy + 78, math.max(200, cw - 48), 160)
    PlaceChild(state.tabButton, cx + 24, cy + 250, 260, 34)
end

local function ApplyLayout()
    local root = state.tabRoot
    if not IsValid(root) then return end
    local layout = state.layout
    if layout then
        RepositionContent(layout)
    end
    if not layout or layout.visible ~= true or layout.activeId ~= TAB_ID then
        pcall(function() root:Show(false) end)
        return
    end
    BooAddonsCore.PlaceOverlay(root, layout)
    pcall(function() root:Show(true) end)
end

local function AttachTab(params)
    if type(params) == "table" and type(params.language) == "string" then
        state.language = params.language
    end
    if IsValid(state.tabRoot) and IsValid(state.tabTitle) and IsValid(state.tabBody)
        and IsValid(state.tabButton) then
        UpdateTabText()
        ApplyLayout()
        return
    end

    state.tabRoot = BooAddonsCore.CreateWidget(
        "BooCoreWidgets", "TabHost", nil, "TestBooRoot", 0, 0, 976, 656
    )
    if not state.tabRoot then
        LogError("tab root widget creation failed")
        return
    end
    pcall(function() state.tabRoot:Show(false) end)

    state.tabTitle = BooAddonsCore.CreateWidget(
        "BooCoreWidgets", "Text", state.tabRoot, "TestBooTabTitle", 24, 24, 920, 44
    )
    state.tabBody = BooAddonsCore.CreateWidget(
        "BooCoreWidgets", "Text", state.tabRoot, "TestBooTabBody", 24, 82, 920, 160
    )
    state.tabButton = BooAddonsCore.CreateWidget(
        "BooCoreWidgets", "Button", state.tabRoot, "TestBooSoundButton", 24, 260, 260, 34
    )
    state.tabButtonId = Try(function()
        return state.tabButton and state.tabButton:GetId()
    end)
    UpdateTabText()
    RepositionContent(state.layout)
    ApplyLayout()
    Log("tab attached: root=" .. tostring(state.tabRoot ~= nil)
        .. " title=" .. tostring(state.tabTitle ~= nil)
        .. " body=" .. tostring(state.tabBody ~= nil)
        .. " button=" .. tostring(state.tabButton ~= nil)
        .. " buttonId=" .. tostring(state.tabButtonId))
end

local function RegisterTab()
    BooAddonsCore.RegisterTab({
        id = TAB_ID,
        owner = common.GetAddonSysName(),
        titleRu = "Тест",
        titleEn = "Test",
        order = 10,
    })
    Log("tab registration sent: " .. TAB_ID)
end

local function PlayPing()
    if not state.soundGroup then
        LogError("sound: group BooCoreSounds is missing")
        return
    end

    if not state.sound then
        local soundId = Try(function()
            return state.soundGroup:GetSound("Ping")
        end)
        if not soundId then
            LogError("sound: GetSound(Ping) returned nil")
            return
        end
        state.sound = Try(function()
            return common.CreateSound(soundId)
        end)
        if not state.sound then
            LogError("sound: common.CreateSound failed")
            return
        end
    end

    pcall(function()
        state.sound:Stop(true)
    end)
    pcall(function()
        state.sound:SetVolume(1)
    end)
    local ok, err = pcall(function()
        state.sound:Play()
    end)
    if ok then
        Log("sound: Ping played")
    else
        LogError("sound: Play failed: " .. tostring(err))
    end
end

local function OnSoundButtonClick(params)
    if type(params) ~= "table" then return end
    if params.active == false then return end
    local widget = params.widget
    if not IsValid(widget) then return end
    local widgetId = Try(function()
        return widget:GetId()
    end)
    if state.tabButtonId == nil or widgetId ~= state.tabButtonId then
        return
    end
    Log("button: sound test clicked")
    PlayPing()
end

local function TestText()
    local title = GetSharedText("Title")
    local body = GetSharedText("Body")
    local message = "Title=" .. ToPlainText(title) .. " | Body=" .. ToPlainText(body)
    Log("text: " .. message)
    if BooAddonsCore then
        BooAddonsCore.Chat(message)
    end
end

local function TestLib()
    if not BooAddonsCore then
        LogError("lib: BooAddonsCore global is missing")
        return
    end
    local message = "version=" .. tostring(BooAddonsCore.GetVersion())
        .. " consumer=" .. tostring(BooAddonsCore.GetConsumerName())
        .. " add(20,22)=" .. tostring(BooAddonsCore.Add(20, 22))
    Log("lib: " .. message)
    BooAddonsCore.Chat(message)
end

local function LogStatus()
    Log("=== BooAddonsCore tab prototype status ===")
    if BooAddonsCore then
        Log("lib: version=" .. tostring(BooAddonsCore.GetVersion())
            .. " consumer=" .. tostring(BooAddonsCore.GetConsumerSysName())
            .. " add(20,22)=" .. tostring(BooAddonsCore.Add(20, 22)))
    else
        LogError("lib: BooAddonsCore global is missing; check " .. LIB_FILE)
    end
    Log("groups: widgets=" .. tostring(state.widgetGroup ~= nil)
        .. " textures=" .. tostring(state.textureGroup ~= nil)
        .. " texts=" .. tostring(state.textGroup ~= nil)
        .. " sounds=" .. tostring(state.soundGroup ~= nil))
    Log("tab: root=" .. tostring(IsValid(state.tabRoot))
        .. " title=" .. tostring(IsValid(state.tabTitle))
        .. " body=" .. tostring(IsValid(state.tabBody))
        .. " button=" .. tostring(IsValid(state.tabButton))
        .. " buttonId=" .. tostring(state.tabButtonId)
        .. " language=" .. tostring(state.language)
        .. " layout=" .. tostring(state.layout ~= nil))
end

local function SendHelp()
    if BooAddonsCore then
        BooAddonsCore.Chat("commands: /bootest tab | sound | text | lib | status; core window: /boo")
    end
end

local function OnSlashCommand(params)
    if type(params) ~= "table" then
        return
    end
    local raw = Try(function()
        return userMods.FromWString(params.text)
    end)
    if type(raw) ~= "string" then
        return
    end
    local command, args = string.match(raw, "^[/\\](%S+)%s*(.*)$")
    if not command then
        return
    end
    command = string.lower(command)
    if command ~= "bootest" then
        return
    end

    local arg = string.lower(string.match(args or "", "^(%S+)") or "")
    if arg == "tab" then
        BooAddonsCore.ActivateTab(TAB_ID)
    elseif arg == "sound" then
        PlayPing()
    elseif arg == "text" then
        TestText()
    elseif arg == "lib" then
        TestLib()
    elseif arg == "status" then
        LogStatus()
    else
        LogStatus()
        SendHelp()
    end
end

local function OnCoreReady()
    Log("core ready event received, re-registering tab")
    RegisterTab()
end

local function OnTabReady(params)
    if type(params) ~= "table" then return end
    if params.id ~= TAB_ID then return end
    AttachTab(params)
end

local function OnLanguageChanged(params)
    if type(params) ~= "table" or type(params.language) ~= "string" then return end
    state.language = params.language
    UpdateTabText()
    Log("language changed: " .. state.language)
end

local function OnTabChanged(params)
    if type(params) ~= "table" then return end
    Log("active tab changed: " .. tostring(params.activeId))
end

local function OnLayout(params)
    if type(params) ~= "table" then return end
    state.layout = {
        visible = params.visible == true,
        activeId = type(params.activeId) == "string" and params.activeId or "",
        x = tonumber(params.x) or 0,
        y = tonumber(params.y) or 0,
        w = tonumber(params.w) or 0,
        h = tonumber(params.h) or 0,
        contentX = tonumber(params.contentX) or 12,
        contentY = tonumber(params.contentY) or 86,
        contentW = tonumber(params.contentW) or 976,
        contentH = tonumber(params.contentH) or 656,
    }
    ApplyLayout()
end

local function Init()
    Log("init: loading shared library from " .. LIB_FILE)
    if not BooAddonsCore then
        LogError("init: shared library is not available")
        return
    end
    Log("init: shared library loaded, version=" .. tostring(BooAddonsCore.GetVersion()))

    ResolveGroups()

    pcall(common.RegisterEventHandler, OnCoreReady, BooAddonsCore.EVENTS.CORE_READY)
    pcall(common.RegisterEventHandler, OnTabReady, BooAddonsCore.EVENTS.TAB_READY)
    pcall(common.RegisterEventHandler, OnLanguageChanged, BooAddonsCore.EVENTS.LANGUAGE_CHANGED)
    pcall(common.RegisterEventHandler, OnTabChanged, BooAddonsCore.EVENTS.TAB_CHANGED)
    pcall(common.RegisterEventHandler, OnLayout, BooAddonsCore.EVENTS.LAYOUT)
    pcall(common.RegisterEventHandler, OnSlashCommand, "EVENT_UNKNOWN_SLASH_COMMAND")
    pcall(common.RegisterReactionHandler, OnSoundButtonClick, "boo_button_click")

    RegisterTab()
    LogStatus()
    Log("init: done; use /bootest tab | sound | text | lib | status, /boo to open the core window")
end

Init()
