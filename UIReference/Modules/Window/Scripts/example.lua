-- Window: minimal self-contained helper for the reference window module.
-- Requires LibDnD (global DnD) for dragging; copy it once into the addon.

local GROUP = "UIRefWindow"
local CLOSE_REACTION = "ui_window_close_click"
local LANG_REACTION = "ui_window_language_click"
local POINT_REACTION = "ui_window_pointing"
local ADDON_NAME = "UIReference"

local entries = {}       -- window widget id -> entry
local closeButtons = {}  -- close button id -> entry
local langButtons = {}   -- language button id -> entry
local pointById = {}     -- control button id -> pointing visual entry
local pointByName = {}   -- control button name -> pointing visual entry
local handlersRegistered = false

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

local function Log(message)
    pcall(common.LogInfo, ADDON_NAME, tostring(message))
end

local function LogError(message)
    pcall(common.LogError, ADDON_NAME, tostring(message))
end

local function GetForm()
    local form = rawget(_G, "mainForm")
    if form then return form end
    return Try(common.GetAddonMainForm, ADDON_NAME)
end

local function Child(widget, name)
    if not IsValid(widget) then return nil end
    return Try(function() return widget:GetChildChecked(name, false) end)
end

local function SetPlacement(widget, x, y, w, h)
    if not IsValid(widget) then return end
    pcall(function()
        widget:SetPlacementPlain({
            alignX = WIDGET_ALIGN_LOW,
            alignY = WIDGET_ALIGN_LOW,
            posX = x or 0,
            posY = y or 0,
            sizeX = w or 32,
            sizeY = h or 32,
        })
    end)
end

local function SetText(widget, value)
    if not IsValid(widget) or value == nil then return end
    local text = value
    if type(text) == "string" then
        local ok, wide = pcall(userMods.ToWString, text)
        if ok and wide ~= nil then text = wide end
    end
    pcall(function() widget:SetVal("value", text) end)
end

local function ApplyPoint(point, active)
    if IsValid(point.normalText) then
        pcall(function() point.normalText:Show(not active) end)
    end
    if IsValid(point.activeText) then
        pcall(function() point.activeText:Show(active) end)
    end
    if IsValid(point.accent) then
        pcall(function() point.accent:Show(true) end)
    end
end

local function BindPoint(entry, button, kind)
    if not IsValid(button) then return end
    local isLanguage = kind == "language"
    local point = {
        button = button,
        normalText = Child(button, isLanguage and "WindowLanguageText" or "WindowCloseText"),
        activeText = Child(button, isLanguage and "WindowLanguageTextActive" or "WindowCloseTextActive"),
        accent = Child(button, isLanguage and "WindowLanguageAccent" or "WindowCloseAccent"),
    }
    local id = Try(function() return button:GetId() end)
    if id then pointById[id] = point end
    local widgetName = Try(function() return button:GetName() end)
    if widgetName then pointByName[widgetName] = point end
    entry.points[#entry.points + 1] = point
    ApplyPoint(point, false)
end

local function ResetPoints(entry)
    for _, point in ipairs(entry.points or {}) do
        ApplyPoint(point, false)
    end
end

local function GetScreenSize()
    local params = Try(common.GetPosConverterParams)
    if type(params) == "table" then
        return tonumber(params.fullVirtualSizeX) or 1600,
            tonumber(params.fullVirtualSizeY) or 900
    end
    return 1600, 900
end

local function EnsureEntry(window)
    local id = Try(function() return window:GetId() end)
    if not id then return nil end
    local entry = entries[id]
    if not entry or entry.window ~= window or not IsValid(entry.window) then
        return nil
    end
    return entry
end

local UIWindow = {}

function UIWindow.Create(opts)
    opts = opts or {}
    local form = GetForm()
    if not form then
        LogError("window: main form not found")
        return nil
    end
    local group = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    local desc = group and Try(function() return group:GetWidget("Window") end)
    if not desc then
        LogError("window: template group or Window template not found")
        return nil
    end
    local window = Try(function() return form:CreateChildByDesc(desc) end)
    if not window then
        LogError("window: CreateChildByDesc failed")
        return nil
    end

    local width = math.max(420, tonumber(opts.width) or 860)
    local height = math.max(260, tonumber(opts.height) or 560)
    local screenW, screenH = GetScreenSize()
    local x = tonumber(opts.x) or math.floor((screenW - width) / 2)
    local y = tonumber(opts.y) or math.floor((screenH - height) / 2)
    if x < 8 then x = 8 end
    if y < 8 then y = 8 end

    local name = opts.name or "UIReferenceWindow"
    pcall(function() window:SetName(name) end)
    pcall(function() window:SetPriority(opts.priority or 500) end)
    SetPlacement(window, x, y, width, height)

    -- Create parts dynamically and AddChild them, matching BossMarkersV1's
    -- working window structure (static children + PickChildrenOnly=true
    -- on the root were not picked by input in game).
    local function CreatePart(templateName, name, x, y, w, h, priority)
        local partDesc = Try(function() return group:GetWidget(templateName) end)
        if not partDesc then
            LogError("window: part template missing: " .. tostring(templateName))
            return nil
        end
        local part = Try(function() return form:CreateChildByDesc(partDesc) end)
        if not part then return nil end
        pcall(function() window:AddChild(part) end)
        pcall(function() part:SetName(name) end)
        if priority then pcall(function() part:SetPriority(priority) end) end
        SetPlacement(part, x, y, w, h)
        pcall(function() part:Show(true) end)
        return part
    end

    local header = CreatePart("WindowHeader", "WindowHeader", 4, 6, width - 8, 36, 1)
    local title = CreatePart("WindowTitle", "WindowTitle", 18, 10, math.max(120, width - 280), 28, 5)
    local languageButton = CreatePart("WindowLanguageButton", "WindowLanguageButton", width - 66, 6, 28, 36, 10)
    local closeButton = CreatePart("WindowCloseButton", "WindowCloseButton", width - 36, 6, 32, 36, 10)
    local content = CreatePart("WindowContent", "WindowContent", 8, 42, width - 16, height - 50, 1)

    if not header or not title or not languageButton or not closeButton or not content then
        pcall(function() window:DestroyWidget() end)
        return nil
    end

    local id = Try(function() return window:GetId() end)
    if not id then
        pcall(function() window:DestroyWidget() end)
        LogError("window: widget id is missing")
        return nil
    end

    local entry = {
        id = id,
        window = window,
        header = header,
        title = title,
        languageButton = languageButton,
        closeButton = closeButton,
        content = content,
        points = {},
        visible = true,
        onClose = type(opts.onClose) == "function" and opts.onClose or nil,
        onToggleLanguage = type(opts.onToggleLanguage) == "function" and opts.onToggleLanguage or nil,
    }
    entries[id] = entry

    local closeId = closeButton and Try(function() return closeButton:GetId() end)
    if closeId then closeButtons[closeId] = entry end
    local langId = languageButton and Try(function() return languageButton:GetId() end)
    if langId then langButtons[langId] = entry end

    UIWindow.SetTitle(window, opts.title or "Window")
    UIWindow.SetLanguageLabel(window, opts.languageLabel or "RU")

    local closeText = Child(closeButton, "WindowCloseText")
    SetText(closeText, "X")
    local closeTextActive = Child(closeButton, "WindowCloseTextActive")
    SetText(closeTextActive, "X")
    BindPoint(entry, languageButton, "language")
    BindPoint(entry, closeButton, "close")

    local dragKey = opts.dragKey or "UIReference.Window"
    if DnD and type(DnD.Init) == "function" and IsValid(header) then
        local ok, err = pcall(DnD.Init, window, header, dragKey, true)
        if ok then
            local registered = 0
            if DnD and DnD.Widgets then
                for _ in pairs(DnD.Widgets) do registered = registered + 1 end
            end
            local dndState = Try(function() return header:DNDGetState() end)
            Log(string.format(
                "window: DnD initialized, key=%s, widgets=%s, headerState=%s",
                tostring(dragKey), tostring(registered), tostring(dndState)
            ))
        else
            LogError("window: DnD.Init failed: " .. tostring(err))
        end
    else
        LogError("window: LibDnD is not available, dragging is disabled")
    end

    pcall(function() window:Show(true) end)
    entry.visible = true
    return window
end

function UIWindow.SetTitle(window, value)
    local entry = EnsureEntry(window)
    if entry then
        SetText(entry.title, value)
    elseif IsValid(window) then
        SetText(Child(window, "WindowTitle"), value)
    end
end

function UIWindow.SetLanguageLabel(window, value)
    local entry = EnsureEntry(window)
    local button = entry and entry.languageButton or Child(window, "WindowLanguageButton")
    SetText(Child(button, "WindowLanguageText"), value)
    SetText(Child(button, "WindowLanguageTextActive"), value)
end

function UIWindow.GetContent(window)
    local entry = EnsureEntry(window)
    if entry then return entry.content end
    return Child(window, "WindowContent")
end

function UIWindow.Show(window)
    local entry = EnsureEntry(window)
    if not entry then return end
    ResetPoints(entry)
    pcall(function() entry.window:Show(true) end)
    entry.visible = true
end

function UIWindow.Hide(window)
    local entry = EnsureEntry(window)
    if not entry then return end
    ResetPoints(entry)
    pcall(function() entry.window:Show(false) end)
    entry.visible = false
end

function UIWindow.IsVisible(window)
    local entry = EnsureEntry(window)
    return entry ~= nil and entry.visible == true
end

function UIWindow.Toggle(window)
    if UIWindow.IsVisible(window) then
        UIWindow.Hide(window)
    else
        UIWindow.Show(window)
    end
end

function UIWindow.Destroy(window)
    local entry = EnsureEntry(window)
    if DnD and type(DnD.Remove) == "function" then
        pcall(DnD.Remove, entry and entry.window or window)
    end
    if not entry then
        if IsValid(window) then
            pcall(function() window:DestroyWidget() end)
        end
        return
    end
    entries[entry.id] = nil
    if entry.closeButton then
        local closeId = Try(function() return entry.closeButton:GetId() end)
        if closeId then closeButtons[closeId] = nil end
    end
    if entry.languageButton then
        local langId = Try(function() return entry.languageButton:GetId() end)
        if langId then langButtons[langId] = nil end
    end
    for _, point in ipairs(entry.points or {}) do
        local pointId = Try(function() return point.button:GetId() end)
        if pointId then pointById[pointId] = nil end
        local pointName = Try(function() return point.button:GetName() end)
        if pointName and pointByName[pointName] == point then pointByName[pointName] = nil end
    end
    if IsValid(entry.window) then
        pcall(function() entry.window:DestroyWidget() end)
    end
end

local function OnCloseClick(params)
    if type(params) ~= "table" or params.active == false then return end
    local widget = params.widget
    if not IsValid(widget) then return end
    local id = Try(function() return widget:GetId() end)
    local entry = id and closeButtons[id]
    if not entry then return end
    if type(entry.onClose) == "function" then
        entry.onClose(entry.window)
    else
        UIWindow.Hide(entry.window)
    end
end

local function OnLanguageClick(params)
    if type(params) ~= "table" or params.active == false then return end
    local widget = params.widget
    if not IsValid(widget) then return end
    local id = Try(function() return widget:GetId() end)
    local entry = id and langButtons[id]
    if entry and type(entry.onToggleLanguage) == "function" then
        entry.onToggleLanguage(entry.window)
    end
end

local function OnPointing(params)
    if type(params) ~= "table" then return end
    local point = nil
    local widget = params.widget
    if IsValid(widget) then
        local id = Try(function() return widget:GetId() end)
        point = id and pointById[id]
    end
    if not point and type(params.sender) == "string" then
        point = pointByName[params.sender]
    end
    if not point then return end
    ApplyPoint(point, params.active == true)
end

if not handlersRegistered then
    handlersRegistered = true
    pcall(common.RegisterReactionHandler, OnCloseClick, CLOSE_REACTION)
    pcall(common.RegisterReactionHandler, OnLanguageClick, LANG_REACTION)
    pcall(common.RegisterReactionHandler, OnPointing, POINT_REACTION)
end

Global("UIWindow", UIWindow)

-- Usage:
-- local w = UIWindow.Create({
--     title = userMods.ToWString("My addon"),
--     languageLabel = "RU",
--     dragKey = "MyAddon.MainWindow",
--     onClose = function(window) UIWindow.Hide(window) end,
--     onToggleLanguage = function(window) ... end,
-- })
-- local content = UIWindow.GetContent(w) -- add child widgets here
-- UIWindow.Show(w) / UIWindow.Hide(w) / UIWindow.Toggle(w)
-- UIWindow.SetTitle(w, userMods.ToWString("New title"))
-- UIWindow.SetLanguageLabel(w, "EN")
-- UIWindow.Destroy(w)
