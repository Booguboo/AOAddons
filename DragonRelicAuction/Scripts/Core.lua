-- DragonRelicAuction
-- Shared namespace, constants and utility helpers.

Global("DRA", {})

local DRA = DRA

DRA.Config = {
	DEFAULT_LABEL = "DO",
	ONE_GOLD = 10000,
	MAX_AUCTION_PRICE = 999999999999,
	SEARCH_RETRY_TIMEOUT_MS = 5000,
	SEARCH_MAX_RETRIES = 3,
	-- The client may emit an immediate SEARCH_RESULT for the just-started search
	-- carrying the previous search's data. Real server responses take much longer.
	SEARCH_RESULT_MIN_DELAY_MS = 200,
	MAX_RETRY_PASSES = 1,
}

function DRA.Log(msg)
	if LogInfo then LogInfo(msg) end
end

DRA.Log("DRA: Core.lua loaded")

local Utils = {}

function Utils.ToStr(v)
	if v == nil then return "" end
	if type(v) == "string" then return v end
	if common and common.GetApiType and common.GetApiType(v) == "WString" then
		return userMods.FromWString(v)
	end
	return tostring(v)
end

function Utils.ToWS(s)
	if s == nil then return userMods.ToWString("") end
	if common and common.GetApiType and common.GetApiType(s) == "WString" then return s end
	return userMods.ToWString(tostring(s))
end

function Utils.Trim(s)
	s = string.gsub(s or "", "^%s+", "")
	s = string.gsub(s or "", "%s+$", "")
	return s
end

function Utils.LowerStr(s)
	local ok, res = pcall(string.lower, s or "")
	if ok and res then return res end
	return s or ""
end

function Utils.IsSuccessResult(sysResult)
	local s = Utils.LowerStr(Utils.ToStr(sysResult))
	return string.find(s, "_success", 1, true) ~= nil
end

function Utils.NowMs()
	if common and common.GetLocalDateTimeMs then
		local ok, v = pcall(common.GetLocalDateTimeMs)
		if ok and v then return v end
	end
	return 0
end

function Utils.ExtractSearchName(name)
	local s = Utils.Trim(Utils.ToStr(name))
	local last = string.match(s, "(%S+)%s*$")
	return last or s
end

function Utils.IsDragonRelic(itemId)
	if not itemId or not itemLib or not itemLib.GetQuality then return false end
	local q = itemLib.GetQuality(itemId)
	if type(q) == "table" and q.quality == ITEM_QUALITY_DRAGON then return true end
	if q == ITEM_QUALITY_DRAGON then return true end
	return false
end

function Utils.FormatMoney(amount)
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

DRA.Utils = Utils
