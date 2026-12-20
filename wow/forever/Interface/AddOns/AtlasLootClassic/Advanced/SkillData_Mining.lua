-- Mining: skill ranges, the camp features, and the veins and deposits (what each can give), from Wowhead's WoW: Forever pages
-- and notes from the player (the variants of a vein - ooze covered, amber chunks, the Horde-only caves - give what the plain one gives).
-- Ranges of the veins come from Wowhead's Mining overview (orange, yellow, green, grey; a vein with fewer numbers has the rest
-- above the skill cap). What a vein gives is every drop seen on its pages (the junk a node sometimes holds is left out).
local _, ns = ...
ns = ns or {}
ns.SKILL = ns.SKILL or {}
ns.STATIC = ns.STATIC or {}
ns.EXTRAPATTERNS = ns.EXTRAPATTERNS or {}

ns.SKILL[22967] = { 0, 310, 320, 310 }   -- Smelt Elementium
ns.SKILL[1306126] = { 300, 300, 315, 300 }   -- Smelt Heavy Thorium
ns.SKILL[1249637] = { 275, 275, 275, 275 }   -- Smelt Azerothium
ns.SKILL[16153] = { 250, 250, 250, 250 }   -- Smelt Thorium
ns.SKILL[10098] = { 230, 230, 230, 230 }   -- Smelt Truesilver
ns.SKILL[14891] = { 0, 230, 230, 230 }   -- Smelt Dark Iron
ns.SKILL[10097] = { 175, 175, 175, 175 }   -- Smelt Mithril
ns.SKILL[3308] = { 155, 170, 185, 155 }   -- Smelt Gold
ns.SKILL[3569] = { 165, 165, 165, 165 }   -- Smelt Steel
ns.SKILL[3307] = { 125, 130, 140, 125 }   -- Smelt Iron
ns.SKILL[2658] = { 75, 100, 125, 75 }   -- Smelt Silver
ns.SKILL[2659] = { 65, 65, 115, 65 }   -- Smelt Bronze
ns.SKILL[3304] = { 0, 65, 75, 65, 65 }   -- Smelt Tin
ns.SKILL[2657] = { 0, 25, 70, 25 }   -- Smelt Copper
ns.SKILL[1230161] = { 20, 20, 20, 20 }   -- Lodestone
ns.SKILL[1262975] = { 140, 140, 140, 140 }   -- Rock Garden
ns.SKILL[1263071] = { 300, 300, 300, 300 }   -- Molten Foundry

ns.STATIC.Mining = ns.STATIC.Mining or {}
for _, x in ipairs({
  { spell = 1306126, item = 251291, skill = { 300, 300, 315 }, reagents = { 248815 }, counts = { 1 } },   -- Smelt Heavy Thorium
  { spell = 1249637, item = 249726, skill = { 275, 275, 275 }, reagents = { 249426, 3857 }, counts = { 2, 1 } },   -- Smelt Azerothium
  { spell = 1230161, item = 279960, skill = { 20, 20, 20 }, reagents = { 2835, 2840 }, counts = { 1, 1 } },   -- Lodestone
  { spell = 1262975, item = 279948, skill = { 140, 140, 140 }, reagents = { 2838, 2772, 2842 }, counts = { 2, 1, 1 } },   -- Rock Garden
  { spell = 1263071, item = 279952, skill = { 300, 300, 300 }, reagents = { 12359, 12365, 6037 }, counts = { 5, 2, 1 } },   -- Molten Foundry
}) do table.insert(ns.STATIC.Mining, x) end

-- paper recipes: [item] = { profession id, skill, spell }
ns.EXTRAPATTERNS[273097] = { 7, 140, 1262975 }   -- Blueprint: Rock Garden (Relic Guardian)
ns.EXTRAPATTERNS[273122] = { 7, 300, 1263071 }   -- Blueprint: Molten Foundry (item id from warcraft.wiki.gg; Wowhead's page was not saved)

-- new smelts go in by skill, highest first, with the ones AtlasLoot has
ns.SMELT_ADD = { 1306126, 1249637 }
ns.CAMP_SPELLS = { 1263071, 1262975, 1230161 }   -- Molten Foundry, Rock Garden, Lodestone (highest first)

-- Veins and deposits. Each entry: slot, name, ore (its icon), range (orange, yellow, green, grey), quest (only for quests, but
-- minable at any time with the skill), loot = { ore (ore and stone), scarce, gems, other }. A variant sits on the right of its
-- plain vein (ooze covered veins and amber chunks) with the same range and drops. The icon is the ore's own until
-- ns.VEIN_ICON[name] gives a texture path (the artist's pictures).
ns.VEIN_ICON = {}   -- e.g. ns.VEIN_ICON["Copper Vein"] = "Interface\\AddOns\\AtlasLootForeverTweaks\\Icons\\copper_vein"
-- gems, best first when the client does not know their item level yet; the three on top win a tie in item level
ns.GEM_FIRST = { 248819, 248820, 12363 }   -- Fel Crystal, Torbernite, Arcane Crystal
ns.GEM_ORDER = { 248819, 248820, 12363, 12800, 12364, 12361, 12799, 11754, 11382, 7910, 7909, 3864, 1529, 1705, 1206, 1210, 818, 774, 9262 }
ns.VEINS = {
  { slot = 1, name = "Heavy Thorium Vein", ore = 248815, range = { 300 }, loot = { ore = { 10620, 248815, 12365 }, scarce = { 249426 }, gems = { 12361, 12364, 12799, 12800, 248819, 248820 }, other = {  } } },
  { slot = 2, name = "Rich Thorium Vein", ore = 10620, range = { 275 }, loot = { ore = { 10620, 12365 }, scarce = { 249426 }, gems = { 7910, 12361, 12363, 12364, 12799, 12800 }, other = {  } } },
  { slot = 17, name = "Ooze Covered Rich Thorium Vein", ore = 10620, range = { 275 }, loot = { ore = { 10620, 12365 }, scarce = { 249426 }, gems = { 7910, 12361, 12363, 12364, 12799, 12800 }, other = {  } } },
  { slot = 3, name = "Small Thorium Vein", ore = 10620, range = { 245, 270 }, loot = { ore = { 10620, 12365 }, scarce = { 249426 }, gems = { 7910, 12361, 12364, 12799, 12800, 9262 }, other = {  } } },
  { slot = 18, name = "Ooze Covered Thorium Vein", ore = 10620, range = { 245, 270 }, loot = { ore = { 10620, 12365 }, scarce = { 249426 }, gems = { 7910, 12361, 12364, 12799, 12800, 9262 }, other = {  } } },
  { slot = 4, name = "Dark Iron Deposit", ore = 11370, range = { 230, 255, 275, 295 }, loot = { ore = { 11370 }, scarce = { 249426 }, gems = { 9262, 11382, 11754 }, other = {  } } },
  { slot = 5, name = "Truesilver Deposit", ore = 7911, range = { 230, 255, 275, 295 }, loot = { ore = { 7911 }, scarce = { 249426 }, gems = { 3864, 7909, 7910 }, other = {  } } },
  { slot = 20, name = "Ooze Covered Truesilver Deposit", ore = 7911, range = { 230, 255, 275, 295 }, loot = { ore = { 7911 }, scarce = { 249426 }, gems = { 3864, 7909, 7910 }, other = {  } } },
  { slot = 6, name = "Mithril Deposit", ore = 3858, range = { 175, 200, 240, 275 }, loot = { ore = { 3858, 7912 }, scarce = { 249425 }, gems = { 3864, 7909, 7910, 9262 }, other = {  } } },
  { slot = 21, name = "Ooze Covered Mithril Deposit", ore = 3858, range = { 175, 200, 240, 275 }, loot = { ore = { 3858, 7912 }, scarce = { 249425 }, gems = { 3864, 7909, 7910, 9262 }, other = {  } } },
  { slot = 7, name = "Gold Vein", ore = 2776, range = { 155, 180, 220, 255 }, loot = { ore = { 2776 }, scarce = { 249425 }, gems = { 1529, 1705, 3864, 7909, 7910 }, other = {  } } },
  { slot = 22, name = "Ooze Covered Gold Vein", ore = 2776, range = { 155, 180, 220, 255 }, loot = { ore = { 2776 }, scarce = { 249425 }, gems = { 1529, 1705, 3864, 7909, 7910 }, other = {  } } },
  { slot = 8, name = "Iron Deposit", ore = 2772, range = { 125, 150, 190, 225 }, loot = { ore = { 2772, 2838 }, scarce = { 249391 }, gems = { 1529, 1705, 3864, 7909 }, other = {  } } },
  { slot = 9, name = "Silver Vein", ore = 2775, range = { 75, 100, 140, 175 }, loot = { ore = { 2775 }, scarce = { 249391 }, gems = { 1210, 1206, 1705 }, other = {  } } },
  { slot = 24, name = "Ooze Covered Silver Vein", ore = 2775, range = { 75, 100, 140, 175 }, loot = { ore = { 2775 }, scarce = { 249391 }, gems = { 1210, 1206, 1705 }, other = {  } } },
  { slot = 10, name = "Tin Vein", ore = 2771, range = { 65, 90, 130, 165 }, loot = { ore = { 2771, 2836 }, scarce = { 249391 }, gems = { 1210, 1206, 1529, 1705 }, other = {  } } },
  { slot = 11, name = "Copper Vein", ore = 2770, range = { 1, 25, 65, 100 }, loot = { ore = { 2770, 2835 }, scarce = { 249391 }, gems = { 774, 818, 1210 }, other = {  } } },
  { slot = 26, name = "Large Chunk of Amber", ore = 2770, range = { 1, 25, 65, 100 }, loot = { ore = { 2770, 2835 }, scarce = { 249391 }, gems = { 774, 818, 1210 }, other = { 779, 275842, 275843, 4877, 7096 } } },
  { slot = 12, name = "Poor Copper Vein", ore = 2770, range = { 1 }, loot = { ore = { 2770, 2835 }, scarce = {  }, gems = {  }, other = {  } } },
  { slot = 27, name = "Chunk of Amber", ore = 2770, range = { 1 }, loot = { ore = { 2770, 2835 }, scarce = {  }, gems = {  }, other = { 779, 275842, 275843, 4877, 7096 } } },
  { slot = 28, name = "Indurium Mineral Vein", ore = 5833, range = { 150 }, quest = true, loot = { ore = { 5833 }, scarce = {  }, gems = {  }, other = {  } } },
  { slot = 29, name = "Lesser Bloodstone Deposit", ore = 4278, range = { 75 }, quest = true, loot = { ore = { 4278 }, scarce = {  }, gems = {  }, other = {  } } },
  { slot = 30, name = "Incendicite Mineral Vein", ore = 3340, range = { 65 }, quest = true, loot = { ore = { 3340 }, scarce = { 249391 }, gems = {  }, other = {  } } },
}
