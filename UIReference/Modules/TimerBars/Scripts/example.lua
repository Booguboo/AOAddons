-- TimerBars: vertical stack of ticking timer bars with title, remaining time and progress fill.
-- Self-contained helper (no other module dependency).

local GROUP = "UIRefTimerBars"
local ADDON_NAME = "UIReference"

local DEFAULT_WIDTH = 360
local MIN_WIDTH = 220
local ROW_HEIGHT = 42
local ROW_GAP = 4
local ICON_X = 12
local ICON_Y = 5
local ICON_SIZE = 24
local TRACK_X = 12
local TRACK_Y = 32
local TRACK_H = 4
local TRACK_RIGHT = 14
local TITLE_X = 14
local TITLE_WITH_ICON_X = 44
local TITLE_Y = 5
local TITLE_H = 22
local TIME_W = 68
local TIME_Y = 5
local TIME_H = 22
local TIME_RIGHT = 14
local TITLE_TIME_GAP = 4
local DEFAULT_TICK = 100
local DEFAULT_URGENT = 5000
local DEFAULT_DURATION = 5000
local DEFAULT_PRIORITY = 560

local KIND_COLORS = {
    info = "0xff58c8ea",
    success = "0xff6fd98a",
    warning = "0xffe6b85c",
    danger = "0xffe06c75",
}

local KIND_ALIASES = {
    info = "info",
    success = "success",
    warning = "warning",
    danger = "danger",
    error = "danger",
}

local URGENT_COLOR = "0xffff8a7a"

local entries = {} -- root widget id -> entry

local function IsValid(widget)
    if not widget then return false end
    local ok, valid = pcall(function() return widget:IsValid() end)
    return ok and valid == true
end

local function Try(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, result = pcall(fn, ...)
    if ok then return result end
    return nil
end

local function ToWide(value)
    if value == nil then return nil end
    if type(value) == "string" then
        local ok, wide = pcall(userMods.ToWString, value)
        if ok and wide ~= nil then return wide end
    end
    return value
end

local function SetText(widget, value)
    if not IsValid(widget) then return end
    pcall(function() widget:SetVal("value", ToWide(value or "")) end)
end

local function SetPlacement(widget, x, y, w, h)
    if not IsValid(widget) then return end
    pcall(function()
        widget:SetPlacementPlain({
            alignX = WIDGET_ALIGN_LOW,
            alignY = WIDGET_ALIGN_LOW,
            posX = x or 0,
            posY = y or 0,
            sizeX = w or 100,
            sizeY = h or ROW_HEIGHT,
        })
    end)
end

local function SafeName(value)
    return (tostring(value or ""):gsub("[^%w_]", "_"))
end

local function NowMs()
    local ok, value = pcall(common.GetAbsTimeMs)
    if ok and value ~= nil then
        local number = tonumber(value)
        if number then return number end
    end
    local ok2, seconds = pcall(os.time)
    if ok2 and type(seconds) == "number" then return seconds * 1000 end
    return 0
end

local function FormatRemaining(ms)
    local total = math.max(0, tonumber(ms) or 0) / 1000
    if total >= 60 then
        local minutes = math.floor(total / 60)
        local seconds = math.floor(total - minutes * 60)
        return string.format("%d:%02d", minutes, seconds)
    end
    return string.format("%.1f", total)
end

local function MakeTimeFormat(color)
    return '<html fontname="AllodsSystem" fontsize="14" color="' .. tostring(color)
        .. '" outline="1" outlinecolor="0xff05080c" aligny="middle" alignx="right"><r name="value"/></html>'
end

local function EnsureEntry(root)
    if not IsValid(root) then return nil end
    local id = Try(function() return root:GetId() end)
    if not id then return nil end
    local entry = entries[id]
    if not entry or entry.root ~= root or not IsValid(entry.root) then
        return nil
    end
    return entry
end

local function ApplyTimerVisual(entry, timer)
    if not IsValid(timer.row) then return end
    SetText(timer.timeWidget, FormatRemaining(timer.remaining))

    local urgent = entry.urgentMs > 0 and timer.remaining <= entry.urgentMs
    local color = urgent and URGENT_COLOR or (KIND_COLORS[timer.kind] or KIND_COLORS.info)
    if timer.timeColor ~= color then
        if IsValid(timer.timeWidget) then
            pcall(function() timer.timeWidget:SetFormat(ToWide(MakeTimeFormat(color))) end)
        end
        timer.timeColor = color
    end

    local trackW = math.max(1, entry.width - TRACK_X - TRACK_RIGHT)
    local progress = 0
    if timer.duration > 0 then
        progress = math.max(0, math.min(1, timer.remaining / timer.duration))
    end
    local fillW = math.floor(trackW * progress + 0.5)
    local activeFill = timer.fills and timer.fills[timer.kind] or nil
    if timer.fills then
        for _, fill in pairs(timer.fills) do
            if IsValid(fill) then
                pcall(function() fill:Show(fill == activeFill and fillW > 0) end)
            end
        end
    end
    if IsValid(activeFill) then
        SetPlacement(activeFill, TRACK_X, TRACK_Y, math.max(1, fillW), TRACK_H)
    end
end

local function DestroyTimerRow(timer)
    if not timer then return end
    if IsValid(timer.row) then
        pcall(function() timer.row:DestroyWidget() end)
    end
    timer.row = nil
    timer.iconWidget = nil
    timer.titleWidget = nil
    timer.timeWidget = nil
    timer.trackWidget = nil
    timer.fills = nil
end

local function ApplyTimerIcon(entry, timer)
    local widget = timer.iconWidget
    if not IsValid(widget) then
        timer.iconVisible = false
        return false
    end
    if timer.icon == nil then
        timer.iconVisible = false
        timer.iconApplied = nil
        pcall(function() widget:Show(false) end)
        return false
    end
    if timer.iconApplied ~= timer.icon then
        local ok = pcall(function() widget:SetBackgroundTexture(timer.icon) end)
        if ok then
            timer.iconApplied = timer.icon
        else
            timer.iconApplied = nil
            timer.icon = nil
            timer.iconVisible = false
            pcall(function() widget:Show(false) end)
            return false
        end
    end
    timer.iconVisible = true
    pcall(function() widget:Show(true) end)
    return true
end

local function Layout(entry)
    local list = {}
    for index, timer in ipairs(entry.timers) do
        list[index] = timer
    end
    if entry.sort then
        table.sort(list, function(a, b)
            if a.remaining == b.remaining then return a.seq < b.seq end
            return a.remaining < b.remaining
        end)
    end

    local trackW = math.max(1, entry.width - TRACK_X - TRACK_RIGHT)
    local timeX = entry.width - TIME_RIGHT - TIME_W
    local y = 0
    for _, timer in ipairs(list) do
        if IsValid(timer.row) then
            SetPlacement(timer.row, 0, y, entry.width, ROW_HEIGHT)
            local hasIcon = ApplyTimerIcon(entry, timer)
            local titleX = hasIcon and TITLE_WITH_ICON_X or TITLE_X
            local titleW = math.max(40, timeX - TITLE_TIME_GAP - titleX)
            SetPlacement(timer.titleWidget, titleX, TITLE_Y, titleW, TITLE_H)
            SetPlacement(timer.timeWidget, timeX, TIME_Y, TIME_W, TIME_H)
            SetPlacement(timer.trackWidget, TRACK_X, TRACK_Y, trackW, TRACK_H)
            if IsValid(timer.iconWidget) then
                SetPlacement(timer.iconWidget, ICON_X, ICON_Y, ICON_SIZE, ICON_SIZE)
            end
            ApplyTimerVisual(entry, timer)
        end
        y = y + ROW_HEIGHT + ROW_GAP
    end

    if #list == 0 then
        entry.height = 1
        SetPlacement(entry.root, entry.x, entry.y, entry.width, 1)
        if IsValid(entry.root) then pcall(function() entry.root:Show(false) end) end
    else
        entry.height = y - ROW_GAP
        SetPlacement(entry.root, entry.x, entry.y, entry.width, entry.height)
        if IsValid(entry.root) then pcall(function() entry.root:Show(true) end) end
    end
end

local function CreateRow(entry, timer)
    local row = Try(function() return entry.form:CreateChildByDesc(entry.descs.row) end)
    if not row then return false end
    pcall(function() entry.root:AddChild(row) end)
    pcall(function() row:SetName(entry.name .. "Row_" .. SafeName(timer.id)) end)
    pcall(function() row:SetPriority(1) end)
    pcall(function() row:Show(true) end)

    local rowName = entry.name .. "Row_" .. SafeName(timer.id)
    local function Part(desc, suffix, priority)
        local widget = Try(function() return entry.form:CreateChildByDesc(desc) end)
        if not widget then return nil end
        pcall(function() row:AddChild(widget) end)
        pcall(function() widget:SetName(rowName .. suffix) end)
        if priority then pcall(function() widget:SetPriority(priority) end) end
        pcall(function() widget:Show(true) end)
        return widget
    end

    local iconWidget = Part(entry.descs.icon, "Icon", 4)
    local titleWidget = Part(entry.descs.title, "Title", 5)
    local timeWidget = Part(entry.descs.time, "Time", 5)
    local track = Part(entry.descs.track, "Track", 1)
    local fills = {
        info = Part(entry.descs.fillInfo, "FillInfo", 2),
        success = Part(entry.descs.fillSuccess, "FillSuccess", 2),
        warning = Part(entry.descs.fillWarning, "FillWarning", 2),
        danger = Part(entry.descs.fillDanger, "FillDanger", 2),
    }
    if not (iconWidget and titleWidget and timeWidget and track
        and fills.info and fills.success and fills.warning and fills.danger) then
        pcall(function() row:DestroyWidget() end)
        return false
    end

    pcall(function() iconWidget:Show(false) end)
    for _, fill in pairs(fills) do
        SetPlacement(fill, TRACK_X, TRACK_Y, 1, TRACK_H)
        pcall(function() fill:Show(false) end)
    end
    SetText(titleWidget, timer.labelWide)

    timer.row = row
    timer.iconWidget = iconWidget
    timer.titleWidget = titleWidget
    timer.timeWidget = timeWidget
    timer.trackWidget = track
    timer.fills = fills
    return true
end

local function Tick(entry)
    if entry.destroyed then return end
    local now = NowMs()
    if not entry.paused then
        for _, timer in ipairs(entry.timers) do
            local last = timer.lastUpdate or now
            local dt = now - last
            if dt < 0 then dt = 0 end
            timer.remaining = math.max(0, timer.remaining - dt)
            timer.lastUpdate = now
        end
    else
        for _, timer in ipairs(entry.timers) do
            timer.lastUpdate = now
        end
    end

    local alive = {}
    local expired = {}
    for _, timer in ipairs(entry.timers) do
        if timer.remaining <= 0 then
            expired[#expired + 1] = timer
        else
            alive[#alive + 1] = timer
        end
    end
    if #expired > 0 then
        entry.timers = alive
        for _, timer in ipairs(expired) do
            entry.timersById[timer.id] = nil
            DestroyTimerRow(timer)
        end
    end

    Layout(entry)

    if #entry.timers == 0 then
        entry.tickToken = nil
    end
    for _, timer in ipairs(expired) do
        if type(timer.onExpire) == "function" then
            local info = {
                id = timer.id,
                label = timer.labelWide,
                duration = timer.duration,
                remaining = 0,
                kind = timer.kind,
            }
            local ok, err = pcall(timer.onExpire, timer.id, info)
            if not ok then
                pcall(common.LogError, ADDON_NAME, "timerbars: onExpire error: " .. tostring(err))
            end
        end
    end
end

local function EnsureTicking(entry)
    if entry.destroyed or entry.paused or entry.tickToken ~= nil or #entry.timers == 0 then
        return
    end
    local token = {}
    entry.tickToken = token
    local function Schedule()
        if entry.destroyed or entry.tickToken ~= token then return end
        local ok = pcall(common.DelayedCall, entry.tickInterval, function()
            if entry.destroyed or entry.tickToken ~= token then return end
            Tick(entry)
            if not entry.destroyed and entry.tickToken == token and #entry.timers > 0 then
                Schedule()
            elseif entry.tickToken == token then
                entry.tickToken = nil
            end
        end)
        if not ok then
            entry.tickToken = nil
            pcall(common.LogError, ADDON_NAME, "timerbars: DelayedCall failed")
        end
    end
    Schedule()
end

local function RemoveTimerInternal(entry, timer)
    if not timer then return end
    entry.timersById[timer.id] = nil
    for index = #entry.timers, 1, -1 do
        if entry.timers[index] == timer then
            table.remove(entry.timers, index)
        end
    end
    DestroyTimerRow(timer)
end

local function ResolveIcon(opts)
    if opts.icon == false then return nil, true end
    if opts.icon ~= nil then return opts.icon, true end
    if opts.spellId == false then return nil, true end
    if opts.spellId ~= nil then
        local ok, texture = pcall(function() return spellLib.GetIcon(opts.spellId) end)
        if ok then return texture, true end
        return nil, true
    end
    return nil, false
end

local UITimerBars = {}

function UITimerBars.Create(parent, name, x, y, width, opts)
    opts = opts or {}
    local form = rawget(_G, "mainForm") or Try(common.GetAddonMainForm, ADDON_NAME)
    if not form then return nil end
    local group = Try(common.GetAddonRelatedWidgetGroup, GROUP, true)
    if not group then
        pcall(common.LogError, ADDON_NAME, "timerbars: template group UIRefTimerBars not found")
        return nil
    end
    local function Desc(templateName)
        return Try(function() return group:GetWidget(templateName) end)
    end

    local descs = {
        root = Desc("TimerRoot"),
        row = Desc("TimerRow"),
        icon = Desc("TimerIcon"),
        title = Desc("TimerTitle"),
        time = Desc("TimerTime"),
        track = Desc("TimerTrack"),
        fillInfo = Desc("TimerFillInfo"),
        fillSuccess = Desc("TimerFillSuccess"),
        fillWarning = Desc("TimerFillWarning"),
        fillDanger = Desc("TimerFillDanger"),
    }
    if not (descs.root and descs.row and descs.icon and descs.title and descs.time and descs.track
        and descs.fillInfo and descs.fillSuccess and descs.fillWarning and descs.fillDanger) then
        pcall(common.LogError, ADDON_NAME, "timerbars: required templates are missing")
        return nil
    end

    local w = math.max(MIN_WIDTH, tonumber(width) or DEFAULT_WIDTH)
    local root = Try(function() return form:CreateChildByDesc(descs.root) end)
    if not root then return nil end
    if parent then pcall(function() parent:AddChild(root) end) end
    pcall(function() root:SetName(name) end)
    pcall(function() root:SetPriority(tonumber(opts.priority) or DEFAULT_PRIORITY) end)
    SetPlacement(root, x or 0, y or 0, w, 1)
    pcall(function() root:Show(true) end)

    local rootId = Try(function() return root:GetId() end)
    if not rootId then
        pcall(function() root:DestroyWidget() end)
        return nil
    end

    local entry = {
        id = rootId,
        root = root,
        form = form,
        name = name,
        x = x or 0,
        y = y or 0,
        width = w,
        height = 1,
        descs = descs,
        timers = {},
        timersById = {},
        seq = 0,
        sort = opts.sort ~= false,
        tickInterval = math.max(50, tonumber(opts.tick) or DEFAULT_TICK),
        urgentMs = math.max(0, tonumber(opts.urgent) or DEFAULT_URGENT),
        paused = false,
        tickToken = nil,
        destroyed = false,
    }
    entries[rootId] = entry
    Layout(entry)
    return root
end

function UITimerBars.AddTimer(root, opts)
    local entry = EnsureEntry(root)
    if not entry or type(opts) ~= "table" then return nil end

    entry.seq = entry.seq + 1
    local id = opts.id ~= nil and tostring(opts.id) or ("timer_" .. tostring(entry.seq))
    if opts.id == nil then
        while entry.timersById[id] do
            entry.seq = entry.seq + 1
            id = "timer_" .. tostring(entry.seq)
        end
    else
        local existing = entry.timersById[id]
        if existing then RemoveTimerInternal(entry, existing) end
    end

    local rawKind = tostring(opts.kind or "info")
    local kind = KIND_ALIASES[rawKind] or "info"
    local duration = math.max(1, tonumber(opts.duration) or tonumber(opts.time) or DEFAULT_DURATION)
    local remaining = tonumber(opts.remaining) or duration
    remaining = math.max(0, math.min(duration, remaining))
    local labelWide = ToWide(opts.label or opts.title or id)
    local icon, hasIcon = ResolveIcon(opts)

    local timer = {
        id = id,
        labelWide = labelWide,
        duration = duration,
        remaining = remaining,
        kind = kind,
        seq = entry.seq,
        lastUpdate = NowMs(),
        onExpire = type(opts.onExpire) == "function" and opts.onExpire or nil,
        icon = hasIcon and icon or nil,
        iconApplied = nil,
        iconVisible = false,
        row = nil,
        iconWidget = nil,
        titleWidget = nil,
        timeWidget = nil,
        trackWidget = nil,
        fills = nil,
        timeColor = nil,
    }

    if not CreateRow(entry, timer) then
        pcall(common.LogError, ADDON_NAME, "timerbars: failed to create row for " .. tostring(id))
        return nil
    end

    entry.timers[#entry.timers + 1] = timer
    entry.timersById[id] = timer
    Layout(entry)
    if not entry.paused then EnsureTicking(entry) end
    return id
end

function UITimerBars.UpdateTimer(root, id, opts)
    local entry = EnsureEntry(root)
    local timer = entry and entry.timersById[tostring(id)]
    if not timer or type(opts) ~= "table" then return false end

    if opts.label ~= nil or opts.title ~= nil then
        timer.labelWide = ToWide(opts.label or opts.title)
        SetText(timer.titleWidget, timer.labelWide)
    end
    if opts.kind ~= nil then
        local rawKind = tostring(opts.kind)
        timer.kind = KIND_ALIASES[rawKind] or timer.kind
    end
    if opts.duration ~= nil then
        timer.duration = math.max(1, tonumber(opts.duration) or timer.duration)
        if timer.remaining > timer.duration then timer.remaining = timer.duration end
    end
    if opts.remaining ~= nil then
        local remaining = tonumber(opts.remaining) or timer.remaining
        timer.remaining = math.max(0, math.min(timer.duration, remaining))
    end
    if opts.onExpire ~= nil then
        timer.onExpire = type(opts.onExpire) == "function" and opts.onExpire or nil
    end
    local icon, hasIcon = ResolveIcon(opts)
    if hasIcon then
        timer.icon = icon
        timer.iconApplied = nil
    end
    timer.lastUpdate = NowMs()
    Layout(entry)
    if #entry.timers > 0 and not entry.paused then EnsureTicking(entry) end
    return true
end

function UITimerBars.RemoveTimer(root, id)
    local entry = EnsureEntry(root)
    local timer = entry and entry.timersById[tostring(id)]
    if not timer then return false end
    RemoveTimerInternal(entry, timer)
    Layout(entry)
    if #entry.timers == 0 then entry.tickToken = nil end
    return true
end

function UITimerBars.Clear(root)
    local entry = EnsureEntry(root)
    if not entry then return false end
    for _, timer in ipairs(entry.timers) do
        DestroyTimerRow(timer)
    end
    entry.timers = {}
    entry.timersById = {}
    entry.tickToken = nil
    Layout(entry)
    return true
end

function UITimerBars.GetTimers(root)
    local entry = EnsureEntry(root)
    local out = {}
    if not entry then return out end
    for _, timer in ipairs(entry.timers) do
        out[#out + 1] = {
            id = timer.id,
            label = timer.labelWide,
            duration = timer.duration,
            remaining = timer.remaining,
            kind = timer.kind,
        }
    end
    return out
end

function UITimerBars.GetRemaining(root, id)
    local entry = EnsureEntry(root)
    local timer = entry and entry.timersById[tostring(id)]
    return timer and timer.remaining or nil
end

function UITimerBars.Count(root)
    local entry = EnsureEntry(root)
    return entry and #entry.timers or 0
end

function UITimerBars.SetPaused(root, paused)
    local entry = EnsureEntry(root)
    if not entry then return false end
    paused = paused == true
    local now = NowMs()
    for _, timer in ipairs(entry.timers) do
        timer.lastUpdate = now
    end
    entry.paused = paused
    if paused then
        entry.tickToken = nil
    else
        EnsureTicking(entry)
        Layout(entry)
    end
    return true
end

function UITimerBars.IsPaused(root)
    local entry = EnsureEntry(root)
    return entry ~= nil and entry.paused == true
end

function UITimerBars.Update(root)
    local entry = EnsureEntry(root)
    if not entry then return end
    Tick(entry)
    if #entry.timers > 0 and not entry.paused then EnsureTicking(entry) end
end

function UITimerBars.Refresh(root)
    local entry = EnsureEntry(root)
    if entry then Layout(entry) end
end

function UITimerBars.Destroy(root)
    local entry = EnsureEntry(root)
    if not entry then return end
    entry.destroyed = true
    entry.tickToken = nil
    for _, timer in ipairs(entry.timers) do
        DestroyTimerRow(timer)
    end
    entry.timers = {}
    entry.timersById = {}
    entries[entry.id] = nil
    if IsValid(entry.root) then
        pcall(function() entry.root:DestroyWidget() end)
    end
end

Global("UITimerBars", UITimerBars)

-- Usage:
-- local bars = UITimerBars.Create(parent, "MyTimerBars", 16, 16, 360, {
--     sort = true, tick = 100, urgent = 5000, priority = 560,
-- })
-- UITimerBars.AddTimer(bars, {
--     id = "wave",
--     label = Wide("Волна"),
--     duration = 15000,   -- ms
--     kind = "warning",   -- info | success | warning | danger
--     icon = spellLib.GetIcon(spellId), -- или icon = texture, или spellId = 12345
--     onExpire = function(id, timer) end,
-- })
-- UITimerBars.UpdateTimer(bars, "wave", { label = Wide("Новая волна"), remaining = 8000, icon = false })
-- UITimerBars.SetPaused(bars, true) / RemoveTimer / Clear / Count / Refresh / Destroy
