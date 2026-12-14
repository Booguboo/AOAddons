-- DragonRelicAuction
-- Workflow state machine: scans prices and creates auctions.

local DRA = DRA
local State = DRA.State
local Config = DRA.Config
local Log = DRA.Log
local Utils = DRA.Utils
local Relics = DRA.Relics
local Auction = DRA.Auction
local UI = DRA.UI

local Runner = {}

local function TrySendSearch(force)
	if not State.currentSearch then return false end
	local sent = Auction.TrySendSearch(State.currentSearch, force)
	if sent then State.searchSent = true end
	return sent
end

local function BuildPostQueue()
	local queue, skipped = Relics.BuildPostQueue(State.priceCache)
	State.postQueue = queue
	State.skippedCount = State.skippedCount + skipped
end

local function CaptureInteractor()
	local info = avatar.GetInteractorInfo and avatar.GetInteractorInfo() or nil
	if info and info.interactorId then
		State.interactorId = info.interactorId
		return info.interactorId
	end
	local target = avatar.GetTarget and avatar.GetTarget() or nil
	if target and object.GetInteractorInfo then
		local tinfo = object.GetInteractorInfo(target)
		if tinfo and tinfo.interactorId then
			State.interactorId = tinfo.interactorId
			return tinfo.interactorId
		end
	end
	return State.interactorId
end

local function ClearReopenState()
	State.reopeningAuction = false
	State.reopenCueAttempts = 0
	if State.reopenCueCall and common.CancelDelayedCall then
		pcall(common.CancelDelayedCall, State.reopenCueCall)
	end
	State.reopenCueCall = nil
end

local TrySelectAuctionCue
local ScheduleCueRetry

local function ReopenAuction()
	local unitId = CaptureInteractor()
	if not unitId then
		Log("DRA: cannot reopen auction: NPC interactor not found")
		return
	end
	ClearReopenState()
	State.reopeningAuction = true
	State.reopenRequestedMs = Utils.NowMs()
	Log("DRA: closing and reopening auction interactor=" .. tostring(unitId))
	if auction.Close then pcall(auction.Close) end
	if avatar.StopInteract then avatar.StopInteract() end
	if avatar.StartInteract then avatar.StartInteract(unitId) end
end

TrySelectAuctionCue = function()
	if not State.reopeningAuction then return true end
	local info = avatar.GetInteractorInfo and avatar.GetInteractorInfo() or nil
	local unitId = info and info.interactorId or nil
	if State.interactorId and unitId and unitId ~= State.interactorId then return false end

	local ok, cues = pcall(function()
		return avatar.GetInteractorNextCues and avatar.GetInteractorNextCues() or nil
	end)
	if not ok then cues = nil end
	local index, cue = nil, nil
	if type(cues) == "table" then
		if cues[0] then
			index, cue = 0, cues[0]
		else
			for i, c in pairs(cues) do
				index, cue = i, c
				break
			end
		end
	end
	if index == nil then
		local okCue, currentCue = pcall(function()
			return avatar.GetInteractorCue and avatar.GetInteractorCue() or nil
		end)
		local cueName = okCue and currentCue and currentCue.name and Utils.ToStr(currentCue.name) or ""
		Log("DRA: dialog cues not ready yet, retry=" .. tostring(State.reopenCueAttempts) .. " interactor=" .. tostring(unitId) .. " cue=[" .. cueName .. "]")
		return false
	end
	ClearReopenState()
	local name = cue and cue.name and Utils.ToStr(cue.name) or ""
	Log("DRA: selecting dialog cue index=" .. tostring(index) .. " name=[" .. name .. "]")
	avatar.SelectInteractorCue(index)
	return true
end

ScheduleCueRetry = function(delayMs)
	if not State.reopeningAuction then return end
	if not (common and common.DelayedCall) then return end
	if State.reopenCueCall and common.CancelDelayedCall then
		pcall(common.CancelDelayedCall, State.reopenCueCall)
	end
	State.reopenCueAttempts = (State.reopenCueAttempts or 0) + 1
	if State.reopenCueAttempts > 20 then
		Log("DRA: auction dialog cue selection timed out")
		ClearReopenState()
		return
	end
	State.reopenCueCall = common.DelayedCall(delayMs or 250, function()
		State.reopenCueCall = nil
		if not State.reopeningAuction then return end
		if not TrySelectAuctionCue() then
			ScheduleCueRetry(250)
		end
	end)
end

local function OnTalkStarted()
	if not State.reopeningAuction then return end
	Log("DRA: reopened dialog started")
	ScheduleCueRetry(150)
end

local function OnInteractionStarted()
	if not State.reopeningAuction then return end
	if TrySelectAuctionCue() then return end
	ScheduleCueRetry(200)
end

local function FinishRun()
	State.running = false
	State.lastFinishMs = Utils.NowMs()
	State.phase = ""
	State.waitingSearch = false
	State.searchSent = false
	State.currentSearch = nil
	State.waitingCreate = false
	State.pendingCreate = false
	State.currentPost = nil
	State.refreshStartedMs = 0
	State.refreshSent = false
	State.refreshRequestedMs = 0
	State.refreshWaitLogged = false
	UI.SetButtonEnabled(true)

	Log("DRA: finish created=" .. tostring(State.createdCount) .. " failed=" .. tostring(State.failedCount) .. " skipped=" .. tostring(State.skippedCount))
	UI.SetButtonLabel(Config.DEFAULT_LABEL)
	ReopenAuction()
end

local function TrySendFinalRefresh()
	if not State.running or State.phase ~= "refresh" or State.refreshSent then return false end
	if (auction.IsSearchInProgress and auction.IsSearchInProgress())
		or (auction.IsCreationInProgress and auction.IsCreationInProgress()) then
		return false
	end
	State.refreshSent = true
	State.refreshRequestedMs = Utils.NowMs()
	Log("DRA: refreshing auction to finish")
	auction.Search({}, AUCTION_ORDERFIELD_NONE, true, 1)
	return true
end

local function BeginFinalRefresh()
	State.phase = "refresh"
	State.refreshStartedMs = Utils.NowMs()
	State.refreshSent = false
	State.refreshRequestedMs = 0
	State.refreshWaitLogged = false
	Log("DRA: waiting for auction refresh search to finish")
	if not TrySendFinalRefresh() then
		Log("DRA: auction is busy, final refresh will be sent when it stops")
	end
end

local BeginRetryOrRefresh

local function StartNextCreate()
	if not State.running or State.phase ~= "create" or State.waitingCreate then return end
	while true do
		if auction.IsCreationInProgress and auction.IsCreationInProgress() then
			State.pendingCreate = true
			Log("DRA: creation busy, waiting...")
			return
		end
		State.postIndex = State.postIndex + 1
		local it = State.postQueue[State.postIndex]
		if not it then
			BeginRetryOrRefresh()
			return
		end
		if auction.CanCreateForItem and not auction.CanCreateForItem(it.itemId) then
			State.skippedCount = State.skippedCount + 1
			Log("DRA: skip at create item=[" .. it.name .. "] CanCreateForItem=false")
		else
			State.waitingCreate = true
			State.pendingCreate = false
			State.currentPost = it
			Log("DRA: CreateForItem item=[" .. it.name .. "] unit=" .. Utils.FormatMoney(it.unitPrice) .. " total=" .. Utils.FormatMoney(it.totalPrice) .. " count=" .. tostring(it.count))
			auction.CreateForItem(it.itemId, it.totalPrice, it.totalPrice, AUCTION_CREATETIME_HOURS24)
			return
		end
	end
end

local function StartNextScan()
	if not State.running or State.phase ~= "scan" or State.waitingSearch then return end
	State.scanIndex = State.scanIndex + 1
	local entry = State.scanQueue[State.scanIndex]
	if not entry then
		State.phase = "create"
		BuildPostQueue()
		StartNextCreate()
		return
	end
	local search = entry
	State.currentSearch = search
	search.page = 1
	search.minUnit = nil
	search.totalLots = 0
	search.retries = 0
	search.lastAttemptMs = 0
	search.notBeforeMs = 0
	search.busySinceMs = 0
	State.waitingSearch = true
	State.searchSent = false
	if not TrySendSearch() then
		Log("DRA: auction search busy, waiting for word=[" .. search.word .. "]")
	end
end

BeginRetryOrRefresh = function()
	if State.retryPass < Config.MAX_RETRY_PASSES then
		local bagRelics = Relics.Collect()
		if #bagRelics > 0 then
			State.retryPass = State.retryPass + 1
			State.relics = bagRelics
			State.scanQueue = Relics.BuildScanQueue(bagRelics)
			Log("DRA: STAGE 4 retry pass=" .. tostring(State.retryPass) .. " remaining relics=" .. tostring(#bagRelics) .. " unique words=" .. tostring(#State.scanQueue))
			State.scanIndex = 0
			State.currentSearch = nil
			State.waitingSearch = false
			State.searchSent = false
			State.priceCache = {}
			State.postQueue = {}
			State.postIndex = 0
			State.waitingCreate = false
			State.pendingCreate = false
			State.currentPost = nil
			State.phase = "scan"
			StartNextScan()
			return
		end
	end
	-- The built-in auction UI starts its own refresh search after each
	-- creation. Send a final refresh ourselves and wait for it to finish
	-- so the auction window is not left in the searching state.
	BeginFinalRefresh()
end

local function OnAuctionSearchResult(params)
	if not State.running then
		local now = Utils.NowMs()
		if now > 0 and State.lastFinishMs > 0 and (now - State.lastFinishMs) <= 5000 then
			local sysResult = params and params.sysResult and Utils.ToStr(params.sysResult) or ""
			local ok, inProgress = pcall(function()
				return auction.IsSearchInProgress and auction.IsSearchInProgress() or false
			end)
			if not ok then inProgress = false end
			Log("DRA: late search result sysResult=[" .. sysResult .. "] inProgress=" .. tostring(inProgress))
		end
		return
	end
	if State.phase == "refresh" then
		if auction.IsSearchInProgress and auction.IsSearchInProgress() then
			return
		end
		local now = Utils.NowMs()
		if not State.refreshSent then
			local started = State.refreshStartedMs or 0
			if now > 0 and started > 0 and (now - started) < Config.SEARCH_RESULT_MIN_DELAY_MS then
				return
			end
			Log("DRA: previous refresh search finished")
			TrySendFinalRefresh()
			return
		end
		local sentAt = State.refreshRequestedMs or 0
		if now > 0 and sentAt > 0 and (now - sentAt) < Config.SEARCH_RESULT_MIN_DELAY_MS then
			return
		end
		Log("DRA: auction refresh search finished")
		FinishRun()
		return
	end
	if State.phase ~= "scan" or not State.waitingSearch or not State.currentSearch or not State.searchSent then return end
	local now = Utils.NowMs()
	local sentAt = State.currentSearch.lastAttemptMs or 0
	if now > 0 and sentAt > 0 and (now - sentAt) < Config.SEARCH_RESULT_MIN_DELAY_MS then
		Log("DRA: ignore stale search result word=[" .. State.currentSearch.word .. "] elapsed=" .. tostring(now - sentAt) .. "ms")
		return
	end
	-- The client emits intermediate SEARCH_RESULT events while a new search is
	-- still running (often carrying data from the previous page). Only the
	-- final event, when the search is no longer in progress, is our result.
	if auction.IsSearchInProgress and auction.IsSearchInProgress() then
		return
	end
	local sysResult = params and params.sysResult and Utils.ToStr(params.sysResult) or ""
	local actualPage = (auction.GetAuctionsPage and auction.GetAuctionsPage()) or 0
	local wantedPage = State.currentSearch.page or 1
	if actualPage ~= 0 and actualPage ~= wantedPage then
		return
	end
	Log("DRA: search result word=[" .. State.currentSearch.word .. "] raw=" .. tostring(State.currentSearch.raw) .. " page=" .. tostring(wantedPage) .. " sysResult=[" .. sysResult .. "]")

	if sysResult ~= "" and not Utils.IsSuccessResult(sysResult) then
		if not State.currentSearch.raw then
			State.currentSearch.raw = true
			State.currentSearch.page = 1
			State.currentSearch.minUnit = nil
			State.currentSearch.totalLots = 0
			State.currentSearch.retries = 0
			State.searchSent = false
			State.currentSearch.notBeforeMs = Utils.NowMs() + 1200
			Log("DRA: search failed, retry raw word=[" .. State.currentSearch.word .. "]")
			return
		end
		Log("DRA: search failed for word=[" .. State.currentSearch.word .. "]")
		State.waitingSearch = false
		State.searchSent = false
		State.currentSearch = nil
		StartNextScan()
		return
	end

	local lots, pageMin, matched, checkable = Auction.EvaluateAuctions(State.currentSearch.word)
	if lots > 0 and checkable > 0 and matched == 0 then
		Log("DRA: ignore stale search result word=[" .. State.currentSearch.word .. "] no matching lots out of " .. tostring(lots))
		return
	end
	local pageCount = (params and params.totalPagesCount) or (auction.GetAuctionsPageCount and auction.GetAuctionsPageCount()) or 1
	if not pageCount or pageCount < 1 then pageCount = 1 end
	State.currentSearch.totalLots = (State.currentSearch.totalLots or 0) + lots
	if pageMin and ((not State.currentSearch.minUnit) or pageMin < State.currentSearch.minUnit) then
		State.currentSearch.minUnit = pageMin
	end
	Log("DRA: page " .. tostring(wantedPage) .. "/" .. tostring(pageCount) .. " lots=" .. tostring(lots) .. " pageMin=" .. tostring(pageMin) .. " wordMin=" .. tostring(State.currentSearch.minUnit))

	-- Only the first page is needed: the search is ordered by buyout ascending,
	-- so the minimum price is on page 1.

	if (State.currentSearch.totalLots or 0) == 0 and not State.currentSearch.raw then
		State.currentSearch.raw = true
		State.currentSearch.page = 1
		State.currentSearch.minUnit = nil
		State.currentSearch.totalLots = 0
		State.currentSearch.retries = 0
		State.searchSent = false
		State.currentSearch.notBeforeMs = Utils.NowMs() + 1200
		Log("DRA: empty result, retry raw word=[" .. State.currentSearch.word .. "]")
		return
	end

	State.priceCache[State.currentSearch.key] = State.currentSearch.minUnit
	if State.currentSearch.minUnit then
		Log("DRA: cached word=[" .. State.currentSearch.word .. "] min=" .. Utils.FormatMoney(State.currentSearch.minUnit) .. " pages=" .. tostring(pageCount))
	else
		Log("DRA: no price for word=[" .. State.currentSearch.word .. "]")
	end

	State.waitingSearch = false
	State.searchSent = false
	State.currentSearch = nil
	StartNextScan()
end

local function OnAuctionCreationResult(params)
	if not State.running or State.phase ~= "create" or not State.waitingCreate then return end
	local sysResult = params and params.sysResult and Utils.ToStr(params.sysResult) or ""
	local ok = Utils.IsSuccessResult(sysResult)
	Log("DRA: creation result sysResult=[" .. sysResult .. "] ok=" .. tostring(ok))
	if ok then
		State.createdCount = State.createdCount + 1
	else
		State.failedCount = State.failedCount + 1
	end
	State.waitingCreate = false
	State.currentPost = nil
	StartNextCreate()
end

local function StartRun()
	Log("DRA: StartRun")
	State.priceCache = {}
	ClearReopenState()
	State.ResetRun()
	CaptureInteractor()

	Log("DRA: STAGE 1 collect dragon relics in bag")
	State.relics = Relics.Collect()
	if #State.relics == 0 then
		Log("DRA: no relics in bag")
		UI.SetButtonLabel(Config.DEFAULT_LABEL)
		return
	end

	State.scanQueue = Relics.BuildScanQueue(State.relics)
	Log("DRA: STAGE 2 search prices for unique words=" .. tostring(#State.scanQueue))
	State.running = true
	State.phase = "scan"
	State.labelResetTicks = 0
	UI.SetButtonEnabled(false)
	UI.SetButtonLabel(Config.DEFAULT_LABEL)
	StartNextScan()
end

local function OnButtonPressed()
	if UI.IsDragging() then
		Log("DRA: button click ignored while dragging")
		return
	end
	Log("DRA: button pressed running=" .. tostring(State.running))
	if State.running then return end
	StartRun()
end

local function OnSecondTimer()
	if State.reopeningAuction then
		local now = Utils.NowMs()
		if now > 0 and State.reopenRequestedMs > 0 and (now - State.reopenRequestedMs) > 5000 then
			ClearReopenState()
			Log("DRA: auction reopen interaction timed out")
		end
	end
	if State.running then
		if State.phase == "refresh" then
			local searchBusy = auction.IsSearchInProgress and auction.IsSearchInProgress() or false
			local creationBusy = auction.IsCreationInProgress and auction.IsCreationInProgress() or false
			if not State.refreshSent then
				if not searchBusy and not creationBusy then
					TrySendFinalRefresh()
				elseif not State.refreshWaitLogged then
					State.refreshWaitLogged = true
					Log("DRA: auction refresh still in progress, waiting")
				end
			elseif not searchBusy and not creationBusy then
				local now = Utils.NowMs()
				local sentAt = State.refreshRequestedMs or 0
				if now == 0 or sentAt == 0 or (now - sentAt) >= Config.SEARCH_RESULT_MIN_DELAY_MS then
					Log("DRA: auction refresh search stopped")
					FinishRun()
				end
			end
		elseif State.phase == "scan" and State.waitingSearch and State.currentSearch then
			if not State.searchSent then
				local now = Utils.NowMs()
				local busySince = State.currentSearch.busySinceMs or 0
				local notBefore = State.currentSearch.notBeforeMs or 0
				if now > 0 and busySince > 0 and (now - busySince) > 3000 then
					Log("DRA: auction busy too long, forcing search word=[" .. State.currentSearch.word .. "] page=" .. tostring(State.currentSearch.page or 1))
					TrySendSearch(true)
				elseif now == 0 or now >= notBefore then
					TrySendSearch()
				end
			else
				local now = Utils.NowMs()
				local last = State.currentSearch.lastAttemptMs or 0
				if now > 0 and last > 0 and (now - last) > Config.SEARCH_RETRY_TIMEOUT_MS then
					if (State.currentSearch.retries or 0) >= Config.SEARCH_MAX_RETRIES then
						Log("DRA: search watchdog timeout, skip word=[" .. State.currentSearch.word .. "] page=" .. tostring(State.currentSearch.page or 1))
						State.priceCache[State.currentSearch.key] = State.currentSearch.minUnit
						State.waitingSearch = false
						State.searchSent = false
						State.currentSearch = nil
						StartNextScan()
					else
						Log("DRA: search watchdog retry word=[" .. State.currentSearch.word .. "] page=" .. tostring(State.currentSearch.page or 1))
						State.searchSent = false
						TrySendSearch()
					end
				end
			end
		elseif State.phase == "create" and State.pendingCreate and not State.waitingCreate then
			State.pendingCreate = false
			StartNextCreate()
		end
	elseif State.labelResetTicks > 0 then
		State.labelResetTicks = State.labelResetTicks - 1
		if State.labelResetTicks == 0 then
			UI.SetButtonLabel(Config.DEFAULT_LABEL)
		end
	end

	UI.EnsureAttached()
end

Runner.OnButtonPressed = OnButtonPressed
Runner.OnAuctionSearchResult = OnAuctionSearchResult
Runner.OnAuctionCreationResult = OnAuctionCreationResult
Runner.OnTalkStarted = OnTalkStarted
Runner.OnInteractionStarted = OnInteractionStarted
Runner.OnSecondTimer = OnSecondTimer

DRA.Runner = Runner
