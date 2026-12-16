-- BossMarkers: /bm slash commands.

local Core = BooAddonsCore
local Common = BMCommon
local Locale = BMLocale
local Commands = {}

local MARKER_IDS = BMStorage.MARKER_IDS
local COLOR_SET = Common.COLOR_SET
local Try = Common.Try

local function ParseMarkerId(value)
    if type(value) ~= "string" then return nil end
    local lower = string.lower(value)
    local numberId = tonumber(lower)
    if numberId then
        if numberId ~= math.floor(numberId) or numberId < 1 or numberId > 12 then
            return nil
        end
        return tostring(math.floor(numberId))
    end
    if COLOR_SET[lower] then
        return lower
    end
    return nil
end

local function ParseShareIds(value)
    if type(value) ~= "string" then
        return nil, false
    end
    local lower = string.lower(value)
    if lower == "all" then
        return MARKER_IDS, true
    end
    local first, last = string.match(lower, "^(%d+)%-(%d+)$")
    if first then
        first = tonumber(first)
        last = tonumber(last)
        if not first or not last or first > last or first < 1 or last > 12 then
            return nil, false
        end
        local ids = {}
        for i = first, last do
            ids[#ids + 1] = tostring(i)
        end
        return ids, false
    end
    local id = ParseMarkerId(value)
    if id then
        return { id }, false
    end
    return nil, false
end

local function BuildTokens(text)
    local tokens = {}
    for token in string.gmatch(text or "", "%S+") do
        tokens[#tokens + 1] = token
    end
    return tokens
end

local function ShowHelp()
    Common.Notify(Locale.Get("helpAdd"), "notice")
    Common.Notify(Locale.Get("helpDelClear"), "notice")
    Common.Notify(Locale.Get("helpSave"), "notice")
    Common.Notify(Locale.Get("helpShare"), "notice")
end

local function DoAdd(tokens)
    local id = ParseMarkerId(tokens[1])
    if not id then
        Common.Notify(Locale.Get("addInvalidMarker"), "error")
        return
    end

    local pos = nil
    if tokens[2] or tokens[3] or tokens[4] then
        local x = tonumber(tokens[2])
        local y = tonumber(tokens[3])
        local z = tonumber(tokens[4])
        if not x or not y or not z then
            Common.Notify(Locale.Get("addInvalidCoords"), "error")
            return
        end
        pos = { posX = x, posY = y, posZ = z }
    else
        if not avatar.IsExist() then
            Common.Notify(Locale.Get("characterNotInGame"), "error")
            return
        end
        local avatarPos = avatar.GetPos()
        pos = { posX = avatarPos.posX, posY = avatarPos.posY, posZ = avatarPos.posZ }
    end

    local zoneKey = BMZone.GetCurrent()
    if not zoneKey then
        Common.Notify(Locale.Get("errorNoZone"), "error")
        return
    end

    if not BMStorage.SetWorkingMarker(zoneKey, id, pos) then
        Common.Notify(Locale.Get("markerSaveFailed"), "error")
        return
    end
    BMMarkers.Refresh()
    BMUI.RefreshElements()
    Common.Notify(string.format(
        Locale.Get("markerSet"),
        Locale.MarkerCommandLabel(id), pos.posX, pos.posY, pos.posZ
    ), "notice")
    Common.LogInfo(string.format("marker %s set at %.3f %.3f %.3f in %s", id,
        pos.posX, pos.posY, pos.posZ, zoneKey))
end

local function DoDel(tokens)
    local id = ParseMarkerId(tokens[1])
    if not id then
        Common.Notify(Locale.Get("delInvalidMarker"), "error")
        return
    end
    local zoneKey = BMZone.GetCurrent()
    if not zoneKey then
        Common.Notify(Locale.Get("errorNoZone"), "error")
        return
    end
    local label = Locale.MarkerCommandLabel(id)
    if BMStorage.RemoveWorkingMarker(zoneKey, id) then
        BMMarkers.Refresh()
        BMUI.RefreshElements()
        Common.Notify(string.format(Locale.Get("markerDeleted"), label), "notice")
    else
        Common.Notify(string.format(Locale.Get("markerNotFound"), label), "warning")
    end
end

local function DoClear()
    local zoneKey = BMZone.GetCurrent()
    if not zoneKey then
        Common.Notify(Locale.Get("errorNoZone"), "error")
        return
    end
    if BMStorage.ClearWorking(zoneKey) then
        BMMarkers.Refresh()
        BMUI.RefreshElements()
        Common.Notify(Locale.Get("allMarkersCleared"), "notice")
    else
        Common.Notify(Locale.Get("errorNoMarkers"), "warning")
    end
end

local function DoList()
    local zoneKey = BMZone.GetCurrent()
    if not zoneKey then
        Common.Notify(Locale.Get("errorNoZone"), "error")
        return
    end
    local entries = BMStorage.GetCurrentEntries(zoneKey)
    if #entries == 0 then
        Common.Notify(Locale.Get("errorNoMarkers"), "message")
        return
    end
    local active = BMStorage.GetActiveElement()
    if active and active.zoneKey == zoneKey then
        Common.Notify(string.format(Locale.Get("activeElement"), active.name), "message")
    end
    for _, entry in ipairs(entries) do
        local marker = entry.marker
        Common.Notify(string.format(
            Locale.Get("markerLine"),
            Locale.MarkerCommandLabel(entry.id),
            marker.posX, marker.posY, marker.posZ
        ), "message")
    end
end

local function DoShareCommand(tokens)
    local ids, isAll = ParseShareIds(tokens[1])
    if not ids then
        Common.Notify(Locale.Get("shareSelectionHelp"), "error")
        return
    end
    local zoneKey, zoneDisplay = BMZone.GetCurrent()
    if not zoneKey then
        Common.Notify(Locale.Get("errorNoZone"), "error")
        return
    end

    local byId = {}
    for _, entry in ipairs(BMStorage.GetCurrentEntries(zoneKey)) do
        byId[entry.id] = entry
    end
    local entries = {}
    for _, id in ipairs(ids) do
        local entry = byId[id]
        if entry then
            entries[#entries + 1] = entry
        end
    end
    if #entries == 0 then
        Common.Notify(Locale.Get("nothingToShare"), "warning")
        return
    end

    local mode = isAll and "A" or "M"
    local active = BMStorage.GetActiveElement()
    local elementName = nil
    if active and active.zoneKey == zoneKey then
        elementName = active.name
    else
        local zoneLabel = tostring(zoneDisplay or zoneKey)
        elementName = string.format(Locale.Get("markersZoneName"), zoneLabel)
    end
    local code = BMShare.BuildCode(zoneKey, mode, entries, elementName)
    if not code then
        Common.Notify(Locale.Get("shareBuildFailed"), "error")
        return
    end
    BMActions.ShowCodeAndNotify(code, Locale.Get("shareCodeShown"))
    Common.LogInfo("Share code: " .. code)
end

local function DoSave(name)
    BMActions.SaveCurrent(name)
end

local function OnSlashCommand(params)
    if type(params) ~= "table" then return end
    local raw = Try(function()
        return Core.FromWide(params.text)
    end)
    if type(raw) ~= "string" then return end

    local body = string.match(raw, "^[/\\][Bb][Mm]%s*(.*)$")
    if not body then return end

    local command, args = string.match(body, "^(%S+)%s*(.*)$")
    command = command and string.lower(command) or ""
    args = args or ""
    local tokens = BuildTokens(args)

    if command == "add" then
        DoAdd(tokens)
    elseif command == "del" or command == "remove" or command == "delete" then
        DoDel(tokens)
    elseif command == "clear" then
        DoClear()
    elseif command == "list" then
        DoList()
    elseif command == "share" then
        DoShareCommand(tokens)
    elseif command == "save" then
        DoSave(args)
    elseif command == "help" or command == "" then
        ShowHelp()
    else
        Common.Notify(Locale.Get("unknownCommand"), "error")
    end
end

Commands.Handle = OnSlashCommand

Global("BMCommands", Commands)
