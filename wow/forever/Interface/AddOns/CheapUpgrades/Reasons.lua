-- Reasons.lua: why each stat weight is what it is - for the "Why these weights" settings page.
-- Every text is built from the same data the weights come from (the spec's table, the levelling model's caps, the
-- talent changes, WoW Forever's rules in stats.md), so it changes with the spec, your level and your talents.
-- English only for now (the translations are paused).
local _, CU = ...
local L = CU.L

local Reasons = {}
CU.Reasons = Reasons

local GREY, GOLD = "|cffaaaaaa", "|cffffd100"

-- the order stats are listed in (as the Stat weights page)
local ORDER = { "STRENGTH", "AGILITY", "STAMINA", "INTELLECT", "SPIRIT",
	"ATTACK_POWER", "FERAL_ATTACK_POWER", "RANGED_ATTACK_POWER", "SPELL_POWER", "HEALING",
	"ARCANE_DAMAGE_DONE", "FIRE_DAMAGE_DONE", "FROST_DAMAGE_DONE", "HOLY_DAMAGE_DONE", "NATURE_DAMAGE_DONE", "SHADOW_DAMAGE_DONE",
	"HIT", "CRIT", "HASTE", "EXPERTISE", "MP5", "SPELL_PENETRATION",
	"ARMOR", "DEFENSE", "DODGE", "PARRY", "BLOCK", "BLOCK_VALUE", "HEALTH",
	"DPS", "OFFHAND_DPS", "RANGED_DPS" }
local RANK = {}
for i, s in ipairs(ORDER) do RANK[s] = i end

-- stats the sims measure (damage specs), as opposed to the ones set by hand or by the levelling model
local SIMMED = { STRENGTH = true, AGILITY = true, ATTACK_POWER = true, RANGED_ATTACK_POWER = true, FERAL_ATTACK_POWER = true,
	SPELL_POWER = true, HIT = true, CRIT = true, HASTE = true, EXPERTISE = true, DPS = true, OFFHAND_DPS = true }
local MANA = { INTELLECT = true, SPIRIT = true, MP5 = true }
-- WoW Forever: attack power per Strength (2 for these classes, 1 for the others)
local STR_AP2 = { WARRIOR = true, PALADIN = true, SHAMAN = true, DRUID = true }
local SHIELD = { WARRIOR = true, PALADIN = true, SHAMAN = true }

local function num(v) return ("%g"):format(math.floor(v * 1000 + 0.5) / 1000) end

-- the spec's main stat (the one worth 1) and its role
local function Anchor(w)
	for _, s in ipairs({ "STRENGTH", "AGILITY", "SPELL_POWER", "HEALING", "STAMINA" }) do
		if w[s] == 1 then return s end
	end
	return "STRENGTH"
end
local function Role(w)
	if (w.HEALING or 0) >= 1 then return "healer" end
	if (w.STAMINA or 0) >= 1 then return "tank" end
	return "damage"
end

-- points of a stat per 1% crit at a level (PlayerExpectedStat via ClassData), or nil
local function PerPercent(list, level)
	return list and level and list[math.max(1, math.min(60, math.floor(level)))]
end

-- The lines for one spec: { { stat, value (table), atLevel (what it counts at your level), text } }, a header,
-- and where the weights come from. class / level: yours by default.
function Reasons:ForSpec(spec, class, level)
	local S = CU.Scoring
	class = class or CU:GetClass()
	level = level or CU.PlayerLevel()
	local w, source, changes = CU:GetWeights(spec)
	w = w or {}
	local id = class .. "." .. spec.key
	-- Forever Leveling BiS's own weights (not a profile copied from them): named once, as FLB's (test4's in-game check
	-- 2026-12-11 read 'Your own value (Forever Leveling BiS "Forever Leveling BiS")')
	local flbLabel = source and source:match('^Forever Leveling BiS "(.*)"$')
	local own = source and (source:find("^your profile") or source:find("^Pawn scale") or flbLabel)
	local old = source and source:find("(Old)", 1, true)
	-- Pure Sim (review 2026-11-21): its own simulations and levelling rows (Scoring.PureSimSpec)
	local pureSpec = source and source:find("(Pure Sim)", 1, true) and S.PureSimSpec(class, spec)
	-- Questing (tanks): the damage side of the tank sims (Scoring.QuestingSpec)
	local questSpec = source and source:find("(Questing)", 1, true) and S.QuestingSpec(class, spec)
	-- the main stat and the role come from the spec's own table (Pure Sim's or Questing's when in use), not from the
	-- weights in use: talents move those off 1 (a hunter's Lightning Reflexes: Agility 1.15; a bear without Heart of the
	-- Wild: Stamina 0.83), and your own profile can have any size (review of 0.18.22, R2)
	local specTable = (pureSpec and pureSpec.weights) or (questSpec and questSpec.weights) or spec.weights or w
	local anchor, role = Anchor(specTable), Role(specTable)
	local anchorName = S.StatLabel(anchor)
	local listHit -- the list's hit cap for this spec (Engine:Context), read when the hit line is made
	local changed = {}
	for _, c in ipairs(changes or {}) do changed[c.stat] = c end
	local caps = CU.LevellingCaps and CU.LevellingCaps[id]
	local lvData = (pureSpec and pureSpec.levelling) or (questSpec and questSpec.levelling) or (CU.LevellingData and CU.LevellingData[id])
	local agiCrit = CU.ClassData and CU.ClassData.agiCrit and CU.ClassData.agiCrit[class]
	local intCrit = CU.ClassData and CU.ClassData.intCrit and CU.ClassData.intCrit[class]
	local factor = S.LevelFactor(level)
	local out = {}
	for stat, v in pairs(w) do
		if type(v) == "number" and v > 0 and not S.HIDDEN[stat] and RANK[stat] then
			local parts = {}
			local function add(t) parts[#parts + 1] = t end
			-- 1. where the number comes from
			if own then
				if not flbLabel then add(L["Your own value"] .. " (" .. source .. ").") end
				if S.PawnScaleOf[w] then
					add(L["Pawn itself values each item with this scale (sockets and all); this is the scale's value."])
				elseif w.PAWN_MODEL then
					add(L["Counted the way Pawn counts: points x value, the same at every level, no hit or expertise cap, procs and Use: effects not counted."])
				elseif w.FLB_MODEL then
					add(L["Forever Leveling BiS's value for this level, counted as it is: no level rules of Cheap Upgrades on top, hit capped only at level 60, no expertise cap; procs and Use: effects counted by Cheap Upgrades."])
				end
			elseif stat == anchor then
				add(L["The main stat of %s: every other weight says how many points of %s one point of that stat is worth."]:format(spec.name, anchorName))
			elseif MANA[stat] and lvData and role ~= "healer" then
				add(L["Levelling model: how many more mobs per hour you kill with it, counting the time you spend drinking."])
				if caps and stat == "SPIRIT" and caps.model > caps.cap then
					add(L["The model gave %s x %s; capped at %s, because Spirit's value depends on how you play (casting non-stop or resting), and players found it far too high."]:format(num(caps.model), anchorName, num(caps.cap)))
				elseif caps and caps.model > caps.cap and stat ~= "SPIRIT" then
					add(L["Its mana part is scaled down with Spirit's cap; a part that adds damage in a fight (talents, spell crit) is kept."])
				end
			elseif role == "healer" then
				add(L["Healer model from the game's spell data: half healing per second, half mana efficiency, over 60 seconds."])
				if stat == "INTELLECT" and v >= 2 * (w.HEALING or 1) - 1e-9 then
					add(L["Capped at 2 x healing: the model's full value (3 to 5.5 x) assumes you heal non-stop until out of mana."])
				end
			elseif role == "tank" and (SIMMED[stat] or stat == "DODGE" or stat == "PARRY" or stat == "BLOCK" or stat == "BLOCK_VALUE"
				or stat == "DEFENSE" or stat == "ARMOR" or stat == "HEALTH" or MANA[stat]) then
				add(L["Tank simulation (wowsims for WoW Forever): half the damage you deal, half the damage you don't take."])
			elseif questSpec and (SIMMED[stat] or stat == "BLOCK" or stat == "BLOCK_VALUE" or stat == "DEFENSE") then
				add(L["Questing: the damage half of the tank simulation (wowsims for WoW Forever, 60-second fights). One more point added as much damage as %s %s."]:format(num(v), anchorName))
			elseif stat == "STAMINA" or stat == "ARMOR" then
				add(L["Set by hand for levelling, not simulated: a little more survival between pulls."])
			elseif stat == "RANGED_DPS" and class ~= "HUNTER" then
				add(L["Set by hand: a ranged weapon or wand counts a little while levelling (pulling, finishing mobs)."])
			elseif stat == "DPS" and role == "damage" and anchor == "SPELL_POWER" then
				add(L["Set by hand: a caster's melee weapon damage barely matters."])
			elseif pureSpec and (SIMMED[stat] or stat:find("_DAMAGE_DONE$") or stat == "SPELL_PENETRATION") then
				local melee = role == "damage" and anchor ~= "SPELL_POWER" and class ~= "HUNTER"
				add(L["Pure Sim: simulated with the newest wowsims for WoW Forever: %s alone with its own buffs, wowsims' own build for the spec, a level 60 target, 30-second fights%s. One more point added as much damage as %s %s."]:format(
					spec.name, melee and L[", standing in front of the mob (it can parry and block)"] or "", num(v), anchorName))
			elseif stat:find("_DAMAGE_DONE$") then
				add(L["Set by hand: about the share of your spell damage from that school, times Spell Power's weight."])
			elseif SIMMED[stat] then
				add(L["Simulated with wowsims for WoW Forever: %s alone with its own buffs, level 60 gear and a level 60 target, 60-second fights. One more point added as much damage as %s %s."]:format(spec.name, num(v), anchorName))
			end
			-- 2. what the stat does on WoW Forever (game data, Forever guides; stats.md)
			if stat == "STRENGTH" then
				add(L["%d attack power per point for your class."]:format(STR_AP2[class] and 2 or 1)
					.. (SHIELD[class] and (" " .. L["With a shield also 1 block value per 20 Strength."]) or ""))
			elseif stat == "AGILITY" then
				local p, p60 = PerPercent(agiCrit, level), agiCrit and agiCrit[60]
				local base60 = ({ WARRIOR = 20, PALADIN = 19.8, HUNTER = 52.9, ROGUE = 29, SHAMAN = 19.7, DRUID = 20, PRIEST = 20, MAGE = 19.5, WARLOCK = 20 })[class]
				local t = base60 and p and (L["1%% crit per %s Agility at level %d (%s at 60; the game's own table)."]):format(num(base60 / p), level, num(base60)) or ""
				if class == "ROGUE" then t = t .. " " .. L["Also 1 attack power."]
				elseif class == "HUNTER" then t = t .. " " .. L["Also 2 ranged and 1 melee attack power."]
				elseif spec.key == "CAT" then t = t .. " " .. L["Also 1 attack power in Cat Form."] end
				add(t .. " " .. (role == "tank" and L["And 2 armor, and dodge."] or L["And 2 armor."]))
			elseif stat == "STAMINA" then add(L["10 health per point."])
			elseif stat == "INTELLECT" then
				local share = (not w.PAWN_MODEL and not w.FLB_MODEL) and S.IntCritShare(w) or 0 -- the Pawn and FLB models: no level rule
				local p = PerPercent(intCrit, level)
				add(L["15 mana per point."] .. ((share > 0 and p) and (" " .. L["For spell users also spell crit: %s x as much per point at level %d as at 60 (the game's own table)."]:format(num(p), level)) or ""))
			elseif stat == "SPIRIT" then
				add(L["Mana while not casting (wowsims: 6.25 + Spirit/8 per second; the game files don't hold this formula)."])
			elseif stat == "MP5" then add(L["Mana every 5 seconds, also while casting."])
			elseif (stat == "HIT" or stat == "EXPERTISE") and (w.PAWN_MODEL or (w.FLB_MODEL and (stat == "EXPERTISE" or level < 60))) then
				add(stat == "HIT" and L["Fewer misses."] or L["Removes dodge and parry."])
			elseif stat == "HIT" then
				-- the cap the list uses (Engine.HitContext): the dual wield cap only with an off-hand weapon worn, not
				-- merely learned (review of 0.18.22, R1: a warrior with a two-hander read 27% while the list used 8%)
				if listHit == nil then
					local ctx = CU.Engine and CU.Engine.Context and CU.Engine:Context(spec)
					listHit = ctx and ctx.hit or false
				end
				local cap, kind
				if listHit then cap, kind = listHit.cap, listHit.kind else cap, kind = S.HitCap(w, level, false) end
				add(L["Counts up to the hit cap: %s%% (%s) at level %d, against %s."]:format(num(cap), kind == "spell" and L["spells"] or L["attacks"], level,
					level >= 60 and L["a boss 3 levels above you"] or L["mobs of your level"]))
			elseif stat == "EXPERTISE" then
				add(L["Removes dodge and parry; counts up to %s%% at level %d."]:format(num(S.ExpertiseCap(w, level)), level))
			elseif stat == "CRIT" then add(L["One crit for spells and attacks on WoW Forever."])
			elseif stat == "HASTE" then
				add(L["Attack and casting speed (and the global cooldown)."])
				-- Pure Sim casters: haste keeps only part of its fight value (PureSimData.hasteShare, tools/new/gen_new.py)
				local share = pureSpec and CU.PureSimData.hasteShare and CU.PureSimData.hasteShare[id]
				if share then
					add(L["Counted at %s of its value in a fight: casting faster also spends mana faster, so you drink more while levelling (levelling model)."]:format(num(share)))
				end
			elseif stat == "DPS" then add(L["Main-hand weapon damage per second; 14 attack power = 1 DPS."])
			elseif stat == "OFFHAND_DPS" then add(L["Off-hand weapon damage (half damage, more misses when dual wielding)."])
			elseif stat == "RANGED_DPS" then add(L["Ranged weapon damage per second."])
			elseif stat == "ARMOR" then add(L["Less damage taken."])
			elseif stat:find("_DAMAGE_DONE$") then add(L["Spell damage for the spells of that school only."])
			elseif stat == "SPELL_PENETRATION" then
				add(L["On WoW Forever it also adds damage against mobs without resistance (wowsims, from Forever combat logs), except to spells that hit all or nothing (Frostbolt) and most damage over time."])
			end
			-- 3. what changes it for you
			if changed[stat] then
				add(GREY .. L["Changed by your talents (%s): %s -> %s."]:format(changed[stat].talents, num(changed[stat].from), num(changed[stat].to)) .. "|r")
			end
			local at = S.LevelWeight(w, stat, factor, level)
			if math.abs(at - v) > 0.0005 then
				local why = (stat == "AGILITY" or stat == "INTELLECT") and L["its crit share follows the crit a point gives at your level"]
					or L["percent stats count less while levelling, when one percent is a smaller share of your damage"]
				add(GREY .. L["At level %d it counts %s (%s)."]:format(level, num(at), why) .. "|r")
			end
			if old and (stat == "AGILITY" or stat == "INTELLECT" or stat == "EXPERTISE") then
				add(GREY .. L["Old rules: level 60's crit per point at every level, no expertise cap."] .. "|r")
			end
			out[#out + 1] = { stat = stat, value = v, atLevel = at, text = table.concat(parts, " ") }
		end
	end
	table.sort(out, function(a, b) return RANK[a.stat] < RANK[b.stat] end)
	return { spec = spec, source = source, label = flbLabel or source, lines = out }
end

-- The page's text: one spec, or every spec of your class side by side per stat (keys = nil).
function Reasons:Text(specKeys)
	local S = CU.Scoring
	local class = CU:GetClass()
	local specs = {}
	for _, sp in ipairs(S.SPECS[class] or {}) do
		if not specKeys or specKeys[sp.key] then specs[#specs + 1] = sp end
	end
	local level = CU.PlayerLevel()
	local all = {}
	for i, sp in ipairs(specs) do all[i] = self:ForSpec(sp, class, level) end
	local lines = {}
	if #specs == 1 then
		local r = all[1]
		lines[#lines + 1] = GOLD .. r.spec.name .. "|r" .. GREY .. "  (" .. (r.label or "?") .. ", " .. L["level %d"]:format(level) .. ")|r"
		lines[#lines + 1] = " "
		for _, e in ipairs(r.lines) do
			lines[#lines + 1] = GOLD .. S.StatLabel(e.stat) .. "|r  " .. num(e.value)
			lines[#lines + 1] = "    " .. e.text
		end
		return table.concat(lines, "\n")
	end
	-- every spec: per stat, the values side by side, then each spec's reason
	lines[#lines + 1] = GOLD .. L["All specs"] .. "|r" .. GREY .. "  (" .. L["level %d"]:format(level) .. ")|r"
	lines[#lines + 1] = " "
	local byStat, stats = {}, {}
	for i, r in ipairs(all) do
		for _, e in ipairs(r.lines) do
			if not byStat[e.stat] then byStat[e.stat] = {}; stats[#stats + 1] = e.stat end
			byStat[e.stat][i] = e
		end
	end
	table.sort(stats, function(a, b) return RANK[a] < RANK[b] end)
	for _, stat in ipairs(stats) do
		local vals = {}
		for i, r in ipairs(all) do
			local e = byStat[stat][i]
			vals[#vals + 1] = r.spec.name .. " " .. (e and num(e.value) or "0")
		end
		lines[#lines + 1] = GOLD .. S.StatLabel(stat) .. "|r  " .. table.concat(vals, GREY .. "  ·  |r")
		for i, r in ipairs(all) do
			local e = byStat[stat][i]
			if e then lines[#lines + 1] = "    " .. GREY .. r.spec.name .. ":|r " .. e.text end
		end
	end
	return table.concat(lines, "\n")
end
