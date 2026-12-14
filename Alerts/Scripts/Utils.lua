local A = AlertsAddon

A.version = "1.0.0"
A.unloading = false
A.eventRegistrations = {}
A.reactionRegistrations = {}
A.unloadCallbacks = {}
A.Language = "en"

-- Encoding -------------------------------------------------------------------
-- Lua source and saved settings are UTF-8, while the game's ToWString/FromWString
-- use the system ANSI code page (cp1251 on Russian Windows). Convert between
-- UTF-8 and the native encoding at the boundary.

local CP1251_HIGH = {
    0x0402, 0x0403, 0x201A, 0x0453, 0x201E, 0x2026, 0x2020, 0x2021,
    0x20AC, 0x2030, 0x0409, 0x2039, 0x040A, 0x040C, 0x040B, 0x040F,
    0x0452, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014,
    0x0098, 0x2122, 0x0459, 0x203A, 0x045A, 0x045C, 0x045B, 0x045F,
    0x00A0, 0x040E, 0x045E, 0x0408, 0x00A4, 0x0490, 0x00A6, 0x00A7,
    0x0401, 0x00A9, 0x0404, 0x00AB, 0x00AC, 0x00AD, 0x00AE, 0x0407,
    0x00B0, 0x00B1, 0x0406, 0x0456, 0x0491, 0x00B5, 0x00B6, 0x00B7,
    0x0451, 0x2116, 0x0454, 0x00BB, 0x0458, 0x0405, 0x0455, 0x0457,
}

local function Utf8Encode(cp)
    if cp < 0x80 then
        return string.char(cp)
    elseif cp < 0x800 then
        return string.char(0xC0 + math.floor(cp / 0x40), 0x80 + cp % 0x40)
    elseif cp < 0x10000 then
        return string.char(
            0xE0 + math.floor(cp / 0x1000),
            0x80 + math.floor(cp / 0x40) % 0x40,
            0x80 + cp % 0x40
        )
    end
    return string.char(
        0xF0 + math.floor(cp / 0x40000),
        0x80 + math.floor(cp / 0x1000) % 0x40,
        0x80 + math.floor(cp / 0x40) % 0x40,
        0x80 + cp % 0x40
    )
end

local cp1251ToUtf8 = {}
local utf8ToCp1251 = {}
for byte = 128, 255 do
    local cp
    if byte <= 191 then
        cp = CP1251_HIGH[byte - 127]
    else
        cp = 0x0410 + (byte - 192)
    end
    if cp and cp ~= 0x0098 then
        local char = Utf8Encode(cp)
        cp1251ToUtf8[byte] = char
        utf8ToCp1251[char] = byte
    end
end

local function Utf8SequenceLength(value, index)
    local byte = value:byte(index)
    if not byte then return nil end
    if byte < 0x80 then return 1 end
    if byte >= 0xC2 and byte <= 0xDF then
        local b2 = value:byte(index + 1)
        if b2 and b2 >= 0x80 and b2 <= 0xBF then return 2 end
        return nil
    end
    if byte >= 0xE0 and byte <= 0xEF then
        local b2, b3 = value:byte(index + 1, index + 2)
        if b2 and b3 and b2 >= 0x80 and b2 <= 0xBF and b3 >= 0x80 and b3 <= 0xBF then
            return 3
        end
        return nil
    end
    if byte >= 0xF0 and byte <= 0xF4 then
        local b2, b3, b4 = value:byte(index + 1, index + 3)
        if b2 and b3 and b4 and b2 >= 0x80 and b2 <= 0xBF
            and b3 >= 0x80 and b3 <= 0xBF and b4 >= 0x80 and b4 <= 0xBF then
            return 4
        end
        return nil
    end
    return nil
end

local function Utf8ToCp1251(value)
    if not value:find("[\128-\255]") then return value end
    local out = {}
    local index = 1
    local length = #value
    while index <= length do
        local seqLen = Utf8SequenceLength(value, index)
        if not seqLen then
            out[#out + 1] = "?"
            index = index + 1
        elseif seqLen == 1 then
            out[#out + 1] = value:sub(index, index)
            index = index + 1
        else
            local char = value:sub(index, index + seqLen - 1)
            local byte = utf8ToCp1251[char]
            out[#out + 1] = byte and string.char(byte) or "?"
            index = index + seqLen
        end
    end
    return table.concat(out)
end

local function Cp1251ToUtf8(value)
    if not value:find("[\128-\255]") then return value end
    local out = {}
    for index = 1, #value do
        local byte = value:byte(index)
        if byte < 128 then
            out[#out + 1] = string.char(byte)
        else
            out[#out + 1] = cp1251ToUtf8[byte] or "?"
        end
    end
    return table.concat(out)
end

local function IsValidUtf8(value)
    local index = 1
    local length = #value
    while index <= length do
        local seqLen = Utf8SequenceLength(value, index)
        if not seqLen then return false end
        index = index + seqLen
    end
    return true
end

-- FromWString and ToWString do not always use the same encoding. Detect both
-- directions independently using the "Я" text resource.
local FromIsUtf8 = true
local ToIsUtf8 = true
do
    local okGroup, group = pcall(function()
        if type(common.GetAddonRelatedTextGroup) ~= "function" then return nil end
        return common.GetAddonRelatedTextGroup("AlertsEncoding", true)
    end)
    if okGroup and group then
        local okText, wt = pcall(function() return group:GetText("U042F") end)
        if okText and wt then
            local okPlain, plain = pcall(userMods.FromWString, wt)
            if okPlain and type(plain) == "string" then
                if plain == "\208\175" then
                    FromIsUtf8 = true
                elseif plain == "\223" then
                    FromIsUtf8 = false
                end
                if FromIsUtf8 then
                    local okRound, back = pcall(function()
                        return userMods.FromWString(userMods.ToWString(plain))
                    end)
                    ToIsUtf8 = okRound and back == plain
                else
                    local okRound, back = pcall(function()
                        return userMods.FromWString(userMods.ToWString("\208\175"))
                    end)
                    ToIsUtf8 = okRound and back == "\223"
                end
            end
        end
    end
end

local function ToNative(value)
    if ToIsUtf8 then
        return value
    end
    return Utf8ToCp1251(value)
end

local function FromNative(value)
    if FromIsUtf8 then
        return value
    end
    return Cp1251ToUtf8(value)
end

-- Repairs strings that were double-encoded as UTF-8 -> cp1251 -> UTF-8 by an
-- earlier version of the addon. Clean UTF-8 text is returned unchanged.
local function RepairMojibake(value)
    if not FromIsUtf8 or type(value) ~= "string" or not value:find("[\128-\255]") then
        return value
    end
    local out = {}
    local index = 1
    local length = #value
    while index <= length do
        local seqLen = Utf8SequenceLength(value, index)
        if not seqLen then return value end
        if seqLen == 1 then
            out[#out + 1] = value:sub(index, index)
        else
            local char = value:sub(index, index + seqLen - 1)
            local byte = utf8ToCp1251[char]
            if not byte then return value end
            out[#out + 1] = string.char(byte)
        end
        index = index + seqLen
    end
    local candidate = table.concat(out)
    if candidate ~= value and IsValidUtf8(candidate) and candidate:find("[\194-\244]") then
        return candidate
    end
    return value
end

A.Encoding = {
    kind = FromIsUtf8 and (ToIsUtf8 and "utf8" or "utf8-cp1251") or (ToIsUtf8 and "cp1251-utf8" or "cp1251"),
    ToNative = ToNative,
    FromNative = FromNative,
}

A.RepairText = RepairMojibake

local function ValidWidget(w)
    if not w then return false end
    local ok, res = pcall(function() return w:IsValid() end)
    return ok and res == true
end
A.IsValidWidget = ValidWidget

local function SafeCall(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, res = pcall(fn, ...)
    if ok then return res end
end
A.SafeCall = SafeCall

function A.Error(message, err)
    local text = "[Alerts] " .. A.Text(message or "error")
    if err ~= nil then text = text .. ": " .. A.Text(err) end
    pcall(function() LogError(text) end)
    pcall(function() userMods.SendSelfChatMessage(A.Wide(text), "notice") end)
end

function A.On(event, fn, filter)
    local wrapper = function(params)
        if A.unloading then return end
        local ok, err = pcall(fn, params or {})
        if not ok then A.Error(event, err) end
    end
    common.RegisterEventHandler(wrapper, event, filter)
    A.eventRegistrations[wrapper] = { event = event, filter = filter }
    return wrapper
end

function A.OnReaction(reaction, fn)
    local wrapper = function(params)
        if A.unloading then return end
        local ok, err = pcall(fn, params or {})
        if not ok then A.Error(reaction, err) end
    end
    common.RegisterReactionHandler(wrapper, reaction)
    A.reactionRegistrations[wrapper] = reaction
    return wrapper
end

function A.OnUnload(key, fn)
    A.unloadCallbacks[key] = fn
end

function A.Shutdown()
    if A.unloading then return end
    A.unloading = true
    for key, fn in pairs(A.unloadCallbacks) do
        local ok, err = pcall(fn)
        if not ok then A.Error("unloading " .. tostring(key), err) end
    end
    A.unloadCallbacks = {}
    for wrapper, info in pairs(A.eventRegistrations) do
        pcall(common.UnRegisterEventHandler, wrapper, info.event, info.filter)
    end
    A.eventRegistrations = {}
    for wrapper, reaction in pairs(A.reactionRegistrations) do
        pcall(common.UnRegisterReactionHandler, wrapper, reaction)
    end
    A.reactionRegistrations = {}
end

function A.Copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for k, v in pairs(value) do
        result[k] = A.Copy(v)
    end
    return result
end

function A.Text(value)
    if value == nil then return "" end
    if type(value) == "string" then return value end
    if type(value) == "number" or type(value) == "boolean" then return tostring(value) end
    local ok, res = pcall(userMods.FromWString, value)
    if ok and type(res) == "string" then return FromNative(res) end
    return tostring(value)
end

function A.Wide(value)
    if value == nil then value = "" end
    if type(value) == "number" or type(value) == "boolean" then value = tostring(value) end
    if type(value) ~= "string" then return value end
    local native = ToNative(value)
    local ok, res = pcall(userMods.ToWString, native)
    if ok and res ~= nil then return res end
    return value
end

function A.Trim(value)
    return (A.Text(value):match("^%s*(.-)%s*$")) or ""
end

function A.Contains(list, value)
    for _, item in ipairs(list or {}) do
        if item == value then return true end
    end
    return false
end

function A.IsPlayer(id)
    if id == nil then return nil end
    local exists = SafeCall(object.IsExist, id)
    if exists ~= true then return nil end
    local ok, res = pcall(object.IsPlayer, id)
    if ok then return res == true end
    if SafeCall(object.IsUnit, id) ~= true then return false end
    local ok2, res2 = pcall(unit.IsPlayer, id)
    if ok2 then return res2 == true end
    return nil
end

function A.BuffSource(buff, buffId)
    if not buff then return nil end
    local producer = buff.producer
    local casterId = buff.casterId or (producer and producer.casterId)
    local spellId = producer and producer.spellId
    if buffId and not (producer and producer.spellId) and SafeCall(object.IsValidBuff, buffId) == true then
        local ok, info = pcall(object.GetBuffProducer, buffId)
        if ok and info then
            casterId = buff.casterId or (producer and producer.casterId) or info.casterId
            spellId = info.spellId or spellId
        end
    end
    return casterId, spellId
end

-- Localization ---------------------------------------------------------------

A.Locale = {}
A.Locale.missing = {}

function A.Locale.GetLanguage()
    return A.Language
end

function A.Locale.SetLanguage(lang)
    if lang ~= "ru" and lang ~= "en" then lang = "en" end
    A.Language = lang
    return lang
end

function A.T(key, ...)
    if A.Locales == nil then return tostring(key) end
    local short = key
    if type(short) == "string" then
        short = short:gsub("^Module11%.", ""):gsub("^Global%.", "")
    end
    local catalog = A.Locales[A.Language] or A.Locales.en
    local value = catalog and catalog[short]
    if value == nil then
        local english = A.Locales.en
        value = english and english[short]
    end
    if value == nil then
        value = tostring(key)
        A.Locale.missing[key] = true
    end
    if select("#", ...) > 0 then
        local ok, formatted = pcall(string.format, value, ...)
        if ok then return formatted end
    end
    return value
end

function A.SoundLabel(soundName)
    if A.SoundLabelKeys[soundName] then
        return A.T(A.SoundLabelKeys[soundName])
    end
    return (tostring(soundName):gsub("^Custom", ""))
end

-- Strings --------------------------------------------------------------------

A.Strings = {}

local cyrillicLower = {
    ["Ё"] = "ё", ["А"] = "а", ["Б"] = "б", ["В"] = "в", ["Г"] = "г",
    ["Д"] = "д", ["Е"] = "е", ["Ж"] = "ж", ["З"] = "з", ["И"] = "и",
    ["Й"] = "й", ["К"] = "к", ["Л"] = "л", ["М"] = "м", ["Н"] = "н",
    ["О"] = "о", ["П"] = "п", ["Р"] = "р", ["С"] = "с", ["Т"] = "т",
    ["У"] = "у", ["Ф"] = "ф", ["Х"] = "х", ["Ц"] = "ц", ["Ч"] = "ч",
    ["Ш"] = "ш", ["Щ"] = "щ", ["Ъ"] = "ъ", ["Ы"] = "ы", ["Ь"] = "ь",
    ["Э"] = "э", ["Ю"] = "ю", ["Я"] = "я",
}

local function LowerCyrillic(value)
    local result = value:lower()
    result = result:gsub("[%z\1-\127\194-\244][\128-\191]*", function(ch)
        return cyrillicLower[ch] or ch
    end)
    return result
end

local function RichToPlain(text)
    if not text:find("<[tT]%s+[^>]*[hH][rR][eE][fF]%s*=") then
        return text
    end
    local ok, res = pcall(function()
        local vt = common.CreateValuedText({ format = A.Wide(text) })
        return A.Text(vt:ToWString())
    end)
    if ok and type(res) == "string" and res ~= "" and not res:find("<[tT]%s") then
        return res
    end
    return text
end

function A.Strings.VisibleText(value)
    local text = A.Text(value)
    text = RichToPlain(text)
    text = text:gsub("<[bB][rR]%s*/?%s*>", " ")
    text = text:gsub("<[^>]*>", "")
    text = text:gsub("&nbsp;", " ")
    text = text:gsub("&#160;", " ")
    text = text:gsub("&#[xX]0*[aA]0;", " ")
    text = text:gsub("\194\160", " ")
    text = text:gsub("\226\128\175", " ")
    text = text:gsub("\226\128\139", "")
    text = text:gsub("\239\187\191", "")
    return A.Trim(text)
end

function A.Strings.Normalize(value)
    local text = A.Trim(value)
    text = text:gsub("%s+", " ")
    return LowerCyrillic(text)
end

function A.Strings.VisibleName(value)
    return A.Strings.Normalize(A.Strings.VisibleText(value))
end

function A.Strings.IsEffectPlaceholder(value)
    if type(value) ~= "string" then return false end
    if value == "all_placeholder" or value:match("^all_placeholder_%d+$") then return true end
    if value == "все_эффекты" or value:match("^все_эффекты_%d+$") then return true end
    return false
end

function A.Strings.Folded(value)
    return A.Strings.Normalize(value)
end

-- Icons ----------------------------------------------------------------------

A.Icons = {}
local iconCache = {}

function A.Icons.Get(name)
    if name == nil then return nil end
    local key = A.Strings.VisibleName(name)
    if key == "" then return nil end
    if iconCache[key] then return iconCache[key] end
    local found = nil
    local function scan(id)
        if found or not id then return end
        local buffs = SafeCall(object.GetBuffs, id)
        for _, buffId in pairs(buffs or {}) do
            local info = SafeCall(object.GetBuffInfo, buffId)
            if info and info.texture and A.Strings.VisibleName(info.name) == key then
                found = info.texture
                return
            end
        end
    end
    if avatar.IsExist() then
        scan(avatar.GetId())
        scan(avatar.GetTarget())
        local units = SafeCall(avatar.GetUnitList) or {}
        for _, id in pairs(units) do scan(id) end
    end
    if found then
        iconCache[key] = found
        return found
    end
    return nil
end

function A.Icons.ClearCache()
    iconCache = {}
end

A.On("EVENT_AVATAR_CREATED", function() iconCache = {} end)
A.On("EVENT_DISCONNECT", function() iconCache = {} end)

-- Widget helpers -------------------------------------------------------------

local widgetGroup = nil
local textureGroups = {}
local autoNameCounter = 0
local pendingDestroy = {}
local pendingDestroyTimer = nil

function A.DestroyWidget(widget)
    if not ValidWidget(widget) then return end
    pcall(function() widget:Show(false) end)
    pendingDestroy[#pendingDestroy + 1] = widget
    if not pendingDestroyTimer then
        pendingDestroyTimer = common.DelayedCall(1, function()
            pendingDestroyTimer = nil
            local list = pendingDestroy
            pendingDestroy = {}
            for _, item in ipairs(list) do
                if ValidWidget(item) then
                    pcall(function() item:DestroyWidget() end)
                end
            end
        end)
    end
end

A.OnUnload("DragLibrary", function()
    if DnD and DnD.Clear then
        DnD.Clear()
    end
end)

A.OnUnload("PendingWidgetDestroy", function()
    if pendingDestroyTimer then
        pcall(common.CancelDelayedCall, pendingDestroyTimer)
        pendingDestroyTimer = nil
    end
    local list = pendingDestroy
    pendingDestroy = {}
    for _, item in ipairs(list) do
        if ValidWidget(item) then pcall(function() item:DestroyWidget() end) end
    end
end)

local UI = {}
A.UI = UI

UI.scopes = {}
UI.scrollRefs = {}
UI.scrollInfo = {}
UI.savedScroll = {}
UI.clickHandlers = {}
UI.rightHandlers = {}
UI.doubleHandlers = {}
UI.textHandlers = {}
UI.enterHandlers = {}
UI.suppressText = {}
UI.windowVisible = false
UI.initialized = false

local mainWindow = nil
local mainModal = nil
local launcherButton = nil
local windowTitle = nil
local languageButton = nil
local modalHeader = nil
local modalDragHeader = nil

local function EnsureGroup()
    if not widgetGroup then
        widgetGroup = common.GetAddonRelatedWidgetGroup("Alerts", true)
    end
    return widgetGroup
end

function UI.GetTextureGroup(name)
    if not textureGroups[name] then
        textureGroups[name] = common.GetAddonRelatedTextureGroup(name, true)
    end
    return textureGroups[name]
end

local function ScopeData(scope)
    local data = UI.scopes[scope]
    if not data then
        data = { widgets = {}, callbacks = {} }
        UI.scopes[scope] = data
    end
    return data
end

function UI.OnScopeClear(scope, key, fn)
    local data = ScopeData(scope)
    if fn == nil then
        data.callbacks[key] = nil
    else
        data.callbacks[key] = fn
    end
end

local function SaveScopeScrolls(scope)
    local refs = UI.scrollRefs[scope]
    if not refs then return end
    UI.savedScroll[scope] = UI.savedScroll[scope] or {}
    for key, scroll in pairs(refs) do
        if ValidWidget(scroll) then
            local ok, offset = pcall(function() return scroll:GetContainerOffset() end)
            if ok and type(offset) == "number" then
                UI.savedScroll[scope][key] = offset
            end
        end
    end
end

function UI.ClearScope(scope)
    local data = ScopeData(scope)
    SaveScopeScrolls(scope)
    UI.scrollRefs[scope] = {}
    local callbacks = {}
    for _, fn in pairs(data.callbacks) do
        callbacks[#callbacks + 1] = fn
    end
    for _, fn in ipairs(callbacks) do
        local ok, err = pcall(fn)
        if not ok then A.Error("scope " .. tostring(scope), err) end
    end
    local widgets = data.widgets
    data.widgets = {}
    for _, widget in pairs(widgets) do
        local ok, id = pcall(function() return widget:GetId() end)
        if ok and id then
            UI.scrollInfo[id] = nil
        end
        A.DestroyWidget(widget)
    end
end

function UI.ClearKey(scope, key)
    local data = ScopeData(scope)
    local fn = data.callbacks[key]
    data.callbacks[key] = nil
    if fn then
        local ok, err = pcall(fn)
        if not ok then A.Error("scope key " .. tostring(key), err) end
    end
end

function UI.New(template, parent, name, x, y, w, h, scope)
    local group = EnsureGroup()
    local desc = group and group:GetWidget(template)
    if not desc then
        A.Error("widget template missing: " .. tostring(template))
        return nil
    end
    parent = parent or mainForm
    local widget = mainForm:CreateChildByDesc(desc)
    if not widget then
        A.Error("cannot create widget: " .. tostring(template))
        return nil
    end
    if parent and not parent:IsEqual(mainForm) then
        parent:AddChild(widget)
    end
    autoNameCounter = autoNameCounter + 1
    widget:SetName(name or ("AlertsWidget" .. autoNameCounter))
    widget:SetPlacementPlain({
        alignX = WIDGET_ALIGN_LOW,
        alignY = WIDGET_ALIGN_LOW,
        posX = x or 0,
        posY = y or 0,
        sizeX = w or 300,
        sizeY = h or 32,
    })
    widget:Show(true)
    if scope then
        local data = ScopeData(scope)
        local ok, id = pcall(function() return widget:GetId() end)
        if ok and id then
            data.widgets[id] = widget
        end
    end
    return widget
end

function UI.Bind(widget, fn)
    if not widget then return widget end
    UI.clickHandlers[widget:GetId()] = fn
    return widget
end

function UI.BindRight(widget, fn)
    if not widget then return widget end
    UI.rightHandlers[widget:GetId()] = fn
    return widget
end

function UI.BindDouble(widget, fn)
    if not widget then return widget end
    UI.doubleHandlers[widget:GetId()] = fn
    return widget
end

function UI.BindText(widget, fn)
    if not widget then return widget end
    UI.textHandlers[widget:GetId()] = fn
    return widget
end

function UI.BindEnter(widget, fn)
    if not widget then return widget end
    UI.enterHandlers[widget:GetId()] = fn
    return widget
end

function UI.Text(widget, value)
    if not widget or not ValidWidget(widget) then return end
    widget:SetVal("value", A.Wide(value or ""))
end

function UI.Label(parent, text, x, y, w, h, scope, template)
    local widget = UI.New(template or "Text", parent, nil, x, y, w or 300, h or 32, scope)
    if widget then UI.Text(widget, text) end
    return widget
end

function UI.Button(parent, text, x, y, w, onClick, scope, template, h)
    local widget = UI.New(template or "Button", parent, nil, x, y, w or 300, h or 30, scope)
    if widget then
        UI.Text(widget, text)
        UI.Bind(widget, onClick)
    end
    return widget
end

function UI.Checkbox(parent, label, checked, x, y, w, onChange, scope)
    local box = UI.New("Checkbox", parent, nil, x, y + 5, 20, 20, scope)
    if box then
        box:SetVariant(checked and 1 or 0)
        UI.Bind(box, onChange)
    end
    UI.Button(parent, label, x + 30, y, (w or 200) - 30, onChange, scope, "RowButton")
    return box
end

function UI.SetInputText(input, text)
    if not input or not ValidWidget(input) then return end
    local id = input:GetId()
    UI.suppressText[id] = true
    input:SetText(A.Wide(text or ""))
    UI.suppressText[id] = nil
end

function UI.Input(parent, text, x, y, w, scope, onChanged, onEnter)
    local input = UI.New("Input", parent, nil, x, y, w or 200, 30, scope)
    if input then
        UI.SetInputText(input, text)
        if onChanged then UI.BindText(input, onChanged) end
        if onEnter then UI.BindEnter(input, onEnter) end
    end
    return input
end

function UI.Read(widget)
    if not widget or not ValidWidget(widget) then return "" end
    local ok, res = pcall(function() return widget:GetText() end)
    if not ok then return "" end
    return A.Trim(res)
end

function UI.IntegerInput(parent, value, x, y, w, minValue, maxValue, scope, onChange)
    local input = UI.Input(parent, tostring(value or 0), x, y, w or 72, scope)
    if input and onChange then
        UI.BindText(input, function()
            local text = UI.Read(input)
            local number = tonumber(text)
            if number == nil or number ~= number or number == math.huge or number == -math.huge then return end
            number = math.floor(number)
            if minValue and number < minValue then number = minValue end
            if maxValue and number > maxValue then number = maxValue end
            onChange(number)
        end)
    end
    return input
end

function UI.Row(scroll, height, scope)
    local width = scroll:GetPlacementPlain().sizeX - 48
    local panel = UI.New("Panel", scroll, nil, 0, 0, width, height or 34, scope)
    if panel then scroll:PushBack(panel) end
    return panel, width
end

function UI.Section(scroll, text, scope)
    local row, width = UI.Row(scroll, 42, scope)
    if row then
        UI.Label(row, text, 4, 6, width - 8, 34, scope, "Section")
    end
    return row, width
end

function UI.Hint(scroll, text, scope)
    local row, width = UI.Row(scroll, 48, scope)
    if row then
        UI.Label(row, text, 4, 0, width - 8, 46, scope)
    end
    return row, width
end

function UI.Divider(parent, x, y, w, h, scope, name)
    return UI.New("Divider", parent, name, x, y, w, h, scope)
end

function UI.Scroll(parent, name, x, y, w, h, scope, key)
    local scroll = UI.New("Scroll", parent, name, x, y, w, h, scope)
    if scroll then
        if not UI.scrollRefs[scope] then UI.scrollRefs[scope] = {} end
        if key then UI.scrollRefs[scope][key] = scroll end
        UI.scrollInfo[scroll:GetId()] = { scope = scope, key = key }
    end
    return scroll
end

function UI.FinishScroll(scroll)
    if not scroll or not ValidWidget(scroll) then return end
    local info = UI.scrollInfo[scroll:GetId()]
    pcall(function() scroll:ForceReposition() end)
    local offset = 0
    if info and info.key then
        local saved = UI.savedScroll[info.scope]
        offset = (saved and saved[info.key]) or 0
    end
    pcall(function() scroll:SetContainerOffset(offset) end)
end

function UI.ResetSavedScroll(scope)
    UI.savedScroll[scope] = {}
end

function UI.SetEnabledTree(widget, enabled)
    if not widget or not ValidWidget(widget) then return end
    pcall(function() widget:Enable(enabled and true or false) end)
    pcall(function() widget:SetFade(enabled and 1 or 0.4) end)
    local ok, children = pcall(function() return widget:GetNamedChildren() end)
    if ok and children then
        for _, child in ipairs(children) do
            UI.SetEnabledTree(child, enabled)
        end
    end
end

function UI.SetTextLayout(textWidget, multiline, wrap)
    if not textWidget or not ValidWidget(textWidget) then return end
    if textWidget.SetTextStyle then
        textWidget:SetTextStyle({ multiline = multiline, wrapText = wrap })
    else
        if multiline ~= nil then pcall(function() textWidget:SetMultiline(multiline) end) end
        if wrap ~= nil then pcall(function() textWidget:SetWrapText(wrap) end) end
    end
end

function UI.PlacementFade(key, active, widget)
    -- Visual dimming of the background is optional; positioning mode already
    -- highlights movable alert panels with their drag handles.
end

function UI.InitReactions()
    if UI.reactionsInitialized then return end
    UI.reactionsInitialized = true

    A.OnReaction("bb_click", function(event)
        if A.unloading then return end
        local widget = event and event.widget
        if not widget or event.active == false then return end
        if not ValidWidget(widget) then return end
        if widget.IsEnabledEx then
            local ok, enabled = pcall(function() return widget:IsEnabledEx() end)
            if ok and not enabled then return end
        end
        local fn = UI.clickHandlers[widget:GetId()]
        if fn then
            local ok, err = pcall(fn, widget)
            if not ok then A.Error("UI click", err) end
        end
    end)

    A.OnReaction("bb_feature_right_click", function(event)
        if A.unloading then return end
        local widget = event and event.widget
        if not widget or not ValidWidget(widget) then return end
        local fn = UI.rightHandlers[widget:GetId()]
        if fn then
            local ok, err = pcall(fn, widget)
            if not ok then A.Error("UI right click", err) end
        end
    end)

    A.OnReaction("bb_sort_doubleclick", function(event)
        if A.unloading then return end
        local widget = event and event.widget
        if not widget or not ValidWidget(widget) then return end
        local fn = UI.doubleHandlers[widget:GetId()]
        if fn then
            local ok, err = pcall(fn, widget)
            if not ok then A.Error("UI double click", err) end
        end
    end)

    A.OnReaction("bb_text_changed", function(event)
        if A.unloading then return end
        local widget = event and event.widget
        if not widget or not ValidWidget(widget) then return end
        if UI.suppressText[widget:GetId()] then return end
        local fn = UI.textHandlers[widget:GetId()]
        if fn then
            local ok, err = pcall(fn, widget)
            if not ok then A.Error("UI text changed", err) end
        end
    end)

    A.OnReaction("bb_input_enter", function(event)
        if A.unloading then return end
        local widget = event and event.widget
        if not widget or not ValidWidget(widget) then return end
        local fn = UI.enterHandlers[widget:GetId()]
        if fn then
            local ok, err = pcall(fn, widget)
            if not ok then A.Error("UI input enter", err) end
        end
    end)

    A.OnReaction("bb_input_escape", function(event)
        if A.unloading then return end
        if A.UI.OnInputEscape then
            local ok, err = pcall(A.UI.OnInputEscape, event)
            if not ok then A.Error("UI input escape", err) end
        end
    end)
end

local function UpdateWindowLanguageWidgets()
    if windowTitle and ValidWidget(windowTitle) then
        UI.Text(windowTitle, A.T("title"))
    end
    if launcherButton and ValidWidget(launcherButton) then
        UI.Text(launcherButton, A.T("title"))
    end
    if languageButton and ValidWidget(languageButton) then
        UI.Text(languageButton, A.Language == "ru" and "RU" or "EN")
    end
end

function UI.Init()
    if UI.initialized then return end
    if not mainForm then return end
    UI.initialized = true
    UI.InitReactions()

    mainWindow = mainForm:CreateChildByDesc(EnsureGroup():GetWidget("Window"))
    mainWindow:SetName("AlertsMainWindow")
    mainWindow:SetPlacementPlain({
        alignX = WIDGET_ALIGN_CENTER,
        alignY = WIDGET_ALIGN_CENTER,
        posX = 0,
        posY = 0,
        sizeX = 1000,
        sizeY = 756,
    })
    mainWindow:SetPriority(60)
    mainWindow:Show(false)

    local header = UI.New("Header", mainWindow, "AlertsWindowHeader", 0, 0, 1000, 35, "windowChrome")
    header:SetTransparentInput(false)
    header:SetPickChildrenOnly(false)
    windowTitle = UI.Label(header, A.T("title"), 18, 2, 400, 32, "windowChrome", "Title")

    languageButton = UI.Button(header, A.Language == "ru" and "RU" or "EN", 900, 2, 48, function()
        local nextLanguage = A.Language == "ru" and "en" or "ru"
        A.Locale.SetLanguage(nextLanguage)
        if A.Settings() then
            A.Settings().language = nextLanguage
            A.Save()
        end
        UpdateWindowLanguageWidgets()
        if UI.windowVisible then
            UI.ClearScope("body")
            if UI.RenderBody then UI.RenderBody() end
        end
    end, "windowChrome", "Button", 30)
    languageButton:SetName("AlertsLanguage")

    local closeButton = UI.New("Close", header, "AlertsWindowClose", 953, 1, 46, 33, "windowChrome")
    UI.Bind(closeButton, function() UI.CloseWindow() end)

    DnD.Init(mainWindow, header, "Alerts.Window", true)

    mainModal = mainForm:CreateChildByDesc(EnsureGroup():GetWidget("Modal"))
    mainModal:SetName("AlertsModal")
    mainModal:SetPlacementPlain({
        alignX = WIDGET_ALIGN_CENTER,
        alignY = WIDGET_ALIGN_CENTER,
        posX = 0,
        posY = 0,
        sizeX = 560,
        sizeY = 480,
    })
    mainModal:SetPriority(100)
    mainModal:Show(false)

    launcherButton = UI.Button(mainForm, A.T("title"), 20, 20, 150, function()
        if DnD.JustDropped then return end
        UI.ToggleWindow()
    end, nil, "Button", 30)
    launcherButton:SetName("AlertsLauncher")
    launcherButton:SetPriority(55)
    launcherButton:SetPlacementPlain({
        alignX = WIDGET_ALIGN_LOW,
        alignY = WIDGET_ALIGN_LOW,
        posX = 20,
        posY = 20,
        sizeX = 150,
        sizeY = 30,
    })
    DnD.Init(launcherButton, launcherButton, "Alerts.Launcher", true)
end

function UI.Window()
    if mainWindow and ValidWidget(mainWindow) then return mainWindow end
    return nil
end

function UI.Modal()
    if mainModal and ValidWidget(mainModal) then return mainModal end
    return nil
end

function UI.BodyHeight()
    return 700
end

function UI.BodyWidth()
    return 976
end

function UI.OpenWindow()
    UI.Init()
    if not mainWindow then return end
    mainWindow:Enable(true)
    mainWindow:Show(true)
    UI.windowVisible = true
    UI.ClearScope("body")
    if UI.RenderBody then UI.RenderBody() end
end

function UI.CloseWindow()
    if not mainWindow then return end
    UI.windowVisible = false
    UI.CloseModal()
    A.Display.ClosePreview()
    A.Display.SetPositioning(false)
    UI.ClearScope("alertContext")
    UI.ClearScope("body")
    mainWindow:Show(false)
end

function UI.ToggleWindow()
    if UI.windowVisible then
        UI.CloseWindow()
    else
        UI.OpenWindow()
    end
end

function UI.OpenModal(title, width, height)
    UI.Init()
    if not mainModal then return nil end
    UI.ClearScope("modal")
    UI.ClearKey("modal", "AlertPanelManager")
    if modalDragHeader then
        pcall(DnD.Remove, modalDragHeader)
        modalDragHeader = nil
    end
    UI.ResetSavedScroll("modal")
    mainModal:SetPlacementPlain({
        alignX = WIDGET_ALIGN_CENTER,
        alignY = WIDGET_ALIGN_CENTER,
        posX = 0,
        posY = 0,
        sizeX = width,
        sizeY = height,
    })
    mainModal:SetPriority(100)
    mainModal:Show(true)
    mainModal:Enable(true)
    if mainWindow and ValidWidget(mainWindow) then
        mainWindow:Enable(false)
    end
    modalHeader = UI.New("Header", mainModal, "AlertsModalHeader", 0, 0, width, 35, "modal")
    modalHeader:SetTransparentInput(false)
    modalHeader:SetPickChildrenOnly(false)
    UI.Label(modalHeader, title or "", 18, 2, width - 80, 32, "modal", "Title")
    local close = UI.New("Close", modalHeader, "AlertsModalClose", width - 47, 1, 46, 33, "modal")
    UI.Bind(close, function() UI.CloseModal() end)
    DnD.Init(mainModal, modalHeader, "Alerts.Modal", true)
    modalDragHeader = modalHeader
    return mainModal
end

function UI.CloseModal()
    if not mainModal or not ValidWidget(mainModal) then return end
    if modalDragHeader then
        pcall(DnD.Remove, modalDragHeader)
        modalDragHeader = nil
    end
    UI.ClearScope("modal")
    mainModal:Show(false)
    if mainWindow and ValidWidget(mainWindow) then
        mainWindow:Enable(true)
    end
end

function UI.DarkModal(title, width, height)
    if A.Display and A.Display.ClosePreview then
        A.Display.ClosePreview()
    end
    local modal = UI.OpenModal(title, width, height)
    if not modal then return nil end
    local backdrop = UI.New("DarkPanel", modal, "AlertsModalBackdrop", 0, 35, width, height - 35, "modal")
    if backdrop then
        pcall(function() backdrop:SetTransparentInput(false) end)
    end
    return modal
end

function UI.IsModalOpen()
    return mainModal ~= nil and ValidWidget(mainModal) and mainModal:IsVisible() == true
end

A.OnUnload("AlertsUI", function()
    if mainModal and ValidWidget(mainModal) then
        if modalDragHeader then pcall(DnD.Remove, modalDragHeader) end
        UI.ClearScope("modal")
        pcall(function() mainModal:DestroyWidget() end)
        mainModal = nil
    end
    if mainWindow and ValidWidget(mainWindow) then
        UI.ClearScope("body")
        UI.ClearScope("alertContext")
        UI.ClearScope("windowChrome")
        pcall(function() mainWindow:DestroyWidget() end)
        mainWindow = nil
    end
    if launcherButton and ValidWidget(launcherButton) then
        pcall(DnD.Remove, launcherButton)
        pcall(function() launcherButton:DestroyWidget() end)
        launcherButton = nil
    end
end)
