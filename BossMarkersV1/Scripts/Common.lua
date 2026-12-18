-- BossMarkersV1: shared helpers, text encoding and widget utilities (standalone).

local Common = {}
local ADDON_NAME = "BossMarkersV1"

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

local utf8ToCp1251 = {}
local cp1251ToUtf8 = {}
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

function Common.Wide(value)
    if value == nil then value = "" end
    if type(value) == "number" or type(value) == "boolean" then value = tostring(value) end
    if type(value) ~= "string" then return value end
    local native = Utf8ToCp1251(value)
    local ok, res = pcall(userMods.ToWString, native)
    if ok and res ~= nil then return res end
    return value
end

function Common.FromWide(value)
    if value == nil then return "" end
    if type(value) == "string" then return Cp1251ToUtf8(value) end
    local ok, res = pcall(userMods.FromWString, value)
    if ok and type(res) == "string" then
        return Cp1251ToUtf8(res)
    end
    return tostring(value)
end

function Common.Trim(value)
    return (tostring(value or ""):match("^%s*(.-)%s*$")) or ""
end

function Common.SafeId(id)
    return (tostring(id or ""):gsub("[^%w_]", "_"))
end

local MARKER_IDS = {
    "1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", "12",
    "r", "b", "g", "p", "y", "o",
}
local MARKER_SET = {}
for _, id in ipairs(MARKER_IDS) do
    MARKER_SET[id] = true
end
local COLOR_SET = { r = true, b = true, g = true, p = true, y = true, o = true }

Common.MARKER_IDS = MARKER_IDS
Common.MARKER_SET = MARKER_SET
Common.COLOR_SET = COLOR_SET

local function Try(fn)
    if type(fn) ~= "function" then return nil end
    local ok, result = pcall(fn)
    if ok then return result end
    return nil
end
Common.Try = Try

function Common.IsValid(widget)
    return widget ~= nil and Try(function()
        return widget:IsValid()
    end) == true
end

function Common.LogInfo(message)
    pcall(common.LogInfo, ADDON_NAME, tostring(message))
end

function Common.LogError(message)
    pcall(common.LogError, ADDON_NAME, tostring(message))
end

function Common.Notify(message, level)
    local text = "[" .. ADDON_NAME .. "] " .. tostring(message or "")
    pcall(function()
        userMods.SendSelfChatMessage(Common.Wide(text), level or "notice")
    end)
end

function Common.SetRect(widget, x, y, w, h)
    if not Common.IsValid(widget) then return end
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

function Common.SetWidgetText(widget, text)
    if not Common.IsValid(widget) then return end
    pcall(function()
        widget:SetVal("value", Common.Wide(text or ""))
    end)
end

function Common.ShowWidget(widget, visible)
    if not Common.IsValid(widget) then return end
    pcall(function()
        widget:Show(visible == true)
    end)
end

function Common.GetScreenSize()
    local params = Try(function()
        return common.GetPosConverterParams()
    end)
    if type(params) == "table" then
        return tonumber(params.fullVirtualSizeX) or 1600,
            tonumber(params.fullVirtualSizeY) or 900
    end
    return 1600, 900
end

-- Shared button reaction bus -------------------------------------------------

local buttons = {}
local rightButtons = {}
local buttonHandlerRegistered = false

local function OnButtonClick(params)
    if type(params) ~= "table" or params.active == false then return end
    local widget = params.widget
    if not Common.IsValid(widget) then return end
    local id = Try(function() return widget:GetId() end)
    local callback = id and buttons[id]
    if callback then
        pcall(callback)
    end
end

local function OnButtonRightClick(params)
    if type(params) ~= "table" or params.active == false then return end
    local widget = params.widget
    if not Common.IsValid(widget) then return end
    local id = Try(function() return widget:GetId() end)
    local callback = id and rightButtons[id]
    if callback then
        pcall(callback, params)
    end
end

function Common.RegisterButton(widget, callback)
    if not widget then return end
    local id = Try(function() return widget:GetId() end)
    if id then
        buttons[id] = callback
    end
end

function Common.RegisterRightClick(widget, callback)
    if not widget then return end
    local id = Try(function() return widget:GetId() end)
    if id then
        rightButtons[id] = callback
    end
end

function Common.ClearButtons()
    buttons = {}
    rightButtons = {}
end

function Common.InitButtons()
    if buttonHandlerRegistered then return end
    local ok = pcall(common.RegisterReactionHandler, OnButtonClick, "bmv1_button_click")
    if ok then
        buttonHandlerRegistered = true
        pcall(common.RegisterReactionHandler, OnButtonRightClick, "bmv1_button_right_click")
    end
end

Global("BMCommon", Common)
