-- BossMarkersV1: current zone detection and display names.

local Common = BMCommon
local Zone = {}

local function ToPlain(value)
    if value == nil then return nil end
    local plain
    if type(value) == "string" then
        plain = Common.Trim(value)
    else
        plain = Common.Trim(Common.FromWide(value))
    end
    if plain ~= "" then return plain end
    return nil
end

local function ResolveCurrentZone()
    local diagnostics = {}

    local zoneInfo = cartographer.GetCurrentZoneInfo()
    if type(zoneInfo) == "table" then
        local display = ToPlain(zoneInfo.zoneName)
        local key = ToPlain(zoneInfo.sysZoneName)
        if not key and zoneInfo.zonesMapId ~= nil then
            local mapInfo = cartographer.GetZonesMapInfo(zoneInfo.zonesMapId)
            if type(mapInfo) == "table" then
                key = ToPlain(mapInfo.sysName)
                display = display or ToPlain(mapInfo.zoneName) or ToPlain(mapInfo.name)
            end
        end
        if not key then key = display end
        if key then
            return key, display or key, diagnostics
        end
        diagnostics[#diagnostics + 1] = "zoneInfo=no sys name"
    else
        diagnostics[#diagnostics + 1] = "zoneInfo=" .. type(zoneInfo)
    end

    local currentMap = cartographer.GetCurrentMapInfo()
    if type(currentMap) == "table" then
        local key = ToPlain(currentMap.zoneSysName) or ToPlain(currentMap.mapSysName)
        local display = ToPlain(currentMap.zoneName) or ToPlain(currentMap.mapName)
        if key then
            return key, display or key, diagnostics
        end
        diagnostics[#diagnostics + 1] = "currentMap=no sys name"
    else
        diagnostics[#diagnostics + 1] = "currentMap=" .. type(currentMap)
    end

    if avatar.IsExist() then
        local avatarId = avatar.GetId()
        local zonesMapId = avatarId and unit.GetZonesMapId(avatarId)
        if zonesMapId ~= nil then
            local mapInfo = cartographer.GetZonesMapInfo(zonesMapId)
            if type(mapInfo) == "table" then
                local key = ToPlain(mapInfo.sysName)
                local display = ToPlain(mapInfo.zoneName) or ToPlain(mapInfo.name)
                if key then
                    return key, display or key, diagnostics
                end
            end
        end
        diagnostics[#diagnostics + 1] = "avatar=no zones map name"
    end

    return nil, nil, diagnostics
end

function Zone.GetCurrent()
    local key, display, diagnostics = ResolveCurrentZone()
    if not key then
        common.LogInfo("BossMarkersV1",
            "zone: could not determine current zone: " .. table.concat(diagnostics, ", "))
    end
    return key, display or key
end

function Zone.GetKey()
    local key = ResolveCurrentZone()
    return key
end

function Zone.GetDisplayNameForKey(zoneKey)
    if type(zoneKey) ~= "string" or zoneKey == "" then
        return tostring(zoneKey or "")
    end
    if not avatar.IsExist() then
        return zoneKey
    end
    local currentKey, currentDisplay = ResolveCurrentZone()
    if currentKey == zoneKey and currentDisplay then
        return currentDisplay
    end
    return zoneKey
end

Global("BMZone", Zone)
