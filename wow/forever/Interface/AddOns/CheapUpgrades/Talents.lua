-- Talents.lua: reads your talents (only the ones in TalentData that change what a stat is worth) and
-- adjusts the built-in weights of a simulated spec to them (Scoring.TalentWeights).
-- Read-only: it never changes your talents. If the game gives no talent data, nothing is adjusted.
local _, CU = ...

local Talents = {}
CU.Talents = Talents
Talents.FIRST_LEVEL = 10 -- the first talent point (TraitCurrencySource, build 71037)
Talents.version = 0 -- bumped whenever the talents are read again, so cached weights are rebuilt

-- the game may hide some values from addons ("secret" values); treat those as missing
local function Plain(v)
	if v == nil then return nil end
	if issecretvalue and issecretvalue(v) then return nil end
	return v
end

local function Call(f, ...)
	if type(f) ~= "function" then return nil end
	local ok, a = pcall(f, ...)
	if ok then return Plain(a) end
end

local function ActiveConfig()
	if C_ClassTalents and C_ClassTalents.GetActiveConfigID then
		local id = Call(C_ClassTalents.GetActiveConfigID)
		if id then return id end
	end
	if C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup then
		local group = Call(C_SpecializationInfo.GetActiveSpecGroup)
		return group and Call(C_SpecializationInfo.GetCombatConfigIDForSpecGroup, group)
	end
end

-- Your ranks in the talents that matter: [definition ID] = rank. nil when the talents can't be read.
function Talents:Read()
	local data = CU.TalentData
	if not (data and C_Traits and C_Traits.GetConfigInfo) then return nil end
	local configID = ActiveConfig()
	local config = configID and Call(C_Traits.GetConfigInfo, configID)
	if type(config) ~= "table" or type(config.treeIDs) ~= "table" then return nil end
	local ranks, nodes, points = {}, 0, {}
	local ruleTalents, ruleDefs = {}, CU.WeaponRules and CU.WeaponRules.TALENTS or {}
	for _, treeID in ipairs(config.treeIDs) do
		for _, nodeID in ipairs(Call(C_Traits.GetTreeNodes, treeID) or {}) do
			local node = Call(C_Traits.GetNodeInfo, configID, nodeID)
			if type(node) == "table" then
				nodes = nodes + 1
				local entryID = (node.activeEntry and node.activeEntry.entryID) or (node.entryIDs and node.entryIDs[1])
				local entry = entryID and Call(C_Traits.GetEntryInfo, configID, entryID)
				local defID = type(entry) == "table" and Plain(entry.definitionID) or nil
				local rank = Plain(node.ranksPurchased) or Plain(node.activeRank) or Plain(node.currentRank) or 0
				if defID and ruleDefs[defID] and rank > 0 then ruleTalents[ruleDefs[defID]] = true end -- for WeaponRules
				if defID and data.talents[defID] and rank > 0 then ranks[defID] = rank end
				-- points per talent tree (every talent, TalentData.treeOf): your own tree, for Talents:Weights
				local tree = defID and data.treeOf and data.treeOf[defID]
				if tree and rank > 0 then points[tree] = (points[tree] or 0) + rank end
			end
		end
	end
	if nodes == 0 then return nil end
	self.points = points
	self.ruleTalents = ruleTalents
	return ranks
end

-- Hit from your talents (Precision ...): kind "phys" for attacks, "spell" for spells, in percent.
-- ranks: another character's saved talent ranks (the alts tab); nil = yours.
function Talents:Hit(kind, ranks)
	local data = CU.TalentData
	ranks = ranks or self:Ranks()
	if not (data and ranks) then return 0 end
	local total = 0
	for defID, rank in pairs(ranks) do
		local t = data.talents[defID]
		for _, e in ipairs(t and t.effects or {}) do
			if e.t == "hit" and e.kind == kind then total = total + (e.r[math.min(rank, t.max)] or 0) end
		end
	end
	return total
end

-- Cached until the talents change (Invalidate).
function Talents:Ranks()
	if self.cached == nil then
		local ok, ranks = pcall(self.Read, self)
		self.cached = (ok and ranks) or false
	end
	return self.cached or nil
end

function Talents:Invalidate()
	self.cached = nil
	self.points = nil
	self.ruleTalents = nil
	self.version = self.version + 1
	self.weightCache = nil
end

-- The built-in weights of `spec` adjusted to your talents: weights, changes, skipped - or nil when there is
-- nothing to adjust (not a simulated spec, talents unreadable, or the setting is off).
-- Another character's spec weights with their saved talent ranks (the alts tab), at their level. Not cached.
-- mainTree: their tree (saved since 0.18.6), false = no points spent, nil = not saved.
function Talents:WeightsFor(spec, class, ranks, level, mainTree)
	if not (spec and ranks and CU.TalentData and CU.db and CU.db.talentWeights ~= false) then return nil end
	-- a Pure Sim spec (Scoring.PureSimSpec) carries the talents its table was simulated with
	local ref = spec.talentRef or CU.TalentData.specs[(class or "?") .. "." .. spec.key]
	if not ref then return nil end
	-- as for you (Talents:Weights): only a spec of their own tree; a tree nobody saved adjusts nothing (X6)
	if ref.tree then
		if mainTree and mainTree ~= ref.tree then return nil end
		if mainTree == nil and (level or 60) >= self.FIRST_LEVEL then return nil end
	end
	local form = (spec.key == "CAT" or spec.key == "BEAR") and spec.key or nil
	local base = CU.Scoring.WeightsAtLevel(spec, class, level)
	local w, changes = CU.Scoring.TalentWeights(base, CU.TalentData, ref, ranks, form)
	if #changes == 0 then return base end
	return w
end

-- The talent tree with most of your points (TalentData.treeOf), or nil before you have any.
function Talents:MainTree(points)
	points = points or (self:Ranks() and self.points)
	local best, n = nil, 0
	for tree, p in pairs(points or {}) do if p > n then best, n = tree, p end end
	return best
end

function Talents:Weights(spec)
	if not (spec and CU.TalentData and CU.db and CU.db.talentWeights ~= false) then return nil end
	local class = CU:GetClass()
	local ref = spec.talentRef or CU.TalentData.specs[(class or "?") .. "." .. spec.key]
	if not ref then return nil end
	local ranks = self:Ranks()
	if not ranks then return nil end
	-- only a spec in your own talent tree is adjusted to your talents: a Shadow priest looking at Discipline (a spec
	-- button, a spec you follow) gets Discipline's own weights, not Discipline adjusted for Shadow talents
	-- (bug review 2026-11-21, #3)
	local main = self:MainTree()
	if main and ref.tree and main ~= ref.tree then return nil end
	self.weightCache = self.weightCache or {}
	local cacheKey = spec.model and (spec.key .. ":" .. spec.model) or spec.key
	local hit = self.weightCache[cacheKey]
	if hit then return hit[1], hit[2], hit[3] end
	local form = (spec.key == "CAT" or spec.key == "BEAR") and spec.key or nil
	-- the spec's table at your level (the levelling model's Intellect, Spirit and MP5 below 60)
	local base = CU.Scoring.WeightsAtLevel(spec, class, CU.PlayerLevel())
	local w, changes, skipped = CU.Scoring.TalentWeights(base, CU.TalentData, ref, ranks, form)
	if #changes == 0 and base ~= spec.weights then w = base end
	self.weightCache[cacheKey] = { w, changes, skipped }
	return w, changes, skipped
end

-- re-read when talents, level or the character change
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "TRAIT_CONFIG_UPDATED", "PLAYER_TALENT_UPDATE",
	"CHARACTER_POINTS_CHANGED", "PLAYER_LEVEL_UP", "ACTIVE_PLAYER_SPECIALIZATION_CHANGED",
	-- dual spec: the other talent group's talents, and the bag badges follow its spec (CU:BagSpecKey)
	"ACTIVE_TALENT_GROUP_CHANGED" }) do
	pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(cuFrame, event)
	CU.CountEvent(event, cuFrame)
	Talents:Invalidate()
	if event ~= "PLAYER_ENTERING_WORLD" and CU.db then
		-- several of these fire together: evaluate once a moment later
		Talents.token = (Talents.token or 0) + 1
		local token = Talents.token
		-- not before the login step (3 s): it merges the realm keys first, and then evaluates with these talents (O4)
		CU.After(0.5, function() if token == Talents.token and CU.loginDone then CU:Refresh("talents") end end)
	end
end)
