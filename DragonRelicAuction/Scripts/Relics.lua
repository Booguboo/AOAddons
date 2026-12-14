-- DragonRelicAuction
-- Relic discovery and scan/post queue construction.

local DRA = DRA
local Log = DRA.Log
local Utils = DRA.Utils
local Config = DRA.Config

local Relics = {}

function Relics.Collect()
	local list = {}
	local raw = containerLib.GetItems(ITEM_CONT_INVENTORY) or {}
	for _, itemId in pairs(raw) do
		if itemId and Utils.IsDragonRelic(itemId) then
			local canCreate = true
			if itemLib.CanCreateAuction then
				canCreate = itemLib.CanCreateAuction(itemId) and true or false
			end
			if canCreate then
				local info = itemLib.GetItemInfo and itemLib.GetItemInfo(itemId) or nil
				local name = info and info.name and Utils.ToStr(info.name) or ""
				name = Utils.Trim(name)
				local word = Utils.ExtractSearchName(name)
				if word ~= "" then
					local stack = itemLib.GetStackInfo and itemLib.GetStackInfo(itemId) or nil
					local count = (stack and stack.count) or 1
					if count < 1 then count = 1 end
					list[#list + 1] = {
						itemId = itemId,
						name = name,
						word = word,
						key = Utils.LowerStr(word),
						count = count,
					}
					Log("DRA: relic itemId=" .. tostring(itemId) .. " name=[" .. name .. "] word=[" .. word .. "] count=" .. tostring(count))
				end
			end
		end
	end
	Log("DRA: collected relics=" .. tostring(#list))
	return list
end

function Relics.BuildScanQueue(relics)
	local queue = {}
	local seen = {}
	for _, it in ipairs(relics) do
		if not seen[it.key] then
			seen[it.key] = true
			queue[#queue + 1] = { key = it.key, word = it.word, raw = false }
		end
	end
	Log("DRA: unique words=" .. tostring(#queue))
	return queue
end

-- Stage 3: list every dragon relic currently in the bag.
-- Each relic uses the cached minimum price for its own last word.
function Relics.BuildPostQueue(priceCache)
	local queue = {}
	local skipped = 0
	local bagRelics = Relics.Collect()
	Log("DRA: STAGE 3 list bag relics=" .. tostring(#bagRelics))
	for _, it in ipairs(bagRelics) do
		local minPrice = priceCache[it.key]
		if minPrice then
			local unitPrice = math.floor(minPrice - Config.ONE_GOLD)
			if unitPrice < 1 then
				skipped = skipped + 1
				Log("DRA: skip item=[" .. it.name .. "] min=" .. tostring(minPrice) .. " (price-1g <= 0)")
			else
				local total = unitPrice * it.count
				if total > Config.MAX_AUCTION_PRICE then
					skipped = skipped + 1
					Log("DRA: skip item=[" .. it.name .. "] total too large=" .. tostring(total))
				else
					queue[#queue + 1] = {
						itemId = it.itemId,
						name = it.name,
						word = it.word,
						count = it.count,
						unitPrice = unitPrice,
						totalPrice = total,
					}
					Log("DRA: price item=[" .. it.name .. "] word=[" .. it.word .. "] minWord=" .. Utils.FormatMoney(minPrice) .. " list=" .. Utils.FormatMoney(total))
				end
			end
		else
			skipped = skipped + 1
			Log("DRA: skip item=[" .. it.name .. "] no min price for word=[" .. it.word .. "]")
		end
	end
	Log("DRA: postQueue=" .. tostring(#queue) .. " skipped=" .. tostring(skipped))
	return queue, skipped
end

DRA.Relics = Relics
