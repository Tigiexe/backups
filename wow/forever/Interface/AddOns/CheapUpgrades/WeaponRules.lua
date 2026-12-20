-- WeaponRules.lua: what may be suggested for a character (user rules, 2026-11-22):
--   1. a fishing pole is never measured or suggested as a weapon
--   2. never a weapon or armor type you haven't learned
--   3. never a weapon that stops your abilities: that is no upgrade
--   4. your own ticks (settings, Weapons and armor) are the safety net
-- It only decides what Cheap Upgrades suggests. It never equips, hides or changes anything in the game.
--
-- Game data: WoW Forever build 1.60.1.71037 (SpellEquippedItems, SpellMisc's main / off hand attributes, the trait
-- definitions and the proficiency spells of SkillLineAbility).
local _, CU = ...
local L = CU.L
local Scoring, Engine = CU.Scoring, CU.Engine

local Rules = {}
CU.WeaponRules = Rules

local MAIN, OFF = Scoring.SLOTS.MAINHAND, Scoring.SLOTS.OFFHAND
local WEAPON, ARMOR = 2, 4
local DAGGER, SHIELD, MISC, POLE = 15, 6, 14, 20

-- The passive spell you have when you can use a type. Keys: "w" / "a" + the item subclass.
local PROFICIENCY = {
	w0 = 196, w1 = 197, w2 = 264, w3 = 266, w4 = 198, w5 = 199, w6 = 200, w7 = 201, w8 = 202, w10 = 227,
	w13 = 15590, w15 = 1180, w16 = 2567, w18 = 5011, w19 = 5009,
	a1 = 9078, a2 = 9077, a3 = 8737, a4 = 750, a6 = 9116,
}

local CHECK_SLOTS = { 5, 7, 16, 17, 18 } -- worn slots that prove a type is learned
-- The same keys by item class and subclass, so looking one up for every item of a scan builds no strings.
local KEYS = { [2] = {}, [4] = {} }
for key in pairs(PROFICIENCY) do
	local prefix, sub = key:match("^([wa])(%d+)$")
	KEYS[prefix == "w" and 2 or 4][tonumber(sub)] = key
end

-- The abilities that stop working with another weapon (every rank). Hunters' shots need a bow, gun or crossbow:
-- those are the only ranged weapons they get (Scoring.CanUse, Scoring.Useless).
local SPELLS = {
	ROGUE = {
		mutilate = { 399956, 1241582, 1241584 },
		backstab = { 53, 2589, 2590, 2591, 8721, 11279, 11280, 11281, 25300 },
		ambush = { 8676, 8724, 8725, 11267, 11268, 11269 },
		shank = { 1329283, 1329549 },
	},
	WARRIOR = {
		shieldslam = { 23922, 23923, 23924, 23925 },
		shieldblock = { 2565 },
		shieldbash = { 72, 1671, 1672 },
		shieldwall = { 871 },
	},
	PALADIN = {
		holyshield = { 20925, 20927, 20928, 1239570 },
		hammer = { 407632 },
	},
}
-- talent definition -> ability (read by Talents:Read)
Rules.TALENTS = { [135239] = "mutilate", [135490] = "shieldslam", [135153] = "holyshield" }
local TALENT_CLASS = { mutilate = "ROGUE", shieldslam = "WARRIOR", holyshield = "PALADIN" }

local function Set(...) local t = {} for _, v in ipairs({ ... }) do t[v] = true end return t end
local DAGGERS = Set(DAGGER)
local HAMMER_MAIN = Set(0, 4, 7) -- one-handed axe, mace or sword
-- Almost every strike of these classes, and a shaman's weapon enchants, need a real weapon in the main hand: not a
-- miscellaneous one (Mining Pick, Skinning Knife, Blacksmith Hammer) or an item that is no weapon at all. The spell
-- each class has from the start stands for them in the tooltip.
local REAL_MAIN = { WARRIOR = 78, PALADIN = 679, HUNTER = 2973, ROGUE = 1752, SHAMAN = 8017 }
local STRIKE = {} -- the need itself, made once: it is the same at every evaluation
for class, id in pairs(REAL_MAIN) do STRIKE[class] = { spell = "strike", realMain = true, id = id } end
local NONE = {} -- never written to

-- The ranged slot: a few quest and toy items (Egan's Blaster, a replica rifle) go there without being a weapon
-- that shoots. Nobody's Shoot, Throw or shots work with those.
local RANGED_LOC = { INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true }
local SHOOTS = Set(2, 3, 16, 18, 19)

-- A value the game may hide from addons ("secret") counts as no answer.
local unsure = false -- the game hid or didn't give an answer that is being kept: asked again when the fight ends
local function Call(f, ...)
	if type(f) ~= "function" then return nil end
	local ok, v = pcall(f, ...)
	if not ok or (issecretvalue and issecretvalue(v)) then return nil end
	return v
end

-- Only "known": IsSpellKnownOrInSpellBook also says yes to what is merely in the spellbook, and WoW Forever's
-- spellbook code handles unlearned spells (SpellBookItemType.FutureSpell; not seen in game).
local function Known(id)
	local book = _G.C_SpellBook
	local answer
	if book and book.IsSpellKnown then answer = Call(book.IsSpellKnown, id) else answer = Call(_G.IsPlayerSpell, id) end
	if answer == nil then unsure = true end
	return answer == true
end

-- What the spellbook said, kept until something can have changed it (the events at the bottom, a full evaluation):
-- loot evaluates every spec you follow, and asking about 25 spells each time added a good 200 game calls per loot.
-- "No answer" is kept only after the login step (before it the spellbook may still be loading): a game that doesn't
-- report proficiencies was asked 48 times per loot (N1). Both answers go when the spells change.
local learnedTypes, learnedSpells = nil, {}
-- A spellbook without even Auto Attack or the class's first strike is still loading, whatever the events say: its
-- "no answer" is kept this many seconds, so one loot asks once and a late spellbook is still seen.
local EMPTY_BOOK_WAIT, AUTO_ATTACK = 2, 6603
local readAgainAt = nil
local function Clock() return _G.GetTime and _G.GetTime() or 0 end
local function BookLoaded()
	if Known(AUTO_ATTACK) then return true end
	local _, class = UnitClass("player")
	return REAL_MAIN[class] ~= nil and Known(REAL_MAIN[class])
end
local checkedWorn, checkedAnswer = {}, nil -- the worn check's last answer, for the same gear
function Rules.ForgetSpells() learnedTypes, learnedSpells, checkedWorn, checkedAnswer, unsure, readAgainAt = nil, {}, {}, nil, false, nil end
local function ReadTypes()
	if not Known(PROFICIENCY.a1) then return false end
	local out, weapon = {}, false
	for key, id in pairs(PROFICIENCY) do
		if Known(id) then
			out[key] = true
			if key:sub(1, 1) == "w" then weapon = true end
		end
	end
	if not weapon then return false end
	return out
end
local function LearnedTypes()
	if readAgainAt and Clock() >= readAgainAt then Rules.ForgetSpells() end
	if learnedTypes ~= nil then return learnedTypes end
	local out = ReadTypes()
	if out or CU.loginDone then learnedTypes = out end
	if not out and CU.loginDone and not BookLoaded() and not unsure then readAgainAt = Clock() + EMPTY_BOOK_WAIT end
	return out
end

-- The types you have learned ({ w7 = true, a1 = true ... }), or false when the game doesn't answer (then the class
-- rules decide). Every character knows Cloth and at least one weapon type, so anything less is no answer.
function Rules.Trained(equipped)
	local out = LearnedTypes()
	if not out then return false end
	-- you can't wear what you haven't learned: a worn type the game doesn't report means this check can't be
	-- trusted, and then the class rules decide rather than hide gear you can use
	local changed = checkedAnswer == nil
	for _, slot in ipairs(CHECK_SLOTS) do
		-- equipped: the evaluation (or the snapshot) already has the links, so the game isn't asked again
		local link
		if equipped then
			link = equipped[slot]
			if type(link) == "table" then link = link.link end
		elseif GetInventoryItemLink then
			link = GetInventoryItemLink("player", slot)
		end
		link = link or false
		if checkedWorn[slot] ~= link then checkedWorn[slot] = link; changed = true end
	end
	-- every spec you follow asks this at every loot: the same gear gets the same answer without looking again
	if changed then
		checkedAnswer = out
		for _, slot in ipairs(CHECK_SLOTS) do
			local link = checkedWorn[slot]
			if link then
				local _, _, _, loc, _, cid, sub = Engine.GetItemInfoInstant(link)
				local key = loc ~= "INVTYPE_CLOAK" and KEYS[cid] and KEYS[cid][sub]
				if key and not out[key] then checkedAnswer = false end
			end
		end
	end
	return checkedAnswer
end

-- Your abilities from the lists above ({ backstab = true ... }).
function Rules.Abilities(class)
	local out, have = {}, class and learnedSpells[class]
	if not have and SPELLS[class] then
		have = {}
		for key, ids in pairs(SPELLS[class]) do
			for _, id in ipairs(ids) do
				if Known(id) then have[key] = true; break end
			end
		end
		if learnedTypes ~= nil then learnedSpells[class] = have end -- kept exactly as long as the types (LearnedTypes)
	end
	for key in pairs(have or {}) do out[key] = true end
	if CU.Talents then
		CU.Talents:Ranks() -- reads the talents: the weights only do that when they use them
		for key in pairs(CU.Talents.ruleTalents or {}) do
			if TALENT_CLASS[key] == class then out[key] = true end
		end
	end
	return out
end

local function Instant(link)
	local _, _, _, loc, _, cid, sub = Engine.GetItemInfoInstant(link)
	return cid, sub, loc
end

function Rules.IsPole(classID, subclassID)
	return classID == WEAPON and subclassID == POLE
end

-- The weapons you fight with: { main = subclass, offClass, offSub }. While you fish or hold nothing in the main
-- hand, the last ones (saved per character), so fishing doesn't make Backstab's dagger forgettable.
local function FightingWeapons(equipped, saved)
	local main = equipped[MAIN]
	if main and main.link then
		local cid, sub = Instant(main.link)
		if cid == WEAPON and sub and sub ~= POLE then
			local now = { main = sub }
			local off = equipped[OFF]
			if off and off.link then now.offClass, now.offSub = Instant(off.link) end
			return now, true
		end
	end
	return saved or {}, false
end

-- What the abilities need:
--   main: the one-hand types the main hand may have
--   off: "dagger", "weapon" or "shield"; anything but "weapon" that fits is fine, so no two-handers
--   always: the ability needs it whatever you wear (a talent you picked); without it the rule only keeps what
--   your weapons give you now, so a rogue who fights with a sword still gets swords
local function Needs(class, specKey, has, worn)
	if not REAL_MAIN[class] then return NONE end -- casters and druids: no ability needs a kind of weapon
	local out = {}
	local function add(spell, n) n.spell = spell; out[#out + 1] = n end
	out[1] = STRIKE[class]
	local shieldOn = worn.offClass == ARMOR and worn.offSub == SHIELD
	if class == "ROGUE" then
		if has.mutilate then add("mutilate", { main = DAGGERS, off = "dagger", always = true }) end
		-- not Combat: it fights with Sinister Strike, which works with every one-hander, as Arms and Fury don't need their
		-- shield abilities (user, 2026-11-22: a dagger worn from level 4 on hid every main-hand sword from Combat)
		if worn.main == DAGGER and specKey ~= "COMBAT" then
			if has.backstab then add("backstab", { main = DAGGERS })
			elseif has.ambush then add("ambush", { main = DAGGERS }) end
		end
		if has.shank and worn.offClass == WEAPON then add("shank", { off = "weapon" }) end
	elseif class == "WARRIOR" then
		if has.shieldslam then add("shieldslam", { off = "shield", always = true })
		elseif specKey == "PROT" and shieldOn then
			local spell = (has.shieldblock and "shieldblock") or (has.shieldwall and "shieldwall") or (has.shieldbash and "shieldbash")
			if spell then add(spell, { off = "shield" }) end
		end
	elseif class == "PALADIN" then
		if has.holyshield then add("holyshield", { off = "shield", always = true })
		elseif specKey == "PROT" and shieldOn then add("shield", { off = "shield" }) end
		if specKey == "PROT" and has.hammer and worn.main and HAMMER_MAIN[worn.main] then
			add("hammer", { main = HAMMER_MAIN })
		end
	end
	return out
end

-- The key of an item's type in the settings and the saved ticks, or nil for what they never touch (capes,
-- jewelry, trinkets, relics, miscellaneous weapons).
function Rules.Key(classID, subclassID, equipLoc)
	if equipLoc == "INVTYPE_CLOAK" then return nil end
	if equipLoc == "INVTYPE_HOLDABLE" then return "held" end
	if not subclassID then return nil end
	local of = KEYS[classID]
	return of and of[subclassID] or nil
end

-- The spell's name in the game's language.
local function AbilityName(class, spell, id)
	local name
	if id then
		name = _G.C_Spell and Call(_G.C_Spell.GetSpellName, id)
	elseif spell == "shield" then
		local f = (C_Item and C_Item.GetItemSubClassInfo) or _G.GetItemSubClassInfo
		name = Call(f, ARMOR, SHIELD) or L["Off Hand"]
	else
		local ids = SPELLS[class] and SPELLS[class][spell]
		name = ids and _G.C_Spell and Call(_G.C_Spell.GetSpellName, ids[1])
	end
	return name or spell
end

-- Puts a character's rules on their evaluation context. Called before anything is compared.
function Rules.Prepare(ctx)
	local who, key = ctx.who, ctx.spec and ctx.spec.key
	local prefs, saved, abilities
	if who then
		-- another character: only what their snapshot says. nil = saved before 0.18.6
		ctx.trained, abilities = who.trained, who.abilities or {}
		prefs, saved = who.typePref, who.lastWeapons
	else
		ctx.trained, abilities = Rules.Trained(ctx.equippedAll or ctx.equipped), Rules.Abilities(ctx.class)
		prefs, saved = CU.chardb and CU.chardb.typePref, CU.chardb and CU.chardb.lastWeapons
	end
	ctx.types = (prefs and key and prefs[key]) or NONE
	local worn, fresh = FightingWeapons(ctx.equipped, saved)
	if fresh and not who and CU.chardb then CU.chardb.lastWeapons = worn end
	ctx.needs = Needs(ctx.class, key, abilities, worn)
end

local function Learned(ctx, classID, subclassID, equipLoc, key)
	if key == nil then key = Rules.Key(classID, subclassID, equipLoc) end
	if not key or key == "held" or ctx.trained == false then return true end
	if ctx.trained == nil then
		-- an alt saved before 0.18.6: what they learned is unknown, so no weapons or shields (armor: the class rules)
		if ctx.who then return classID ~= WEAPON and key ~= "a6" end
		return true
	end
	return ctx.trained[key] == true
end

-- The first need that rules an item out of a hand, or nil. A type you ticked on yourself is never ruled out.
local function Blocks(ctx, hand, kind, classID, subclassID, equipLoc, alwaysOnly)
	local needs = ctx.needs
	if not needs or #needs == 0 then return nil end
	local key = Rules.Key(classID, subclassID, equipLoc)
	if key and ctx.types and ctx.types[key] == true then return nil end
	for _, n in ipairs(needs) do
		if n.always or not alwaysOnly then
			if hand == MAIN then
				if n.realMain and (classID ~= WEAPON or subclassID == MISC) then return n end
				if kind == "2h" and (n.off or n.main) then return n end
				if n.main and not (classID == WEAPON and n.main[subclassID]) then return n end
			elseif n.off then
				local fits
				if n.off == "dagger" then fits = classID == WEAPON and subclassID == DAGGER
				elseif n.off == "shield" then fits = classID == ARMOR and subclassID == SHIELD
				else fits = classID == WEAPON and subclassID ~= MISC end -- Shank: not a pan or a tool
				if not fits then return n end
			end
		end
	end
	return nil
end

-- May this item be suggested or be the item to beat?
-- Returns the equip location to compare it as (a one-hander that may only go in one hand becomes that hand's),
-- or nil and why: "pole", "untrained", "typeoff", "ability" (and that ability's need).
function Rules.Resolve(ctx, classID, subclassID, equipLoc)
	-- runs for every item of a scan: the key is looked up once, and only tables are read
	if classID == WEAPON and subclassID == POLE then return nil, "pole" end
	if RANGED_LOC[equipLoc] and not (classID == WEAPON and SHOOTS[subclassID]) then
		return nil, "ability", { spell = "ranged", id = (ctx.class == "HUNTER" and 75) or (ctx.class == "WARRIOR" and 2480)
			or (ctx.class == "ROGUE" and 2480) or 5019 }
	end
	local key
	if equipLoc == "INVTYPE_HOLDABLE" then key = "held" -- of any item class: some torches are "junk" to the game
	elseif equipLoc ~= "INVTYPE_CLOAK" and subclassID and KEYS[classID] then key = KEYS[classID][subclassID] end
	if not key then
		-- capes, jewelry, trinkets, relics: no type to learn or tick and no hand to fight with
		local d = Scoring.EQUIP[equipLoc]
		if not (d and d.kind) then return equipLoc end
	elseif ctx.trained ~= false and not Learned(ctx, classID, subclassID, equipLoc, key) then
		return nil, "untrained"
	end
	if key and ctx.types and ctx.types[key] == false then return nil, "typeoff" end
	local def = Scoring.EQUIP[equipLoc]
	local kind = def and def.kind
	if not kind or not ctx.needs or #ctx.needs == 0 then return equipLoc end
	if kind == "oh" then
		local n = Blocks(ctx, OFF, kind, classID, subclassID, equipLoc)
		if n then return nil, "ability", n end
		return equipLoc
	end
	local noMain = Blocks(ctx, MAIN, kind, classID, subclassID, equipLoc)
	if kind ~= "1h" or not ctx.canDualWield then
		if noMain then return nil, "ability", noMain end
		return equipLoc
	end
	local noOff = Blocks(ctx, OFF, kind, classID, subclassID, equipLoc)
	if noMain and noOff then return nil, "ability", noMain end
	if noMain then return "INVTYPE_WEAPONOFFHAND" end
	if noOff then return "INVTYPE_WEAPONMAINHAND" end
	return equipLoc
end

-- Whether a tick under Weapons and armor lifts an ability rule: your own character only, and only a type that has a box
-- (no miscellaneous weapons, and no tick makes a replica rifle shoot).
function Rules.TickLifts(ctx, need, classID, subclassID, equipLoc)
	return not ctx.who and need ~= nil and need.spell ~= "ranged" and Rules.Key(classID, subclassID, equipLoc) ~= nil
end

function Rules.AbilityText(ctx, need)
	return need and AbilityName(ctx.class, need.spell, need.id)
end

-- An item's stats for the hand Resolve put it in.
function Rules.StatsFor(stats, equipLoc, resolved)
	if resolved ~= equipLoc and resolved == "INVTYPE_WEAPONOFFHAND" then return Scoring.AsOffhand(stats) end
	return stats
end

-- A weapon you wear that is not the item to beat: a fishing pole, or one a talented ability can't work with
-- (a sword under Mutilate). Like a two-hander with "only one-handed": on its way out.
function Rules.NotToBeat(ctx, slot, entry)
	if slot ~= MAIN and slot ~= OFF then return false end
	if not entry.link then return false end
	local cid, sub, loc = Instant(entry.link)
	if not cid then return false end
	if Rules.IsPole(cid, sub) then return true end
	local def = Scoring.EQUIP[loc]
	return Blocks(ctx, slot, def and def.kind, cid, sub, loc, true) ~= nil
end

-- A worn weapon as the owned set may use it: what you wear stays, but only in a hand your abilities allow.
function Rules.WornAs(ctx, slot, entry)
	if entry.kind ~= "1h" or not entry.link or not ctx.needs or #ctx.needs == 0 then return entry end
	local cid, sub, loc = Instant(entry.link)
	local other = (slot == MAIN) and OFF or MAIN
	if not Blocks(ctx, other, entry.kind, cid, sub, loc) then return entry end
	local copy = {}
	for k, v in pairs(entry) do copy[k] = v end
	if slot == MAIN then copy.kind, copy.score = "mh", entry.mainScore or entry.score
	else copy.kind, copy.score = "oh", entry.offScore or entry.score end
	return copy
end

-- Requirements only the item's tooltip knows (a PvP rank, a reputation, a race): the game shows that line in red.
-- Read only for the items the game's data says have one (ClassData.restricted, all soulbound: none is on the auction
-- house), so normal gear costs no tooltip; and remembered until the next full evaluation.
local metCache, patterns = {}, nil
local function Pattern(text)
	local p = text:gsub("%%%d%$", "%%"):gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
	p = p:gsub("%%s", ".+"):gsub("%%d", "%%d+")
	return "^" .. p .. "$"
end
function Rules.ClearRequirements() metCache, patterns = {}, nil end
function Rules.RequirementsMet(link, itemID)
	if not link then return true end
	local listed = CU.ClassData and CU.ClassData.restricted
	if listed and not itemID then itemID = Engine.GetItemInfoInstant(link) end
	if not (itemID and listed[itemID]) then return true end
	local hit = metCache[link]
	if hit ~= nil then return hit end
	if not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then return true end
	local ok, tip = pcall(C_TooltipInfo.GetHyperlink, link)
	if not ok or type(tip) ~= "table" or not tip.lines then return true end
	if not patterns then
		patterns = {}
		for _, name in ipairs({ "ITEM_REQ_REPUTATION", "ITEM_REQ_SPECIALIZATION", "ITEM_RACES_ALLOWED", "ITEM_REQ_SKILL" }) do
			if type(_G[name]) == "string" then patterns[#patterns + 1] = Pattern(_G[name]) end
		end
		if type(_G.ITEM_MIN_LEVEL) == "string" then patterns.level = Pattern(_G.ITEM_MIN_LEVEL) end
	end
	local met = true
	for _, line in ipairs(tip.lines) do
		local text, c = line.leftText, line.leftColor
		if text and c and not (issecretvalue and issecretvalue(text)) and (c.r or 0) > 0.9 and (c.g or 1) < 0.3 and (c.b or 1) < 0.3
			and not (patterns.level and text:find(patterns.level)) then -- the level is the level rule's business
			for _, p in ipairs(patterns) do
				if text:find(p) then met = false end
			end
		end
	end
	metCache[link] = met
	return met
end

-- Gear only some classes can use that the game's data files don't mark (player report 2026-12-01: a Feral Druid was
-- offered "The Shoveler", a two-handed mace for warriors only; it is not in ItemSparse build 1.60.1.71139 at all,
-- so ClassData.lua can't know it). The item's own tooltip still has the game's "Classes: Warrior" line
-- (ITEM_CLASSES_ALLOWED): read it once per item, only for gear about to be listed or hovered (never for a whole
-- scan), and check the class's name in it. Items ClassData knows are left to ClassData. Unreadable: allowed.
local classLines = {} -- [itemID] = the text after "Classes: ", or false for no such line
local classPattern
function Rules.ForgetClassLines() classLines = {} end -- for the tests

-- Whether a class's name is in the line as a name of its own: another class's name that contains it is taken out
-- first (Korean: the Warlock, 흑마법사, contains the Mage, 마법사 - process review 2026-12-06, F1).
local function Named(list, class, name)
	for _, names in ipairs({ _G.LOCALIZED_CLASS_NAMES_MALE, _G.LOCALIZED_CLASS_NAMES_FEMALE }) do
		if type(names) == "table" then
			for other, n in pairs(names) do
				if other ~= class and type(n) == "string" and #n > #name and n:find(name, 1, true) then
					list = list:gsub(n:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"), "\n")
				end
			end
		end
	end
	return list:find(name, 1, true) ~= nil
end
function Rules.ClassLineOK(class, itemID, link)
	if not (class and itemID) then return true end
	local data = CU.ClassData
	if data and data.items and data.items[itemID] then return true end -- Scoring.ClassAllowed has it
	local list = classLines[itemID]
	if list == nil then
		list = false
		if not classPattern and type(_G.ITEM_CLASSES_ALLOWED) == "string" then
			classPattern = "^" .. _G.ITEM_CLASSES_ALLOWED:gsub("%%%d%$", "%%"):gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.+)") .. "$"
		end
		if not (classPattern and C_TooltipInfo and C_TooltipInfo.GetHyperlink) then return true end
		local ok, tip = pcall(C_TooltipInfo.GetHyperlink, link or ("item:" .. itemID))
		if not ok or type(tip) ~= "table" or not tip.lines then return true end -- not cached: tried again later
		for _, line in ipairs(tip.lines) do
			local text = line.leftText
			if type(text) == "string" and not (issecretvalue and issecretvalue(text)) then
				local found = text:match(classPattern)
				if found then list = found break end
			end
		end
		classLines[itemID] = list
		CU.Count("classLines")
	end
	if not list then return true end
	for _, names in ipairs({ _G.LOCALIZED_CLASS_NAMES_MALE, _G.LOCALIZED_CLASS_NAMES_FEMALE }) do
		local name = type(names) == "table" and names[class]
		if type(name) == "string" and Named(list, class, name) then return true end
	end
	if not (_G.LOCALIZED_CLASS_NAMES_MALE or _G.LOCALIZED_CLASS_NAMES_FEMALE) then return true end -- can't tell
	return false
end

-- "Only the best armor type", with the armor you have learned (40+ without Plate trained: mail) and your ticks.
function Rules.ArmorOK(ctx, classID, subclassID, equipLoc)
	if classID ~= ARMOR or not ctx.strictArmor then return true end
	if Scoring.ArmorTypeOK(classID, subclassID, equipLoc, ctx.class, ctx.level, ctx.strictArmor) then return true end
	local key = Rules.Key(classID, subclassID, equipLoc)
	if key and ctx.types and ctx.types[key] == true then return true end
	if type(ctx.trained) ~= "table" then return false end
	local best = Scoring.PreferredArmor(ctx.class, ctx.level)
	return best > 1 and not ctx.trained["a" .. best] and subclassID == best - 1
end

---------------------------------------------------------------------------
-- The settings page (Weapons and armor)
---------------------------------------------------------------------------
local TWO_HAND = Set(1, 5, 6, 8, 10)
local RANGED = Set(2, 3, 16, 18, 19)
local WEAPON_ORDER = { 0, 4, 7, 1, 5, 8, 6, 10, 15, 13, 2, 18, 3, 16, 19 }
local ARMOR_ORDER = { 1, 2, 3, 4, 6 }

-- A key -> classID, subclassID, a usual equip location
local function Sample(key)
	if key == "held" then return ARMOR, 0, "INVTYPE_HOLDABLE" end
	local prefix, sub = key:match("^([wa])(%d+)$")
	sub = tonumber(sub)
	if prefix == "a" then return ARMOR, sub, sub == SHIELD and "INVTYPE_SHIELD" or "INVTYPE_CHEST" end
	return WEAPON, sub, (TWO_HAND[sub] and "INVTYPE_2HWEAPON") or (RANGED[sub] and "INVTYPE_RANGED") or "INVTYPE_WEAPON"
end

-- The types a class can ever use (the page's boxes): two lists of keys, weapons and armor.
function Rules.ClassTypes(class)
	local weapons, armor = {}, {}
	for _, sub in ipairs(WEAPON_ORDER) do
		if Scoring.CanUse(class, 60, WEAPON, sub, "INVTYPE_WEAPON") and not Scoring.Useless(class, WEAPON, sub) then
			weapons[#weapons + 1] = "w" .. sub
		end
	end
	for _, sub in ipairs(ARMOR_ORDER) do
		if Scoring.CanUse(class, 60, ARMOR, sub, "INVTYPE_CHEST") then armor[#armor + 1] = "a" .. sub end
	end
	armor[#armor + 1] = "held"
	return weapons, armor
end

function Rules.TypeName(key)
	local cid, sub = Sample(key)
	if key == "held" then return _G.INVTYPE_HOLDABLE or key end
	local f = (C_Item and C_Item.GetItemSubClassInfo) or _G.GetItemSubClassInfo
	return Call(f, cid, sub) or key
end

-- Why a box can't be changed: "level", "untrained" or "pref" (the two-handed / one-handed setting), or nil.
function Rules.TypeLocked(ctx, key)
	local cid, sub, loc = Sample(key)
	if not Scoring.CanUse(ctx.class, ctx.level, cid, sub, loc) then return "level" end
	if not Learned(ctx, cid, sub, loc) then return "untrained" end
	local def = Scoring.EQUIP[loc]
	if def and not Engine.WeaponAllowed(ctx.weaponPref, def.kind) then return "pref" end
	return nil
end

-- What a box shows: "on", "off", or for a one-hander your abilities allow in one hand only "off16" (main hand
-- only) or "off17" (off hand only). types: the ticks to assume (default: the saved ones).
function Engine.TypeState(ctx, key, types)
	local cid, sub, loc = Sample(key)
	local c = setmetatable({ types = types or ctx.types or {} }, { __index = ctx })
	if Rules.TypeLocked(c, key) then return "off" end
	if not Rules.ArmorOK(c, cid, sub, loc) then return "off" end
	local as = Rules.Resolve(c, cid, sub, loc)
	if not as then return "off" end
	if as ~= loc then return as == "INVTYPE_WEAPONOFFHAND" and "off17" or "off16" end
	return "on"
end

-- value: true, false or nil (automatic). Per character and spec.
function CU:SetTypePref(key, value, spec)
	spec = spec or self:SettingsSpec()
	if not spec then return end
	local all = self.chardb.typePref or {}
	local t = all[spec.key] or {}
	t[key] = value
	if next(t) == nil then all[spec.key] = nil else all[spec.key] = t end
	self.chardb.typePref = all
	self:Evaluate()
end

-- "Automatic": every tick of the spec back to what Cheap Upgrades decides.
function CU:ResetTypePrefs(spec)
	spec = spec or self:SettingsSpec()
	if not (spec and self.chardb.typePref) then return end
	self.chardb.typePref[spec.key] = nil
	self:Evaluate()
end

-- A click on a box: on -> off; off or one hand only -> on. A click that lands on the automatic state saves
-- nothing, so plate still arrives at 40 by itself.
function CU:ClickType(key, spec)
	spec = spec or self:SettingsSpec()
	if not spec then return end
	local ctx = Engine:Context(spec)
	if Rules.TypeLocked(ctx, key) then return end
	local want = Engine.TypeState(ctx, key) ~= "on"
	local auto = {}
	for k, v in pairs(ctx.types or {}) do if k ~= key then auto[k] = v end end
	local automatic = Engine.TypeState(ctx, key, auto)
	local value = want
	if automatic == (want and "on" or "off") then value = nil end
	self:SetTypePref(key, value, spec)
end

---------------------------------------------------------------------------
-- Trained a weapon or learned an ability: work the suggestions out again
---------------------------------------------------------------------------
local function Signature()
	local parts = {}
	for key in pairs(Rules.Trained() or {}) do parts[#parts + 1] = key end
	local _, class = UnitClass("player")
	for key in pairs(Rules.Abilities(class)) do parts[#parts + 1] = key end
	table.sort(parts)
	return table.concat(parts, ",")
end

local last, pending, waiting = nil, false, false
local ev = CreateFrame("Frame")
for _, e in ipairs({ "SPELLS_CHANGED", "SKILL_LINES_CHANGED", "LEARNED_SPELL_IN_SKILL_LINE", "PLAYER_REGEN_ENABLED",
	"PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD", "TRAIT_CONFIG_UPDATED", "PLAYER_TALENT_UPDATE" }) do
	pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(cuFrame, event)
	CU.CountEvent(event, cuFrame)
	if event == "PLAYER_REGEN_ENABLED" then
		if unsure then Rules.ForgetSpells() end -- hidden during the fight: read again when something needs it
		if not waiting then return end
	else
		Rules.ForgetSpells() -- costs nothing: the spellbook is read again when something needs it
		if event ~= "SPELLS_CHANGED" and event ~= "SKILL_LINES_CHANGED" and event ~= "LEARNED_SPELL_IN_SKILL_LINE" then return end
		if waiting and InCombatLockdown and InCombatLockdown() then return end -- already waiting for the fight to end
	end
	if pending then return end
	pending = true
	-- these events come in bursts and often change nothing: one look a moment later, never in combat (lag rules)
	CU.After(0.5, function()
		pending = false
		-- not before the addon's own login step (3 s): the bags aren't loaded (every item in them would then be
		-- announced as new) and the saves aren't merged to today's realm key yet
		if not CU.db or not CU.loginDone then return end
		if InCombatLockdown and InCombatLockdown() then waiting = true; return end
		waiting = false
		local now = Signature()
		if now == last then return end
		last = now
		if CU.Refresh then CU:SafeCall(CU.Refresh, CU, "spells") end
	end)
end)
