-- BossMarkers: persistent elements, drafts and legacy migration.

local Core = BMCommon
local Common = BMCommon
local Storage = {}

local DATA_SECTION = "BossMarkers_Data"
local LEGACY_SECTION = "BossMarkers"
local DATA_VERSION = 2

local MARKER_IDS = Common.MARKER_IDS
local MARKER_SET = Common.MARKER_SET

local data = nil
local pendingLegacy = {}

Storage.MARKER_IDS = MARKER_IDS

local function Log(message)
    pcall(common.LogInfo, "BossMarkers", "storage: " .. tostring(message))
end

local function LogError(message)
    pcall(common.LogError, "BossMarkers", "storage: " .. tostring(message))
end

local function IsFiniteNumber(value)
    return type(value) == "number" and value == value
        and value ~= math.huge and value ~= -math.huge
end

local function NormalizeMarker(marker, withEnabled)
    if type(marker) ~= "table" then return nil end
    if not IsFiniteNumber(marker.posX)
        or not IsFiniteNumber(marker.posY)
        or not IsFiniteNumber(marker.posZ) then
        return nil
    end
    local result = {
        posX = marker.posX,
        posY = marker.posY,
        posZ = marker.posZ,
    }
    if withEnabled then
        result.enabled = marker.enabled ~= false
    end
    return result
end

local function NewData()
    return {
        version = DATA_VERSION,
        nextId = 0,
        nextSeq = 0,
        activeId = nil,
        elements = {},
        drafts = {},
    }
end

local function NormalizeMarkers(raw, withEnabled)
    local result = {}
    if type(raw) ~= "table" then return result end
    for _, id in ipairs(MARKER_IDS) do
        local marker = NormalizeMarker(raw[id], withEnabled)
        if marker then
            result[id] = marker
        end
    end
    return result
end

local function NormalizeData(raw)
    local result = NewData()
    result.nextId = math.max(0, math.floor(tonumber(raw.nextId) or 0))
    result.nextSeq = math.max(0, math.floor(tonumber(raw.nextSeq) or 0))

    if type(raw.elements) == "table" then
        for key, source in pairs(raw.elements) do
            if type(source) == "table" then
                local id = tostring(source.id or key)
                local name = Core.Trim(source.name or "")
                local zoneKey = Core.Trim(source.zoneKey or "")
                if id ~= "" and name ~= "" and zoneKey ~= ""
                    and result.elements[id] == nil then
                    local seq = math.floor(tonumber(source.seq) or 0)
                    if seq <= 0 then
                        result.nextSeq = result.nextSeq + 1
                        seq = result.nextSeq
                    elseif seq > result.nextSeq then
                        result.nextSeq = seq
                    end
                    local zoneName = Core.Trim(source.zoneName or "")
                    if zoneName == "" then zoneName = zoneKey end
                    result.elements[id] = {
                        id = id,
                        name = name,
                        zoneKey = zoneKey,
                        zoneName = zoneName,
                        markers = NormalizeMarkers(source.markers, true),
                        seq = seq,
                    }
                    local numericId = tonumber(id:match("^e(%d+)$") or "")
                    if numericId and numericId > result.nextId then
                        result.nextId = numericId
                    end
                end
            end
        end
    end

    if result.elements[tostring(raw.activeId or "")] then
        result.activeId = tostring(raw.activeId)
    end

    if type(raw.drafts) == "table" then
        for zoneKey, markers in pairs(raw.drafts) do
            if type(zoneKey) == "string" and zoneKey ~= "" and type(markers) == "table" then
                local normalized = NormalizeMarkers(markers, false)
                if next(normalized) ~= nil then
                    result.drafts[zoneKey] = normalized
                end
            end
        end
    end

    return result
end

local function FindByNameIn(elements, name)
    for _, element in pairs(elements) do
        if element.name == name then
            return element
        end
    end
    return nil
end

local function UniqueNameIn(elements, baseName)
    local base = Core.Trim(baseName or "")
    if base == "" then base = "BossMarkers" end
    local candidate = base
    local index = 2
    while FindByNameIn(elements, candidate) ~= nil do
        candidate = base .. " (" .. tostring(index) .. ")"
        index = index + 1
    end
    return candidate
end

local function ResolveZoneDisplay(zoneKey, zoneDisplay)
    local display = Core.Trim(zoneDisplay or "")
    if display == "" then
        display = BMZone.GetDisplayNameForKey(zoneKey)
    end
    return display
end

local function BuildElementMarkers(markers)
    local result = {}
    if type(markers) ~= "table" then return result end
    for _, id in ipairs(MARKER_IDS) do
        local marker = NormalizeMarker(markers[id], false)
        if marker then
            result[id] = {
                posX = marker.posX,
                posY = marker.posY,
                posZ = marker.posZ,
                enabled = true,
            }
        end
    end
    return result
end

local function AllocateElement(zoneKey, zoneDisplay, elementName, elementMarkers)
    data.nextId = (tonumber(data.nextId) or 0) + 1
    data.nextSeq = (tonumber(data.nextSeq) or 0) + 1
    local id = "e" .. tostring(data.nextId)
    local element = {
        id = id,
        name = elementName,
        zoneKey = zoneKey,
        zoneName = ResolveZoneDisplay(zoneKey, zoneDisplay),
        markers = elementMarkers,
        seq = data.nextSeq,
    }
    data.elements[id] = element
    return element
end

local function BuildFromLegacy()
    local result = NewData()
    local pending = {}
    local legacy = nil
    pcall(function()
        legacy = userMods.GetGlobalConfigSection(LEGACY_SECTION)
    end)
    if type(legacy) ~= "table" or type(legacy.zones) ~= "table" then
        return result, pending
    end

    local zones = {}
    for zoneKey in pairs(legacy.zones) do
        if type(zoneKey) == "string" and zoneKey ~= "" then
            zones[#zones + 1] = zoneKey
        end
    end
    table.sort(zones)

    for _, zoneKey in ipairs(zones) do
        local markers = NormalizeMarkers(legacy.zones[zoneKey], false)
        if next(markers) ~= nil then
            result.nextId = result.nextId + 1
            result.nextSeq = result.nextSeq + 1
            local id = "e" .. tostring(result.nextId)
            local zoneName = BMZone.GetDisplayNameForKey(zoneKey)
            local name = UniqueNameIn(result.elements, zoneName)
            local elementMarkers = {}
            for markerId, marker in pairs(markers) do
                elementMarkers[markerId] = {
                    posX = marker.posX,
                    posY = marker.posY,
                    posZ = marker.posZ,
                    enabled = true,
                }
            end
            result.elements[id] = {
                id = id,
                name = name,
                zoneKey = zoneKey,
                zoneName = zoneName,
                markers = elementMarkers,
                seq = result.nextSeq,
            }
            pending[zoneKey] = id
        end
    end

    return result, pending
end

function Storage.Save()
    if type(data) ~= "table" then return false end
    local ok, err = pcall(userMods.SetGlobalConfigSection, DATA_SECTION, data)
    if not ok then
        LogError("save failed: " .. tostring(err))
    end
    return ok
end

function Storage.Load()
    local raw = nil
    local ok = pcall(function()
        raw = userMods.GetGlobalConfigSection(DATA_SECTION)
    end)
    if ok and type(raw) == "table" and tonumber(raw.version) == DATA_VERSION then
        data = NormalizeData(raw)
        pendingLegacy = {}
        if data.activeId ~= nil then
            local active = data.elements[data.activeId]
            if active and data.drafts[active.zoneKey] == nil then
                local draft = {}
                for _, id in ipairs(MARKER_IDS) do
                    local marker = active.markers[id]
                    if type(marker) == "table" and marker.enabled ~= false then
                        local normalized = NormalizeMarker(marker, false)
                        if normalized then draft[id] = normalized end
                    end
                end
                if next(draft) ~= nil then
                    data.drafts[active.zoneKey] = draft
                end
            end
            data.activeId = nil
            Storage.Save()
        end
        Log("loaded v" .. tostring(DATA_VERSION)
            .. " elements=" .. tostring(next(data.elements) ~= nil))
        return
    end

    data, pendingLegacy = BuildFromLegacy()
    Storage.Save()
    local count = 0
    for _ in pairs(pendingLegacy) do count = count + 1 end
    Log("migrated legacy zones=" .. tostring(count))
end

function Storage.ActivateLegacyForZone(zoneKey)
    if type(zoneKey) ~= "string" or zoneKey == "" then return nil end
    local elementId = pendingLegacy[zoneKey]
    if not elementId then return nil end
    pendingLegacy[zoneKey] = nil
    if data.elements[elementId] then
        Storage.CopyElementToDraft(elementId)
        return elementId
    end
    return nil
end

function Storage.GetActiveId()
    return data and data.activeId or nil
end

function Storage.GetElement(id)
    if not data or id == nil then return nil end
    return data.elements[tostring(id)]
end

function Storage.GetActiveElement()
    if not data or data.activeId == nil then return nil end
    return data.elements[data.activeId]
end

function Storage.ListElements()
    local list = {}
    if not data then return list end
    for _, element in pairs(data.elements) do
        list[#list + 1] = element
    end
    table.sort(list, function(left, right)
        local ls = tonumber(left.seq) or 0
        local rs = tonumber(right.seq) or 0
        if ls ~= rs then return ls < rs end
        return left.id < right.id
    end)
    return list
end

function Storage.FindElementByName(name)
    local normalized = Core.Trim(name or "")
    if normalized == "" or not data then return nil end
    return FindByNameIn(data.elements, normalized)
end

function Storage.UniqueName(baseName)
    return UniqueNameIn(data and data.elements or {}, baseName)
end

function Storage.ValidateName(name)
    local normalized = Core.Trim(name or "")
    if normalized == "" then
        return nil, "EMPTY_NAME"
    end
    if #normalized > 120 then
        return nil, "NAME_TOO_LONG"
    end
    return normalized
end

-- Working set ---------------------------------------------------------------

function Storage.GetWorking(zoneKey, createDraft)
    if not data or type(zoneKey) ~= "string" or zoneKey == "" then
        return nil, nil, false
    end
    local draft = data.drafts[zoneKey]
    if type(draft) ~= "table" then
        if createDraft then
            draft = {}
            data.drafts[zoneKey] = draft
        else
            draft = nil
        end
    end
    return nil, draft, false
end

function Storage.SetDraftMarkers(zoneKey, markers)
    if not data or type(zoneKey) ~= "string" or zoneKey == "" then return false end
    local normalized = NormalizeMarkers(markers, false)
    if next(normalized) ~= nil then
        data.drafts[zoneKey] = normalized
    else
        data.drafts[zoneKey] = nil
    end
    data.activeId = nil
    Storage.Save()
    return true
end

function Storage.CopyElementToDraft(elementId)
    if not data then return false end
    local element = Storage.GetElement(elementId)
    if not element then return false end
    local draft = {}
    for _, id in ipairs(MARKER_IDS) do
        local marker = element.markers[id]
        if type(marker) == "table" and marker.enabled ~= false then
            local normalized = NormalizeMarker(marker, false)
            if normalized then draft[id] = normalized end
        end
    end
    if next(draft) ~= nil then
        data.drafts[element.zoneKey] = draft
    else
        data.drafts[element.zoneKey] = nil
    end
    data.activeId = nil
    Storage.Save()
    return true
end

function Storage.GetCurrentEntries(zoneKey)
    local entries = {}
    local active, markers = Storage.GetWorking(zoneKey, false)
    if not markers then return entries end
    for _, id in ipairs(MARKER_IDS) do
        local marker = markers[id]
        if type(marker) == "table" and not (active and marker.enabled == false) then
            entries[#entries + 1] = { id = id, marker = marker }
        end
    end
    return entries
end

function Storage.GetDisplayMarkers(zoneKey)
    local result = {}
    local active, markers = Storage.GetWorking(zoneKey, false)
    if not markers then return result end
    for _, id in ipairs(MARKER_IDS) do
        local marker = markers[id]
        if type(marker) == "table" and not (active and marker.enabled == false) then
            result[id] = {
                posX = marker.posX,
                posY = marker.posY,
                posZ = marker.posZ,
            }
        end
    end
    return result
end

function Storage.SetWorkingMarker(zoneKey, markerId, marker)
    if not data or not MARKER_SET[markerId] then return nil end
    local normalized = NormalizeMarker(marker, false)
    if not normalized then return nil end
    local _, markers = Storage.GetWorking(zoneKey, true)
    if not markers then return nil end
    markers[markerId] = normalized
    Storage.Save()
    return true
end

function Storage.RemoveWorkingMarker(zoneKey, markerId)
    if not data or not MARKER_SET[markerId] then return false end
    local _, markers = Storage.GetWorking(zoneKey, false)
    if not markers or type(markers[markerId]) ~= "table" then
        return false
    end
    markers[markerId] = nil
    if next(markers) == nil then
        data.drafts[zoneKey] = nil
    end
    Storage.Save()
    return true
end

function Storage.ClearWorking(zoneKey)
    if not data or type(zoneKey) ~= "string" or zoneKey == "" then
        return false
    end
    local _, markers = Storage.GetWorking(zoneKey, false)
    if not markers then return false end
    data.drafts[zoneKey] = nil
    Storage.Save()
    return true
end

-- Elements ------------------------------------------------------------------

function Storage.SaveAsElement(name, zoneKey, zoneDisplay)
    if not data then return nil, "NOT_LOADED" end
    if type(zoneKey) ~= "string" or zoneKey == "" then
        return nil, "NO_ZONE"
    end
    local normalizedName, nameError = Storage.ValidateName(name)
    if not normalizedName then
        return nil, nameError
    end
    if Storage.FindElementByName(normalizedName) ~= nil then
        return nil, "DUPLICATE_NAME"
    end

    local entries = Storage.GetCurrentEntries(zoneKey)
    if #entries == 0 then
        return nil, "NO_MARKERS"
    end

    local markers = {}
    for _, entry in ipairs(entries) do
        markers[entry.id] = entry.marker
    end
    local elementMarkers = BuildElementMarkers(markers)
    if next(elementMarkers) == nil then
        return nil, "NO_MARKERS"
    end

    local element = AllocateElement(zoneKey, zoneDisplay, normalizedName, elementMarkers)
    data.activeId = nil
    Storage.Save()
    return element
end

local function CreateElementRecord(zoneKey, zoneDisplay, markers, name, duplicateError)
    if not data then return nil, "NOT_LOADED" end
    if type(zoneKey) ~= "string" or zoneKey == "" then return nil, "NO_ZONE" end
    local normalizedName, nameError = Storage.ValidateName(name)
    if not normalizedName then return nil, nameError end
    if duplicateError and Storage.FindElementByName(normalizedName) ~= nil then
        return nil, "DUPLICATE_NAME"
    end
    local normalizedMarkers = NormalizeMarkers(markers, false)
    if next(normalizedMarkers) == nil then return nil, "NO_MARKERS" end

    local elementMarkers = BuildElementMarkers(normalizedMarkers)
    local element = AllocateElement(zoneKey, zoneDisplay, normalizedName, elementMarkers)
    Storage.Save()
    return element
end

function Storage.SaveReceivedElement(zoneKey, zoneDisplay, markers, name)
    return CreateElementRecord(zoneKey, zoneDisplay, markers, name, true)
end

function Storage.OverwriteElement(id, zoneKey, zoneDisplay, markers)
    local element = Storage.GetElement(id)
    if not element then return nil, "NOT_FOUND" end
    if type(zoneKey) ~= "string" or zoneKey == "" then return nil, "NO_ZONE" end
    local normalizedMarkers = NormalizeMarkers(markers, false)
    if next(normalizedMarkers) == nil then return nil, "NO_MARKERS" end

    local elementMarkers = BuildElementMarkers(normalizedMarkers)
    local display = ResolveZoneDisplay(zoneKey, zoneDisplay)
    element.zoneKey = zoneKey
    element.zoneName = display
    element.markers = elementMarkers
    Storage.Save()
    return element
end

function Storage.SetActiveElement(id)
    if not data then return false end
    if id == nil then
        if data.activeId == nil then return true end
        data.activeId = nil
        Storage.Save()
        return true
    end
    local element = Storage.GetElement(id)
    if not element then return false end
    return Storage.CopyElementToDraft(element.id)
end

function Storage.DeleteElement(id)
    if not data or id == nil then return false end
    id = tostring(id)
    if not data.elements[id] then return false end
    data.elements[id] = nil
    if data.activeId == id then
        data.activeId = nil
    end
    Storage.Save()
    return true
end

function Storage.RenameElement(id, newName)
    local element = Storage.GetElement(id)
    if not element then return nil, "NOT_FOUND" end
    local normalized, nameError = Storage.ValidateName(newName)
    if not normalized then return nil, nameError end
    local existing = Storage.FindElementByName(normalized)
    if existing and existing.id ~= element.id then
        return nil, "DUPLICATE_NAME"
    end
    element.name = normalized
    Storage.Save()
    return element
end

function Storage.SetMarkerEnabled(elementId, markerId, enabled)
    local element = Storage.GetElement(elementId)
    if not element or not MARKER_SET[markerId] then return false end
    local marker = element.markers[markerId]
    if type(marker) ~= "table" then return false end
    marker.enabled = enabled == true
    Storage.Save()
    return true
end

function Storage.DeleteElementMarker(elementId, markerId)
    local element = Storage.GetElement(elementId)
    if not element or not MARKER_SET[markerId] then return false end
    if type(element.markers[markerId]) ~= "table" then return false end
    element.markers[markerId] = nil
    Storage.Save()
    return true
end

Global("BMStorage", Storage)
