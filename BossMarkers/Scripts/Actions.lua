-- BossMarkers: element actions, sharing panel and incoming share handling.

local Core = BooAddonsCore
local Common = BMCommon
local Locale = BMLocale
local Actions = {}

local ADDON_NAME = "BossMarkers"
local MARKER_IDS = BMStorage.MARKER_IDS

local shareState = {
    sharePanel = nil,
    shareCode = nil,
    shareTitle = nil,
}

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

-- Share code panel -----------------------------------------------------------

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
    if not shareState.sharePanel then
        pcall(function()
            shareState.sharePanel = form:GetChildUnchecked("SharePanel", false)
        end)
        if shareState.sharePanel then
            pcall(function()
                shareState.shareCode = shareState.sharePanel:GetChildUnchecked("ShareCode", true)
            end)
            pcall(function()
                shareState.shareTitle = shareState.sharePanel:GetChildUnchecked("ShareTitle", true)
            end)
        end
    end
    return shareState.sharePanel, shareState.shareCode
end

local function UpdateShareTitle()
    local title = shareState.shareTitle
    if not Common.IsValid(title) then
        ResolveSharePanel()
        title = shareState.shareTitle
    end
    if not Common.IsValid(title) then return end
    pcall(function()
        title:SetVal("value", Core.Wide(Locale.Get("shareTitle")))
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

function Actions.HideSharePanel()
    local panel = ResolveSharePanel()
    if Common.IsValid(panel) then
        pcall(function() panel:Show(false) end)
    end
end

local function ShowCodeAndNotify(code, contextText)
    if ShowShareCode(code) then
        if contextText then Common.Notify(contextText, "notice") end
    else
        Common.Notify(Locale.Get("shareOpenFailed"), "warning")
        Common.Notify(code, "message")
    end
end

function Actions.ShowCodeAndNotify(code, contextText)
    ShowCodeAndNotify(code, contextText)
end

function Actions.ResetUi()
    shareState.sharePanel = nil
    shareState.shareCode = nil
    shareState.shareTitle = nil
end

function Actions.SetLanguage()
    UpdateShareTitle()
end

-- Element and sharing actions ------------------------------------------------

function Actions.ToggleMarkerAtAvatar(id)
    if type(id) ~= "string" or not Common.MARKER_SET[id] then
        return false
    end
    if not avatar.IsExist() then
        Common.Notify(Locale.Get("characterNotInGame"), "error")
        return false
    end
    local zoneKey = BMZone.GetCurrent()
    if not zoneKey then
        Common.Notify(Locale.Get("errorNoZone"), "error")
        return false
    end

    local placed = BMStorage.GetDisplayMarkers(zoneKey)
    local label = Locale.MarkerCommandLabel(id)
    if placed[id] then
        if not BMStorage.RemoveWorkingMarker(zoneKey, id) then
            Common.Notify(Locale.Get("markerSaveFailed"), "error")
            return false
        end
        BMMarkers.Refresh()
        BMUI.RefreshElements()
        Common.Notify(string.format(Locale.Get("markerDeleted"), label), "notice")
        Common.LogInfo(string.format("marker %s removed in %s", id, zoneKey))
        return true
    end

    local avatarPos = avatar.GetPos()
    local pos = {
        posX = avatarPos.posX,
        posY = avatarPos.posY,
        posZ = avatarPos.posZ,
    }
    if not BMStorage.SetWorkingMarker(zoneKey, id, pos) then
        Common.Notify(Locale.Get("markerSaveFailed"), "error")
        return false
    end
    BMMarkers.Refresh()
    BMUI.RefreshElements()
    Common.Notify(string.format(
        Locale.Get("markerSet"),
        label, pos.posX, pos.posY, pos.posZ
    ), "notice")
    Common.LogInfo(string.format("marker %s set at %.3f %.3f %.3f in %s", id,
        pos.posX, pos.posY, pos.posZ, zoneKey))
    return true
end

function Actions.SaveCurrentFromQuickMenu()
    if not avatar.IsExist() then
        Common.Notify(Locale.Get("inGameOnlySave"), "error")
        return nil
    end
    local zoneKey, zoneDisplay = BMZone.GetCurrent()
    if not zoneKey then
        Common.Notify(Locale.ErrorText("NO_ZONE"), "error")
        return nil
    end
    local active = BMStorage.GetActiveElement()
    local base
    if active and active.zoneKey == zoneKey then
        base = active.name
    else
        local display = tostring(zoneDisplay or zoneKey)
        base = string.format(Locale.Get("markersZoneName"), display)
    end
    local name = BMStorage.UniqueName(base)
    return Actions.SaveCurrent(name, "Quick")
end

function Actions.ShareCurrentFromQuickMenu()
    local zoneKey, zoneDisplay = BMZone.GetCurrent()
    if not zoneKey then
        Common.Notify(Locale.Get("errorNoZone"), "error")
        return
    end
    local entries = BMStorage.GetCurrentEntries(zoneKey)
    if #entries == 0 then
        Common.Notify(Locale.Get("errorNoMarkers"), "warning")
        return
    end
    local active = BMStorage.GetActiveElement()
    local elementName
    if active and active.zoneKey == zoneKey then
        elementName = active.name
    else
        elementName = string.format(Locale.Get("markersZoneName"), tostring(zoneDisplay or zoneKey))
    end
    local code = BMShare.BuildCode(zoneKey, "A", entries, elementName)
    if not code then
        Common.Notify(Locale.Get("shareBuildFailed"), "error")
        return
    end
    ShowCodeAndNotify(code, Locale.Get("shareCodeShown"))
    Common.LogInfo("Share code: " .. code)
end

function Actions.ShareElement(element)
    if type(element) ~= "table" then return end
    local entries = BuildEnabledEntries(element)
    if #entries == 0 then
        Common.Notify(Locale.Get("shareNoEnabledMarkers"), "warning")
        return
    end
    local code = BMShare.BuildCode(element.zoneKey, "A", entries, element.name)
    if not code then
        Common.Notify(Locale.Get("shareBuildFailed"), "error")
        return
    end
    ShowCodeAndNotify(code, string.format(Locale.Get("shareCodeForElement"), element.name))
    Common.LogInfo("Share code (" .. tostring(element.name) .. "): " .. code)
end

function Actions.SaveCurrent(name, source)
    if not avatar.IsExist() then
        Common.Notify(Locale.Get("inGameOnlySave"), "error")
        return nil
    end
    local zoneKey, zoneDisplay = BMZone.GetCurrent()
    if not zoneKey then
        Common.Notify(Locale.ErrorText("NO_ZONE"), "error")
        return nil
    end
    local element, errorCode = BMStorage.SaveAsElement(name, zoneKey, zoneDisplay)
    if not element then
        Common.Notify(Locale.ErrorText(errorCode), "error")
        return nil
    end
    BMMarkers.Refresh()
    BMUI.RefreshElements(element.id)
    Common.Notify(string.format(
        Locale.Get("elementSaved"),
        element.name, CountMarkers(element.markers)
    ), "notice")
    if source == "UI" then
        Common.LogInfo("element saved from UI: " .. element.id .. " " .. element.name)
    else
        Common.LogInfo("element saved: " .. element.id .. " " .. element.name)
    end
    return element
end

function Actions.LoadElement(id, silent)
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
        Common.Notify(string.format(
            Locale.Get("elementLoaded"),
            element.name, loadedCount
        ), "notice")
    end
    Common.LogInfo("element loaded: " .. element.id .. " " .. element.name
        .. " markers=" .. tostring(loadedCount))
end

function Actions.ClearCurrentMarkers()
    if BMStorage.GetActiveElement() ~= nil then
        BMStorage.SetActiveElement(nil)
        BMMarkers.Clear()
        BMMarkers.Refresh()
        BMUI.RefreshElements()
        Common.Notify(Locale.Get("activeElementDisabled"), "notice")
        return
    end

    local zoneKey = BMZone.GetCurrent()
    if not zoneKey then
        Common.Notify(Locale.Get("errorNoZone"), "error")
        return
    end
    local hadMarkers = #BMStorage.GetCurrentEntries(zoneKey) > 0
    BMStorage.ClearWorking(zoneKey)
    BMMarkers.Clear()
    BMMarkers.Refresh()
    BMUI.RefreshElements()
    if hadMarkers then
        Common.Notify(Locale.Get("draftCleared"), "notice")
    else
        Common.Notify(Locale.Get("draftEmpty"), "warning")
    end
end

function Actions.GoToDraft()
    if BMStorage.GetActiveId() ~= nil then
        BMStorage.SetActiveElement(nil)
        BMMarkers.Refresh()
    end
end

function Actions.RenameElement(id, newName)
    local element, errorCode = BMStorage.RenameElement(id, newName)
    if not element then
        Common.Notify(Locale.ErrorText(errorCode), "error")
        return
    end
    BMUI.RefreshElements(element.id)
    Common.Notify(string.format(Locale.Get("elementRenamed"), element.name), "notice")
    Common.LogInfo("element renamed: " .. tostring(id) .. " -> " .. element.name)
end

function Actions.ToggleElementMarker(elementId, markerId, enabled)
    if not BMStorage.SetMarkerEnabled(elementId, markerId, enabled) then
        return
    end
    if BMStorage.GetActiveId() == elementId then
        BMMarkers.Refresh()
    end
end

function Actions.DeleteElementMarker(elementId, markerId)
    if not BMStorage.DeleteElementMarker(elementId, markerId) then
        return
    end
    if BMStorage.GetActiveId() == elementId then
        BMMarkers.Refresh()
    end
    BMUI.RefreshElements(elementId)
    Common.Notify(Locale.Get("markerRemovedFromElement"), "notice")
    Common.LogInfo("marker removed from element: " .. tostring(elementId)
        .. " marker=" .. tostring(markerId))
end

function Actions.DeleteElement(id)
    if BMStorage.DeleteElement(id) then
        BMMarkers.Refresh()
    end
end

-- Incoming shared markers ----------------------------------------------------

local function FinishReceivedSave(element)
    Common.Notify(string.format(Locale.Get("receivedSavedLoaded"), element.name), "notice")
    Actions.LoadElement(element.id, true)
    Common.LogInfo("received markers saved as " .. element.id .. " " .. element.name)
end

function Actions.OnSharedAccept(offer)
    local trimmedName = Core.Trim(offer.name or "")
    if trimmedName == "" then
        Common.Notify(Locale.ErrorText("EMPTY_NAME"), "error")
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
        Common.Notify(Locale.ErrorText(errorCode), "error")
        BMDialogs.ResolveCurrent()
        return
    end
    FinishReceivedSave(element)
    BMDialogs.ResolveCurrent()
end

function Actions.OnSharedLoadExisting(offer, existing)
    if not existing then return end
    Actions.LoadElement(existing.id)
    Common.LogInfo("shared conflict: loaded existing " .. tostring(existing.id)
        .. " " .. tostring(existing.name))
end

function Actions.OnSharedOverwrite(offer, existing)
    if not existing then return end
    local element, errorCode = BMStorage.OverwriteElement(
        existing.id, offer.zoneKey, offer.zoneDisplay, offer.markers
    )
    if not element then
        Common.Notify(Locale.ErrorText(errorCode), "error")
        return
    end
    Common.Notify(string.format(Locale.Get("receivedOverwrittenLoaded"), element.name), "notice")
    Actions.LoadElement(element.id, true)
    Common.LogInfo("shared conflict: overwritten " .. element.id .. " " .. element.name)
end

function Actions.OnSharedSaveAs(offer, name)
    local element, errorCode = BMStorage.SaveReceivedElement(
        offer.zoneKey, offer.zoneDisplay, offer.markers, name
    )
    if not element then
        return false, Locale.ErrorText(errorCode)
    end
    FinishReceivedSave(element)
    return true
end

function Actions.OnSharedSaveAsDefault(offer)
    local base = Core.Trim(offer.name or "")
    if base == "" then
        local display = Core.Trim(offer.zoneDisplay or "")
        if display == "" then display = tostring(offer.zoneKey or "BossMarkers") end
        local label = Locale.Get("sharedSuffix")
        base = display .. " — " .. label
    end
    return BMStorage.UniqueName(base)
end

function Actions.OnChatMessage(params)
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
    local text = Common.Try(function()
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
    Common.LogInfo(string.format("shared markers offered: zone=%s mode=%s name=%s count=%d",
        tostring(zoneKey), tostring(mode), tostring(elementName), count))
end

Global("BMActions", Actions)
