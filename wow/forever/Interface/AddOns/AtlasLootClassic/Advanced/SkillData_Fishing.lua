-- Fishing: the campsite recipes (Fish Bowl, Fishing Rack, Fishing Hut) and the Fishing gloves enchant, from Wowhead's WoW: Forever pages.
local _, ns = ...
ns = ns or {}
ns.SKILL = ns.SKILL or {}
ns.STATIC = ns.STATIC or {}
ns.REAGENTS = ns.REAGENTS or {}

ns.SKILL[1229745] = { 20, 20, 20, 20 }      -- Fish Bowl
ns.SKILL[1262990] = { 140, 140, 140, 140 }  -- Fishing Rack
ns.SKILL[1262998] = { 300, 300, 300, 300 }  -- Fishing Hut
ns.SKILL[13620] = { 145, 170, 210, 145 }    -- Enchant Gloves - Fishing
ns.REAGENTS[13620] = { { 11083, 6370 }, { 1, 1 } }   -- Wowhead: one of each (AtlasLoot has 3 of the second)

ns.STATIC.Fishing = ns.STATIC.Fishing or {}
for _, x in ipairs({
  { spell = 1229745, item = 279967, skill = { 20, 20, 20 }, reagents = { 6291, 3371 }, counts = { 1, 1 } },                  -- Fish Bowl
  { spell = 1262990, item = 279965, skill = { 140, 140, 140 }, reagents = { 4470, 8925, 8365 }, counts = { 2, 1, 2 } },      -- Fishing Rack
  { spell = 1262998, item = 279966, skill = { 300, 300, 300 }, reagents = { 4470, 14048, 273295 }, counts = { 5, 2, 1 } },   -- Fishing Hut
}) do table.insert(ns.STATIC.Fishing, x) end

-- paper recipes: [item] = { profession id, skill, spell }
ns.EXTRAPATTERNS = ns.EXTRAPATTERNS or {}
ns.EXTRAPATTERNS[273141] = { 11, 140, 1262990 }   -- Blueprint: Fishing Rack
ns.EXTRAPATTERNS[273119] = { 11, 300, 1262998 }   -- Blueprint: Fishing Hut
