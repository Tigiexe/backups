-- Prices.lua: prices seen while you use the auction house.
-- Every list of search results (Blizzard's own search, or another addon's) and every item's auction
-- list goes into the price history, so tooltips know today's price for anything you looked up -
-- no full scan needed. Read-only: Cheap Upgrades never buys or sells (WoW Forever blocks that for addons).
local _, CU = ...

local Prices = {}
CU.Prices = Prices

local AH = C_AuctionHouse

-- History key for an auction house item key: "itemID" or "itemID:suffixID" for random-suffix gear.
function Prices.KeyOf(itemKey)
	local id = itemKey and itemKey.itemID
	if not id then return nil end
	local suffix = itemKey.itemSuffix
	if suffix and suffix ~= 0 then return id .. ":" .. suffix end
	return tostring(id)
end

-- Browse results: one row per item with its lowest price.
function Prices.ObserveBrowse(results)
	if type(results) ~= "table" then return end
	local prices = {}
	for _, r in ipairs(results) do
		local key = r.itemKey and Prices.KeyOf(r.itemKey)
		if key and r.minPrice and r.minPrice > 0 and (r.totalQuantity or 1) > 0 then
			if not prices[key] or r.minPrice < prices[key] then prices[key] = r.minPrice end
		end
	end
	if next(prices) then CU.History:Observe(prices) end
end

-- The lowest unit price in an item's auction list.
local function LowestCommodity(itemID)
	local low
	for i = 1, (AH.GetNumCommoditySearchResults and AH.GetNumCommoditySearchResults(itemID)) or 0 do
		local r = AH.GetCommoditySearchResultInfo(itemID, i)
		if r and r.unitPrice and r.unitPrice > 0 and (not low or r.unitPrice < low) then low = r.unitPrice end
	end
	return low
end

-- Which item an auction row is: its "of the ..." variant from the row's own link (the key its tooltip reads,
-- History.KeyFromLink), else from the row's or the search's item key, else the plain item.
function Prices.RowKey(r, queryKey)
	local fromLink = r.itemLink and CU.History.KeyFromLink(r.itemLink)
	if fromLink and fromLink:find(":", 1, true) then return fromLink end
	for _, k in ipairs({ r.itemKey or false, queryKey or false }) do
		if k and k.itemSuffix and k.itemSuffix ~= 0 then return Prices.KeyOf(k) end
	end
	return fromLink or Prices.KeyOf(queryKey)
end

-- The lowest unit price of each item in an item's auction list. The list can hold several variants: Blizzard's
-- Buy view asks for one, but Auctionator's Sell tab asks for every variant of a piece of gear at once (item key
-- with itemSuffix 0). Each variant gets its own price (user 2026-12-11: the tooltip of Thallium Hoop of Stamina
-- kept yesterday's price while the Sell tab showed today's list; the list's lowest went to the plain item).
local function LowestItems(itemKey)
	local low = {}
	for i = 1, (AH.GetNumItemSearchResults and AH.GetNumItemSearchResults(itemKey)) or 0 do
		local r = AH.GetItemSearchResultInfo(itemKey, i)
		if r and r.buyoutAmount and r.buyoutAmount > 0 then
			local unit = math.floor(r.buyoutAmount / math.max(1, r.quantity or 1))
			local key = Prices.RowKey(r, itemKey)
			if key and (not low[key] or unit < low[key]) then low[key] = unit end
		end
	end
	return low
end

local function Observe(key, price)
	if key and price then CU.History:Observe({ [key] = price }) end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_BROWSE_RESULTS_ADDED",
	"COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED" }) do
	ev:RegisterEvent(e)
end
ev:SetScript("OnEvent", function(cuFrame, event, a1)
	CU.CountEvent(event, cuFrame)
	if not AH then return end
	if event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then
		CU:SafeCall(Prices.ObserveBrowse, AH.GetBrowseResults and AH.GetBrowseResults())
	elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
		CU:SafeCall(Prices.ObserveBrowse, a1)
	elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
		CU:SafeCall(function() Observe(Prices.KeyOf({ itemID = a1 }), LowestCommodity(a1)) end)
	elseif event == "ITEM_SEARCH_RESULTS_UPDATED" and type(a1) == "table" then
		CU:SafeCall(function()
			local low = LowestItems(a1)
			if next(low) then CU.History:Observe(low) end
		end)
	end
end)
