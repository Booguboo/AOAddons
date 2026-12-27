-- IrkallaFarmer: shared helpers (no BooAddonsCore dependency).

Global("IrkallaFarmer", {})

local U = {}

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

function U.Wide(value)
    if value == nil then value = "" end
    if type(value) == "number" or type(value) == "boolean" then value = tostring(value) end
    if type(value) ~= "string" then return value end
    local native = Utf8ToCp1251(value)
    local ok, res = pcall(userMods.ToWString, native)
    if ok and res ~= nil then return res end
    return value
end

function U.FromWide(value)
    if value == nil then return "" end
    if type(value) == "string" then return Cp1251ToUtf8(value) end
    local ok, res = pcall(userMods.FromWString, value)
    if ok and type(res) == "string" then
        return Cp1251ToUtf8(res)
    end
    return tostring(value)
end

function U.LowerUtf8(value)
    local s = tostring(value or "")
    local out = {}
    local i = 1
    local len = #s
    while i <= len do
        local b1, b2 = s:byte(i, i + 1)
        if b1 == 0xD0 and b2 then
            if b2 >= 0x90 and b2 <= 0x9F then
                out[#out + 1] = string.char(0xD0, b2 + 0x20)
                i = i + 2
            elseif b2 >= 0xA0 and b2 <= 0xAF then
                out[#out + 1] = string.char(0xD1, b2 - 0x20)
                i = i + 2
            elseif b2 == 0x81 then
                out[#out + 1] = string.char(0xD1, 0x91)
                i = i + 2
            else
                out[#out + 1] = string.char(b1)
                i = i + 1
            end
        else
            out[#out + 1] = string.lower(s:sub(i, i))
            i = i + 1
        end
    end
    return table.concat(out)
end

function U.Trim(value)
    return (tostring(value or ""):match("^%s*(.-)%s*$")) or ""
end

function U.NormalizeUtf8(value)
    local s = tostring(value or "")
    s = s:gsub("<[^>]->", " ")
    s = U.LowerUtf8(s)
    s = s:gsub("%s+", " ")
    return U.Trim(s)
end

function U.NormalizeText(value)
    return U.NormalizeUtf8(U.FromWide(value))
end

function U.FormatNumber(value)
    local n = math.floor(tonumber(value) or 0)
    local s = tostring(n)
    local sign = ""
    if s:sub(1, 1) == "-" then
        sign = "-"
        s = s:sub(2)
    end
    while true do
        local replaced
        s, replaced = s:gsub("^(%d+)(%d%d%d)", "%1 %2")
        if replaced == 0 then break end
    end
    return sign .. s
end

function U.FormatTime(ms)
    local total = math.floor(math.max(0, tonumber(ms) or 0) / 1000)
    local minutes = math.floor(total / 60)
    local seconds = total % 60
    return string.format("%02d:%02d", minutes, seconds)
end

-- Countdown rounded up, so "15:00" is shown during the whole first second.
function U.FormatCountdown(ms)
    local total = math.ceil(math.max(0, tonumber(ms) or 0) / 1000)
    local minutes = math.floor(total / 60)
    local seconds = total % 60
    return string.format("%02d:%02d", minutes, seconds)
end

function U.FormatDateTime(ms)
    local value = tonumber(ms) or 0
    if value <= 0 then return "--.-- --:--" end
    local ok, dt = pcall(common.GetDateTimeFromMs, value)
    if ok and type(dt) == "table" then
        local d = tonumber(dt.d)
        local m = tonumber(dt.m)
        local h = tonumber(dt.h)
        local min = tonumber(dt.min)
        if d and m and h and min then
            return string.format("%02d.%02d %02d:%02d", d, m, h, min)
        end
    end
    return "--.-- --:--"
end

local function Try(fn)
    if type(fn) ~= "function" then return nil end
    local ok, result = pcall(fn)
    if ok then return result end
    return nil
end

function U.Try(fn)
    return Try(fn)
end

function U.IsValid(widget)
    if widget == nil then return false end
    return Try(function() return widget:IsValid() end) == true
end

function U.IdEquals(a, b)
    if a == nil or b == nil then return false end
    local ok, res = pcall(function() return a:IsEqual(b) end)
    if ok then return res == true end
    local ok2, res2 = pcall(function() return a == b end)
    return ok2 and res2 == true
end

function U.NowMs(params)
    if type(params) == "table" then
        local timeMs = tonumber(params.timeMs)
        if timeMs and timeMs > 0 then return timeMs end
    end
    local ok, t = pcall(common.GetAbsTimeMs)
    if ok then
        local num = tonumber(t)
        if num and num > 0 then return num end
    end
    return 0
end

function U.Log(message)
    pcall(common.LogInfo, "IrkallaFarmer", tostring(message))
end

function U.SetText(widget, text)
    if not U.IsValid(widget) then return end
    pcall(function()
        widget:SetVal("value", U.Wide(text or ""))
    end)
end

function U.Show(widget, visible)
    if not U.IsValid(widget) then return end
    pcall(function()
        widget:Show(visible == true)
    end)
end

IrkallaFarmer.Util = U
