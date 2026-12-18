-- BossMarkersV1: persistent standalone settings.

local Settings = {}
local SECTION = "BossMarkers_Settings"

local state = {
    loaded = false,
    receivePrivate = true,
    receiveParty = true,
    language = "ru",
}

local function Log(message)
    pcall(common.LogInfo, "BossMarkersV1", "settings: " .. tostring(message))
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
    local language = "ru"
    local ok, cfg = pcall(userMods.GetGlobalConfigSection, SECTION)
    if ok and type(cfg) == "table" then
        local legacyValue = cfg.receiveCodes ~= false
        receivePrivate = ResolveFlag(cfg, "receivePrivate", legacyValue)
        receiveParty = ResolveFlag(cfg, "receiveParty", legacyValue)
        if cfg.languageV1 == "ru" or cfg.languageV1 == "en" then
            language = cfg.languageV1
        end
    end
    state.receivePrivate = receivePrivate
    state.receiveParty = receiveParty
    state.language = language
    state.loaded = true
    return state.receivePrivate, state.receiveParty, state.language
end

function Settings.Save()
    local ok, err = pcall(userMods.SetGlobalConfigSection, SECTION, {
        receivePrivate = state.receivePrivate ~= false,
        receiveParty = state.receiveParty ~= false,
        language = state.language,
        languageV1 = state.language,
    })
    if not ok then
        Log("save failed: " .. tostring(err))
    end
    return ok
end

function Settings.GetReceivePrivate()
    if not state.loaded then Settings.Load() end
    return state.receivePrivate ~= false
end

function Settings.SetReceivePrivate(enabled)
    state.receivePrivate = enabled == true
    state.loaded = true
    Settings.Save()
    Log("receivePrivate=" .. tostring(state.receivePrivate))
end

function Settings.GetReceiveParty()
    if not state.loaded then Settings.Load() end
    return state.receiveParty ~= false
end

function Settings.SetReceiveParty(enabled)
    state.receiveParty = enabled == true
    state.loaded = true
    Settings.Save()
    Log("receiveParty=" .. tostring(state.receiveParty))
end

function Settings.GetLanguage()
    if not state.loaded then Settings.Load() end
    return state.language or "ru"
end

function Settings.SetLanguage(language)
    if language ~= "ru" and language ~= "en" then return end
    state.language = language
    state.loaded = true
    Settings.Save()
    Log("language=" .. tostring(language))
end

Global("BMSettings", Settings)
