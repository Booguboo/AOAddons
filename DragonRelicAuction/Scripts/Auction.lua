-- DragonRelicAuction
-- Low-level auction search and result evaluation.

local DRA = DRA
local Log = DRA.Log
local Utils = DRA.Utils

local Auction = {}

function Auction.TrySendSearch(search, force)
	if not search then return false end
	if not force and (
		(auction.IsSearchInProgress and auction.IsSearchInProgress())
		or (auction.IsCreationInProgress and auction.IsCreationInProgress())
	) then
		if not search.busySinceMs or search.busySinceMs == 0 then
			search.busySinceMs = Utils.NowMs()
		end
		return false
	end
	search.busySinceMs = nil

	local word = search.word
	local page = search.page or 1
	local candidate = search.raw and word or ("*" .. word .. "*")
	local ws = Utils.ToWS(candidate)
	if (not search.raw) and auction.IsSearchNameValid and not auction.IsSearchNameValid(ws) then
		Log("DRA: invalid mask, fallback to raw word=[" .. word .. "]")
		search.raw = true
		candidate = word
		ws = Utils.ToWS(candidate)
	end

	local filter = { name = ws }
	search.retries = (search.retries or 0) + 1
	search.lastAttemptMs = Utils.NowMs()
	Log("DRA: auction.Search word=[" .. word .. "] mask=[" .. candidate .. "] page=" .. tostring(page))
	auction.Search(filter, AUCTION_ORDERFIELD_BUYOUT, true, page)
	return true
end

local function NameMatchesWord(name, word)
	if not word or word == "" then return true end
	if string.find(name or "", word, 1, true) then return true end
	return string.find(Utils.LowerStr(name or ""), Utils.LowerStr(word), 1, true) ~= nil
end

function Auction.EvaluateAuctions(searchWord)
	local lots = 0
	local minUnit = nil
	local matched = 0
	local checkable = 0
	local auctions = (auction.GetAuctions and auction.GetAuctions()) or {}
	for _, auctionId in pairs(auctions) do
		lots = lots + 1
		local a = auction.GetAuctionInfo and auction.GetAuctionInfo(auctionId) or nil
		if searchWord then
			local info = a and itemLib.GetItemInfo and itemLib.GetItemInfo(a.itemId) or nil
			local name = info and info.name and Utils.ToStr(info.name) or ""
			if name ~= "" then
				checkable = checkable + 1
				if NameMatchesWord(name, searchWord) then
					matched = matched + 1
				end
			end
		end
		if a and a.buyoutPrice and a.buyoutPrice > 0 then
			local stack = (itemLib.GetStackInfo and itemLib.GetStackInfo(a.itemId)) or nil
			local count = (stack and stack.count) or 1
			if count < 1 then count = 1 end
			local unit = a.buyoutPrice / count
			if (not minUnit) or unit < minUnit then minUnit = unit end
		end
	end
	return lots, minUnit, matched, checkable
end

DRA.Auction = Auction
