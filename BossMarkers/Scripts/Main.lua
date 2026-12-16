-- BossMarkers: bootstrap, commands, sharing and integration with BooAddonsCore.

local Core = BooAddonsCore
local ADDON_NAME = "BossMarkers"
local TAB_ID = "bossmarkers"

local MARKER_IDS = BMStorage.MARKER_IDS

local state = {
    initialized = false,
    language = "ru",
    sharePanel = nil,
    shareCode = nil,
    shareTitle = nil,
    uiRebuildToken = nil,
}

local COLOR_LABELS = {
    ru = {
        r = "красный",
        b = "синий",
        g = "зелёный",
        p = "фиолетовый",
        y = "жёлтый",
        o = "оранжевый",
    },
    en = {
        r = "red",
        b = "blue",
        g = "green",
        p = "purple",
        y = "yellow",
        o = "orange",
    },
}
local COLOR_SET = { r = true, b = true, g = true, p = true, y = true, o = true }

local function Try(fn)
    if type(fn) ~= "function" then return nil end
    local ok, result = pcall(fn)
    if ok then return result end
    return nil
end

local function IsValid(widget)
    return widget ~= nil and Try(function()
        return widget:IsValid()
    end) == true
end

local function LogInfo(message)
    pcall(common.LogInfo, ADDON_NAME, tostring(message))
end

local function LogError(message)
    pcall(common.LogError, ADDON_NAME, tostring(message))
end

local function T(ruText, enText)
    if state.language == "ru" then return ruText end
    return enText
end

local function Notify(message, level)
    local text = "[BossMarkers] " .. tostring(message or "")
    pcall(function()
        userMods.SendSelfChatMessage(Core.Wide(text), level or "notice")
    end)
end

local function CountMarkers(markers)
    local count = 0
    if type(markers) ~= "table" then return 0 end
    for _, id in ipairs(MARKER_IDS) do
        if type(markers[id]) == "table" then
            count = count + 1
        end
    end
    return count
end

local function GetMarkerLabel(id)
    local color = COLOR_LABELS[state.language] and COLOR_LABELS[state.language][id]
        or COLOR_LABELS.ru[id]
    if color then
        return id .. " (" .. color .. ")"
    end
    return id
end

local function GetCoreLanguage()
    local cfg = Try(function()
        return userMods.GetGlobalConfigSection("BooAddonsCore_Settings")
    end)
    local language = type(cfg) == "table" and cfg.language or nil
    if language ~= "ru" and language ~= "en" then
        local locale = Try(function()
            return common.GetLocale()
        end)
        language = (locale == "ru") and "ru" or "en"
    end
    return language
end

local function SaveErrorText(errorCode)
    if errorCode == "EMPTY_NAME" then
        return T("Укажите название элемента.", "Enter an element name.")
    elseif errorCode == "NAME_TOO_LONG" then
        return T("Название элемента слишком длинное.", "The element name is too long.")
    elseif errorCode == "DUPLICATE_NAME" then
        return T("Элемент с таким названием уже существует.", "An element with this name already exists.")
    elseif errorCode == "NO_MARKERS" then
        return T("В текущей зоне нет расставленных маркеров.",
            "There are no placed markers in the current zone.")
    elseif errorCode == "NO_ZONE" then
        return T("Не удалось определить текущую зону.", "Could not determine the current zone.")
    elseif errorCode == "NOT_LOADED" then
        return T("Данные аддона ещё не загружены.", "Addon data is not loaded yet.")
    elseif errorCode == "NOT_FOUND" then
        return T("Элемент не найден.", "Element not found.")
    end
    return T("Не удалось сохранить элемент.", "Could not save the element.")
end

-- Share code panel (BossMarkers form widgets) -------------------------------

local function ResolveMainForm()
    local form = rawget(_G, "mainForm")
    if form then return form end
    local ok, result = pcall(common.GetAddonMainForm, ADDON_NAME)
    if ok then return result end
    return nil
end

local function ResolveSharePanel()
    local form = ResolveMainForm()
    if not form then return nil, nil end
    if not state.sharePanel then
        pcall(function()
            state.sharePanel = form:GetChildUnchecked("SharePanel", false)
        end)
        if state.sharePanel then
            pcall(function()
                state.shareCode = state.sharePanel:GetChildUnchecked("ShareCode", true)
            end)
            pcall(function()
                state.shareTitle = state.sharePanel:GetChildUnchecked("ShareTitle", true)
            end)
        end
    end
    return state.sharePanel, state.shareCode
end

local function UpdateShareTitle()
    local title = state.shareTitle
    if not IsValid(title) then
        ResolveSharePanel()
        title = state.shareTitle
    end
    if not IsValid(title) then return end
    pcall(function()
        title:SetVal("value", Core.Wide(T(
            "Код маркеров: Ctrl+A, затем Ctrl+C — скопировать, Esc — закрыть.",
            "Marker code: Ctrl+A, then Ctrl+C to copy, Esc to close."
        )))
    end)
end

local function ShowShareCode(code)
    local panel, edit = ResolveSharePanel()
    if not panel or not edit then return false end
    UpdateShareTitle()
    local ok = pcall(function()
        edit:SetText(Core.Wide(code))
        panel:Show(true)
        edit:SetFocus(true)
    end)
    return ok
end

local function HideSharePanel()
    local panel = ResolveSharePanel()
    if IsValid(panel) then
        pcall(function() panel:Show(false) end)
    end
end

local function OnShareEsc()
    HideSharePanel()
end

local function ShowCodeAndNotify(code, contextText)
    if ShowShareCode(code) then
        if contextText then Notify(contextText, "notice") end
    else
        Notify(T("Не удалось открыть окно с кодом. Код маркеров:",
            "Could not open the code window. Marker code:"), "warning")
        Notify(code, "message")
    end
end

-- Share from UI -------------------------------------------------------------

local function BuildEnabledEntries(element)
    local entries = {}
    if type(element) ~= "table" or type(element.markers) ~= "table" then
        return entries
    end
    for _, id in ipairs(MARKER_IDS) do
        local marker = element.markers[id]
        if type(marker) == "table" and marker.enabled ~= false then
            entries[#entries + 1] = { id = id, marker = marker }
        end
    end
    return entries
end

local function ShareElement(element)
    if type(element) ~= "table" then return end
    local entries = BuildEnabledEntries(element)
    if #entries == 0 then
        Notify(T("В элементе нет включённых маркеров для отправки.",
            "The element has no enabled markers to share."), "warning")
        return
    end
    local code = BMShare.BuildCode(element.zoneKey, "A", entries, element.name)
    if not code then
        Notify(T("Не удалось сформировать код маркеров.", "Could not build the marker code."), "error")
        return
    end
    ShowCodeAndNotify(code, T(
        "Код элемента «" .. element.name
            .. "» показан. Ctrl+A, затем Ctrl+C — скопировать, Esc — закрыть.",
        "Code for element \"" .. element.name
            .. "\" is shown. Ctrl+A, then Ctrl+C to copy, Esc to close."
    ))
    LogInfo("Share code (" .. tostring(element.name) .. "): " .. code)
end

-- UI actions ----------------------------------------------------------------

local function CreateElementFromCurrent(name)
    if not avatar.IsExist() then
        Notify(T("Сохранить маркеры можно только находясь в игре.",
            "Markers can only be saved while in game."), "error")
        return nil
    end
    local zoneKey, zoneDisplay = BMZone.GetCurrent()
    if not zoneKey then
        Notify(SaveErrorText("NO_ZONE"), "error")
        return nil
    end
    local element, errorCode = BMStorage.SaveAsElement(name, zoneKey, zoneDisplay)
    if not element then
        Notify(SaveErrorText(errorCode), "error")
        return nil
    end
    BMMarkers.Refresh()
    BMUI.RefreshElements(element.id)
    Notify(string.format(
        T("Элемент «%s» сохранён: маркеров — %d.",
            "Element \"%s\" saved: %d markers."),
        element.name, CountMarkers(element.markers)
    ), "notice")
    LogInfo("element saved from UI: " .. element.id .. " " .. element.name)
    return element
end

local function LoadElement(id, silent)
    local element = BMStorage.GetElement(id)
    if not element then return end

    -- Load always clears current markers first.
    local currentZone = BMZone.GetKey()
    local active = BMStorage.GetActiveElement()
    if currentZone and (not active or active.zoneKey ~= currentZone) then
        BMStorage.ClearWorking(currentZone)
    end
    BMMarkers.Clear()
    BMStorage.SetActiveElement(element.id)
    BMMarkers.Refresh()
    BMUI.RefreshElements(element.id)

    local loadedCount = #BuildEnabledEntries(element)
    if not silent then
        Notify(string.format(
            T("Элемент «%s» загружен: маркеров — %d.",
                "Element \"%s\" loaded: %d markers."),
            element.name, loadedCount
        ), "notice")
    end
    LogInfo("element loaded: " .. element.id .. " " .. element.name .. " markers=" .. tostring(loadedCount))
end

local function ClearCurrentMarkers()
    if BMStorage.GetActiveElement() ~= nil then
        BMStorage.SetActiveElement(nil)
        BMMarkers.Clear()
        BMMarkers.Refresh()
        BMUI.RefreshElements()
        Notify(T("Активный элемент отключён. Текущий набор — черновик.",
            "Active element disabled. Using the zone draft."), "notice")
        return
    end

    local zoneKey = BMZone.GetCurrent()
    if not zoneKey then
        Notify(T("Не удалось определить текущую зону.", "Could not determine the current zone."), "error")
        return
    end
    local hadMarkers = #BMStorage.GetCurrentEntries(zoneKey) > 0
    BMStorage.ClearWorking(zoneKey)
    BMMarkers.Clear()
    BMMarkers.Refresh()
    BMUI.RefreshElements()
    if hadMarkers then
        Notify(T("Черновик очищен.", "Draft cleared."), "notice")
    else
        Notify(T("В черновике текущей зоны нет маркеров.",
            "There are no markers in the current zone draft."), "warning")
    end
end

local function GoToDraft()
    if BMStorage.GetActiveId() ~= nil then
        BMStorage.SetActiveElement(nil)
        BMMarkers.Refresh()
    end
end

local function RenameElement(id, newName)
    local element, errorCode = BMStorage.RenameElement(id, newName)
    if not element then
        Notify(SaveErrorText(errorCode), "error")
        return
    end
    BMUI.RefreshElements(element.id)
    Notify(string.format(
        T("Элемент переименован в «%s».", "Element renamed to \"%s\"."),
        element.name
    ), "notice")
    LogInfo("element renamed: " .. tostring(id) .. " -> " .. element.name)
end

local function ToggleElementMarker(elementId, markerId, enabled)
    if not BMStorage.SetMarkerEnabled(elementId, markerId, enabled) then
        return
    end
    if BMStorage.GetActiveId() == elementId then
        BMMarkers.Refresh()
    end
end

local function DeleteElementMarker(elementId, markerId)
    if not BMStorage.DeleteElementMarker(elementId, markerId) then
        return
    end
    if BMStorage.GetActiveId() == elementId then
        BMMarkers.Refresh()
    end
    BMUI.RefreshElements(elementId)
    Notify(T("Маркер удалён из элемента.", "Marker removed from the element."), "notice")
    LogInfo("marker removed from element: " .. tostring(elementId) .. " marker=" .. tostring(markerId))
end

local function DeleteElement(id)
    if BMStorage.DeleteElement(id) then
        BMMarkers.Refresh()
    end
end

-- Commands ------------------------------------------------------------------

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
    Notify(T(
        "/bm add 1..12 или r,b,g,p,y,o [X Y Z] — поставить маркер (без координат — на месте персонажа)",
        "/bm add 1..12 or r,b,g,p,y,o [X Y Z] — place a marker (without coordinates — at the character)"
    ), "notice")
    Notify(T(
        "/bm del <id> — удалить маркер, /bm clear — очистить текущий набор, /bm list — показать маркеры",
        "/bm del <id> — delete a marker, /bm clear — clear the current set, /bm list — list markers"
    ), "notice")
    Notify(T(
        "/bm save <название> — сохранить текущие маркеры как элемент",
        "/bm save <name> — save current markers as an element"
    ), "notice")
    Notify(T(
        "/bm share <id> | 1-12 | all — показать код для отправки. Интерфейс: /boo → BossMarkers",
        "/bm share <id> | 1-12 | all — show a code to share. UI: /boo → BossMarkers"
    ), "notice")
end

local function DoAdd(tokens)
    local id = ParseMarkerId(tokens[1])
    if not id then
        Notify(T(
            "Неверный маркер: 1..12 или r, b, g, p, y, o. Пример: /bm add 1",
            "Invalid marker: 1..12 or r, b, g, p, y, o. Example: /bm add 1"
        ), "error")
        return
    end

    local pos = nil
    if tokens[2] or tokens[3] or tokens[4] then
        local x = tonumber(tokens[2])
        local y = tonumber(tokens[3])
        local z = tonumber(tokens[4])
        if not x or not y or not z then
            Notify(T(
                "Координаты должны быть числами: /bm add 1 X Y Z",
                "Coordinates must be numbers: /bm add 1 X Y Z"
            ), "error")
            return
        end
        pos = { posX = x, posY = y, posZ = z }
    else
        if not avatar.IsExist() then
            Notify(T("Персонаж ещё не в игре.", "The character is not in game yet."), "error")
            return
        end
        local avatarPos = avatar.GetPos()
        pos = { posX = avatarPos.posX, posY = avatarPos.posY, posZ = avatarPos.posZ }
    end

    local zoneKey = BMZone.GetCurrent()
    if not zoneKey then
        Notify(T("Не удалось определить текущую зону.", "Could not determine the current zone."), "error")
        return
    end

    if not BMStorage.SetWorkingMarker(zoneKey, id, pos) then
        Notify(T("Не удалось сохранить маркер.", "Could not save the marker."), "error")
        return
    end
    BMMarkers.Refresh()
    BMUI.RefreshElements()
    Notify(string.format(
        T("Маркер %s установлен: X=%.1f Y=%.1f Z=%.1f",
            "Marker %s set: X=%.1f Y=%.1f Z=%.1f"),
        GetMarkerLabel(id), pos.posX, pos.posY, pos.posZ
    ), "notice")
    LogInfo(string.format("marker %s set at %.3f %.3f %.3f in %s", id,
        pos.posX, pos.posY, pos.posZ, zoneKey))
end

local function DoDel(tokens)
    local id = ParseMarkerId(tokens[1])
    if not id then
        Notify(T(
            "Неверный маркер: 1..12 или r, b, g, p, y, o. Пример: /bm del 1",
            "Invalid marker: 1..12 or r, b, g, p, y, o. Example: /bm del 1"
        ), "error")
        return
    end
    local zoneKey = BMZone.GetCurrent()
    if not zoneKey then
        Notify(T("Не удалось определить текущую зону.", "Could not determine the current zone."), "error")
        return
    end
    if BMStorage.RemoveWorkingMarker(zoneKey, id) then
        BMMarkers.Refresh()
        BMUI.RefreshElements()
        Notify(T("Маркер " .. GetMarkerLabel(id) .. " удалён",
            "Marker " .. GetMarkerLabel(id) .. " deleted"), "notice")
    else
        Notify(T("Маркер " .. GetMarkerLabel(id) .. " не найден",
            "Marker " .. GetMarkerLabel(id) .. " not found"), "warning")
    end
end

local function DoClear()
    local zoneKey = BMZone.GetCurrent()
    if not zoneKey then
        Notify(T("Не удалось определить текущую зону.", "Could not determine the current zone."), "error")
        return
    end
    if BMStorage.ClearWorking(zoneKey) then
        BMMarkers.Refresh()
        BMUI.RefreshElements()
        Notify(T("Все маркеры в текущем наборе очищены.", "All markers in the current set were cleared."), "notice")
    else
        Notify(T("В текущей зоне нет расставленных маркеров.",
            "There are no placed markers in the current zone."), "warning")
    end
end

local function DoList()
    local zoneKey = BMZone.GetCurrent()
    if not zoneKey then
        Notify(T("Не удалось определить текущую зону.", "Could not determine the current zone."), "error")
        return
    end
    local entries = BMStorage.GetCurrentEntries(zoneKey)
    if #entries == 0 then
        Notify(T("В текущей зоне нет расставленных маркеров.",
            "There are no placed markers in the current zone."), "message")
        return
    end
    local active = BMStorage.GetActiveElement()
    if active and active.zoneKey == zoneKey then
        Notify(T("Активный элемент: " .. active.name, "Active element: " .. active.name), "message")
    end
    for _, entry in ipairs(entries) do
        local marker = entry.marker
        Notify(string.format(
            T("Маркер %s: X=%.1f Y=%.1f Z=%.1f", "Marker %s: X=%.1f Y=%.1f Z=%.1f"),
            GetMarkerLabel(entry.id), marker.posX, marker.posY, marker.posZ
        ), "message")
    end
end

local function DoShareCommand(tokens)
    local ids, isAll = ParseShareIds(tokens[1])
    if not ids then
        Notify(T(
            "Выбор маркеров: /bm share 1..12, /bm share 1-12, /bm share r|b|g|p|y|o или /bm share all",
            "Marker selection: /bm share 1..12, /bm share 1-12, /bm share r|b|g|p|y|o or /bm share all"
        ), "error")
        return
    end
    local zoneKey, zoneDisplay = BMZone.GetCurrent()
    if not zoneKey then
        Notify(T("Не удалось определить текущую зону.", "Could not determine the current zone."), "error")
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
        Notify(T("Нечего отправлять: в текущей зоне нет выбранных маркеров.",
            "Nothing to share: the selected markers are not placed in the current zone."), "warning")
        return
    end

    local mode = isAll and "A" or "M"
    local active = BMStorage.GetActiveElement()
    local elementName = nil
    if active and active.zoneKey == zoneKey then
        elementName = active.name
    else
        local zoneLabel = tostring(zoneDisplay or zoneKey)
        if state.language == "ru" then
            elementName = "Маркеры: " .. zoneLabel
        else
            elementName = "Markers: " .. zoneLabel
        end
    end
    local code = BMShare.BuildCode(zoneKey, mode, entries, elementName)
    if not code then
        Notify(T("Не удалось сформировать код маркеров.", "Could not build the marker code."), "error")
        return
    end
    ShowCodeAndNotify(code, T(
        "Код показан. Ctrl+A, затем Ctrl+C — скопировать, Esc — закрыть.",
        "Code is shown. Ctrl+A, then Ctrl+C to copy, Esc to close."
    ))
    LogInfo("Share code: " .. code)
end

local function DoSave(name)
    if not avatar.IsExist() then
        Notify(T("Сохранить маркеры можно только находясь в игре.",
            "Markers can only be saved while in game."), "error")
        return
    end
    local zoneKey, zoneDisplay = BMZone.GetCurrent()
    if not zoneKey then
        Notify(SaveErrorText("NO_ZONE"), "error")
        return
    end
    local element, errorCode = BMStorage.SaveAsElement(name, zoneKey, zoneDisplay)
    if not element then
        Notify(SaveErrorText(errorCode), "error")
        return
    end
    BMMarkers.Refresh()
    BMUI.RefreshElements(element.id)
    Notify(string.format(
        T("Элемент «%s» сохранён: маркеров — %d.",
            "Element \"%s\" saved: %d markers."),
        element.name, CountMarkers(element.markers)
    ), "notice")
    LogInfo("element saved: " .. element.id .. " " .. element.name)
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
        Notify(T("Неизвестная команда. Введите /bm help",
            "Unknown command. Type /bm help"), "error")
    end
end

-- Incoming shared markers ---------------------------------------------------

local function FinishReceivedSave(element)
    Notify(string.format(
        T("Элемент «%s» сохранён и загружен.",
            "Element \"%s\" saved and loaded."),
        element.name
    ), "notice")
    LoadElement(element.id, true)
    LogInfo("received markers saved as " .. element.id .. " " .. element.name)
end

local function OnSharedAccept(offer)
    local trimmedName = Core.Trim(offer.name or "")
    if trimmedName == "" then
        Notify(SaveErrorText("EMPTY_NAME"), "error")
        BMDialogs.ResolveCurrent()
        return
    end
    local existing = BMStorage.FindElementByName(trimmedName)
    if existing then
        BMDialogs.PromptConflict(offer, existing)
        return
    end
    local element, errorCode = BMStorage.SaveReceivedElement(
        offer.zoneKey, offer.zoneDisplay, offer.markers, trimmedName
    )
    if not element then
        Notify(SaveErrorText(errorCode), "error")
        BMDialogs.ResolveCurrent()
        return
    end
    FinishReceivedSave(element)
    BMDialogs.ResolveCurrent()
end

local function OnSharedLoadExisting(offer, existing)
    if not existing then return end
    LoadElement(existing.id)
    LogInfo("shared conflict: loaded existing " .. tostring(existing.id) .. " " .. tostring(existing.name))
end

local function OnSharedOverwrite(offer, existing)
    if not existing then return end
    local element, errorCode = BMStorage.OverwriteElement(
        existing.id, offer.zoneKey, offer.zoneDisplay, offer.markers
    )
    if not element then
        Notify(SaveErrorText(errorCode), "error")
        return
    end
    Notify(string.format(
        T("Элемент «%s» перезаписан и загружен.",
            "Element \"%s\" overwritten and loaded."),
        element.name
    ), "notice")
    LoadElement(element.id, true)
    LogInfo("shared conflict: overwritten " .. element.id .. " " .. element.name)
end

local function OnSharedSaveAs(offer, name)
    local element, errorCode = BMStorage.SaveReceivedElement(
        offer.zoneKey, offer.zoneDisplay, offer.markers, name
    )
    if not element then
        return false, SaveErrorText(errorCode)
    end
    FinishReceivedSave(element)
    return true
end

local function OnSharedSaveAsDefault(offer)
    local base = Core.Trim(offer.name or "")
    if base == "" then
        local display = Core.Trim(offer.zoneDisplay or "")
        if display == "" then display = tostring(offer.zoneKey or "BossMarkers") end
        local label = state.language == "ru" and "получено" or "shared"
        base = display .. " — " .. label
    end
    return BMStorage.UniqueName(base)
end

local function OnChatMessage(params)
    if type(params) ~= "table" then return end
    if params.isEcho == true then return end
    local chatType = params.chatType
    if chatType ~= CHAT_TYPE_PARTY and chatType ~= CHAT_TYPE_RAID
        and chatType ~= CHAT_TYPE_WHISPER then
        return
    end
    if chatType == CHAT_TYPE_WHISPER then
        if not BMSettings.GetReceivePrivate() then return end
    elseif not BMSettings.GetReceiveParty() then
        return
    end
    local text = Try(function()
        return Core.FromWide(params.msg)
    end)
    if type(text) ~= "string" then return end
    local zoneKey, mode, data, elementName = BMShare.ExtractCode(text)
    if not zoneKey then return end
    local markers = BMShare.UnpackMarkers(data)
    if not markers then return end
    local count = 0
    for _ in pairs(markers) do count = count + 1 end
    if count == 0 then return end

    local zoneDisplay = BMZone.GetDisplayNameForKey(zoneKey)
    BMDialogs.EnqueueShared({
        zoneKey = zoneKey,
        zoneDisplay = zoneDisplay,
        markers = markers,
        mode = mode,
        count = count,
        name = elementName,
    })
    LogInfo(string.format("shared markers offered: zone=%s mode=%s name=%s count=%d",
        tostring(zoneKey), tostring(mode), tostring(elementName), count))
end

-- Core / game events --------------------------------------------------------

local function RegisterTab()
    Core.RegisterTab({
        id = TAB_ID,
        owner = common.GetAddonSysName(),
        titleRu = "BossMarkers",
        titleEn = "BossMarkers",
        order = 20,
    })
end

local function SetLanguage(language)
    if language ~= "ru" and language ~= "en" then return end
    state.language = language
    BMUI.SetLanguage(language)
    BMDialogs.SetLanguage(language)
    UpdateShareTitle()
end

local function TryLegacyActivation()
    if not avatar.IsExist() then return nil end
    local zoneKey = BMZone.GetKey()
    if not zoneKey then return nil end
    local elementId = BMStorage.ActivateLegacyForZone(zoneKey)
    if elementId then
        BMUI.RefreshElements(elementId)
    end
    return elementId
end

local function OnCoreReady(params)
    if type(params) == "table" and type(params.language) == "string" then
        SetLanguage(params.language)
    end
    BMUI.OnCoreReady(params)
    LogInfo("core ready event received, registering tab")
    RegisterTab()
end

local function OnTabReady(params)
    if type(params) ~= "table" or params.id ~= TAB_ID then return end
    if type(params.language) == "string" then
        SetLanguage(params.language)
    end
    BMUI.OnTabReady(params)
end

local function OnLanguageChanged(params)
    if type(params) == "table" and type(params.language) == "string" then
        SetLanguage(params.language)
    end
end

local function OnLayout(params)
    BMUI.OnLayout(params)
end

local function OnAvatarCreated()
    TryLegacyActivation()
    BMMarkers.ResetRetry()
    BMMarkers.ScheduleRefresh(250)
end

local function OnZoneChanged()
    TryLegacyActivation()
    BMMarkers.ResetRetry()
    BMMarkers.ScheduleRefresh(150)
end

local function OnUiReloaded()
    state.sharePanel = nil
    state.shareCode = nil
    state.shareTitle = nil
    BMMarkers.ResetUi()
    BMUI.ResetUi()
    BMDialogs.ResetUi()

    local token = {}
    state.uiRebuildToken = token
    common.DelayedCall(350, function()
        if state.uiRebuildToken == token then
            state.uiRebuildToken = nil
            BMUI.Rebuild()
        end
    end)
    BMMarkers.ScheduleRefresh(300)
end

local function Init()
    if state.initialized then return end
    state.initialized = true

    if BooAddonsCore == nil then
        LogError("BooAddonsCore global is missing; BossMarkers requires BooAddonsCore")
        return
    end

    state.language = GetCoreLanguage()
    BMStorage.Load()
    BMSettings.Load()
    BMMarkers.Init()
    BMDialogs.Init()
    BMDialogs.SetLanguage(state.language)
    BMDialogs.SetHandlers({
        onAccept = OnSharedAccept,
        onLoadExisting = OnSharedLoadExisting,
        onOverwrite = OnSharedOverwrite,
        onSaveAs = OnSharedSaveAs,
        getSaveAsDefault = OnSharedSaveAsDefault,
    })
    BMUI.Init({
        onCreate = CreateElementFromCurrent,
        onRename = RenameElement,
        onLoad = LoadElement,
        onClear = ClearCurrentMarkers,
        onDraft = GoToDraft,
        onToggleMarker = ToggleElementMarker,
        onDeleteMarker = DeleteElementMarker,
        onDelete = DeleteElement,
        onShare = ShareElement,
    })
    BMUI.SetLanguage(state.language)

    pcall(common.RegisterEventHandler, OnCoreReady, Core.EVENTS.CORE_READY)
    pcall(common.RegisterEventHandler, OnTabReady, Core.EVENTS.TAB_READY)
    pcall(common.RegisterEventHandler, OnLanguageChanged, Core.EVENTS.LANGUAGE_CHANGED)
    pcall(common.RegisterEventHandler, OnLayout, Core.EVENTS.LAYOUT)
    pcall(common.RegisterEventHandler, OnSlashCommand, "EVENT_UNKNOWN_SLASH_COMMAND")
    pcall(common.RegisterEventHandler, OnChatMessage, "EVENT_CHAT_MESSAGE")
    pcall(common.RegisterEventHandler, OnAvatarCreated, "EVENT_AVATAR_CREATED")
    pcall(common.RegisterEventHandler, OnZoneChanged, "EVENT_AVATAR_CLIENT_ZONE_CHANGED")
    pcall(common.RegisterEventHandler, OnZoneChanged, "EVENT_AVATAR_ZONE_CHANGED")
    pcall(common.RegisterEventHandler, OnZoneChanged, "EVENT_AVATAR_MAP_INFO_AVAILABLE")
    pcall(common.RegisterEventHandler, OnZoneChanged, "EVENT_AVATAR_MAP_CHANGED")
    pcall(common.RegisterEventHandler, OnUiReloaded, "EVENT_UI_RELOADED")
    pcall(common.RegisterReactionHandler, OnShareEsc, "BossMarkersShareEsc")

    RegisterTab()
    TryLegacyActivation()
    if avatar.IsExist() then
        BMMarkers.ResetRetry()
        BMMarkers.ScheduleRefresh(250)
    end

    LogInfo("initialized v2 language=" .. tostring(state.language)
        .. " elements=" .. tostring(#BMStorage.ListElements()))
end

Init()
