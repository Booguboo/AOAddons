local ADDON_NAME = "BossCaller"
local ADDON_VERSION = "1.1.0"
local CONFIG_SECTION = "BossCaller"
local TEXT_GROUP = "Common"
local SOUND_GROUP = "BossCallerSounds"

local SOUL_LEAD_MS = 3000
local SOUL_COOLDOWN_MS = 10000
local WEEPER_COOLDOWN_MS = 3000
local POLL_MS = 50
local DEF_HOLD_MS = 1500
local KICK_HOLD_MS = 1800
local FINISH_TOLERANCE_MS = 150
local DUP_WINDOW_MS = 600

local LAYOUT_RAISE_RATIO = 0.30
local LAYOUT_WIDTH = 1680
local MAIN_OFFSET_Y = 29
local KICK_OFFSET_Y = -74
local MAIN_HEIGHT = 144
local KICK_HEIGHT = 108

local KICK_CLASSES = {
    DRUID = true,
    ENGINEER = true,
    BARD = true,
}

local TEXT_KEYS = {
    "BossName",
    "SoulSpell",
    "WeeperName",
    "WeeperSpell",
    "SinnerName",
    "SinnerSpell",
    "AspectBuff",
    "Count3",
    "Count2",
    "Count1",
    "Def",
    "Kick",
    "MsgOn",
    "MsgOff",
    "MsgDebugOn",
    "MsgDebugOff",
    "MsgTest",
    "MsgReset",
    "MsgDisabled",
    "MsgHelp",
}

local state = {
    enabled = true,
    debug = false,
    running = false,
    avatarId = nil,
    inCombat = false,
    phase = 1,

    texts = {},
    widgets = {},
    hideTimers = {},
    sounds = {},
    soundGroup = nil,

    soulSession = nil,
    soulSerial = 0,
    lastSoulEventEndAt = nil,
    lastSoulDefAt = nil,

    lastWeeperCast = {},
    lastWeeperDefAt = nil,
    lastKickCast = {},
}

-- Logging and basic helpers ---------------------------------------------------

local function LogInfo(message)
    pcall(common.LogInfo, ADDON_NAME, tostring(message))
end

local function LogError(message)
    pcall(common.LogError, ADDON_NAME, tostring(message))
end

local function DebugLog(message)
    if state.debug then
        LogInfo("[debug] " .. tostring(message))
    end
end

local function SafeCall(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local ok, result = pcall(fn, ...)
    if ok then
        return result
    end
    return nil
end

local function NowMs()
    local value = SafeCall(mission.GetPlayTimeMs)
    if type(value) == "number" then
        return value
    end
    return 0
end

-- Timers ----------------------------------------------------------------------

local function ScheduleOnce(delayMs, fn)
    local delay = math.floor((tonumber(delayMs) or 0) + 0.5)
    if delay < 1 then
        delay = 1
    end

    local holder = { ref = nil, cancelled = false }
    local function Wrapped()
        if holder.cancelled then
            return
        end
        holder.cancelled = true
        local ok, err = pcall(fn)
        if not ok then
            LogError("timer callback failed: " .. tostring(err))
        end
    end

    local ok, ref = pcall(common.DelayedCall, delay, Wrapped)
    if not ok or ref == nil then
        LogError("DelayedCall failed: " .. tostring(ref))
        return nil
    end
    holder.ref = ref
    return holder
end

local function CancelTimer(holder)
    if not holder or holder.cancelled then
        return
    end
    holder.cancelled = true
    if holder.ref ~= nil then
        pcall(common.CancelDelayedCall, holder.ref)
    end
end

-- WString helpers -------------------------------------------------------------

local function WEquals(left, right)
    if left == nil or right == nil then
        return false
    end
    local ok, result = pcall(function()
        return left:Compare(right, false)
    end)
    return ok and result == 0
end

-- Debug-only conversion of a WString to readable UTF-8 text.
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
for byte = 128, 255 do
    local cp
    if byte <= 191 then
        cp = CP1251_HIGH[byte - 127]
    else
        cp = 0x0410 + (byte - 192)
    end
    if cp and cp ~= 0x0098 then
        cp1251ToUtf8[byte] = Utf8Encode(cp)
    end
end

local function Utf8SequenceLength(value, index)
    local byte = value:byte(index)
    if not byte then
        return nil
    end
    if byte < 0x80 then
        return 1
    end
    if byte >= 0xC2 and byte <= 0xDF then
        local b2 = value:byte(index + 1)
        if b2 and b2 >= 0x80 and b2 <= 0xBF then
            return 2
        end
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

local function IsValidUtf8(value)
    local index = 1
    local length = #value
    while index <= length do
        local seqLen = Utf8SequenceLength(value, index)
        if not seqLen then
            return false
        end
        index = index + seqLen
    end
    return true
end

local function WStringToUtf8(value)
    if value == nil then
        return ""
    end
    if type(value) == "string" then
        return value
    end
    local ok, plain = pcall(userMods.FromWString, value)
    if not ok or type(plain) ~= "string" then
        return tostring(value)
    end
    if IsValidUtf8(plain) then
        return plain
    end
    local out = {}
    for index = 1, #plain do
        local byte = plain:byte(index)
        if byte < 128 then
            out[#out + 1] = string.char(byte)
        else
            out[#out + 1] = cp1251ToUtf8[byte] or "?"
        end
    end
    return table.concat(out)
end

-- Configuration and text resources -------------------------------------------

local function LoadConfig()
    local ok, cfg = pcall(userMods.GetGlobalConfigSection, CONFIG_SECTION)
    if not ok or type(cfg) ~= "table" then
        cfg = {}
    end
    state.enabled = cfg.enabled ~= false
end

local function SaveConfig()
    pcall(userMods.SetGlobalConfigSection, CONFIG_SECTION, { enabled = state.enabled == true })
end

local function LoadTexts()
    local group = SafeCall(common.GetAddonRelatedTextGroup, TEXT_GROUP, true)
    if not group then
        LogError("text group not found: " .. TEXT_GROUP)
        return false
    end

    local texts = {}
    local allFound = true
    for index = 1, #TEXT_KEYS do
        local key = TEXT_KEYS[index]
        local ok, value = pcall(function()
            return group:GetText(key)
        end)
        if not ok or value == nil then
            LogError("text not found: " .. key)
            allFound = false
        else
            texts[key] = value
        end
    end
    state.texts = texts
    return allFound
end

-- Widgets ---------------------------------------------------------------------

local function IsValidWidget(widget)
    if not widget then
        return false
    end
    local ok, valid = pcall(function()
        return widget:IsValid()
    end)
    return ok and valid == true
end

local function GetVirtualScreenHeight()
    local params = SafeCall(common.GetPosConverterParams)
    if type(params) == "table" then
        local height = tonumber(params.fullVirtualSizeY)
        if height and height > 0 then
            return height
        end
    end
    return 1080
end

local function ApplyLayout()
    local height = GetVirtualScreenHeight()
    local shiftY = height * LAYOUT_RAISE_RATIO
    local mainPosY = math.floor(MAIN_OFFSET_Y - shiftY + 0.5)
    local kickPosY = math.floor(KICK_OFFSET_Y - shiftY + 0.5)
    local widgets = state.widgets

    local function Place(widget, posY, sizeY)
        if not IsValidWidget(widget) then
            return
        end
        pcall(function()
            widget:SetPlacementPlain({
                alignX = WIDGET_ALIGN_CENTER,
                alignY = WIDGET_ALIGN_CENTER,
                posX = 0,
                posY = posY,
                sizeX = LAYOUT_WIDTH,
                sizeY = sizeY,
            })
        end)
    end

    Place(widgets.countText, mainPosY, MAIN_HEIGHT)
    Place(widgets.defText, mainPosY, MAIN_HEIGHT)
    Place(widgets.kickText, kickPosY, KICK_HEIGHT)
end

local function ResolveWidgets()
    local form = rawget(_G, "mainForm")
    if form == nil then
        form = SafeCall(common.GetAddonMainForm, ADDON_NAME)
    end

    local widgets = {}
    if form then
        local function FindChild(name)
            local ok, child = pcall(function()
                return form:GetChildChecked(name, false)
            end)
            if ok and IsValidWidget(child) then
                return child
            end
            ok, child = pcall(function()
                return form:GetChildUnchecked(name, false)
            end)
            if ok and IsValidWidget(child) then
                return child
            end
            return nil
        end

        widgets.countText = FindChild("CountText")
        widgets.defText = FindChild("DefText")
        widgets.kickText = FindChild("KickText")
    end

    state.widgets = widgets
    ApplyLayout()
    if not (widgets.countText and widgets.defText and widgets.kickText) then
        LogError("UI widgets not found")
        return false
    end
    return true
end

local function SetVisible(widget, visible)
    if not IsValidWidget(widget) then
        return
    end
    local ok, shown = pcall(function()
        return widget:IsVisible()
    end)
    if ok and shown == visible then
        return
    end
    pcall(function()
        widget:Show(visible)
    end)
end

local function SetWidgetText(widget, text)
    if not text or not IsValidWidget(widget) then
        return
    end
    pcall(function()
        widget:SetVal("value", text)
    end)
end

-- Sound -----------------------------------------------------------------------

local function EnsureSoundGroup()
    if state.soundGroup then
        return state.soundGroup
    end
    local group = SafeCall(common.GetAddonRelatedSoundGroup, SOUND_GROUP, true)
    if group then
        state.soundGroup = group
    end
    return state.soundGroup
end

local function StopSound(key)
    local sound = state.sounds[key]
    if sound then
        pcall(function()
            sound:Stop(true)
        end)
    end
end

local function StopAllSounds()
    for key in pairs(state.sounds) do
        StopSound(key)
    end
end

local function PlaySound(key)
    local soundEnabled = SafeCall(common.IsSoundEnabled)
    if soundEnabled == false then
        return
    end

    local sound = state.sounds[key]
    if not sound then
        local group = EnsureSoundGroup()
        if not group then
            DebugLog("sound group unavailable: " .. tostring(key))
            return
        end
        local soundId = SafeCall(function()
            return group:GetSound(key)
        end)
        if not soundId then
            DebugLog("sound not found: " .. tostring(key))
            return
        end
        local created = SafeCall(common.CreateSound, soundId)
        if not created then
            DebugLog("CreateSound failed: " .. tostring(key))
            return
        end
        sound = created
        state.sounds[key] = sound
    end

    pcall(function()
        sound:Stop(true)
    end)
    pcall(function()
        sound:SetVolume(1)
    end)
    pcall(function()
        sound:Play()
    end)
end

-- On-screen messages ----------------------------------------------------------

local function CancelHideTimer(key)
    local holder = state.hideTimers[key]
    if holder then
        CancelTimer(holder)
        state.hideTimers[key] = nil
    end
end

local function ShowCountDigit(textKey)
    if not state.enabled then
        return
    end

    CancelHideTimer("def")
    SetVisible(state.widgets.defText, false)
    SetWidgetText(state.widgets.countText, state.texts[textKey])
    SetVisible(state.widgets.countText, true)
    PlaySound("Tick")
end

local function ShowDef(textKey, holdMs, soundKey)
    if not state.enabled then
        return
    end

    CancelHideTimer("def")
    SetVisible(state.widgets.countText, false)
    SetWidgetText(state.widgets.defText, state.texts[textKey])
    SetVisible(state.widgets.defText, true)
    StopSound("Tick")
    PlaySound(soundKey or "Def")

    state.hideTimers.def = ScheduleOnce(holdMs, function()
        state.hideTimers.def = nil
        SetVisible(state.widgets.defText, false)
    end)
end

local function ShowKick()
    if not state.enabled then
        return
    end

    CancelHideTimer("kick")
    SetWidgetText(state.widgets.kickText, state.texts.Kick)
    SetVisible(state.widgets.kickText, true)
    PlaySound("Kick")

    state.hideTimers.kick = ScheduleOnce(KICK_HOLD_MS, function()
        state.hideTimers.kick = nil
        SetVisible(state.widgets.kickText, false)
    end)
end

local function HideAllMessages()
    CancelHideTimer("def")
    CancelHideTimer("kick")
    SetVisible(state.widgets.countText, false)
    SetVisible(state.widgets.defText, false)
    SetVisible(state.widgets.kickText, false)
end

-- Demo mode (/bc test) --------------------------------------------------------

local demo = {
    serial = 0,
    timers = {},
}

local function StopDemo()
    demo.serial = demo.serial + 1
    for index = 1, #demo.timers do
        CancelTimer(demo.timers[index])
    end
    demo.timers = {}
end

local function DemoSchedule(delayMs, fn)
    local serial = demo.serial
    local holder = ScheduleOnce(delayMs + 1, function()
        if demo.serial ~= serial then
            return
        end
        fn()
    end)
    if holder then
        demo.timers[#demo.timers + 1] = holder
    end
end

-- Soul cast (phase 1) ---------------------------------------------------------

local function CancelSoulSession(hideCount)
    local session = state.soulSession
    if session then
        session.active = false
        if session.timer then
            CancelTimer(session.timer)
            session.timer = nil
        end
        state.soulSession = nil
    end
    if hideCount then
        SetVisible(state.widgets.countText, false)
    end
end

local function GetActionProgress(objectId)
    local ok, info = pcall(unit.GetMobActionProgress, objectId)
    if ok and type(info) == "table" then
        return info
    end
    return nil
end

local function IsSoulAction(session, info)
    if type(info) ~= "table" then
        return false
    end

    local soulText = state.texts.SoulSpell
    if info.name ~= nil and soulText ~= nil and WEquals(info.name, soulText) then
        return true
    end

    if session.spellId ~= nil and info.spellId ~= nil then
        local ok, equal = pcall(function()
            return session.spellId:IsEqual(info.spellId)
        end)
        if ok and equal == true then
            return true
        end
    end

    return false
end

local function CompleteSoulSession(session)
    if state.soulSession ~= session or not session.active then
        return
    end

    session.active = false
    if session.timer then
        CancelTimer(session.timer)
        session.timer = nil
    end
    state.soulSession = nil

    state.lastSoulDefAt = NowMs()
    DebugLog("soul DEF")
    ShowDef("Def", DEF_HOLD_MS, "Def")
end

local PollSoulSession

PollSoulSession = function(session)
    if state.soulSession ~= session or not session.active then
        return
    end
    session.timer = nil

    if not state.running or not state.enabled or state.phase ~= 1 then
        CancelSoulSession(true)
        return
    end

    local now = NowMs()
    local info = GetActionProgress(session.casterId)

    if IsSoulAction(session, info) then
        local duration = tonumber(info.duration) or 0
        local progress = tonumber(info.progress) or 0
        local remaining = duration - progress
        if remaining < 0 then
            remaining = 0
        end
        session.endAt = now + remaining

        if remaining > SOUL_LEAD_MS then
            session.timer = ScheduleOnce(remaining - SOUL_LEAD_MS, function()
                PollSoulSession(session)
            end)
            return
        end

        if remaining <= 0 then
            CompleteSoulSession(session)
            return
        end

        local digitKey
        if remaining > 2000 then
            digitKey = "Count3"
        elseif remaining > 1000 then
            digitKey = "Count2"
        else
            digitKey = "Count1"
        end

        if digitKey ~= session.lastDigit then
            session.lastDigit = digitKey
            ShowCountDigit(digitKey)
        end

        session.timer = ScheduleOnce(POLL_MS, function()
            PollSoulSession(session)
        end)
        return
    end

    if session.lastDigit ~= nil and now >= session.endAt - FINISH_TOLERANCE_MS then
        CompleteSoulSession(session)
    else
        DebugLog("soul countdown cancelled: cast interrupted")
        CancelSoulSession(true)
    end
end

local function BeginSoulSession(session)
    if state.soulSession ~= session or not session.active then
        return
    end
    session.timer = nil

    if not state.running or not state.enabled or state.phase ~= 1 then
        CancelSoulSession(true)
        return
    end

    local now = NowMs()
    if state.lastSoulDefAt and (now - state.lastSoulDefAt) < SOUL_COOLDOWN_MS then
        DebugLog(string.format(
            "soul countdown skipped: cooldown left %d ms",
            SOUL_COOLDOWN_MS - (now - state.lastSoulDefAt)
        ))
        CancelSoulSession(false)
        return
    end

    local info = GetActionProgress(session.casterId)
    if not IsSoulAction(session, info) then
        DebugLog("soul countdown skipped: cast is no longer active")
        CancelSoulSession(true)
        return
    end

    DebugLog("soul countdown started")
    PollSoulSession(session)
end

local function StartSoulSession(casterId, remainingMs, spellId)
    local now = NowMs()
    local endAt = now + remainingMs

    if state.lastSoulEventEndAt and math.abs(state.lastSoulEventEndAt - endAt) <= DUP_WINDOW_MS then
        DebugLog("soul duplicate start event ignored")
        return
    end
    state.lastSoulEventEndAt = endAt

    CancelSoulSession(true)

    state.soulSerial = state.soulSerial + 1
    local session = {
        serial = state.soulSerial,
        casterId = casterId,
        spellId = spellId,
        endAt = endAt,
        active = true,
        lastDigit = nil,
        timer = nil,
    }
    state.soulSession = session

    local leadDelay = remainingMs - SOUL_LEAD_MS
    if leadDelay > 0 then
        session.timer = ScheduleOnce(leadDelay, function()
            BeginSoulSession(session)
        end)
    else
        BeginSoulSession(session)
    end
end

-- Phase 2 triggers ------------------------------------------------------------

local function EnterPhaseTwo()
    if state.phase ~= 2 then
        state.phase = 2
        CancelSoulSession(true)
        DebugLog("phase 2 started")
    end
end

local function GetSelfBuffs()
    local avatarId = state.avatarId
    if not avatarId then
        return nil
    end
    local ok, buffs = pcall(object.GetBuffsInfo, avatarId, true, false)
    if ok and type(buffs) == "table" then
        return buffs
    end
    return nil
end

local function GetSelfClassName()
    local avatarId = state.avatarId
    if not avatarId then
        return nil
    end

    local ok, classId = pcall(unit.GetClassId, avatarId)
    if not ok or not classId then
        return nil
    end
    local okInfo, info = pcall(function()
        return classId:GetInfo()
    end)
    if okInfo and type(info) == "table" then
        return info.className
    end
    return nil
end

local function HasAspectBuff()
    local buffs = GetSelfBuffs()
    if not buffs then
        return false
    end
    local aspectText = state.texts.AspectBuff
    if aspectText == nil then
        return false
    end

    for _, info in pairs(buffs) do
        if type(info) == "table" and info.name ~= nil and WEquals(info.name, aspectText) then
            return true
        end
    end
    return false
end

local function LogSelfStatus(reason)
    local className = GetSelfClassName()
    DebugLog(string.format(
        "self status (%s): class=%s kickClass=%s",
        tostring(reason),
        tostring(className),
        tostring(className ~= nil and KICK_CLASSES[className] == true)
    ))

    local buffs = GetSelfBuffs()
    if not buffs then
        DebugLog("self buffs unavailable")
        return
    end
    for buffId, info in pairs(buffs) do
        if type(info) == "table" then
            DebugLog(string.format(
                "self buff id=%s name=%s sysName=%s",
                tostring(buffId),
                WStringToUtf8(info.name),
                tostring(info.sysName)
            ))
        end
    end
end

local function OnWeeperCast(casterId, remainingMs)
    local now = NowMs()
    local endAt = now + remainingMs

    local previousEndAt = state.lastWeeperCast[casterId]
    if previousEndAt and math.abs(previousEndAt - endAt) <= DUP_WINDOW_MS then
        DebugLog("weeper duplicate start event ignored")
        return
    end
    state.lastWeeperCast[casterId] = endAt

    if state.lastWeeperDefAt and (now - state.lastWeeperDefAt) < WEEPER_COOLDOWN_MS then
        DebugLog(string.format(
            "weeper DEF skipped: cooldown left %d ms",
            WEEPER_COOLDOWN_MS - (now - state.lastWeeperDefAt)
        ))
        return
    end

    state.lastWeeperDefAt = now
    DebugLog("weeper DEF")
    ShowDef("Def", DEF_HOLD_MS, "Def")
end

local function OnSinCast(casterId, remainingMs)
    local now = NowMs()
    local endAt = now + remainingMs

    local previousEndAt = state.lastKickCast[casterId]
    if previousEndAt and math.abs(previousEndAt - endAt) <= DUP_WINDOW_MS then
        DebugLog("sin duplicate start event ignored")
        return
    end
    state.lastKickCast[casterId] = endAt

    if state.debug then
        LogSelfStatus("sin cast")
    end

    local className = GetSelfClassName()
    if className == nil or not KICK_CLASSES[className] then
        DebugLog("kick alert ignored: class " .. tostring(className))
        return
    end

    if not HasAspectBuff() then
        DebugLog("kick alert ignored: no aspect buff")
        return
    end

    DebugLog("kick alert")
    ShowKick()
end

-- Encounter state -------------------------------------------------------------

local function RunDemo()
    StopDemo()
    CancelSoulSession(true)
    CancelHideTimer("def")
    CancelHideTimer("kick")
    SetVisible(state.widgets.defText, false)
    SetVisible(state.widgets.kickText, false)

    ShowCountDigit("Count3")
    DemoSchedule(1000, function()
        ShowCountDigit("Count2")
    end)
    DemoSchedule(2000, function()
        ShowCountDigit("Count1")
    end)
    DemoSchedule(3000, function()
        ShowDef("Def", DEF_HOLD_MS, "Def")
    end)
    DemoSchedule(4700, function()
        ShowKick()
    end)
end

local function ResetEncounter(reason)
    CancelSoulSession(false)
    StopDemo()
    HideAllMessages()
    StopAllSounds()

    state.phase = 1
    state.lastSoulEventEndAt = nil
    state.lastSoulDefAt = nil
    state.lastWeeperCast = {}
    state.lastWeeperDefAt = nil
    state.lastKickCast = {}

    DebugLog("encounter reset: " .. tostring(reason))
end

-- Chat ------------------------------------------------------------------------

local function SendChat(text)
    if text ~= nil then
        pcall(userMods.SendSelfChatMessage, text, "notice")
    end
end

local function SetEnabled(enabled)
    state.enabled = enabled == true
    SaveConfig()
    ResetEncounter(state.enabled and "enabled" or "disabled")
    if state.enabled and state.avatarId then
        state.inCombat = SafeCall(object.IsInCombat, state.avatarId) == true
    end
    SendChat(state.texts[state.enabled and "MsgOn" or "MsgOff"])
end

local function ToggleDebug()
    state.debug = not state.debug
    if state.debug then
        LogInfo("debug enabled")
        if state.running and state.enabled then
            LogSelfStatus("debug enabled")
        end
    end
    SendChat(state.texts[state.debug and "MsgDebugOn" or "MsgDebugOff"])
end

-- Event handlers --------------------------------------------------------------

local function OnActionStart(event)
    if not state.running or not state.enabled or type(event) ~= "table" then
        return
    end

    local casterId = event.id
    if casterId == nil or casterId == state.avatarId then
        return
    end

    local okName, casterName = pcall(object.GetName, casterId)
    if not okName or casterName == nil then
        return
    end

    local actionName = event.name
    local duration = tonumber(event.duration) or 0
    local progress = tonumber(event.progress) or 0
    local remaining = duration - progress

    if state.debug then
        DebugLog(string.format(
            "cast caster=%s action=%s spellId=%s duration=%s progress=%s precast=%s channel=%s",
            WStringToUtf8(casterName),
            WStringToUtf8(actionName),
            tostring(event.spellId or "nil"),
            tostring(duration),
            tostring(progress),
            tostring(event.isPrecast),
            tostring(event.isChannel)
        ))
    end

    if remaining <= 0 then
        return
    end

    local texts = state.texts

    if WEquals(casterName, texts.BossName) then
        if WEquals(actionName, texts.SoulSpell) then
            if state.phase == 1 then
                StartSoulSession(casterId, remaining, event.spellId)
            else
                DebugLog("soul cast ignored in phase 2")
            end
        end
        return
    end

    if WEquals(casterName, texts.WeeperName) then
        if WEquals(actionName, texts.WeeperSpell) then
            EnterPhaseTwo()
            OnWeeperCast(casterId, remaining)
        end
        return
    end

    if WEquals(casterName, texts.SinnerName) then
        if WEquals(actionName, texts.SinnerSpell) then
            EnterPhaseTwo()
            OnSinCast(casterId, remaining)
        end
    end
end

local function OnCombatChanged(params)
    if not state.running or type(params) ~= "table" then
        return
    end
    if params.objectId == nil or params.objectId ~= state.avatarId then
        return
    end

    if params.inCombat == true then
        state.inCombat = true
    else
        state.inCombat = false
        ResetEncounter("left combat")
    end
end

local function OnAvatarCreated()
    local avatarId = SafeCall(avatar.GetId)
    state.avatarId = avatarId
    state.running = avatarId ~= nil
    state.inCombat = false
    if avatarId ~= nil then
        state.inCombat = SafeCall(object.IsInCombat, avatarId) == true
    end

    ResolveWidgets()
    ResetEncounter("avatar created")
end

local function OnUiReloaded()
    ResolveWidgets()
    HideAllMessages()
    if state.soulSession then
        state.soulSession.lastDigit = nil
    end
end

local function OnLayoutChanged()
    ApplyLayout()
end

local function OnZoneChanged()
    if not state.running or not state.avatarId then
        return
    end
    if SafeCall(object.IsInCombat, state.avatarId) ~= true then
        state.inCombat = false
        ResetEncounter("zone changed out of combat")
    end
end

local function OnSlashCommand(params)
    if type(params) ~= "table" then
        return
    end

    local raw = SafeCall(userMods.FromWString, params.text)
    if type(raw) ~= "string" then
        return
    end

    local command, args = string.match(raw, "^[/\\](%S+)%s*(.*)$")
    if not command then
        return
    end
    command = string.lower(command)
    if command ~= "bc" and command ~= "bosscaller" then
        return
    end

    local arg = string.lower(string.match(args or "", "^(%S+)") or "")

    if arg == "on" then
        SetEnabled(true)
    elseif arg == "off" then
        SetEnabled(false)
    elseif arg == "test" then
        if not state.enabled then
            SendChat(state.texts.MsgDisabled)
            return
        end
        SendChat(state.texts.MsgTest)
        RunDemo()
    elseif arg == "debug" then
        ToggleDebug()
    elseif arg == "reset" then
        ResetEncounter("manual reset")
        if state.avatarId then
            state.inCombat = SafeCall(object.IsInCombat, state.avatarId) == true
        end
        SendChat(state.texts.MsgReset)
    else
        SendChat(state.texts.MsgHelp)
    end
end

-- Registration and startup ----------------------------------------------------

local function WrapEventHandler(eventName, handler)
    return function(params)
        local ok, err = pcall(handler, params or {})
        if not ok then
            LogError(eventName .. ": " .. tostring(err))
        end
    end
end

local function RegisterHandlers()
    common.RegisterEventHandler(
        WrapEventHandler("EVENT_MOB_ACTION_PROGRESS_START", OnActionStart),
        "EVENT_MOB_ACTION_PROGRESS_START"
    )
    common.RegisterEventHandler(
        WrapEventHandler("EVENT_OBJECT_COMBAT_STATUS_CHANGED", OnCombatChanged),
        "EVENT_OBJECT_COMBAT_STATUS_CHANGED"
    )
    common.RegisterEventHandler(
        WrapEventHandler("EVENT_AVATAR_CREATED", OnAvatarCreated),
        "EVENT_AVATAR_CREATED"
    )
    common.RegisterEventHandler(
        WrapEventHandler("EVENT_UI_RELOADED", OnUiReloaded),
        "EVENT_UI_RELOADED"
    )
    common.RegisterEventHandler(
        WrapEventHandler("EVENT_AVATAR_CLIENT_ZONE_CHANGED", OnZoneChanged),
        "EVENT_AVATAR_CLIENT_ZONE_CHANGED"
    )
    common.RegisterEventHandler(
        WrapEventHandler("EVENT_POS_CONVERTER_CHANGED", OnLayoutChanged),
        "EVENT_POS_CONVERTER_CHANGED"
    )
    common.RegisterEventHandler(
        WrapEventHandler("EVENT_UNKNOWN_SLASH_COMMAND", OnSlashCommand),
        "EVENT_UNKNOWN_SLASH_COMMAND"
    )
end

local function Init()
    LoadConfig()
    LoadTexts()
    ResolveWidgets()
    RegisterHandlers()

    local okAvatar, exists = pcall(avatar.IsExist)
    if okAvatar and exists then
        local avatarId = SafeCall(avatar.GetId)
        state.avatarId = avatarId
        state.running = avatarId ~= nil
        if avatarId ~= nil then
            state.inCombat = SafeCall(object.IsInCombat, avatarId) == true
        end
    end

    LogInfo("loaded v" .. ADDON_VERSION .. " enabled=" .. tostring(state.enabled))
end

Init()
