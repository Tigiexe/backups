-- Herbalism: the campsite recipes (Incense Candle, Greenhouse, Seed Hybridizer), from Wowhead's WoW: Forever pages.
local _, ns = ...
ns = ns or {}
ns.SKILL = ns.SKILL or {}
ns.STATIC = ns.STATIC or {}

ns.SKILL[1229705] = { 20, 20, 20, 20 }      -- Incense Candle
ns.SKILL[1262980] = { 140, 140, 140, 140 }  -- Greenhouse
ns.SKILL[1263070] = { 300, 300, 300, 300 }  -- Seed Hybridizer

ns.STATIC.Herbalism = ns.STATIC.Herbalism or {}
for _, x in ipairs({
  { spell = 1229705, item = 279962, skill = { 20, 20, 20 }, reagents = { 2447, 765 }, counts = { 1, 1 } },              -- Incense Candle: Peacebloom, Silverleaf
  { spell = 1262980, item = 279964, skill = { 140, 140, 140 }, reagents = { 4470, 8836, 8831 }, counts = { 2, 1, 1 } }, -- Greenhouse: Simple Wood, Arthas' Tears, Purple Lotus
  { spell = 1263070, item = 279947, skill = { 300, 300, 300 }, reagents = { 13465, 8925, 14047 }, counts = { 4, 1, 2 } }, -- Seed Hybridizer: Mountain Silversage, Crystal Vial, Runecloth
}) do table.insert(ns.STATIC.Herbalism, x) end

-- paper recipes: [item] = { profession id, skill, spell }
ns.EXTRAPATTERNS = ns.EXTRAPATTERNS or {}
ns.EXTRAPATTERNS[273106] = { 5, 140, 1262980 }   -- Blueprint: Greenhouse (Shadetooth)
ns.EXTRAPATTERNS[273120] = { 5, 300, 1263070 }   -- Blueprint: Seed Hybridizer (Tendris Warpwood)

-- Bonus loot picked from each herb (Wowhead's gathering data): seeds, plus Frilled Lichen / Rosecap / Stranglevine by tier,
-- plus Death Lotus from the 300 herbs. { herb = { bonus items } }
local CS, US, UN, SC = 268415, 268416, 268417, 268418   -- Commonplace, Uncommon, Unusual, Scarce Herb Seeds
local SV, RC, FL, DL = 249274, 249424, 249399, 248822   -- Stranglevine, Rosecap, Frilled Lichen, Death Lotus
ns.HERB_BONUS = {
  [765] = { CS }, [2447] = { CS },                                   -- Silverleaf, Peacebloom
  [2449] = { CS, FL },                                               -- Earthroot
  [785] = { US, FL, 2452 }, [2450] = { US, FL, 2452 }, [2453] = { US, FL }, [3355] = { US, FL },
  [3356] = { US, FL }, [3369] = { US, FL }, [3820] = { US, FL },     -- Mageroyal .. Stranglekelp (Briarthorn also Swiftthistle)
  [3357] = { UN, RC }, [3818] = { UN, RC }, [3358] = { UN, RC }, [3819] = { UN, RC },
  [3821] = { SC, RC }, [4625] = { SC, RC }, [8836] = { SC, RC }, [8831] = { SC, RC, 8153 },   -- Purple Lotus also Wildvine
  [8838] = { SC, SV }, [8839] = { SC, SV }, [8845] = { SC, SV }, [8846] = { SC, SV }, [13464] = { SC, SV },
  [13463] = { SC, SV }, [13466] = { SC, SV }, [13467] = { SC, SV },
  [13465] = { SC, SV, DL },                                          -- Mountain Silversage
  [13468] = { SV },                                                  -- Black Lotus
  [248821] = { SV, DL }, [248823] = { SV, DL },                      -- Demonsage, Marefoil
}
-- herbs by pick level, highest first (the order of the "Picked from..." windows)
ns.HERB_ORDER = { 248823, 248821, 13468, 13467, 13466, 13465, 13463, 13464, 8846, 8845, 8839, 8838, 8836, 8831, 4625, 3819, 3358,
  3821, 3818, 3357, 3356, 3369, 3355, 2453, 3820, 2450, 785, 2449, 765, 2447 }
-- items that only come as bonus loot, in the order they are listed
ns.HERB_LOOT = { CS, US, UN, SC, FL, RC, SV, DL, 8153, 2452 }

-- pick skill of each herb: { orange, yellow, green, grey } from Wowhead's Forever gathering table. Marefoil and Demonsage are
-- not known yet. Bonus-only items have none (they depend on the herb that was picked).
ns.HERB_SKILL = {
  [2447] = { 1, 25, 65, 100 }, [765] = { 1, 25, 65, 100 }, [2449] = { 15, 40, 80, 115 }, [785] = { 50, 75, 115, 150 },
  [2450] = { 70, 95, 135, 170 }, [3820] = { 85, 110, 150, 185 }, [2453] = { 100, 125, 165, 200 }, [3355] = { 115, 140, 180, 215 },
  [3369] = { 120, 145, 185, 220 }, [3356] = { 125, 150, 190, 225 }, [3357] = { 150, 175, 215, 250 }, [3818] = { 160, 185, 225, 260 },
  [3821] = { 170, 195, 235, 270 }, [3358] = { 185, 210, 250, 285 }, [3819] = { 195, 220, 260, 295 }, [4625] = { 205, 230, 270, 305 },
  [8831] = { 210, 235, 275, 310 }, [19726] = { 210, 235, 275, 310 }, [8836] = { 220, 245, 285, 320 }, [8838] = { 230, 255, 295, 330 },
  [8839] = { 235, 260, 300, 335 }, [8845] = { 245, 270, 310, 345 }, [8846] = { 250, 275, 315, 350 }, [13464] = { 260, 285, 325, 360 },
  [13463] = { 270, 295, 335, 370 }, [13465] = { 280, 305, 345, 380 }, [13466] = { 285, 310, 350, 385 }, [13467] = { 290, 315, 355, 390 },
  [13468] = { 300, 325, 365, 400 },
}
