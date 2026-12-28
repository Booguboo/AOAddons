-- IrkallaFarmer: bootstrap and game event wiring.

local IF = IrkallaFarmer
local M = IF.Model
local UI = IF.UI
local U = IF.Util

local function RegisterEvent(handler, eventName)
    local ok, err = pcall(common.RegisterEventHandler, handler, eventName)
    if not ok then
        U.Log("failed to register " .. tostring(eventName) .. ": " .. tostring(err))
    end
end

local function OnAvatarCreated()
    M.OnAvatarCreated()
    UI.ResetForAvatar()
end

local function OnSecondTimer(params)
    M.OnSecond(params)
    UI.Refresh()
end

local function OnCurrencyChanged(params)
    M.OnCurrencyEvent(params)
end

local function OnQuestEvent(params)
    M.OnQuestEvent(params)
end

local function OnQuestCompleted(params)
    M.OnQuestCompleted(params)
end

local function OnUiReloaded()
    UI.Init()
end

M.Init()

RegisterEvent(OnAvatarCreated, "EVENT_AVATAR_CREATED")
RegisterEvent(OnSecondTimer, "EVENT_SECOND_TIMER")
RegisterEvent(OnCurrencyChanged, "EVENT_CURRENCY_VALUE_CHANGED")
RegisterEvent(OnCurrencyChanged, "EVENT_HIDDEN_CURRENCY_VALUE_CHANGED")
RegisterEvent(OnQuestEvent, "EVENT_QUEST_BOOK_CHANGED")
RegisterEvent(OnQuestEvent, "EVENT_QUEST_RECEIVED")
RegisterEvent(OnQuestCompleted, "EVENT_QUEST_COMPLETED")
RegisterEvent(OnQuestEvent, "EVENT_QUEST_ABANDONED")
RegisterEvent(OnQuestEvent, "EVENT_QUEST_DISCARDED")
RegisterEvent(OnQuestEvent, "EVENT_QUEST_OBJECTIVE_UPDATED")
RegisterEvent(OnQuestEvent, "EVENT_QUEST_UPDATED")
RegisterEvent(OnQuestEvent, "EVENT_QUEST_READY_TO_RETURN_CHANGED")
RegisterEvent(OnQuestEvent, "EVENT_QUEST_FAILED")
RegisterEvent(OnUiReloaded, "EVENT_UI_RELOADED")

UI.Init()

local hasAvatar = false
pcall(function() hasAvatar = avatar.IsExist() == true end)
if hasAvatar then
    M.OnAvatarCreated()
    UI.ResetForAvatar()
else
    UI.Refresh()
end
