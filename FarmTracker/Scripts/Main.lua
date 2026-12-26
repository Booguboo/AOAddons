-- FarmTracker: bootstrap and game event wiring.

local FT = FarmTracker
local T = FT.Tracker
local UI = FT.UI
local U = FT.Util

local function RegisterEvent(handler, eventName, filter)
    local ok, err = pcall(common.RegisterEventHandler, handler, eventName, filter)
    if not ok then
        U.Log("failed to register " .. tostring(eventName) .. ": " .. tostring(err))
    end
end

local function OnAvatarCreated()
    T.OnAvatarCreated()
end

local function OnSecondTimer(params)
    T.OnSecondTimer(params)
end

local function OnCurrencyChanged(params)
    T.OnCurrencyChanged(params)
end

local function OnClientMessage(params)
    T.OnClientMessage(params)
end

local function OnChatMessage(params)
    T.OnChatMessage(params)
end

local function OnAvatarItemTaken(params)
    T.OnAvatarItemTaken(params)
end

local function OnLootBagEvent(params)
    T.OnLootBagEvent(params)
end

local function OnUiReloaded()
    UI.Init()
end

T.Init()

RegisterEvent(OnAvatarCreated, "EVENT_AVATAR_CREATED")
RegisterEvent(OnSecondTimer, "EVENT_SECOND_TIMER")
RegisterEvent(OnCurrencyChanged, "EVENT_CURRENCY_VALUE_CHANGED")
RegisterEvent(OnCurrencyChanged, "EVENT_HIDDEN_CURRENCY_VALUE_CHANGED")
RegisterEvent(OnClientMessage, "EVENT_CLIENT_MESSAGE")
RegisterEvent(OnChatMessage, "EVENT_CHAT_MESSAGE")
RegisterEvent(OnAvatarItemTaken, "EVENT_AVATAR_ITEM_TAKEN")
RegisterEvent(OnLootBagEvent, "EVENT_LOOT_BAG_APPEARED")
RegisterEvent(OnLootBagEvent, "EVENT_LOOT_BAG_CHANGED")
RegisterEvent(OnLootBagEvent, "EVENT_LOOT_BAG_SELECTED")
RegisterEvent(OnLootBagEvent, "EVENT_LOOT_BAG_OPEN_STATE_CHANGED")
RegisterEvent(OnUiReloaded, "EVENT_UI_RELOADED")

UI.Init()

local hasAvatar = false
pcall(function() hasAvatar = avatar.IsExist() == true end)
if hasAvatar then
    T.OnAvatarCreated()
else
    UI.Refresh()
end
