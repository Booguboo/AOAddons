-- DragonRelicAuction
-- Button widget helpers, auction window attachment and visibility.

local DRA = DRA
local State = DRA.State
local Log = DRA.Log
local Utils = DRA.Utils
local Config = DRA.Config

local UI = {}

function UI.SetButtonLabel(text)
	if not State.button then return end
	State.button:SetVal("button_label", Utils.ToWS(text))
end

function UI.FlashLabel(text, ticks)
	UI.SetButtonLabel(text)
	State.labelResetTicks = ticks or 5
end

function UI.SetButtonEnabled(enabled)
	if State.button and State.button.Enable then
		State.button:Enable(enabled)
	end
end

function UI.IsDragging()
	return DnD and DnD.IsDragging and DnD.IsDragging() or false
end

local function FindAuctionMain()
	local ctx = common.GetAddonMainForm("ContextAuction")
	if not ctx then return nil end
	local main = ctx:GetChildUnchecked("Main", false)
	if not main and ctx.GetChildChecked then
		main = ctx:GetChildChecked("Main", true)
	end
	return main
end

local function SetupButtonDnD()
	if State.dndInited or not State.button or not State.auctionMain then return end
	if not (DnD and DnD.Init) then return end
	local rawButton = State.button.GetRaw and State.button:GetRaw() or State.button
	-- true, true: use saved config and keep the button inside the auction window.
	DnD.Init(rawButton, rawButton, true, true)
	State.dndInited = true
	Log("DRA: DnD initialized for button")
end

local function AttachButton()
	if State.auctionMain then return true end
	local main = FindAuctionMain()
	if not main or not State.button then return false end
	State.auctionMain = main
	-- main is a raw engine widget from ContextAuction, while button is a
	-- WidgetCore TWidget wrapper owned by this addon. Raw AddChild needs the
	-- underlying raw widget, not the Lua wrapper table.
	local rawButton = State.button.GetRaw and State.button:GetRaw() or State.button
	main:AddChild(rawButton)
	main:SetOnShowNotification(true)
	State.button:Show(false)
	State.lastAuctionVisible = false
	Log("DRA: button attached to ContextAuction.Main")
	SetupButtonDnD()
	return true
end

local function UpdateButtonVisibility(visible)
	if not State.button then return end
	State.button:Show(visible and true or false)
end

function UI.EnsureAttached()
	if not State.auctionMain then
		if AttachButton() then
			State.lastAuctionVisible = State.auctionMain:IsVisible() and true or false
			UpdateButtonVisibility(State.lastAuctionVisible)
		end
		return
	end

	local visible = State.auctionMain:IsVisible() and true or false
	if visible ~= State.lastAuctionVisible then
		State.lastAuctionVisible = visible
		UpdateButtonVisibility(visible)
	end
end

function UI.OnAuctionVisible(params)
	if not params or not params.widget then return end
	local widget = params.widget
	if params.addonName ~= "ContextAuction" and widget ~= State.auctionMain then return end
	local name = widget.GetName and widget:GetName() or ""
	if name ~= "Main" and widget ~= State.auctionMain then return end

	if not State.auctionMain then AttachButton() end
	if not State.auctionMain then return end

	local visible = widget:IsVisible() and true or false
	if visible == State.lastAuctionVisible then return end
	State.lastAuctionVisible = visible
	UpdateButtonVisibility(visible)
end

function UI.Init(mainForm)
	State.button = mainForm:GetChildChecked("AuctionButton", false)
	UI.SetButtonLabel(Config.DEFAULT_LABEL)
	UI.SetButtonEnabled(true)

	AttachButton()
	if State.auctionMain then
		State.lastAuctionVisible = State.auctionMain:IsVisible() and true or false
		UpdateButtonVisibility(State.lastAuctionVisible)
	else
		UpdateButtonVisibility(false)
	end
end

DRA.UI = UI
