-- IrkallaFarmer: server-time schedule, MSK day boundaries and event rotation.

local IF = IrkallaFarmer
local U = IF.Util

local S = {}
IF.Schedule = S

local MINUTE_MS = 60 * 1000
local HOUR_MS = 60 * MINUTE_MS
local DAY_MS = 24 * HOUR_MS
local WEEK_MS = 7 * DAY_MS

-- MSK is UTC+3 all year. Game days and weeks reset at 04:00 MSK.
local MSK_OFFSET_MS = 3 * HOUR_MS
local RESET_OFFSET_MS = 4 * HOUR_MS

local PRE_START_MS = 15 * MINUTE_MS
local EVENT_DURATION_MS = 10 * MINUTE_MS

-- Offsets are minutes from 04:00 MSK of the current game day.
-- 01:00 / 01:30 are 21:00 / 21:30 of that game day (next calendar day).
local TYPES = {
    {
        key = "storm",
        name = "Суслангерская буря",
        offsets = { 300, 540, 720, 900, 1020, 1140, 1260 },
    },
    {
        key = "uro",
        name = "Уро-Борос",
        offsets = { 330, 570, 750, 930, 1050, 1170, 1290 },
    },
    {
        key = "ambrosia",
        name = "Битва за Амброзию",
        offsets = { 300, 480, 540, 600, 660, 720, 780, 840, 900, 960, 1020, 1080, 1140, 1260 },
    },
}

S.Types = TYPES
S.PRE_START_MS = PRE_START_MS
S.EVENT_DURATION_MS = EVENT_DURATION_MS

local function GetUnixMs(fallbackMs)
    local ok, value = pcall(function() return mission.GetWorldTimeMs() end)
    local num = ok and tonumber(value) or nil
    if num and num > 0 then
        return num
    end
    num = tonumber(fallbackMs)
    if num and num > 0 then
        return num
    end
    ok, value = pcall(common.GetLocalDateTimeMs)
    num = ok and tonumber(value) or nil
    if num and num > 0 then
        return num
    end
    return 0
end

function S.NowServerMs(fallbackMs)
    return GetUnixMs(fallbackMs)
end

function S.GetMskMs(serverMs)
    return (tonumber(serverMs) or 0) + MSK_OFFSET_MS
end

function S.GetDayIndex(serverMs)
    return math.floor((S.GetMskMs(serverMs) - RESET_OFFSET_MS) / DAY_MS)
end

function S.GetWeekIndex(serverMs)
    -- Day zero (1970-01-01) was Thursday, so these week boundaries are
    -- Thursdays at 04:00 MSK.
    return math.floor((S.GetMskMs(serverMs) - RESET_OFFSET_MS) / WEEK_MS)
end

function S.GetTypeIndex(anchor, dayIndex)
    if type(anchor) ~= "table" then return nil end
    local anchorDay = tonumber(anchor.day)
    local anchorType = tonumber(anchor.type)
    local day = tonumber(dayIndex)
    if not anchorDay or not anchorType or not day then return nil end
    if anchorType < 1 or anchorType > #TYPES then return nil end
    return ((anchorType - 1 + (day - anchorDay)) % #TYPES) + 1
end

function S.GetType(index)
    return TYPES[index]
end

local function FormatClock(offsetMinutes)
    -- Offsets are measured from 04:00 MSK.
    local clockMinutes = (offsetMinutes + 4 * 60) % (24 * 60)
    local hours = math.floor(clockMinutes / 60)
    local minutes = clockMinutes % 60
    return string.format("%02d:%02d", hours, minutes)
end

-- Evaluates the schedule of one event type for the current game day.
-- Returns nextStartMs, nextStartClock, reminder mode ("soon"/"active") and time.
function S.Evaluate(serverMs, typeIndex)
    local eventType = TYPES[typeIndex]
    local now = tonumber(serverMs)
    if not eventType or not now or now <= 0 then
        return nil
    end

    local dayIndex = S.GetDayIndex(now)
    local dayStartServerMs = dayIndex * DAY_MS + RESET_OFFSET_MS - MSK_OFFSET_MS

    local activeStartMs = nil
    local nextStartMs = nil
    local nextStartClock = nil

    for _, offset in ipairs(eventType.offsets) do
        local startMs = dayStartServerMs + offset * MINUTE_MS
        if now >= startMs and now < startMs + EVENT_DURATION_MS then
            activeStartMs = startMs
        end
        if startMs > now and nextStartMs == nil then
            nextStartMs = startMs
            nextStartClock = FormatClock(offset)
        end
    end

    local result = {
        eventName = eventType.name,
        eventKey = eventType.key,
        nextStartMs = nextStartMs,
        nextStartClock = nextStartClock,
        reminderMode = nil,
        reminderMs = nil,
        reminderStartMs = nil,
    }

    if activeStartMs ~= nil then
        result.reminderMode = "active"
        result.reminderMs = activeStartMs + EVENT_DURATION_MS - now
        result.reminderStartMs = activeStartMs
    elseif nextStartMs ~= nil then
        local untilStart = nextStartMs - now
        if untilStart > 0 and untilStart <= PRE_START_MS then
            result.reminderMode = "soon"
            result.reminderMs = untilStart
            result.reminderStartMs = nextStartMs
        end
    end

    return result
end

-- Exposed for diagnostics and optional tests.
S.Constants = {
    MINUTE_MS = MINUTE_MS,
    HOUR_MS = HOUR_MS,
    DAY_MS = DAY_MS,
    WEEK_MS = WEEK_MS,
    MSK_OFFSET_MS = MSK_OFFSET_MS,
    RESET_OFFSET_MS = RESET_OFFSET_MS,
    PRE_START_MS = PRE_START_MS,
    EVENT_DURATION_MS = EVENT_DURATION_MS,
}

-- Keep U referenced so the module's shared dependency is explicit.
local _ = U
