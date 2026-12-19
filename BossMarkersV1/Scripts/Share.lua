-- BossMarkersV1: BMS2 share code encoding/decoding.

local Common = BMCommon
local Share = {}

local MARKER_IDS = BMStorage.MARKER_IDS
local MARKER_INDEX = {}
for index, id in ipairs(MARKER_IDS) do
    MARKER_INDEX[id] = index
end

local SHARE_PREFIX = "BMS2"
-- Keep share codes within the chat message length limit. Long element names
-- are truncated (by whole UTF-8 symbols) so the BMS2 code stays sendable.
local MAX_CHAT_CODE_LENGTH = 240
local BASE64_ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
local BASE64_LOOKUP = {}
for index = 1, #BASE64_ALPHABET do
    BASE64_LOOKUP[string.sub(BASE64_ALPHABET, index, index)] = index - 1
end
local COORD_BITS = 19
local COORD_SCALE = 10
local COORD_OFFSET = 262144
local COORD_MAX = 524287
local MARKER_BITS = 5 + COORD_BITS * 3

local function Base64Encode(bytes)
    local out = {}
    local index = 1
    local count = #bytes
    while index <= count do
        local b1 = bytes[index] or 0
        local b2 = bytes[index + 1] or 0
        local b3 = bytes[index + 2] or 0
        local value = b1 * 65536 + b2 * 256 + b3
        local c1 = math.floor(value / 262144) % 64
        local c2 = math.floor(value / 4096) % 64
        local c3 = math.floor(value / 64) % 64
        local c4 = value % 64
        out[#out + 1] = string.sub(BASE64_ALPHABET, c1 + 1, c1 + 1)
        out[#out + 1] = string.sub(BASE64_ALPHABET, c2 + 1, c2 + 1)
        if index + 1 <= count then
            out[#out + 1] = string.sub(BASE64_ALPHABET, c3 + 1, c3 + 1)
        end
        if index + 2 <= count then
            out[#out + 1] = string.sub(BASE64_ALPHABET, c4 + 1, c4 + 1)
        end
        index = index + 3
    end
    return table.concat(out)
end

local function Base64Decode(value)
    local bytes = {}
    local index = 1
    local count = #value
    while index <= count do
        local v1 = BASE64_LOOKUP[string.sub(value, index, index)]
        local v2 = BASE64_LOOKUP[string.sub(value, index + 1, index + 1)]
        local v3 = BASE64_LOOKUP[string.sub(value, index + 2, index + 2)]
        local v4 = BASE64_LOOKUP[string.sub(value, index + 3, index + 3)]
        if not v1 or not v2 then
            return nil
        end
        local combined = v1 * 262144 + v2 * 4096 + (v3 or 0) * 64 + (v4 or 0)
        bytes[#bytes + 1] = math.floor(combined / 65536) % 256
        if v3 then
            bytes[#bytes + 1] = math.floor(combined / 256) % 256
        end
        if v4 then
            bytes[#bytes + 1] = combined % 256
        end
        index = index + 4
    end
    return bytes
end

local function EncodeString(value)
    local bytes = {}
    for index = 1, #value do
        bytes[index] = value:byte(index)
    end
    return Base64Encode(bytes)
end

local function DecodeString(value)
    local bytes = Base64Decode(value or "")
    if not bytes or #bytes == 0 then return nil end
    local chars = {}
    for index = 1, #bytes do
        chars[index] = string.char(bytes[index])
    end
    local result = table.concat(chars)
    if result == "" then return nil end
    return result
end

local function QuantizeCoord(value)
    local q = math.floor(value * COORD_SCALE + 0.5) + COORD_OFFSET
    if q < 0 then
        q = 0
    elseif q > COORD_MAX then
        q = COORD_MAX
    end
    return q
end

local function DequantizeCoord(value)
    return (value - COORD_OFFSET) / COORD_SCALE
end

local function PackMarkers(entries)
    local bytes = {}
    local bitBuffer = 0
    local bitCount = 0

    local function PutBits(value, bits)
        bitBuffer = bitBuffer + value * (2 ^ bitCount)
        bitCount = bitCount + bits
        while bitCount >= 8 do
            bytes[#bytes + 1] = bitBuffer % 256
            bitBuffer = math.floor(bitBuffer / 256)
            bitCount = bitCount - 8
        end
    end

    for _, entry in ipairs(entries) do
        local markerIndex = MARKER_INDEX[entry.id]
        local marker = entry.marker
        if markerIndex and type(marker) == "table" then
            PutBits(markerIndex - 1, 5)
            PutBits(QuantizeCoord(marker.posX), COORD_BITS)
            PutBits(QuantizeCoord(marker.posY), COORD_BITS)
            PutBits(QuantizeCoord(marker.posZ), COORD_BITS)
        end
    end
    if bitCount > 0 then
        bytes[#bytes + 1] = bitBuffer % 256
    end
    return Base64Encode(bytes)
end

local function TruncateUtf8(value, maxBytes)
    if #value <= maxBytes then return value end
    if maxBytes <= 0 then return "" end
    local cut = maxBytes
    while cut > 0 do
        local nextByte = value:byte(cut + 1)
        if not nextByte or nextByte < 0x80 or nextByte >= 0xC0 then
            break
        end
        cut = cut - 1
    end
    return value:sub(1, cut)
end

function Share.BuildCode(zoneKey, mode, entries, elementName)
    if type(zoneKey) ~= "string" or zoneKey == "" then return nil end
    if mode ~= "A" and mode ~= "M" then mode = "M" end
    if type(entries) ~= "table" or #entries == 0 then return nil end
    if type(elementName) ~= "string" then return nil end
    elementName = Common.Trim(elementName)
    if elementName == "" then return nil end

    local data = PackMarkers(entries)
    local prefix = SHARE_PREFIX .. "|"
    local suffix = "|" .. zoneKey .. "|" .. mode .. "|" .. data
    local encodedName = EncodeString(elementName)
    if not encodedName or encodedName == "" then return nil end
    local code = prefix .. encodedName .. suffix
    if #code > MAX_CHAT_CODE_LENGTH then
        local maxEncodedLength = MAX_CHAT_CODE_LENGTH - #prefix - #suffix
        if maxEncodedLength < 2 then return nil end
        local maxNameBytes = math.floor(maxEncodedLength * 3 / 4)
        local clipped = TruncateUtf8(elementName, maxNameBytes)
        while #clipped > 0 and #EncodeString(clipped) > maxEncodedLength do
            clipped = TruncateUtf8(clipped, #clipped - 1)
        end
        if clipped == "" then return nil end
        encodedName = EncodeString(clipped)
        code = prefix .. encodedName .. suffix
    end
    return code
end

function Share.UnpackMarkers(data)
    local bytes = Base64Decode(data or "")
    if not bytes or #bytes == 0 then
        return nil
    end
    local index = 1
    local bitBuffer = 0
    local bitCount = 0

    local function GetBits(bits)
        while bitCount < bits do
            local byte = bytes[index]
            if not byte then
                return nil
            end
            index = index + 1
            bitBuffer = bitBuffer + byte * (2 ^ bitCount)
            bitCount = bitCount + 8
        end
        local value = bitBuffer % (2 ^ bits)
        bitBuffer = math.floor(bitBuffer / (2 ^ bits))
        bitCount = bitCount - bits
        return value
    end

    local totalBits = #bytes * 8
    local bitsRead = 0
    local result = {}
    while totalBits - bitsRead >= MARKER_BITS do
        local idCode = GetBits(5)
        local qx = GetBits(COORD_BITS)
        local qy = GetBits(COORD_BITS)
        local qz = GetBits(COORD_BITS)
        if not idCode or not qx or not qy or not qz then
            return nil
        end
        bitsRead = bitsRead + MARKER_BITS
        local id = MARKER_IDS[idCode + 1]
        if not id then
            return nil
        end
        result[id] = {
            posX = DequantizeCoord(qx),
            posY = DequantizeCoord(qy),
            posZ = DequantizeCoord(qz),
        }
    end
    if next(result) == nil then
        return nil
    end
    return result
end

function Share.ExtractCode(text)
    if type(text) ~= "string" then return nil end
    local encodedName, zoneName, mode, data = string.match(
        text, "BMS2|([A-Za-z0-9%-_]+)|([^|%s]+)|([AM])|([A-Za-z0-9%-_]+)"
    )
    if not encodedName or not zoneName or not mode or not data then return nil end
    local elementName = DecodeString(encodedName)
    if not elementName then return nil end
    return zoneName, mode, data, elementName
end

Global("BMShare", Share)
