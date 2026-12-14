-- DragonRelicAuction
-- Shared mutable addon state and run-state reset.

local DRA = DRA

local State = {
	button = nil,
	auctionMain = nil,
	lastAuctionVisible = false,
	interactorId = nil,
	reopeningAuction = false,
	reopenRequestedMs = 0,
	reopenCueCall = nil,
	reopenCueAttempts = 0,

	running = false,
	phase = "", -- "scan", "create" or "refresh"
	labelResetTicks = 0,
	refreshStartedMs = 0,
	refreshSent = false,
	refreshRequestedMs = 0,
	refreshWaitLogged = false,
	lastFinishMs = 0,

	relics = {},
	priceCache = {},

	scanQueue = {},
	scanIndex = 0,
	currentSearch = nil,
	waitingSearch = false,
	searchSent = false,

	postQueue = {},
	postIndex = 0,
	waitingCreate = false,
	pendingCreate = false,
	currentPost = nil,

	createdCount = 0,
	failedCount = 0,
	skippedCount = 0,
	retryPass = 0,

	dndInited = false,
}

function State.ResetRun()
	State.scanQueue = {}
	State.scanIndex = 0
	State.currentSearch = nil
	State.waitingSearch = false
	State.searchSent = false
	State.postQueue = {}
	State.postIndex = 0
	State.waitingCreate = false
	State.pendingCreate = false
	State.currentPost = nil
	State.createdCount = 0
	State.failedCount = 0
	State.skippedCount = 0
	State.retryPass = 0
	State.refreshStartedMs = 0
	State.refreshSent = false
	State.refreshRequestedMs = 0
	State.refreshWaitLogged = false
end

DRA.State = State
