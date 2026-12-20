-- FLBLink.lua: with "Use Forever Leveling BiS's stat weights" on and that addon installed, its weights value the items.
-- User 2026-12-08: "Byg trin 1" (CheapUpgrades-plans/research-flb-weights-2026-12-08.md). Forever Leveling BiS (FLB)
-- has an API for other addons, ForeverLevelingBiS_API ("You may call this API from any addon", its API.md; copying
-- its weights or data needs its author's permission, so none of them is in this addon or its tests). Cheap Upgrades
-- asks it, while the game runs, for its weights for a class, spec and level (GetWeights) and counts them with the item
-- stats it reads itself (Scoring.FromFLB, the FLB_MODEL rules):
--   - the weights are for your level already (FLB has a table every 5 levels, from its levelling model), so Cheap
--     Upgrades' level rules (percent stats at level / 60, Agility's and Intellect's crit by level) are not added;
--   - hit has no cap below 60 (FLB counts it in full while levelling); at 60 FLB's own caps (8% attacks, 17% spells,
--     27% for a dual wielder's white swings, with its lower value between the first two); no expertise cap;
--   - procs and Use: effects are Cheap Upgrades' own (ProcData), valued with FLB's weights;
--   - FLB's weapon speed and dagger weights have no stat here and are left out, so weapons can rank differently
--     than in FLB's own tooltip (FLB's own value per item, ScoreItem, is not used).
-- Spec keys match one to one (SPEC). The weapon setup (only Enhancement's weights depend on it): FLB's own for its
-- spec lines (main spec and off specs), else the spec's default. FLB gives a profile you picked in it for any
-- character of your class, so an alt of your class gets your FLB profile for that spec.
local _, CU = ...
local Scoring = CU.Scoring

local FLBLink = {}
CU.FLBLink = FLBLink

-- our spec keys -> FLB's (its API.md, "GetSpecs")
local SPEC = {
	WARRIOR = { ARMS = "arms", FURY = "fury", PROT = "protection" },
	PALADIN = { HOLY = "holy", PROT = "protection", RET = "retribution" },
	HUNTER = { BM = "beastmastery", MM = "marksmanship", SV = "survival", SVMELEE = "survivalmelee" },
	ROGUE = { ASSA = "assassination", COMBAT = "combat", SUB = "subtlety" },
	PRIEST = { DISC = "discipline", HOLY = "holy", SHADOW = "shadow" },
	SHAMAN = { ELE = "elemental", ENH = "enhancement", RESTO = "restoration" },
	MAGE = { ARCANE = "arcane", FIRE = "fire", FROST = "frost" },
	WARLOCK = { AFFLI = "affliction", DEMO = "demonology", DESTRO = "destruction" },
	DRUID = { BALANCE = "balance", CAT = "feral", BEAR = "bear", RESTO = "restoration" },
}
FLBLink.SPEC = SPEC
FLBLink.NAME = "Forever Leveling BiS" -- the addon's name, as it calls itself (not translated)

local cache = {}      -- "class|spec|level|mine" -> { w, label, info, sig, args }
local lines = nil     -- FLB's spec lines (GetSpecLines), until it says something changed
local hooked, pending = false, false

local Changed -- below

-- The API when it is there and new enough (version 4: spec lines; its own example asks for 4). Listens to its changes
-- from the first time it is there.
local function API()
	local api = _G.ForeverLevelingBiS_API
	if type(api) ~= "table" or (tonumber(api.version) or 1) < 4 or type(api.GetWeights) ~= "function" then return nil end
	if not hooked and type(api.OnChanged) == "function" then
		hooked = true
		pcall(api.OnChanged, function() Changed() end)
	end
	return api
end

function FLBLink.Ready() return API() ~= nil end

-- The setup FLB uses for one of its spec lines with this spec (the main spec is line 1), or nil (the spec's default).
local function SetupFor(api, flbSpec)
	if lines == nil then
		local ok, l = false, nil
		if type(api.GetSpecLines) == "function" then ok, l = pcall(api.GetSpecLines) end
		lines = (ok and type(l) == "table") and l or false
	end
	for _, line in ipairs(lines or {}) do
		if type(line) == "table" and line.spec == flbSpec and type(line.setup) == "string" then return line.setup end
	end
	return nil
end

-- One text per set of weights, to see whether FLB changed them.
local function Sig(raw, info)
	local keys = {}
	for k, v in pairs(raw) do keys[#keys + 1] = tostring(k) .. "=" .. tostring(v) end
	table.sort(keys)
	local caps = {}
	for _, c in ipairs(type(info) == "table" and type(info.hitCaps) == "table" and info.hitCaps or {}) do
		caps[#caps + 1] = type(c) == "table" and tostring(c.cap) or "?"
	end
	return table.concat(keys, ",") .. "|" .. table.concat(caps, ",") .. "|" .. tostring(type(info) == "table" and info.source)
end

local function Fetch(api, class, specKey, level, mine)
	local flbSpec = SPEC[class] and SPEC[class][specKey]
	if not flbSpec then return nil end
	local setup = mine and SetupFor(api, flbSpec) or nil
	local ok, raw, info = pcall(api.GetWeights, class, flbSpec, level, setup)
	if not ok or type(raw) ~= "table" then return nil end
	local w, n = Scoring.FromFLB(raw, info)
	if n == 0 then return nil end
	local label = FLBLink.NAME
	if type(info) == "table" and info.profile and type(info.source) == "string" and info.source ~= "" then
		label = label .. " (" .. info.source .. ")"
	end
	return { w = w, label = label, info = type(info) == "table" and info or {}, sig = Sig(raw, info) }
end

-- Our weights from FLB for a class, spec and level (FLB_MODEL; Scoring.FromFLB), the name to show ("Forever Leveling
-- BiS", or with the FLB profile in use: "Forever Leveling BiS (name)") and FLB's info (fromLevel, toLevel); nil when
-- FLB isn't there, not ready yet (before its login), or has no weights for the spec. mine: the character you play
-- (its FLB spec lines decide the weapon setup); nil for an alt. The same table until FLB changes its weights.
function FLBLink.Weights(class, specKey, level, mine)
	local api = API()
	if not (api and class and specKey) then return nil end
	level = math.max(1, math.min(60, math.floor(tonumber(level) or 60)))
	local key = class .. "|" .. specKey .. "|" .. level .. "|" .. (mine and "1" or "0")
	local e = cache[key]
	if not e then
		e = Fetch(api, class, specKey, level, mine)
		if not e then return nil end -- not cached: FLB may be ready later
		e.args = { class, specKey, level, mine }
		cache[key] = e
	end
	return e.w, e.label, e.info
end

-- FLB says its answers may have changed (gear, level, spec, setup, weights, item data loading, bag changes): once
-- it has settled, the weights asked for so far are asked again, and only a real change updates the lists (so bag
-- changes and items loading don't make Cheap Upgrades work everything out again).
function FLBLink.Check()
	pending = false
	lines = nil
	-- turned off since: nothing to keep up to date (asked again if it is turned on)
	if not (CU.db and CU.db.useFLB == true) then cache = {} return false end
	local api = API()
	local changed = false
	local now = CU.PlayerLevel and CU.PlayerLevel()
	for key, e in pairs(cache) do
		if e.args[4] and e.args[3] ~= now then
			cache[key] = nil -- your weights at a level you have left: not asked again (the cache stays small)
		else
			local fresh = api and Fetch(api, e.args[1], e.args[2], e.args[3], e.args[4])
			if not fresh or fresh.sig ~= e.sig then
				cache[key] = nil
				changed = true
			end
		end
	end
	if changed and CU.AutoRun then CU:AutoRun("refresh", "flb") end
	return changed
end

Changed = function()
	lines = nil -- spec lines can change without the weights (a new off spec line)
	if pending or next(cache) == nil then return end
	pending = true
	if CU.After then CU.After(0.5, function() CU:SafeCall(FLBLink.Check) end) else FLBLink.Check() end
end
FLBLink.OnFLBChanged = function() Changed() end

function FLBLink.Clear() cache, lines = {}, nil end
function FLBLink.CacheSize() local n = 0 for _ in pairs(cache) do n = n + 1 end return n end
