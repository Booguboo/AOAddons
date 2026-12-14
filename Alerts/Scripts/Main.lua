local A = AlertsAddon

local CONFIG_SECTION = "Alerts_Settings_v1"

local function LoadSettings()
    local ok, cfg = pcall(userMods.GetGlobalConfigSection, CONFIG_SECTION)
    if not ok or type(cfg) ~= "table" then
        cfg = {}
    end
    if cfg.enabled == nil then
        cfg.enabled = true
    end
    if cfg.language ~= "ru" and cfg.language ~= "en" then
        local okLocale, locale = pcall(common.GetLocale)
        cfg.language = (okLocale and locale == "ru") and "ru" or "en"
    end
    return cfg
end

function A.Save()
    local settings = A.Settings()
    if not settings then return end
    local ok, err = pcall(userMods.SetGlobalConfigSection, CONFIG_SECTION, settings)
    if not ok then
        A.Error("saving settings", err)
    end
end

local settings = LoadSettings()
A.Locale.SetLanguage(settings.language)
A.Normalize(settings)
A.Save()

A.UI.InitReactions()

local function OnReady()
    A.UI.Init()
    if A.Settings() and A.Settings().enabled and avatar.IsExist() then
        A.Configure(true)
    end
end

A.On("EVENT_AVATAR_CREATED", function()
    A.UI.Init()
    A.Configure(true)
end)

if avatar.IsExist() then
    OnReady()
end

local function OnAddonLoadState(params)
    if not params then return end
    local state = params.state
    if state ~= ADDON_STATE_UNLOADING and
        state ~= ADDON_STATE_RELOADING and
        state ~= ADDON_STATE_NOT_LOADED and
        state ~= ADDON_STATE_NOT_INITED then
        return
    end
    local ok, sysName = pcall(common.GetAddonSysName)
    if params.name == "UserAddon/Alerts" or params.name == "Alerts" or (ok and sysName and params.name == sysName) then
        pcall(common.UnRegisterEventHandler, OnAddonLoadState, "EVENT_ADDON_LOAD_STATE_CHANGED")
        A.Shutdown()
    end
end
common.RegisterEventHandler(OnAddonLoadState, "EVENT_ADDON_LOAD_STATE_CHANGED")

local logInfo = rawget(_G, "LogInfo")
if type(logInfo) == "function" then
    pcall(logInfo, "Alerts addon loaded, version " .. A.version)
end
