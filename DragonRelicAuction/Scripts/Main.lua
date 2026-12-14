-- DragonRelicAuction
-- Adds one button to the auction window. Pressing it:
--   1) finds every dragon relic in the inventory;
--   2) finds the minimum buyout price for each unique last word using mask *Word*
--      (only the first page is scanned because results are sorted by buyout);
--   3) lists every relic at (min price - 1 gold).
-- Minimum prices are cached per last word inside a single run so shared words
-- are scanned only once. A new button press clears the cache and scans again.
--
-- The implementation is split into modules:
--   Core.lua    - namespace, constants and helpers
--   State.lua   - shared mutable state
--   Relics.lua  - relic discovery and queue construction
--   Auction.lua - auction search and result evaluation
--   UI.lua      - button attachment, DnD and visibility
--   Runner.lua  - workflow state machine and event handlers

local DRA = DRA

local function Init()
	DRA.UI.Init(mainForm)

	common.RegisterEventHandler(DRA.Runner.OnAuctionSearchResult, "EVENT_AUCTION_SEARCH_RESULT")
	common.RegisterEventHandler(DRA.Runner.OnAuctionCreationResult, "EVENT_AUCTION_CREATION_RESULT")
	common.RegisterEventHandler(DRA.UI.OnAuctionVisible, "EVENT_WIDGET_SHOW_CHANGED")
	common.RegisterEventHandler(DRA.Runner.OnTalkStarted, "EVENT_TALK_STARTED")
	common.RegisterEventHandler(DRA.Runner.OnInteractionStarted, "EVENT_INTERACTION_STARTED")
	common.RegisterEventHandler(DRA.Runner.OnSecondTimer, "EVENT_SECOND_TIMER")
	common.RegisterReactionHandler(DRA.Runner.OnButtonPressed, "DragonRelicAuctionPressed")
	DRA.Log("DRA: Init done, button=" .. tostring(DRA.State.button ~= nil) .. " auctionMain=" .. tostring(DRA.State.auctionMain ~= nil))
end

if (avatar.IsExist()) then
	Init()
else
	common.RegisterEventHandler(Init, "EVENT_AVATAR_CREATED")
end
