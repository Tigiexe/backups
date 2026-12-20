-- PawnLink.lua: with "Use Pawn's stat weights" on and the Pawn addon installed, Pawn decides what an item is worth.
-- User, 2026-11-21: "if you choose Pawn, you get the best gear by Pawn's weights". So Cheap Upgrades asks Pawn itself
-- for each item's value with the Pawn scale you choose for the spec (Pawn's own functions, called at run time:
-- PawnGetItemData reads the item the way Pawn does, PawnGetItemValue values it with the scale). Nothing from Pawn is
-- copied into this addon. Cheap Upgrades still finds the items, their prices, and which slot an item goes in.
-- The scale: the one you chose under Stat weights; by default Pawn's own scale for the spec when you show it in Pawn,
-- else the one scale you made and show in Pawn (when there is exactly one, not for another class), else Pawn's own one.
-- Until Pawn has read an item (a scan has thousands, read a few per frame), the item counts as the scale's values x
-- its stats, the Pawn way (Scoring.PawnRules); the list updates when Pawn has read them.
local _, CU = ...
local Scoring = CU.Scoring

local PawnLink = {}
CU.PawnLink = PawnLink

-- Pawn keeps its "initialized" flag local, so look at its saved scales instead. Before Pawn has set up
-- its built-in scales they have no values and are not active, and FindScale skips them.
function PawnLink.Ready()
	return type(_G.PawnCommon) == "table" and type(_G.PawnCommon.Scales) == "table"
end

local function Visible(name)
	if type(_G.PawnIsScaleVisible) ~= "function" then return false end
	local ok, v = pcall(_G.PawnIsScaleVisible, name)
	return ok and v or false
end

local function Usable(s)
	return type(s) == "table" and type(s.Values) == "table" and (not s.Provider or s.ProviderActive)
end

function PawnLink.Label(name)
	if type(_G.PawnGetScaleLocalizedName) == "function" then
		local ok, l = pcall(_G.PawnGetScaleLocalizedName, name)
		if ok and l then return l end
	end
	return name
end

-- Pawn's built-in scale for a class and spec (Pawn numbers the specs in talent tab order, like our spec lists).
-- Only Pawn's own scales (they have a Provider), whether or not you show them in Pawn; a visible one first.
function PawnLink.FindScale(classID, specID)
	if not (PawnLink.Ready() and classID and specID) then return nil end
	local best, bestRank
	for name, s in pairs(_G.PawnCommon.Scales) do
		if Usable(s) and s.Provider and s.ClassID == classID and s.SpecID == specID then
			local rank = Visible(name) and 1 or 2
			if not bestRank or rank < bestRank or (rank == bestRank and name < best) then best, bestRank = name, rank end
		end
	end
	return best
end

-- The scales you can choose for a spec: Pawn's own one for the spec, and every scale you show in Pawn that is not
-- for another class. Sorted by their name in Pawn, Pawn's own one first.
function PawnLink.Candidates(classID, specID)
	if not PawnLink.Ready() then return {} end
	local own = PawnLink.FindScale(classID, specID)
	local out = {}
	for name, s in pairs(_G.PawnCommon.Scales) do
		if Usable(s) and name ~= own and Visible(name) and (s.ClassID == nil or s.ClassID == classID) then
			out[#out + 1] = name
		end
	end
	table.sort(out, function(a, b) return PawnLink.Label(a):lower() < PawnLink.Label(b):lower() end)
	if own then table.insert(out, 1, own) end
	return out
end

-- The scale used for a spec: your choice (when Pawn still has it), else the default described at the top.
function PawnLink.ChooseScale(classID, specID, chosen)
	if not PawnLink.Ready() then return nil end
	if chosen and Usable(_G.PawnCommon.Scales[chosen]) then return chosen end
	local own = PawnLink.FindScale(classID, specID)
	if own and Visible(own) then return own end
	local list = PawnLink.Candidates(classID, specID)
	local mine = {}
	for _, name in ipairs(list) do -- scales you made (Pawn's own ones for other specs don't count)
		if name ~= own and not _G.PawnCommon.Scales[name].Provider then mine[#mine + 1] = name end
	end
	if #mine == 1 then return mine[1] end
	return own -- nil: no guess; the built-in weights, and the menu offers the Pawn scales
end

local function SpecID(class, specKey)
	for i, s in ipairs(Scoring.SPECS[class] or {}) do if s.key == specKey then return i end end
end

-- Our weights from the Pawn scale for this spec (for the stat list, and for items Pawn has not read yet), the
-- scale's name in Pawn and its internal name; nil when Pawn has none. chosen: the scale you picked, or nil.
local valueCache, scaleSig = {}, {}
function PawnLink.Weights(class, specKey, classID, chosen)
	local name = PawnLink.ChooseScale(classID, SpecID(class, specKey), chosen)
	if not name then return nil end
	local values = _G.PawnCommon.Scales[name].Values
	local w, n = Scoring.FromPawn(values)
	if n == 0 then return nil end
	-- a scale changed in Pawn: its item values are counted again
	local sig = {}
	for k, v in pairs(values) do sig[#sig + 1] = tostring(k) .. "=" .. tostring(v) end
	table.sort(sig)
	sig = table.concat(sig, ",")
	if scaleSig[name] ~= sig then scaleSig[name], valueCache[name] = sig, nil end
	return w, PawnLink.Label(name), name
end

---------------------------------------------------------------------------
-- Item values from Pawn
---------------------------------------------------------------------------
-- Pawn's data for an item link: { stats, level, socket } (its stats without enchants and gems, as Pawn compares
-- upgrades), or false when Pawn can't read it. Reading means a tooltip, so only a few are read at once: the rest wait
-- in a queue that is read a few per frame, and Cheap Upgrades updates its list when the queue is done.
local itemData, queue, queued = {}, {}, {}
local SYNC_PER_FRAME, QUEUE_PER_FRAME = 20, 40 -- 20: all your gear (18) at once
local frameTime, syncLeft = nil, SYNC_PER_FRAME

-- /cu status times Pawn's work for us (user 2026-11-30, a CPU report with Pawn on): "pawn read" per item Pawn reads
-- (its tooltip), "pawn value" per value Pawn works out, "pawn queue" per frame the queue runs (its reads included).
local WorkStart, WorkDone = CU.WorkStart or function() return 0 end, CU.WorkDone or function() end

local function Read(link)
	if type(_G.PawnGetItemData) ~= "function" then return false end
	local t0 = WorkStart()
	local ok, item = pcall(_G.PawnGetItemData, link)
	WorkDone("pawn read", t0)
	if not ok or type(item) ~= "table" then return false end
	local stats = item.UnenchantedStats or item.Stats
	if type(stats) ~= "table" then return false end
	return { stats = stats, level = item.Level, socket = item.UnenchantedSocketBonusStats or item.SocketBonusStats }
end

-- A time limit per frame as well (user 2026-11-30, measured with 0.18.16-test1: Pawn reads ~0.5 ms an item, 40 a frame
-- = up to 31 ms a frame for ~340 frames after a scan). The queue stops once it has used QUEUE_MS in a frame (at least
-- one item a frame): the same items, the same values, spread over more frames. PawnLink.clock: for the tests.
PawnLink.QUEUE_MS = 4
PawnLink.clock = function() return (CU.WorkStart or function() return 0 end)() end

local ticker
local function Tick()
	local n = 0
	local t0 = WorkStart()
	local c0 = PawnLink.clock()
	while #queue > 0 and n < QUEUE_PER_FRAME and (n == 0 or PawnLink.clock() - c0 < PawnLink.QUEUE_MS) do
		local link = table.remove(queue)
		queued[link] = nil
		if itemData[link] == nil then itemData[link] = Read(link) end
		n = n + 1
	end
	WorkDone("pawn queue", t0)
	if #queue == 0 and ticker then
		ticker:SetScript("OnUpdate", nil)
		-- the list again, now with Pawn's values
		if CU.Refresh and CU.db then CU:SafeCall(CU.Refresh, CU) end -- the full list only with the window open (audit)
	end
end
PawnLink.ProcessQueue = function() while #queue > 0 do Tick() end end
PawnLink.QueueSize = function() return #queue end
function PawnLink.ClearItems() itemData, queue, queued, valueCache = {}, {}, {}, {} end

local function Data(link)
	local d = itemData[link]
	if d ~= nil then return d end
	local now = GetTime and GetTime()
	if now ~= frameTime then frameTime, syncLeft = now, SYNC_PER_FRAME end
	if syncLeft > 0 then -- a tooltip or your own gear: read now
		syncLeft = syncLeft - 1
		d = Read(link)
		itemData[link] = d
		return d
	end
	if not queued[link] then
		queued[link] = true
		queue[#queue + 1] = link
		if not ticker and CreateFrame then ticker = CreateFrame("Frame") end
		if ticker then ticker:SetScript("OnUpdate", Tick) end
	end
	return nil
end

-- How far Pawn's own value is from our stand-in (the scale's values x the stats we read), per item Pawn values: for
-- /cu status (user 2026-11-30, "tidsloft plus sammenligning"), to choose a safe margin before asking Pawn about fewer
-- items. Counted once per item and scale; nothing is decided from it.
local compare = { n = 0, higher5 = 0, higher25 = 0, lower25 = 0, onlyPawn = 0, onlyOwn = 0, maxRatio = 1, worst = nil }
PawnLink.compare = compare
local function Compare(own, pawn, link)
	own, pawn = tonumber(own) or 0, tonumber(pawn) or 0
	compare.n = compare.n + 1
	if own <= 0 then
		if pawn > 0 then compare.onlyPawn = compare.onlyPawn + 1 end
		return
	end
	if pawn <= 0 then compare.onlyOwn = compare.onlyOwn + 1; return end
	local ratio = pawn / own
	if ratio > 1.05 then compare.higher5 = compare.higher5 + 1 end
	if ratio > 1.25 then compare.higher25 = compare.higher25 + 1 end
	if ratio < 0.75 then compare.lower25 = compare.lower25 + 1 end
	if ratio > compare.maxRatio then compare.maxRatio, compare.worst = ratio, link end
end
PawnLink.CompareLine = function()
	local c = compare
	if c.n == 0 then return "Pawn vs own estimate: -" end
	return ("Pawn vs own estimate: %d items; Pawn higher by >5%% %d, >25%% %d; Pawn lower by >25%% %d; only Pawn > 0 %d, only own > 0 %d; largest Pawn / own x%.2f%s"):format(
		c.n, c.higher5, c.higher25, c.lower25, c.onlyPawn, c.onlyOwn, c.maxRatio, c.worst and (" (" .. tostring(c.worst) .. ")") or "")
end

-- Pawn's value of an item (its stats table from Engine.ItemStats) with a scale, or nil while Pawn has not read it.
-- Without normalisation, so it is on the same footing as the stand-in (the scale's values x the stats).
-- own: the stand-in score (Scoring.Score), only for the comparison above.
function PawnLink.ItemValue(stats, scale, own)
	local link = Scoring.LinkOf[stats]
	if not (link and scale and type(_G.PawnGetItemValue) == "function") then return nil end
	local cache = valueCache[scale]
	if cache and cache[link] ~= nil then return cache[link] or nil end
	local d = Data(link)
	if d == nil then return nil end -- queued
	local v = false
	if d then
		local t0 = WorkStart()
		local ok, value = pcall(_G.PawnGetItemValue, d.stats, d.level, d.socket, scale, false, true, true)
		WorkDone("pawn value", t0)
		if ok and type(value) == "number" then v = value end
	end
	cache = cache or {}
	valueCache[scale] = cache
	cache[link] = v
	if own ~= nil then Compare(own, v or 0, link) end
	return v or nil
end
Scoring.PawnValue = PawnLink.ItemValue
