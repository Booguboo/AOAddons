-- BossMarkers: persistent addon settings.

local Settings = {}
local SECTION = "BossMarkers_Settings"

local state = {
    loaded = false,
    receiveCodes = true,
}

local function Log(message)
    pcall(common.LogInfo, "BossMarkers", "settings: " .. tostring(message))
end

function Settings.Load()
    local ok, cfg = pcall(userMods.GetGlobalConfigSection, SECTION)
    if ok and type(cfg) == "table" then
        state.receiveCodes = cfg.receiveCodes ~= false
    else
        state.receiveCodes = true
    end
    state.loaded = true
    return state.receiveCodes
end

function Settings.Save()
    local ok, err = pcall(userMods.SetGlobalConfigSection, SECTION, {
        receiveCodes = state.receiveCodes ~= false,
    })
    if not ok then
        Log("save failed: " .. tostring(err))
    end
    return ok
end

function Settings.GetReceiveCodes()
    if not state.loaded then
        Settings.Load()
    end
    return state.receiveCodes ~= false
end

function Settings.SetReceiveCodes(enabled)
    state.receiveCodes = enabled == true
    state.loaded = true
    Settings.Save()
    Log("receiveCodes=" .. tostring(state.receiveCodes))
end

Global("BMSettings", Settings)
