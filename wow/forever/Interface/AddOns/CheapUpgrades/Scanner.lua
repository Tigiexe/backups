-- Scanner.lua: full AH scan via C_AuctionHouse.ReplicateItems(). Reads every row, keeps the
-- cheapest price per usable gear variant and hands the list to the engine. Can also start the scan
-- through Auctionator, and picks up scans made by any other addon, so one scan feeds all.
local _, CU = ...
local L = CU.L

local Scanner = {}
CU.Scanner = Scanner

local Scoring = CU.Scoring
local Engine = CU.Engine

local COOLDOWN = 15 * 60      -- Blizzard allows one replicate scan per 15 minutes per client
local RESPONSE_TIMEOUT = 20   -- seconds without an answer = probably on cooldown at the server
local LOAD_TIMEOUT = 10
local BATCH = 500
local OTHER_SCAN_SETTLE = 3

Scanner.state = "idle"        -- idle | waiting | reading | done

local GetItemInfoInstant = Engine.GetItemInfoInstant

---------------------------------------------------------------------------
-- Who scans: Auctionator or Cheap Upgrades itself
---------------------------------------------------------------------------
Scanner.SOURCES = {
	{
		key = "auctionator", name = "Auctionator",
		installed = function() return _G.Auctionator ~= nil end,
		-- internal Auctionator function (the same one its own Scan button calls)
		start = function()
			local ref = Auctionator.State and Auctionator.State.FullScanFrameRef
			if not ref then error(L["Auctionator's scanner isn't ready"]) end
			if ref.CanInitiate and not ref:CanInitiate() then error(L["Auctionator is still waiting for its own 15 min limit"]) end
			ref:InitiateScan()
		end,
	},
	{
		key = "self", name = "Cheap Upgrades",
		installed = function() return true end,
		start = function() C_AuctionHouse.ReplicateItems() end,
	},
}

function Scanner:GetSource(key)
	for _, src in ipairs(self.SOURCES) do if src.key == key then return src end end
end

-- The chosen source if installed, otherwise the first installed one.
function Scanner:ResolveSource()
	local want = CU.db.scanSource
	local src = want and want ~= "auto" and self:GetSource(want)
	if src and src.installed() then return src end
	for _, s in ipairs(self.SOURCES) do if s.installed() then return s end end
end

---------------------------------------------------------------------------
-- Scanning
---------------------------------------------------------------------------
local eventFrame = CreateFrame("Frame")

function Scanner:CooldownLeft()
	return math.max(0, COOLDOWN - (time() - (CU.db.lastScan or 0)))
end

function Scanner:HasData()
	return (C_AuctionHouse.GetNumReplicateItems() or 0) > 0
end

function Scanner:Busy()
	return self.state == "waiting" or self.state == "reading"
end

-- The scan data in the client is the one read last (same number of rows): reading it again gives nothing new, but
-- asks the game for every item's info again (player report 2026-11-27: the same scan was read about 4 times).
function Scanner:AlreadyRead()
	local n = C_AuctionHouse.GetNumReplicateItems() or 0
	return self.lastReadCount ~= nil and n > 0 and n == self.lastReadCount
end

local function FormatLeft(left)
	return ("%d:%02d"):format(math.floor(left / 60), left % 60)
end

-- Reads the AH data the client already has (from our scan or another addon's).
function Scanner:ReadExisting(message, source)
	self.token = (self.token or 0) + 1
	self.source = source or L["last scan"]
	CU:SetStatus(message or L["Reading the last scan..."])
	self:ReadRows()
end

function Scanner:Start(force)
	if not CU.ahOpen then return CU:Print(L["Open the auction house first."]) end
	if self:Busy() then return CU:Print(L["A scan is already running."]) end
	local left = self:CooldownLeft()
	if left > 0 and not force then
		if self:HasData() then
			-- already read: nothing new to read (the list stays as it is)
			if self:AlreadyRead() then
				return CU:SetStatus(L["The last scan is already read (new scan possible in %s)."]:format(FormatLeft(left)))
			end
			-- can't scan again yet, but the last scan (ours or another addon's) is still in the client
			return self:ReadExisting(L["Using the last scan (new scan possible in %s)..."]:format(FormatLeft(left)))
		end
		return CU:Print(L["A full scan is possible again in %s (Blizzard limit). Use /cu scan force to try anyway."]:format(FormatLeft(left)))
	end

	local src = self:ResolveSource()
	self.token = (self.token or 0) + 1
	self.source = src.name
	self.state = "waiting"
	local lastScan = CU.db.lastScan
	CU.db.lastScan = time()

	local ok, err = pcall(src.start)
	if not ok and src.key ~= "self" then
		CU:Print(L["%s couldn't start a scan (%s) - Cheap Upgrades scans by itself."]:format(src.name, tostring(err)))
		src = self:GetSource("self")
		self.source = src.name
		ok, err = pcall(src.start)
	end
	if not ok then
		self.state = "idle"
		CU.db.lastScan = lastScan -- nothing was asked of the server: no 15 minute wait (O3)
		return CU:SetStatus(L["Couldn't start a scan: %s"]:format(tostring(err)))
	end
	CU:SetStatus(L["Scanning with %s - waiting for the server..."]:format(src.name))

	local token = self.token
	CU.After(RESPONSE_TIMEOUT, function()
		if self.token == token and self.state == "waiting" then
			self.state = "idle"
			if self:AlreadyRead() then
				self.state = "done"
				CU:SetStatus(L["No answer - the scan is probably on cooldown at the server."])
			elseif self:HasData() then
				self:ReadExisting(L["The server refused a new scan - using the last scan..."])
			else
				CU:SetStatus(L["No answer - the scan is probably on cooldown at the server."])
			end
		end
	end)
end

function Scanner:Abort(reason)
	if not self:Busy() then return end
	self.token = (self.token or 0) + 1
	self.state = "idle"
	CU:SetStatus(reason or L["Scan cancelled."])
end

-- Reads all rows and keeps the cheapest price per usable gear variant (item link).
function Scanner:ReadRows()
	self.state = "reading"
	local total = C_AuctionHouse.GetNumReplicateItems()
	CU.Count("readsStarted")
	CU.Count("rowsRead", total or 0)
	local token = self.token
	local player = UnitName("player")
	local cand = {}
	local prices = {} -- price history: [key] = lowest unit buyout of every item in the scan
	local waiting, done = 0, false
	self.total, self.read = total, 0

	local function add(link, price)
		local c = cand[link]
		if not c then cand[link] = { l = link, p = price } elseif price < c.p then c.p = price end
	end

	local function finish()
		if done or self.token ~= token then return end
		done = true
		CU.Count("readsDone")
		local list = {}
		for _, c in pairs(cand) do list[#list + 1] = c end
		self.state = "done"
		self.lastReadCount = total
		self.lastFinish = GetTime()
		local saved = #list == 0 and CU:SavedScan()
		if saved and saved.items and #saved.items > 0 then
			-- no gear at all is no picture of the auction house: the saved scan stays (O2)
			CU:UpdateStatusFromScan()
		else
			CU:IngestScan(list, { time = time(), source = self.source, total = total })
		end
		CU.History:Record(prices, function(n) CU.historyCount = n CU:Evaluate() end)
	end

	local function batch(start)
		if self.token ~= token then return end
		local t0 = CU.WorkStart()
		local stop = math.min(start + BATCH, total) - 1
		for i = start, stop do
			-- name, texture, count, quality, canUse, level, levelType, minBid, minIncrement, buyout,
			-- bidAmount, highBidder, bidderFullName, owner, ownerFullName, saleStatus, itemID, hasAllInfo
			local _, _, count, _, _, _, _, _, _, buyout, _, _, _, owner, _, _, itemID, hasAll = C_AuctionHouse.GetReplicateItemInfo(i)
			-- price history for everything except your own auctions (gear with random suffix gets its own key when the link is known)
			if itemID and buyout and buyout > 0 and owner ~= player then
				local key = tostring(itemID)
				if hasAll and select(4, GetItemInfoInstant(itemID)) ~= "" then
					key = CU.History.KeyFromLink(C_AuctionHouse.GetReplicateItemLink(i)) or key
				end
				local unit = buyout / math.max(count or 1, 1)
				if not prices[key] or unit < prices[key] then prices[key] = unit end
			end
			-- all gear, for every class and at any price: the saved scan is shared by all your characters
			if itemID and buyout and buyout > 0 and (count or 1) <= 1
				and owner ~= player and C_Item.DoesItemExistByID(itemID) then
				local equipLoc = select(4, GetItemInfoInstant(itemID))
				if Scoring.EQUIP[equipLoc] then
					if hasAll then
						local link = C_AuctionHouse.GetReplicateItemLink(i)
						if link then add(link, buyout) end
					else
						waiting = waiting + 1
						local idx, price = i, buyout
						Engine.LoadItem(itemID, function()
							if self.token ~= token then return end
							local link = C_AuctionHouse.GetReplicateItemLink(idx)
							if link then add(link, price) end
							waiting = waiting - 1
							if waiting == 0 and self.read >= total then finish() end
						end)
					end
				end
			end
		end
		self.read = stop + 1
		CU:SetStatus(L["Reading auctions... %d / %d"]:format(self.read, total))
		CU.WorkDone("scan read", t0)
		if self.read < total then
			CU.After(0, function() batch(self.read) end)
		elseif waiting == 0 then
			finish()
		else
			CU.After(LOAD_TIMEOUT, finish)
		end
	end

	if total == 0 then return finish() end
	batch(0)
end

---------------------------------------------------------------------------
-- Auctionator's quick scan. Its default Scan button and its scan on opening the auction house are a
-- "summary" scan: one browse search for everything, one row per item variant with its lowest price
-- (not the full replicate scan read above). A row names an "of the Bear" variant by the ID of its name
-- text, while a link needs the bonus list with its stats: SuffixData (the game's own tables) gives the
-- list per item. A variant it doesn't know is left out (never valued without its stats).
-- Read when Auctionator says the scan is complete.
---------------------------------------------------------------------------

-- An item link from an auction house item key: "item:ID", or for an "of the ..." variant the item with
-- its bonus list ("item:ID" + 12 empty fields + "1:LIST", like the game's own links). nil when the
-- variant can't be turned into a link.
function Scanner.LinkFromKey(itemKey)
	local id = type(itemKey) == "table" and itemKey.itemID
	if not id or id <= 0 or (itemKey.battlePetSpeciesID or 0) ~= 0 then return nil end
	local suffix = itemKey.itemSuffix or 0
	if suffix == 0 then return "item:" .. id end
	local data = CU.SuffixData
	local n = data and data.items[id]
	local list = n and data.lists[n][suffix]
	if not list then return nil end
	return ("item:%d%s1:%d"):format(id, (":"):rep(12), list)
end

-- The other way round: the item ID and "of the ..." variant (itemSuffix, 0 for none) an item link is for, so a
-- click can open exactly that item's page in Buy. suffix is nil when the link has a bonus list Cheap Upgrades
-- doesn't know (then any variant of the item ID is taken, if there is only one).
function Scanner.KeyFromLink(link)
	local s = type(link) == "string" and link:match("item:([%-%d:]+)")
	if not s then return nil end
	local f = {}
	for v in (s .. ":"):gmatch("([^:]*):") do f[#f + 1] = v end
	local id = tonumber(f[1])
	if not id or id <= 0 then return nil end
	local nb = tonumber(f[13]) or 0
	if nb == 0 then return id, 0 end
	local data = CU.SuffixData
	local n = data and data.items[id]
	if n then
		for i = 14, 13 + nb do
			local b = tonumber(f[i])
			for suffix, list in pairs(data.lists[n]) do
				if list == b then return id, suffix end
			end
		end
	end
	return id, nil
end

local QUICK_MIN_SAVED, QUICK_MIN_SHARE = 50, 0.25

-- rows: browse results ({ itemKey, minPrice, totalQuantity, ... }), as Auctionator hands them over.
function Scanner:ReadQuickScan(rows, source)
	if type(rows) ~= "table" or #rows == 0 then return end
	if self:Busy() or not CU.db or not CU.db.useOtherScans then return end
	local cand, n, unknown = {}, 0, 0
	for _, r in ipairs(rows) do
		local key, price = r.itemKey, r.minPrice
		local equipLoc = type(key) == "table" and key.itemID and select(4, GetItemInfoInstant(key.itemID))
		local link = equipLoc and Scoring.EQUIP[equipLoc] and Scanner.LinkFromKey(key)
		if equipLoc and Scoring.EQUIP[equipLoc] and not link and (key.itemSuffix or 0) ~= 0 then unknown = unknown + 1 end
		if link and price and price > 0 and (r.totalQuantity or 1) > 0 then
			local c = cand[link]
			if not c then
				cand[link] = { l = link, p = price }
				n = n + 1
			elseif price < c.p then c.p = price end
		end
	end
	local list = {}
	for _, c in pairs(cand) do list[#list + 1] = c end
	-- Auctionator's "scan complete" can fire for a small browse (the one-item search left open by a purchase, player
	-- report 2026-11-22): a handful of items must not replace a full scan of thousands. With a big saved scan, a quick
	-- scan with under a quarter of its gear is not taken as the auction house; its prices still count (Prices.lua saw
	-- the same browse results).
	local saved = CU.SavedScan and CU:SavedScan()
	local have = saved and saved.items and #saved.items or 0
	if (n == 0 and have > 0) or (have >= QUICK_MIN_SAVED and n < have * QUICK_MIN_SHARE) then
		self.quickIgnored = n
		CU:SetStatus(L["Auctionator's quick scan had only %d gear items (the last scan has %d): the last scan is kept."]:format(n, have))
		return
	end
	self.state = "done"
	CU.Count("quickScans")
	self.lastFinish = GetTime()
	self.quickUnknown = unknown
	CU:SetStatus(L["Reading %s - %d gear items..."]:format(source, n))
	if unknown > 0 then
		CU:Print(L["Auctionator's quick scan: %d \"of the ...\" variants are unknown to Cheap Upgrades and left out. Scan AH reads them."]:format(unknown))
	end
	CU:IngestScan(list, { time = time(), source = source, total = #rows })
end

function Scanner:HookAuctionator()
	if self.hookedAuctionator then return true end
	local A = _G.Auctionator
	local events = A and A.IncrementalScan and A.IncrementalScan.Events
	if not (A and A.EventBus and A.EventBus.Register and events and events.ScanComplete) then return false end
	self.hookedAuctionator = true
	A.EventBus:Register({
		ReceiveEvent = function(_, eventName, rawScan)
			if eventName == events.ScanComplete then
				CU:SafeCall(Scanner.ReadQuickScan, Scanner, rawScan, L["Auctionator (quick scan)"])
			end
		end,
	}, { events.ScanComplete })
	return true
end

-- REPLICATE_ITEM_LIST_UPDATE: the answer to our scan, or another addon
-- just scanned. In that case wait until the data settles and read it.
eventFrame:RegisterEvent("REPLICATE_ITEM_LIST_UPDATE")
eventFrame:SetScript("OnEvent", function(cuFrame, event)
	CU.CountEvent(event, cuFrame)
	if not CU.ahOpen or not CU.db then return end
	if Scanner.state == "waiting" then
		-- an empty answer is no answer (O2): the data may still come, else the 20 second timeout says so
		if not Scanner:HasData() then return end
		CU:SafeCall(Scanner.ReadRows, Scanner)
		return
	end
	if Scanner:Busy() or not CU.db.useOtherScans then return end
	-- our own reading triggers these events too; ignore them right after
	if Scanner.lastFinish and GetTime() - Scanner.lastFinish < 10 then return end
	local token = (Scanner.otherToken or 0) + 1
	Scanner.otherToken = token
	-- One settle timer at a time. The game fires this event once for every row whose item info it loads, for minutes
	-- after a scan is read (ours or another addon's): a new timer per event made about 500 a second (/cu status
	-- 2026-11-27: 179,597 of these events in 6 minutes). Now a timer looks every 3 s whether events came in meanwhile,
	-- and only when they stopped checks for a new scan.
	if Scanner.settlePending then return end
	Scanner.settlePending = true
	local function check(seen)
		if not CU.ahOpen or Scanner:Busy() then Scanner.settlePending = nil return end
		if Scanner.otherToken ~= seen then -- more events since: wait until they settle
			local now = Scanner.otherToken
			return CU.After(OTHER_SCAN_SETTLE, function() check(now) end)
		end
		Scanner.settlePending = nil
		local n = C_AuctionHouse.GetNumReplicateItems() or 0
		if n == 0 or n == Scanner.lastReadCount then return end
		CU.db.lastScan = time() -- the 15 min limit also applies after another addon's scan
		Scanner:ReadExisting(L["Found a new AH scan from another addon - reading it..."], L["another addon"])
	end
	CU.After(OTHER_SCAN_SETTLE, function() check(token) end)
end)
