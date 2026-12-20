-- Scoring.lua: stat weights, item scores and comparison with the gear you wear.
-- Kept free of UI so the logic can be tested outside the game.
local _, CU = ...
local L = CU.L

local Scoring = {}
CU.Scoring = Scoring

---------------------------------------------------------------------------
-- Stat names
---------------------------------------------------------------------------

-- Blizzard's GetItemStats keys (ITEM_MOD_STRENGTH_SHORT etc.) -> internal names.
local ALIASES = {
	DAMAGE_PER_SECOND = "DPS",
	RESISTANCE0 = "ARMOR",
	SPELL_DAMAGE_DONE = "SPELL_POWER",
	SPELL_HEALING_DONE = "HEALING",
	MANA_REGENERATION = "MP5",
	POWER_REGEN0 = "MP5",
	CRIT_SPELL = "SPELL_CRIT",
	HIT_SPELL = "SPELL_HIT",
	CRIT_MELEE = "CRIT",
	HIT_MELEE = "HIT",
	DEFENSE_SKILL = "DEFENSE",
	BLOCK_VALUE = "BLOCK_VALUE",
	CRIT_RANGED = "CRIT",       -- "with missile weapons": same stat for a hunter
	HIT_RANGED = "HIT",
	HEALTH_REGEN = "HP5",
	SPELL_HASTE_RATING = "SPELL_HASTE",
}

local nameCache = {}
function Scoring.NormaliseStat(key)
	local cached = nameCache[key]
	if cached then return cached end
	local s = key
	s = s:gsub("^ITEM_MOD_", "")
	s = s:gsub("_SHORT$", "")
	s = s:gsub("_NAME$", "")
	s = s:gsub("_RATING$", "")
	s = ALIASES[s] or s
	nameCache[key] = s
	return s
end

-- Pawn scale names -> internal names (for /cu pawn).
Scoring.PAWN_TO_STAT = {
	Strength = "STRENGTH", Agility = "AGILITY", Stamina = "STAMINA",
	Intellect = "INTELLECT", Spirit = "SPIRIT", Armor = "ARMOR",
	Dps = "DPS", MeleeDps = "DPS", RangedDps = "RANGED_DPS", FeralAp = "FERAL_ATTACK_POWER", Ap = "ATTACK_POWER", Rap = "RANGED_ATTACK_POWER",
	CritRating = "CRIT", HitRating = "HIT",
	SpellCritRating = "SPELL_CRIT", SpellHitRating = "SPELL_HIT",
	SpellPower = "SPELL_POWER", SpellDamage = "SPELL_POWER", Healing = "HEALING",
	Mp5 = "MP5", DefenseRating = "DEFENSE", DodgeRating = "DODGE",
	ParryRating = "PARRY", BlockRating = "BLOCK", BlockValue = "BLOCK_VALUE",
	HasteRating = "HASTE", SpellHasteRating = "SPELL_HASTE", ExpertiseRating = "EXPERTISE",
	Hp5 = "HP5", Health = "HEALTH", Mana = "MANA",
	ArcaneSpellDamage = "ARCANE_DAMAGE_DONE", FireSpellDamage = "FIRE_DAMAGE_DONE", FrostSpellDamage = "FROST_DAMAGE_DONE",
	HolySpellDamage = "HOLY_DAMAGE_DONE", NatureSpellDamage = "NATURE_DAMAGE_DONE", ShadowSpellDamage = "SHADOW_DAMAGE_DONE",
	SpellPenetration = "SPELL_PENETRATION",
}

-- Forever Leveling BiS's weight keys (its API's GetWeights, FLBLink.lua) -> internal names. Its spldmg is spell
-- damage, splheal healing and splpwr both (its tables keep splpwr = spldmg + splheal), so an item's "damage and
-- healing" (our SPELL_POWER + HEALING) is worth the same here as there. Its crit, hit, expertise, dodge, parry and
-- block are per 1%, like ours; its hastertng is per point of rating, 10 a 1% (FLB_HASTE_RATING). Its armor is base
-- armor, which our ARMOR holds (armorbonus, bonus armor, has the same value in its tables). Weapon speed, dagger and
-- reference keys and ranged hit have no stat of ours and are left out (FLBLink.lua).
Scoring.FLB_TO_STAT = {
	str = "STRENGTH", agi = "AGILITY", sta = "STAMINA", int = "INTELLECT", spi = "SPIRIT",
	atkpwr = "ATTACK_POWER", rgdatkpwr = "RANGED_ATTACK_POWER", feratkpwr = "FERAL_ATTACK_POWER",
	spldmg = "SPELL_POWER", splheal = "HEALING",
	arcsplpwr = "ARCANE_DAMAGE_DONE", firsplpwr = "FIRE_DAMAGE_DONE", frosplpwr = "FROST_DAMAGE_DONE",
	holsplpwr = "HOLY_DAMAGE_DONE", natsplpwr = "NATURE_DAMAGE_DONE", shasplpwr = "SHADOW_DAMAGE_DONE",
	splpen = "SPELL_PENETRATION", defrtng = "DEFENSE", block = "BLOCK_VALUE", armor = "ARMOR",
	manargn = "MP5", healthrgn = "HP5", dps = "DPS", ohDps = "OFFHAND_DPS", rangedDps = "RANGED_DPS",
	critPct = "CRIT", hitPct = "HIT", expPct = "EXPERTISE", dodgePct = "DODGE", parryPct = "PARRY", blockPct = "BLOCK",
}
local FLB_HASTE_RATING = 10
-- A stat FLB leaves out is worth 0 there ("Keys the spec doesn't value are missing, which means 0"): these would
-- otherwise get a value worked out from other stats here (DERIVED), so they are set to 0.
local FLB_ZERO = { "HASTE", "EXPERTISE", "OFFHAND_DPS", "RANGED_DPS", "HP5" }

-- FLB's weights (and its GetWeights info: the hit caps at level 60) -> our weights, marked FLB_MODEL, and how many
-- stats have a value. The caps as hidden keys: FLB_CAP1 (the first cap), FLB_CAP2 (the second, with FLB_OVER: what
-- 1% hit between the two is worth). A table without splpwr's parts (a profile made in FLB) uses splpwr for both.
function Scoring.FromFLB(values, info)
	local w, count = {}, 0
	for k, v in pairs(values or {}) do
		v = tonumber(v)
		local stat = Scoring.FLB_TO_STAT[k]
		if v and v == v and stat then
			w[stat] = v
			if v ~= 0 then count = count + 1 end
		end
	end
	local sp = tonumber(values and values.splpwr)
	if sp and sp == sp and w.SPELL_POWER == nil and w.HEALING == nil and sp ~= 0 then
		w.SPELL_POWER, w.HEALING = sp, sp
		count = count + 1
	end
	local haste = tonumber(values and values.hastertng)
	if haste and haste == haste and haste ~= 0 then w.HASTE = haste * FLB_HASTE_RATING; count = count + 1 end
	for _, stat in ipairs(FLB_ZERO) do if w[stat] == nil then w[stat] = 0 end end
	local caps = type(info) == "table" and type(info.hitCaps) == "table" and info.hitCaps or nil
	local c1 = caps and type(caps[1]) == "table" and tonumber(caps[1].cap)
	local c2 = caps and type(caps[2]) == "table" and tonumber(caps[2].cap)
	if c1 then
		w.FLB_CAP1 = c1
		if c2 and c2 > c1 then w.FLB_CAP2, w.FLB_OVER = c2, tonumber(values and values.hitPctOver) or 0 end
	end
	w.FLB_MODEL = 1
	return w, count
end

---------------------------------------------------------------------------
-- Weights per class and spec. Can be replaced per spec with a Pawn string (/cu pawn), and the Pawn
-- addon's scale for the spec is used when Pawn is installed.
--
-- Sources (github.com/wowsims/forever, MIT License, Copyright (c) 2022 wowsims team; game build 1.60.1.70888):
-- [solo sim] the 20 damage specs: our own wowsims simulation in a SOLO setup (CheapUpgrades-plans/tools):
--   no buffs, debuffs or consumables from others, a level 60 target, only the buffs a class gives itself,
--   60 s fights from full mana; Intellect, Spirit and MP5 from 30 s fights, where mana never runs out (they
--   count for what they do in the fight; the value of shorter drinking breaks is left out). Hit and
--   expertise are weighed below their caps; Scoring.HitCap applies the cap.
-- [tank sim] the 3 tanks: the same solo wowsims setup with defensive stats; each weight is half the damage
--   gained and half the survival gained (time to die = health / damage taken per second), stamina = 1.
-- [healer model] the 5 healers (wowsims cannot simulate healing in Forever): worked out from Forever's spell
--   and talent data (CheapUpgrades-plans/tools/healer_model.py) with a fixed spell mix per spec, a 60 s fight
--   from full mana, half healing per second and half healing per mana, healing = 1. No overhealing, no cooldowns.
-- All converted to our units: ratings to percent with Forever's rating table (1% = 14 crit, 10 hit, haste
-- or expertise, 12 dodge, 15 parry, 5 block rating), then divided by the spec's main stat.
-- Not simulated, levelling choices: stamina (0.2 for damage specs, 0.15 healers; warlocks more for Life Tap),
-- a little armor, and a wand or pulling weapon (RANGED_DPS) for those who don't live on a ranged weapon.
--
-- In WoW Forever crit, hit and haste count for spells and attacks alike (CRIT, HIT, HASTE). Old
-- "with spells" stats (SPELL_CRIT ...) are derived from these for casters, see DERIVED.
-- DPS = main hand (or two-hander) weapon DPS; OFFHAND_DPS = an off-hand-only weapon; RANGED_DPS = bow,
-- gun, crossbow, thrown or wand. FERAL_ATTACK_POWER = attack power in cat and bear form only.
-- Agility's crit share counts less below level 60, like crit itself (see AGILITY_NONCRIT below).
-- Check in game with /cu stats <itemlink> and /cu weights.
---------------------------------------------------------------------------
Scoring.SPECS = {
	WARRIOR = {
		-- [solo sim] wowsims solo, 60 s fights (Int/Spirit/MP5: 30 s, no running out of mana); + levelling stamina/armor/wand (not simulated)
		{ key = "ARMS", name = L["Arms"], weights = { STRENGTH=1, AGILITY=0.747, ATTACK_POWER=0.5, HIT=12.427, CRIT=14.866, HASTE=3.863, EXPERTISE=3.112, DPS=7.548, RANGED_DPS=0.2, STAMINA=0.2, ARMOR=0.01 } },
		-- [solo sim] wowsims solo, 60 s fights (Int/Spirit/MP5: 30 s, no running out of mana); + levelling stamina/armor/wand (not simulated)
		{ key = "FURY", name = L["Fury"], weights = { STRENGTH=1, AGILITY=0.908, ATTACK_POWER=0.5, HIT=13.087, CRIT=17.776, HASTE=7.935, EXPERTISE=8.564, DPS=4.313, OFFHAND_DPS=2.042, RANGED_DPS=0.2, STAMINA=0.2, ARMOR=0.01 } },
		-- [tank sim] wowsims solo, half damage / half survival (time to die), 60 s fights (Int/Spirit/MP5: 30 s)
		{ key = "PROT", name = L["Protection"], weights = { STRENGTH=0.324, AGILITY=0.425, STAMINA=1, ATTACK_POWER=0.15, HIT=5.137, CRIT=3.333, HASTE=2.045, EXPERTISE=10.602, DEFENSE=0.504, DODGE=4.278, PARRY=4.413, BLOCK=0.039, BLOCK_VALUE=0.473, ARMOR=0.031, HEALTH=0.1, DPS=1.045, RANGED_DPS=0.2 } },
	},
	PALADIN = {
		-- [healer model] worked out from the game data: half throughput / half mana efficiency, 60 s; Intellect at most 2 x healing (gen_weights_rest.py INT_CAP); + levelling stamina/armor/wand (not modelled)
		{ key = "HOLY", name = L["Holy"], weights = { HEALING=1, STAMINA=0.15, INTELLECT=2, SPIRIT=0.368, CRIT=16.795, HASTE=8.625, MP5=1.963, ARMOR=0.005, DPS=0.3 } },
		-- [tank sim] wowsims solo, half damage / half survival (time to die), 60 s fights (Int/Spirit/MP5: 30 s); [levelling] Int/Spirit/MP5 from the levelling model (kills per hour incl. drinking); [spirit cap] mana stats scaled so Spirit = 0.4 x SPELL_POWER (play-style dependent, see CheapUpgrades-plans/tools/levelling_cap.py)
		{ key = "PROT", name = L["Protection"], weights = { STRENGTH=0.188, AGILITY=0.518, STAMINA=1, INTELLECT=0.33, SPIRIT=0.108, SPELL_POWER=0.27, ATTACK_POWER=0.075, HIT=4.896, CRIT=2.389, HASTE=1.27, EXPERTISE=6.775, MP5=0.306, DEFENSE=0.931, DODGE=5.495, PARRY=5.772, BLOCK=3.496, BLOCK_VALUE=0.204, ARMOR=0.032, HEALTH=0.091, DPS=1.049 } },
		-- [solo sim] wowsims solo, 60 s fights (Int/Spirit/MP5: 30 s, no running out of mana); + levelling stamina/armor/wand (not simulated); [levelling] Int/Spirit/MP5 from the levelling model (kills per hour incl. drinking); [spirit cap] mana stats scaled so Spirit = 0.4 x STRENGTH (play-style dependent, see CheapUpgrades-plans/tools/levelling_cap.py)
		{ key = "RET", name = L["Retribution"], weights = { STRENGTH=1, AGILITY=0.629, INTELLECT=0.62, SPIRIT=0.4, MP5=1.089, SPELL_POWER=0.839, ATTACK_POWER=0.455, HIT=19.02, CRIT=13.553, HASTE=4.08, EXPERTISE=14.689, DPS=6.515, STAMINA=0.2, ARMOR=0.01, HOLY_DAMAGE_DONE=0.419 } },
	},
	HUNTER = {
		-- [solo sim] wowsims solo, 60 s fights (Int/Spirit/MP5: 30 s, no running out of mana); + levelling stamina/armor/wand (not simulated); [levelling] Int/Spirit/MP5 from the levelling model (kills per hour incl. drinking); [spirit cap] mana stats scaled so Spirit = 0.4 x AGILITY (play-style dependent, see CheapUpgrades-plans/tools/levelling_cap.py)
		{ key = "BM", name = L["Beast Mastery"], weights = { AGILITY=1, INTELLECT=0.375, SPIRIT=0.4, MP5=0.965, ATTACK_POWER=0.383, RANGED_ATTACK_POWER=0.383, HIT=12.523, CRIT=12.455, HASTE=4.545, EXPERTISE=5.603, RANGED_DPS=3.758, STAMINA=0.2, ARMOR=0.01 } },
		-- [solo sim] wowsims solo, 60 s fights (Int/Spirit/MP5: 30 s, no running out of mana); + levelling stamina/armor/wand (not simulated); [levelling] Int/Spirit/MP5 from the levelling model (kills per hour incl. drinking); [spirit cap] mana stats scaled so Spirit = 0.4 x AGILITY (play-style dependent, see CheapUpgrades-plans/tools/levelling_cap.py)
		{ key = "MM", name = L["Marksmanship"], weights = { AGILITY=1, INTELLECT=0.413, SPIRIT=0.4, MP5=0.981, ATTACK_POWER=0.382, RANGED_ATTACK_POWER=0.382, HIT=11.104, CRIT=12.319, HASTE=5.378, RANGED_DPS=3.388, STAMINA=0.2, ARMOR=0.01 } },
		-- [solo sim] wowsims solo, 60 s fights (Int/Spirit/MP5: 30 s, no running out of mana); + levelling stamina/armor/wand (not simulated); [levelling] Int/Spirit/MP5 from the levelling model (kills per hour incl. drinking); [spirit cap] mana stats scaled so Spirit = 0.4 x AGILITY (play-style dependent, see CheapUpgrades-plans/tools/levelling_cap.py)
		{ key = "SV", name = L["Survival"], weights = { STRENGTH=0.172, AGILITY=1, INTELLECT=0.461, SPIRIT=0.4, MP5=1.16, ATTACK_POWER=0.412, RANGED_ATTACK_POWER=0.24, HIT=4.287, CRIT=11.676, HASTE=11.598, EXPERTISE=3.661, DPS=2.321, RANGED_DPS=1.942, STAMINA=0.2, ARMOR=0.01 } },
		-- [solo sim] wowsims solo, 60 s fights (Int/Spirit/MP5: 30 s, no running out of mana); + levelling stamina/armor/wand (not simulated); [levelling] Int/Spirit/MP5 from the levelling model (kills per hour incl. drinking); [spirit cap] mana stats scaled so Spirit = 0.4 x AGILITY (play-style dependent, see CheapUpgrades-plans/tools/levelling_cap.py)
		{ key = "SVMELEE", name = L["Survival (Melee)"], weights = { STRENGTH=0.414, AGILITY=1, INTELLECT=0.631, SPIRIT=0.4, MP5=1.33, ATTACK_POWER=0.578, RANGED_ATTACK_POWER=0.164, HIT=11.182, CRIT=14.49, HASTE=5.926, EXPERTISE=15.619, DPS=3.76, OFFHAND_DPS=1.853, RANGED_DPS=0.883, STAMINA=0.2, ARMOR=0.01 } },
	},
	ROGUE = {
		-- [solo sim] wowsims solo, 60 s fights (Int/Spirit/MP5: 30 s, no running out of mana); + levelling stamina/armor/wand (not simulated)
		{ key = "ASSA", name = L["Assassination"], weights = { STRENGTH=0.593, AGILITY=1, ATTACK_POWER=0.593, HIT=8.392, CRIT=11.651, HASTE=4.2, EXPERTISE=7.714, DPS=4.6, OFFHAND_DPS=2.353, RANGED_DPS=0.3, STAMINA=0.2, ARMOR=0.01 } },
		-- [solo sim] wowsims solo, 60 s fights (Int/Spirit/MP5: 30 s, no running out of mana); + levelling stamina/armor/wand (not simulated)
		{ key = "COMBAT", name = L["Combat"], weights = { STRENGTH=0.657, AGILITY=1, ATTACK_POWER=0.657, HIT=7.974, CRIT=9.84, HASTE=7.959, EXPERTISE=7.381, DPS=5.624, OFFHAND_DPS=2.679, RANGED_DPS=0.3, STAMINA=0.2, ARMOR=0.01 } },
		-- [solo sim] wowsims solo, 60 s fights (Int/Spirit/MP5: 30 s, no running out of mana); + levelling stamina/armor/wand (not simulated)
		{ key = "SUB", name = L["Subtlety"], weights = { STRENGTH=0.637, AGILITY=1, ATTACK_POWER=0.637, HIT=8.844, CRIT=10.672, HASTE=4.525, EXPERTISE=6.585, DPS=5.046, OFFHAND_DPS=1.643, RANGED_DPS=0.3, STAMINA=0.2, ARMOR=0.01 } },
	},
	PRIEST = {
		-- [healer model] worked out from the game data: half throughput / half mana efficiency, 60 s; Intellect at most 2 x healing (gen_weights_rest.py INT_CAP); + levelling stamina/armor/wand (not modelled)
		{ key = "DISC", name = L["Discipline"], weights = { HEALING=1, STAMINA=0.15, INTELLECT=2, SPIRIT=1.183, CRIT=15.794, HASTE=16.561, MP5=3.784, ARMOR=0.002, RANGED_DPS=0.3 } },
		-- [healer model] worked out from the game data: half throughput / half mana efficiency, 60 s; Intellect at most 2 x healing (gen_weights_rest.py INT_CAP); + levelling stamina/armor/wand (not modelled)
		{ key = "HOLY", name = L["Holy"], weights = { HEALING=1, STAMINA=0.15, INTELLECT=2, SPIRIT=1.016, CRIT=6.447, HASTE=10.251, MP5=2.447, ARMOR=0.002, RANGED_DPS=0.3 } },
		-- [solo sim] wowsims solo, 60 s fights (Int/Spirit/MP5: 30 s, no running out of mana); + levelling stamina/armor/wand (not simulated); [levelling] Int/Spirit/MP5 from the levelling model (kills per hour incl. drinking); [spirit cap] mana stats scaled so Spirit = 0.8 x SPELL_POWER (play-style dependent, see CheapUpgrades-plans/tools/levelling_cap.py)
		{ key = "SHADOW", name = L["Shadow"], weights = { INTELLECT=0.239, SPIRIT=0.8, MP5=1.854, SPELL_POWER=1, HIT=11.305, CRIT=10.924, HASTE=11.132, RANGED_DPS=1, STAMINA=0.2, ARMOR=0.01, SHADOW_DAMAGE_DONE=1 } },
	},
	SHAMAN = {
		-- [solo sim] wowsims solo, 60 s fights (Int/Spirit/MP5: 30 s, no running out of mana); + levelling stamina/armor/wand (not simulated); [levelling] Int/Spirit/MP5 from the levelling model (kills per hour incl. drinking); [spirit cap] mana stats scaled so Spirit = 0.4 x SPELL_POWER (play-style dependent, see CheapUpgrades-plans/tools/levelling_cap.py)
		{ key = "ELE", name = L["Elemental"], weights = { INTELLECT=0.186, SPIRIT=0.4, SPELL_POWER=1, HIT=12.116, CRIT=6.409, HASTE=0.118, MP5=0.948, DPS=0.3, STAMINA=0.2, ARMOR=0.01, FIRE_DAMAGE_DONE=0.31, NATURE_DAMAGE_DONE=0.69 } },
		-- [solo sim] wowsims solo, 60 s fights (Int/Spirit/MP5: 30 s, no running out of mana); + levelling stamina/armor/wand (not simulated); [levelling] Int/Spirit/MP5 from the levelling model (kills per hour incl. drinking); [spirit cap] mana stats scaled so Spirit = 0.4 x STRENGTH (play-style dependent, see CheapUpgrades-plans/tools/levelling_cap.py)
		{ key = "ENH", name = L["Enhancement"], weights = { STRENGTH=1, AGILITY=0.472, INTELLECT=0.778, SPIRIT=0.4, MP5=1.245, SPELL_POWER=0.656, ATTACK_POWER=0.5, HIT=21.952, CRIT=14.443, HASTE=8.407, EXPERTISE=12.674, DPS=6.45, STAMINA=0.2, ARMOR=0.01, NATURE_DAMAGE_DONE=0.372 } },
		-- [healer model] worked out from the game data: half throughput / half mana efficiency, 60 s; Intellect at most 2 x healing (gen_weights_rest.py INT_CAP); + levelling stamina/armor/wand (not modelled)
		{ key = "RESTO", name = L["Restoration"], weights = { HEALING=1, STAMINA=0.15, INTELLECT=2, SPIRIT=0.734, CRIT=11.444, HASTE=9.753, MP5=2.349, ARMOR=0.005, DPS=0.3 } },
	},
	MAGE = {
		-- [solo sim] wowsims solo, 60 s fights (Int/Spirit/MP5: 30 s, no running out of mana); + levelling stamina/armor/wand (not simulated); [levelling] Int/Spirit/MP5 from the levelling model (kills per hour incl. drinking); [spirit cap] mana stats scaled so Spirit = 0.4 x SPELL_POWER (play-style dependent, see CheapUpgrades-plans/tools/levelling_cap.py)
		{ key = "ARCANE", name = L["Arcane"], weights = { INTELLECT=0.61, SPIRIT=0.4, SPELL_POWER=1, HIT=13.731, CRIT=9.098, HASTE=22.913, MP5=0.612, RANGED_DPS=0.8, STAMINA=0.2, ARMOR=0.002, ARCANE_DAMAGE_DONE=0.6, FIRE_DAMAGE_DONE=0.3, FROST_DAMAGE_DONE=0.4 } },
		-- [solo sim] wowsims solo, 60 s fights (Int/Spirit/MP5: 30 s, no running out of mana); + levelling stamina/armor/wand (not simulated); [levelling] Int/Spirit/MP5 from the levelling model (kills per hour incl. drinking); [spirit cap] mana stats scaled so Spirit = 0.4 x SPELL_POWER (play-style dependent, see CheapUpgrades-plans/tools/levelling_cap.py)
		{ key = "FIRE", name = L["Fire"], weights = { INTELLECT=0.174, SPIRIT=0.4, MP5=0.617, SPELL_POWER=1, HIT=13.791, CRIT=8.768, HASTE=13.576, RANGED_DPS=0.8, STAMINA=0.2, ARMOR=0.002, FIRE_DAMAGE_DONE=1 } },
		-- [solo sim] wowsims solo, 60 s fights (Int/Spirit/MP5: 30 s, no running out of mana); + levelling stamina/armor/wand (not simulated); [levelling] Int/Spirit/MP5 from the levelling model (kills per hour incl. drinking); [spirit cap] mana stats scaled so Spirit = 0.4 x SPELL_POWER (play-style dependent, see CheapUpgrades-plans/tools/levelling_cap.py)
		{ key = "FROST", name = L["Frost"], weights = { INTELLECT=0.141, SPIRIT=0.4, MP5=0.661, SPELL_POWER=1, HIT=13.563, CRIT=7.865, HASTE=5.967, RANGED_DPS=0.8, STAMINA=0.2, ARMOR=0.002, FROST_DAMAGE_DONE=1 } },
	},
	WARLOCK = {
		-- [solo sim] wowsims solo, 60 s fights (Int/Spirit/MP5: 30 s, no running out of mana); + levelling stamina/armor/wand (not simulated); [levelling] Int/Spirit/MP5 from the levelling model (kills per hour incl. drinking)
		{ key = "AFFLI", name = L["Affliction"], weights = { INTELLECT=0.109, SPIRIT=0.288, MP5=1.256, SPELL_POWER=1, HIT=6.23, CRIT=7.745, HASTE=6.137, RANGED_DPS=0.8, STAMINA=0.5, ARMOR=0.002, SHADOW_DAMAGE_DONE=1 } },
		-- [solo sim] wowsims solo, 60 s fights (Int/Spirit/MP5: 30 s, no running out of mana); + levelling stamina/armor/wand (not simulated); [levelling] Int/Spirit/MP5 from the levelling model (kills per hour incl. drinking); [spirit cap] mana stats scaled so Spirit = 0.4 x SPELL_POWER (play-style dependent, see CheapUpgrades-plans/tools/levelling_cap.py)
		{ key = "DEMO", name = L["Demonology"], weights = { INTELLECT=0.089, SPIRIT=0.4, MP5=1.563, SPELL_POWER=1, HIT=8.951, CRIT=5.685, HASTE=3.564, RANGED_DPS=0.8, STAMINA=0.8, ARMOR=0.002, FIRE_DAMAGE_DONE=0.2, SHADOW_DAMAGE_DONE=0.9 } },
		-- [solo sim] wowsims solo, 60 s fights (Int/Spirit/MP5: 30 s, no running out of mana); + levelling stamina/armor/wand (not simulated); [levelling] Int/Spirit/MP5 from the levelling model (kills per hour incl. drinking); [spirit cap] mana stats scaled so Spirit = 0.4 x SPELL_POWER (play-style dependent, see CheapUpgrades-plans/tools/levelling_cap.py)
		{ key = "DESTRO", name = L["Destruction"], weights = { INTELLECT=0.119, SPIRIT=0.4, SPELL_POWER=1, HIT=8.333, CRIT=6.854, HASTE=2.704, MP5=1.165, RANGED_DPS=0.8, STAMINA=0.3, ARMOR=0.002, FIRE_DAMAGE_DONE=0.5, SHADOW_DAMAGE_DONE=0.8 } },
	},
	DRUID = {
		-- [solo sim] wowsims solo, 60 s fights (Int/Spirit/MP5: 30 s, no running out of mana); + levelling stamina/armor/wand (not simulated); [levelling] Int/Spirit/MP5 from the levelling model (kills per hour incl. drinking); [spirit cap] mana stats scaled so Spirit = 0.4 x SPELL_POWER (play-style dependent, see CheapUpgrades-plans/tools/levelling_cap.py)
		{ key = "BALANCE", name = L["Balance"], weights = { INTELLECT=0.153, SPIRIT=0.4, MP5=0.733, SPELL_POWER=1, HIT=10.858, CRIT=9.094, HASTE=8.758, STAMINA=0.2, ARMOR=0.01, ARCANE_DAMAGE_DONE=0.68, NATURE_DAMAGE_DONE=0.32 } },
		-- [solo sim] wowsims solo, 60 s fights (Int/Spirit/MP5: 30 s, no running out of mana); + levelling stamina/armor/wand (not simulated)
		{ key = "CAT", name = L["Feral (Cat)"], noWeaponProcs = true, weights = { STRENGTH=1.048, AGILITY=1, ATTACK_POWER=0.477, FERAL_ATTACK_POWER=0.477, HIT=6.182, CRIT=10.685, HASTE=5.103, EXPERTISE=6.182, DPS=3.722, STAMINA=0.2, ARMOR=0.01 } },
		-- [tank sim] wowsims solo, half damage / half survival (time to die), 60 s fights (Int/Spirit/MP5: 30 s)
		{ key = "BEAR", name = L["Feral (Bear)"], noWeaponProcs = true, weights = { STRENGTH=0.457, AGILITY=0.585, STAMINA=1, ATTACK_POWER=0.229, FERAL_ATTACK_POWER=0.229, HIT=4.043, CRIT=4.925, HASTE=7.259, EXPERTISE=10.332, DEFENSE=0.981, DODGE=5.151, ARMOR=0.172, HEALTH=0.083, DPS=3.201 } },
		-- [healer model] worked out from the game data: half throughput / half mana efficiency, 60 s; Intellect at most 2 x healing (gen_weights_rest.py INT_CAP); + levelling stamina/armor/wand (not modelled)
		{ key = "RESTO", name = L["Restoration"], weights = { HEALING=1, STAMINA=0.15, INTELLECT=2, SPIRIT=0.899, CRIT=3.874, HASTE=10.707, MP5=2.5, ARMOR=0.005 } },
	},
}

-- Spell damage for one school ("+10 Fire Spell Damage") is worth part of the spec's spell power,
-- by how much of its damage comes from that school. Added to the weights above as <SCHOOL>_DAMAGE_DONE.
local SCHOOLS = {
	["MAGE.ARCANE"] = { ARCANE = 0.6, FROST = 0.4, FIRE = 0.3 },
	["MAGE.FIRE"] = { FIRE = 1 },
	["MAGE.FROST"] = { FROST = 1 },
	["WARLOCK.AFFLI"] = { SHADOW = 1 },
	["WARLOCK.DEMO"] = { SHADOW = 0.9, FIRE = 0.2 },
	["WARLOCK.DESTRO"] = { SHADOW = 0.8, FIRE = 0.5 },
	["PALADIN.PROT"] = { HOLY = 0.7 },
	["PALADIN.RET"] = { HOLY = 0.5 },
}
for class, specs in pairs(Scoring.SPECS) do
	for _, spec in ipairs(specs) do
		local sp = spec.weights.SPELL_POWER or 0
		for school, frac in pairs(SCHOOLS[class .. "." .. spec.key] or {}) do
			local k = school .. "_DAMAGE_DONE"
			if spec.weights[k] == nil then spec.weights[k] = math.floor(sp * frac * 100 + 0.5) / 100 end
		end
	end
end

-- Agility = attack power (and armor) + crit. The crit share is valued for level 60 and, like crit on
-- items, counts less while levelling, when a point of crit is a smaller share of your damage. The part
-- that is not crit is stored as AGILITY_NONCRIT; Score scales only the rest, by LevelFactor and by the crit a
-- point of Agility gives at your level (AgiCritRatio, the game's PlayerExpectedStat).
-- Tanks are left out (their agility is dodge and armor).
-- Weight keys that are not stats (hidden in lists, exports and profiles).
Scoring.HIDDEN = { AGILITY_NONCRIT = true, NO_WEAPON_PROCS = true, WCLASS = true, OLD_RULES = true, PAWN_MODEL = true,
	CASTER = true, MELEE_MAIN = true, FROM_SPEC = true, FLB_MODEL = true, FLB_CAP1 = true, FLB_CAP2 = true, FLB_OVER = true }

-- The "Old" built-in weights (CU:WeightModel): the same tables with the rules of 0.17.8 - Agility and Intellect give
-- level 60's crit at every level, no expertise cap. A marked copy; AgiCritRatio, IntCritShare and the expertise
-- context check the mark.
function Scoring.OldRules(w)
	if not w or w.OLD_RULES then return w end
	local c = {}
	for k, v in pairs(w) do c[k] = v end
	c.OLD_RULES = 1
	return c
end
Scoring.CLASS_CODE = { WARRIOR = 1, PALADIN = 2, HUNTER = 3, ROGUE = 4, PRIEST = 5, SHAMAN = 7, MAGE = 8, WARLOCK = 9, DRUID = 11 }
local CODE_CLASS = {}
for k, v in pairs(Scoring.CLASS_CODE) do CODE_CLASS[v] = k end
-- Crit per point of Agility at a level, as a share of level 60's: the game's PlayerExpectedStat (ClassData.agiCrit).
-- A level 20 rogue gets 3.6 times level 60's crit from a point of Agility (review 2026-11-21, stats.md); before,
-- the addon used level 60's crit per Agility at every level.
function Scoring.AgiCritRatio(weights, level)
	if weights and weights.OLD_RULES then return 1 end
	local data = CU.ClassData and CU.ClassData.agiCrit
	local class = weights and weights.WCLASS and CODE_CLASS[weights.WCLASS]
	local list = data and class and data[class]
	if not (list and level) then return 1 end
	return list[math.max(1, math.min(60, math.floor(level)))] or 1
end

-- The same for Intellect's spell crit (PlayerExpectedStat.SpellCritPerIntellect, ClassData.intCrit). Only for specs
-- that live on spells (Scoring.IsCasterSpec): Intellect's crit share = the crit weight x level 60's spell crit per
-- point; the rest of Intellect (mana, talents) is left as it is. Before the 2026-11-21 review Intellect's crit share
-- used level 60's crit per point at every level.
function Scoring.IntCritShare(weights)
	if weights and weights.OLD_RULES then return 0 end
	local data = CU.ClassData
	local class = weights and weights.WCLASS and CODE_CLASS[weights.WCLASS]
	local per = data and data.intCrit60 and class and data.intCrit60[class]
	if not per or not Scoring.IsCasterSpec(weights) then return 0 end
	return math.min(Scoring.WeightOf(weights, "CRIT") * per, Scoring.WeightOf(weights, "INTELLECT"))
end
function Scoring.IntCritRatio(weights, level)
	local data = CU.ClassData and CU.ClassData.intCrit
	local class = weights and weights.WCLASS and CODE_CLASS[weights.WCLASS]
	local list = data and class and data[class]
	if not (list and level) then return 1 end
	return list[math.max(1, math.min(60, math.floor(level)))] or 1
end

local AGI_AP = { ROGUE = { "ATTACK_POWER", 1 }, HUNTER = { "RANGED_ATTACK_POWER", 2 }, ["DRUID.CAT"] = { "ATTACK_POWER", 1 } }
-- The hidden keys the level rules need, on a weight table of a class and spec: WCLASS (crit per Agility / Intellect
-- at your level) and AGILITY_NONCRIT (the part of Agility that is not crit). Every built-in table gets them here;
-- your own profiles and Pawn's scales get them through CU's WithSpecFlags, so they follow the same rules (bug review
-- 2026-11-21, #4: before, a profile's Agility never changed with level).
local AGI_TANKS = { ["WARRIOR.PROT"] = true, ["PALADIN.PROT"] = true, ["DRUID.BEAR"] = true }
function Scoring.AddLevelKeys(w, class, specKey)
	if type(w) ~= "table" or not class then return w end
	w.WCLASS = Scoring.CLASS_CODE[class]
	local id = class .. "." .. (specKey or "?")
	do
		if (w.AGILITY or 0) > 0 and not AGI_TANKS[id] and not w.AGILITY_NONCRIT then
			local ap = AGI_AP[id] or AGI_AP[class]
			local base = (ap and (w[ap[1]] or 0) * ap[2] or 0) + 2 * (w.ARMOR or 0)
			-- hunters also get 1 melee attack power per Agility (wowsims hunter.go); their item ATTACK_POWER weight is
			-- melee + ranged, so the melee part is the difference. It matters for the Survival specs, whose melee
			-- counts (bug review 2026-11-21, #5: their Agility was +42% too high at level 10).
			if class == "HUNTER" then base = base + math.max(0, (w.ATTACK_POWER or 0) - (w.RANGED_ATTACK_POWER or 0)) end
			if base < w.AGILITY then w.AGILITY_NONCRIT = math.floor(base * 1000 + 0.5) / 1000 end
		end
	end
	return w
end
-- MELEE_MAIN: the spec's own table lives on Strength or Agility (Retribution, Enhancement, the melee and ranged specs).
-- Its copies carry it (talents, levels, Pure Sim, Questing, your profiles: CU WithSpecFlags), so the hit cap and
-- IsCasterSpec judge the spec by its own table, not by the weights in use (bug review 2026-12-05: an own Retribution
-- profile with Strength 0.99 got the spell hit cap of 17% at level 60, not the melee cap of 8%).
for class, specs in pairs(Scoring.SPECS) do
	for _, spec in ipairs(specs) do
		Scoring.AddLevelKeys(spec.weights, class, spec.key)
		if spec.weights.STRENGTH == 1 or spec.weights.AGILITY == 1 then spec.weights.MELEE_MAIN = 1 end
	end
end

-- The game's own name where one English spec name is two in the game's language (Locales.lua CU.SPEC_NAMES)
if CU.SPEC_NAMES then
	for class, specs in pairs(Scoring.SPECS) do
		for _, spec in ipairs(specs) do spec.name = CU.SPEC_NAMES[class .. "." .. spec.key] or spec.name end
	end
end

-- Specs that fight in a form: weapon procs count nothing (see ProcBase). Stored as a flag in the weights.
for _, specs in pairs(Scoring.SPECS) do
	for _, spec in ipairs(specs) do
		if spec.noWeaponProcs then spec.weights.NO_WEAPON_PROCS = 1 end
	end
end

-- Finds the spec definition; an unknown key gives the class's first spec.
function Scoring.GetSpec(class, key)
	local list = Scoring.SPECS[class]
	if not list then return nil end
	for _, spec in ipairs(list) do
		if spec.key == key then return spec end
	end
	return list[1]
end

-- The "Pure Sim" built-in weights of a spec (CU:WeightModel "puresim", review 2026-11-21; PureSimData.lua): a stand-in for the spec
-- with the Pure Sim table, its levelling rows and the talents it was simulated with, the same rules as Current. nil when the
-- spec has no Pure Sim table (the healers): the Pure Sim profile then uses the Current table.
local pureSpecs = {}
function Scoring.PureSimSpec(class, spec)
	if not (class and spec) then return nil end
	local id = class .. "." .. spec.key
	if pureSpecs[id] ~= nil then return pureSpecs[id] or nil end
	local data = CU.PureSimData
	local t = data and data.weights and data.weights[id]
	if not t then pureSpecs[id] = false return nil end
	local w = {}
	for k, v in pairs(t) do w[k] = v end
	if spec.noWeaponProcs then w.NO_WEAPON_PROCS = 1 end
	for _, flag in ipairs({ "MELEE_MAIN", "CASTER", "FROM_SPEC" }) do -- what the spec is: its own table decides
		if spec.weights and spec.weights[flag] then w[flag] = 1 end
	end
	Scoring.AddLevelKeys(w, class, spec.key)
	local ns = { key = spec.key, name = spec.name, noWeaponProcs = spec.noWeaponProcs, weights = w, model = "puresim",
		levelling = data.levelling and data.levelling[id], talentRef = data.specs and data.specs[id], base = spec }
	pureSpecs[id] = ns
	return ns
end

-- The "Questing" built-in weights of a tank (CU:WeightModel "questing", user 2026-11-27; QuestingData.lua): damage first, for
-- questing and levelling alone - the damage side of the same tank sims, Stamina and Armor as the damage specs' levelling
-- choice. A stand-in for the spec like Pure Sim's, with the same talents as Current (no talentRef: Talents uses
-- TalentData.specs). nil for a spec that isn't a tank: Questing is only offered for the 3 tanks.
local questSpecs = {}
function Scoring.QuestingSpec(class, spec)
	if not (class and spec) then return nil end
	local id = class .. "." .. spec.key
	if questSpecs[id] ~= nil then return questSpecs[id] or nil end
	local data = CU.QuestingData
	local t = data and data.weights and data.weights[id]
	if not t then questSpecs[id] = false return nil end
	local w = {}
	for k, v in pairs(t) do w[k] = v end
	if spec.noWeaponProcs then w.NO_WEAPON_PROCS = 1 end
	for _, flag in ipairs({ "MELEE_MAIN", "CASTER", "FROM_SPEC" }) do -- what the spec is: its own table decides
		if spec.weights and spec.weights[flag] then w[flag] = 1 end
	end
	Scoring.AddLevelKeys(w, class, spec.key)
	local ns = { key = spec.key, name = spec.name, noWeaponProcs = spec.noWeaponProcs, weights = w, model = "questing",
		levelling = data.levelling and data.levelling[id], base = spec }
	questSpecs[id] = ns
	return ns
end

-- Parses a Pawn string: ( Pawn: v1: "Name": Class=Warrior, Strength=1, Agility=0.7 )
-- Returns the weight table, the number of known stats and a list of unknown names.
function Scoring.ParsePawn(str)
	if type(str) ~= "string" or not str:find("Pawn:%s*v1:") then
		return nil, L["Not a Pawn v1 string"]
	end
	local body = str:gsub("^.-Pawn:%s*v1:%s*", ""):gsub("^\".-\"%s*:%s*", ""):gsub("%)%s*$", "")
	local raw, unknown = {}, {}
	for part in body:gmatch("[^,]+") do
		local k, v = part:match("^%s*([%w_]+)%s*=%s*([-%d%.]+)%s*$")
		if k and v then
			if Scoring.PAWN_TO_STAT[k] then raw[k] = tonumber(v) else unknown[#unknown + 1] = k end
		end
	end
	local weights, count = Scoring.FromPawn(raw)
	if count == 0 then return nil, L["No known stats in the string"] end
	return weights, count, unknown
end

-- Converts Pawn stat values (a Pawn string or a live Pawn scale) to our weights.
-- Pawn's Dps counts for every weapon, MeleeDps / RangedDps only for that kind, so
-- melee DPS = Dps + MeleeDps and ranged DPS = Dps + RangedDps.
-- Pawn's "ignore" value (-1000000, an item with that stat is unusable) and stats we don't read are skipped.
-- On WoW Forever Pawn's crit, hit, dodge... values are per 1%, the same unit as ours.
function Scoring.FromPawn(values)
	local w, count = {}, 0
	local dps, melee, ranged = 0, 0, 0
	for k, v in pairs(values or {}) do
		v = tonumber(v)
		if v and v ~= 0 and v > -1000 then
			if k == "Dps" then dps = v
			elseif k == "MeleeDps" then melee = v
			elseif k == "RangedDps" then ranged = v
			else
				local stat = Scoring.PAWN_TO_STAT[k]
				if stat then w[stat] = (w[stat] or 0) + v; count = count + 1 end
			end
		end
	end
	if dps ~= 0 or melee ~= 0 or ranged ~= 0 then
		w.DPS, w.RANGED_DPS = dps + melee, dps + ranged -- set both, so ranged never falls back to melee
		count = count + 1
	end
	return w, count
end

---------------------------------------------------------------------------
-- Score
---------------------------------------------------------------------------

-- Stats that come as a percent chance ("Improves your chance to get a critical strike by 1%").
Scoring.PCT_STATS = { CRIT = true, HIT = true, SPELL_CRIT = true, SPELL_HIT = true, DODGE = true, PARRY = true, BLOCK = true,
	HASTE = true, SPELL_HASTE = true, EXPERTISE = true, MELEE_HASTE = true }

-- 1% crit/hit/dodge is worth much less at low level, where a few points of a main stat are a big
-- part of your power. The weights above are for level 60 and are scaled down below it.
function Scoring.LevelFactor(level)
	if not level then return 1 end
	return math.max(0.3, math.min(1, level / 60))
end

-- CASTER = 1: a profile of your own for a spec that casts (CU WithSpecFlags), whatever its spell power weight: spell
-- power at 0 must not turn a mage's spell hit and crit into nothing (player report 2026-12-03).
local function Caster(w) return w.CASTER == 1 or (w.SPELL_POWER or 0) > 0 or (w.HEALING or 0) > 0 end

-- Stats a weight table may leave out, valued from stats it does have (for Pawn scales and old imports):
local DERIVED = {
	RANGED_DPS = function(w) return w.DPS end,
	HEALTH = function(w) return (w.STAMINA or 0) / 10 end,        -- 1 stamina = 10 health
	MANA = function(w) return (w.INTELLECT or 0) / 20 end,        -- 1 intellect = 15 mana and a bit of crit
	HP5 = function(w) return (w.STAMINA or 0) * 0.5 end,
	-- WoW Forever: crit, hit and haste count for spells and attacks alike. A "with spells" stat is worth the
	-- unified one for specs that cast (spell power or healing), nothing for the others; and the other way round.
	SPELL_CRIT = function(w) return Caster(w) and w.CRIT or 0 end,
	SPELL_HIT = function(w) return Caster(w) and w.HIT or 0 end,
	SPELL_HASTE = function(w) if w.HASTE ~= nil then return Caster(w) and w.HASTE or 0 end return (w.SPELL_CRIT or 0) * 0.8 end,
	CRIT = function(w) return w.SPELL_CRIT end,
	HIT = function(w) return w.SPELL_HIT end,
	HASTE = function(w) return w.SPELL_HASTE or (w.CRIT or w.SPELL_CRIT or 0) * 0.8 end, -- 1% haste ~ a bit less than 1% crit
	OFFHAND_DPS = function(w) return (w.DPS or 0) * 0.3 end,   -- an off-hand weapon's damage counts about a third
	-- "attack speed" only (Manual Crowd Pummeler): haste for those who fight in melee, nothing for casters
	MELEE_HASTE = function(w)
		if Caster(w) and (w.ATTACK_POWER or 0) == 0 and (w.FERAL_ATTACK_POWER or 0) == 0 then return 0 end
		return Scoring.WeightOf(w, "HASTE")
	end,
	-- fewer dodges and parries ~ hit; only melee attacks can be dodged or parried, so it is worth nothing
	-- to casters (no attack power) and to specs that live on ranged damage (hunters)
	EXPERTISE = function(w)
		if (w.RANGED_DPS or 0) > (w.DPS or 0) then return 0 end
		if Caster(w) and (w.ATTACK_POWER or 0) == 0 and (w.FERAL_ATTACK_POWER or 0) == 0 then return 0 end
		return (w.HIT or 0) * 0.9
	end,
	-- melee-only attack power: full value, except for specs that live on ranged damage (hunters). A hunter's
	-- ATTACK_POWER counts melee and ranged together; with RANGED_ATTACK_POWER simulated as well, the melee part
	-- is the difference (solo sims), otherwise a tenth.
	MELEE_ATTACK_POWER = function(w)
		if (w.RANGED_DPS or 0) > (w.DPS or 0) or (w.RANGED_ATTACK_POWER or 0) > 0 then
			if (w.RANGED_ATTACK_POWER or 0) ~= 0 and w.ATTACK_POWER then return math.max(0, w.ATTACK_POWER - w.RANGED_ATTACK_POWER) end
			return (w.ATTACK_POWER or 0) * 0.1
		end
		return w.ATTACK_POWER
	end,
}

---------------------------------------------------------------------------
-- Hit cap
---------------------------------------------------------------------------
-- Chance to miss in WoW Forever, as wowsims models the game (sim/core/target.go, spell_outcome.go):
--   attacks: 5% + 0.1% per point of weapon skill short of the target (5 per level), 0.2% per point beyond
--            10 points: 5% against your own level, 8% against a boss 3 levels higher; +19% for white swings
--            while dual wielding
--   spells:  4% + 1% per level of difference, 17% at 3 or more levels (no 1% floor in Forever)
-- Hit above the miss chance does nothing. The target: monsters of your own level while you level, a boss
-- 3 levels higher at 60.
function Scoring.MissChance(levelDiff)
	local skill = 5 * math.max(0, levelDiff)
	local phys = skill > 10 and (5 + 0.2 * skill) or (5 + 0.1 * skill)
	local spell = levelDiff >= 3 and 17 or math.max(0, 4 + levelDiff)
	return phys, spell
end

-- The hit cap that counts for a spec: "phys" for attacks, "spell" for casters. A spec that uses both
-- (Retribution, Enhancement) keeps the higher one, so no hit it can use is ever cut.
function Scoring.HitCap(weights, level, dualWield)
	local phys, spell = Scoring.MissChance((level or 60) >= 60 and 3 or 0)
	if dualWield then phys = phys + 19 end
	-- MELEE_MAIN: the spec's own table lives on Strength or Agility, so it fights with its weapon - the melee cap,
	-- whatever your profile values (bug review 2026-12-05: Strength 0.99, or no attack power weight)
	if weights.MELEE_MAIN == 1 then return phys, "phys" end
	local attacks = (weights.ATTACK_POWER or 0) > 0 or (weights.FERAL_ATTACK_POWER or 0) > 0
		or (weights.RANGED_ATTACK_POWER or 0) > 0
	local casts = Caster(weights)
	if attacks and casts then
		-- a hybrid that lives on Strength or Agility (Retribution, Enhancement) does most of its damage in melee: hit
		-- past the melee cap only helps its spells, so it counts up to the melee cap (bug review 2026-11-21, #1;
		-- before, the spell cap of 17% at level 60). Other hybrids (Protection paladin) keep the higher cap.
		-- (weights of no spec only: from a spec, MELEE_MAIN above decided - process review 2026-12-05, a Protection
		-- Paladin profile x 2.5 got the melee cap)
		if weights.FROM_SPEC ~= 1 and ((weights.STRENGTH or 0) >= 1 or (weights.AGILITY or 0) >= 1) then return phys, "phys" end
		if spell > phys then return spell, "spell" end
		return phys, "phys"
	elseif casts then return spell, "spell" end
	return phys, "phys"
end

-- Hit on an item that counts toward that cap: hit (WoW Forever's one hit for everything), and for spells
-- also old "spell hit".
function Scoring.HitOf(stats, kind)
	if not stats then return 0 end
	return (stats.HIT or 0) + (kind == "spell" and (stats.SPELL_HIT or 0) or 0)
end

-- The score to add to a plain (linear) comparison so hit counts only up to the cap.
-- hit = { cur = your hit now, cap = the cap, w = what 1% hit is worth in the score }.
-- Expertise counts only until the target's dodge (and, for tanks facing it, parry) is gone - the same idea as the
-- hit cap (review 2026-11-21, stats.md). WoW Forever (wowsims target.go, Forever guides: classicwowforever.com,
-- outputlag.com): a mob of your level dodges and parries 5%; a boss 3 levels above dodges 6.5% and parries 14% from
-- the front. Below 60 you fight mobs of your level (5%); at 60 the cap is a boss's: 6.5% from behind, 14% for tanks.
function Scoring.ExpertiseCap(weights, level)
	if (level or 60) < 60 then return 5 end
	local tank = (weights.DEFENSE or 0) > 0 or (weights.DODGE or 0) > 0
	return tank and 14 or 6.5
end

-- A cap in two parts (Forever Leveling BiS's weights at 60, Engine.HitContext): hit is worth w up to mid, w2 from
-- mid to cap, nothing past cap. The value of `h` hit then; only used when hit.mid is set, so one cap counts as before.
local function TwoPartValue(hit, h)
	return hit.w * math.min(h, hit.mid) + (hit.w2 or 0) * (math.min(h, hit.cap) - math.min(h, hit.mid))
end

function Scoring.HitDelta(hit, newHit, oldHit)
	if not hit or not hit.w or hit.w == 0 or (newHit == 0 and oldHit == 0) then return 0 end
	local after = hit.cur - oldHit + newHit
	if hit.mid then return TwoPartValue(hit, after) - TwoPartValue(hit, hit.cur) - hit.w * (newHit - oldHit) end
	local useful = math.min(hit.cap, after) - math.min(hit.cap, hit.cur)
	return hit.w * (useful - (newHit - oldHit))
end

-- A spec that lives on spell power or healing (its main stat): armor type barely matters for it,
-- since most caster gear is cloth or leather whatever class wears it.
function Scoring.IsCasterSpec(w)
	-- a spec whose main stat is Strength or Agility fights with its weapon, even when a point of spell power is worth
	-- more than a point of it (Pure Sim profile, Retribution: spell power 1.09 x Strength, every Ret spell is Holy)
	if w.CASTER == 1 then return true end -- a casting spec: its own table said so (FROM_SPEC below, CU WithSpecFlags)
	-- FROM_SPEC: weights that come from a spec (its tables, their copies, your profiles) - the spec's own table decided,
	-- whatever size your weights are (process review 2026-12-05: a Protection Paladin profile x 10 became a caster)
	if w.MELEE_MAIN == 1 or w.FROM_SPEC == 1 then return false end
	-- weights of no spec (Pawn's model, tests): judged by their size, Strength or Agility 1 = the main stat
	if w.STRENGTH == 1 or w.AGILITY == 1 then return false end
	return (w.SPELL_POWER or 0) >= 1 or (w.HEALING or 0) >= 1
end

-- What a spec is comes from its own table (normalised to its main stat), once, as hidden flags its copies carry:
-- CASTER (lives on spell power or healing), MELEE_MAIN (on Strength or Agility, set above) and FROM_SPEC (the flags are
-- the spec's, not a guess from the weights' size). Scale invariance: tests/invariants.lua I1.
for _, specs in pairs(Scoring.SPECS) do
	for _, spec in ipairs(specs) do
		local w = spec.weights
		if Scoring.IsCasterSpec(w) then w.CASTER = 1 end -- before FROM_SPEC: by the table's own sizes
		w.FROM_SPEC = 1
	end
end

-- A one-hander in the off hand: its weapon DPS counts as off-hand DPS (an off-hand hit does about half
-- damage and has no special attacks), so it is worth much less there than in the main hand.
function Scoring.AsOffhand(stats)
	if not stats or not stats.DPS then return stats end
	local t = {}
	for k, v in pairs(stats) do t[k] = v end
	Scoring.LinkOf[t] = Scoring.LinkOf[stats]
	t.OFFHAND_DPS = (t.OFFHAND_DPS or 0) + t.DPS
	t.DPS = nil
	return t
end

-- The Pawn model (user, 2026-11-21: "Pawn to the letter"): Pawn's scale and imported Pawn strings count the way Pawn
-- counts them - points x value, the same at every level, no hit or expertise cap, no procs or Use: effects, no value
-- guessed for a stat the scale leaves out. Pawn on WoW Forever merges its spell and melee crit, hit and haste into one
-- (the larger value, Pawn.lua's PawnCombineStats), so a "with spells" line counts as that one stat. Pawn's Dps counts
-- for every weapon in either hand. A marked copy (PAWN_MODEL); LevelWeight / WeightOf and the hit and expertise
-- contexts check the mark.
-- With Pawn's scale in use (PawnLink.lua) Pawn itself values each item (Score below); these rules are the stand-in
-- for an item Pawn has not read yet, and the rules of a profile imported from a Pawn string.
local PAWN_MERGE = { CRIT = "SPELL_CRIT", HIT = "SPELL_HIT", HASTE = "SPELL_HASTE" }
-- An item's stats table -> its link (Engine.ItemStats), and Pawn weights -> the Pawn scale that values items
-- (CU:GetWeights). Weak keys: they go with the tables.
Scoring.LinkOf = setmetatable({}, { __mode = "k" })
Scoring.PawnScaleOf = setmetatable({}, { __mode = "k" })
function Scoring.PawnRules(w)
	if type(w) ~= "table" then return w end
	local c = {}
	for k, v in pairs(w) do if not Scoring.HIDDEN[k] then c[k] = v end end
	for main, spell in pairs(PAWN_MERGE) do
		if c[spell] then c[main] = math.max(c[main] or c[spell], c[spell]); c[spell] = nil end
	end
	c.PAWN_MODEL = 1
	return c
end
local PAWN_AS = { SPELL_CRIT = "CRIT", SPELL_HIT = "HIT", SPELL_HASTE = "HASTE", MELEE_HASTE = "HASTE", MELEE_ATTACK_POWER = "ATTACK_POWER" }
local function PawnWeight(w, stat)
	if Scoring.ProcBase(stat) then return 0 end -- defined below
	if stat == "RANGED_DPS" or stat == "OFFHAND_DPS" then return w[stat] or w.DPS or 0 end
	return w[PAWN_AS[stat] or stat] or 0
end

-- A stat's weight; stats the table leaves out are derived from others where that makes sense.
---------------------------------------------------------------------------
-- Procs and Use: effects (ProcData, generated from wowsims): their average, as stats
---------------------------------------------------------------------------
-- Keys: PROC_<STAT> / PROC_DPS for trinkets and Use: effects, WPROC_<STAT> / WPROC_DPS for weapon procs.
-- PROC_STRENGTH is worth what Strength is worth; PROC_DPS (average damage per second) is worth 14 attack
-- power, the game's own rule (14 attack power = 1 DPS). Weapon procs count nothing for specs that fight in a
-- form (NO_WEAPON_PROCS: Cat and Bear), since it is not known that they fire there.
Scoring.AP_PER_DPS = 14

local function ProcBase(stat)
	local w, base = stat:match("^(W?)PROC_(.+)$")
	if base then return base, w == "W" end
end
Scoring.ProcBase = ProcBase

-- Procs per minute after the internal cooldown: after a proc it can't happen for icd seconds, then it waits
-- 1 / rate on average again.
local function Rate(perMinute, icd)
	if not perMinute or perMinute <= 0 then return 0 end
	if icd and icd > 0 then return 60 / (icd + 60 / perMinute) end
	return perMinute
end

-- How much of the time a buff from a proc is up: a new proc refreshes it, so with procs at random times
-- (rate per second) it is up 1 - e^(-rate x duration) of the time. With an internal cooldown at least as long
-- as the buff, it is up duration / (cooldown + average wait) instead.
local function Uptime(perMinute, icd, dur)
	if not perMinute or perMinute <= 0 or not dur or dur <= 0 then return 0 end
	if icd and icd >= dur then return dur / (icd + 60 / perMinute) end
	return 1 - math.exp(-(Rate(perMinute, icd) / 60) * dur)
end

-- The average of one ProcData entry as stats. weaponDPS: the item's own DPS (for extra attacks).
-- Chance per hit: only the weapon's white swings (60 / speed a minute) are counted, so it is a lower bound.
function Scoring.ProcStats(entry, weaponDPS)
	if not entry then return nil end
	local out = {}
	local prefix = entry.weapon and "WPROC_" or "PROC_"
	if entry.use then
		local up = math.min(1, (entry.dur or 0) / entry.use)
		for stat, v in pairs(entry.stats or {}) do out["PROC_" .. stat] = (out["PROC_" .. stat] or 0) + v * up end
		return out
	end
	local perMinute = entry.ppm
	if not perMinute and entry.chance and entry.speed and entry.speed > 0 then
		perMinute = entry.chance / 100 * 60 / entry.speed
	end
	if not perMinute or perMinute <= 0 then return nil end
	local rate = Rate(perMinute, entry.icd)
	local dps = 0
	if entry.dmg then dps = dps + rate / 60 * entry.dmg end
	if entry.extra and weaponDPS and entry.speed then dps = dps + rate / 60 * entry.extra * weaponDPS * entry.speed end
	if dps > 0 then out[prefix .. "DPS"] = dps end
	if entry.mana then out[prefix .. "MP5"] = rate / 60 * entry.mana * 5 end
	if entry.stats then
		local up = Uptime(perMinute, entry.icd, entry.dur)
		for stat, v in pairs(entry.stats) do out[prefix .. stat] = (out[prefix .. stat] or 0) + v * up end
	end
	return next(out) and out or nil
end

function Scoring.WeightOf(weights, stat)
	if weights.PAWN_MODEL then return PawnWeight(weights, stat) end
	local base, weapon = ProcBase(stat)
	if base then
		if weapon and weights.NO_WEAPON_PROCS then return 0 end
		if base == "DPS" then return Scoring.AP_PER_DPS * Scoring.WeightOf(weights, "ATTACK_POWER") end
		return Scoring.WeightOf(weights, base)
	end
	local w = weights[stat]
	if w == nil and DERIVED[stat] then w = DERIVED[stat](weights) end
	return w or 0
end

---------------------------------------------------------------------------
-- Weights adjusted to your talents
---------------------------------------------------------------------------
-- The built-in weights of a simulated spec were simulated with wowsims' reference talents for that spec
-- (TalentData.specs) and with Blessing of Kings. Talents that change what a stat on an item is worth:
--   pct   +x% to a stat (Divine Strength): one item point gives (1 + x) points
--   conv  x% of a stat also counts as another stat (Champion of the Light: Intellect -> spell damage)
-- For each base stat S the reference part is taken out and yours put in:
--   own = w[S] / (kings * refMult)  -  sum(refConv * w[target])      (what S is worth apart from the talents)
--   new = kings * yourMult * (own + sum(yourConv * w[target]))
-- With the reference talents this gives back exactly the built-in weight (the stat is left untouched).
-- kings: the Blessing of Kings multiplier the weights were simulated with (specRef.kings: 1.1 for wowsims'
-- published raid weights, 1 for our solo simulations).
-- When the talents explain more than the whole weight (own < 0), the sim's weight and its talents don't
-- add up for that stat, so it is left as it is (listed in `skipped`) rather than guessed.
local BASE_STATS = { "STRENGTH", "AGILITY", "STAMINA", "INTELLECT", "SPIRIT" }

-- Multipliers and conversions of one set of talent ranks: mult[stat], conv[stat][target].
local function TalentEffects(talentData, ranks, form)
	local mult, conv, names = {}, {}, {}
	for defID, rank in pairs(ranks or {}) do
		local t = talentData[defID]
		if t and rank and rank > 0 then
			local r = math.min(rank, t.max)
			for _, e in ipairs(t.effects) do
				local v = (e.r[r] or 0) / 100
				if e.t == "pct" and (not e.form or e.form == form) then
					for _, stat in ipairs(e.stats) do
						mult[stat] = (mult[stat] or 1) * (1 + v)
						names[stat] = names[stat] or {}
						names[stat][t.name] = true
					end
				elseif e.t == "conv" then
					conv[e.from] = conv[e.from] or {}
					conv[e.from][e.to] = (conv[e.from][e.to] or 0) + v
					names[e.from] = names[e.from] or {}
					names[e.from][t.name] = true
				end
			end
		end
	end
	return mult, conv, names
end

local function SameConv(a, b)
	for k, v in pairs(a or {}) do if math.abs(v - ((b or {})[k] or 0)) > 1e-9 then return false end end
	for k, v in pairs(b or {}) do if math.abs(v - ((a or {})[k] or 0)) > 1e-9 then return false end end
	return true
end

-- weights: the spec's built-in weights. data: CU.TalentData. specRef: data.specs["CLASS.KEY"].
-- yours: your talent ranks [definition ID] = rank. form: "CAT" / "BEAR" for the feral specs.
-- Returns a new weight table (or the same one when nothing changes) and a list of changes:
-- { stat, from, to, talents = "Divine Strength, ..." }, and the stats left alone because they don't add up.
function Scoring.TalentWeights(weights, data, specRef, yours, form)
	if not (weights and data and specRef) then return weights, {}, {} end
	local kings = specRef.kings or data.kings or 1
	local rMult, rConv = TalentEffects(data.talents, specRef.ranks, form)
	local yMult, yConv, yNames = TalentEffects(data.talents, yours, form)
	local _, _, rNames = TalentEffects(data.talents, specRef.ranks, form)
	local out, changes, skipped = nil, {}, {}
	for _, stat in ipairs(BASE_STATS) do
		local w = weights[stat]
		local rm, ym = rMult[stat] or 1, yMult[stat] or 1
		if w and w > 0 and (math.abs(rm - ym) > 1e-9 or not SameConv(rConv[stat], yConv[stat])) then
			local own = w / (kings * rm)
			for target, c in pairs(rConv[stat] or {}) do own = own - c * Scoring.WeightOf(weights, target) end
			-- a hair below 0 is rounding in the simulated weights: the stat is worth nothing apart from the talents
			if own < 0 and own > -0.05 * w / (kings * rm) then own = 0 end
			if own < 0 then skipped[#skipped + 1] = stat end
			local new = own
			for target, c in pairs(yConv[stat] or {}) do new = new + c * Scoring.WeightOf(weights, target) end
			new = math.floor(kings * ym * new * 10000 + 0.5) / 10000
			if own >= 0 and new ~= w then
				out = out or {}
				out[stat] = new
				local list = {}
				for n in pairs(rNames[stat] or {}) do list[n] = true end
				for n in pairs(yNames[stat] or {}) do list[n] = true end
				local sorted = {}
				for n in pairs(list) do sorted[#sorted + 1] = n end
				table.sort(sorted)
				changes[#changes + 1] = { stat = stat, from = w, to = new, talents = table.concat(sorted, ", ") }
			end
		end
	end
	-- talents that add to a stat's weight in levelling, measured by the levelling model (CheapUpgrades-plans
	-- tools/levelling_model.py): specRef.adds[definition ID] = { stat, perRank, refRank, name }, e.g. Spirit Tap
	-- (+100% Spirit for 15 s after a kill) makes Spirit worth more to a levelling Shadow priest
	for defID, add in pairs(specRef.adds or {}) do
		local diff = ((yours and yours[defID]) or 0) - (add.refRank or 0)
		if diff ~= 0 then
			out = out or {}
			local cur = out[add.stat] or weights[add.stat] or 0
			-- perRank is for level 60; below it the stat's weight shrinks (WeightsAtLevel) and the talent's part with it
			local scale = (add.base and add.base > 0) and (weights[add.stat] or 0) / add.base or 1
			local new = math.max(0, math.floor((cur + diff * add.perRank * scale) * 10000 + 0.5) / 10000)
			if new ~= cur then
				out[add.stat] = new
				changes[#changes + 1] = { stat = add.stat, from = weights[add.stat] or 0, to = new, talents = add.name }
			end
		end
	end
	if not out then return weights, changes, skipped end
	local copy = {}
	for k, v in pairs(weights) do copy[k] = v end
	for k, v in pairs(out) do copy[k] = v end
	-- agility's non-crit share follows agility
	if out.AGILITY and copy.AGILITY_NONCRIT and weights.AGILITY > 0 then
		copy.AGILITY_NONCRIT = copy.AGILITY_NONCRIT * out.AGILITY / weights.AGILITY
	end
	table.sort(changes, function(a, b) return a.stat < b.stat end)
	return copy, changes, skipped
end

-- The levelling model's Intellect, Spirit and MP5 below level 60 (CU.LevellingData, generated): linear between the
-- levels it was worked out for (20, 30, 40, 50; level 60 is the spec's table), the lowest one below them. Returns
-- the spec's table itself at 60 or for a spec without levelling data.
local levelCache = setmetatable({}, { __mode = "k" })
function Scoring.WeightsAtLevel(spec, class, level)
	-- a Pure Sim spec (Scoring.PureSimSpec) brings its own rows; the built-in specs use LevellingData.lua
	local data = spec and (spec.levelling or (CU.LevellingData and CU.LevellingData[(class or "?") .. "." .. spec.key]))
	if not (data and level and level < 60) then return spec and spec.weights end
	local byLevel = levelCache[spec]
	if not byLevel then byLevel = {}; levelCache[spec] = byLevel end
	if byLevel[level] then return byLevel[level] end
	local points = {}
	for l in pairs(data) do points[#points + 1] = l end
	table.sort(points)
	points[#points + 1] = 60
	local function at(l) return l == 60 and spec.weights or data[l] end
	local lo, hi = points[1], points[1]
	if level > points[1] then
		for i = 1, #points - 1 do
			if level >= points[i] and level <= points[i + 1] then lo, hi = points[i], points[i + 1] break end
		end
	end
	local f = hi == lo and 0 or (level - lo) / (hi - lo)
	local copy = {}
	for k, v in pairs(spec.weights) do copy[k] = v end
	for _, s in ipairs({ "INTELLECT", "SPIRIT", "MP5" }) do
		local a, b = at(lo)[s] or 0, at(hi)[s] or 0
		local v = math.floor((a + (b - a) * f) * 1000 + 0.5) / 1000
		copy[s] = v > 0 and v or nil
	end
	byLevel[level] = copy
	return copy
end

-- A stat's weight at a level: percent stats and agility's crit share count less below level 60.
function Scoring.LevelWeight(weights, stat, factor, level)
	if weights.PAWN_MODEL then return PawnWeight(weights, stat) end
	-- Forever Leveling BiS's weights are for your level already (FLBLink.lua): no level rules on top
	if weights.FLB_MODEL then return Scoring.WeightOf(weights, stat) end
	local base, weapon = ProcBase(stat)
	if base and base ~= "DPS" then
		if weapon and weights.NO_WEAPON_PROCS then return 0 end
		return Scoring.LevelWeight(weights, base, factor, level)
	end
	local w = Scoring.WeightOf(weights, stat)
	if Scoring.PCT_STATS[stat] then return w * factor end
	if stat == "AGILITY" and weights.AGILITY_NONCRIT then
		local base = weights.AGILITY_NONCRIT
		return base + (w - base) * factor * Scoring.AgiCritRatio(weights, level)
	end
	if stat == "INTELLECT" and level and level < 60 and weights.WCLASS then
		local share = Scoring.IntCritShare(weights)
		if share > 0 then return (w - share) + share * factor * Scoring.IntCritRatio(weights, level) end
	end
	return w
end

-- stats: table of stat -> value (Blizzard keys or internal names). Returns the score; with withParts
-- also a breakdown per stat, biggest first. The breakdown is only built when asked for: evaluating a scan
-- scores thousands of items, and building a list for each one left megabytes of temporary tables behind.
local function byValue(a, b) return a.value * a.weight > b.value * b.weight end
function Scoring.Score(stats, weights, level, withParts)
	if not stats then return 0, withParts and {} or nil end
	local factor = Scoring.LevelFactor(level)
	local score, parts = 0, withParts and {} or nil
	for key, value in pairs(stats) do
		local stat = Scoring.NormaliseStat(key)
		local w = Scoring.LevelWeight(weights, stat, factor, level)
		local v = tonumber(value) or 0
		score = score + v * w
		if parts then parts[#parts + 1] = { stat = stat, value = v, weight = w } end
	end
	if parts then table.sort(parts, byValue) end
	-- Pawn's scale in use: Pawn's own value of the item, when Pawn has read it (PawnLink.ItemValue)
	local scale = Scoring.PawnScaleOf[weights]
	if scale and Scoring.PawnValue then
		local v = Scoring.PawnValue(stats, scale, score) -- score: the stand-in, for /cu status's comparison
		if v then score = v end
	end
	-- round away floating-point noise, so an identical item scores exactly the same (gain 0, not +0.0000001)
	return math.floor(score * 10000 + 0.5) / 10000, parts
end

---------------------------------------------------------------------------
-- Explaining an upgrade: which stats change, what each is worth, and how big it is
---------------------------------------------------------------------------
local STAT_LABELS = {
	STRENGTH = L["Strength"], AGILITY = L["Agility"], STAMINA = L["Stamina"], INTELLECT = L["Intellect"],
	SPIRIT = L["Spirit"], ARMOR = L["Armor"], DPS = L["Weapon DPS"], RANGED_DPS = L["Ranged weapon DPS"], OFFHAND_DPS = L["Off-hand weapon DPS"],
	FERAL_ATTACK_POWER = L["Feral Attack Power"], MELEE_ATTACK_POWER = L["Melee Attack Power"],
	HP5 = L["Health per 5 sec"], HEALTH = L["Health"], MANA = L["Mana"],
	HASTE = L["% Haste"], SPELL_HASTE = L["% Spell Haste"], MELEE_HASTE = L["% Attack Speed"], EXPERTISE = L["% Expertise"],
	ARCANE_DAMAGE_DONE = L["Arcane Spell Damage"], FIRE_DAMAGE_DONE = L["Fire Spell Damage"], FROST_DAMAGE_DONE = L["Frost Spell Damage"],
	HOLY_DAMAGE_DONE = L["Holy Spell Damage"], NATURE_DAMAGE_DONE = L["Nature Spell Damage"], SHADOW_DAMAGE_DONE = L["Shadow Spell Damage"],
	ATTACK_POWER = L["Attack Power"],
	RANGED_ATTACK_POWER = L["Ranged Attack Power"], SPELL_POWER = L["Spell Power"], HEALING = L["Healing"],
	MP5 = L["Mana per 5 sec"], DEFENSE = L["Defense"], BLOCK_VALUE = L["Block Value"],
	CRIT = L["% Crit"], HIT = L["% Hit"], SPELL_CRIT = L["% Spell Crit"], SPELL_HIT = L["% Spell Hit"],
	DODGE = L["% Dodge"], PARRY = L["% Parry"], BLOCK = L["% Block"],
	SPELL_PENETRATION = L["Spell Penetration"],
}
-- Weapon DPS is shown with one decimal (12.1), other stats as whole numbers or short decimals.
Scoring.DPS_STATS = { DPS = true, RANGED_DPS = true, OFFHAND_DPS = true }
function Scoring.FormatAmount(stat, value, signed)
	if Scoring.DPS_STATS[stat] then return ((signed and "%+.1f" or "%.1f"):format(value)) end
	return ((signed and "%+.4g" or "%.4g"):format(value))
end

function Scoring.StatLabel(stat)
	if STAT_LABELS[stat] then return STAT_LABELS[stat] end
	local base, weapon = ProcBase(stat)
	if base then
		local what = base == "DPS" and L["damage per second"] or Scoring.StatLabel(base)
		return (weapon and L["Weapon proc: %s (average)"] or L["Proc/Use: %s (average)"]):format(what)
	end
	return (stat:lower():gsub("_", " "):gsub("^%l", string.upper))
end

-- Adds up several stat tables (a 2h weapon replaces main hand + off hand).
function Scoring.SumStats(list)
	local out = {}
	for _, stats in ipairs(list) do
		for k, v in pairs(stats) do
			local n = Scoring.NormaliseStat(k)
			out[n] = (out[n] or 0) + (tonumber(v) or 0)
		end
	end
	return out
end

-- Per-stat difference between a new item and what it replaces.
-- Returns a list of { stat, delta, weight, value } (value = delta x weight, i.e. its share of
-- the gain), biggest effect first, stats your spec ignores last. Sum of value == score difference.
function Scoring.Diff(newStats, oldStats, weights, level)
	local factor = Scoring.LevelFactor(level)
	local a, b = Scoring.SumStats({ newStats or {} }), Scoring.SumStats({ oldStats or {} })
	local seen, list = {}, {}
	local function add(stat)
		if seen[stat] then return end
		seen[stat] = true
		local delta = (a[stat] or 0) - (b[stat] or 0)
		if math.abs(delta) < 1e-9 then return end
		local w = Scoring.LevelWeight(weights, stat, factor, level)
		list[#list + 1] = { stat = stat, delta = delta, weight = w, value = delta * w }
	end
	for s in pairs(a) do add(s) end
	for s in pairs(b) do add(s) end
	table.sort(list, function(x, y)
		if (x.weight == 0) ~= (y.weight == 0) then return y.weight == 0 end
		if math.abs(x.value) ~= math.abs(y.value) then return math.abs(x.value) > math.abs(y.value) end
		return x.stat < y.stat
	end)
	return list
end

-- The spec's main stat, used to say "worth about +6 Strength": the one the weights are counted in
-- (weight exactly 1), otherwise the most valuable one.
local MAIN_STATS = { "STRENGTH", "AGILITY", "INTELLECT", "SPIRIT", "STAMINA", "SPELL_POWER", "HEALING" }
function Scoring.MainStat(weights)
	for _, s in ipairs(MAIN_STATS) do if weights[s] == 1 then return s, 1 end end
	local best, bw = nil, 0
	for _, s in ipairs(MAIN_STATS) do
		local w = weights[s] or 0
		if w > bw then best, bw = s, w end
	end
	return best, bw
end

-- A score gain expressed as an amount of the spec's main stat.
-- Uses what one point of that stat is worth at your level (while levelling, agility's crit share
-- counts less), so "worth about +2.6 Agility" matches what agility really adds for you right now.
function Scoring.Equivalent(gain, weights, level)
	local stat, w = Scoring.MainStat(weights)
	if not stat then return nil end
	if level then
		local per = Scoring.Score({ [stat] = 1 }, weights, level)
		if per and per > 0 then w = per end
	end
	return gain / w, stat
end

-- How big an upgrade is in words, with a color (r, g, b).
-- pct = gain in percent of the old item's score; oldScore 0 = the slot was empty (or useless).
function Scoring.SizeLabel(gain, pct, oldScore)
	if not gain or gain <= 0 then return L["Not an upgrade"], 0.6, 0.6, 0.6 end
	if not oldScore or oldScore <= 0 then return L["Fills an empty slot"], 0, 1, 0 end
	if pct >= 30 then return L["Big upgrade"], 0, 1, 0 end
	if pct >= 10 then return L["Upgrade"], 0.667, 1, 0 end
	return L["Small upgrade"], 1, 0.85, 0
end

---------------------------------------------------------------------------
-- Slots and armor types
---------------------------------------------------------------------------
local S = {
	HEAD = 1, NECK = 2, SHOULDER = 3, CHEST = 5, WAIST = 6, LEGS = 7, FEET = 8,
	WRIST = 9, HAND = 10, FINGER1 = 11, FINGER2 = 12, TRINKET1 = 13, TRINKET2 = 14,
	BACK = 15, MAINHAND = 16, OFFHAND = 17, RANGED = 18,
}
Scoring.SLOTS = S

-- equipLoc -> { slots..., kind }
local EQUIP = {
	INVTYPE_HEAD = { S.HEAD }, INVTYPE_NECK = { S.NECK }, INVTYPE_SHOULDER = { S.SHOULDER },
	INVTYPE_CHEST = { S.CHEST }, INVTYPE_ROBE = { S.CHEST }, INVTYPE_WAIST = { S.WAIST },
	INVTYPE_LEGS = { S.LEGS }, INVTYPE_FEET = { S.FEET }, INVTYPE_WRIST = { S.WRIST },
	INVTYPE_HAND = { S.HAND }, INVTYPE_CLOAK = { S.BACK },
	INVTYPE_FINGER = { S.FINGER1, S.FINGER2, pair = true },
	INVTYPE_TRINKET = { S.TRINKET1, S.TRINKET2, pair = true },
	INVTYPE_WEAPON = { S.MAINHAND, kind = "1h" },
	INVTYPE_WEAPONMAINHAND = { S.MAINHAND, kind = "mh" },
	INVTYPE_2HWEAPON = { S.MAINHAND, kind = "2h" },
	INVTYPE_WEAPONOFFHAND = { S.OFFHAND, kind = "oh" },
	INVTYPE_SHIELD = { S.OFFHAND, kind = "oh" },
	INVTYPE_HOLDABLE = { S.OFFHAND, kind = "oh" },
	INVTYPE_RANGED = { S.RANGED }, INVTYPE_RANGEDRIGHT = { S.RANGED }, INVTYPE_THROWN = { S.RANGED },
}
Scoring.EQUIP = EQUIP

Scoring.SLOT_NAMES = {
	[1] = L["Head"], [2] = L["Neck"], [3] = L["Shoulder"], [5] = L["Chest"], [6] = L["Waist"], [7] = L["Legs"],
	[8] = L["Feet"], [9] = L["Wrist"], [10] = L["Hands"], [11] = L["Ring"], [12] = L["Ring"],
	[13] = L["Trinket"], [14] = L["Trinket"], [15] = L["Back"], [16] = L["Main Hand"], [17] = L["Off Hand"], [18] = L["Ranged"],
}

-- Armor-subclass: 1 cloth, 2 leather, 3 mail, 4 plate.
function Scoring.PreferredArmor(class, level)
	if class == "WARRIOR" or class == "PALADIN" then return level >= 40 and 4 or 3 end
	if class == "HUNTER" or class == "SHAMAN" then return level >= 40 and 3 or 2 end
	if class == "ROGUE" or class == "DRUID" then return 2 end
	return 1
end

-- Rejects armor of the "wrong" type (e.g. leather for a level 45 warrior) when strict is on.
function Scoring.ArmorTypeOK(classID, subclassID, equipLoc, class, level, strict)
	if not strict then return true end
	if classID ~= 4 then return true end              -- not armor
	if equipLoc == "INVTYPE_CLOAK" then return true end
	if subclassID == nil or subclassID < 1 or subclassID > 4 then return true end -- jewelry, shields, off-hands
	return subclassID == Scoring.PreferredArmor(class, level)
end

-- What each class can ever equip (item subclass IDs). Weapons (class 2): 0 axe, 1 two-handed axe, 2 bow,
-- 3 gun, 4 mace, 5 two-handed mace, 6 polearm, 7 sword, 8 two-handed sword, 10 staff, 13 fist weapon,
-- 14 miscellaneous, 15 dagger, 16 thrown, 18 crossbow, 19 wand, 20 fishing pole.
-- Armor (class 4): 0 miscellaneous, 1 cloth, 2 leather, 3 mail, 4 plate, 6 shield, 7 libram, 8 idol, 9 totem.
local function set(...) local t = {} for _, v in ipairs({ ... }) do t[v] = true end return t end
-- Weapon and armor types per class on WoW Forever: checked against the game's own SkillRaceClassInfo (which classes
-- can learn each weapon / armor skill, build 1.60.1.70938) on 2026-11-20 - the whole table matches (tests/rules.lua).
-- Druids use polearms and rogues one-handed axes there (both were missing before 0.17.8); hunters do use thrown
-- weapons (wowsims' ClassWeaponTypeCapabilities leaves that out).
local WEAPONS = {
	WARRIOR = set(0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18),
	PALADIN = set(0, 1, 4, 5, 6, 7, 8),
	HUNTER = set(0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18),
	ROGUE = set(0, 2, 3, 4, 7, 13, 15, 16, 18),
	PRIEST = set(4, 10, 15, 19),
	SHAMAN = set(0, 1, 4, 5, 10, 13, 15),
	MAGE = set(7, 10, 15, 19),
	WARLOCK = set(7, 10, 15, 19),
	DRUID = set(4, 5, 6, 10, 13, 15),
}
local ARMOR = {
	WARRIOR = set(1, 2, 3, 4, 6), PALADIN = set(1, 2, 3, 4, 6, 7),
	HUNTER = set(1, 2, 3), SHAMAN = set(1, 2, 3, 6, 9),
	ROGUE = set(1, 2), DRUID = set(1, 2, 8),
	PRIEST = set(1), MAGE = set(1), WARLOCK = set(1),
}
-- mail (hunter, shaman) and plate (warrior, paladin) are learned at level 40 (SkillRaceClassInfo MinLevel 40 on
-- WoW Forever, build 1.60.1.70938)
local LEARNED_AT_40 = { HUNTER = 3, SHAMAN = 3, WARRIOR = 4, PALADIN = 4 }
-- polearms are learned at level 20 by every class that can use them (SkillRaceClassInfo MinLevel 20)
local POLEARM_LEVEL = 20

-- Gear a class can equip but gets nothing from (player report 2026-11-21): a hunter can equip a thrown weapon, but
-- Auto Shot and every hunter shot need a bow, gun or crossbow (the game's SpellEquippedItems: Auto Shot 75, Arcane
-- Shot, Multi-Shot, Aimed Shot, stings = subclasses 2, 3, 18); a thrown weapon only gives Throw. Never suggested.
function Scoring.Useless(class, classID, subclassID)
	return class == "HUNTER" and classID == 2 and subclassID == 16
end

-- Class bits of ItemSparse.AllowableClass (bit classID - 1), for gear only some classes can use (ClassData.lua).
local CLASS_BIT = { WARRIOR = 1, PALADIN = 2, HUNTER = 4, ROGUE = 8, PRIEST = 16, SHAMAN = 64, MAGE = 128,
	WARLOCK = 256, DRUID = 1024 }
function Scoring.ClassAllowed(class, itemID)
	local data = CU.ClassData
	local mask = itemID and data and data.items[itemID]
	local b = class and CLASS_BIT[class]
	if not (mask and b) then return true end
	return math.floor(mask / b) % 2 == 1
end

-- Can this class (at this level) ever wear or wield the item? Unknown classes and item types are allowed.
-- itemID (optional): gear only some classes can use ("Classes: Rogue", ClassData.lua) says no for the others.
function Scoring.CanUse(class, level, classID, subclassID, equipLoc, itemID)
	if not Scoring.ClassAllowed(class, itemID) then return false end
	if not class or subclassID == nil then return true end
	if classID == 2 then
		local w = WEAPONS[class]
		if subclassID == 6 and level and level < POLEARM_LEVEL then return false end
		return not w or subclassID == 14 or subclassID == 20 or w[subclassID] == true
	elseif classID == 4 then
		if subclassID == 0 or equipLoc == "INVTYPE_CLOAK" then return true end
		local a = ARMOR[class]
		if not a then return true end
		if not a[subclassID] then return false end
		if LEARNED_AT_40[class] == subclassID and level and level < 40 then return false end
		return true
	end
	return true
end

---------------------------------------------------------------------------
-- Comparison
-- equipped: [slot] = { score = n, kind = "2h"|..., itemID = n } (nil = empty slot)
-- uniqueID: the item's ID when it is unique-equipped. Then it can only replace its own copy,
-- never sit in the other ring/trinket/weapon slot next to it.
-- Returns gain, oldScore, slot (or nil if not relevant).
---------------------------------------------------------------------------
-- offScore: the item's score in the off hand (a one-hander for a dual wielder), if it differs.
-- Hit and expertise over their caps are worth nothing (Scoring.HitDelta), but an item's score counts all of it. Player
-- report 2026-12-02: a ring with hit over the cap looked strong, so a new ring was compared with the other ring (a real
-- upgrade hidden), and the upgrade % was divided by a score full of worthless hit (raising the hit weight made a 17%
-- upgrade 3%). cap (Scoring.CapBase): the hit and expertise of the gear compared with, per slot, and the caps; with it
-- Compare picks the slot by the capped gain and returns the old score without the hit over the cap. nil: as before.
-- The part of `amount` hit (or expertise) that is over the cap, valued: worn = the gear's own (cur includes it),
-- else hit you would add on top of cur.
function Scoring.CapWaste(capped, amount, worn)
	if not (capped and capped.w and capped.w ~= 0 and amount and amount > 0) then return 0 end
	local cur, cap = capped.cur, capped.cap
	if capped.mid then -- a cap in two parts (Scoring.HitDelta): the points' value below their full value
		if worn then return capped.w * amount - (TwoPartValue(capped, cur) - TwoPartValue(capped, cur - amount)) end
		return capped.w * amount - (TwoPartValue(capped, cur + amount) - TwoPartValue(capped, cur))
	end
	local useful
	if worn then useful = math.min(cap, cur) - math.min(cap, cur - amount)
	else useful = math.min(cap, cur + amount) - math.min(cap, cur) end
	return capped.w * (amount - useful)
end

-- The hit and expertise per slot of a gear set (equipped or owned entries), with ctx.hit / ctx.exp. hitIn, expIn:
-- Engine.HitIn and Engine.ExpertiseIn (they read the items). nil when neither cap applies (the Pawn model, no weight).
function Scoring.CapBase(hit, exp, entries, hitIn, expIn)
	if not (hit or exp) or not entries then return nil end
	local b = { hit = hit, exp = exp, h = {}, e = {} }
	for s = 1, 18 do
		if entries[s] then
			b.h[s] = hit and hitIn(entries, { s }, hit.kind) or 0
			b.e[s] = exp and expIn(entries, { s }) or 0
		end
	end
	return b
end

-- s2: a second slot (a two-hander replaces main and off hand) or nil. No tables or functions are made per call: this
-- runs for every item of a scan.
local function CapDelta(cap, s1, s2, newHit, newExp)
	if not cap then return 0 end
	local oh, oe = cap.h[s1] or 0, cap.e[s1] or 0
	if s2 then oh, oe = oh + (cap.h[s2] or 0), oe + (cap.e[s2] or 0) end
	return Scoring.HitDelta(cap.hit, newHit or 0, oh) + Scoring.HitDelta(cap.exp, newExp or 0, oe)
end
Scoring.CapDelta = CapDelta
-- the old score of these slots without their hit and expertise over the cap (an item worth only that: a tiny score,
-- so it still counts as an item, not an empty slot)
local function CapOld(cap, s1, s2, raw)
	if not cap or raw <= 0 then return raw end
	local oh, oe = cap.h[s1] or 0, cap.e[s1] or 0
	if s2 then oh, oe = oh + (cap.h[s2] or 0), oe + (cap.e[s2] or 0) end
	local o = raw - Scoring.CapWaste(cap.hit, oh, true) - Scoring.CapWaste(cap.exp, oe, true)
	return o > 0 and o or 0.001
end
Scoring.CapOld = CapOld

local function ScoreIn(equipped, slot) local e = equipped[slot]; return e and e.score or 0 end
-- gain and old score for replacing slot s1 (and s2), with cap: hit and expertise only up to their caps
local function Replace(equipped, new, s1, s2, cap, newHit, newExp)
	local raw = ScoreIn(equipped, s1) + (s2 and ScoreIn(equipped, s2) or 0)
	return new - raw + CapDelta(cap, s1, s2, newHit, newExp), CapOld(cap, s1, s2, raw), s1
end

local function CompareRaw(equipLoc, newScore, equipped, canDualWield, uniqueID, offScore, cap, newHit, newExp)
	local def = EQUIP[equipLoc]
	if not def then return nil end

	local mh = equipped[S.MAINHAND]
	local mhIs2H = mh and mh.kind == "2h"

	if def.pair or (def.kind == "1h" and canDualWield) then
		local a, b = def[1], def[2] or S.OFFHAND
		-- a one-hander scores less in the off hand than in the main hand
		local nb = (def.kind == "1h" and offScore) or newScore
		-- a 1h in the off hand requires the main hand not to be a 2h
		if def.kind == "1h" and mhIs2H then
			return Replace(equipped, newScore, a, nil, cap, newHit, newExp)
		end
		if uniqueID then
			if equipped[a] and equipped[a].itemID == uniqueID then return Replace(equipped, newScore, a, nil, cap, newHit, newExp) end
			if equipped[b] and equipped[b].itemID == uniqueID then return Replace(equipped, nb, b, nil, cap, newHit, newExp) end
		end
		-- the slot where it helps most (an empty slot counts 0; same gain in both = the first)
		local ga, oa = Replace(equipped, newScore, a, nil, cap, newHit, newExp)
		local gb, ob = Replace(equipped, nb, b, nil, cap, newHit, newExp)
		if gb > ga then return gb, ob, b end
		return ga, oa, a
	end

	if def.kind == "2h" then
		return Replace(equipped, newScore, S.MAINHAND, (not mhIs2H) and S.OFFHAND or nil, cap, newHit, newExp)
	end

	if def.kind == "oh" then
		if mhIs2H then return nil end -- can't be used without dropping the 2h weapon
		return Replace(equipped, newScore, S.OFFHAND, nil, cap, newHit, newExp)
	end

	return Replace(equipped, newScore, def[1], nil, cap, newHit, newExp)
end

-- Scores are rounded to 4 decimals after adding their stats in table order, which varies, so the same item can come
-- out 0.0001 apart: a gain that small is no gain (bug review 2026-11-21, #8 - an item you wear could show as +0%).
local NO_GAIN = 0.001
-- cap, newHit, newExp (optional): Scoring.CapBase of `equipped`, and the new item's hit (Scoring.HitOf) and expertise.
function Scoring.Compare(equipLoc, newScore, equipped, canDualWield, uniqueID, offScore, cap, newHit, newExp)
	local gain, old, slot = CompareRaw(equipLoc, newScore, equipped, canDualWield, uniqueID, offScore, cap, newHit, newExp)
	if gain and math.abs(gain) < NO_GAIN then gain = 0 end
	return gain, old, slot
end

-- For items that can go in two slots (rings, trinkets, one-handers when you dual wield): the gain in
-- each slot, so a tooltip can show the difference against both items you wear.
-- Returns { { slot, gain, old }, { slot, gain, old } }, or nil when only one slot is possible.
function Scoring.ComparePerSlot(equipLoc, newScore, equipped, canDualWield, uniqueID, offScore, cap, newHit, newExp)
	local def = EQUIP[equipLoc]
	if not def or not (def.pair or (def.kind == "1h" and canDualWield)) then return nil end
	local a, b = def[1], def[2] or S.OFFHAND
	local mh = equipped[S.MAINHAND]
	if def.kind == "1h" and mh and mh.kind == "2h" then return nil end
	-- a unique item you already wear can only replace itself
	if uniqueID then
		for _, s in ipairs({ a, b }) do
			if equipped[s] and equipped[s].itemID == uniqueID then return nil end
		end
	end
	local function sc(slot) local e = equipped[slot]; return e and e.score or 0 end
	local nb = (def.kind == "1h" and offScore) or newScore
	local function g(x) return math.abs(x) < NO_GAIN and 0 or x end
	return { { slot = a, gain = g(newScore - sc(a) + CapDelta(cap, a, nil, newHit, newExp)), old = CapOld(cap, a, nil, sc(a)) },
		{ slot = b, gain = g(nb - sc(b) + CapDelta(cap, b, nil, newHit, newExp)), old = CapOld(cap, b, nil, sc(b)) } }
end

-- Short names for the two slots of a pair, for tooltips: R1/R2, T1/T2, MH/OH.
Scoring.SLOT_SHORT = { [11] = "R1", [12] = "R2", [13] = "T1", [14] = "T2", [16] = "MH", [17] = "OH" }

-- The best weapon set from a list of weapons you own: one two-hander, or a main hand plus an off hand
-- (a shield, held-in-off-hand item or off-hand weapon, or a second one-hander if you can dual wield).
-- items: { score, kind = "2h"|"1h"|"mh"|"oh", itemID, unique } with the worn ones first (they win ties).
-- Returns mainHand, offHand (offHand nil for a two-hander or no off hand).
-- waste (optional): function(item) -> the item's hit and expertise over their caps, valued (Scoring.CapWaste); taken
-- off its score for choosing the set only (the items keep their scores).
function Scoring.BestWeaponSet(items, canDualWield, waste)
	local function w(it) return waste and it and waste(it) or 0 end
	local best2h, worn2h
	local mains, offs = { false }, { false } -- false = leave the slot empty
	for _, it in ipairs(items) do
		if it.kind == "2h" then
			if not it.fromBags then worn2h = true end
			if not best2h or it.score - w(it) > best2h.score - w(best2h) then best2h = it end
		elseif it.kind == "1h" or it.kind == "mh" then
			mains[#mains + 1] = it
			if it.kind == "1h" and canDualWield then offs[#offs + 1] = it end
		elseif it.kind == "oh" then
			offs[#offs + 1] = it
		end
	end
	-- a one-hander has a main hand score and a (lower) off hand score
	local function mainScore(it) return it.mainScore or it.score end
	local function offScore(it) return it.offScore or it.score end
	local bestMain, bestOff, bestScore = nil, nil, -1
	for _, m in ipairs(mains) do
		for _, o in ipairs(offs) do
			local same = m and o and (m == o or (m.unique and m.itemID == o.itemID))
			if not same then
				local sc = (m and mainScore(m) - w(m) or 0) + (o and offScore(o) - w(o) or 0)
				-- a set with a weapon in the main hand always beats one without (equal scores used to leave it empty)
				if (m and not bestMain) or (sc > bestScore and (m or not bestMain)) then bestMain, bestOff, bestScore = m or nil, o or nil, sc end
			end
		end
	end
	-- (and an off hand alone never stands in for the two-hander you wear: it can't be held next to it. A two-hander that
	-- only lies in the bags doesn't push out a shield you wear: that would make worse weapons look like upgrades)
	if best2h and ((worn2h and not bestMain) or best2h.score - w(best2h) > bestScore) then return best2h, nil end
	-- hand back each with the score for the hand it ends up in
	local function as(it, score)
		if not it or it.score == score then return it end
		local c = {}
		for k, v in pairs(it) do c[k] = v end
		c.score = score
		return c
	end
	return as(bestMain, bestMain and mainScore(bestMain)), as(bestOff, bestOff and offScore(bestOff))
end

-- The equipped slots an item would replace (matches Compare: a 2h replaces main + off hand).
function Scoring.ReplacedSlots(equipLoc, slot, equipped)
	local def = EQUIP[equipLoc]
	if def and def.kind == "2h" then
		local mh = equipped[S.MAINHAND]
		if mh and mh.kind == "2h" then return { S.MAINHAND } end
		return { S.MAINHAND, S.OFFHAND }
	end
	return { slot }
end

---------------------------------------------------------------------------
-- Budget and "best for the price"
---------------------------------------------------------------------------

-- Automatic max price per item from level: level^2 x 2.5 silver
-- (lvl 10 ~ 2.5g, lvl 20 ~ 10g, lvl 40 ~ 40g, lvl 60 ~ 90g).
function Scoring.AutoBudget(level)
	level = math.max(1, level or 1)
	return math.max(5000, level * level * 250)
end

-- The "base cost" added to every price when ranking by upgrade per gold: 15% of what gear usually
-- costs at your level (AutoBudget), so an item for 1 copper with +1 does not beat one for 5g with +30.
-- It follows your level, not your max price: the max price is only a ceiling and never changes which
-- of two affordable items wins.
function Scoring.BaseCost(level)
	return Scoring.AutoBudget(level) * 0.15
end

-- Value = gain per gold, with the base cost added to the price.
function Scoring.Value(gain, price, baseCost)
	return gain / math.max((price + (baseCost or 0)) / 10000, 0.01)
end

-- Best first. Normal: most upgrade per gold. Rich mode: the biggest upgrade, whatever it costs
-- (within the max price, which the caller has already applied). Ties: the cheaper one.
function Scoring.SortResults(results, baseCost, rich)
	-- r.cost: the price minus the vendor price when that setting is on (Engine.Cost), else the price
	for _, r in ipairs(results) do r.value = Scoring.Value(r.gain, r.cost or r.price, baseCost) end
	local key = rich and "gain" or "value"
	table.sort(results, function(a, b)
		if a[key] ~= b[key] then return a[key] > b[key] end
		return (a.cost or a.price) < (b.cost or b.price)
	end)
	return results
end

-- Shorter names for the spec buttons in the auction house window, where a class with four specs has less room.
Scoring.SPEC_SHORT = { ["HUNTER.SVMELEE"] = L["SV Melee"] }

-- Display groups: rings and trinkets share one row each.
Scoring.GROUPS = {
	{ key = 1,  name = L["Head"],     slots = { 1 } },
	{ key = 2,  name = L["Neck"],      slots = { 2 } },
	{ key = 3,  name = L["Shoulder"],   slots = { 3 } },
	{ key = 15, name = L["Back"],     slots = { 15 } },
	{ key = 5,  name = L["Chest"],     slots = { 5 } },
	{ key = 9,  name = L["Wrist"],   slots = { 9 } },
	{ key = 10, name = L["Hands"],    slots = { 10 } },
	{ key = 6,  name = L["Waist"],     slots = { 6 } },
	{ key = 7,  name = L["Legs"],       slots = { 7 } },
	{ key = 8,  name = L["Feet"],    slots = { 8 } },
	{ key = 11, name = L["Rings"],     slots = { 11, 12 } },
	{ key = 13, name = L["Trinkets"],  slots = { 13, 14 } },
	{ key = 16, name = L["Main Hand"], slots = { 16 } },
	{ key = 17, name = L["Off Hand"],  slots = { 17 } },
	{ key = 18, name = L["Ranged"],    slots = { 18 } },
}
local SLOT_TO_GROUP = {}
for _, g in ipairs(Scoring.GROUPS) do for _, s in ipairs(g.slots) do SLOT_TO_GROUP[s] = g.key end end
Scoring.SLOT_TO_GROUP = SLOT_TO_GROUP

-- results (sorted) -> [groupKey] = { up to `limit` best }
function Scoring.GroupResults(results, limit)
	limit = limit or math.huge
	local groups = {}
	for _, r in ipairs(results) do
		local key = SLOT_TO_GROUP[r.slot]
		if key then
			groups[key] = groups[key] or {}
			if #groups[key] < limit then table.insert(groups[key], r) end
		end
	end
	return groups
end
