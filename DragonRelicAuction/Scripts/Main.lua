-- DragonRelicAuction
-- Adds one button to the auction window. Pressing it:
--   1) finds every dragon relic in the inventory;
--   2) finds the minimum buyout price for each unique last word using mask *Word*
--      (only the first page is scanned because results are sorted by buyout);
--   3) lists every relic at (min price - 1 gold).
-- Minimum prices are cached per last word inside a single run so shared words
-- are scanned only once. A new button press clears the cache and scans again.

Global("DRA", {})

local function DLog(msg)
	if LogInfo then LogInfo(msg) end
end

DLog("DRA: Main.lua loaded")

local DEFAULT_LABEL = "DO"
local ONE_GOLD = 10000
local MAX_AUCTION_PRICE = 999999999999
local SEARCH_RETRY_TIMEOUT_MS = 5000
local SEARCH_MAX_RETRIES = 3

--------------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------------
local function ToStr(v)
	if v == nil then return "" end
	if type(v) == "string" then return v end
	if common and common.GetApiType and common.GetApiType(v) == "WString" then
		return userMods.FromWString(v)
	end
	return tostring(v)
end

local function ToWS(s)
	if s == nil then return userMods.ToWString("") end
	if common and common.GetApiType and common.GetApiType(s) == "WString" then return s end
	return userMods.ToWString(tostring(s))
end

local function Trim(s)
	s = string.gsub(s or "", "^%s+", "")
	s = string.gsub(s, "%s+$", "")
	return s
end

local function LowerStr(s)
	local ok, res = pcall(string.lower, s or "")
	if ok and res then return res end
	return s or ""
end

local function IsSuccessResult(sysResult)
	local s = LowerStr(ToStr(sysResult))
	return string.find(s, "_success", 1, true) ~= nil
end

local function NowMs()
	if common and common.GetLocalDateTimeMs then
		local ok, v = pcall(common.GetLocalDateTimeMs)
		if ok and v then return v end
	end
	return 0
end

local function ExtractSearchName(name)
	local s = Trim(ToStr(name))
	local last = string.match(s, "(%S+)%s*$")
	return last or s
end

local function IsDragonRelic(itemId)
	if not itemId or not itemLib or not itemLib.GetQuality then return false end
	local q = itemLib.GetQuality(itemId)
	if type(q) == "table" and q.quality == ITEM_QUALITY_DRAGON then return true end
	if q == ITEM_QUALITY_DRAGON then return true end
	return false
end

local function FormatMoney(amount)
	if not amount or amount <= 0 then return "0c" end
	amount = math.floor(tonumber(amount) + 0.5)
	local g = math.floor(amount / 10000)
	local s = math.floor((amount - g * 10000) / 100)
	local c = amount - g * 10000 - s * 100
	local out = ""
	if g > 0 then out = out .. tostring(g) .. "g " end
	if s > 0 or g > 0 then out = out .. tostring(s) .. "s " end
	out = out .. tostring(c) .. "c"
	return out
end

--------------------------------------------------------------------------------
-- State
--------------------------------------------------------------------------------
local button = nil
local auctionMain = nil
local lastAuctionVisible = false

local running = false
local phase = "" -- "scan" or "create"
local labelResetTicks = 0

local relics = {}
local priceCache = {}

local scanQueue = {}
local scanIndex = 0
local currentSearch = nil
local waitingSearch = false
local searchSent = false

local postQueue = {}
local postIndex = 0
local waitingCreate = false
local pendingCreate = false
local currentPost = nil

local createdCount = 0
local failedCount = 0
local skippedCount = 0

--------------------------------------------------------------------------------
-- Button helpers
--------------------------------------------------------------------------------
local function SetButtonLabel(text)
	if not button then return end
	button:SetVal("button_label", ToWS(text))
end

local function FlashLabel(text, ticks)
	SetButtonLabel(text)
	labelResetTicks = ticks or 5
end

local function SetButtonEnabled(enabled)
	if button and button.Enable then
		button:Enable(enabled)
	end
end

--------------------------------------------------------------------------------
-- Relic collection
--------------------------------------------------------------------------------
local function CollectRelics()
	local list = {}
	local raw = containerLib.GetItems(ITEM_CONT_INVENTORY) or {}
	for _, itemId in pairs(raw) do
		if itemId and IsDragonRelic(itemId) then
			local canCreate = true
			if itemLib.CanCreateAuction then
				canCreate = itemLib.CanCreateAuction(itemId) and true or false
			end
			if canCreate then
				local info = itemLib.GetItemInfo and itemLib.GetItemInfo(itemId) or nil
				local name = info and info.name and ToStr(info.name) or ""
				name = Trim(name)
				local word = ExtractSearchName(name)
				if word ~= "" then
					local stack = itemLib.GetStackInfo and itemLib.GetStackInfo(itemId) or nil
					local count = (stack and stack.count) or 1
					if count < 1 then count = 1 end
					list[#list + 1] = {
						itemId = itemId,
						name = name,
						word = word,
						key = LowerStr(word),
						count = count,
					}
					DLog("DRA: relic itemId=" .. tostring(itemId) .. " name=[" .. name .. "] word=[" .. word .. "] count=" .. tostring(count))
				end
			end
		end
	end
	DLog("DRA: collected relics=" .. tostring(#list))
	return list
end

local function BuildScanQueue()
	scanQueue = {}
	local seen = {}
	for _, it in ipairs(relics) do
		if not seen[it.key] then
			seen[it.key] = true
			scanQueue[#scanQueue + 1] = { key = it.key, word = it.word, raw = false }
		end
	end
	DLog("DRA: unique words=" .. tostring(#scanQueue))
end

--------------------------------------------------------------------------------
-- Search
--------------------------------------------------------------------------------
local function TrySendSearch(force)
	if not currentSearch then return false end
	if not force and (
		(auction.IsSearchInProgress and auction.IsSearchInProgress())
		or (auction.IsCreationInProgress and auction.IsCreationInProgress())
	) then
		if not currentSearch.busySinceMs or currentSearch.busySinceMs == 0 then
			currentSearch.busySinceMs = NowMs()
		end
		return false
	end
	currentSearch.busySinceMs = nil

	local word = currentSearch.word
	local page = currentSearch.page or 1
	local candidate = currentSearch.raw and word or ("*" .. word .. "*")
	local ws = ToWS(candidate)
	if (not currentSearch.raw) and auction.IsSearchNameValid and not auction.IsSearchNameValid(ws) then
		DLog("DRA: invalid mask, fallback to raw word=[" .. word .. "]")
		currentSearch.raw = true
		candidate = word
		ws = ToWS(candidate)
	end

	local filter = { name = ws }
	currentSearch.retries = (currentSearch.retries or 0) + 1
	currentSearch.lastAttemptMs = NowMs()
	DLog("DRA: auction.Search word=[" .. word .. "] mask=[" .. candidate .. "] page=" .. tostring(page))
	auction.Search(filter, AUCTION_ORDERFIELD_BUYOUT, true, page)
	searchSent = true
	return true
end

local function EvaluateAuctions()
	local lots = 0
	local minUnit = nil
	local auctions = (auction.GetAuctions and auction.GetAuctions()) or {}
	for _, auctionId in pairs(auctions) do
		lots = lots + 1
		local a = auction.GetAuctionInfo and auction.GetAuctionInfo(auctionId) or nil
		if a and a.buyoutPrice and a.buyoutPrice > 0 then
			local stack = (itemLib.GetStackInfo and itemLib.GetStackInfo(a.itemId)) or nil
			local count = (stack and stack.count) or 1
			if count < 1 then count = 1 end
			local unit = a.buyoutPrice / count
			if (not minUnit) or unit < minUnit then minUnit = unit end
		end
	end
	return lots, minUnit
end

--------------------------------------------------------------------------------
-- Creation queue
--------------------------------------------------------------------------------
-- Stage 3: list every dragon relic currently in the bag.
-- Each relic uses the cached minimum price for its own last word.
local function BuildPostQueue()
	postQueue = {}
	local bagRelics = CollectRelics()
	DLog("DRA: STAGE 3 list bag relics=" .. tostring(#bagRelics))
	for _, it in ipairs(bagRelics) do
		local minPrice = priceCache[it.key]
		if minPrice then
			local unitPrice = math.floor(minPrice - ONE_GOLD)
			if unitPrice < 1 then
				skippedCount = skippedCount + 1
				DLog("DRA: skip item=[" .. it.name .. "] min=" .. tostring(minPrice) .. " (price-1g <= 0)")
			else
				local total = unitPrice * it.count
				if total > MAX_AUCTION_PRICE then
					skippedCount = skippedCount + 1
					DLog("DRA: skip item=[" .. it.name .. "] total too large=" .. tostring(total))
				else
					postQueue[#postQueue + 1] = {
						itemId = it.itemId,
						name = it.name,
						word = it.word,
						count = it.count,
						unitPrice = unitPrice,
						totalPrice = total,
					}
					DLog("DRA: price item=[" .. it.name .. "] word=[" .. it.word .. "] minWord=" .. FormatMoney(minPrice) .. " list=" .. FormatMoney(total))
				end
			end
		else
			skippedCount = skippedCount + 1
			DLog("DRA: skip item=[" .. it.name .. "] no min price for word=[" .. it.word .. "]")
		end
	end
	DLog("DRA: postQueue=" .. tostring(#postQueue) .. " skipped=" .. tostring(skippedCount))
end

local function FinishRun()
	running = false
	phase = ""
	waitingSearch = false
	searchSent = false
	currentSearch = nil
	waitingCreate = false
	pendingCreate = false
	currentPost = nil
	SetButtonEnabled(true)

	DLog("DRA: finish created=" .. tostring(createdCount) .. " failed=" .. tostring(failedCount) .. " skipped=" .. tostring(skippedCount))
	SetButtonLabel(DEFAULT_LABEL)
end

local function StartNextCreate()
	if not running or phase ~= "create" or waitingCreate then return end
	while true do
		if auction.IsCreationInProgress and auction.IsCreationInProgress() then
			pendingCreate = true
			DLog("DRA: creation busy, waiting...")
			return
		end
		postIndex = postIndex + 1
		local it = postQueue[postIndex]
		if not it then
			FinishRun()
			return
		end
		if auction.CanCreateForItem and not auction.CanCreateForItem(it.itemId) then
			skippedCount = skippedCount + 1
			DLog("DRA: skip at create item=[" .. it.name .. "] CanCreateForItem=false")
		else
			waitingCreate = true
			pendingCreate = false
			currentPost = it
			DLog("DRA: CreateForItem item=[" .. it.name .. "] unit=" .. FormatMoney(it.unitPrice) .. " total=" .. FormatMoney(it.totalPrice) .. " count=" .. tostring(it.count))
			auction.CreateForItem(it.itemId, it.totalPrice, it.totalPrice, AUCTION_CREATETIME_HOURS24)
			return
		end
	end
end

local function StartNextScan()
	if not running or phase ~= "scan" or waitingSearch then return end
	scanIndex = scanIndex + 1
	local entry = scanQueue[scanIndex]
	if not entry then
		phase = "create"
		BuildPostQueue()
		StartNextCreate()
		return
	end
	currentSearch = entry
	currentSearch.page = 1
	currentSearch.minUnit = nil
	currentSearch.totalLots = 0
	currentSearch.retries = 0
	currentSearch.lastAttemptMs = 0
	currentSearch.notBeforeMs = 0
	currentSearch.busySinceMs = 0
	waitingSearch = true
	searchSent = false
	if not TrySendSearch() then
		DLog("DRA: auction search busy, waiting for word=[" .. currentSearch.word .. "]")
	end
end

--------------------------------------------------------------------------------
-- Auction events
--------------------------------------------------------------------------------
local function OnAuctionSearchResult(params)
	if not running or phase ~= "scan" or not waitingSearch or not currentSearch or not searchSent then return end
	-- The client emits intermediate SEARCH_RESULT events while a new search is
	-- still running (often carrying data from the previous page). Only the
	-- final event, when the search is no longer in progress, is our result.
	if auction.IsSearchInProgress and auction.IsSearchInProgress() then
		return
	end
	local sysResult = params and params.sysResult and ToStr(params.sysResult) or ""
	local actualPage = (auction.GetAuctionsPage and auction.GetAuctionsPage()) or 0
	local wantedPage = currentSearch.page or 1
	if actualPage ~= 0 and actualPage ~= wantedPage then
		return
	end
	DLog("DRA: search result word=[" .. currentSearch.word .. "] raw=" .. tostring(currentSearch.raw) .. " page=" .. tostring(wantedPage) .. " sysResult=[" .. sysResult .. "]")

	if sysResult ~= "" and not IsSuccessResult(sysResult) then
		if not currentSearch.raw then
			currentSearch.raw = true
			currentSearch.page = 1
			currentSearch.minUnit = nil
			currentSearch.totalLots = 0
			currentSearch.retries = 0
			searchSent = false
			currentSearch.notBeforeMs = NowMs() + 1200
			DLog("DRA: search failed, retry raw word=[" .. currentSearch.word .. "]")
			return
		end
		DLog("DRA: search failed for word=[" .. currentSearch.word .. "]")
		waitingSearch = false
		searchSent = false
		currentSearch = nil
		StartNextScan()
		return
	end

	local lots, pageMin = EvaluateAuctions()
	local pageCount = (params and params.totalPagesCount) or (auction.GetAuctionsPageCount and auction.GetAuctionsPageCount()) or 1
	if not pageCount or pageCount < 1 then pageCount = 1 end
	currentSearch.totalLots = (currentSearch.totalLots or 0) + lots
	if pageMin and ((not currentSearch.minUnit) or pageMin < currentSearch.minUnit) then
		currentSearch.minUnit = pageMin
	end
	DLog("DRA: page " .. tostring(wantedPage) .. "/" .. tostring(pageCount) .. " lots=" .. tostring(lots) .. " pageMin=" .. tostring(pageMin) .. " wordMin=" .. tostring(currentSearch.minUnit))

	-- Only the first page is needed: the search is ordered by buyout ascending,
	-- so the minimum price is on page 1.

	if (currentSearch.totalLots or 0) == 0 and not currentSearch.raw then
		currentSearch.raw = true
		currentSearch.page = 1
		currentSearch.minUnit = nil
		currentSearch.totalLots = 0
		currentSearch.retries = 0
		searchSent = false
		currentSearch.notBeforeMs = NowMs() + 1200
		DLog("DRA: empty result, retry raw word=[" .. currentSearch.word .. "]")
		return
	end

	priceCache[currentSearch.key] = currentSearch.minUnit
	if currentSearch.minUnit then
		DLog("DRA: cached word=[" .. currentSearch.word .. "] min=" .. FormatMoney(currentSearch.minUnit) .. " pages=" .. tostring(pageCount))
	else
		DLog("DRA: no price for word=[" .. currentSearch.word .. "]")
	end

	waitingSearch = false
	searchSent = false
	currentSearch = nil
	StartNextScan()
end

local function OnAuctionCreationResult(params)
	if not running or phase ~= "create" or not waitingCreate then return end
	local sysResult = params and params.sysResult and ToStr(params.sysResult) or ""
	local ok = IsSuccessResult(sysResult)
	DLog("DRA: creation result sysResult=[" .. sysResult .. "] ok=" .. tostring(ok))
	if ok then
		createdCount = createdCount + 1
	else
		failedCount = failedCount + 1
	end
	waitingCreate = false
	currentPost = nil
	StartNextCreate()
end

--------------------------------------------------------------------------------
-- Run
--------------------------------------------------------------------------------
local function ResetRunState()
	scanQueue = {}
	scanIndex = 0
	currentSearch = nil
	waitingSearch = false
	searchSent = false
	postQueue = {}
	postIndex = 0
	waitingCreate = false
	pendingCreate = false
	currentPost = nil
	createdCount = 0
	failedCount = 0
	skippedCount = 0
end

local function StartRun()
	DLog("DRA: StartRun")
	priceCache = {}
	ResetRunState()

	DLog("DRA: STAGE 1 collect dragon relics in bag")
	relics = CollectRelics()
	if #relics == 0 then
		DLog("DRA: no relics in bag")
		SetButtonLabel(DEFAULT_LABEL)
		return
	end

	BuildScanQueue()
	DLog("DRA: STAGE 2 search prices for unique words=" .. tostring(#scanQueue))
	running = true
	phase = "scan"
	labelResetTicks = 0
	SetButtonEnabled(false)
	SetButtonLabel(DEFAULT_LABEL)
	StartNextScan()
end

local function OnButtonPressed()
	if DnD and DnD.IsDragging and DnD.IsDragging() then
		DLog("DRA: button click ignored while dragging")
		return
	end
	DLog("DRA: button pressed running=" .. tostring(running))
	if running then return end
	StartRun()
end

--------------------------------------------------------------------------------
-- Auction window attachment and visibility
--------------------------------------------------------------------------------
local function FindAuctionMain()
	local ctx = common.GetAddonMainForm("ContextAuction")
	if not ctx then return nil end
	local main = ctx:GetChildUnchecked("Main", false)
	if not main and ctx.GetChildChecked then
		main = ctx:GetChildChecked("Main", true)
	end
	return main
end

local dndInited = false

local function SetupButtonDnD()
	if dndInited or not button or not auctionMain then return end
	if not (DnD and DnD.Init) then return end
	local rawButton = button.GetRaw and button:GetRaw() or button
	-- true, true: use saved config and keep the button inside the auction window.
	DnD.Init(rawButton, rawButton, true, true)
	dndInited = true
	DLog("DRA: DnD initialized for button")
end

local function AttachButton()
	if auctionMain then return true end
	local main = FindAuctionMain()
	if not main or not button then return false end
	auctionMain = main
	-- main is a raw engine widget from ContextAuction, while button is a
	-- WidgetCore TWidget wrapper owned by this addon. Raw AddChild needs the
	-- underlying raw widget, not the Lua wrapper table.
	local rawButton = button.GetRaw and button:GetRaw() or button
	main:AddChild(rawButton)
	main:SetOnShowNotification(true)
	button:Show(false)
	lastAuctionVisible = false
	DLog("DRA: button attached to ContextAuction.Main")
	SetupButtonDnD()
	return true
end

local function UpdateButtonVisibility(visible)
	if not button then return end
	button:Show(visible and true or false)
end

local function OnAuctionVisible(params)
	if not params or not params.widget then return end
	local widget = params.widget
	if params.addonName ~= "ContextAuction" and widget ~= auctionMain then return end
	local name = widget.GetName and widget:GetName() or ""
	if name ~= "Main" and widget ~= auctionMain then return end

	if not auctionMain then AttachButton() end
	if not auctionMain then return end

	local visible = widget:IsVisible() and true or false
	if visible == lastAuctionVisible then return end
	lastAuctionVisible = visible
	UpdateButtonVisibility(visible)
end

local function OnSecondTimer()
	if running then
		if phase == "scan" and waitingSearch and currentSearch then
			if not searchSent then
				local now = NowMs()
				local busySince = currentSearch.busySinceMs or 0
				local notBefore = currentSearch.notBeforeMs or 0
				if now > 0 and busySince > 0 and (now - busySince) > 3000 then
					DLog("DRA: auction busy too long, forcing search word=[" .. currentSearch.word .. "] page=" .. tostring(currentSearch.page or 1))
					TrySendSearch(true)
				elseif now == 0 or now >= notBefore then
					TrySendSearch()
				end
			else
				local now = NowMs()
				local last = currentSearch.lastAttemptMs or 0
				if now > 0 and last > 0 and (now - last) > SEARCH_RETRY_TIMEOUT_MS then
					if (currentSearch.retries or 0) >= SEARCH_MAX_RETRIES then
						DLog("DRA: search watchdog timeout, skip word=[" .. currentSearch.word .. "] page=" .. tostring(currentSearch.page or 1))
						priceCache[currentSearch.key] = currentSearch.minUnit
						waitingSearch = false
						searchSent = false
						currentSearch = nil
						StartNextScan()
					else
						DLog("DRA: search watchdog retry word=[" .. currentSearch.word .. "] page=" .. tostring(currentSearch.page or 1))
						searchSent = false
						TrySendSearch()
					end
				end
			end
		elseif phase == "create" and pendingCreate and not waitingCreate then
			pendingCreate = false
			StartNextCreate()
		end
	elseif labelResetTicks > 0 then
		labelResetTicks = labelResetTicks - 1
		if labelResetTicks == 0 then
			SetButtonLabel(DEFAULT_LABEL)
		end
	end

	if not auctionMain then
		if AttachButton() then
			lastAuctionVisible = auctionMain:IsVisible() and true or false
			UpdateButtonVisibility(lastAuctionVisible)
		end
		return
	end

	local visible = auctionMain:IsVisible() and true or false
	if visible ~= lastAuctionVisible then
		lastAuctionVisible = visible
		UpdateButtonVisibility(visible)
	end
end

local function Init()
	button = mainForm:GetChildChecked("AuctionButton", false)
	SetButtonLabel(DEFAULT_LABEL)
	SetButtonEnabled(true)

	AttachButton()
	if auctionMain then
		lastAuctionVisible = auctionMain:IsVisible() and true or false
		UpdateButtonVisibility(lastAuctionVisible)
	else
		UpdateButtonVisibility(false)
	end

	common.RegisterEventHandler(OnAuctionSearchResult, "EVENT_AUCTION_SEARCH_RESULT")
	common.RegisterEventHandler(OnAuctionCreationResult, "EVENT_AUCTION_CREATION_RESULT")
	common.RegisterEventHandler(OnAuctionVisible, "EVENT_WIDGET_SHOW_CHANGED")
	common.RegisterEventHandler(OnSecondTimer, "EVENT_SECOND_TIMER")
	common.RegisterReactionHandler(OnButtonPressed, "DragonRelicAuctionPressed")
	DLog("DRA: Init done, button=" .. tostring(button ~= nil) .. " auctionMain=" .. tostring(auctionMain ~= nil))
end

if (avatar.IsExist()) then
	Init()
else
	common.RegisterEventHandler(Init, "EVENT_AVATAR_CREATED")
end
