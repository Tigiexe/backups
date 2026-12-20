-- Engine.lua: keeps every usable piece of gear from the last scan in memory (cheapest price per
-- item variant) with its stats ready, so spec, price and gear changes re-evaluate instantly
-- without a new AH scan.
local _, CU = ...
local L = CU.L

local Scoring = CU.Scoring
local Engine = {}
CU.Engine = Engine

-- /cu status (0.18.8): work outside the full evaluations - tooltips, bag badges, scans, price history - counted and timed
-- (a few microseconds each), and the game events each of our frames got. Read by CU:PerfLines.
local workClock = debugprofilestop or function() return (GetTime and GetTime() or 0) * 1000 end
CU.WorkStats, CU.EventStats = {}, {}
function CU.WorkStart() return workClock() end
function CU.WorkDone(name, t0)
	local w = CU.WorkStats[name]
	if not w then w = { n = 0, ms = 0, max = 0 }; CU.WorkStats[name] = w end
	local ms = workClock() - t0
	w.n, w.ms = w.n + 1, w.ms + ms
	if ms > w.max then w.max = ms end
	CU.Recent(CU.RecentWork, name, ms)
end

-- More for /cu status (user 2026-11-27: "Ja, tilføj dem"): the last 60 s next to "since login", each event counted once,
-- and counters for timers, item loads, the auction house, scan reads and errors.
-- Recent: counts (and ms) in 10 s steps, the last 70 s kept; CU.RecentSum adds up the last `seconds`.
local RECENT_STEP = 10
CU.RecentEvents, CU.RecentWork, CU.RecentCounts = {}, {}, {}
function CU.Recent(store, name, ms)
	local b = math.floor((GetTime and GetTime() or 0) / RECENT_STEP)
	local t = store[b]
	if not t then
		t = {}
		store[b] = t
		for k in pairs(store) do if k < b - 7 then store[k] = nil end end
	end
	local e = t[name]
	if not e then e = { 0, 0 }; t[name] = e end
	e[1], e[2] = e[1] + 1, e[2] + (ms or 0)
end
function CU.RecentSum(store, seconds)
	local b = math.floor((GetTime and GetTime() or 0) / RECENT_STEP)
	local from = b - math.ceil(seconds / RECENT_STEP) + 1
	local sum = {}
	for k, t in pairs(store) do
		if k >= from and k <= b then
			for name, e in pairs(t) do
				local s = sum[name]
				if not s then s = { 0, 0 }; sum[name] = s end
				s[1], s[2] = s[1] + e[1], s[2] + e[2]
			end
		end
	end
	return sum
end

-- Each event once: several of our frames listen to some events (PLAYER_LOGIN: 3), so the first frame that gets an
-- event counts it, as long as it still listens to it (0.18.11 counted it once per frame).
local eventOwner = {}
function CU.CountEvent(event, frame)
	if not event then return end
	if frame then
		local owner = eventOwner[event]
		if owner and owner ~= frame and owner.IsEventRegistered and owner:IsEventRegistered(event) then return end
		eventOwner[event] = frame
	end
	CU.EventStats[event] = (CU.EventStats[event] or 0) + 1
	CU.Recent(CU.RecentEvents, event)
end

-- counters since login (/cu status)
CU.Counts = { timers = 0, loadsAsked = 0, loadsAnswered = 0, ahOpens = 0, ahOpenSec = 0, readsStarted = 0, readsDone = 0,
	rowsRead = 0, quickScans = 0, errors = 0 }
function CU.Count(name, n)
	CU.Counts[name] = (CU.Counts[name] or 0) + (n or 1)
	CU.Recent(CU.RecentCounts, name)
end
-- every timer Cheap Upgrades starts goes through here, so /cu status can count them (a storm of timers was the
-- CPU cost found 2026-11-27). The game's C_Timer itself is never changed.
function CU.After(seconds, fn)
	CU.Count("timers")
	return C_Timer.After(seconds, fn)
end

local LOAD_TIMEOUT = 15

local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemStats = (C_Item and C_Item.GetItemStats) or GetItemStats
Engine.GetItemInfoInstant, Engine.GetItemInfo, Engine.GetItemStats = GetItemInfoInstant, GetItemInfo, GetItemStats

CU.candidates = {}

-- The itemID if the item is unique-equipped (only one can be worn), else nil.
local GetUniqueness = (C_Item and C_Item.GetItemUniquenessByID) or GetItemUniquenessByID
function Engine.UniqueID(itemID)
	if not (itemID and GetUniqueness) then return nil end
	local ok, isUnique, _, limitCount = pcall(GetUniqueness, itemID)
	if ok and (isUnique or limitCount == 1) then return itemID end
	return nil
end

---------------------------------------------------------------------------
-- Item stats. Forever's GetItemStats reports "+1% crit" as a rating of 14, not as 1%,
-- so percent stats are read from the tooltip text instead ("... by 1%").
---------------------------------------------------------------------------
local RANGED_LOCS = { INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true }
-- The rating that is 1% (WoW Forever's CombatRatings table, the same at every level): for the other languages and
-- when the tooltip can't be read. Until 0.18.6 every stat was divided by crit's 14 (X1: 2% block counted as 0.71%).
local RATING_PER_PCT = { CRIT = 14, SPELL_CRIT = 14, HIT = 10, SPELL_HIT = 10, HASTE = 10, SPELL_HASTE = 10,
	MELEE_HASTE = 10, EXPERTISE = 10, DODGE = 12, PARRY = 15, BLOCK = 5 }
local statCache = {}
function Engine.StatCacheSize() local n = 0 for _ in pairs(statCache) do n = n + 1 end return n end
function Engine.ClearStatCache() statCache = {} end

-- Gear that needs a profession ("Requires Engineering (150)": goggles, fishing poles; ClassData.skills): the game
-- shows that line in red when you don't have the skill or rank - read from the item's tooltip, which knows your
-- skills in every language. Cached per item until the next evaluation (CU:Evaluate clears it).
local skillCache, needCache = {}, {}
local ownSkills = nil -- your professions, for when a tooltip can't be read
-- "Don't know" holds for the frame it was found in (GetTime stands still within one): a list can have the same item
-- many times, and each copy read the tooltip again.
local noAnswer, noAltAnswer, noSkillsAt = {}, {}, nil
local function Frame() return GetTime and GetTime() or 0 end
local SKILL_PATTERN
local function SkillPattern()
	if SKILL_PATTERN then return SKILL_PATTERN end
	local f = _G.ITEM_MIN_SKILL or "Requires %s (%d)"
	f = f:gsub("%%%d%$", "%%") -- "%1$s" -> "%s"
	f = f:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
	f = f:gsub("%%s", ".+"):gsub("%%d", "%%d+")
	SKILL_PATTERN = "^" .. f .. "$"
	return SKILL_PATTERN
end
function Engine.ClearSkillCache() skillCache, needCache, ownSkills, noAnswer, noAltAnswer, noSkillsAt = {}, {}, nil, {}, {}, nil end
-- For another character (the CU Alts tab): their professions from their snapshot ({ [skill line] = rank }), and the rank
-- the item needs read from its tooltip line ("Requires Engineering (150)"), whatever its color. No professions saved
-- (snapshot from before 0.18.3, or the game couldn't say): profession gear is left out for them.
function Engine.SkillOKFor(itemID, link, skills)
	local data = CU.ClassData
	local line = itemID and data and data.skills and data.skills[itemID]
	if not line then return true end
	local have = type(skills) == "table" and skills[line]
	if not have then return false end
	-- the game data has the rank (ClassData.skillRanks); the tooltip is only the way out for an item it doesn't have
	local need = (data.skillRanks and data.skillRanks[itemID]) or needCache[itemID]
	if need == nil then
		local now = Frame()
		if noAltAnswer[itemID] == now then return false end
		local ok, tip = pcall(C_TooltipInfo and C_TooltipInfo.GetHyperlink or error, link or ("item:" .. itemID))
		if ok and tip and tip.lines then
			for _, l in ipairs(tip.lines) do
				local t = l.leftText
				if t and t:find(SkillPattern()) then need = tonumber(t:match("(%d+)%D*$")) end
			end
		end
		if need == nil then noAltAnswer[itemID] = now; return false end -- not readable: never a yes (Y2)
		needCache[itemID] = need
	end
	return have >= need
end

-- An alt's bags as last saved, plus the gear you bought for them since (CU:AltBoughtLinks).
function Engine.AltOwnedLinks(who)
	local out = {}
	for _, l in ipairs(who.bags or {}) do out[#out + 1] = l end
	for _, l in ipairs(CU.AltBoughtLinks and CU:AltBoughtLinks(who) or {}) do out[#out + 1] = l end
	return out
end

-- The profession check for whoever the suggestions are for: you (your tooltip), or an alt (their snapshot).
function Engine.SkillFits(ctx, itemID, link)
	if ctx and ctx.who then return Engine.SkillOKFor(itemID, link, ctx.who.skills) end
	return Engine.SkillOK(itemID, link)
end

-- An off-hand-only weapon ("Off Hand" weapon, INVTYPE_WEAPONOFFHAND) needs dual wield: a shaman or paladin can't
-- equip one at all (player report 2026-11-20: an Enhancement shaman bought one). Shields and off-hand items are fine.
function Engine.HandOK(equipLoc, canDualWield)
	return equipLoc ~= "INVTYPE_WEAPONOFFHAND" or canDualWield == true
end

function Engine.SkillOK(itemID, link)
	local data = CU.ClassData
	if not (itemID and data and data.skills and data.skills[itemID]) then return true end
	local hit = skillCache[itemID]
	if hit ~= nil then return hit end
	local now = Frame()
	if noAnswer[itemID] == now then return false end
	local ok, tip = pcall(C_TooltipInfo and C_TooltipInfo.GetHyperlink or error, link or ("item:" .. itemID))
	local result
	for _, line in ipairs((ok and tip and tip.lines) or {}) do
		local t, c = line.leftText, line.leftColor
		if t and t:find(SkillPattern()) then
			if result == nil then result = true end
			if c and (c.r or 0) > 0.9 and (c.g or 1) < 0.3 and (c.b or 1) < 0.3 then result = false end
		end
	end
	if result == nil then
		-- no such line (not readable, or still loading): your professions and the game data's rank decide (O7)
		local need = data.skillRanks and data.skillRanks[itemID]
		if need and ownSkills == nil and noSkillsAt ~= now and CU.ProfessionRanks then
			ownSkills = CU.ProfessionRanks()
			if not ownSkills then noSkillsAt = now end
		end
		if not (need and ownSkills) then noAnswer[itemID] = now; return false end -- don't know: never a yes
		local have = ownSkills[data.skills[itemID]]
		result = have ~= nil and have >= need
	end
	skillCache[itemID] = result
	return result
end

function Engine.PercentStatsFromTooltip(link)
	if not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then return nil end
	local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
	if not ok or not data or not data.lines then return nil end
	local out, found = {}, false
	for _, line in ipairs(data.lines) do
		local t = line.leftText and line.leftText:lower()
		-- only permanent "Equip:" bonuses; procs ("Chance on hit: ... by 5% for 10 sec"), Use: effects
		-- and set bonuses you don't have are not stats
		local skip = t and (t:find("^use:") or t:find("^chance on hit") or t:find("^set:") or t:find("^%(%d")
			or t:find("for %d+ sec") or t:find("for %d+ min"))
		local pct = t and not skip and tonumber(t:match("by (%d+%.?%d*)%%"))
		if pct then
			local spell = t:find("spell") ~= nil
			-- "hit with all spells and attacks": WoW Forever's one crit / hit for everything - counted once,
			-- as the shared stat (counting it as both crit and spell crit doubled it for casters)
			local both = t:find("spells and attacks") ~= nil
			local stats
			-- expertise first: "Reduces chance to be Dodged or Parried by 1%" is not dodge or parry
			if t:find("dodged or parried") then stats = { "EXPERTISE" }
			elseif t:find("attack") and t:find("casting speed") then stats = { "HASTE" } -- "attack and casting speed"
			-- "attack speed" alone is attacks only (not spells): worth haste to melee and hunters, nothing to casters
			elseif t:find("attack speed") then stats = { "MELEE_HASTE" }
			elseif t:find("casting speed") then stats = { "SPELL_HASTE" }
			elseif t:find("haste") then stats = { "HASTE" } -- WoW Forever: one haste for attacks and spells
			else
				if t:find("decrease") or t:find("reduce") then pct = -pct end
				if t:find("critical strike") then stats = { (spell and not both) and "SPELL_CRIT" or "CRIT" }
				elseif t:find("chance to hit") then stats = { (spell and not both) and "SPELL_HIT" or "HIT" }
				elseif t:find("dodge") then stats = { "DODGE" }
				elseif t:find("parry") then stats = { "PARRY" }
				elseif t:find("block") then stats = { "BLOCK" } end
			end
			for _, stat in ipairs(stats or {}) do out[stat] = (out[stat] or 0) + pct; found = true end
		end
	end
	return found and out or nil
end

-- Non-English clients: the tooltip text can't be read word by word, so it is read without words.
-- Only "Equip:" lines count (the game's own translated ITEM_SPELL_TRIGGER_ONEQUIP; Use:, Chance on hit:
-- and set bonuses start with other words). Each percent on them ("1%", "1,5 %") is paired with the
-- percent stat GetItemStats reports with the closest value (rating / that stat's rating for 1%): the stat comes from the game's
-- own key, the exact percent from the tooltip. A key without a line of its own that repeats a stat
-- already counted (combined crit reported as crit and spell crit) is counted once, as the shared stat.
local SHARED_FIRST = { CRIT = 1, HIT = 1, HASTE = 1, SPELL_CRIT = 2, SPELL_HIT = 2, SPELL_HASTE = 2, MELEE_HASTE = 2 }
local FAMILY = { CRIT = "CRIT", SPELL_CRIT = "CRIT", HIT = "HIT", SPELL_HIT = "HIT", HASTE = "HASTE", SPELL_HASTE = "HASTE", MELEE_HASTE = "HASTE" }
function Engine.PercentStatsAnyLanguage(link, raw)
	if not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then return nil end
	local equip = type(ITEM_SPELL_TRIGGER_ONEQUIP) == "string" and ITEM_SPELL_TRIGGER_ONEQUIP ~= "" and ITEM_SPELL_TRIGGER_ONEQUIP
	if not equip then return nil end
	local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
	if not ok or not data or not data.lines then return nil end
	local pcts = {}
	for _, line in ipairs(data.lines) do
		local t = line.leftText
		if t and t:find(equip, 1, true) == 1 then
			for num in t:gmatch("(%d+[%.,]?%d*)%s*%%") do
				local v = tonumber((num:gsub(",", ".")))
				if v then pcts[#pcts + 1] = { v = v } end
			end
		end
	end
	local entries = {}
	for k, v in pairs(raw) do
		local n = Scoring.NormaliseStat(k)
		if Scoring.PCT_STATS[n] and v ~= 0 then entries[#entries + 1] = { stat = n, rating = v, key = k } end
	end
	table.sort(entries, function(a, b)
		local pa, pb = SHARED_FIRST[a.stat] or 1, SHARED_FIRST[b.stat] or 1
		if pa ~= pb then return pa < pb end
		return a.key < b.key
	end)
	local out, counted = {}, {}
	for _, e in ipairs(entries) do
		local want, best = math.abs(e.rating) / RATING_PER_PCT[e.stat], nil
		for _, p in ipairs(pcts) do
			if not p.used and math.abs(p.v - want) <= math.max(0.35, want * 0.25)
				and (not best or math.abs(p.v - want) < math.abs(best.v - want)) then best = p end
		end
		local sign = e.rating < 0 and -1 or 1
		local fam = FAMILY[e.stat]
		if best then
			best.used = true
			out[e.stat] = (out[e.stat] or 0) + sign * best.v
			if fam then counted[fam .. ":" .. e.rating] = true end
		elseif not (fam and counted[fam .. ":" .. e.rating]) then
			out[e.stat] = (out[e.stat] or 0) + e.rating / RATING_PER_PCT[e.stat]
		end
	end
	return out
end

local function EnglishClient()
	local loc = GetLocale and GetLocale() or "enUS"
	return loc == "enUS" or loc == "enGB"
end
Engine.EnglishClient = EnglishClient

-- True when the item's spell damage line says damage only ("Increases damage done by magical spells").
function Engine.DamageOnly(link)
	if not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then return false end
	if not EnglishClient() then return false end -- other languages: damage and healing (true for almost every item)
	local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
	if not ok or not data or not data.lines then return false end
	for _, line in ipairs(data.lines) do
		local t = line.leftText and line.leftText:lower()
		if t and t:find("spell") and t:find("damage") then return not t:find("heal") end
	end
	return false
end

-- Stats with internal names (STRENGTH, ARMOR, CRIT in percent ...). Cached per link.
function Engine.ItemStats(link)
	if not link then return nil end
	local cached = statCache[link]
	if cached then return cached end
	local raw = GetItemStats(link)
	if not raw then return nil end
	local out, hasPct = {}, false
	for k, v in pairs(raw) do
		local n = Scoring.NormaliseStat(k)
		if Scoring.PCT_STATS[n] then hasPct = true else out[n] = (out[n] or 0) + v end
	end
	if hasPct then
		local fromTip
		if EnglishClient() then fromTip = Engine.PercentStatsFromTooltip(link)
		else fromTip = Engine.PercentStatsAnyLanguage(link, raw) end
		if fromTip then
			for n, v in pairs(fromTip) do out[n] = (out[n] or 0) + v end
		else
			for k, v in pairs(raw) do
				local n = Scoring.NormaliseStat(k)
				if Scoring.PCT_STATS[n] then out[n] = (out[n] or 0) + v / RATING_PER_PCT[n] end
			end
		end
	end
	-- bows, guns, crossbows, thrown weapons and wands: their DPS is ranged DPS; off-hand-only weapons: off-hand DPS
	if out.DPS then
		local _, _, _, equipLoc = GetItemInfoInstant(link)
		if RANGED_LOCS[equipLoc] then out.RANGED_DPS, out.DPS = out.DPS, nil
		elseif equipLoc == "INVTYPE_WEAPONOFFHAND" then out.OFFHAND_DPS, out.DPS = out.DPS, nil end
	end
	-- "Increases damage and healing done by magical spells": the game reports only the spell damage, but it
	-- heals too (almost every spell damage item in WoW Forever does both). Only "damage done by magical
	-- spells" without healing is damage alone.
	if out.SPELL_POWER and not out.HEALING and not Engine.DamageOnly(link) then out.HEALING = out.SPELL_POWER end
	-- the average of its proc or Use: effect (ProcData), as stats
	if CU.ProcData and not (CU.db and CU.db.procValue == false) then
		local itemID = GetItemInfoInstant(link)
		local procs = itemID and Scoring.ProcStats(CU.ProcData.items[itemID], out.DPS or out.OFFHAND_DPS)
		for k, v in pairs(procs or {}) do out[k] = (out[k] or 0) + v end
	end
	statCache[link] = out
	-- for Pawn's own value of the item (PawnLink.ItemValue): only with Pawn chosen (audit #3; Engine.NotePawnLinks
	-- catches up when Pawn is turned on later)
	if CU.db and CU.db.usePawn == true then Scoring.LinkOf[out] = link end
	return out
end

---------------------------------------------------------------------------
-- Item data loading: ask the client, call back when ITEM_DATA_LOAD_RESULT arrives
---------------------------------------------------------------------------
local pending = {}
local loader = CreateFrame("Frame")
loader:SetScript("OnEvent", function(cuFrame, event, itemID)
	CU.CountEvent(event, cuFrame)
	local list = pending[itemID]
	if list then
		CU.Count("loadsAnswered")
		pending[itemID] = nil
		for _, fn in ipairs(list) do fn() end
	end
	-- nothing waits any more: stop listening to every item the game loads (audit #5)
	if next(pending) == nil then loader:UnregisterEvent("ITEM_DATA_LOAD_RESULT") end
end)

-- Pawn turned on: every item read so far gets its link noted, so Pawn can value it (Engine.ItemStats notes new ones).
function Engine.NotePawnLinks()
	for link, st in pairs(statCache) do Scoring.LinkOf[st] = link end
	for _, c in ipairs(CU.candidates or {}) do if c.stats and c.link then Scoring.LinkOf[c.stats] = c.link end end
end
-- items asked for that the game hasn't answered yet (/cu status)
function Engine.PendingLoads() local n = 0 for _ in pairs(pending) do n = n + 1 end return n end
function Engine.LoadItem(itemID, fn)
	if not pending[itemID] then
		pending[itemID] = {}
		CU.Count("loadsAsked")
		loader:RegisterEvent("ITEM_DATA_LOAD_RESULT")
		C_Item.RequestLoadItemDataByID(itemID)
	end
	table.insert(pending[itemID], fn)
end

---------------------------------------------------------------------------
-- Candidates
---------------------------------------------------------------------------

-- entry = { l = item link or item string ("item:..."), p = cheapest buyout }. Returns a prepared candidate,
-- nil if the item's data isn't loaded yet, false if it isn't gear. A saved scan keeps only the short item
-- string; the full link (for chat links and tooltips) comes from the game.
local function Build(entry)
	local name, fullLink, quality, _, minLevel, _, _, _, _, _, sellPrice = GetItemInfo(entry.l)
	if not name then return nil end
	local itemID, _, _, equipLoc, icon, classID, subclassID = GetItemInfoInstant(entry.l)
	if not Scoring.EQUIP[equipLoc] then return false end
	local link = entry.l:find("|H", 1, true) and entry.l or fullLink or entry.l
	return {
		link = link, itemID = itemID, price = entry.p, name = name, quality = quality, minLevel = minLevel or 1,
		hkey = CU.History and (CU.History.KeyFromLink(link)), -- its price history key, for live prices (CU:ApplyLivePrices)
		sell = tonumber(sellPrice) or 0, -- what a vendor pays for it (the "count the vendor price back" setting)
		equipLoc = equipLoc, icon = icon, classID = classID, subclassID = subclassID,
		uid = Engine.UniqueID(itemID) or false, -- looked up once, not on every evaluation
		stats = Engine.ItemStats(link) or {},
	}
end
Engine.Build = Build

-- "Count procs" changed: a list keeps each item's stats, so the items that have a proc are read again, only those (X3).
function Engine.RefreshProcStats(list)
	local items = CU.ProcData and CU.ProcData.items
	if not items then return end
	for _, c in ipairs(list or {}) do
		if c.itemID and items[c.itemID] then c.stats = Engine.ItemStats(c.link) or c.stats end
	end
end

-- Items prepared per frame: reading an item's stats can mean reading its tooltip, and a scan has thousands.
-- All at once froze the game for a moment after every scan and at login (reports of lag).
local PREPARE_BATCH = 150

-- Prepares a raw list asynchronously (loads missing item data) and calls onDone(prepared).
-- keep(classID, subclassID, equipLoc), optional: items it says no to are skipped before their stats are
-- read (the saved scan has every class's gear; a character only needs its own).
function Engine:Prepare(list, onDone, keep)
	self.token = (self.token or 0) + 1
	local token = self.token
	local out, waiting, finished, allQueued = {}, 0, false, false
	self.preparing = true
	local procs = CU.db and CU.db.procValue

	local function finish()
		if finished or token ~= self.token then return end
		finished = true
		self.preparing = false
		if procs ~= (CU.db and CU.db.procValue) then Engine.RefreshProcStats(out) end -- switched while this was read
		onDone(out)
	end

	local function step(start)
		if token ~= self.token then return end
		local t0 = CU.WorkStart()
		local stop = math.min(start + PREPARE_BATCH - 1, #list)
		for i = start, stop do
			local e = list[i]
			local skip = false
			if keep then
				local iid, _, _, eq, _, cid, scid = GetItemInfoInstant(e.l)
				skip = eq ~= nil and not keep(cid, scid, eq, iid)
			end
			local c = not skip and Build(e)
			if c then
				out[#out + 1] = c
			elseif c == nil and not skip then
				local itemID = GetItemInfoInstant(e.l)
				if itemID then
					waiting = waiting + 1
					Engine.LoadItem(itemID, function()
						if token ~= self.token then return end
						local c2 = Build(e)
						if c2 then out[#out + 1] = c2 end
						waiting = waiting - 1
						-- the last item to load finishes the list, whichever batch asked for it (bug review 2026-11-21, #12:
						-- an item from an earlier batch used to leave the list waiting for the timeout)
						if waiting == 0 and allQueued then finish() end
					end)
				end
			end
		end
		CU.WorkDone("scan prepare", t0)
		if stop < #list then
			CU.After(0, function() step(stop + 1) end)
			return
		end
		allQueued = true
		if waiting == 0 then finish()
		else CU.After(LOAD_TIMEOUT, finish) end
	end
	step(1)
end

---------------------------------------------------------------------------
-- Evaluation (synchronous, runs on every setting/gear change)
---------------------------------------------------------------------------

-- Score of the gear you are wearing right now. links: another character's saved gear ([slot] = link, the alts
-- tab); nil = the character you play.
-- unread (an alt): gets the IDs of items the game hasn't loaded, for the Alts tab's message and CU:LoadAltItems.
local askedGear, gearRefresh = {}, false -- your worn items asked for since the last gear change
function Engine.ForgetGearRequests() askedGear = {} end
function Engine:SnapshotEquipped(weights, level, links, unread)
	local equipped = {}
	for slot = 1, 18 do
		local link
		if links then link = links[slot] else link = GetInventoryItemLink("player", slot) end
		if link then
			local itemID, _, _, equipLoc = GetItemInfoInstant(link)
			local def = Scoring.EQUIP[equipLoc]
			local stats = Engine.ItemStats(link)
			if unread and not stats and def and itemID and not GetItemInfo(link) then unread[itemID] = true end
			-- an alt's items are loaded by CU:LoadAltItems instead: asked once, so one that never loads can't loop
			if not stats and itemID and not unread and not askedGear[itemID] then
				-- right after login equipped items may not be loaded yet: score again when they are. Each item is asked
				-- for once until your gear changes: one that stays without stats after the game's answer counts 0 instead
				-- of asking again, which evaluated everything again every frame (CPU report 2026-11-23)
				askedGear[itemID] = true
				Engine.LoadItem(itemID, function()
					if gearRefresh then return end
					gearRefresh = true
					-- 0.2 s: the answers for all your gear (login) become one refresh, not one a frame (0.18.8 loop brake)
					CU.After(0.2, function()
						gearRefresh = false
						CU:Refresh("item")
					end)
				end)
			end
			local e = {
				link = link,
				itemID = itemID,
				score = (Scoring.Score(stats, weights, level)),
				kind = def and def.kind,
			}
			-- a one-hander: worth less in the off hand (its DPS counts as off-hand DPS)
			if e.kind == "1h" then
				e.mainScore = e.score
				e.offScore = (Scoring.Score(Scoring.AsOffhand(stats), weights, level))
				if slot == 17 then e.score = e.offScore end
			end
			equipped[slot] = e
		end
	end
	return equipped
end

-- Your best gear, counting what is in your bags: a bag item that beats what you wear (and that you can
-- wear now) becomes the item to beat, so the auction house never suggests something worse than gear you
-- already own. Rings and trinkets keep the best two; weapons the best set (a two-hander, or main + off hand).
local GetBagLink = (C_Container and C_Container.GetContainerItemLink) or GetContainerItemLink
local BagSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots

-- What the upgrade verdicts depend on in your gear: the items you wear and the gear in your bags.
-- UNIT_INVENTORY_CHANGED fires for many things that change neither (durability, a hunter's ammo on
-- every shot); comparing this text first skips those re-evaluations.
function Engine.GearSignature()
	local parts = {}
	for slot = 1, 18 do parts[#parts + 1] = GetInventoryItemLink("player", slot) or "-" end
	if GetBagLink and BagSlots then
		for bag = 0, 4 do
			for i = 1, BagSlots(bag) or 0 do
				local link = GetBagLink(bag, i)
				if link then
					local _, _, _, equipLoc = GetItemInfoInstant(link)
					if Scoring.EQUIP[equipLoc] then parts[#parts + 1] = link end
				end
			end
		end
	end
	return table.concat(parts, ",")
end

-- The gear in your bags (item links), for the snapshot of this character the alts tab uses.
function Engine.BagGearLinks()
	local out = {}
	if not (GetBagLink and BagSlots) then return out end
	for bag = 0, 4 do
		for i = 1, BagSlots(bag) or 0 do
			local link = GetBagLink(bag, i)
			if link then
				local _, _, _, equipLoc = GetItemInfoInstant(link)
				if Scoring.EQUIP[equipLoc] then out[#out + 1] = link end
			end
		end
	end
	return out
end

function Engine:SnapshotOwned(ctx)
	local owned = {}
	for slot, e in pairs(ctx.wornBase or ctx.equipped) do owned[slot] = e end
	if not ctx.bagLinks and not (GetBagLink and BagSlots) then return owned end
	local pairsSeen = {}
	-- weapons: worn ones first, so they win ties
	local weapons = {}
	-- what you really wear (ctx.wornBase: when a fishing pole or such was left out, the bags fill in afterwards)
	local base, rules = ctx.wornBase or ctx.equipped, CU.WeaponRules
	for _, s in ipairs({ 16, 17 }) do
		local e = base[s]
		if e and e.kind then weapons[#weapons + 1] = rules.WornAs(ctx, s, e) end
	end
	-- hit and expertise over their caps count for nothing here too (player report 2026-12-02, Scoring.CapWaste): a
	-- bag item whose score is hit you can't use doesn't beat what you wear. Without ctx.hit / ctx.exp (set after this
	-- when a fishing pole is worn): the plain scores, as before.
	local hit, exp = ctx.hit, ctx.exp
	local function waste(e)
		if not (hit or exp) or not (e and e.link) then return 0 end
		local st = Engine.ItemStats(e.link)
		if not st then return 0 end
		local worn = not e.fromBags
		return Scoring.CapWaste(hit, hit and Scoring.HitOf(st, hit.kind) or 0, worn) + Scoring.CapWaste(exp, st.EXPERTISE or 0, worn)
	end
	local function capped(e) return e.score - waste(e) end
	-- a bag item against the one in the slot: exact against what you wear (HitDelta: you take the worn one's hit off),
	-- else (two bag items) each without its hit over the cap
	local function better(e, o)
		if not o then return true end
		if (hit or exp) and not o.fromBags and e.link and o.link then
			local se, so = Engine.ItemStats(e.link), Engine.ItemStats(o.link)
			if se and so then
				return e.score - o.score + Scoring.HitDelta(hit, hit and Scoring.HitOf(se, hit.kind) or 0, hit and Scoring.HitOf(so, hit.kind) or 0)
					+ Scoring.HitDelta(exp, se.EXPERTISE or 0, so.EXPERTISE or 0) > 0
			end
		end
		return capped(e) > capped(o)
	end
	local bagLinks = ctx.bagLinks or Engine.BagGearLinks()
	do
		for _, link in ipairs(bagLinks) do
			local itemID, equipLoc, classID, subclassID, minLevel, _
			if link then
				itemID, _, _, equipLoc, _, classID, subclassID = GetItemInfoInstant(link)
				_, _, _, _, minLevel = GetItemInfo(link)
			end
			local def = equipLoc and Scoring.EQUIP[equipLoc]
			local resolved = def and rules.Resolve(ctx, classID, subclassID, equipLoc)
			if ctx.unread and resolved and itemID and not minLevel then ctx.unread[itemID] = true end
			if resolved and Engine.WeaponAllowed(ctx.weaponPref, def.kind) and minLevel and minLevel <= ctx.level
				and Scoring.CanUse(ctx.class, ctx.level, classID, subclassID, equipLoc, itemID) and Engine.SkillFits(ctx, itemID, link)
				and Engine.HandOK(equipLoc, ctx.canDualWield) and not Scoring.Useless(ctx.class, classID, subclassID)
				and rules.ArmorOK(ctx, classID, subclassID, equipLoc)
				and (ctx.who or rules.RequirementsMet(link, itemID)) then
				local stats = Engine.ItemStats(link)
				if stats then stats = rules.StatsFor(stats, equipLoc, resolved) end
				def = Scoring.EQUIP[resolved]
				local e = stats and { link = link, itemID = itemID, score = (Scoring.Score(stats, ctx.weights, ctx.level)),
					kind = def.kind, fromBags = true }
				if e and e.score > 0 then
					if def[1] == 16 or def[1] == 17 then
						e.unique = Engine.UniqueID(itemID) ~= nil
						if def.kind == "1h" then
							e.mainScore = e.score
							e.offScore = (Scoring.Score(Scoring.AsOffhand(stats), ctx.weights, ctx.level))
						end
						weapons[#weapons + 1] = e
					elseif def.pair then
						local list = pairsSeen[def[1]]
						if not list then
							list = {}
							for _, s in ipairs({ def[1], def[2] }) do if owned[s] then list[#list + 1] = owned[s] end end
							pairsSeen[def[1]] = list
						end
						local dup = false
						for _, o in ipairs(list) do if o.itemID == itemID and Engine.UniqueID(itemID) then dup = true end end
						if not dup then list[#list + 1] = e end
					elseif better(e, owned[def[1]]) then
						owned[def[1]] = e
					end
				end
			end
		end
	end
	-- weapons: the best set of worn + bags (all of them kept for weapon pairs, Engine.BestPairs)
	ctx.ownedWeapons = weapons
	owned[16], owned[17] = Scoring.BestWeaponSet(weapons, ctx.canDualWield, (hit or exp) and waste or nil)
	-- rings and trinkets: the two best of worn + bags
	for first, list in pairs(pairsSeen) do
		local val = {}
		for _, e in ipairs(list) do val[e] = capped(e) end
		table.sort(list, function(a, b) return val[a] > val[b] end)
		local def = Scoring.EQUIP[first == 11 and "INVTYPE_FINGER" or "INVTYPE_TRINKET"]
		owned[def[1]], owned[def[2]] = list[1], list[2]
	end
	return owned
end

-- Weapon sets: one item at a time can't answer "is a two-hander or a main hand + an off hand the better buy?"
-- (a single one-hander is compared with a whole two-hander, and an off hand alone with an empty hand). This
-- finds the best main hand + off hand sets (two one-handers, a one-hander and a shield, or a caster's
-- one-hander and off-hand item) from the scan, your bags and what you wear - yours cost nothing, at least one
-- item comes from the auction house, so "keep your sword, buy a dagger" is a set too - and compares each with
-- your current weapons (main hand + off hand, or your two-hander). The window sets the best set next to the
-- best two-hander. Each item stays under your max price. Returns the sets that are upgrades, best first by the
-- same rule as single items (most upgrade per gold, or the biggest in Rich mode).
--   ctx: Engine:AHContext(); candidates: CU.candidates; limit: how many to keep
local PAIR_SHORTLIST = 25
function Engine.BestPairs(ctx, candidates, limit)
	if ctx.weaponPref == "2h" then return {} end -- only two-handed weapons: no sets
	local rules = CU.WeaponRules
	local known = ctx.verdicts -- EvaluateAll's answer per type + slot
	local owned = ctx.owned or {}
	local mh, oh = owned[16], owned[17]
	local baseScore = (mh and mh.score or 0) + ((mh and mh.kind == "2h") and 0 or (oh and oh.score or 0))
	local mains, offs = {}, {}
	local function add(list, e) list[#list + 1] = e end
	for _, c in ipairs(candidates or {}) do
		local def = Scoring.EQUIP[c.equipLoc]
		local kind = def and def.kind
		local cost = Engine.Cost(c, ctx)
		local resolved, armorOK
		if kind == "1h" or kind == "mh" or kind == "oh" then
			local byType = known and known[c.equipLoc]
			local v = byType and byType[(c.classID or 99) * 100 + (c.subclassID or 99)]
			if v then
				resolved, armorOK = v.resolved, v.armor
			else
				resolved = rules.Resolve(ctx, c.classID, c.subclassID, c.equipLoc)
				armorOK = resolved and rules.ArmorOK(ctx, c.classID, c.subclassID, c.equipLoc)
			end
		end
		if resolved and armorOK and (kind == "1h" or kind == "mh" or kind == "oh") and c.minLevel <= (ctx.listLevel or ctx.level) and Engine.WithinLimits(c, ctx)
			and Scoring.CanUse(ctx.class, ctx.level, c.classID, c.subclassID, c.equipLoc, c.itemID)
			and Engine.SkillFits(ctx, c.itemID, c.link)
			and Engine.HandOK(c.equipLoc, ctx.canDualWield)
			and rules.ClassLineOK(ctx.class, c.itemID, c.link)
			then
			local forMain = (kind == "1h" or kind == "mh") and resolved ~= "INVTYPE_WEAPONOFFHAND"
			local forOff = kind == "oh" or (kind == "1h" and ctx.canDualWield and resolved ~= "INVTYPE_WEAPONMAINHAND")
			local uid = c.uid; if uid == nil then uid = Engine.UniqueID((GetItemInfoInstant(c.link))) end
			if forMain then
				local s = Scoring.Score(c.stats, ctx.weights, ctx.level)
				if s > 0 then add(mains, { c = c, link = c.link, score = s, price = c.price, cost = cost, stats = c.stats, uid = uid or nil }) end
			end
			if forOff then
				local st = kind == "1h" and Scoring.AsOffhand(c.stats) or c.stats
				local s = Scoring.Score(st, ctx.weights, ctx.level)
				if s > 0 then add(offs, { c = c, link = c.link, score = s, price = c.price, cost = cost, stats = c.stats, uid = uid or nil }) end
			end
		end
	end
	for _, w in ipairs(ctx.ownedWeapons or {}) do
		if w.link and w.kind ~= "2h" then
			local st = Engine.ItemStats(w.link)
			local item = { link = w.link, owned = true, worn = not w.fromBags, price = 0, cost = 0, stats = st,
				uid = (w.unique or Engine.UniqueID(w.itemID)) and w.itemID or nil }
			if w.kind == "1h" or w.kind == "mh" then
				add(mains, setmetatable({ score = w.mainScore or w.score }, { __index = item }))
			end
			if w.kind == "oh" or (w.kind == "1h" and ctx.canDualWield) then
				add(offs, setmetatable({ score = w.offScore or w.score }, { __index = item }))
			end
		end
	end
	if #mains == 0 or #offs == 0 then return {} end
	-- the best of each by score, plus everything you own (free), keeps the pairs to a few hundred
	local function shortlist(list)
		table.sort(list, function(a, b) return a.score > b.score end)
		local out = {}
		for i, e in ipairs(list) do if i <= PAIR_SHORTLIST or e.owned then out[#out + 1] = e end end
		return out
	end
	mains, offs = shortlist(mains), shortlist(offs)
	local oldHit = ctx.hit and Engine.HitIn(owned, { 16, 17 }, ctx.hit.kind) or 0
	local oldExp = ctx.exp and Engine.ExpertiseIn(owned, { 16, 17 }) or 0
	-- the % is of your weapons' score without their hit and expertise over the caps (Scoring.CapOld)
	local baseEff = Scoring.CapOld(Scoring.CapBase(ctx.hit, ctx.exp, owned, Engine.HitIn, Engine.ExpertiseIn),
		16, (not (mh and mh.kind == "2h")) and 17 or nil, baseScore)
	local results = {}
	for _, m in ipairs(mains) do
		for _, o in ipairs(offs) do
			local same = m.link == o.link and (m.owned == o.owned or m.uid) -- one auction is one item; a unique item once
			if not same and not (m.owned and o.owned) and not (m.uid and o.uid and m.uid == o.uid) then
				local score = m.score + o.score
				local gain = score - baseScore
				if ctx.exp then
					gain = gain + Scoring.HitDelta(ctx.exp, ((m.stats or {}).EXPERTISE or 0) + ((o.stats or {}).EXPERTISE or 0), oldExp)
				end
				if ctx.hit then
					gain = gain + Scoring.HitDelta(ctx.hit, Scoring.HitOf(m.stats, ctx.hit.kind) + Scoring.HitOf(o.stats, ctx.hit.kind), oldHit)
				end
				local pct = baseScore > 0 and gain / baseEff * 100 or 100
				if gain > 0 and pct >= (ctx.minGainPct or 0) then
					results[#results + 1] = { main = m, off = o, gain = gain, old = baseEff, score = score, pct = pct,
						price = m.price + o.price, cost = m.cost + o.cost, pair = true }
				end
			end
		end
	end
	Scoring.SortResults(results, Scoring.BaseCost(ctx.level), CU.db and CU.db.richMode)
	local out = {}
	for i = 1, math.min(limit or 40, #results) do out[i] = results[i] end
	return out
end

-- Hit on the items in some slots of a gear set (equipped or owned entries), toward the cap of `kind`.
function Engine.HitIn(entries, slots, kind)
	local total = 0
	for _, s in ipairs(slots) do
		local e = entries[s]
		if e and e.link then total = total + Scoring.HitOf(Engine.ItemStats(e.link), kind) end
	end
	return total
end

-- Your hit now and the cap it counts toward (Scoring.HitCap): hit on the gear you wear + hit talents.
-- Expertise on the items in these slots (for the expertise cap, Scoring.ExpertiseCap).
function Engine.ExpertiseIn(entries, slots)
	local total = 0
	for _, s in ipairs(slots) do
		local e = entries[s]
		local st = e and e.link and Engine.ItemStats(e.link)
		if st then total = total + (st.EXPERTISE or 0) end
	end
	return total
end
local ALL_SLOTS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }
-- { cur, cap, w } like ctx.hit, for Scoring.HitDelta (it works for any capped percent stat)
function Engine.ExpertiseContext(ctx)
	if ctx.weights.OLD_RULES then return nil end -- the "Old" weights: no expertise cap, as in 0.17.8
	if ctx.weights.PAWN_MODEL then return nil end -- the Pawn model: no cap (Scoring.PawnRules)
	if ctx.weights.FLB_MODEL then return nil end -- Forever Leveling BiS's weights: it has no expertise cap (FLBLink.lua)
	local w = Scoring.LevelWeight(ctx.weights, "EXPERTISE", Scoring.LevelFactor(ctx.level), ctx.level)
	if w <= 0 then return nil end
	return { cur = Engine.ExpertiseIn(ctx.equipped, ALL_SLOTS), cap = Scoring.ExpertiseCap(ctx.weights, ctx.level), w = w }
end

function Engine.HitContext(ctx)
	if ctx.weights.PAWN_MODEL then return nil end -- the Pawn model: no hit cap (Scoring.PawnRules)
	-- Forever Leveling BiS's weights: hit counts in full while levelling, as there; its caps at 60 (below)
	if ctx.weights.FLB_MODEL and (ctx.level or 60) < 60 then return nil end
	local w = Scoring.LevelWeight(ctx.weights, "HIT", Scoring.LevelFactor(ctx.level))
	if w <= 0 then return nil end
	local oh = ctx.equipped[Scoring.SLOTS.OFFHAND]
	local ohStats = oh and oh.link and Engine.ItemStats(oh.link)
	local dualWield = ctx.canDualWield and ohStats and (ohStats.OFFHAND_DPS or ohStats.DPS) and true or false
	local cap, kind = Scoring.HitCap(ctx.weights, ctx.level, dualWield)
	local cur = Engine.HitIn(ctx.equipped, { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }, kind)
	if CU.Talents then cur = cur + CU.Talents:Hit(kind, ctx.ranks) end
	local hit = { cur = cur, cap = cap, w = w, kind = kind }
	-- Forever Leveling BiS's caps at 60 (its GetWeights; a profile copied from its weights has none: ours above): the
	-- first cap, or hit worth its weight up to the first and FLB_OVER from there to the second (Scoring.HitDelta)
	local fw = ctx.weights
	if fw.FLB_MODEL and fw.FLB_CAP1 then
		if fw.FLB_CAP2 then hit.cap, hit.mid, hit.w2 = fw.FLB_CAP2, fw.FLB_CAP1, fw.FLB_OVER or 0
		else hit.cap = fw.FLB_CAP1 end
	end
	return hit
end

-- who: another character's saved snapshot (the alts tab, CU:SaveCharSnapshot); nil = the character you play.
function Engine:Context(spec, who)
	local _, class = UnitClass("player")
	local level = CU.PlayerLevel()
	if who then class, level = who.class, who.level end
	spec = spec or (who and CU:AltSpec(who)) or CU:GetSpec()
	local weights = CU:WeightsFor(spec, who)
	local unread = who and {} or nil
	local ctx = {
		unread = unread,
		who = who, ranks = who and (who.ranks or {}), -- an alt without saved talents has none, never yours (Y1)
		class = class, level = level, weights = weights, spec = spec,
		-- "only the best armor type" is for fighters: casters and healers wear whatever has their stats. Which one the
		-- spec is comes from its built-in table, not the weights in use (player report 2026-12-05: a Retribution
		-- Paladin's imported Pawn string, Strength not exactly 1 and spell power 1 or more, made it a caster and let
		-- cloth through; Protection's Questing table, spell power 1, did the same)
		strictArmor = CU.db.strictArmor and not Scoring.IsCasterSpec(spec and spec.weights or weights),
		minGainPct = CU.db.minGainPct,
		maxPrice = CU:GetBudget(who and who.level), -- an alt: the auto max price follows their level
		canDualWield = (who and who.dualWield and true or false) or (not who and CU.CanDualWield()),
		equipped = self:SnapshotEquipped(weights, level, who and (who.equipped or {}), unread),
		weaponPref = who and ((who.weaponPref or {})[spec.key] or "both") or CU:WeaponPref(spec),
		bagLinks = who and Engine.AltOwnedLinks(who), -- their bags, and what you bought for them in CU Alts
		vendorBack = CU.db.vendorBack and true or false,
		vendorMargin = CU.db.vendorMargin or 0,
	}
	-- "only one-handed weapons" while you wear a two-hander: it is on its way out, so main hand and off hand count
	-- as empty for the comparisons (one-handers and off-hand items are suggested as NEW); equippedAll keeps it
	-- for "Equipped" in tooltips
	Engine.DropUseless(ctx.equipped, class)
	ctx.equippedAll = ctx.equipped
	-- fishing poles, trained types, abilities and your ticks (WeaponRules.lua)
	local rules = CU.WeaponRules
	rules.Prepare(ctx)
	local dropMain = ctx.equipped[16] and rules.NotToBeat(ctx, 16, ctx.equipped[16])
	local dropOff = ctx.equipped[17] and rules.NotToBeat(ctx, 17, ctx.equipped[17])
	local kept, fishing = nil, false
	if dropMain or dropOff then -- rare, so the copy is only made then
		kept = {}
		for slot, e in pairs(ctx.equipped) do
			if not ((slot == 16 and dropMain) or (slot == 17 and dropOff)) then kept[slot] = e end
		end
		if dropMain then
			local _, _, _, _, _, cid, sub = GetItemInfoInstant(ctx.equipped[16].link)
			fishing = rules.IsPole(cid, sub)
		end
		-- a weapon an ability can't work with: that hand counts as empty, so what fixes it (also in your bags) is NEW
		ctx.equipped = kept
	end
	if fishing then
		-- a pole: your best weapons in the bags are the ones to beat (else every weapon you loot while fishing would
		-- be a "new upgrade")
		ctx.wornBase = kept
		local own = self:SnapshotOwned(ctx)
		local withBags = {}
		for slot, e in pairs(kept) do withBags[slot] = e end
		withBags[16], withBags[17] = own[16], own[17]
		ctx.equipped = withBags
	end
	local mh = ctx.equipped[Scoring.SLOTS.MAINHAND]
	if ctx.weaponPref == "1h" and mh and mh.kind == "2h" then
		local copy = {}
		for slot, e in pairs(ctx.equipped) do
			if slot ~= Scoring.SLOTS.MAINHAND and slot ~= Scoring.SLOTS.OFFHAND then copy[slot] = e end
		end
		ctx.equipped = copy
		if ctx.wornBase then
			local base = {}
			for slot, e in pairs(ctx.wornBase) do
				if slot ~= Scoring.SLOTS.MAINHAND and slot ~= Scoring.SLOTS.OFFHAND then base[slot] = e end
			end
			ctx.wornBase = base
		end
	end
	ctx.hit = Engine.HitContext(ctx)
	ctx.exp = Engine.ExpertiseContext(ctx)
	return ctx
end

-- The weapon setting (per spec, CU:WeaponPref): "both", "2h" (only two-handed weapons) or "1h" (only one-handed
-- weapons, with shields, off-hand weapons and held-in-off-hand items). False = this kind is not suggested.
-- What an item really costs you: its price, or with "count the vendor price back" on (ctx.vendorBack) its price
-- minus what a vendor pays for it later (never below 0). "Most upgrade per gold" uses this; the price shown is
-- still what you pay at the auction house.
function Engine.Cost(c, ctx)
	if ctx and ctx.vendorBack then return math.max(0, (c.price or 0) - (c.sell or 0)) end
	return c.price or 0
end

-- The two limits are separate (user decision 2026-11-19): the max price is what you pay at most, always; with the
-- vendor setting on, the price may also be at most "max above vendor price" (ctx.vendorMargin) over what a vendor
-- pays for the item. Both must hold.
function Engine.WithinLimits(c, ctx)
	if (c.price or 0) > ctx.maxPrice then return false end
	if ctx.vendorBack and Engine.Cost(c, ctx) > (ctx.vendorMargin or 0) then return false end
	return true
end

-- Gear you wear but get nothing from (Scoring.Useless: a hunter's thrown weapon) is worth 0 as the item to beat, so a
-- bow is never compared with it (bug review 2026-11-21, #10).
function Engine.DropUseless(equipped, class)
	for _, e in pairs(equipped) do
		if e.link then
			local _, _, _, _, _, cid, scid = GetItemInfoInstant(e.link)
			if Scoring.Useless(class, cid, scid) then e.score = 0 end
		end
	end
end

function Engine.WeaponAllowed(pref, kind)
	if pref == "2h" then return not (kind == "1h" or kind == "mh" or kind == "oh") end
	if pref == "1h" then return kind ~= "2h" end
	return true
end

-- Context for auction house suggestions: also knows your best gear in the bags (ctx.owned).
function Engine:AHContext(who)
	local ctx = self:Context(nil, who)
	ctx.owned = self:SnapshotOwned(ctx)
	-- the auction house compares with your best gear including your bags (ctx.owned), so the hit and expertise you
	-- already have are counted from that gear too, not only from what you wear (bug review 2026-11-21, #6)
	if ctx.hit then
		ctx.hit.cur = Engine.HitIn(ctx.owned, ALL_SLOTS, ctx.hit.kind) + (CU.Talents and CU.Talents:Hit(ctx.hit.kind, ctx.ranks) or 0)
	end
	if ctx.exp then ctx.exp.cur = Engine.ExpertiseIn(ctx.owned, ALL_SLOTS) end
	return ctx
end

-- Evaluates every candidate against the current spec, budget and gear.
-- Also notes per slot group why nothing was found (diag), so the window can say
-- "cheapest upgrade 18g" or "next upgrade at level 24" instead of just "none".
-- The level the list is for (user 2026-11-30: "justere hvilket level gear man vil se" in the Upgrades and Alts tabs;
-- design TODO-0.18.11.md section 2; "+10", user 2026-11-30): the character's level + CU.levelAhead (0-10,
-- CU:SetLevelAhead), at most 60. It lets items up to that level into this list (and the weapon pairs). The max price
-- is the one the player set (user 2026-11-30: no automatic max price; players choose what they pay, the addon finds
-- the best under it): over it the slot says "from 18g". The autoBudget branch below only matters for an old save
-- before the login step turns it into a fixed price (Core.lua).
-- Scores, weights, armor and weapon rules stay at the real level (ctx.level), so tooltips, bags and chat alerts
-- (CU.ctx) don't move, and an armor type learned at 40 is never suggested before you can wear it.
Engine.MAX_AHEAD = 10
function Engine.ListLevel(level)
	return math.min(60, (level or 1) + math.max(0, math.min(Engine.MAX_AHEAD, math.floor(tonumber(CU.levelAhead) or 0))))
end

function Engine:EvaluateAll(who)
	local ctx = self:AHContext(who)
	local listLevel = Engine.ListLevel(ctx.level)
	ctx.listLevel = listLevel
	-- an automatic max price follows the list's level (ctx.maxPrice is read only by this list and its weapon pairs);
	-- over it, the slot says "from 18g" as before
	if listLevel > ctx.level and CU.db.autoBudget then ctx.maxPrice = Scoring.AutoBudget(listLevel) end
	local results, diag = {}, {}
	for _, g in ipairs(Scoring.GROUPS) do diag[g.key] = { onAH = 0 } end

	local rules = CU.WeaponRules
	local Resolve, ArmorOK, strict = rules.Resolve, rules.ArmorOK, ctx.strictArmor
	-- hit and expertise over their caps: per slot of your gear, once per evaluation (Scoring.CapBase)
	local capOwned = Scoring.CapBase(ctx.hit, ctx.exp, ctx.owned, Engine.HitIn, Engine.ExpertiseIn)
	local capWorn -- the same for what you wear (only for "a better one in your bags"), made when needed
	-- a scan has thousands of items but only some dozens of type + slot: each is judged once per evaluation
	local verdicts = {}
	for _, c in ipairs(CU.candidates) do
		local def = Scoring.EQUIP[c.equipLoc]
		local v
		if def then
			local byType = verdicts[c.equipLoc]
			if not byType then byType = {}; verdicts[c.equipLoc] = byType end
			local id = (c.classID or 99) * 100 + (c.subclassID or 99)
			v = byType[id]
			if not v then
				v = { armor = not strict or ArmorOK(ctx, c.classID, c.subclassID, c.equipLoc) }
				v.resolved, v.why = Resolve(ctx, c.classID, c.subclassID, c.equipLoc)
				byType[id] = v
			end
		end
		if v and v.armor and Engine.WeaponAllowed(ctx.weaponPref, def.kind) and Scoring.CanUse(ctx.class, ctx.level, c.classID, c.subclassID, c.equipLoc, c.itemID) and Engine.SkillFits(ctx, c.itemID, c.link)
			and Engine.HandOK(c.equipLoc, ctx.canDualWield) and not Scoring.Useless(ctx.class, c.classID, c.subclassID)
			then
			local resolved, why = v.resolved, v.why
			local stats = c.stats
			if resolved and resolved ~= c.equipLoc then -- a one-hander that may only go in one hand
				def, stats = Scoring.EQUIP[resolved], rules.StatsFor(c.stats, c.equipLoc, resolved)
			end
			local d0 = diag[Scoring.SLOT_TO_GROUP[def[1]]]
			local score = 0
			if resolved then
				if d0 then d0.onAH = d0.onAH + 1 end
				score = Scoring.Score(stats, ctx.weights, ctx.level)
			elseif d0 and why ~= "pole" then
				d0[why] = (d0[why] or 0) + 1 -- untrained, typeoff or ability: the empty slot says so
			end
			if score > 0 then
				local uid = c.uid
				if uid == nil then uid = Engine.UniqueID((GetItemInfoInstant(c.link))) end
				uid = uid or nil
				local offScore = (resolved == "INVTYPE_WEAPON" and ctx.canDualWield)
					and (Scoring.Score(Scoring.AsOffhand(c.stats), ctx.weights, ctx.level)) or nil
				-- hit and expertise count only up to their caps: in the gain, in the slot it replaces and in the % (Compare)
				local newHit = ctx.hit and Scoring.HitOf(c.stats, ctx.hit.kind) or 0
				local newExp = c.stats.EXPERTISE or 0
				local gain, old, slot = Scoring.Compare(resolved, score, ctx.owned, ctx.canDualWield, uid, offScore, capOwned, newHit, newExp)
				if not gain and def.kind == "oh" and ctx.owned[16] and ctx.owned[16].kind == "2h" then
					d0 = diag[Scoring.SLOT_TO_GROUP[def[1]]]
					if d0 then d0.twoHand = true end
				end
				local pct = gain and (old > 0 and (gain / old * 100) or 100)
				if gain and gain <= 0 and ctx.owned[slot] and ctx.owned[slot].fromBags then
					-- an upgrade over what you wear, but you already have a better one in your bags
					capWorn = capWorn or Scoring.CapBase(ctx.hit, ctx.exp, ctx.equipped, Engine.HitIn, Engine.ExpertiseIn) or false
					local g2 = Scoring.Compare(resolved, score, ctx.equipped, ctx.canDualWield, uid, offScore, capWorn or nil, newHit, newExp)
					local d = diag[Scoring.SLOT_TO_GROUP[slot]]
					if g2 and g2 > 0 and d then d.inBags = ctx.owned[slot].link end
				end
				if gain and gain > 0 and pct >= ctx.minGainPct then
					local d = diag[Scoring.SLOT_TO_GROUP[slot]]
					if c.minLevel > listLevel then
						if d and (not d.nextLevel or c.minLevel < d.nextLevel) then d.nextLevel = c.minLevel end
					elseif c.price > ctx.maxPrice then
						if d and (not d.cheapest or c.price < d.cheapest) then d.cheapest = c.price end
					elseif not Engine.WithinLimits(c, ctx) then
						-- under your max price, but more than your limit above the vendor price: says so on its own
						-- (bug review 2026-11-21, #7: "from 1g" under a 2g max price was confusing)
						local over = Engine.Cost(c, ctx)
						if d and (not d.overVendor or over < d.overVendor) then d.overVendor = over end
					elseif not rules.ClassLineOK(ctx.class, c.itemID, c.link) then
						-- a class line on the tooltip the game's data files don't have (WeaponRules.ClassLineOK): never listed
					else
						results[#results + 1] = {
							link = c.link, name = c.name, icon = c.icon, quality = c.quality, price = c.price,
							cost = Engine.Cost(c, ctx), sell = c.sell,
							reqLevel = c.minLevel, equipLoc = c.equipLoc,
							score = score, old = old, gain = gain, pct = pct, slot = slot,
						}
					end
				end
			end
		end
	end
	Scoring.SortResults(results, Scoring.BaseCost(ctx.level), CU.db.richMode)
	ctx.verdicts = verdicts -- the sets use the same answers
	ctx.pairs = Engine.BestPairs(ctx, CU.candidates, 40)
	ctx.verdicts = nil
	return results, Scoring.GroupResults(results), ctx, diag
end
