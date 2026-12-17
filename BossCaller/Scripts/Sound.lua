-- BossCaller: alert sound playback.

local Common = BCCommon
local Sound = {}

local SOUND_GROUP = "BossCallerSounds"

local soundGroup = nil
local instances = {}

local function EnsureGroup()
    if soundGroup then return soundGroup end
    local ok, group = pcall(common.GetAddonRelatedSoundGroup, SOUND_GROUP, true)
    if ok and group then
        soundGroup = group
    end
    return soundGroup
end

function Sound.Play(key)
    if not key then return false end
    local soundEnabled = Common.Try(function()
        return common.IsSoundEnabled()
    end)
    if soundEnabled == false then
        return false
    end

    local sound = instances[key]
    if not sound then
        local group = EnsureGroup()
        if not group then
            Common.LogError("sound group unavailable: " .. tostring(SOUND_GROUP))
            return false
        end
        local okId, soundId = pcall(function()
            return group:GetSound(key)
        end)
        if not okId or not soundId then
            Common.LogError("sound not found: " .. tostring(key))
            return false
        end
        local okCreate, created = pcall(common.CreateSound, soundId)
        if not okCreate or not created then
            Common.LogError("CreateSound failed: " .. tostring(key))
            return false
        end
        sound = created
        instances[key] = sound
    end

    pcall(function() sound:Stop(true) end)
    pcall(function() sound:SetVolume(1) end)
    pcall(function() sound:Play() end)
    return true
end

function Sound.Reset()
    instances = {}
    soundGroup = nil
end

Global("BCSound", Sound)
