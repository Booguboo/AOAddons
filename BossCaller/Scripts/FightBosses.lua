-- BossCaller: boss mechanics for the fight window (DBM-style boss modules).

local Core = BooAddonsCore
local Common = BCCommon
local FightBosses = {}

local function Color(r, g, b)
    return { r = r, g = g, b = b }
end

-- Mechanic description fields:
--   id, titleKey, sound     - UI/settings metadata and notification sound
--   color                   - active bar color
--   approx                  - approximate wait time (seconds) while no trigger
--   cooldown                - cooldown timer (seconds) after mechanic completes
--   duration                - active duration for one-shot/time-based mechanics
--   notifyOnly              - sound-only mechanic (no bar during fight)
--   soundOnActive           - false to suppress automatic sound on activation
local BRICHKA_MECHANICS = {
    { id = "start", titleKey = "mechStart", sound = "Tick",
      color = Color(0.45, 0.75, 1.00), duration = 3 },
    { id = "rukaki", titleKey = "mechRukaki", sound = "Tick",
      color = Color(0.35, 0.62, 1.00), notifyOnly = true, approx = 22 },
    { id = "topot", titleKey = "mechTopot", sound = "Def", soundOnActive = false,
      color = Color(1.00, 0.55, 0.15), approx = 22, cooldown = 15 },
    { id = "charoplety", titleKey = "mechCharoplety", sound = "Tick",
      color = Color(0.35, 0.85, 0.95), notifyOnly = true, approx = 40 },
    { id = "ignition", titleKey = "mechIgnition", sound = "Kick",
      color = Color(1.00, 0.28, 0.22), approx = 40, cooldown = 15 },
    { id = "mobs", titleKey = "mechMobs", sound = "Tick",
      color = Color(0.70, 0.45, 1.00), approx = 18 },
    { id = "column70", titleKey = "mechColumn70", sound = "Tick",
      color = Color(1.00, 0.82, 0.25) },
    { id = "gromily", titleKey = "mechGromily", sound = "Kick",
      color = Color(1.00, 0.65, 0.25), notifyOnly = true, approx = 30 },
    { id = "smash", titleKey = "mechSmash", sound = "Def",
      color = Color(1.00, 0.25, 0.35), approx = 30, cooldown = 15 },
    { id = "saboteur", titleKey = "mechSaboteur", sound = "Kick",
      color = Color(0.40, 0.90, 0.45), approx = 35 },
    { id = "addlater", titleKey = "mechAddlater", sound = "Kick",
      color = Color(0.75, 0.35, 1.00), duration = 12 },
    { id = "column30", titleKey = "mechColumn30", sound = "Def",
      color = Color(1.00, 0.18, 0.18) },
    { id = "crystals", titleKey = "mechCrystals", sound = "Kick",
      color = Color(0.95, 0.90, 0.30), approx = 25 },
}

local MECHANICS_BY_ID = {}
for _, mechanic in ipairs(BRICHKA_MECHANICS) do
    MECHANICS_BY_ID[mechanic.id] = mechanic
end

-- Local Brichka encounter state (reset every fight).
local B = {
    tracked = {},
    present = {},
    casts = {},
    addlater = {},
    crystalsDone = false,
    lastBossHp = nil,
}

local TRACKED_CATS = {
    rukaki = true,
    mob = true,
    saboteur = true,
    crystals = true,
}

local function ResetState()
    B.tracked = {}
    B.present = {}
    B.casts = {}
    B.addlater = {}
    B.crystalsDone = false
    B.lastBossHp = nil
end

local function ToText(value)
    if value == nil then return "" end
    if type(value) == "string" then return value end
    local ok, result = pcall(Core.FromWide, value)
    if ok and type(result) == "string" then return result end
    return ""
end

local function NormalizeText(value)
    local text = Core.Trim(value or "")
    text = text:gsub("ё", "е"):gsub("Ё", "Е")
    return text
end

local function ClassifyName(name)
    local n = NormalizeText(name)
    if n == "" then return nil end
    if n:find("Призрак рубаки", 1, true) then return "rukaki" end
    if n:find("Призрак чаропл", 1, true) then return "charoplety" end
    if n:find("Призрак громилы", 1, true) then return "gromily" end
    if n:find("Призрак диверсанта", 1, true) then return "saboteur" end
    if n:find("Триумфальная колонна", 1, true) then return "column" end
    if n:find("кристалл", 1, true) or n:find("Кристалл", 1, true) then return "crystals" end
    if n:find("бричк", 1, true) or n:find("Бричк", 1, true) then return "boss" end
    return nil
end

local function IsActionNamed(actionName, expected)
    local normalized = NormalizeText(actionName)
    return normalized == expected or normalized:find(expected, 1, true) ~= nil
end

local function IsAddlaterValue(value)
    local text = ToText(value)
    if text == "" then return false end
    return string.lower(text):find("addlater", 1, true) ~= nil
end

local function GetSpec(ctx, id)
    return ctx:GetMechanic(id)
end

local function CooldownOf(ctx, id)
    local spec = GetSpec(ctx, id)
    return (spec and tonumber(spec.cooldown)) or 0
end

local function ApproxOf(ctx, id)
    local spec = GetSpec(ctx, id)
    return (spec and tonumber(spec.approx)) or 0
end

-- Tracked HP per category (keeps dead units in the current wave as 0 HP).
local function TrackSpawn(ctx, unit)
    local cat = unit and unit.cat
    if not TRACKED_CATS[cat] then return end
    if ctx:CountUnits(cat) <= 1 then
        B.tracked[cat] = {}
    end
    if not B.tracked[cat] then
        B.tracked[cat] = {}
    end
    B.tracked[cat][unit.id] = ctx:GetUnitHp(unit.id) or 100
end

local function TrackHp(unitId, cat, percent)
    if not TRACKED_CATS[cat] then return end
    if not B.tracked[cat] then
        B.tracked[cat] = {}
    end
    B.tracked[cat][unitId] = tonumber(percent) or 0
end

local function TrackRemoved(unitId, cat)
    if not TRACKED_CATS[cat] then return end
    if B.tracked[cat] and B.tracked[cat][unitId] ~= nil then
        B.tracked[cat][unitId] = 0
    end
end

local function TrackedAverage(cat)
    local map = B.tracked[cat]
    if not map then return nil end
    local sum, count = 0, 0
    for _, hp in pairs(map) do
        sum = sum + (tonumber(hp) or 0)
        count = count + 1
    end
    if count == 0 then return nil end
    return sum / count
end

local function ClampPercent(value)
    value = tonumber(value) or 0
    if value < 0 then return 0 end
    if value > 100 then return 100 end
    return value
end

-- Notify-only mechanics (adds presence sounds).
local function UpdatePresence(ctx, cat, mechanicId, silent)
    local count = ctx:CountUnits(cat)
    if count > 0 then
        if not B.present[cat] then
            B.present[cat] = true
            ctx:Notify(mechanicId, { silent = silent == true })
        end
    elseif B.present[cat] then
        B.present[cat] = false
        if ctx:IsEnabled(mechanicId) then
            ctx:LogInfo("step off: " .. tostring(mechanicId))
        end
    end
end

-- Crystals phase: approach 75% column HP, then follow crystals HP.
local function UpdateCrystals(ctx)
    if not ctx:IsEnabled("crystals") then return end
    local crystalCount = ctx:CountUnits("crystals")
    local columnCount = ctx:CountUnits("column")
    local bar = ctx:GetBar("crystals")

    if crystalCount > 0 then
        local avg = TrackedAverage("crystals") or 100
        if not bar or bar.state ~= "cooldown" then
            ctx:SetActive("crystals", avg, { silent = false })
        end
        return
    end

    if B.crystalsDone then
        if bar then
            if bar.state == "active" then
                ctx:Complete("crystals", 0)
            elseif bar.state == "upcoming" then
                ctx:Remove("crystals")
            end
        end
        return
    end

    if columnCount > 0 then
        local columnHp = ctx:GetAverageHp("column")
        if columnHp then
            if columnHp > 75 then
                local pct = ClampPercent((100 - columnHp) / 25 * 100)
                ctx:SetUpcomingPercent("crystals", pct)
            else
                local pct = ClampPercent(columnHp / 75 * 100)
                if pct < 1 then pct = 1 end
                ctx:SetActive("crystals", pct, { silent = false })
            end
        end
        return
    end

    if bar then
        if bar.state == "active" then
            ctx:Complete("crystals", 0)
        elseif bar.state == "upcoming" then
            if ApproxOf(ctx, "crystals") > 0 then
                ctx:EnsureUpcoming("crystals", ApproxOf(ctx, "crystals"))
            end
        end
    elseif ApproxOf(ctx, "crystals") > 0 then
        ctx:EnsureUpcoming("crystals", ApproxOf(ctx, "crystals"))
    end
end

local function UpdateBossPhases(ctx, hp)
    if type(hp) ~= "number" then return end
    hp = ClampPercent(hp)
    B.lastBossHp = hp
    ctx:SetBossHpPercent(hp)

    -- Possessed carriage 70% phase (active until 40%, then progress drains).
    if ctx:IsEnabled("column70") then
        if hp > 70 then
            ctx:SetUpcomingPercent("column70", ClampPercent((100 - hp) / 30 * 100))
        elseif hp > 40 then
            ctx:SetActive("column70", ClampPercent((hp - 40) / 30 * 100), { silent = false })
        else
            if ctx:GetBar("column70") then
                ctx:Complete("column70", 0)
            end
        end
    end

    -- 30% HP phase: approach from 40% to 30%, then drain as boss dies.
    if ctx:IsEnabled("column30") then
        if hp > 40 then
            ctx:SetUpcomingPercent("column30", 0)
        elseif hp > 30 then
            ctx:SetUpcomingPercent("column30", ClampPercent((40 - hp) / 10 * 100))
        elseif hp > 0 then
            ctx:SetActive("column30", ClampPercent(hp / 30 * 100), { silent = false })
        else
            if ctx:GetBar("column30") then
                ctx:Complete("column30", 0)
            end
        end
    end
end

local function SyncTopot(ctx, allowCreate)
    if not ctx:IsEnabled("topot") then return end
    local count = ctx:CountUnits("rukaki")
    local bar = ctx:GetBar("topot")
    local spec = GetSpec(ctx, "topot")

    if count > 0 then
        local avg = TrackedAverage("rukaki")
        if avg == nil then avg = ctx:GetAverageHp("rukaki") or 100 end
        if not bar then
            if allowCreate then
                ctx:SetActive("topot", avg, { silent = true })
            end
        elseif bar.state == "upcoming" or bar.state == "active" then
            ctx:SetActive("topot", avg, { silent = true })
        end
        return
    end

    if bar and bar.state == "active" then
        ctx:Complete("topot", 0)
    end
end

local function SyncMobHpBar(ctx, id, cat)
    if not ctx:IsEnabled(id) then return end
    local count = ctx:CountUnits(cat)
    local bar = ctx:GetBar(id)
    local spec = GetSpec(ctx, id)
    local approx = ApproxOf(ctx, id)

    if count > 0 then
        local avg = TrackedAverage(cat)
        if avg == nil then avg = ctx:GetAverageHp(cat) or 100 end
        if not bar or bar.state == "upcoming" or bar.state == "active" then
            ctx:SetActive(id, avg, { silent = false })
        end
        return
    end

    if not bar then
        if approx > 0 then ctx:EnsureUpcoming(id, approx) end
    elseif bar.state == "active" then
        ctx:Complete(id, spec and spec.cooldown or 0)
    elseif bar.state == "upcoming" then
        if approx > 0 then ctx:EnsureUpcoming(id, approx) end
    end
end

local function CancelCast(ctx, key, completeCooldown)
    local cast = B.casts[key]
    if not cast then return end
    if cast.midToken then ctx:Cancel(cast.midToken) end
    if cast.endToken then ctx:Cancel(cast.endToken) end
    B.casts[key] = nil
    if completeCooldown then
        ctx:Complete(key, CooldownOf(ctx, key))
    end
end

local function IsDuplicateCast(ctx, cast, casterId, remainingMs)
    if not cast or cast.casterId ~= casterId then return false end
    local now = ctx:NowMs()
    if not cast.endAt or not now then return false end
    return math.abs(cast.endAt - (now + remainingMs)) < 300
end

local function OnCastStart(ctx, unit, actionName, duration, progress)
    if not ctx:IsProfileActive() or not unit then return end
    local cat = unit.cat
    duration = tonumber(duration) or 0
    progress = tonumber(progress) or 0
    local remaining = duration - progress
    if remaining < 0 then remaining = 0 end
    local now = ctx:NowMs()
    local endAt = now and (now + remaining) or nil

    if cat == "rukaki" and IsActionNamed(actionName, "Сокрушительный топот") then
        local cast = B.casts.topot
        if IsDuplicateCast(ctx, cast, unit.id, remaining) then return end
        if cast then
            if cast.midToken then ctx:Cancel(cast.midToken) end
            if cast.endToken then ctx:Cancel(cast.endToken) end
        end
        cast = { casterId = unit.id, endAt = endAt }
        B.casts.topot = cast
        SyncTopot(ctx, true)

        local midDelay = duration / 2 - progress
        if midDelay < 0 then midDelay = 0 end
        cast.midToken = ctx:Schedule(midDelay, function()
            if B.casts.topot ~= cast or not ctx:IsProfileActive() then return end
            if ctx:IsEnabled("topot") then
                ctx:PlaySound("topot")
            end
        end)
        cast.endToken = ctx:Schedule(remaining + 250, function()
            if B.casts.topot ~= cast then return end
            B.casts.topot = nil
            if ctx:GetBar("topot") then
                ctx:Complete("topot", CooldownOf(ctx, "topot"))
            end
        end)
    elseif cat == "gromily" and IsActionNamed(actionName, "Размашистый удар") then
        local cast = B.casts.smash
        if IsDuplicateCast(ctx, cast, unit.id, remaining) then return end
        if cast then
            if cast.midToken then ctx:Cancel(cast.midToken) end
            if cast.endToken then ctx:Cancel(cast.endToken) end
        end
        cast = { casterId = unit.id, endAt = endAt }
        B.casts.smash = cast
        local bar = ctx:GetBar("smash")
        local wasActive = bar and bar.state == "active"
        ctx:SetActive("smash", 100, {
            durationSec = remaining / 1000,
            expireCooldown = CooldownOf(ctx, "smash"),
            silent = wasActive,
        })
        if wasActive then ctx:PlaySound("smash") end
        cast.endToken = ctx:Schedule(remaining + 250, function()
            if B.casts.smash ~= cast then return end
            B.casts.smash = nil
            if ctx:GetBar("smash") then
                ctx:Complete("smash", CooldownOf(ctx, "smash"))
            end
        end)
    elseif cat == "charoplety" and IsActionNamed(actionName, "Воспламенение") then
        local cast = B.casts.ignition
        if IsDuplicateCast(ctx, cast, unit.id, remaining) then return end
        if cast then
            if cast.midToken then ctx:Cancel(cast.midToken) end
            if cast.endToken then ctx:Cancel(cast.endToken) end
        end
        cast = { casterId = unit.id, endAt = endAt }
        B.casts.ignition = cast
        local bar = ctx:GetBar("ignition")
        local wasActive = bar and bar.state == "active"
        ctx:SetActive("ignition", 100, {
            durationSec = remaining / 1000,
            expireCooldown = CooldownOf(ctx, "ignition"),
            silent = wasActive,
        })
        if wasActive then ctx:PlaySound("ignition") end
        cast.endToken = ctx:Schedule(remaining + 250, function()
            if B.casts.ignition ~= cast then return end
            B.casts.ignition = nil
            if ctx:GetBar("ignition") then
                ctx:Complete("ignition", CooldownOf(ctx, "ignition"))
            end
        end)
    end
end

local function OnCastFinish(ctx, unit, actionName)
    if not ctx:IsProfileActive() or not unit then return end
    local cat = unit.cat
    if cat == "rukaki" and B.casts.topot and B.casts.topot.casterId == unit.id then
        CancelCast(ctx, "topot", true)
    elseif cat == "gromily" and B.casts.smash and B.casts.smash.casterId == unit.id then
        CancelCast(ctx, "smash", true)
    elseif cat == "charoplety" and B.casts.ignition and B.casts.ignition.casterId == unit.id then
        CancelCast(ctx, "ignition", true)
    end
end

local function OnUnitSpawned(ctx, unit, opts)
    if not ctx:IsProfileActive() or not unit then return end
    local silent = opts and opts.initial == true
    local cat = unit.cat

    TrackSpawn(ctx, unit)

    if cat == "rukaki" then
        UpdatePresence(ctx, "rukaki", "rukaki", silent)
        SyncTopot(ctx, true)
    elseif cat == "charoplety" then
        UpdatePresence(ctx, "charoplety", "charoplety", silent)
    elseif cat == "gromily" then
        UpdatePresence(ctx, "gromily", "gromily", silent)
    elseif cat == "saboteur" then
        SyncMobHpBar(ctx, "saboteur", "saboteur")
    elseif cat == "crystals" then
        if ctx:CountUnits("crystals") <= 1 then
            B.crystalsDone = false
        end
        UpdateCrystals(ctx)
    elseif cat == "mob" then
        SyncMobHpBar(ctx, "mobs", "mob")
    elseif cat == "column" then
        B.crystalsDone = false
        UpdateCrystals(ctx)
    elseif cat == "boss" then
        local hp = unit.hpPercent or ctx:GetUnitHp(unit.id)
        if hp then UpdateBossPhases(ctx, hp) end
    end
end

local function OnUnitRemoved(ctx, unit)
    if not ctx:IsProfileActive() or not unit then return end
    local cat = unit.cat
    TrackRemoved(unit.id, cat)

    if cat == "rukaki" then
        local cast = B.casts.topot
        if cast and cast.casterId == unit.id then
            CancelCast(ctx, "topot", ctx:CountUnits("rukaki") == 0)
        end
        UpdatePresence(ctx, "rukaki", "rukaki", true)
        SyncTopot(ctx, false)
    elseif cat == "charoplety" then
        local cast = B.casts.ignition
        if cast and cast.casterId == unit.id then
            CancelCast(ctx, "ignition", true)
        end
        UpdatePresence(ctx, "charoplety", "charoplety", true)
    elseif cat == "gromily" then
        local cast = B.casts.smash
        if cast and cast.casterId == unit.id then
            CancelCast(ctx, "smash", true)
        end
        UpdatePresence(ctx, "gromily", "gromily", true)
    elseif cat == "saboteur" then
        SyncMobHpBar(ctx, "saboteur", "saboteur")
    elseif cat == "crystals" then
        if ctx:CountUnits("crystals") == 0 then
            B.crystalsDone = true
        end
        UpdateCrystals(ctx)
    elseif cat == "mob" then
        SyncMobHpBar(ctx, "mobs", "mob")
    elseif cat == "column" then
        UpdateCrystals(ctx)
    end
end

local function OnUnitHealth(ctx, unit, percent)
    if not ctx:IsProfileActive() or not unit then return end
    local cat = unit.cat
    percent = tonumber(percent)
    if not percent then return end

    if cat == "boss" then
        UpdateBossPhases(ctx, percent)
    elseif cat == "column" then
        UpdateCrystals(ctx)
    elseif TRACKED_CATS[cat] then
        TrackHp(unit.id, cat, percent)
        if cat == "rukaki" then
            SyncTopot(ctx, false)
        elseif cat == "saboteur" then
            SyncMobHpBar(ctx, "saboteur", "saboteur")
        elseif cat == "mob" then
            SyncMobHpBar(ctx, "mobs", "mob")
        elseif cat == "crystals" then
            UpdateCrystals(ctx)
        end
    end
end

local function OnBuffAdded(ctx, params)
    if type(params) ~= "table" then return end
    if not (IsAddlaterValue(params.buffName) or IsAddlaterValue(params.sysName)) then
        return
    end
    local id = params.objectId
    if id == nil then return end
    ctx:TryActivateProfile()
    B.addlater[id] = true
    if not ctx:IsProfileActive() or not ctx:IsEnabled("addlater") then return end
    local spec = GetSpec(ctx, "addlater")
    ctx:SetActive("addlater", 100, {
        durationSec = spec and spec.duration or 12,
        expireCooldown = 0,
    })
end

local function OnBuffRemoved(ctx, params)
    if type(params) ~= "table" then return end
    if not (IsAddlaterValue(params.buffName) or IsAddlaterValue(params.sysName)) then
        return
    end
    local id = params.objectId
    if id ~= nil then
        B.addlater[id] = nil
    end
    if next(B.addlater) == nil then
        ctx:Remove("addlater")
    end
end

local function OnFightStart(ctx)
    ResetState()

    if ctx:IsEnabled("start") then
        local spec = GetSpec(ctx, "start")
        ctx:SetActive("start", 100, {
            durationSec = spec and spec.duration or 3,
            expireCooldown = 0,
        })
    end

    for _, id in ipairs({ "topot", "ignition", "smash", "mobs", "saboteur", "crystals" }) do
        local approx = ApproxOf(ctx, id)
        if approx > 0 then
            ctx:EnsureUpcoming(id, approx)
        end
    end

    if ctx:IsEnabled("column70") then
        ctx:SetUpcomingPercent("column70", 0)
    end
    if ctx:IsEnabled("column30") then
        ctx:SetUpcomingPercent("column30", 0)
    end

    -- Pick up an already active #ADDLATER debuff from the avatar.
    local avatarId = ctx:GetAvatarId()
    if avatarId then
        pcall(function()
            local buffs = object.GetBuffsInfo(avatarId, true, false)
            if type(buffs) == "table" then
                for _, info in pairs(buffs) do
                    if type(info) == "table" and IsAddlaterValue(info.name) then
                        B.addlater[avatarId] = true
                    end
                end
            end
        end)
    end
    if next(B.addlater) ~= nil and ctx:IsEnabled("addlater") then
        local spec = GetSpec(ctx, "addlater")
        ctx:SetActive("addlater", 100, {
            durationSec = spec and spec.duration or 12,
            expireCooldown = 0,
        })
    end
end

local function OnFightEnd(ctx)
    ResetState()
end

local function OnTick(ctx)
    if not ctx:IsProfileActive() then return end
    SyncTopot(ctx, false)
    SyncMobHpBar(ctx, "mobs", "mob")
    SyncMobHpBar(ctx, "saboteur", "saboteur")
    UpdateCrystals(ctx)
    local hp = ctx:GetBossHpPercent()
    if hp and hp ~= B.lastBossHp then
        UpdateBossPhases(ctx, hp)
    end
end

FightBosses.bosses = {
    sadrok_brichka = {
        id = "sadrok_brichka",
        mechanics = BRICHKA_MECHANICS,
        classify = ClassifyName,
        OnFightStart = OnFightStart,
        OnFightEnd = OnFightEnd,
        OnUnitSpawned = OnUnitSpawned,
        OnUnitRemoved = OnUnitRemoved,
        OnUnitHealth = OnUnitHealth,
        OnCastStart = OnCastStart,
        OnCastFinish = OnCastFinish,
        OnBuffAdded = OnBuffAdded,
        OnBuffRemoved = OnBuffRemoved,
        OnTick = OnTick,
    },
}

function FightBosses.GetBoss(bossId)
    return bossId and FightBosses.bosses[bossId] or nil
end

function FightBosses.GetMechanics(bossId)
    local boss = FightBosses.GetBoss(bossId)
    return boss and boss.mechanics or nil
end

function FightBosses.GetMechanic(bossId, mechanicId)
    local mechanics = FightBosses.GetMechanics(bossId)
    if not mechanics then return nil end
    for _, mechanic in ipairs(mechanics) do
        if mechanic.id == mechanicId then return mechanic end
    end
    return nil
end

function FightBosses.ListBosses()
    local list = {}
    for _, boss in pairs(FightBosses.bosses) do
        list[#list + 1] = boss
    end
    return list
end

Global("BCFightBosses", FightBosses)
