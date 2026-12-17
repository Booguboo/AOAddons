-- BossCaller: persisted notification toggles.

local Settings = {}

local CONFIG_SECTION = "BossCaller"

local function ReadConfig()
    local ok, cfg = pcall(userMods.GetGlobalConfigSection, CONFIG_SECTION)
    if not ok or type(cfg) ~= "table" then
        return {}
    end
    return cfg
end

function Settings.IsNotificationEnabled(bossId, notificationId)
    if not bossId or not notificationId then return true end
    local cfg = ReadConfig()
    local notifications = type(cfg.notifications) == "table" and cfg.notifications or nil
    local perBoss = notifications and notifications[bossId] or nil
    if type(perBoss) ~= "table" then return true end
    return perBoss[notificationId] ~= false
end

function Settings.GetFightWindowVisible()
    local cfg = ReadConfig()
    return cfg.fightWindowVisible == true
end

function Settings.SetFightWindowVisible(visible)
    local cfg = ReadConfig()
    cfg.fightWindowVisible = visible == true
    pcall(userMods.SetGlobalConfigSection, CONFIG_SECTION, cfg)
end

function Settings.SetNotificationEnabled(bossId, notificationId, enabled)
    if not bossId or not notificationId then return end
    local cfg = ReadConfig()
    local notifications = type(cfg.notifications) == "table" and cfg.notifications or {}
    local perBoss = type(notifications[bossId]) == "table" and notifications[bossId] or {}
    perBoss[notificationId] = enabled == true
    notifications[bossId] = perBoss
    cfg.notifications = notifications
    pcall(userMods.SetGlobalConfigSection, CONFIG_SECTION, cfg)
end

Global("BCSettings", Settings)
