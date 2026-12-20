-- First Aid: skill-up ranges from Wowhead's WoW: Forever recipe list (see SkillData_Blacksmithing.lua for the format).
local _, ns = ...
ns = ns or {}
ns.SKILL = ns.SKILL or {}
ns.STATIC = ns.STATIC or {}
ns.MADE = ns.MADE or {}
local T = {
  [3275] = { 1, 30, 60, 30 },   -- Linen Bandage
  [3276] = { 40, 50, 100, 40 },   -- Heavy Linen Bandage
  [3277] = { 80, 80, 150, 80 },   -- Wool Bandage
  [3278] = { 115, 115, 185, 115 },   -- Heavy Wool Bandage
  [7928] = { 150, 150, 210, 150 },   -- Silk Bandage
  [7929] = { 180, 180, 240, 180 },   -- Heavy Silk Bandage
  [7934] = { 80, 80, 150, 80 },   -- Anti-Venom
  [7935] = { 130, 130, 200, 130 },   -- Strong Anti-Venom
  [10840] = { 210, 210, 270, 210 },   -- Mageweave Bandage
  [10841] = { 240, 240, 300, 240 },   -- Heavy Mageweave Bandage
  [18629] = { 260, 260, 320, 260 },   -- Runecloth Bandage
  [18630] = { 290, 290, 350, 290 },   -- Heavy Runecloth Bandage
  [23787] = { 300, 300, 360, 300 },   -- Powerful Anti-Venom
  [1230117] = { 20, 20, 20, 20 },   -- First Aid Kit
  [1244431] = { 1, 55, 95, 1 },   -- Minor Healing Potion
  [1244432] = { 55, 85, 125, 55 },   -- Lesser Healing Potion
  [1244433] = { 110, 135, 175, 110 },   -- Healing Potion
  [1244434] = { 175, 175, 215, 175 },   -- Greater Healing Potion
  [1244435] = { 230, 230, 270, 230 },   -- Superior Healing Potion
  [1244436] = { 290, 290, 330, 290 },   -- Major Healing Potion
  [1259341] = { 230, 230, 290, 230 },   -- Potent Anti-Venom
  [1259342] = { 90, 90, 160, 90 },   -- Simple Poultice
  [1259343] = { 160, 160, 220, 160 },   -- Clever Poultice
  [1259344] = { 225, 225, 285, 225 },   -- Superior Poultice
  [1259345] = { 295, 295, 355, 295 },   -- Powerful Poultice
  [1259347] = { 120, 120, 190, 120 },   -- Woolen Tourniquet
  [1259348] = { 220, 220, 280, 220 },   -- Leather Tourniquet
  [1259349] = { 280, 280, 340, 280 },   -- Surgical Tourniquet
  [1262996] = { 140, 140, 140, 140 },   -- Toxin Study
  [1263001] = { 300, 300, 300, 300 },   -- Plague Doctor's Laboratory
}
for k, v in pairs(T) do ns.SKILL[k] = v end

-- number made per craft where AtlasLoot has a different number
for _, s in ipairs({ 23787, 1259341, 1259343, 1259344, 1259345 }) do ns.MADE[s] = 3 end

-- recipes AtlasLoot has no data for
ns.STATIC.FirstAid = ns.STATIC.FirstAid or {}
for _, x in ipairs({
  { spell = 1230117, item = 279968, skill = { 20, 20, 20 }, reagents = { 1251, 159 }, counts = { 3, 1 } },             -- First Aid Kit
  { spell = 1259347, item = 255720, skill = { 120, 120, 190 }, reagents = { 2592, 2321 }, counts = { 2, 2 } },         -- Woolen Tourniquet
  { spell = 1259342, item = 255716, skill = { 90, 90, 160 }, reagents = { 3174, 2678, 2723 }, counts = { 1, 1, 1 }, made = 3 },   -- Simple Poultice
}) do table.insert(ns.STATIC.FirstAid, x) end

-- paper recipes AtlasLoot has no entry for: [item] = { profession id, skill, spell }
ns.EXTRAPATTERNS = ns.EXTRAPATTERNS or {}
for item, p in pairs({
  [255723] = { 1, 155, 1244434 }, [255724] = { 1, 140, 1259343 }, [255725] = { 1, 215, 1244435 }, [255726] = { 1, 200, 1259348 },
  [255727] = { 1, 210, 1259344 }, [255728] = { 1, 215, 1259341 }, [255729] = { 1, 275, 1244436 }, [255730] = { 1, 265, 1259349 },
  [255731] = { 1, 280, 1259345 }, [273105] = { 1, 140, 1262996 }, [273118] = { 1, 300, 1263001 },
}) do ns.EXTRAPATTERNS[item] = p end
