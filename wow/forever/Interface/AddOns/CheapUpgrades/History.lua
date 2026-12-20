-- History.lua: the latest auction house price of every item seen in a scan or a search.
-- Per realm + faction, per item key, one "day:price" string: the lowest unit buyout of the last day the
-- item was seen. Items not seen for KEEP_DAYS days are dropped. (Before 0.18.0 every day of the last
-- 14 was kept, "day:price;day:price;...": up to 14 times as much saved data for a price only /cu price
-- showed. Old entries are cut down to their last day at login, see History:Prune.)
local _, CU = ...
local L = CU.L

local History = {}
CU.History = History

local KEEP_DAYS = 14
local BATCH = 2000

function History.Today()
	return math.floor(time() / 86400)
end

-- The name ID of an "of the ..." variant from the bonus lists in a link (WoW Forever's links carry the
-- variant as a bonus list; SuffixData maps lists to name IDs per item). nil for an item without variants.
local reverse = {}
local function VariantFromBonus(id, link)
	local data = CU.SuffixData
	local n = data and data.items[tonumber(id)]
	if not n then return nil end
	local rev = reverse[n]
	if not rev then
		rev = {}
		for nameID, list in pairs(data.lists[n]) do rev[list] = nameID end
		reverse[n] = rev
	end
	-- fields after the item ID: 1 enchant, 2-5 gems, 6 suffix, 7 unique, 8 level, 9 spec, 10 modifiers, 11 context,
	-- 12 bonus count, then the bonus IDs
	local body = link:match("item:%-?%d+:([^|]*)")
	if not body then return nil end
	local f, i = {}, 0
	for v in (body .. ":"):gmatch("([^:]*):") do i = i + 1; f[i] = v end
	local count = tonumber(f[12] or "") or 0
	for k = 13, 12 + count do
		local nameID = rev[tonumber(f[k] or "")]
		if nameID then return nameID end
	end
end

-- Gear with a random suffix ("of the Bear") gets its own key "itemID:nameID" - the same key an auction
-- house item key gives (Prices.KeyOf). Old links with the suffix in its own field keep "itemID:suffixID".
-- Returns the specific key and the plain itemID key.
function History.KeyFromLink(link)
	if type(link) ~= "string" then return nil end
	local id = link:match("item:(%-?%d+)")
	if not id then return nil end
	local variant = VariantFromBonus(id, link)
	if variant then return id .. ":" .. variant, id end
	local suffix = link:match("item:%-?%d+:[^:|]*:[^:|]*:[^:|]*:[^:|]*:[^:|]*:([^:|]*)")
	if suffix and suffix ~= "" and suffix ~= "0" then return id .. ":" .. suffix, id end
	return id, id
end

-- One auction house: prices, the saved scan and your characters (CU Alts) are kept per auction house.
--   realms with their own name: "Realm-Faction", as before
--   WoW Forever with regional realm names (RegionalUniqueNamesEnabled; GetRealmName is "" there, found in game
--   2026-11-21): every realm of a ruleset shares the auction house, so the ruleset - "PvE-Alliance", "PvP-Horde" ...
local function On(rule)
	if rule == nil or not (C_GameRules and C_GameRules.IsGameRuleActive) then return false end
	local ok, v = pcall(C_GameRules.IsGameRuleActive, rule)
	return ok and v and true or false
end
-- The keys Ruleset() can give: each is an auction house of its own and is never merged into another (CU:MergeRealmKeys).
History.RULESETS = { PvE = true, PvP = true, RP = true, RPPvP = true, HC = true }
-- Hardcore as Blizzard's own WoW Forever UI asks (HardcoreUI.lua).
local function Hardcore()
	local f = C_GameRules and C_GameRules.IsHardcoreActive
	if not f then return false end
	local ok, v = pcall(f)
	return ok and v and true or false
end
local function ReadRuleset()
	local E = Enum and Enum.GameRule or {}
	if Hardcore() then return "HC" end -- first: Hardcore may have the PvP rule on as well
	local pvp, rp = On(E.PvPRuleset), On(E.RPRuleset)
	if pvp and rp then return "RPPvP" elseif pvp then return "PvP" elseif rp then return "RP" end
	if On(E.HardcoreRuleset) then return "HC" end
	return "PvE"
end
-- A session never changes ruleset, and the key is asked for every item of a scan (4 game calls each, about 100,000
-- for a big scan), so it is read once after the login step. Not before: the game's rules may still be loading.
local ruleset, rulesFrom
function History.ForgetRuleset() ruleset, rulesFrom = nil, nil end
function History.Ruleset()
	if ruleset and rulesFrom == C_GameRules then return ruleset end
	local now = ReadRuleset()
	if CU.loginDone then ruleset, rulesFrom = now, C_GameRules end
	return now
end
function History.RealmKey()
	local faction = (UnitFactionGroup and UnitFactionGroup("player")) or "?"
	if type(RegionalUniqueNamesEnabled) == "function" then
		local ok, regional = pcall(RegionalUniqueNamesEnabled)
		if ok and regional then return History.Ruleset() .. "-" .. faction end
	end
	local name = GetRealmName and GetRealmName()
	if not name or name == "" then name = GetNormalizedRealmName and GetNormalizedRealmName() end
	if not name or name == "" then name = "?" end
	return name .. "-" .. faction
end

function History:DB()
	CU.db.history = CU.db.history or {}
	local realm = History.RealmKey()
	CU.db.history[realm] = CU.db.history[realm] or {}
	return CU.db.history[realm]
end

local function Parse(s)
	local t = {}
	if s then for d, p in s:gmatch("(%d+):(%d+)") do t[#t + 1] = { tonumber(d), tonumber(p) } end end
	return t
end

-- prices: [key] = lowest unit buyout in this scan. Becomes the item's price for today (keeps today's lowest).
-- Runs in batches so a 250k-auction scan doesn't freeze the game. Calls done() when finished.
-- replace = true: the newest price replaces today's (a live look at the AH); otherwise today keeps the lowest.
function History:Record(prices, done, replace)
	local db = self:DB()
	local today = self.Today()
	local keys = {}
	for k in pairs(prices) do keys[#keys + 1] = k end
	self.cache = {}

	local function step(start)
		local t0 = CU.WorkStart()
		local stop = math.min(start + BATCH - 1, #keys)
		for i = start, stop do
			local key = keys[i]
			local price = math.floor(prices[key])
			-- today's lowest stays unless this is a newer live look (replace); an older day is replaced
			local old = db[key]
			local d, p
			if old then d, p = old:match("(%d+):(%d+)$") end
			if not (d and tonumber(d) == today and not replace and tonumber(p) <= price) then
				db[key] = today .. ":" .. price
			elseif old:find(";", 1, true) then
				db[key] = d .. ":" .. p -- an old multi-day entry: keep only today
			end
		end
		CU.WorkDone("price history", t0)
		if stop < #keys then
			CU.After(0, function() step(stop + 1) end)
		else
			self.cache = {} -- items looked up while recording must be read again
			if done then done(#keys) end
		end
	end
	if #keys == 0 then if done then done(0) end return end
	step(1)
end

-- Drops prices older than KEEP_DAYS and cuts old multi-day entries down to their last day, for every
-- realm. Runs at login in batches, so a large old save doesn't freeze the game. Calls done(kept, dropped).
function History:Prune(done)
	local all = CU.db and CU.db.history
	if type(all) ~= "table" then if done then done(0, 0) end return end
	local oldest = self.Today() - KEEP_DAYS + 1
	local work = {}
	for realm, db in pairs(all) do
		if type(db) == "table" then for key in pairs(db) do work[#work + 1] = { db, key } end end
	end
	local kept, dropped = 0, 0
	local function step(start)
		local t0 = CU.WorkStart()
		local stop = math.min(start + BATCH - 1, #work)
		for i = start, stop do
			local db, key = work[i][1], work[i][2]
			local d, p
			if type(db[key]) == "string" then d, p = db[key]:match("(%d+):(%d+)$") end
			if not d or tonumber(d) < oldest then
				db[key] = nil; dropped = dropped + 1
			else
				if db[key]:find(";", 1, true) then db[key] = d .. ":" .. p end
				kept = kept + 1
			end
		end
		CU.WorkDone("history cleanup", t0)
		if stop < #work then
			CU.After(0, function() step(stop + 1) end)
		else
			for realm, db in pairs(all) do if type(db) ~= "table" or next(db) == nil then all[realm] = nil end end
			self.cache = {}
			if done then done(kept, dropped) end
		end
	end
	if #work == 0 then if done then done(0, 0) end return end
	step(1)
end

-- Prices seen live on the AH (search results, an item's auction list). Collected for a moment and
-- written in one go, so a long list of results is one small batch.
History.pending = {}
function History:Observe(prices)
	if not CU.db then return end
	local first = next(self.pending) == nil
	for k, v in pairs(prices) do self.pending[k] = v end
	if first then
		CU.After(0.5, function()
			local batch = History.pending
			History.pending = {}
			History:Record(batch, function()
				-- the suggestions use the newest price too, not only the tooltip (bug review 2026-11-21, #2)
				if CU.ApplyLivePrices and CU:ApplyLivePrices(batch) then CU:EvaluateSoon()
				elseif CU.RefreshUI then CU:RefreshUI() end
			end, true)
		end)
	end
end

local function Median(values)
	if #values == 0 then return nil end
	table.sort(values)
	local m = math.floor((#values + 1) / 2)
	if #values % 2 == 0 then return math.floor((values[m] + values[m + 1]) / 2) end
	return values[m]
end

-- Price info for an item link:
--   current = lowest price of the most recent day it was seen, day = that day
--   usual   = median of the daily lowest prices before that day (nil with fewer than 2 days)
--   diff    = current vs usual in percent (negative = cheaper than usual)
function History:Stats(link)
	if not CU.db then return nil end
	self.cache = self.cache or {}
	local key, plain = self.KeyFromLink(link)
	if not key then return nil end
	local cached = self.cache[key]
	if cached ~= nil then return cached or nil end
	local db = self:DB()
	local entries = Parse(db[key])
	-- an "of the ..." variant without its own prices shows none: the plain item's price is another
	-- variant's (often a much cheaper one)
	local result = false
	if #entries > 0 then
		local last = entries[#entries]
		local before = {}
		for i = 1, #entries - 1 do before[#before + 1] = entries[i][2] end
		local usual = #before >= 2 and Median(before) or nil
		result = {
			current = last[2], day = last[1], days = #entries, usual = usual,
			diff = usual and usual > 0 and ((last[2] - usual) / usual * 100) or nil,
		}
	end
	self.cache[key] = result
	return result or nil
end

-- "today", "yesterday", "3 days ago"
function History.DayText(day)
	local d = History.Today() - (day or 0)
	if d <= 0 then return L["today"] end
	if d == 1 then return L["yesterday"] end
	return L["%d days ago"]:format(d)
end

-- Colored "-30%" / "+20%" text; deals (>= 15% cheaper) green, overpriced (>= 15% more) red.
function History.DiffText(diff)
	if not diff then return "" end
	local color = diff <= -15 and "|cff00ff00" or (diff >= 15 and "|cffff1010" or "|cffaaaaaa")
	return ("%s%+.0f%%|r"):format(color, diff)
end
