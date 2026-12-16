-- BossMarkers: persistent addon settings.

local Settings = {}
local SECTION = "BossMarkers_Settings"

local state = {
    loaded = false,
    receivePrivate = true,
    receiveParty = true,
}

local function Log(message)
    pcall(common.LogInfo, "BossMarkers", "settings: " .. tostring(message))
end

local function ResolveFlag(cfg, key, legacyValue)
    if type(cfg[key]) == "boolean" then
        return cfg[key]
    end
    return legacyValue
end

function Settings.Load()
    local receivePrivate = true
    local receiveParty = true
    local ok, cfg = pcall(userMods.GetGlobalConfigSection, SECTION)
    if ok and type(cfg) == "table" then
        local legacyValue = cfg.receiveCodes ~= false
        receivePrivate = ResolveFlag(cfg, "receivePrivate", legacyValue)
        receiveParty = ResolveFlag(cfg, "receiveParty", legacyValue)
    end
    state.receivePrivate = receivePrivate
    state.receiveParty = receiveParty
    state.loaded = true
    return state.receivePrivate, state.receiveParty
end

function Settings.Save()
    local ok, err = pcall(userMods.SetGlobalConfigSection, SECTION, {
        receivePrivate = state.receivePrivate ~= false,
        receiveParty = state.receiveParty ~= false,
    })
    if not ok then
        Log("save failed: " .. tostring(err))
    end
    return ok
end

function Settings.GetReceivePrivate()
    if not state.loaded then
        Settings.Load()
    end
    return state.receivePrivate ~= false
end

function Settings.SetReceivePrivate(enabled)
    state.receivePrivate = enabled == true
    state.loaded = true
    Settings.Save()
    Log("receivePrivate=" .. tostring(state.receivePrivate))
end

function Settings.GetReceiveParty()
    if not state.loaded then
        Settings.Load()
    end
    return state.receiveParty ~= false
end

function Settings.SetReceiveParty(enabled)
    state.receiveParty = enabled == true
    state.loaded = true
    Settings.Save()
    Log("receiveParty=" .. tostring(state.receiveParty))
end

Global("BMSettings", Settings)
