-- AtlasLoot Forever Tweaks. Everything here works on AtlasLoot's tables and buttons from the outside, so AtlasLoot's own
-- updates are never overwritten. Written for WoW: Forever only (AtlasLoot Classic Forever build).
local ADDON, ns = ...
ns = ns or {}
local AtlasLoot = _G.AtlasLoot
if not AtlasLoot then return end

local MODULE = "AtlasLootClassic_Crafting"
local FADE_ALPHA = 0.35
local INFO_VERSION = 4
local SORTS = { "skill", "equip", "ilvl", "orig" }
local SORT_TEXT = {
  skill = "Sort: required skill", equip = "Sort: equip level", ilvl = "Sort: item level", orig = "Sort: original layout",
}
local COOK_SORT_TEXT = { skill = "Sort: required skill", equip = "Sort: level to eat", ilvl = "Sort: buff strength",
  orig = "Sort: buff, then health" }
local DEFAULTS = {
  wheel = true,        -- mouse wheel over the window changes pages / categories
  merge = true,        -- copy the Forever recipes into the normal categories
  sort = "skill",      -- skill | equip | ilvl | orig
  desc = true,         -- highest first (that is how AtlasLoot lists them)
  hideBoP = false,      -- act on bind-on-pickup crafts when you lack the profession
  bopMode = "fade",    -- fade | remove
  reqProf = "fade",    -- items that need a profession you do not know: off | fade | remove
  tags = true,         -- [ilvl30 L25] in front of names
}

local db
local P                                    -- AtlasLoot.Data.Profession
local state = {}                           -- state[profKey] = snapshot of the live lists
local dirty, rebuildQueued = false, false
local wanted, requested = {}, {}           -- crafted items in our lists / items already asked of the server

-- ---------------------------------------------------------------- professions handled
local PROFS = {
  Tailoring = { skillLine = 197, spells = { 3908, 3909, 3910, 12180, 26790, 51309 }, proxy = 2387, profID = 8 },
  Leatherworking = { skillLine = 165, spells = { 2108, 3104, 3811, 10662, 32549, 51302 }, proxy = 2149, profID = 3, kits = true,
    famOrder = { Misc = { "leather", "hide", "station", "salt", "ball", "ogre", "other" },
      Kits = { "standard", "forceful", "mystic", "special" },
       Bag = { "ammo", "quiver", "regular", "reagent", "herb", "ench", "soul", "eng", "gem", "mine", "leath", "inscr", "tackle", "cook", "special" } } },
}
PROFS.Blacksmithing = { skillLine = 164, spells = { 2018, 3100, 3538, 9785, 29844, 51300 }, proxy = 2660, profID = 2,
  fist = true, armorFallback = 4,
  famOrder = { Axe = { "1h", "2h" }, Mace = { "1h", "2h" }, Sword = { "1h", "2h" },
    Enh = { "attach", "sharpen", "spike", "weight" },
    Misc = { "rod", "key", "part", "grind", "station", "tool", "other" } } }
PROFS.FirstAid = { skillLine = 129, spells = { 3273, 3274, 7924, 10846, 1240927, 1240928, 1240929, 1240930 }, proxy = 3275, profID = 1, firstAid = true }
PROFS.Fishing = { skillLine = 356, spells = { 7620, 7731, 7732, 18248, 33095, 51294 }, profID = 11, fishing = true }
PROFS.Herbalism = { skillLine = 182, spells = { 2366, 2368, 3570, 11993, 28695, 50300 }, profID = 5, herb = true }
PROFS.Mining = { skillLine = 186, spells = { 2575, 2576, 3564, 10248, 29354, 50310 }, profID = 7, mine = true }
PROFS.Enchanting = { skillLine = 333, spells = { 7411, 7412, 7413, 13920, 28029, 51313, 1240946, 1240957, 1240968, 1240981 }, proxy = 7421, profID = 10,
  ench = true, at = { Oil = { wizard = 0, mana = 15 } },
  famOrder = { Oil = { "wizard", "mana" }, Misc = { "rod", "heart", "material", "other", "station" } } }
PROFS.Alchemy = { skillLine = 171, spells = { 2259, 3101, 3464, 11611, 28596, 51304, 1240943, 1240954, 1240965, 1240977 }, proxy = 2329, profID = 4,
  alch = true, regroup = true,
  -- at[category][family] = first position (0 = top of the left column, 15 = top of the right column, 30 = page two)
  at = {
    Flask = { natural = 0, main = 5, petri = 15 },
    Heal = { heal = 0, rejuv = 7, sleep = 11, mana = 15 },
    Combat = { frenzy = 0, blast = 7, mender = 15, rage = 22, slay = 30, other = 45 },
    Prot = { greater = 0, resist = 6, normal = 15 },
    Stat = { strength = 0, arcane = 5, intellect = 10, agility = 15, cleric = 20, power = 25,
      fortitude = 30, troll = 35, mageblood = 40, defense = 45, spirit = 50, firewater = 55 },
    Special = { single = 0, fun = 6, dual = 15 },
    Oil = { main = 0, other = 15 },
    Misc = { station = 15 },
  },
  -- a fixed order inside a family (strongest first) where skill alone does not give it
  order = {
    ["Heal.rejuv"] = { 22732, 11458, 2332 },
    ["Combat.slay"] = { 1251752, 1251753, 11477 },
    ["Combat.other"] = { 1251751, 1251749, 1251748, 11451 },
    ["Special.single"] = { 1250800, 17571, 1250786, 1250787, 1250797 },
    ["Oil.main"] = { 17551, 7837, 7836 },
  },
  famOrder = { Transmute = { "stone", "element" }, Heal = { "heal", "rejuv", "sleep", "mana" },
    Util = { "action", "invis", "move", "stone", "cleanse", "other" },
    MiscElix = { "detect", "breath", "vision" },
    Misc = { "stone", "other", "dye", "material", "station" } } }
PROFS.Engineering = { skillLine = 202, spells = { 4036, 4037, 4038, 12656, 30350, 51306, 1240947, 1240958, 1240969, 1240982 }, proxy = 3918, profID = 9,
  eng = true, regroup = true,
  at = {
    Bullet = { trade = 16 },
    SAFT = { dynamite = 0, gear = 7, bomb = 15, mortar = 22, sheep = 24, mana = 26, transport = 12, parts = 30 },
    Explosives = { dynamite = 0, arcane = 6, holy = 9, misc = 12, bomb = 15, satchel = 30 },
    Fireworks = { launcher = 0, small = 2, cluster = 9, clusterlauncher = 15, large = 17, lcluster = 24, work = 30, snake = 34 },
    Misc = { charge = 0, bots = 4, dummy = 7, tinker = 15, deflector = 19, station = 22, gadget = 30 },
  },
  order = {
    ["Fireworks.small"] = { 26418, 26417, 26416, 1319154, 1319155, 1319156 },
    ["Fireworks.cluster"] = { 26425, 26424, 26423, 1319160, 1319161, 1319162 },
    ["Fireworks.large"] = { 26422, 26421, 26420, 1319157, 1319158, 1319159 },
    ["Fireworks.lcluster"] = { 26428, 26427, 26426, 1319163, 1319164, 1319165 },
    ["Fireworks.work"] = { 23066, 23068, 23067 },
    ["Gun.all"] = { 1306547, 22795, 19833 },
    ["Explosives.holy"] = { 1317270, 1317269 },
    ["Explosives.arcane"] = { 19831, 8243 },
    ["SAFT.dynamite"] = { 1266927, 23069, 1266916, 1266911, 8339, 1266905 },
  },
  famOrder = { Armor = { "offhand", "neck", "belt", "boots", "cloak" }, Bullet = { "bullet", "arrow", "trade" },
    Explosives = { "dynamite", "arcane", "holy", "misc", "bomb", "satchel" }, Parts = { "all", "powder" },
    SAFT = { "dynamite", "gear", "bomb", "mortar", "sheep", "mana", "transport", "parts" },
    Misc = { "charge", "bots", "dummy", "tinker", "deflector", "gadget", "tool", "recipe", "station" } } }
PROFS.Cooking = { skillLine = 185, spells = { 2550, 3102, 3413, 18260, 33359, 51296 }, proxy = 2538, profID = 6, cook = true }
local PROXY_BY_PROFID = {}

for k, v in pairs(PROFS) do v.key = k; PROXY_BY_PROFID[v.profID] = v.proxy end

-- ---------------------------------------------------------------- item info (cached across sessions)
local GetItemInfoFn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

local SLOT_PATTERN = "^(%d+)%s+[Ss]lot"
if _G.CONTAINER_SLOTS then
  local p = _G.CONTAINER_SLOTS:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%d", "(%%d+)"):gsub("%%s", ".+")
  if p:find("%(%%d%+%)") then SLOT_PATTERN = "^" .. p end
end

local function ParseSlots(itemID)
  local api = C_TooltipInfo and C_TooltipInfo.GetItemByID
  local data = api and api(itemID)
  if not data or not data.lines then return end
  for _, line in ipairs(data.lines) do
    if TooltipUtil and TooltipUtil.SurfaceArgs then TooltipUtil.SurfaceArgs(line) end
    local text = line.leftText
    local n = text and text:match(SLOT_PATTERN)
    if n then return tonumber(n) end
  end
end

local function ItemInfo(itemID)
  if not itemID then return end
  local c = db.info[itemID]
  if c then
    if (c.cls == 1 or c.cls == 11) and not c.slots then
      local s = ParseSlots(itemID)
      if s then c.slots = s; dirty = true end
    end
    return c
  end
  local name, _, _, ilvl, minLvl, _, _, _, _, _, _, classID, subID, bindType = GetItemInfoFn(itemID)
  if name then
    c = { bind = bindType or 0, ilvl = ilvl or 0, min = minLvl or 0, cls = classID, sub = subID }
    if classID == 1 or classID == 11 then c.slots = ParseSlots(itemID) end
    db.info[itemID] = c
    dirty = true
    return c
  end
  if not requested[itemID] and C_Item and C_Item.RequestLoadItemDataByID then
    requested[itemID] = true
    C_Item.RequestLoadItemDataByID(itemID)
  end
end

-- ---------------------------------------------------------------- cooking: what the food does, from its own tooltip
local cookItems = {}                       -- crafted items of the Cooking recipes
local function CookTooltip(itemID)
  local api = C_TooltipInfo and C_TooltipInfo.GetItemByID
  local data = api and api(itemID)
  if data and data.lines then
    local t = {}
    for _, line in ipairs(data.lines) do
      if TooltipUtil and TooltipUtil.SurfaceArgs then TooltipUtil.SurfaceArgs(line) end
      if line.leftText then t[#t + 1] = line.leftText end
    end
    local text = table.concat(t, " | ")
    if text:find("Use:", 1, true) then return text, true end
  end
  return ns.COOKTIP and ns.COOKTIP[itemID], false     -- the saved copy of the tooltip, until the client has the real one
end

-- { category, magnitude (buff strength), amount (health/mana), stat, statName, pct, level }; nil until a tooltip is known
local CAMP_ITEM = { [279981] = true, [279961] = true, [279974] = true, [279982] = true, [279957] = true }   -- campfire kits, Iron Oven, Cookie's Feast
local EPIC_ITEM = { [286152] = true, [7676] = true }       -- Plated Armorfish, Thistle Tea: strong combat effects, shown like Dragonbreath Chili
local CAMP_DATA = { category = "Camping", magnitude = 0, amount = 0, level = 1 }
local function CookOf(itemID)
  if not itemID or not ns.Classify then return end
  if CAMP_ITEM[itemID] then return CAMP_DATA end
  local r = ns.CookRead(itemID)
  if r and EPIC_ITEM[itemID] then r.epic = true end
  return r
end

function ns.CookRead(itemID)
  local c = db.info[itemID]
  if c and c.cook then return c.cook end
  local text, live = CookTooltip(itemID)
  if not text then return end
  local r = ns.Classify(nil, text)
  r.level = tonumber(text:match("Requires Level (%d+)")) or 1
  r.summary = nil
  if live then
    r.tip = text                                     -- kept in the saved data so a wrong reading can be checked later
    c = c or ItemInfo(itemID)
    if c then c.cook = r; dirty = true end
  end
  return r
end

-- ---------------------------------------------------------------- spells (AtlasLoot's own data plus ones we add)
local STATIC = ns.STATIC or {}
ns.STATIC = STATIC
STATIC.Tailoring = STATIC.Tailoring or {}
for _, x in ipairs({
    { spell = 1229504, faction = "Horde",    item = 279972, skill = { 20, 20, 20 }, reagents = { 2996, 2320 }, counts = { 1, 1 }, made = 2, station = true },
    { spell = 1263425, faction = "Alliance", item = 279973, skill = { 20, 20, 20 }, reagents = { 2996, 2320 }, counts = { 1, 1 }, made = 2, station = true },
    { spell = 22813, item = 18258, skill = { 285, 285, 295 }, reagents = { 14048, 8170, 18240, 14341 }, counts = { 2, 4, 1, 1 } },   -- Gordok Ogre Suit (AtlasLoot has the recipe but does not list it)
}) do table.insert(STATIC.Tailoring, x) end

local staticBySpell = {}
for key, list in pairs(STATIC) do
  for _, x in ipairs(list) do
    x.prof = key
    staticBySpell[x.spell] = x
  end
end

local origIs, origRow                      -- AtlasLoot's own functions, saved before we wrap them
-- Skill-up ranges from Wowhead (the SkillData files) replace the ones AtlasLoot has, which are missing or wrong for most Forever
-- recipes. This changes AtlasLoot's rows in memory only; nothing on disk is touched.
local SKILL = ns.SKILL or {}
-- AtlasLoot files these Leatherworking recipes under Blacksmithing, so they say "L-Click: Blacksmithing"; 3 = Leatherworking
local PROF_FIX = { [16728] = 3, [16746] = 3, [16650] = 3, [23629] = 3, [16661] = 3, [23628] = 3 }
local function FixSkillRanges()
  for spell, v in pairs(SKILL) do
    local row = origRow and origRow(spell)
    if row then row[3], row[4], row[5] = v[1], v[2], v[3] end
  end
  -- crafting materials and number made, where AtlasLoot's differ from Wowhead's
  for spell, v in pairs(ns.REAGENTS or {}) do
    local row = origRow and origRow(spell)
    if row then row[6], row[7] = { unpack(v[1]) }, { unpack(v[2]) } end
  end
  for spell, n in pairs(ns.MADE or {}) do
    local row = origRow and origRow(spell)
    if row then row[8] = n end
  end
  for spell, item in pairs(ns.ITEMFIX or {}) do       -- a few Forever recipes make a different item than AtlasLoot lists
    local row = origRow and origRow(spell)
    if row then row[1] = item end
  end
  for spell, prof in pairs(PROF_FIX) do
    local row = origRow and origRow(spell)
    if row then row[2] = prof end
  end
end
-- a few recipes have a green that is not the midpoint; show it as given
local function WrapGreen()
  local orig = P.GetColorSkillRank
  if not orig or not P.GetColorSkillRankNoSpell then return end
  P.GetColorSkillRank = function(spellID)
    local x = staticBySpell[spellID]
    if x and x.noskill then return "" end          -- Bless Grenade: priests and paladins make it, there is no skill
    local v = SKILL[spellID]
    if v and v[5] then
      local text = P.GetColorSkillRankNoSpell(v[1], v[2], v[3])   -- same colors and layout as AtlasLoot's
      return (text:gsub("(|cff40bf40)%d+(|r)", function(a, b) return a .. v[5] .. b end))
    end
    return orig(spellID)
  end
end

local extraRows = {}

local function SpellRow(spellID)
  return P and P.GetProfessionData and P.GetProfessionData(spellID)
end

local function SpellName(spellID)
  return (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)) or ""
end

-- ---------------------------------------------------------------- where a Forever recipe belongs
local curCfg                                -- the profession being worked out (set by Compute)

local EQUIP_TO_SLOT = {
  INVTYPE_CLOAK = "Cloak", INVTYPE_HEAD = "Head", INVTYPE_SHOULDER = "Shoulder", INVTYPE_CHEST = "Chest",
  INVTYPE_ROBE = "Chest", INVTYPE_FEET = "Feet", INVTYPE_HAND = "Hand", INVTYPE_LEGS = "Legs",
  INVTYPE_BODY = "Body", INVTYPE_WAIST = "Waist", INVTYPE_WRIST = "Wrist", INVTYPE_BAG = "Bag", INVTYPE_SHIELD = "Shield",
}
local WEAPON_SLOT = { [0] = "Axe", [1] = "Axe", [4] = "Mace", [5] = "Mace", [6] = "Polearm", [7] = "Sword", [8] = "Sword",
  [13] = "Fist", [15] = "Dagger" }
-- Blacksmithing: these are decided by name before the item's own type is looked at
local ENH_WORDS = { "sharpening stone", "weightstone", "shield spike", "weapon chain", "counterweight", "spurs" }
local MISC_WORDS = { "blacksmith hammer", "master forge", "sharpening wheel", "anvil" }
local NAME_WORDS = {   -- only used when the client has no data for the item yet
  { "Fist", "cestus", "bagh nakh" }, { "Polearm", "glaive", "poleaxe", "polearm" }, { "Shield", "shield", "buckler" },
  { "Dagger", "dirk", "dagger", "poniard", "shiv", "knife" }, { "Axe", "axe", "hew" },
  { "Mace", "mace", "hammer", "maul", "stormhammer" }, { "Sword", "sword", "blade", "rapier", "claymore", "serpentblade" },
  { "Cloak", "cloak", "cape" }, { "Head", "cowl", "hood", "crown", "circlet", "mask", "turban", "hat", "helm", "coif" },
  { "Shoulder", "epaulet", "shoulder", "mantle", "spaulder", "pauldron" },
  { "Hand", "glove", "handwrap", "handguard", "gauntlet", "mitt", "grips" },
  { "Feet", "boots", "shoes", "footpad", "tread", "slipper", "sandal", "sabaton", "greaves", "stomper" },
  { "Legs", "legging", "pants", "pantaloon", "legguard", "legplate" },
  { "Waist", "cord", "belt", "sash", "girdle", "waistguard", "support" },
  { "Wrist", "cuffs", "bracer", "wristguard" }, { "Chest", "vest", "robe", "gown", "tunic", "jacket", "chestguard", "breastplate" },
  { "Bag", "bag", "pack", "pouch", "satchel" },
}
-- Enchanting: the enchants go by the slot in their name; the other Forever crafts are listed in ns.ENCH_KIND
local ENCH_WORDS = { { "Wrist", "enchant bracer" }, { "Feet", "enchant boots" }, { "Hand", "enchant gloves" }, { "Cloak", "enchant cloak" },
  { "Chest", "enchant chest" }, { "Shield", "enchant shield" }, { "TwoH", "enchant 2h weapon" }, { "Weapon", "enchant weapon" },
  { "Neck", "enchant necklace" }, { "Off", "enchant off-hand" }, { "Oil", " oil" }, { "Wand", " wand" } }
local function EnchSlot(spellID)
  local kind = ns.ENCH_KIND and ns.ENCH_KIND[spellID]
  if kind then return kind end
  local n = " " .. SpellName(spellID):lower()
  for _, w in ipairs(ENCH_WORDS) do
    if n:find(w[2], 1, true) and (w[2]:sub(1, 1) == " " or n:find(" " .. w[2], 1, true) == 1) then return w[1] end
  end
  return "Misc"
end
local function SlotOf(spellID)
  if curCfg and curCfg.ench then return EnchSlot(spellID) end
  if curCfg and curCfg.alch then local g = ns.ALCH_GROUP and ns.ALCH_GROUP[spellID]; return g and g[1] or "Misc" end
  if curCfg and curCfg.eng then local g = ns.ENG_GROUP and ns.ENG_GROUP[spellID]; return g and g[1] or "Misc" end
  local row = SpellRow(spellID)
  local item = row and row[1]
  local lname = SpellName(spellID):lower()
  for _, w in ipairs(MISC_WORDS) do if lname:find(w, 1, true) then return "Misc" end end
  for _, w in ipairs(ENH_WORDS) do if lname:find(w, 1, true) then return "Enh" end end
  if item and GetInstant then
    local _, _, _, equipLoc, _, classID, subID = GetInstant(item)
    if classID == 2 and WEAPON_SLOT[subID] then return WEAPON_SLOT[subID] end
    if equipLoc and EQUIP_TO_SLOT[equipLoc] then return EQUIP_TO_SLOT[equipLoc] end
    if classID == 1 or classID == 11 then return "Bag" end
    if classID ~= nil then return "Misc" end
  end
  local name = SpellName(spellID):lower()
  for _, group in ipairs(NAME_WORDS) do
    for i = 2, #group do if name:find(group[i], 1, true) then return group[1] end end
  end
  return "Misc"
end

-- Families inside a category. Families are shown as separate blocks with an empty slot between them.
local BAG_SUB = { [1] = "soul", [2] = "herb", [3] = "ench", [4] = "eng", [5] = "gem", [6] = "mine", [7] = "leath",
  [8] = "inscr", [9] = "tackle", [10] = "cook", [11] = "reagent" }
local BAG_NAME = {   -- only used when the client has no data for the item yet
  { "reagent", "reagent" }, { "soul", "soul" }, { "herb", "herb" }, { "cenarius", "herb" }, { "enchant", "ench" },
  { "engineer", "eng" }, { "gem", "gem" }, { "mining", "mine" }, { "skinning", "leath" }, { "leatherwork", "leath" },
  { "inscri", "inscr" }, { "tackle", "tackle" }, { "cooking", "cook" },
}
local FAMILY_ORDER = {
  Bag = { "regular", "reagent", "herb", "ench", "soul", "eng", "gem", "mine", "leath", "inscr", "tackle", "cook", "special" },
  Misc = { "material", "station", "other" },
}
local SECONDARY = { reagent = true, herb = true, ench = true, soul = true, eng = true, gem = true, mine = true,
  leath = true, inscr = true, tackle = true, cook = true, special = true }   -- specialty bags go to page 2 when everything cannot fit on one

local function FamilyOf(catKey, spellID)
  if curCfg and curCfg.alch then local g = ns.ALCH_GROUP and ns.ALCH_GROUP[spellID]; return g and g[2] or "other" end
  if curCfg and curCfg.eng then local g = ns.ENG_GROUP and ns.ENG_GROUP[spellID]; return g and g[2] or "gadget" end
  if catKey == "Bag" then
    local row = SpellRow(spellID)
    local item = row and row[1]
    if item and GetInstant then
      local _, _, _, _, _, classID, sub = GetInstant(item)
      if classID == 11 then return (sub == 3) and "ammo" or "quiver" end
      if classID == 1 and sub and sub > 0 then return BAG_SUB[sub] or "special" end
      if classID == 1 then return "regular" end
    end
    local n = SpellName(spellID):lower()
    if n:find("quiver", 1, true) then return "quiver" end
    if n:find("ammo pouch", 1, true) then return "ammo" end
    for _, e in ipairs(BAG_NAME) do
      if n:find(e[1], 1, true) then return e[2] end
    end
    return "regular"
  elseif catKey == "Axe" or catKey == "Mace" or catKey == "Sword" then
    local row = SpellRow(spellID)
    local item = row and row[1]
    if item and GetInstant then
      local _, _, _, equipLoc = GetInstant(item)
      if equipLoc == "INVTYPE_2HWEAPON" then return "2h" end
      if equipLoc and equipLoc ~= "" then return "1h" end
    end
    local n = SpellName(spellID):lower()
    for _, w in ipairs({ "battle axe", "battleaxe", "reaper", "greatsword", "claymore", "broadsword", "champion", "maul", "warhammer",
      "greatmace", "battlehammer", "hammer of the titans", "pulverizer", "golden iron destroyer", "crescent", "massive", "huge", "sulfuron" }) do
      if n:find(w, 1, true) then return "2h" end
    end
    return "1h"
  elseif catKey == "Oil" and curCfg and curCfg.ench then
    return SpellName(spellID):lower():find("wizard", 1, true) and "wizard" or "mana"
  elseif catKey == "Enh" then
    local n = SpellName(spellID):lower()
    if n:find("sharpening stone", 1, true) then return "sharpen" end
    if n:find("weightstone", 1, true) then return "weight" end
    if n:find("spike", 1, true) then return "spike" end
    return "attach"
  elseif catKey == "Kits" then
    local n = SpellName(spellID):lower()
    if n:find("forceful", 1, true) then return "forceful" end
    if n:find("mystic", 1, true) then return "mystic" end
    if n:find("wild leather", 1, true) or n:find("core armor", 1, true) then return "special" end
    return "standard"
  elseif catKey == "Misc" then
    local sx = staticBySpell[spellID]
    if sx and sx.station then return "station" end   -- the faction banner goes with the loom and spinning wheel
    local n = SpellName(spellID):lower()
    for _, w in ipairs({ "loom", "spinning wheel", "campfire", "sewing machine", "tanning rack", "camp tent", "forge", "sharpening wheel", "anvil" }) do
      if n:find(w, 1, true) then return "station" end
    end
    if curCfg and curCfg.ench then
      if n:find("arcane salvager", 1, true) or n:find("arcane forge", 1, true) then return "station" end
      if n:find(" rod$") then return "rod" end
      if n:find("heart of the mountain", 1, true) then return "heart" end
      if n:find("^enchanted ") or n:find("^dust to motes") then return "material" end
      return "other"
    end
    if curCfg and curCfg.key == "Blacksmithing" then
      if n:find("skeleton key", 1, true) then return "key" end
      if n:find(" rod$") then return "rod" end
      if n:find("grinding stone", 1, true) then return "grind" end
      if n:find("cylinder", 1, true) or n:find("buckle", 1, true) then return "part" end
      if n:find("hammer", 1, true) then return "tool" end
      return "other"
    end
    if curCfg and curCfg.key == "Leatherworking" then
      if n:find("leather ball", 1, true) then return "ball" end
      if spellID == 19566 then return "salt" end          -- Refined Deeprock Salt, needed for Cured Rugged Hide
      if n:find("ogre suit", 1, true) then return "ogre" end
      if n:find("hide$") then return "hide" end
      if n:find("leather$") then return "leather" end
      return "other"
    end
    local row = SpellRow(spellID)
    local item = row and row[1]
    if item and GetInstant then
      local _, _, _, _, _, classID = GetInstant(item)
      if classID == 7 then return "material" end
    end
    return "other"
  end
  return "all"
end

-- ---------------------------------------------------------------- player state
local function KnowsProf(cfg)
  if GetProfessions and GetProfessionInfo then
    for i = 1, 6 do
      local idx = select(i, GetProfessions())
      if idx and select(7, GetProfessionInfo(idx)) == cfg.skillLine then return true end
    end
  end
  for _, id in ipairs(cfg.spells) do
    if (IsPlayerSpell and IsPlayerSpell(id)) or (IsSpellKnown and IsSpellKnown(id)) then return true end
  end
  return false
end

local function BopActive(cfg)
  return db.hideBoP and not KnowsProf(cfg)
end

-- Items that say "Requires Engineering (300)" and so on: the profession named in the item's own tooltip
local PROF_BY_NAME = {}
for key, c in pairs(PROFS) do PROF_BY_NAME[(key == "FirstAid" and "First Aid" or key):lower()] = c end
local function ReqLineProfession(text)
  if type(text) ~= "string" then return end
  text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", ""):gsub("%s+$", "")
  local name = text:match("^Requires (.-)%s*%(%d+%)$") or text:match("^Requires (.-)%s*%(.*%)$") or text:match("^Requires (.+)$")
  if name and PROF_BY_NAME[name:lower()] then return name:lower(), text end
end
local function ReqProfOf(itemID)
  local c = itemID and ItemInfo(itemID)
  if not c then return end
  if c.req == nil then
    local api = C_TooltipInfo and C_TooltipInfo.GetItemByID
    local data = api and api(itemID)
    if not data or not data.lines or #data.lines < 2 then return end     -- not loaded yet: ask again later, do not remember "none"
    local found, prev
    for _, line in ipairs(data.lines) do
      if TooltipUtil and TooltipUtil.SurfaceArgs then TooltipUtil.SurfaceArgs(line) end
      if line.leftText and line.leftText:find("Retrieving", 1, true) then return end
      -- the line right under a set's heading ("Bloodvine Garb (0/3)") is the set bonus needing the profession, not the item
      local inSet = prev and prev:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):find("%(%d+/%d+%)%s*$")
      local n = not inSet and (ReqLineProfession(line.leftText) or ReqLineProfession(line.rightText))
      if n then found = n; break end
      prev = line.leftText
    end
    c.req = found or false
    dirty = true
  end
  return c.req or nil
end
local function ReqMissing(itemID)
  if not db.reqProf or db.reqProf == "off" then return false end
  local name = ReqProfOf(itemID)
  local cfg = name and PROF_BY_NAME[name]
  return cfg and not KnowsProf(cfg) or false
end

local function IsBoP(itemID)
  local c = itemID and ItemInfo(itemID)
  return c and c.bind == 1 or false
end

-- ---------------------------------------------------------------- snapshot of AtlasLoot's lists
-- the client calls some trade goods "Explosives (OBSOLETE)"; the tag is dropped
local function CleanName(name)
  if type(name) ~= "string" then return name end
  return (name:gsub("%s*%([Oo][Bb][Ss][Oo][Ll][Ee][Tt][Ee]%)", ""))
end
local function CategoryNames()
  local AL, ALIL = AtlasLoot.Locales, AtlasLoot.IngameLocales
  if curCfg and curCfg.eng then
    local ALIL = setmetatable({}, { __index = function(_, k) return CleanName(AtlasLoot.IngameLocales[k]) end })
    return { Armor = AL["Armor"], Head = AL["Armor"] .. " - " .. ALIL["Head"], Trinket = AL["Armor"] .. " - " .. ALIL["Trinket"],
      Scope = ALIL["Weapon"] .. " - " .. AL["Enhancements"], Gun = AL["Weapons"] .. " - " .. ALIL["Guns"],
      Bullet = ALIL["Projectile"] .. " - " .. ALIL["Bullet"], Parts = ALIL["Parts"], Fireworks = AL["Fireworks"],
      Explosives = ALIL["Explosives"], SAFT = "SAF-T", Pets = AL["Pets"], Misc = AL["Misc"] }
  end
  if curCfg and curCfg.alch then
    return { Flask = AL["Flasks"], Transmute = AL["Transmutes"], Heal = AL["Healing/Mana Potions"], Combat = "Combat Potions",
      Prot = AL["Protection Potions"], Util = AL["Util Potions"], Stat = AL["Stat Elixirs"], Special = AL["Special Elixirs"],
      MiscElix = AL["Misc Elixirs"], Oil = "Oils", Misc = AL["Misc"] }
  end
  if curCfg and curCfg.ench then
    local enh = " - " .. AL["Enhancements"]
    return {
      Wrist = ALIL["Wrist"] .. enh, Feet = ALIL["Feet"] .. enh, Hand = ALIL["Hand"] .. enh, Cloak = ALIL["Cloak"] .. enh,
      Chest = ALIL["Chest"] .. enh, Shield = ALIL["Shield"] .. enh, Weapon = ALIL["Weapon"] .. enh, TwoH = ALIL["2H Weapon"] .. enh,
      Neck = "Neck" .. enh, Off = "Off-Hand" .. enh, Oil = AL["Oil"], Wand = ALIL["Wands"], Staff = "Staves & Orbs", Relic = "Relics", Misc = AL["Misc"],
    }
  end
  local armor = AL["Armor"] .. " - "
  return {
    Cloak = armor .. ALIL["Cloak"], Head = armor .. ALIL["Head"], Shoulder = armor .. ALIL["Shoulder"],
    Chest = armor .. ALIL["Chest"], Feet = armor .. ALIL["Feet"], Hand = armor .. ALIL["Hand"],
    Legs = armor .. ALIL["Legs"], Body = armor .. ALIL["Body"], Waist = armor .. ALIL["Waist"],
    Wrist = armor .. ALIL["Wrist"], Bag = ALIL["Bag"], Misc = AL["Misc"], Kits = "Armor Kits",
    Dagger = AL["Weapons"] .. " - " .. ALIL["Daggers"], Axe = AL["Weapons"] .. " - " .. AL["Axes"],
    Mace = AL["Weapons"] .. " - " .. AL["Maces"], Sword = AL["Weapons"] .. " - " .. AL["Swords"],
    Polearm = AL["Weapons"] .. " - " .. ALIL["Polearms"], Fist = AL["Weapons"] .. " - " .. (ALIL["Fist Weapons"] or "Fist Weapons"),
    Shield = ALIL["Shields"], Enh = AL["Enhancements"],
  }
end

-- Season of Discovery recipes AtlasLoot lists but WoW: Forever does not have
local EXCLUDE = { [435827] = true,   -- Hyperconductive Arcano-Filament
  -- Season of Discovery cooking recipes (they use Holy Salts or Exquisite Spices)
  [1225758] = true, [1225759] = true, [1225760] = true, [1225762] = true, [1225763] = true,
  -- Blacksmithing recipes whose items the Forever client does not have yet (Ironvine Breastplate, Gloves, Belt)
  [28461] = true, [28462] = true, [28463] = true,
  -- AtlasLoot lists these Leatherworking recipes under Blacksmithing
  [16728] = true, [16746] = true, [16650] = true, [23629] = true, [16661] = true, [23628] = true }

for spell in pairs(ns.ENCH_EXCLUDE or {}) do EXCLUDE[spell] = true end
for spell in pairs(ns.ALCH_EXCLUDE or {}) do EXCLUDE[spell] = true end
for spell in pairs(ns.ENG_EXCLUDE or {}) do EXCLUDE[spell] = true end    -- Enchanting: Season of Discovery recipes in the Wowhead list

-- armor type (leather 2, mail 3, plate 4) of an item, from the client's own item data
local function ArmorSubOf(spellID)
  local row = SpellRow(spellID)
  local item = row and row[1]
  if item and GetInstant then
    local _, _, _, _, _, classID, sub = GetInstant(item)
    if classID == 4 and sub and sub >= 2 and sub <= 4 then return sub end
  end
end

-- Leatherworking: armor kits get a category of their own, added to AtlasLoot's list in memory (just before Misc)
local function IsKit(spellID)
  return SpellName(spellID):lower():find("armor kit", 1, true) ~= nil
end

-- A category AtlasLoot does not have, added to its list in memory next to an existing one (before it, or after it)
local function AddCategory(key, name, refName, after)
  local mod = AtlasLoot.ItemDB:Get(MODULE)
  local content = mod and mod[key]
  if not content or not content.items then return end
  content.__aftAdded = content.__aftAdded or {}
  if content.__aftAdded[name] then return end
  for i, boss in ipairs(content.items) do
    if boss.name == refName then
      local diff
      for k, v in pairs(boss) do if type(k) == "number" and type(v) == "table" and (not diff or k < diff) then diff = k end end
      table.insert(content.items, after and i + 1 or i, { name = name, [diff or 1] = {}, __aft = true })
      content.__aftAdded[name] = true
      return true
    end
  end
end

local function AddCategories(key, cfg)
  local AL, ALIL = AtlasLoot.Locales, AtlasLoot.IngameLocales
  local added
  if cfg.kits then added = AddCategory(key, "Armor Kits", AL["Misc"]) or added end
  if cfg.alch then
    added = AddCategory(key, "Combat Potions", AL["Healing/Mana Potions"], true) or added
    added = AddCategory(key, "Oils", AL["Misc"]) or added
  end
  if cfg.eng then
    local mod = AtlasLoot.ItemDB:Get(MODULE)
    local content = mod and mod[key]
    for _, boss in ipairs(content and content.items or {}) do
      local clean = CleanName(boss.name)
      if clean ~= boss.name then boss.name = clean; added = true end
    end
    added = AddCategory(key, "SAF-T", CleanName(ALIL["Explosives"]), true) or added
  end
  if cfg.ench then
    local enh = " - " .. AL["Enhancements"]
    added = AddCategory(key, "Neck" .. enh, ALIL["Wrist"] .. enh, true) or added
    added = AddCategory(key, "Off-Hand" .. enh, ALIL["Shield"] .. enh, true) or added
    added = AddCategory(key, "Staves & Orbs", AL["Misc"]) or added
    added = AddCategory(key, "Relics", AL["Misc"]) or added
  end
  if cfg.fist then
    added = AddCategory(key, AL["Weapons"] .. " - " .. (ALIL["Fist Weapons"] or "Fist Weapons"), AL["Weapons"] .. " - " .. ALIL["Polearms"], true) or added
  end
  return added
end

-- Cooking: the old categories (Stamina, Spirit, Stamina + Spirit, Mana Per 5 Sec. ...) describe vanilla buffs. They are
-- replaced in memory by the food groups of this game (Everyday Meals, Stamina Food ...), filled from each food's tooltip.
local function CookInit(key, st)
  local mod = AtlasLoot.ItemDB:Get(MODULE)
  local content = mod and mod[key]
  if not content or not content.items or content.__aftCook or not ns.CATEGORIES then return end
  local all, seen = {}, {}
  for _, c in ipairs(st.cats) do
    for _, s in ipairs(c.spells) do if not seen[s] then seen[s] = true; all[#all + 1] = s end end
  end
  for _, x in ipairs(STATIC[key] or {}) do
    if not seen[x.spell] and not EXCLUDE[x.spell] then seen[x.spell] = true; all[#all + 1] = x.spell end
  end
  st.all = all
  local diff
  for _, boss in ipairs(content.items) do
    for k, v in pairs(boss) do if type(k) == "number" and type(v) == "table" and (not diff or k < diff) then diff = k end end
  end
  diff = diff or 1
  st.cookCats = {}
  for i = #content.items, 1, -1 do content.items[i] = nil end
  for i, name in ipairs(ns.CATEGORIES) do
    local live = {}
    content.items[i] = { name = name, [diff] = live, __aft = true }
    st.cookCats[i] = { name = name, live = live }
  end
  content.__aftCook = true
  return true
end

-- First Aid: bandages on the left, healing potions and camp features on the right. The poison, bleed and disease cures are
-- a second category, "Remedies": poison and bleed cures on the left, the poultices (disease) top right.
local faItems = {}                          -- crafted item -> group, for the tags
local FA_GROUP = {}
for g, list in pairs({
  bandage = { 3275, 3276, 3277, 3278, 7928, 7929, 10840, 10841, 18629, 18630 },
  potion = { 1244431, 1244432, 1244433, 1244434, 1244435, 1244436 },
  camp = { 1230117, 1262996, 1263001 },
  poison = { 7934, 7935, 23787, 1259341 },
  bleed = { 1259347, 1259348, 1259349 },
  disease = { 1259342, 1259343, 1259344, 1259345 },
}) do for _, s in ipairs(list) do FA_GROUP[s] = g end end
local function FirstAidGroup(spell)
  if FA_GROUP[spell] then return FA_GROUP[spell] end
  local n = SpellName(spell):lower()
  if n:find("bandage", 1, true) then return "bandage" end
  if n:find("potion", 1, true) then return "potion" end
  if n:find("venom", 1, true) then return "poison" end
  if n:find("tourniquet", 1, true) then return "bleed" end
  if n:find("poultice", 1, true) then return "disease" end
  return "camp"
end

local function FirstAidInit(key, st)
  local mod = AtlasLoot.ItemDB:Get(MODULE)
  local content = mod and mod[key]
  if not content or not content.items or content.__aftFA then return end
  local all, seen = {}, {}
  for _, c in ipairs(st.cats) do
    for _, s in ipairs(c.spells) do if not seen[s] and not EXCLUDE[s] then seen[s] = true; all[#all + 1] = s end end
  end
  for _, x in ipairs(STATIC[key] or {}) do
    if not seen[x.spell] then seen[x.spell] = true; all[#all + 1] = x.spell end
  end
  st.all = all
  local first = content.items[1]
  local diff
  for k, v in pairs(first or {}) do if type(k) == "number" and type(v) == "table" and (not diff or k < diff) then diff = k end end
  diff = diff or 1
  local live = {}
  local name = first and first.name or "First Aid"
  for i = #content.items, 1, -1 do content.items[i] = nil end
  content.items[1] = { name = name, [diff] = live, __aft = true }
  local remedies = {}
  content.items[2] = { name = "Remedies", [diff] = remedies, __aft = true }
  st.faLive, st.faRemedies = live, remedies
  content.__aftFA = true
  return true
end

local function Snapshot(key)
  local mod = AtlasLoot.ItemDB:Get(MODULE)
  local content = mod and mod[key]
  if not content or not content.items then return end
  local st = { key = key, cats = {} }
  for bossIndex, boss in ipairs(content.items) do
    -- a category can have one list per difficulty tab (Leatherworking: Leather / Mail)
    local diffs = {}
    for k, v in pairs(boss) do
      if type(k) == "number" and type(v) == "table" and (type(v[1]) == "table" or (boss.__aft and v[1] == nil)) then diffs[#diffs + 1] = k end
    end
    table.sort(diffs)
    for _, diff in ipairs(diffs) do
      local live = boss[diff]
      local entries = {}
      for _, e in ipairs(live) do   -- (header rows such as "One-Handed Axes" have an icon name here, not a spell)
        if type(e[2]) == "number" and not EXCLUDE[e[2]] then entries[#entries + 1] = { e[1], e[2] } end
      end
      table.sort(entries, function(a, b) return a[1] < b[1] end)
      -- the original layout: runs of consecutive slots are blocks, an empty slot between them separates blocks
      local blocks, prev = {}, nil
      for _, e in ipairs(entries) do
        if not prev or e[1] ~= prev + 1 then blocks[#blocks + 1] = { start = e[1] } end
        local b = blocks[#blocks]
        b[#b + 1] = e[2]
        prev = e[1]
      end
      local spells = {}
      for _, e in ipairs(entries) do spells[#spells + 1] = e[2] end
      local name = boss.name
      st.cats[#st.cats + 1] = { index = bossIndex, diff = diff, name = name, live = live, spells = spells, blocks = blocks,
        forever = type(name) == "string" and name:find("^Forever") ~= nil }
    end
  end
  -- which armor type each tab holds, so added recipes land on the right tab
  local byIndex = {}
  for _, c in ipairs(st.cats) do byIndex[c.index] = (byIndex[c.index] or 0) + 1 end
  for _, c in ipairs(st.cats) do
    if byIndex[c.index] > 1 then
      local n = {}
      for _, s in ipairs(c.spells) do local a = ArmorSubOf(s); if a then n[a] = (n[a] or 0) + 1 end end
      local best, bc = nil, 0
      for a, cnt in pairs(n) do if cnt > bc then best, bc = a, cnt end end
      c.armor = best
    end
  end
  return st
end

-- ---------------------------------------------------------------- computing what to show
local function Skill(spellID)
  local row = SpellRow(spellID)
  return row and row[3] or 0
end

local function SortKey(spellID, mode, catKey)
  if catKey == "Bag" then
    local row = SpellRow(spellID)
    local info = row and ItemInfo(row[1])
    return info and info.slots or 0
  end
  if mode == "skill" then return Skill(spellID) end
  local row = SpellRow(spellID)
  local info = row and ItemInfo(row[1])
  if mode == "equip" then return info and info.min or 0 end
  if mode == "ilvl" then return info and info.ilvl or 0 end
  return 0
end

local function SortList(list, mode, desc, catKey)
  local idx = {}
  for i, s in ipairs(list) do idx[s] = i end
  table.sort(list, function(a, b)
    local ka, kb = SortKey(a, mode, catKey), SortKey(b, mode, catKey)
    if ka ~= kb then if desc then return ka > kb else return ka < kb end end
    local sa, sb = Skill(a), Skill(b)
    if sa ~= sb then if desc then return sa > sb else return sa < sb end end
    if curCfg and (curCfg.alch or curCfg.eng) then      -- Alchemy, Engineering: the harder recipe is the stronger one when the orange is the same
      local ra, rb = SpellRow(a), SpellRow(b)
      local ya, yb = ra and ra[4] or 0, rb and rb[4] or 0
      if ya ~= yb then if desc then return ya > yb else return ya < yb end end
    end
    local ra, rb = ns.ENCH_RANK and ns.ENCH_RANK[a] or 1000, ns.ENCH_RANK and ns.ENCH_RANK[b] or 1000   -- Enchanting: chosen order on ties
    if ra ~= rb then if desc then return ra < rb else return ra > rb end end
    return idx[a] < idx[b]
  end)
end

-- groups = { { fam = "...", list = { spellID... } }, ... }; one empty slot between groups; on overflow the
-- specialty groups start on page two. Slots are 1-30 on page one, 101-130 on page two, and so on.
local RIGHT_TOP = { reagent = true, salt = true, ["2h"] = true, spike = true, grind = true }
local function Layout(groups)
  local blocks, total = {}, 0
  for _, g in ipairs(groups) do
    if #g.list > 0 then blocks[#blocks + 1] = g; total = total + #g.list + (g.header and 1 or 0) + 1 end
  end
  total = total - 1
  local overflow = total > 30
  local out, c, jumped = {}, 0, false
  local placedTier = {}          -- [family][tier] = index where that tier of the family was placed
  for gi, g in ipairs(blocks) do
    -- a group that lines up with another one (weightstones next to sharpening stones): each item goes in the same row of the right column
    local paired
    if g.pairWith and g.tier and placedTier[g.pairWith] then
      local idxs = {}
      for i, spell in ipairs(g.list) do
        local base = placedTier[g.pairWith][g.tier(spell)]
        if not base or base % 30 >= 15 then idxs = nil; break end
        idxs[i] = base + 15
        if idxs[i] < c or (i > 1 and idxs[i] <= idxs[i - 1]) then idxs = nil; break end
      end
      paired = idxs
    end
    if paired then
      placedTier[g.fam] = placedTier[g.fam] or {}
      for i, spell in ipairs(g.list) do
        out[#out + 1] = { math.floor(paired[i] / 30) * 100 + (paired[i] % 30) + 1, spell }
        placedTier[g.fam][g.tier(spell)] = paired[i]
      end
      c = paired[#paired] + 1
    else
    if g.at then
      c = g.at
    elseif RIGHT_TOP[g.fam] and not jumped and c <= 15 and #g.list + (g.header and 1 or 0) <= 15 and gi > 1 then
      c = 15                                      -- right-hand column of page 1 (reagent bags, Refined Deeprock Salt)
    elseif overflow and SECONDARY[g.fam] and not jumped then
      jumped = true
      if c % 30 ~= 0 then c = math.ceil(c / 30) * 30 end
    elseif gi > 1 and c % 15 ~= 0 then
      if g.align then c = math.ceil(c / 15) * 15   -- original layout: this block started at the top of a column
      else c = c + 1 end                          -- empty slot between groups (not needed at the top of a column)
    end
    if g.header then
      out[#out + 1] = { math.floor(c / 30) * 100 + (c % 30) + 1, g.header[1], nil, g.header[2] }
      c = c + 1
    end
    for _, spell in ipairs(g.list) do
      out[#out + 1] = { math.floor(c / 30) * 100 + (c % 30) + 1, spell }
      if g.tier then placedTier[g.fam] = placedTier[g.fam] or {}; placedTier[g.fam][g.tier(spell)] = c end
      c = c + 1
    end
    end
  end
  return out
end

local function TierOf(spell) return (SpellName(spell):lower():match("^(%S+)")) end

local HEADER_ICON = { Axe = { ["1h"] = "INV_sword_04", ["2h"] = "INV_sword_04" }, Mace = { ["1h"] = "INV_sword_04", ["2h"] = "INV_sword_04" },
  Sword = { ["1h"] = "INV_sword_04", ["2h"] = "INV_sword_06" } }
local HEADER_TEXT = { Axe = { ["1h"] = "One-Handed Axes", ["2h"] = "Two-Handed Axes" }, Mace = { ["1h"] = "One-Handed Maces", ["2h"] = "Two-Handed Maces" },
  Sword = { ["1h"] = "One-Handed Swords", ["2h"] = "Two-Handed Swords" } }
local function HeaderFor(catKey, fam)
  local icon = HEADER_ICON[catKey] and HEADER_ICON[catKey][fam]
  if not icon then return end
  local text = HEADER_TEXT[catKey][fam]
  return { icon, (AtlasLoot.IngameLocales and AtlasLoot.IngameLocales[text]) or text }
end

-- Alchemy: a fixed order inside a family where skill alone does not give it
local function Fixed(cfg, catKey, f, list)
  local fixed = cfg.order and cfg.order[tostring(catKey) .. "." .. f]
  if not fixed then return end
  local rank, idx = {}, {}
  for i, s in ipairs(fixed) do rank[s] = i end
  for i, s in ipairs(list) do idx[s] = i end
  table.sort(list, function(x, y)
    local rx, ry = rank[x] or 100 + idx[x], rank[y] or 100 + idx[y]
    if db.desc == false then return rx > ry end
    return rx < ry
  end)
end

local function Compute(cfg, st)
  curCfg = cfg
  local names = CategoryNames()
  local catKeyByName = {}
  for k, v in pairs(names) do catKeyByName[v] = k end
  local byName = {}
  for _, c in ipairs(st.cats) do
    if not c.forever then byName[c.name] = byName[c.name] or {}; table.insert(byName[c.name], c) end
  end
  -- recipes to add: the Forever ones (when merging) and the extra ones listed in this addon
  local extra = {}
  local function place(spell)
    local home = byName[names[SlotOf(spell)] or names.Misc] or byName[names.Misc]
    if cfg.kits and IsKit(spell) and byName[names.Kits] then home = byName[names.Kits] end
    if not home then return end
    local target = home[1]
    if #home > 1 then                                   -- one tab per armor type: pick the matching one
      local want = ArmorSubOf(spell)
      if not want then
        local n = SpellName(spell):lower()
        if cfg.armorFallback then   -- Blacksmithing: plate unless the name says it is mail
          want = (n:find("mail", 1, true) or n:find("chain", 1, true) or n:find("scale", 1, true) or n:find("coif", 1, true)) and 3 or cfg.armorFallback
        else
          want = n:find("mail", 1, true) and 3 or 2
        end
      end
      for _, c in ipairs(home) do if c.armor == want then target = c; break end end
    end
    extra[target] = extra[target] or {}
    extra[target][#extra[target] + 1] = spell
  end
  if db.merge then
    for _, c in ipairs(st.cats) do
      if c.forever then for _, spell in ipairs(c.spells) do place(spell) end end
    end
  end
  -- armor kits that AtlasLoot lists in another category move to the Armor Kits category
  local moved = {}
  if cfg.regroup then       -- Alchemy: every recipe goes where ns.ALCH_GROUP says, whichever category AtlasLoot lists it in
    for _, c in ipairs(st.cats) do
      if not c.forever then
        for _, s in ipairs(c.spells) do
          local home = byName[names[SlotOf(s)] or names.Misc]
          home = home and home[1]
          if home and home ~= c then
            moved[s] = true
            extra[home] = extra[home] or {}
            table.insert(extra[home], s)
          end
        end
      end
    end
  end
  local kitCat = cfg.kits and byName[names.Kits] and byName[names.Kits][1]
  if kitCat then
    for _, c in ipairs(st.cats) do
      if not c.forever and c ~= kitCat then
        for _, s in ipairs(c.spells) do
          if IsKit(s) then
            moved[s] = true
            extra[kitCat] = extra[kitCat] or {}
            table.insert(extra[kitCat], s)
          end
        end
      end
    end
  end
  local faction = UnitFactionGroup and UnitFactionGroup("player")
  for _, x in ipairs(STATIC[st.key] or {}) do
    if not x.faction or x.faction == faction then place(x.spell) end
  end
  local hide = BopActive(cfg) and db.bopMode == "remove"
  local curCat
  local hideReq = db.reqProf == "remove"
  local function keep(s)
    if not hide and not hideReq then return true end
    local row = SpellRow(s)
    if not row then return true end
    if hide and IsBoP(row[1]) and row[1] ~= 284868 then curCat.hidden = curCat.hidden + 1; return false end
    if hideReq and ReqMissing(row[1]) then curCat.hidden = curCat.hidden + 1; return false end
    return true
  end
  local result = {}
  for _, c in ipairs(st.cats) do
    curCat = c
    c.hidden = 0
    local catKey_ = catKeyByName[c.name]
    local groups = {}
    if c.forever then
      local list = {}
      for _, s in ipairs(c.spells) do if keep(s) then list[#list + 1] = s end end
      groups[1] = { fam = "all", list = list }
    else
      local catKey = catKeyByName[c.name]
      local seen = {}
      for _, s in ipairs(c.spells) do seen[s] = true end
      local added = {}
      local own = {}
      for _, s in ipairs(c.spells) do if not moved[s] then own[#own + 1] = s end end
      for _, s in ipairs(extra[c] or {}) do
        if not seen[s] then seen[s] = true; added[#added + 1] = s end
      end
      if db.sort == "orig" then
        -- original blocks stay as they were; new recipes go into the block of their family, placed by required skill
        local gs = {}
        for _, b in ipairs(c.blocks) do
          local copy = {}
          for _, s in ipairs(b) do if not moved[s] then copy[#copy + 1] = s end end
          local at = b.start and (b.start - 1) % 100
          local fam0 = FamilyOf(catKey, b[1])
          gs[#gs + 1] = { fam = fam0, list = copy, align = at and at > 0 and at % 15 == 0, header = HeaderFor(catKey, fam0) }
        end
        if #gs == 0 then gs[1] = { fam = "all", list = {} } end
        for _, s in ipairs(added) do
          local fam = FamilyOf(catKey, s)
          local target
          for _, g in ipairs(gs) do if g.fam == fam then target = g; break end end
          if not target then
            target = { fam = (fam == "all") and gs[1].fam or fam, list = {} }
            target.header = HeaderFor(catKey, target.fam)
            if fam == "all" then target = gs[1] else gs[#gs + 1] = target end
          end
          local pos = #target.list + 1
          for i, o in ipairs(target.list) do
            if Skill(o) < Skill(s) then pos = i; break end
          end
          table.insert(target.list, pos, s)
        end
        for _, g in ipairs(gs) do
          local list = {}
          for _, s in ipairs(g.list) do if keep(s) then list[#list + 1] = s end end
          groups[#groups + 1] = { fam = g.fam, list = list, align = g.align, header = g.header }
        end
      else
        local order = (cfg.famOrder and cfg.famOrder[catKey]) or FAMILY_ORDER[catKey]
        local buckets = {}
        local function add(s) local f = FamilyOf(catKey, s); buckets[f] = buckets[f] or {}; table.insert(buckets[f], s) end
        for _, s in ipairs(own) do if keep(s) then add(s) end end
        for _, s in ipairs(added) do if keep(s) then add(s) end end
        for _, f in ipairs(order or { "all" }) do
          if buckets[f] then
            SortList(buckets[f], db.sort, db.desc, catKey)
            Fixed(cfg, catKey, f, buckets[f])
            groups[#groups + 1] = { fam = f, list = buckets[f], header = HeaderFor(catKey, f),
              at = cfg.at and cfg.at[catKey] and cfg.at[catKey][f] }
            buckets[f] = nil
          end
        end
        for f, list in pairs(buckets) do                 -- families we did not expect: still shown
          SortList(list, db.sort, db.desc, catKey)
          Fixed(cfg, catKey, f, list)
          groups[#groups + 1] = { fam = f, list = list, header = HeaderFor(catKey, f),
            at = cfg.at and cfg.at[catKey] and cfg.at[catKey][f] }
        end
      end
    end
    if catKey_ == "Enh" then
      for _, g in ipairs(groups) do
        g.tier = TierOf
        if g.fam == "weight" then g.pairWith = "sharpen" end
      end
    end
    result[c] = Layout(groups)
  end
  return result
end

local CAMP_SLOT = { [1229737] = 1, [1283400] = 2, [1291341] = 3, [1263067] = 16, [1262978] = 18 }
-- Fishing: AtlasLoot's lists hold items (not recipes). They are changed in place: Camper's Lure, the camp features (Fish Bowl,
-- Fishing Rack, Fishing Hut) and the Fishing gloves enchant are added, Shiny Bauble goes below the other baits, the Ravaged
-- Fishing Pole goes in below the Big Iron one, the Darkwood Fishing Pole (the Forever client has no data for it) comes out,
-- and the poles and the gear move onto the main page. Fishing Foods stays its own category.
local FISH_HIDE = { [6366] = true, [16082] = true }   -- Darkwood Fishing Pole (TBC), Artisan Fishing book (300 comes from a quest in Forever)
local FISH_FOODS = { 13930, 4594, 4593, 5476, 6316 }   -- Filet of Redgill, Rockscale Cod, Bristle Whisker Catfish, Fillet of Frenzy, Loch Frenzy Delight
local FISH_GEAR = { 19972, 19969, 287031 }             -- Lucky Fishing Hat, Nat Pagle's Extreme Anglin' Boots, Spearfisher's Waders

-- slots run 1-30, 101-130 ...; a position is the slot counted without the jump between pages
local function PosOf(slot) return math.floor(slot / 100) * 30 + (slot % 100) end
local function SlotAt(pos) return math.floor((pos - 1) / 30) * 100 + ((pos - 1) % 30) + 1 end

local function ListHas(list, item) for _, e in ipairs(list) do if e[2] == item then return true end end end
local function ListSort(list) table.sort(list, function(a, b) return a[1] < b[1] end) end

-- put newItem right after afterItem; the entries below it move down one place, up to the next empty slot
local function ListInsertAfter(list, afterItem, newItem)
  if ListHas(list, newItem) then return end
  local at
  for _, e in ipairs(list) do if e[2] == afterItem then at = PosOf(e[1]) end end
  if not at then return end
  local byPos = {}
  for _, e in ipairs(list) do byPos[PosOf(e[1])] = e end
  local p = at + 1
  while byPos[p] do p = p + 1 end                       -- first empty slot after it
  for q = p - 1, at + 1, -1 do byPos[q][1] = SlotAt(q + 1) end
  list[#list + 1] = { SlotAt(at + 1), newItem }
  ListSort(list)
end

-- take an item out; the entries below it move up one place, up to the next empty slot
local function ListRemove(list, item)
  for i, e in ipairs(list) do
    if e[2] == item then
      local at = PosOf(e[1])
      table.remove(list, i)
      local byPos = {}
      for _, x in ipairs(list) do byPos[PosOf(x[1])] = x end
      local p = at + 1
      while byPos[p] do byPos[p][1] = SlotAt(p - 1); p = p + 1 end
      return true
    end
  end
end

-- put an item in the first empty slot at or after fromPos
local function ListAdd(list, item, fromPos)
  if ListHas(list, item) then return end
  local used = {}
  for _, e in ipairs(list) do used[PosOf(e[1])] = true end
  local p = fromPos
  while used[p] do p = p + 1 end
  list[#list + 1] = { SlotAt(p), item }
  ListSort(list)
end

local function FishingInit(key)
  local mod = AtlasLoot.ItemDB:Get(MODULE)
  local content = mod and mod[key]
  if not content or not content.items or content.__aftFish then return end
  local ALIL = AtlasLoot.IngameLocales
  local st = { key = key, cats = {} }
  local byName = {}
  for _, boss in ipairs(content.items) do byName[boss.name] = boss end
  local diff
  local function listOf(boss)
    if not boss then return end
    for k, v in pairs(boss) do if type(k) == "number" and type(v) == "table" then diff = diff or k; return v end end
  end
  local main, poles = listOf(byName[ALIL["Fishing"]]), listOf(byName[ALIL["Fishing Pole"]])
  if main then
    ListInsertAfter(main, 6532, 291005)               -- Camper's Lure, between Bright Baubles and Flesh Eating Worm
    -- recipes are entered as "prof<spell>", so they show like the other professions' recipes (the formula and blueprints
    -- appear in the expanded window)
    ListAdd(main, "prof13620", 17)                    -- Enchant Gloves - Fishing (+2 Fishing)
    ListAdd(main, "prof1262998", 19); ListAdd(main, "prof1262990", 20); ListAdd(main, "prof1229745", 21)   -- Fishing Hut, Fishing Rack, Fish Bowl (highest skill first)
  end
  if poles then
    ListInsertAfter(poles, 6367, 285094)              -- Ravaged Fishing Pole, below the Big Iron Fishing Pole
    for id in pairs(FISH_HIDE) do ListRemove(poles, id); if main then ListRemove(main, id) end end
  end
  diff = diff or 1
  local function addCategory(name, after)
    for i, boss in ipairs(content.items) do
      if boss.name == after then
        local live = {}
        table.insert(content.items, i + 1, { name = name, [diff] = live, __aft = true })
        return live
      end
    end
  end
  -- one page for everything but the foods and the fishes: baits on the left (Shiny Bauble last), then the poles; the line,
  -- the gloves enchant, the camp features and the gear on the right
  if main then
    ListAdd(main, 6529, 7)                            -- Shiny Bauble, the lowest bait, below the others
    if poles then
      table.sort(poles, function(a, b) return a[1] < b[1] end)
      for i, e in ipairs(poles) do ListAdd(main, e[2], 9 + i - 1) end
      for i, boss in ipairs(content.items) do if boss.name == ALIL["Fishing Pole"] then table.remove(content.items, i); break end end
    end
    for i, id in ipairs(FISH_GEAR) do ListAdd(main, id, 22 + i) end
  end
  st.foods = addCategory("Fishing Foods", ALIL["Fishing"])
  content.__aftFish = true
  return st
end

-- Herbalism: AtlasLoot lists herbs as items. Marefoil and Demonsage (300 to pick) and Death Lotus (bonus loot, same tier as
-- Black Lotus) are added, the campsite recipes get their own category, and left click on an herb shows its bonus loot (Token
-- window). Items that are only bonus loot sit in the right column and show the herbs they are picked from.
local HERB_BONUS = ns.HERB_BONUS or {}
local HERB_SOURCES = {}                 -- bonus-only item -> the herbs it is picked from, highest first
for _, herb in ipairs(ns.HERB_ORDER or {}) do
  for _, item in ipairs(HERB_BONUS[herb] or {}) do
    HERB_SOURCES[item] = HERB_SOURCES[item] or {}
    table.insert(HERB_SOURCES[item], herb)
  end
end
local function HerbInit(key)
  local mod = AtlasLoot.ItemDB:Get(MODULE)
  local content = mod and mod[key]
  if not content or not content.items or content.__aftHerb then return end
  local AL = AtlasLoot.Locales
  local byName, diff = {}, nil
  for _, boss in ipairs(content.items) do byName[boss.name] = boss end
  local function listOf(boss)
    if not boss then return end
    for k, v in pairs(boss) do if type(k) == "number" and type(v) == "table" then diff = diff or k; return v end end
  end
  local cats = { AL["Artisan"], AL["Expert"], AL["Journeyman"], AL["Apprentice"] }
  local lists = {}
  for _, name in ipairs(cats) do lists[name] = listOf(byName[name]) end
  local art = lists[AL["Artisan"]]
  if art then
    for _, e in ipairs(art) do if e[1] <= 15 then e[1] = e[1] + 2 end end        -- the 300 herbs go on top
    art[#art + 1] = { 1, 248823 }; art[#art + 1] = { 2, 248821 }                 -- Marefoil, Demonsage
    ListSort(art)
  end
  -- no secondary icons: left click on an herb shows its bonus loot. The bonus-only items sit in the right column of the tier
  -- whose herbs drop them, and left click on those shows the herbs they are picked from.
  local first = { [AL["Artisan"]] = 21 }                                         -- below Black Lotus, Blood Scythe, Bloodvine
  for _, name in ipairs(cats) do
    local list = lists[name]
    if list then
      local here = {}
      for _, e in ipairs(list) do
        if type(e[2]) == "number" then e[3] = nil; here[e[2]] = true end
      end
      local at = first[name] or 16
      for _, item in ipairs(ns.HERB_LOOT or {}) do
        for _, herb in ipairs(HERB_SOURCES[item] or {}) do
          if here[herb] then ListAdd(list, item, at); break end
        end
      end
    end
  end
  -- the campsite features get a category of their own, after Apprentice
  local camp = {}
  for i, spell in ipairs({ 1263070, 1262980, 1229705 }) do camp[i] = { i, "prof" .. spell } end   -- highest skill first
  for i, boss in ipairs(content.items) do
    if boss.name == AL["Apprentice"] then
      table.insert(content.items, i + 1, { name = "Campsite Features", [diff or 1] = camp, __aft = true })
      break
    end
  end
  content.__aftHerb = true
  return { key = key, cats = {} }
end

-- Mining: the smelts (Smelt Heavy Thorium and Smelt Azerothium join, everything by skill, highest first), a category for the
-- camp features (Lodestone, Rock Garden, Molten Foundry) and one for the veins and deposits. A vein is a button with an icon,
-- its name and its skill range; left click lists what it can give (AtlasLoot's Token window). The page uses profession
-- buttons for the smelts and plain buttons for the veins (a category can have its own table type).
local VEINS = ns.VEINS or {}
local VEIN_KEY0 = 990000                 -- token numbers (AtlasLoot's own dummy range starts at 900000)
local VEIN_BY_KEY = {}
local RANGE_COLORS = { "|cffff8040", "|cffffff00", "|cff40bf40", "|cff808080" }
local function RangeText(range)
  local parts = {}
  for i, n in ipairs(range) do parts[i] = RANGE_COLORS[i] .. n .. "|r" end
  return table.concat(parts, " ")
end
for i, v in ipairs(VEINS) do
  local key = VEIN_KEY0 + i
  VEIN_BY_KEY[key] = v
  v.key = key
end

-- gems from the highest item level to the lowest; Fel Crystal, Torbernite and Arcane Crystal come first when the level is
-- the same. Until the client knows every level the order in ns.GEM_ORDER is used.
local GEM_RANK, GEM_FIRST = {}, {}
for i, id in ipairs(ns.GEM_ORDER or {}) do GEM_RANK[id] = i end
for i, id in ipairs(ns.GEM_FIRST or {}) do GEM_FIRST[id] = i end
local function SortGems(list)
  local gems, levels, all = {}, {}, true
  for i, id in ipairs(list) do
    gems[i] = id
    local info = ItemInfo(id)
    levels[id] = info and info.ilvl or nil
    if not levels[id] then all = false end
  end
  table.sort(gems, function(a, b)
    if all and levels[a] ~= levels[b] then return levels[a] > levels[b] end
    if GEM_FIRST[a] or GEM_FIRST[b] then
      if GEM_FIRST[a] and GEM_FIRST[b] then return GEM_FIRST[a] < GEM_FIRST[b] end
      return GEM_FIRST[a] ~= nil
    end
    local ra, rb = GEM_RANK[a] or 1000, GEM_RANK[b] or 1000
    if ra ~= rb then return ra < rb end
    return a < b
  end)
  return gems
end
-- what the Token window lists: ore and stone, scarce materials, gems, the rest; a new line between the groups
local function VeinList(v)
  local flat = {}
  local function add(list)
    if not list or #list == 0 then return end
    if #flat > 0 then flat[#flat + 1] = 0 end
    for _, id in ipairs(list) do flat[#flat + 1] = id end
  end
  add(v.loot.ore); add(v.loot.scarce); add(SortGems(v.loot.gems or {})); add(v.loot.other)
  return flat
end

local function MineInit(key)
  local mod = AtlasLoot.ItemDB:Get(MODULE)
  local content = mod and mod[key]
  if not content or not content.items or content.__aftMine then return end
  local AL = AtlasLoot.Locales
  local smelt
  for _, boss in ipairs(content.items) do if boss.name == AL["Smelting"] then smelt = boss end end
  local diff, list
  if smelt then
    for k, v in pairs(smelt) do if type(k) == "number" and type(v) == "table" then diff, list = k, v end end
  end
  if not list then return end
  local order, seen = {}, {}
  for i, e in ipairs(list) do order[#order + 1] = { spell = e[2], at = i }; seen[e[2]] = true end
  for _, spell in ipairs(ns.SMELT_ADD or {}) do
    if not seen[spell] then order[#order + 1] = { spell = spell, at = 1000 } end
  end
  local function yellow(spell) local s = ns.SKILL and ns.SKILL[spell]; return s and s[2] or 0 end
  table.sort(order, function(a, b)
    local ya, yb = yellow(a.spell), yellow(b.spell)
    if ya ~= yb then return ya > yb end
    return a.at < b.at
  end)
  for i = #list, 1, -1 do list[i] = nil end
  for i, o in ipairs(order) do list[i] = { SlotAt(i), o.spell } end
  -- camp features
  local camp = {}
  for i, spell in ipairs(ns.CAMP_SPELLS or {}) do camp[i] = { i, spell } end
  -- veins and deposits: plain buttons, so this category has its own table type
  local veins = {}
  for _, v in ipairs(VEINS) do
    veins[#veins + 1] = { v.slot, "INV_Misc_QuestionMark", nil, v.name, (v.quest and "|cff00ccffQuest|r " or "") .. RangeText(v.range), v.key }
  end
  for i, boss in ipairs(content.items) do
    if boss == smelt then
      table.insert(content.items, i + 1, { name = "Campsite Features", [diff] = camp, __aft = true })
      table.insert(content.items, i + 2, { name = "Veins & Deposits", TableType = 1, [diff] = veins, __aft = true })
      break
    end
  end
  for _, id in ipairs(ns.GEM_ORDER or {}) do ItemInfo(id) end   -- ask the client for the gems' item levels now
  content.__aftMine = true
  return { key = key, cats = {} }
end

local fishFood = {}                      -- items of the Fishing Foods category
local function ApplyFishing(cfg, st)
  if not st.foods then return end
  local foods, seen = {}, {}
  local function add(id, strength, amount)
    if not seen[id] then seen[id] = true; foods[#foods + 1] = { id = id, mag = strength or 0, amt = amount or 0 } end
  end
  local ck = state.Cooking
  for _, s in ipairs(ck and ck.all or {}) do   -- every cooked food the client reads as a Fisherman's Delight
    local row = SpellRow(s)
    local cook = row and CookOf(row[1])
    if cook and cook.category == "Fisherman's Delights" then add(row[1], cook.magnitude, cook.amount) end
  end
  for _, id in ipairs(FISH_FOODS) do
    local cook = CookOf(id)
    add(id, cook and cook.magnitude, cook and cook.amount)
  end
  table.sort(foods, function(a, b)
    if a.mag ~= b.mag then return a.mag > b.mag end
    if a.amt ~= b.amt then return a.amt > b.amt end
    return a.id < b.id
  end)
  local live = st.foods
  for i = #live, 1, -1 do live[i] = nil end
  for i, f in ipairs(foods) do live[i] = { SlotAt(i), f.id }; fishFood[f.id] = true; cookItems[f.id] = true end
end

local function ApplyFirstAid(cfg, st)
  if not st.faLive then return end
  local groups = { bandage = {}, potion = {}, camp = {}, poison = {}, bleed = {}, disease = {} }
  for _, s in ipairs(st.all) do
    if SpellRow(s) then local g = groups[FirstAidGroup(s)]; g[#g + 1] = s end
  end
  for _, list in pairs(groups) do SortList(list, db.sort == "orig" and "skill" or db.sort, db.desc, nil) end
  local out, nextFree = {}, 0
  local function put(list, c)
    c = math.max(c, nextFree)
    for _, s in ipairs(list) do
      out[#out + 1] = { math.floor(c / 30) * 100 + (c % 30) + 1, s }
      c = c + 1
    end
    return c
  end
  put(groups.bandage, 0)                                  -- page 1, left column
  local c = put(groups.potion, 15)                        -- page 1, right column: potions, a gap, then the camp features
  put(groups.camp, c + 1)
  table.sort(out, function(a, b) return a[1] < b[1] end)
  local live = st.faLive
  for i = #live, 1, -1 do live[i] = nil end
  for i, e in ipairs(out) do live[i] = e end
  -- Remedies: poison and bleed cures down the left (a gap between them), the poultices (disease) top right
  out, nextFree = {}, 0
  local d = put(groups.poison, 0) + 1
  put(groups.bleed, d)
  put(groups.disease, 15)
  live = st.faRemedies
  for i = #live, 1, -1 do live[i] = nil end
  for i, e in ipairs(out) do live[i] = e end
  for g, list in pairs(groups) do
    for _, s in ipairs(list) do local row = SpellRow(s); if row and row[1] then faItems[row[1]] = g end end
  end
end

local function ApplyCooking(cfg, st)
  if not st.cookCats then return end
  local buckets, byName = {}, {}
  for _, c in ipairs(st.cookCats) do buckets[c.name] = {}; byName[c.name] = c end
  local rec = {}
  for _, s in ipairs(st.all) do
    local row = SpellRow(s)
    if row and row[1] then
      cookItems[row[1]] = true
      local cook = CookOf(row[1])
      rec[s] = { cook = cook, skill = row[3] or 0, name = SpellName(s) }
      local b = buckets[cook and cook.category or "Miscellaneous Cuisines"] or buckets["Miscellaneous Cuisines"]
      b[#b + 1] = s
    end
  end
  local mode, desc = db.sort, db.desc
  local function before(a, b)
    local ra, rb = rec[a], rec[b]
    local ka, kb
    if mode == "skill" then ka, kb = ra.skill, rb.skill
    elseif mode == "equip" then ka, kb = ra.cook and ra.cook.level or 0, rb.cook and rb.cook.level or 0
    else ka, kb = ra.cook and ra.cook.magnitude or 0, rb.cook and rb.cook.magnitude or 0 end
    if ka ~= kb then if desc then return ka > kb else return ka < kb end end
    if mode == "skill" then   -- same skill: the stronger buff first, whatever the direction
      local ma, mb = ra.cook and ra.cook.magnitude or 0, rb.cook and rb.cook.magnitude or 0
      if ma ~= mb then return ma > mb end
    end
    local aa, ab = ra.cook and ra.cook.amount or 0, rb.cook and rb.cook.amount or 0
    if aa ~= ab then if desc or mode == "skill" then return aa > ab else return aa < ab end end
    if ra.skill ~= rb.skill then if desc then return ra.skill > rb.skill else return ra.skill < rb.skill end end
    return ra.name < rb.name
  end
  for _, c in ipairs(st.cookCats) do
    local list = buckets[c.name]
    table.sort(list, before)
    local live = c.live
    for i = #live, 1, -1 do live[i] = nil end
    if c.name == "Camping" then
      -- the three fires top left, the Iron Oven top right and Cookie's Feast below it (one empty slot between); anything else after
      local out, used, rest = {}, {}, {}
      for _, s in ipairs(list) do
        local slot = CAMP_SLOT[s]
        if slot then out[#out + 1] = { slot, s }; used[slot] = true else rest[#rest + 1] = s end
      end
      local n = 4
      for _, s in ipairs(rest) do
        while used[n] do n = n + 1 end
        out[#out + 1] = { n, s }; used[n] = true
      end
      table.sort(out, function(a, b) return a[1] < b[1] end)
      for i, e in ipairs(out) do live[i] = e end
    else
      for i, e in ipairs(Layout({ { fam = "all", list = list } })) do live[i] = e end
    end
  end
end

local function Apply(cfg, st)
  if cfg.cook then return ApplyCooking(cfg, st) end
  if cfg.fishing then return ApplyFishing(cfg, st) end
  if cfg.herb or cfg.mine then return end
  if cfg.firstAid then return ApplyFirstAid(cfg, st) end
  local result = Compute(cfg, st)
  for _, c in ipairs(st.cats) do
    local live = c.live
    for i = #live, 1, -1 do live[i] = nil end
    for i, e in ipairs(result[c]) do live[i] = e end
  end
end

-- ---------------------------------------------------------------- refresh plumbing
local function GuiShowingCrafting()
  local g = AtlasLoot.GUI
  local sel = AtlasLoot.db and AtlasLoot.db.GUI and AtlasLoot.db.GUI.selected
  if not (g and g.frame and g.frame:IsShown() and sel and sel[1] == MODULE and sel[2]) then
    return false
  end
  -- Ensure selected[2] is an actual crafting profession, not a dungeon/raid leftover
  if not PROFS[sel[2]] then
    return false
  end
  local mod = AtlasLoot.ItemDB and AtlasLoot.ItemDB:Get(MODULE)
  return mod and mod[sel[2]] ~= nil
end

local function CurrentCfg()
  if not GuiShowingCrafting() then return end
  return PROFS[AtlasLoot.db.GUI.selected[2]]
end

local function RebuildAll()
  for key, cfg in pairs(PROFS) do
    local st = state[key]
    if st then Apply(cfg, st) end
  end
  if GuiShowingCrafting() then AtlasLoot.GUI.ItemFrame:Refresh(true) end
end

local function QueueRebuild()
  if rebuildQueued then return end
  rebuildQueued = true
  C_Timer.After(0.4, function() rebuildQueued = false; RebuildAll() end)
end

local function Preload()
  local ids, seen = {}, {}
  for _, st in pairs(state) do
    for _, s in ipairs(st.all or {}) do
      local row = SpellRow(s)
      if row and row[1] then
        wanted[row[1]] = true
        cookItems[row[1]] = true
        if not seen[row[1]] and not db.info[row[1]] then seen[row[1]] = true; ids[#ids + 1] = row[1] end
      end
    end
    for _, c in ipairs(st.cats) do
      for _, s in ipairs(c.spells) do
        local row = SpellRow(s)
        if row and row[1] then wanted[row[1]] = true end
        if row and row[1] and not seen[row[1]] and not db.info[row[1]] then seen[row[1]] = true; ids[#ids + 1] = row[1] end
      end
    end
  end
  local pos = 1
  local ticker
  ticker = C_Timer.NewTicker(0.15, function()
    for _ = 1, 20 do
      local id = ids[pos]
      if not id then ticker:Cancel(); return end
      pos = pos + 1
      ItemInfo(id)
    end
  end)
end

-- ---------------------------------------------------------------- recipes AtlasLoot does not list
-- AtlasLoot only draws recipes it has data for. The Forever Faction Banner (one recipe, a banner per faction) is
-- missing from it, so it is added here (Tailoring 20, 1 Bolt of Linen Cloth + 1 Coarse Thread, makes 2). Only your
-- own faction's banner is shown, since the other one can never be crafted by you.
local function ExtraRow(spellID)
  local x = staticBySpell[spellID]
  if not x or (origIs and origIs(spellID)) then return end
  local row = extraRows[spellID]
  if not row then
    row = { x.item, PROFS[x.prof].profID, x.skill[1], x.skill[2], x.skill[3], x.reagents, x.counts, x.made or 1 }
    extraRows[spellID] = row
  end
  return row
end

-- the Thorium Shells -> Thorium Headed Arrows trade is a quest, not a recipe; its rows show the quest giver's race icon
local TRADE = {
  [1999018042] = { icon = "Interface\\Icons\\Achievement_Character_Tauren_Male", quest = "Quest: A Fair Trade", note = "Trade in at Bounty Hunter Kolark in Orgrimmar" },
  [1999018043] = { icon = "Interface\\Icons\\Achievement_Character_Dwarf_Male", quest = "Quest: Arrows Are For Sissies", note = "Trade in at Artilleryman Sheldonore in Ironforge" },
}
local function DecorateTrade(button)
  local tr = button.SpellID and TRADE[button.SpellID]
  if tr and button.icon and button.IsExtraItemFrameButton then button.icon:SetTexture(tr.icon) end     -- only the recipe icon in the expanded window; the list row keeps the arrow
end

local function WrapProfessionAPI()
  if origIs then return end
  origIs, origRow = P.IsProfessionSpell, P.GetProfessionData
  local function wrap(name, fn)
    local orig = P[name]
    if orig then P[name] = function(spellID, ...) local r = ExtraRow(spellID); if r then return fn(r, spellID, ...) end return orig(spellID, ...) end end
  end
  wrap("IsProfessionSpell", function() return true end)
  wrap("GetProfessionData", function(r) return r end)
  wrap("GetCreatedItemID", function(r) return r[1] end)
  wrap("GetNumCreatedItems", function(r) return r[8] or 1 end)
  wrap("GetProfessionID", function(r) return r[2] end)
  -- the "L-Click: Tailoring" text comes from a real recipe (the proxy); the skill numbers are the added recipe's own
  for _, name in ipairs({ "GetSpellDescription", "GetSpellDescriptionShort" }) do
    local orig = P[name]
    if orig then P[name] = function(spellID, ...)
      local r = ExtraRow(spellID)
      if r then
        local text = P.PROFESSION_TEXT and P.PROFESSION_TEXT[r[2]]     -- AtlasLoot's own "L-Click: <profession>"
        if text then return text end
        return orig(PROXY_BY_PROFID[r[2]] or PROFS.Tailoring.proxy, ...)
      end
      local text = orig(spellID, ...)
      return text
    end end
  end
  local origDesc = P.GetSpellDescriptionWithRank
  if origDesc then
    P.GetSpellDescriptionWithRank = function(spellID, short)
      local r = ExtraRow(spellID)
      if not r then return origDesc(spellID, short) end
      if TRADE[spellID] then return "|cffffffff" .. TRADE[spellID].note .. "|r" end
      local text = (short and P.GetSpellDescriptionShort or P.GetSpellDescription)(spellID)
      return (text or "") .. "  " .. (P.GetColorSkillRankNoSpell and P.GetColorSkillRankNoSpell(r[3], r[4], r[5]) or "")
    end
  end
  local origLink = P.GetChatLink
  if origLink then P.GetChatLink = function(spellID) if ExtraRow(spellID) then return ("|cffffffff|Henchant:%d|h[%s]|h|r"):format(spellID, SpellName(spellID)) end return origLink(spellID) end end
end

-- The Forever versions of the Stormcloth patterns are new items (AtlasLoot still has the original ones, which the Forever
-- client does not know, so the recipe in the expanded window showed "Retrieving item information").
-- [Forever pattern item] = { profession id, skill, spell, AtlasLoot's old pattern item }
local PATTERNS = {
  [254681] = { 8, 185, 12062, 10303 }, [254682] = { 8, 185, 12063, 10304 }, [254683] = { 8, 190, 12068, 10313 },
  [254684] = { 8, 200, 12083, 10319 }, [254685] = { 8, 200, 12087, 10322 }, [254686] = { 8, 205, 12090, 10324 },
}
for item, p in pairs(ns.COOKPATTERNS or {}) do PATTERNS[item] = p end
for item, p in pairs(ns.EXTRAPATTERNS or {}) do PATTERNS[item] = p end     -- cooking: no AtlasLoot entry to borrow from
-- AtlasLoot lists the baits and lures as "recipes" (the fishing spell each one casts), which is why they said "L-Click: Fishing"
-- and opened an empty window. They are plain items, so they are shown as items.
local NOT_RECIPE = { [6529] = true, [6530] = true, [6532] = true, [6533] = true, [6811] = true, [7307] = true, [19971] = true }
local PATTERN_FOR_SPELL = {}
for item, p in pairs(PATTERNS) do PATTERN_FOR_SPELL[p[3]] = item end
local PROXY_RECIPE = { [6] = 17062, [1] = 6454, [11] = 16082, [10] = 6342, [4] = 2553, [9] = 4408 }      -- a real recipe of the same profession, to borrow its 'L-Click: ...' text from

local function WrapRecipeAPI()
  local R = AtlasLoot.Data and AtlasLoot.Data.Recipe
  if not R or R.__aftWrapped then return end
  R.__aftWrapped = true
  local function wrap(name, fn)
    local orig = R[name]
    if orig then R[name] = function(a, ...) local p = PATTERNS[a]; if p then return fn(p, orig, a, ...) end return orig(a, ...) end end
  end
  for _, name in ipairs({ "IsRecipe", "GetRecipeData", "GetRecipeDescription", "GetRecipeDescriptionWithRank", "GetRecipeDataForExtraFrame",
      "GetCreatedItemID", "GetRecipeProfession" }) do
    local orig = R[name]
    if orig then R[name] = function(a, ...) if NOT_RECIPE[a] then if name == "IsRecipe" then return false end return nil end return orig(a, ...) end end
  end
  wrap("IsRecipe", function() return true end)
  wrap("GetRecipeData", function(p, orig) return p[4] and orig(p[4]) or { p[1], p[2], p[3] } end)
  wrap("GetCreatedItemID", function(p) return p[3] end)
  wrap("GetRecipeProfession", function(p) return p[1] end)
  wrap("GetRecipeDescription", function(p, orig) return orig(p[4] or PROXY_RECIPE[p[1]]) end)
  wrap("GetRecipeDescriptionWithRank", function(p, orig)
    if p[4] then return orig(p[4]) end
    return (P and P.GetSpellDescriptionWithRank and P.GetSpellDescriptionWithRank(p[3])) or orig(PROXY_RECIPE[p[1]])
  end)
  wrap("GetRecipeDataForExtraFrame", function(p, orig) if p[4] then return orig(p[4]) end return P.GetDataForExtraFrame(p[3]) end)
  local origFor = R.GetRecipeForSpell
  if origFor then R.GetRecipeForSpell = function(spell) return PATTERN_FOR_SPELL[spell or 0] or origFor(spell) end end
end

-- left click on an herb lists its bonus loot (AtlasLoot's Token window); only on the Herbalism page
local function WrapTokenAPI()
  local T = AtlasLoot.Data and AtlasLoot.Data.Token
  if not T or T.__aft then return end
  T.__aft = true
  local AL = AtlasLoot.Locales or {}
  local lc = "|cff00ff00" .. tostring(AL["L-Click"] or "L-Click") .. ":|r "
  local function mine(id)
    local sel = AtlasLoot.db and AtlasLoot.db.GUI and AtlasLoot.db.GUI.selected
    if VEIN_BY_KEY[id] then return VeinList(VEIN_BY_KEY[id]), lc .. "Show loot." end    -- a vein button (its number is its own)
    if not id or not sel or sel[2] ~= "Herbalism" then return end
    if HERB_BONUS[id] then return HERB_BONUS[id], lc .. "Show bonus loot." end
    if HERB_SOURCES[id] then return HERB_SOURCES[id], lc .. "Picked from..." end
  end
  local o = { IsToken = T.IsToken, GetTokenData = T.GetTokenData, GetTokenDescription = T.GetTokenDescription,
    GetTokenType = T.GetTokenType, TokenTypeAddDescription = T.TokenTypeAddDescription }
  T.IsToken = function(id) return mine(id) and true or o.IsToken(id) end
  T.GetTokenData = function(id) return (mine(id)) or o.GetTokenData(id) end
  T.GetTokenDescription = function(id) local _, text = mine(id); return text or o.GetTokenDescription(id) end
  T.GetTokenType = function(id) return mine(id) and 2 or o.GetTokenType(id) end
  T.TokenTypeAddDescription = function(id) return mine(id) and true or o.TokenTypeAddDescription(id) end
end

local function Setup()
  P = AtlasLoot.Data.Profession
  WrapProfessionAPI()
  pcall(WrapTokenAPI)
  pcall(WrapRecipeAPI)
  FixSkillRanges()
  WrapGreen()
  local injected = {}
  for key, cfg in pairs(PROFS) do
    if AddCategories(key, cfg) then injected[key] = true end
    if not state[key] then state[key] = (cfg.fishing and FishingInit(key)) or (cfg.herb and HerbInit(key)) or (cfg.mine and MineInit(key)) or Snapshot(key) end
    if (cfg.fishing or cfg.herb or cfg.mine) and state[key] then injected[key] = true end
    if cfg.cook and state[key] and CookInit(key, state[key]) then injected[key] = true end
    if cfg.firstAid and state[key] and FirstAidInit(key, state[key]) then injected[key] = true end
  end
  RebuildAll()
  -- the category list on the right was built before the new entry existed: build it again
  local G = AtlasLoot.GUI
  local shown = GuiShowingCrafting() and AtlasLoot.db.GUI.selected[2]
  if shown and injected[shown] and G.frame and G.frame.subCatSelect then
    G.frame.subCatSelect:SetSelected(shown)
  end
  Preload()
end

-- ---------------------------------------------------------------- button decoration
-- recipes named after the item they make rather than the tool they use (the Salt Shaker spell makes Refined Deeprock Salt)
local RENAME = { [19566] = "Salt Shaker" }
local function Rename(button)
  local from = button.SpellID and RENAME[button.SpellID]
  if not from or button.type == "secButton" or not button.ItemID or not button.name then return end
  local item = C_Item.GetItemInfo(button.ItemID)
  local text = button.name:GetText()
  if item and text and text:find(from, 1, true) then
    button.name:SetText((text:gsub(from, (item:gsub("%%", "%%%%")), 1)))
  end
end

-- First Aid skill an item needs to be used ("Requires First Aid (150)"), from its tooltip; 0 when it has none, nil until known
local function FaSkill(itemID)
  local info = ItemInfo(itemID)
  if info and info.fa then return info.fa end
  local api = C_TooltipInfo and C_TooltipInfo.GetItemByID
  local data = api and api(itemID)
  if not (data and data.lines and #data.lines > 1) then return end
  local n = 0
  for _, line in ipairs(data.lines) do
    if TooltipUtil and TooltipUtil.SurfaceArgs then TooltipUtil.SurfaceArgs(line) end
    local v = line.leftText and line.leftText:match("Requires First Aid %((%d+)%)")
    if v then n = tonumber(v); break end
  end
  if info then info.fa = n; dirty = true end
  return n
end

local function Decorate(button)
  if not db or not db.tags or button.type == "secButton" then return end
  local id = button.ItemID
  if not id then return end
  local sel = AtlasLoot.db and AtlasLoot.db.GUI and AtlasLoot.db.GUI.selected
  if sel and (sel[2] == "Herbalism" or sel[2] == "Mining") then return end
  if sel and sel[2] == "Fishing" and not fishFood[id] then return end      -- no tags on the Fishing page, except the foods
  if faItems[id] then        -- First Aid: only the potions show a level, and any First Aid skill the item needs
    local text = button.name and button.name:GetText()
    if not text or text == "" or button.__aftText == text then return end
    local info = ItemInfo(id)
    local parts = {}
    if faItems[id] == "potion" and info and info.min and info.min > 0 then parts[#parts + 1] = "L" .. info.min end
    local skill = FaSkill(id)
    if skill and skill > 0 then parts[#parts + 1] = "FA " .. skill end
    if #parts == 0 then return end
    local color = text:match("^|c%x%x%x%x%x%x%x%x") or ""
    local new = color .. "[" .. table.concat(parts, " ") .. "] " .. text
    button.name:SetText(new)
    button.__aftText = new
    return
  end
  if cookItems[id] then      -- food: the buff strength and the level needed to eat it, in the same colors as the CookingGroups tags
    local text = button.name and button.name:GetText()
    if not text or text == "" or button.__aftText == text then return end
    local cook = CookOf(id)
    local tag = cook and ns.Badge(cook) or ""
    if tag == "" then return end
    local new = tag .. text
    button.name:SetText(new)
    button.__aftText = new
    return
  end
  local info = ItemInfo(id)
  if not info then return end
  local text = button.name and button.name:GetText()
  if not text or text == "" or button.__aftText == text then return end
  local parts = {}
  if info.cls == 1 or info.cls == 11 then
    if info.slots then parts[#parts + 1] = info.slots .. " slots" end
  elseif info.ilvl and info.ilvl > 0 then
    parts[#parts + 1] = "ilvl" .. info.ilvl
  end
  if info.min and info.min > 0 then parts[#parts + 1] = "L" .. info.min end
  if #parts == 0 then return end
  local color = text:match("^|c%x%x%x%x%x%x%x%x") or ""     -- same color as the item name (its quality)
  local new = color .. "[" .. table.concat(parts, " ") .. "] " .. text
  button.name:SetText(new)
  button.__aftText = new
end

-- the Fishing page uses plain item buttons; only the foods there get a tag (buff and level, like in Cooking)
-- the game files these as Other / Devices; they are all baits (Attractor, Baubles, Worm, Nightcrawlers, Lens, Camper's Lure)
local FISH_BAITS = { [6529] = true, [6533] = true, [6532] = true, [7307] = true, [6530] = true, [6811] = true, [291005] = true }
local ITEM_NOTE = { [13890] = { "Trade Goods", "Cooking" } }   -- Plated Armorfish: an ingredient now, no longer a quest item
local function DecorateFishFood(button)
  local id = button.ItemID
  local sel = AtlasLoot.db and AtlasLoot.db.GUI and AtlasLoot.db.GUI.selected
  if not id or not sel or sel[2] ~= "Fishing" then return end
  if fishFood[id] then Decorate(button); return end
  if button.type == "secButton" or type(button.extra) ~= "table" then return end
  local IInfo = AtlasLoot.ItemInfo
  if FISH_BAITS[id] then
    button.extra:SetText("Bait")
  elseif ITEM_NOTE[id] and IInfo and IInfo.GetDescription then
    button.extra:SetText(IInfo.GetDescription(nil, ITEM_NOTE[id][1], ITEM_NOTE[id][2]))
  end
end

-- Herbalism: each herb shows the skill it is picked at (orange, yellow, green, grey) under its name
local function DecorateHerb(button)
  local id = button.ItemID
  local sel = AtlasLoot.db and AtlasLoot.db.GUI and AtlasLoot.db.GUI.selected
  local range = id and ns.HERB_SKILL and ns.HERB_SKILL[id]
  if not range or not sel or sel[2] ~= "Herbalism" or button.type == "secButton" or type(button.extra) ~= "table" then return end
  button.extra:SetText(RangeText(range))
end

-- a vein shows its ore's icon, or the picture in ns.VEIN_ICON when there is one
local function DecorateVein(button)
  local v = button.Extra and VEIN_BY_KEY[button.Extra]
  if not v or button.type == "secButton" or not button.icon then return end
  local tex = ns.VEIN_ICON and ns.VEIN_ICON[v.name]
  if not tex then
    local get = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
    tex = get and get(v.ore)
  end
  if tex then button.icon:SetTexture(tex) end
end

local function FadeButton(button)
  if type(button) == "number" then button = AtlasLoot.GUI.ItemFrame.frame and AtlasLoot.GUI.ItemFrame.frame.ItemButtons[button] end
  if not button or not button.ItemID or not button:IsShown() then return end
  local cfg = CurrentCfg()
  if not cfg or cfg.fishing or cfg.herb or cfg.mine then return end
  if db.bopMode == "fade" and BopActive(cfg) and button.ItemID ~= 284868 and IsBoP(button.ItemID) then
    button:SetAlpha(FADE_ALPHA)
  elseif db.reqProf == "fade" and ReqMissing(button.ItemID) then
    button:SetAlpha(FADE_ALPHA)
  end
end

local fadeTries = 0
local function FadeAll()
  local f = AtlasLoot.GUI.ItemFrame.frame
  if not f then return end
  local waiting
  for i = 1, 30 do
    local b = f.ItemButtons[i]
    FadeButton(b)
    if db.reqProf == "fade" and b and b.ItemID and b:IsShown() then
      local c = db.info[b.ItemID]
      if not c or c.req == nil then waiting = true end
    end
  end
  -- item data arrives a little after the list opens: look again shortly
  if waiting and fadeTries < 6 and C_Timer and C_Timer.After then
    fadeTries = fadeTries + 1
    C_Timer.After(1, FadeAll)
  elseif not waiting then
    fadeTries = 0
  end
end

-- ---------------------------------------------------------------- options panel
local panel, openButton

local function RefreshPanel()
  if not panel then return end
  panel.merge:SetChecked(db.merge)
  panel.hide:SetChecked(db.hideBoP)
  panel.tags:SetChecked(db.tags)
  panel.wheel:SetChecked(db.wheel)
  local cooking = AtlasLoot.db and AtlasLoot.db.GUI and AtlasLoot.db.GUI.selected and AtlasLoot.db.GUI.selected[2] == "Cooking"
  panel.sort:SetText((cooking and COOK_SORT_TEXT[db.sort]) or SORT_TEXT[db.sort] or SORT_TEXT.skill)
  panel.order:SetText(db.desc and "Order: high to low" or "Order: low to high")
  panel.mode:SetText(db.bopMode == "remove" and "BoP crafts: remove" or "BoP crafts: fade out")
  panel.req:SetText(db.reqProf == "remove" and "Items needing a profession you lack: remove" or db.reqProf == "off" and "Items needing a profession you lack: show" or "Items needing a profession you lack: fade out")
end

local function Changed(rebuild)
  RefreshPanel()
  if rebuild then RebuildAll() end
  if GuiShowingCrafting() then AtlasLoot.GUI.ItemFrame:Refresh(true) end
end

local function Check(parent, text, y, onClick)
  local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  cb:SetSize(24, 24)
  cb:SetPoint("TOPLEFT", 8, y)
  local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  fs:SetPoint("LEFT", cb, "RIGHT", 2, 0)
  fs:SetWidth(246)                 -- the label stays inside the panel
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(false)
  fs:SetText(text)
  cb:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end)
  return cb
end

local function Btn(parent, y, onClick)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(274, 22)
  b:SetPoint("TOPLEFT", 10, y)
  b:SetScript("OnClick", onClick)
  return b
end

-- Mouse wheel over the window changes the page; on the first or last page of a category it goes to the previous or next
-- category (landing on that category's last page when going back). The page is worked out here from the list itself, so
-- fast wheel turns never act on stale arrow buttons.
local function PageCount(sel)
  local t = AtlasLoot.ItemDB and AtlasLoot.ItemDB.GetItemTable and select(1, AtlasLoot.ItemDB:GetItemTable(sel[1], sel[2], sel[3], sel[4]))
  if type(t) ~= "table" then return end
  local m = 0
  for _, e in ipairs(t) do if type(e[1]) == "number" and e[1] > m then m = e[1] end end
  return math.max(1, math.floor((m - 1) / 100) + 1)
end

local function ShowPage(sel, page)
  sel[5] = page
  AtlasLoot.GUI.ItemFrame:Refresh(true)
  if AtlasLoot.GUI.RefreshNextPrevButtons then AtlasLoot.GUI:RefreshNextPrevButtons() end
end

local function OnWheel(delta)
  if not (db and db.wheel) then return end
  local G = AtlasLoot.GUI
  local sel = AtlasLoot.db and AtlasLoot.db.GUI and AtlasLoot.db.GUI.selected
  local boss = G and G.frame and G.frame.boss
  if not (sel and boss and G.frame:IsShown()) then return end
  local pages = PageCount(sel)
  if not pages then return end
  local page = sel[5] or 0
  if delta < 0 then
    if page + 1 < pages then ShowPage(sel, page + 1)
    elseif boss.CheckIfNext and boss:CheckIfNext() then
      boss:SetNext()
      ShowPage(sel, 0)    -- AtlasLoot ignores a refresh that comes within 0.1 s of ours, which left the old category's items under the new title
    end
  else
    if page > 0 then ShowPage(sel, page - 1)
    elseif boss.CheckIfPrev and boss:CheckIfPrev() then
      boss:SetPrev()
      local last = PageCount(sel)
      ShowPage(sel, (last and last > 1) and last - 1 or 0)
    end
  end
end

local wheeled = setmetatable({}, { __mode = "k" })
local function WheelFrame(f)
  if not f or wheeled[f] then return end
  wheeled[f] = true
  f:EnableMouseWheel(true)
  local fn = function(_, delta) OnWheel(delta) end
  if f.GetScript and f:GetScript("OnMouseWheel") and f.HookScript then f:HookScript("OnMouseWheel", fn) else f:SetScript("OnMouseWheel", fn) end
end

local function WheelButtons()
  local IF = AtlasLoot.GUI and AtlasLoot.GUI.ItemFrame
  local list = IF and IF.frame and IF.frame.ItemButtons
  if not list then return end
  for i = 1, #list do WheelFrame(list[i]); local sec = list[i] and list[i].secButton; if type(sec) == "table" then WheelFrame(sec) end end
  WheelFrame(IF.frame)
end

local function BuildUI()
  local gui = AtlasLoot.GUI
  if panel or not gui.frame or not gui.frame.contentFrame then return end
  local content = gui.frame.contentFrame
  WheelFrame(content)
  openButton = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
  openButton:SetSize(130, 20)
  openButton:SetPoint("RIGHT", content.topBG, "RIGHT", -6, 0)
  openButton:SetText("Advanced Settings")
  panel = CreateFrame("Frame", nil, content, "BackdropTemplate")
  panel:SetSize(300, 272)
  panel:SetPoint("TOPRIGHT", openButton, "BOTTOMRIGHT", 0, -2)
  panel:SetFrameStrata("DIALOG")
  panel:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 24, insets = { left = 6, right = 6, top = 6, bottom = 6 } })
  panel:Hide()
  openButton:SetScript("OnClick", function() panel:SetShown(not panel:IsShown()) end)

  panel.merge = Check(panel, "Forever recipes in normal categories", -14, function(v) db.merge = v; Changed(true) end)
  panel.sort = Btn(panel, -44, function()
    local i = 1
    for n, m in ipairs(SORTS) do if m == db.sort then i = n end end
    db.sort = SORTS[i % #SORTS + 1]
    Changed(true)
  end)
  panel.order = Btn(panel, -70, function() db.desc = not db.desc; Changed(true) end)
  panel.hide = Check(panel, "Act on BoP crafts if you lack the profession", -100, function(v) db.hideBoP = v; Changed(true) end)
  panel.mode = Btn(panel, -128, function() db.bopMode = (db.bopMode == "fade") and "remove" or "fade"; Changed(true) end)
  panel.req = Btn(panel, -158, function() db.reqProf = (db.reqProf == "fade") and "remove" or (db.reqProf == "remove") and "off" or "fade"; Changed(true) end)
  panel.tags = Check(panel, "Show [ilvl L / slots / food buff] tags", -190, function(v) db.tags = v; Changed(false) end)
  panel.wheel = Check(panel, "Mouse wheel changes pages", -218, function(v) db.wheel = v end)
  RefreshPanel()
end

-- a category whose recipes are all hidden by the BoP setting says so instead of looking empty
local notice
local function UpdateNotice()
  local IF = AtlasLoot.GUI.ItemFrame
  if not IF.frame then return end
  local cfg = CurrentCfg()
  local show, count = false, 0
  if cfg and state[cfg.key] then
    local g = AtlasLoot.db.GUI.selected
    local shown = AtlasLoot.ItemDB.GetItemTable and select(1, AtlasLoot.ItemDB:GetItemTable(g[1], g[2], g[3], g[4]))
    for _, c in ipairs(state[cfg.key].cats) do
      local mine = shown and (c.live == shown) or (not shown and c.index == g[3])
      if mine and c.hidden and c.hidden > 0 and #c.live == 0 then show, count = true, c.hidden end
    end
  end
  if show and not notice then
    notice = IF.frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    notice:SetPoint("CENTER", IF.frame, "CENTER", 0, 0)
    notice:SetWidth(460)
    notice:SetJustifyH("CENTER")
  end
  if notice then
    if show then
      notice:SetText(("All %d recipe%s in this category are hidden by your Tweaks settings (bind-on-pickup crafts, or items that need a profession you don't know).\nCheck %s and the BoP / profession options under Tweaks."):format(count, count == 1 and "" or "s", cfg.key))
      notice:Show()
    else
      notice:Hide()
    end
  end
end

-- AtlasLoot resets the category list to the top whenever one is clicked; put it back where it was
local scrollHooked
local function KeepCategoryScroll()
  local gui = AtlasLoot.GUI
  local boss = gui.frame and gui.frame.boss
  if scrollHooked or not boss or not boss.ButtonOnClick then return end
  scrollHooked = true
  local orig = boss.ButtonOnClick
  boss.ButtonOnClick = function(self, id, arg, start, ...)
    local pos = self.curPos
    orig(self, id, arg, start, ...)
    UpdateNotice()                       -- the category just changed: show or clear the "all hidden" notice for it
    C_Timer.After(0, UpdateNotice)
    if not start and pos and pos > 1 and self.enableScroll and self.frame and self.frame.scrollbar then
      local want = math.min(pos, self.maxScroll or pos)
      self.frame.scrollbar:SetValue(want)
      C_Timer.After(0, function()
        if self.enableScroll and self.curPos ~= want then self.frame.scrollbar:SetValue(math.min(want, self.maxScroll or want)) end
      end)
    end
  end
end

-- The button only needs the GUI to be on a crafting page. It is also checked on a timer, because AtlasLoot can show its
-- window with the saved page without refreshing the item list, which left the button unbuilt until the next click.
local function EnsureButton()
  pcall(BuildUI)
  pcall(WheelButtons)
  if openButton then
    local on = CurrentCfg() ~= nil
    if openButton:IsShown() ~= on then openButton:SetShown(on) end
    if not on and panel and panel:IsShown() then panel:Hide() end
  end
end

local reportedError
local function UpdateButtonVisibility()
  -- the button comes first and every other step is isolated, so an error in one of them can never leave it hidden
  EnsureButton()
  local ok1, e1 = pcall(KeepCategoryScroll)
  local ok2, e2 = pcall(UpdateNotice)
  if panel and panel:IsShown() then pcall(RefreshPanel) end   -- the sort button's wording depends on the profession shown
  if not (ok1 and ok2) and not reportedError then
    reportedError = true
    print("AtlasLoot Forever Tweaks: internal error (shown once): " .. tostring(e1 or e2))
  end
end

-- ---------------------------------------------------------------- start up
local function CopyDefaults(dst, src)
  for k, v in pairs(src) do if dst[k] == nil then dst[k] = v end end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("SKILL_LINES_CHANGED")
ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
ev:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 == ADDON then
      AtlasLootForeverTweaksDB = AtlasLootForeverTweaksDB or {}
      db = AtlasLootForeverTweaksDB
      CopyDefaults(db, DEFAULTS)
      if db.infoVer ~= INFO_VERSION then db.info = {}; db.infoVer = INFO_VERSION end
      db.info = db.info or {}
      db.extra = db.extra or {}
      local IF = AtlasLoot.GUI.ItemFrame
      hooksecurefunc(IF, "Refresh", function() UpdateButtonVisibility(); FadeAll() end)
      hooksecurefunc(IF, "UpdateFilter", function() FadeAll(); UpdateNotice() end)
      hooksecurefunc(IF, "UpdateFilterItem", function(b) FadeButton(b) end)
      local prof = AtlasLoot.Button:GetType("Profession")
      hooksecurefunc(prof, "Refresh", function(b) Rename(b); Decorate(b); DecorateTrade(b); FadeButton(b) end)
      -- the trade rows are not real spells, so AtlasLoot's spell tooltip has nothing to show: build our own instead
      local origEnter = prof.OnEnter
      if origEnter then
        prof.OnEnter = function(b)
          local tr = b and b.SpellID and TRADE[b.SpellID]
          local tt = tr and AtlasLoot.Tooltip and AtlasLoot.Tooltip.GetTooltip and AtlasLoot.Tooltip.GetTooltip()
          if not tt then return origEnter(b) end
          tt:ClearLines()
          tt:SetOwner(b, "ANCHOR_RIGHT", -(b:GetWidth() * 0.5), 5)
          if b.IsExtraItemFrameButton or not b.ItemID then
            tt:AddLine(tr.quest, 1, 1, 1)
            tt:AddLine(tr.note)
          elseif tt.SetItemByID then
            tt:SetItemByID(b.ItemID)
          else
            tt:SetHyperlink("item:" .. b.ItemID)
          end
          tt:Show()
        end
      end
      local okDummy, dummy = pcall(AtlasLoot.Button.GetType, AtlasLoot.Button, "Dummy")
      if okDummy and dummy and dummy.Refresh then hooksecurefunc(dummy, "Refresh", DecorateVein) end
      local okItem, itemType = pcall(AtlasLoot.Button.GetType, AtlasLoot.Button, "Item")
      if okItem and itemType and itemType ~= prof and itemType.Refresh then hooksecurefunc(itemType, "Refresh", DecorateFishFood); hooksecurefunc(itemType, "Refresh", DecorateHerb) end
    elseif arg1 == MODULE then
      Setup()
    end
  elseif event == "PLAYER_LOGIN" then
    if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(MODULE) then Setup() end
    C_Timer.After(2, QueueRebuild)
    C_Timer.NewTicker(0.5, function() if AtlasLoot.GUI and AtlasLoot.GUI.frame and AtlasLoot.GUI.frame:IsShown() then EnsureButton() end end)
  elseif event == "SKILL_LINES_CHANGED" then
    QueueRebuild()
  elseif event == "GET_ITEM_INFO_RECEIVED" then
    if arg1 and wanted[arg1] and not db.info[arg1] then ItemInfo(arg1) end
    if arg1 and cookItems[arg1] then CookOf(arg1) end
    if dirty then dirty = false; QueueRebuild() end
  end
end)

SLASH_ALFTWEAKS1 = "/alt"
SlashCmdList["ALFTWEAKS"] = function(msg)
  msg = (msg or ""):lower()
  local cmd, arg = msg:match("^(%S*)%s*(%S*)")
  if cmd == "missing" then
    -- recipes whose created item the game client has no data for: AtlasLoot shows these as an empty slot
    local n, shown = 0, 0
    for _, st in pairs(state) do
      local seen = {}
      for _, ce in ipairs(st.cats) do
        for _, s in ipairs(ce.spells) do
          local row = SpellRow(s)
          local item = row and row[1]
          if item and not seen[s] then
            seen[s] = true
            if not GetItemInfoFn(item) then
              n = n + 1
              if shown < 30 then shown = shown + 1; print(("  %s - spell %d, item %d (%s)"):format(SpellName(s), s, item, st.key)) end
            end
          end
        end
      end
    end
    print(("AtlasLoot Forever Tweaks: %d recipe(s) whose item the client has no data for%s."):format(n, n > shown and (", first " .. shown .. " shown") or ""))
    if n > 0 then print("  (open a few crafting pages and try again first: item data can still be loading)") end
  elseif cmd == "cooking" then
    -- how each food was read: group, buff, level, and whether the game's own tooltip was available yet
    local st = state.Cooking
    if not st or not st.all then print("AtlasLoot Forever Tweaks: Cooking is not loaded yet."); return end
    local live, saved, none = 0, 0, {}
    for _, s in ipairs(st.all) do
      local row = SpellRow(s)
      local c = row and db.info[row[1]]
      if c and c.cook then live = live + 1
      elseif row and CookOf(row[1]) then saved = saved + 1
      else none[#none + 1] = SpellName(s) end
    end
    print(("AtlasLoot Forever Tweaks: %d foods read from the game's tooltips, %d from the saved copy, %d unread."):format(live, saved, #none))
    if #none > 0 then print("  unread: " .. table.concat(none, ", ")) end
  elseif cmd == "req" then
    -- what the "needs a profession" option sees for each item on the page: the tooltip line, or why there is none
    local f = AtlasLoot.GUI and AtlasLoot.GUI.ItemFrame and AtlasLoot.GUI.ItemFrame.frame
    local n = 0
    for i = 1, 30 do
      local b = f and f.ItemButtons[i]
      if b and b:IsShown() and b.ItemID then
        n = n + 1
        local data = C_TooltipInfo and C_TooltipInfo.GetItemByID and C_TooltipInfo.GetItemByID(b.ItemID)
        local reqs = {}
        for _, line in ipairs(data and data.lines or {}) do
          if TooltipUtil and TooltipUtil.SurfaceArgs then TooltipUtil.SurfaceArgs(line) end
          local l = line.leftText
          if l and (l:find("Requires", 1, true) or l:find("Engineering", 1, true) or l:find("Skill", 1, true)) then reqs[#reqs + 1] = ("[%s]"):format((l:gsub("|", "||"))) end
        end
        local c = db.info[b.ItemID]
        print(("  %d %s: req=%s lines=%d %s"):format(b.ItemID, (GetItemInfoFn(b.ItemID)) or "?", tostring(c and c.req), data and data.lines and #data.lines or 0, table.concat(reqs, " ")))
      end
    end
    print(("AtlasLoot Forever Tweaks: %d item(s) on this page."):format(n))
  elseif cmd == "reset" then
    wipe(db.info); print("AtlasLoot Forever Tweaks: item cache cleared."); QueueRebuild()
  else
    print("AtlasLoot Forever Tweaks: use the Tweaks button on a crafting page. /alt reset clears the item cache; /alt missing lists recipes with an empty slot; /alt cooking shows how the foods were read; /alt req shows what the profession option sees for this page.")
  end
end
