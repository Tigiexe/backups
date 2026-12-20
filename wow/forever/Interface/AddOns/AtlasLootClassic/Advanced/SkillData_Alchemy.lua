-- Alchemy: skill-up ranges, materials and extra recipes from Wowhead's WoW: Forever pages.
-- SKILL: [spellID] = { orange, yellow, grey, required skill [, green to show] } (see SkillData_Blacksmithing.lua).
-- Wowhead shows no orange for some recipes: Minor Arcane Elixir, Elixir of Minor Force and Elixir of Minor Defense start at 1,
-- Minor Discolored Healing Potion at 1 too (a quest NPC trains it at skill 1), the other Discolored potions take the orange
-- of the Healing Potion of the same tier, and the rest start at their yellow number.
local _, ns = ...
ns = ns or {}
ns.SKILL = ns.SKILL or {}
ns.STATIC = ns.STATIC or {}
ns.REAGENTS = ns.REAGENTS or {}
ns.MADE = ns.MADE or {}
ns.EXTRAPATTERNS = ns.EXTRAPATTERNS or {}
local T = {
  [2329] = { 15, 55, 95, 15 },   -- Elixir of Minor Strength
  [2331] = { 25, 65, 105, 25 },   -- Minor Mana Potion
  [2332] = { 40, 70, 110, 40 },   -- Minor Rejuvenation Potion
  [2333] = { 140, 165, 205, 140 },   -- Elixir of Lesser Agility
  [2334] = { 50, 80, 120, 50 },   -- Elixir of Minor Fortitude
  [2335] = { 60, 90, 130, 60 },   -- Swiftness Potion
  [3170] = { 15, 60, 100, 15 },   -- Minor Troll's Blood Elixir
  [3171] = { 90, 120, 160, 90 },   -- Elixir of Wisdom
  [3172] = { 110, 135, 175, 110 },   -- Minor Magic Resistance Potion
  [3173] = { 120, 145, 185, 120 },   -- Lesser Mana Potion
  [3174] = { 120, 145, 185, 120 },   -- Potion of Poison Cleansing
  [3175] = { 250, 275, 315, 250 },   -- Limited Invulnerability Potion
  [3176] = { 125, 150, 190, 125 },   -- Lesser Troll's Blood Elixir
  [3177] = { 130, 155, 195, 130 },   -- Elixir of Lesser Defense
  [3188] = { 150, 175, 215, 150 },   -- Elixir of Ogre Strength
  [3230] = { 50, 80, 120, 50 },   -- Elixir of Minor Agility
  [3448] = { 165, 185, 225, 165 },   -- Lesser Invisibility Potion
  [3449] = { 165, 190, 230, 165 },   -- Shadow Oil
  [3450] = { 175, 195, 235, 175 },   -- Elixir of Lesser Fortitude
  [3451] = { 180, 200, 240, 180 },   -- Troll's Blood Elixir
  [3452] = { 160, 180, 220, 160 },   -- Mana Potion
  [3453] = { 195, 215, 255, 195 },   -- Draught of Detect Lesser Invisibility
  [3454] = { 200, 220, 260, 200 },   -- Frost Oil
  [4508] = { 1, 55, 95, 50 },   -- Minor Discolored Healing Potion
  [4942] = { 215, 230, 270, 215 },   -- Lesser Stoneshield Potion
  [6617] = { 60, 90, 130, 60 },   -- Rage Potion
  [6618] = { 175, 195, 235, 175 },   -- Great Rage Potion
  [6624] = { 150, 175, 215, 150 },   -- Free Action Potion
  [7179] = { 90, 120, 160, 90 },   -- Draught of Water Breathing
  [7183] = { 1, 55, 95, 55 },   -- Elixir of Minor Defense
  [7255] = { 100, 130, 170, 100 },   -- Holy Protection Potion
  [7256] = { 135, 160, 200, 135 },   -- Shadow Protection Potion
  [7257] = { 165, 210, 250, 165 },   -- Fire Protection Potion
  [7258] = { 190, 205, 245, 190 },   -- Frost Protection Potion
  [7259] = { 190, 210, 250, 190 },   -- Nature Protection Potion
  [7836] = { 80, 80, 100, 80 },   -- Blackmouth Oil
  [7837] = { 130, 150, 170, 130 },   -- Fire Oil
  [7841] = { 100, 130, 170, 100 },   -- Swim Speed Potion
  [7845] = { 140, 165, 205, 140 },   -- Elixir of Fire Power
  [8240] = { 90, 120, 160, 90 },   -- Elixir of Giant Growth
  [11447] = { 180, 200, 240, 180 },   -- Draught of Water Walking
  [11448] = { 205, 220, 260, 205 },   -- Greater Mana Potion
  [11449] = { 185, 205, 245, 185 },   -- Elixir of Agility
  [11450] = { 195, 215, 255, 195 },   -- Elixir of Defense
  [11451] = { 205, 220, 260, 205 },   -- Oil of Immolation
  [11452] = { 215, 225, 265, 225 },   -- Restorative Potion
  [11453] = { 210, 225, 265, 210 },   -- Magic Resistance Potion
  [11456] = { 210, 225, 265, 210 },   -- Goblin Rocket Fuel
  [11458] = { 225, 225, 250, 225 },   -- Wildvine Potion
  [11459] = { 225, 240, 280, 225 },   -- Philosopher's Stone
  [11460] = { 230, 245, 285, 230 },   -- Draught of Detect Undead
  [11461] = { 235, 250, 290, 235 },   -- Arcane Elixir
  [11464] = { 235, 250, 290, 235 },   -- Invisibility Potion
  [11465] = { 235, 250, 290, 235 },   -- Elixir of Greater Intellect
  [11466] = { 240, 255, 295, 240 },   -- Gift of Arthas
  [11467] = { 240, 255, 295, 240 },   -- Elixir of Greater Agility
  [11468] = { 240, 255, 295, 240 },   -- Draught of Dream Vision
  [11472] = { 245, 260, 300, 245 },   -- Elixir of Greater Strength
  [11473] = { 245, 260, 300, 245 },   -- Ghost Dye
  [11476] = { 250, 265, 305, 250 },   -- Elixir of Shadow Power
  [11477] = { 250, 265, 305, 250 },   -- Potion of Demon Slaying
  [11478] = { 250, 265, 305, 250 },   -- Draught of Detect Demon
  [11479] = { 225, 240, 280, 225 },   -- Transmute: Iron to Gold
  [11480] = { 225, 240, 280, 225 },   -- Transmute: Mithril to Truesilver
  [12609] = { 200, 220, 260, 200 },   -- Catseye Draught
  [15833] = { 230, 245, 285, 230 },   -- Dreamless Sleep Potion
  [17187] = { 275, 275, 290, 275 },   -- Transmute: Arcanite
  [17551] = { 250, 250, 260, 250 },   -- Stonescale Oil
  [17552] = { 255, 270, 310, 255 },   -- Mighty Rage Potion
  [17553] = { 260, 275, 315, 260 },   -- Superior Mana Potion
  [17554] = { 265, 280, 320, 265 },   -- Elixir of Greater Defense
  [17555] = { 270, 285, 325, 270 },   -- Elixir of the Sages
  [17557] = { 275, 290, 330, 275 },   -- Elixir of Brute Force
  [17559] = { 275, 275, 290, 275 },   -- Transmute: Air to Fire
  [17560] = { 275, 275, 290, 275 },   -- Transmute: Fire to Earth
  [17561] = { 275, 275, 290, 275 },   -- Transmute: Earth to Water
  [17562] = { 275, 275, 290, 275 },   -- Transmute: Water to Air
  [17563] = { 275, 275, 290, 275 },   -- Transmute: Undeath to Water
  [17564] = { 275, 275, 290, 275 },   -- Transmute: Water to Undeath
  [17565] = { 275, 275, 290, 275 },   -- Transmute: Life to Earth
  [17566] = { 275, 275, 290, 275 },   -- Transmute: Earth to Life
  [17570] = { 280, 295, 335, 280 },   -- Greater Stoneshield Potion
  [17571] = { 280, 295, 335, 280 },   -- Elixir of the Mongoose
  [17572] = { 285, 300, 340, 285 },   -- Purification Potion
  [17573] = { 285, 300, 340, 285 },   -- Greater Arcane Elixir
  [17574] = { 290, 305, 345, 290 },   -- Greater Fire Protection Potion
  [17575] = { 290, 305, 345, 290 },   -- Greater Frost Protection Potion
  [17576] = { 290, 305, 345, 290 },   -- Greater Nature Protection Potion
  [17577] = { 290, 305, 345, 290 },   -- Greater Arcane Protection Potion
  [17578] = { 290, 305, 345, 290 },   -- Greater Shadow Protection Potion
  [17580] = { 295, 310, 350, 295 },   -- Major Mana Potion
  [17632] = { 300, 315, 330, 300 },   -- Alchemist's Stone
  [17634] = { 300, 315, 330, 300 },   -- Flask of Petrification
  [17635] = { 300, 315, 330, 300 },   -- Flask of the Titans
  [17636] = { 300, 315, 330, 300 },   -- Flask of Distilled Wisdom
  [17637] = { 300, 315, 330, 300 },   -- Flask of Supreme Power
  [17638] = { 300, 315, 330, 300 },   -- Flask of Chromatic Resistance
  [21923] = { 190, 210, 250, 190 },   -- Elixir of Frost Power
  [22732] = { 300, 310, 330, 300 },   -- Major Rejuvenation Potion
  [22808] = { 215, 230, 270, 215 },   -- Draught of Greater Water Breathing
  [24266] = { 300, 315, 330, 315 },   -- Gurubashi Mojo Madness
  [24365] = { 275, 290, 330, 275 },   -- Mageblood Elixir
  [24366] = { 275, 290, 330, 275 },   -- Greater Dreamless Sleep Potion
  [24367] = { 285, 300, 340, 285 },   -- Living Action Potion
  [24368] = { 290, 305, 345, 290 },   -- Major Troll's Blood Elixir
  [25146] = { 300, 301, 310, 300 },   -- Transmute: Elemental Fire
  [26277] = { 250, 265, 305, 250 },   -- Elixir of Holy Power
  [1230564] = { 20, 20, 20, 20 },   -- Mana Well
  [1231583] = { 250, 290, 330, 250 },   -- Major Discolored Healing Potion
  [1244421] = { 250, 260, 270, 250 },   -- Distilled Firewater
  [1244645] = { 80, 85, 125, 85 },   -- Lesser Discolored Healing Potion
  [1244646] = { 110, 135, 175, 135 },   -- Discolored Healing Potion
  [1244647] = { 155, 175, 215, 175 },   -- Greater Discolored Healing Potion
  [1244648] = { 215, 230, 270, 230 },   -- Superior Discolored Healing Potion
  [1245246] = { 1, 10, 15, 10 },   -- Minor Arcane Elixir
  [1245250] = { 1, 10, 15, 10 },   -- Elixir of Minor Force
  [1249630] = { 40, 50, 90, 40 },   -- Cerulean Dye
  [1249631] = { 120, 130, 155, 120 },   -- Magenta Dye
  [1249632] = { 215, 230, 270, 215 },   -- Viridian Dye
  [1249633] = { 40, 50, 90, 40 },   -- Sulfuric Acid
  [1250775] = { 205, 205, 210, 205 },   -- Revealing Draught
  [1250776] = { 195, 200, 205, 195 },   -- Potion of Predatory Senses
  [1250777] = { 275, 280, 285, 275 },   -- Elixir of Cunning
  [1250778] = { 250, 255, 260, 250 },   -- Elixir of the Phalanx
  [1250779] = { 45, 50, 55, 45 },   -- Minor Cleric's Elixir
  [1250780] = { 95, 100, 105, 95 },   -- Lesser Cleric's Elixir
  [1250781] = { 145, 150, 155, 145 },   -- Cleric's Elixir
  [1250782] = { 195, 200, 205, 195 },   -- Greater Cleric's Elixir
  [1250783] = { 150, 155, 160, 150 },   -- Elixir of Fortitude
  [1250784] = { 200, 205, 210, 200 },   -- Elixir of Greater Fortitude
  [1250785] = { 285, 290, 295, 285 },   -- Elixir of Wicked Regeneration
  [1250786] = { 280, 285, 290, 280 },   -- Elixir of the Owl
  [1250787] = { 275, 280, 285, 275 },   -- Elixir of Sages
  [1250788] = { 25, 30, 35, 25 },   -- Minor Mageblood Elixir
  [1250789] = { 75, 80, 85, 75 },   -- Lesser Mageblood Elixir
  [1250790] = { 175, 180, 185, 175 },   -- Greater Mageblood Elixir
  [1250791] = { 120, 125, 130, 120 },   -- Lesser Arcane Elixir
  [1250792] = { 285, 290, 295, 285 },   -- Elixir of Nature Power
  [1250793] = { 15, 20, 25, 15 },   -- Elixir of Minor Spirit
  [1250794] = { 65, 70, 75, 65 },   -- Elixir of Lesser Spirit
  [1250795] = { 115, 120, 125, 115 },   -- Elixir of Spirit
  [1250796] = { 165, 170, 175, 165 },   -- Elixir of Greater Spirit
  [1250797] = { 275, 280, 285, 275 },   -- Elixir of the Whale
  [1250798] = { 150, 155, 160, 150 },   -- Elixir of Strength
  [1250799] = { 275, 280, 285, 275 },   -- Elixir of Ferocity
  [1250800] = { 300, 305, 310, 300 },   -- Elixir of the Grizzly
  [1250801] = { 95, 100, 105, 95 },   -- Elixir of Lesser Intellect
  [1250802] = { 135, 140, 145, 135 },   -- Elixir of Intellect
  [1251729] = { 35, 40, 45, 35 },   -- Minor Spellblasting Potion
  [1251730] = { 85, 90, 95, 85 },   -- Lesser Spellblasting Potion
  [1251731] = { 135, 140, 145, 135 },   -- Spellblasting Potion
  [1251732] = { 185, 190, 195, 185 },   -- Greater Spellblasting Potion
  [1251733] = { 235, 240, 245, 235 },   -- Superior Spellblasting Potion
  [1251734] = { 285, 290, 295, 285 },   -- Major Spellblasting Potion
  [1251735] = { 40, 45, 50, 40 },   -- Minor Frenzy Potion
  [1251736] = { 90, 95, 100, 90 },   -- Lesser Frenzy Potion
  [1251737] = { 140, 145, 150, 140 },   -- Frenzy Potion
  [1251738] = { 190, 195, 200, 190 },   -- Greater Frenzy Potion
  [1251739] = { 240, 245, 250, 240 },   -- Superior Frenzy Potion
  [1251740] = { 290, 295, 300, 290 },   -- Major Frenzy Potion
  [1251741] = { 30, 35, 40, 30 },   -- Minor Mender's Potion
  [1251742] = { 80, 85, 90, 80 },   -- Lesser Mender's Potion
  [1251743] = { 130, 135, 140, 130 },   -- Mender's Potion
  [1251744] = { 180, 185, 190, 180 },   -- Greater Mender's Potion
  [1251745] = { 230, 235, 240, 230 },   -- Superior Mender's Potion
  [1251747] = { 280, 285, 290, 280 },   -- Major Mender's Potion
  [1251748] = { 275, 280, 285, 275 },   -- Potion of Venomous Blood
  [1251749] = { 265, 270, 275, 265 },   -- Caustic Smog Potion
  [1251751] = { 245, 250, 255, 245 },   -- Dragonfire Potion
  [1251752] = { 280, 285, 290, 280 },   -- Potion of Elemental Purging
  [1251753] = { 280, 285, 290, 280 },   -- Potion of Beast Slaying
  [1263005] = { 140, 140, 140, 140 },   -- Fermenter
  [1263078] = { 300, 300, 300, 300 },   -- Alchemy Laboratory
  [1293559] = { 300, 320, 330, 300 },   -- Flask of Natural Accuracy
  [1293560] = { 300, 320, 330, 300 },   -- Flask of Natural Aggression
  [1293561] = { 300, 320, 330, 300 },   -- Flask of Natural Precision
  [1293562] = { 300, 320, 330, 300 },   -- Flask of Natural Swiftness
  [1317279] = { 275, 275, 290, 275 },   -- Transmute: Legionite
}
for k, v in pairs(T) do ns.SKILL[k] = v end

-- materials where Wowhead differs from AtlasLoot, and the number made
local R = {
  [2331] = { { 785, 2447, 3371 }, { 1, 1, 1 } },   -- Minor Mana Potion
  [4508] = { { 730, 2447, 3371 }, { 1, 1, 1 } },   -- Minor Discolored Healing Potion
  [7183] = { { 765, 2447, 3371 }, { 1, 1, 1 } },   -- Elixir of Minor Defense
}
for k, v in pairs(R) do ns.REAGENTS[k] = v end
local M = {
  [3449] = 2,   -- Shadow Oil
  [3454] = 2,   -- Frost Oil
  [7837] = 2,   -- Fire Oil
  [11456] = 2,   -- Goblin Rocket Fuel
  [11473] = 2,   -- Ghost Dye
  [17551] = 2,   -- Stonescale Oil
}
for k, v in pairs(M) do ns.MADE[k] = v end

-- recipes AtlasLoot has no list entry for
ns.STATIC.Alchemy = ns.STATIC.Alchemy or {}
for _, x in ipairs({
  { spell = 11447, item = 8827, skill = { 180, 200, 240 }, reagents = { 3357, 3372, 6370 }, counts = { 1, 1, 1 }, },   -- Draught of Water Walking
  { spell = 1230564, item = 279956, skill = { 20, 20, 20 }, reagents = { 2447, 3371 }, counts = { 1, 1 }, },   -- Mana Well
  { spell = 1231583, item = 241650, skill = { 250, 290, 330 }, reagents = { 730, 8925, 13466 }, counts = { 1, 1, 1 }, },   -- Major Discolored Healing Potion
  { spell = 1244421, item = 246948, skill = { 250, 260, 270 }, reagents = { 3372, 3819, 8846 }, counts = { 1, 4, 2 }, },   -- Distilled Firewater
  { spell = 1244645, item = 247239, skill = { 80, 85, 125 }, reagents = { 730, 2450, 3371 }, counts = { 1, 1, 1 }, },   -- Lesser Discolored Healing Potion
  { spell = 1244646, item = 247240, skill = { 110, 135, 175 }, reagents = { 730, 2453, 3372 }, counts = { 1, 1, 1 }, },   -- Discolored Healing Potion
  { spell = 1244647, item = 247241, skill = { 155, 175, 215 }, reagents = { 730, 3356, 3372 }, counts = { 1, 1, 1 }, },   -- Greater Discolored Healing Potion
  { spell = 1244648, item = 247242, skill = { 215, 230, 270 }, reagents = { 730, 8838, 8925 }, counts = { 1, 1, 1 }, },   -- Superior Discolored Healing Potion
  { spell = 1245246, item = 247754, skill = { 1, 10, 15 }, reagents = { 2447, 3371 }, counts = { 1, 1 }, },   -- Minor Arcane Elixir
  { spell = 1245250, item = 247755, skill = { 1, 10, 15 }, reagents = { 765, 3371 }, counts = { 1, 1 }, },   -- Elixir of Minor Force
  { spell = 1249630, item = 249409, skill = { 40, 50, 90 }, reagents = { 3371, 249399 }, counts = { 1, 2 }, },   -- Cerulean Dye
  { spell = 1249631, item = 249430, skill = { 120, 130, 155 }, reagents = { 3372, 249424 }, counts = { 1, 2 }, },   -- Magenta Dye
  { spell = 1249632, item = 249431, skill = { 215, 230, 270 }, reagents = { 8925, 249274 }, counts = { 1, 2 }, },   -- Viridian Dye
  { spell = 1249633, item = 249410, skill = { 40, 50, 90 }, reagents = { 3371, 249391 }, counts = { 1, 2 }, },   -- Sulfuric Acid
  { spell = 1250775, item = nil, skill = { 205, 205, 210 }, reagents = { 3358, 3372, 3818 }, counts = { 1, 1, 3 }, },   -- Revealing Draught
  { spell = 1250776, item = 250327, skill = { 195, 200, 205 }, reagents = { 3372, 3818, 3821 }, counts = { 1, 2, 2 }, },   -- Potion of Predatory Senses
  { spell = 1250777, item = 250328, skill = { 275, 280, 285 }, reagents = { 8846, 8925, 13463 }, counts = { 2, 1, 3 }, },   -- Elixir of Cunning
  { spell = 1250778, item = 250329, skill = { 250, 255, 260 }, reagents = { 8838, 8925, 13464 }, counts = { 4, 1, 2 }, },   -- Elixir of the Phalanx
  { spell = 1250779, item = 250330, skill = { 45, 50, 55 }, reagents = { 785, 2453, 3371 }, counts = { 2, 1, 1 }, },   -- Minor Cleric's Elixir
  { spell = 1250780, item = 250331, skill = { 95, 100, 105 }, reagents = { 3356, 3357, 3372 }, counts = { 2, 2, 1 }, },   -- Lesser Cleric's Elixir
  { spell = 1250781, item = 250332, skill = { 145, 150, 155 }, reagents = { 3372, 3819, 4625 }, counts = { 1, 2, 2 }, },   -- Cleric's Elixir
  { spell = 1250782, item = 250333, skill = { 195, 200, 205 }, reagents = { 8831, 8836, 8925 }, counts = { 1, 3, 1 }, },   -- Greater Cleric's Elixir
  { spell = 1250783, item = 250334, skill = { 150, 155, 160 }, reagents = { 3372, 3821 }, counts = { 1, 4 }, },   -- Elixir of Fortitude
  { spell = 1250784, item = 250335, skill = { 200, 205, 210 }, reagents = { 8838, 8925 }, counts = { 4, 1 }, },   -- Elixir of Greater Fortitude
  { spell = 1250785, item = 250336, skill = { 285, 290, 295 }, reagents = { 8925, 13463, 13464 }, counts = { 1, 2, 3 }, },   -- Elixir of Wicked Regeneration
  { spell = 1250786, item = 250337, skill = { 280, 285, 290 }, reagents = { 13463, 13465, 18256 }, counts = { 4, 2, 1 }, },   -- Elixir of the Owl
  { spell = 1250787, item = 250338, skill = { 275, 280, 285 }, reagents = { 13463, 13464, 18256 }, counts = { 4, 2, 1 }, },   -- Elixir of Sages
  { spell = 1250788, item = 250339, skill = { 25, 30, 35 }, reagents = { 785, 3371 }, counts = { 2, 1 }, },   -- Minor Mageblood Elixir
  { spell = 1250789, item = 250340, skill = { 75, 80, 85 }, reagents = { 3356, 3371 }, counts = { 3, 1 }, },   -- Lesser Mageblood Elixir
  { spell = 1250790, item = 250341, skill = { 175, 180, 185 }, reagents = { 8836, 8839, 8925 }, counts = { 2, 3, 1 }, },   -- Greater Mageblood Elixir
  { spell = 1250791, item = 250342, skill = { 120, 125, 130 }, reagents = { 3356, 3372 }, counts = { 4, 1 }, },   -- Lesser Arcane Elixir
  { spell = 1250792, item = 250343, skill = { 285, 290, 295 }, reagents = { 8838, 8925, 13464 }, counts = { 2, 1, 4 }, },   -- Elixir of Nature Power
  { spell = 1250793, item = 250344, skill = { 15, 20, 25 }, reagents = { 2447, 2449, 3371 }, counts = { 1, 2, 1 }, },   -- Elixir of Minor Spirit
  { spell = 1250794, item = 250345, skill = { 65, 70, 75 }, reagents = { 785, 3355, 3371 }, counts = { 1, 2, 1 }, },   -- Elixir of Lesser Spirit
  { spell = 1250795, item = 250346, skill = { 115, 120, 125 }, reagents = { 3356, 3358, 3372 }, counts = { 1, 3, 1 }, },   -- Elixir of Spirit
  { spell = 1250796, item = 250347, skill = { 165, 170, 175 }, reagents = { 8831, 8836, 8925 }, counts = { 2, 3, 1 }, },   -- Elixir of Greater Spirit
  { spell = 1250797, item = 250348, skill = { 275, 280, 285 }, reagents = { 8846, 8925, 13463 }, counts = { 1, 1, 3 }, },   -- Elixir of the Whale
  { spell = 1250798, item = 250349, skill = { 150, 155, 160 }, reagents = { 3355, 3372, 3821 }, counts = { 3, 1, 1 }, },   -- Elixir of Strength
  { spell = 1250799, item = 250350, skill = { 275, 280, 285 }, reagents = { 8845, 8846, 8925 }, counts = { 1, 3, 1 }, },   -- Elixir of Ferocity
  { spell = 1250800, item = 250351, skill = { 300, 305, 310 }, reagents = { 8839, 8846, 8925 }, counts = { 1, 3, 1 }, },   -- Elixir of the Grizzly
  { spell = 1250801, item = 250353, skill = { 95, 100, 105 }, reagents = { 3356, 3372 }, counts = { 3, 1 }, },   -- Elixir of Lesser Intellect
  { spell = 1250802, item = 250354, skill = { 135, 140, 145 }, reagents = { 3358, 3372 }, counts = { 3, 1 }, },   -- Elixir of Intellect
  { spell = 1251729, item = 250932, skill = { 35, 40, 45 }, reagents = { 765, 2447, 3371 }, counts = { 1, 1, 1 }, },   -- Minor Spellblasting Potion
  { spell = 1251730, item = 250933, skill = { 85, 90, 95 }, reagents = { 765, 785, 3371 }, counts = { 2, 1, 1 }, },   -- Lesser Spellblasting Potion
  { spell = 1251731, item = 250934, skill = { 135, 140, 145 }, reagents = { 3355, 3369, 3371 }, counts = { 1, 1, 1 }, },   -- Spellblasting Potion
  { spell = 1251732, item = 250935, skill = { 185, 190, 195 }, reagents = { 3356, 3372, 3818 }, counts = { 2, 1, 1 }, },   -- Greater Spellblasting Potion
  { spell = 1251733, item = 250936, skill = { 235, 240, 245 }, reagents = { 3358, 3372, 3819 }, counts = { 2, 1, 2 }, },   -- Superior Spellblasting Potion
  { spell = 1251734, item = 250937, skill = { 285, 290, 295 }, reagents = { 13463, 13465, 18256 }, counts = { 2, 1, 1 }, },   -- Major Spellblasting Potion
  { spell = 1251735, item = 250938, skill = { 40, 45, 50 }, reagents = { 765, 2449, 3371 }, counts = { 1, 1, 1 }, },   -- Minor Frenzy Potion
  { spell = 1251736, item = 250939, skill = { 90, 95, 100 }, reagents = { 2449, 2450, 3371 }, counts = { 2, 1, 1 }, },   -- Lesser Frenzy Potion
  { spell = 1251737, item = 250940, skill = { 140, 145, 150 }, reagents = { 2450, 3372, 3818 }, counts = { 2, 1, 2 }, },   -- Frenzy Potion
  { spell = 1251738, item = 250941, skill = { 190, 195, 200 }, reagents = { 3372, 3818, 4625 }, counts = { 1, 2, 3 }, },   -- Greater Frenzy Potion
  { spell = 1251739, item = 250942, skill = { 240, 245, 250 }, reagents = { 4625, 8839, 8925 }, counts = { 2, 3, 1 }, },   -- Superior Frenzy Potion
  { spell = 1251740, item = 250943, skill = { 290, 295, 300 }, reagents = { 8839, 13466, 18256 }, counts = { 2, 3, 1 }, },   -- Major Frenzy Potion
  { spell = 1251741, item = 250944, skill = { 30, 35, 40 }, reagents = { 785, 2453, 3371 }, counts = { 2, 1, 1 }, },   -- Minor Mender's Potion
  { spell = 1251742, item = 250945, skill = { 80, 85, 90 }, reagents = { 3356, 3357, 3372 }, counts = { 2, 2, 1 }, },   -- Lesser Mender's Potion
  { spell = 1251743, item = 250946, skill = { 130, 135, 140 }, reagents = { 3372, 3819, 4625 }, counts = { 1, 2, 2 }, },   -- Mender's Potion
  { spell = 1251744, item = 250947, skill = { 180, 185, 190 }, reagents = { 8831, 8836, 8925 }, counts = { 1, 2, 1 }, },   -- Greater Mender's Potion
  { spell = 1251745, item = 250948, skill = { 230, 235, 240 }, reagents = { 8836, 8838, 8925 }, counts = { 1, 2, 1 }, },   -- Superior Mender's Potion
  { spell = 1251747, item = 250949, skill = { 280, 285, 290 }, reagents = { 8838, 13463, 18256 }, counts = { 1, 3, 1 }, },   -- Major Mender's Potion
  { spell = 1251748, item = 250950, skill = { 275, 280, 285 }, reagents = { 8846, 8925, 13466 }, counts = { 3, 1, 2 }, },   -- Potion of Venomous Blood
  { spell = 1251749, item = 250951, skill = { 265, 270, 275 }, reagents = { 3369, 8845, 8925 }, counts = { 2, 2, 1 }, },   -- Caustic Smog Potion
  { spell = 1251751, item = 250953, skill = { 245, 250, 255 }, reagents = { 4625, 8925, 13465 }, counts = { 2, 1, 2 }, },   -- Dragonfire Potion
  { spell = 1251752, item = 250954, skill = { 280, 285, 290 }, reagents = { 3819, 4625, 8925 }, counts = { 2, 2, 1 }, },   -- Potion of Elemental Purging
  { spell = 1251753, item = 250955, skill = { 280, 285, 290 }, reagents = { 8846, 13466, 18256 }, counts = { 2, 2, 1 }, },   -- Potion of Beast Slaying
  { spell = 1263005, item = 279970, skill = { 140, 140, 140 }, reagents = { 2452, 3356, 3372 }, counts = { 1, 1, 1 }, },   -- Fermenter
  { spell = 1263078, item = 279990, skill = { 300, 300, 300 }, reagents = { 8925, 13463, 273125 }, counts = { 1, 2, 1 }, },   -- Alchemy Laboratory
  { spell = 1293559, item = 274273, skill = { 300, 320, 330 }, reagents = { 13464, 18256, 248821, 248822 }, counts = { 9, 1, 12, 1 }, },   -- Flask of Natural Accuracy
  { spell = 1293560, item = 274274, skill = { 300, 320, 330 }, reagents = { 13465, 18256, 248821, 248822 }, counts = { 6, 1, 18, 1 }, },   -- Flask of Natural Aggression
  { spell = 1293561, item = 274275, skill = { 300, 320, 330 }, reagents = { 13463, 18256, 248822, 248823 }, counts = { 9, 1, 1, 12 }, },   -- Flask of Natural Precision
  { spell = 1293562, item = 274276, skill = { 300, 320, 330 }, reagents = { 13467, 18256, 248822, 248823 }, counts = { 6, 1, 1, 18 }, },   -- Flask of Natural Swiftness
  { spell = 1317279, item = 251290, skill = { 275, 275, 290 }, reagents = { 248819, 251291 }, counts = { 1, 1 }, },   -- Transmute: Legionite
}) do table.insert(ns.STATIC.Alchemy, x) end

-- paper recipes AtlasLoot's recipe list lacks: [item] = { profession id, skill, spell }
ns.EXTRAPATTERNS[236754] = { 4, 250, 1244421 }   -- Recipe: Distilled Firewater
ns.EXTRAPATTERNS[250363] = { 4, 195, 1250776 }   -- Recipe: Potion of Predatory Senses
ns.EXTRAPATTERNS[250364] = { 4, 275, 1250777 }   -- Recipe: Elixir of Cunning
ns.EXTRAPATTERNS[250365] = { 4, 250, 1250778 }   -- Recipe: Elixir of the Phalanx
ns.EXTRAPATTERNS[250366] = { 4, 45, 1250779 }   -- Recipe: Minor Cleric's Elixir
ns.EXTRAPATTERNS[250367] = { 4, 95, 1250780 }   -- Recipe: Lesser Cleric's Elixir
ns.EXTRAPATTERNS[250368] = { 4, 145, 1250781 }   -- Recipe: Cleric's Elixir
ns.EXTRAPATTERNS[250369] = { 4, 195, 1250782 }   -- Recipe: Greater Cleric's Elixir
ns.EXTRAPATTERNS[250370] = { 4, 150, 1250783 }   -- Recipe: Elixir of Fortitude
ns.EXTRAPATTERNS[250371] = { 4, 200, 1250784 }   -- Recipe: Elixir of Greater Fortitude
ns.EXTRAPATTERNS[250372] = { 4, 285, 1250785 }   -- Recipe: Elixir of Wicked Regeneration
ns.EXTRAPATTERNS[250373] = { 4, 280, 1250786 }   -- Recipe: Elixir of the Owl
ns.EXTRAPATTERNS[250374] = { 4, 275, 1250787 }   -- Recipe: Elixir of Sages
ns.EXTRAPATTERNS[250375] = { 4, 25, 1250788 }   -- Recipe: Minor Mageblood Elixir
ns.EXTRAPATTERNS[250376] = { 4, 75, 1250789 }   -- Recipe: Lesser Mageblood Elixir
ns.EXTRAPATTERNS[250377] = { 4, 175, 1250790 }   -- Recipe: Greater Mageblood Elixir
ns.EXTRAPATTERNS[250378] = { 4, 120, 1250791 }   -- Recipe: Lesser Arcane Elixir
ns.EXTRAPATTERNS[250379] = { 4, 285, 1250792 }   -- Recipe: Elixir of Nature Power
ns.EXTRAPATTERNS[250380] = { 4, 15, 1250793 }   -- Recipe: Elixir of Minor Spirit
ns.EXTRAPATTERNS[250381] = { 4, 65, 1250794 }   -- Recipe: Elixir of Lesser Spirit
ns.EXTRAPATTERNS[250382] = { 4, 115, 1250795 }   -- Recipe: Elixir of Spirit
ns.EXTRAPATTERNS[250383] = { 4, 165, 1250796 }   -- Recipe: Elixir of Greater Spirit
ns.EXTRAPATTERNS[250384] = { 4, 275, 1250797 }   -- Recipe: Elixir of the Whale
ns.EXTRAPATTERNS[250385] = { 4, 150, 1250798 }   -- Recipe: Elixir of Strength
ns.EXTRAPATTERNS[250386] = { 4, 275, 1250799 }   -- Recipe: Elixir of Ferocity
ns.EXTRAPATTERNS[250387] = { 4, 300, 1250800 }   -- Recipe: Elixir of the Grizzly
ns.EXTRAPATTERNS[250388] = { 4, 95, 1250801 }   -- Recipe: Elixir of Lesser Intellect
ns.EXTRAPATTERNS[250389] = { 4, 135, 1250802 }   -- Recipe: Elixir of Intellect
ns.EXTRAPATTERNS[250976] = { 4, 35, 1251729 }   -- Recipe: Minor Spellblasting Potion
ns.EXTRAPATTERNS[250977] = { 4, 85, 1251730 }   -- Recipe: Lesser Spellblasting Potion
ns.EXTRAPATTERNS[250978] = { 4, 135, 1251731 }   -- Recipe: Spellblasting Potion
ns.EXTRAPATTERNS[250979] = { 4, 185, 1251732 }   -- Recipe: Greater Spellblasting Potion
ns.EXTRAPATTERNS[250980] = { 4, 235, 1251733 }   -- Recipe: Superior Spellblasting Potion
ns.EXTRAPATTERNS[250981] = { 4, 285, 1251734 }   -- Recipe: Major Spellblasting Potion
ns.EXTRAPATTERNS[250982] = { 4, 40, 1251735 }   -- Recipe: Minor Frenzy Potion
ns.EXTRAPATTERNS[250983] = { 4, 90, 1251736 }   -- Recipe: Lesser Frenzy Potion
ns.EXTRAPATTERNS[250984] = { 4, 140, 1251737 }   -- Recipe: Frenzy Potion
ns.EXTRAPATTERNS[250985] = { 4, 190, 1251738 }   -- Recipe: Greater Frenzy Potion
ns.EXTRAPATTERNS[250986] = { 4, 240, 1251739 }   -- Recipe: Superior Frenzy Potion
ns.EXTRAPATTERNS[250987] = { 4, 290, 1251740 }   -- Recipe: Major Frenzy Potion
ns.EXTRAPATTERNS[250988] = { 4, 30, 1251741 }   -- Recipe: Minor Mender's Potion
ns.EXTRAPATTERNS[250989] = { 4, 80, 1251742 }   -- Recipe: Lesser Mender's Potion
ns.EXTRAPATTERNS[250990] = { 4, 130, 1251743 }   -- Recipe: Mender's Potion
ns.EXTRAPATTERNS[250991] = { 4, 180, 1251744 }   -- Recipe: Greater Mender's Potion
ns.EXTRAPATTERNS[250992] = { 4, 230, 1251745 }   -- Recipe: Superior Mender's Potion
ns.EXTRAPATTERNS[250993] = { 4, 280, 1251747 }   -- Recipe: Major Mender's Potion
ns.EXTRAPATTERNS[250994] = { 4, 275, 1251748 }   -- Recipe: Potion of Venomous Blood
ns.EXTRAPATTERNS[250995] = { 4, 265, 1251749 }   -- Recipe: Caustic Smog Potion
ns.EXTRAPATTERNS[250997] = { 4, 245, 1251751 }   -- Recipe: Dragonfire Potion
ns.EXTRAPATTERNS[250998] = { 4, 280, 1251752 }   -- Recipe: Potion of Elemental Purging
ns.EXTRAPATTERNS[250999] = { 4, 280, 1251753 }   -- Recipe: Potion of Beast Slaying
ns.EXTRAPATTERNS[273085] = { 4, 140, 1263005 }   -- Blueprint: Fermenter
ns.EXTRAPATTERNS[273112] = { 4, 300, 1263078 }   -- Blueprint: Alchemy Laboratory
ns.EXTRAPATTERNS[274277] = { 4, 300, 1293559 }   -- Recipe: Flask of Natural Accuracy
ns.EXTRAPATTERNS[274278] = { 4, 300, 1293560 }   -- Recipe: Flask of Natural Aggression
ns.EXTRAPATTERNS[274279] = { 4, 300, 1293561 }   -- Recipe: Flask of Natural Precision
ns.EXTRAPATTERNS[274280] = { 4, 300, 1293562 }   -- Recipe: Flask of Natural Swiftness
ns.EXTRAPATTERNS[284871] = { 4, 275, 1317279 }   -- Recipe: Transmute Legionite
ns.EXTRAPATTERNS[288206] = { 4, 180, 11447 }   -- Recipe: Draught of Water Walking

-- where each recipe goes: { category, family }. Families are the blocks inside a category, strongest first.
ns.ALCH_GROUP = {
  [2329] = { "Stat", "strength" },   -- Elixir of Minor Strength
  [2331] = { "Heal", "mana" },   -- Minor Mana Potion
  [2332] = { "Heal", "rejuv" },   -- Minor Rejuvenation Potion
  [2333] = { "Stat", "agility" },   -- Elixir of Lesser Agility
  [2334] = { "Stat", "fortitude" },   -- Elixir of Minor Fortitude
  [2335] = { "Util", "move" },   -- Swiftness Potion
  [3170] = { "Stat", "troll" },   -- Minor Troll's Blood Elixir
  [3171] = { "Stat", "intellect" },   -- Elixir of Wisdom
  [3172] = { "Prot", "resist" },   -- Minor Magic Resistance Potion
  [3173] = { "Heal", "mana" },   -- Lesser Mana Potion
  [3174] = { "Util", "cleanse" },   -- Potion of Poison Cleansing
  [3175] = { "Util", "action" },   -- Limited Invulnerability Potion
  [3176] = { "Stat", "troll" },   -- Lesser Troll's Blood Elixir
  [3177] = { "Stat", "defense" },   -- Elixir of Lesser Defense
  [3188] = { "Stat", "strength" },   -- Elixir of Ogre Strength
  [3230] = { "Stat", "agility" },   -- Elixir of Minor Agility
  [3448] = { "Util", "invis" },   -- Lesser Invisibility Potion
  [3449] = { "Oil", "other" },   -- Shadow Oil
  [3450] = { "Stat", "fortitude" },   -- Elixir of Lesser Fortitude
  [3451] = { "Stat", "troll" },   -- Troll's Blood Elixir
  [3452] = { "Heal", "mana" },   -- Mana Potion
  [3453] = { "MiscElix", "detect" },   -- Draught of Detect Lesser Invisibility
  [3454] = { "Oil", "other" },   -- Frost Oil
  [4508] = { "Heal", "heal" },   -- Minor Discolored Healing Potion
  [4942] = { "Util", "stone" },   -- Lesser Stoneshield Potion
  [6617] = { "Combat", "rage" },   -- Rage Potion
  [6618] = { "Combat", "rage" },   -- Great Rage Potion
  [6624] = { "Util", "action" },   -- Free Action Potion
  [7179] = { "MiscElix", "breath" },   -- Draught of Water Breathing
  [7183] = { "Stat", "defense" },   -- Elixir of Minor Defense
  [7255] = { "Prot", "normal" },   -- Holy Protection Potion
  [7256] = { "Prot", "normal" },   -- Shadow Protection Potion
  [7257] = { "Prot", "normal" },   -- Fire Protection Potion
  [7258] = { "Prot", "normal" },   -- Frost Protection Potion
  [7259] = { "Prot", "normal" },   -- Nature Protection Potion
  [7836] = { "Oil", "main" },   -- Blackmouth Oil
  [7837] = { "Oil", "main" },   -- Fire Oil
  [7841] = { "Util", "move" },   -- Swim Speed Potion
  [7845] = { "Stat", "power" },   -- Elixir of Fire Power
  [8240] = { "Special", "fun" },   -- Elixir of Giant Growth
  [11447] = { "MiscElix", "breath" },   -- Draught of Water Walking
  [11448] = { "Heal", "mana" },   -- Greater Mana Potion
  [11449] = { "Stat", "agility" },   -- Elixir of Agility
  [11450] = { "Stat", "defense" },   -- Elixir of Defense
  [11451] = { "Combat", "other" },   -- Oil of Immolation
  [11452] = { "Util", "cleanse" },   -- Restorative Potion
  [11453] = { "Prot", "resist" },   -- Magic Resistance Potion
  [11456] = { "Misc", "material" },   -- Goblin Rocket Fuel
  [11458] = { "Heal", "rejuv" },   -- Wildvine Potion
  [11459] = { "Misc", "stone" },   -- Philosopher's Stone
  [11460] = { "MiscElix", "detect" },   -- Draught of Detect Undead
  [11461] = { "Stat", "arcane" },   -- Arcane Elixir
  [11464] = { "Util", "invis" },   -- Invisibility Potion
  [11465] = { "Stat", "intellect" },   -- Elixir of Greater Intellect
  [11466] = { "Misc", "other" },   -- Gift of Arthas
  [11467] = { "Stat", "agility" },   -- Elixir of Greater Agility
  [11468] = { "MiscElix", "vision" },   -- Draught of Dream Vision
  [11472] = { "Stat", "strength" },   -- Elixir of Greater Strength
  [11473] = { "Misc", "dye" },   -- Ghost Dye
  [11476] = { "Stat", "power" },   -- Elixir of Shadow Power
  [11477] = { "Combat", "slay" },   -- Potion of Demon Slaying
  [11478] = { "MiscElix", "detect" },   -- Draught of Detect Demon
  [11479] = { "Transmute", "stone" },   -- Transmute: Iron to Gold
  [11480] = { "Transmute", "stone" },   -- Transmute: Mithril to Truesilver
  [12609] = { "MiscElix", "detect" },   -- Catseye Draught
  [15833] = { "Heal", "sleep" },   -- Dreamless Sleep Potion
  [17187] = { "Transmute", "stone" },   -- Transmute: Arcanite
  [17551] = { "Oil", "main" },   -- Stonescale Oil
  [17552] = { "Combat", "rage" },   -- Mighty Rage Potion
  [17553] = { "Heal", "mana" },   -- Superior Mana Potion
  [17554] = { "Stat", "defense" },   -- Elixir of Greater Defense
  [17555] = { "Special", "dual" },   -- Elixir of the Sages
  [17557] = { "Special", "dual" },   -- Elixir of Brute Force
  [17559] = { "Transmute", "element" },   -- Transmute: Air to Fire
  [17560] = { "Transmute", "element" },   -- Transmute: Fire to Earth
  [17561] = { "Transmute", "element" },   -- Transmute: Earth to Water
  [17562] = { "Transmute", "element" },   -- Transmute: Water to Air
  [17563] = { "Transmute", "element" },   -- Transmute: Undeath to Water
  [17564] = { "Transmute", "element" },   -- Transmute: Water to Undeath
  [17565] = { "Transmute", "element" },   -- Transmute: Life to Earth
  [17566] = { "Transmute", "element" },   -- Transmute: Earth to Life
  [17570] = { "Util", "stone" },   -- Greater Stoneshield Potion
  [17571] = { "Special", "single" },   -- Elixir of the Mongoose
  [17572] = { "Util", "cleanse" },   -- Purification Potion
  [17573] = { "Stat", "arcane" },   -- Greater Arcane Elixir
  [17574] = { "Prot", "greater" },   -- Greater Fire Protection Potion
  [17575] = { "Prot", "greater" },   -- Greater Frost Protection Potion
  [17576] = { "Prot", "greater" },   -- Greater Nature Protection Potion
  [17577] = { "Prot", "greater" },   -- Greater Arcane Protection Potion
  [17578] = { "Prot", "greater" },   -- Greater Shadow Protection Potion
  [17580] = { "Heal", "mana" },   -- Major Mana Potion
  [17632] = { "Misc", "stone" },   -- Alchemist's Stone
  [17634] = { "Flask", "petri" },   -- Flask of Petrification
  [17635] = { "Flask", "main" },   -- Flask of the Titans
  [17636] = { "Flask", "main" },   -- Flask of Distilled Wisdom
  [17637] = { "Flask", "main" },   -- Flask of Supreme Power
  [17638] = { "Flask", "main" },   -- Flask of Chromatic Resistance
  [21923] = { "Stat", "power" },   -- Elixir of Frost Power
  [22732] = { "Heal", "rejuv" },   -- Major Rejuvenation Potion
  [22808] = { "MiscElix", "breath" },   -- Draught of Greater Water Breathing
  [24266] = { "Misc", "other" },   -- Gurubashi Mojo Madness
  [24365] = { "Stat", "mageblood" },   -- Mageblood Elixir
  [24366] = { "Heal", "sleep" },   -- Greater Dreamless Sleep Potion
  [24367] = { "Util", "action" },   -- Living Action Potion
  [24368] = { "Stat", "troll" },   -- Major Troll's Blood Elixir
  [25146] = { "Transmute", "stone" },   -- Transmute: Elemental Fire
  [26277] = { "Stat", "power" },   -- Elixir of Holy Power
  [1230564] = { "Misc", "station" },   -- Mana Well
  [1231583] = { "Heal", "heal" },   -- Major Discolored Healing Potion
  [1244421] = { "Stat", "firewater" },   -- Distilled Firewater
  [1244645] = { "Heal", "heal" },   -- Lesser Discolored Healing Potion
  [1244646] = { "Heal", "heal" },   -- Discolored Healing Potion
  [1244647] = { "Heal", "heal" },   -- Greater Discolored Healing Potion
  [1244648] = { "Heal", "heal" },   -- Superior Discolored Healing Potion
  [1245246] = { "Stat", "arcane" },   -- Minor Arcane Elixir
  [1245250] = { "Special", "dual" },   -- Elixir of Minor Force
  [1249630] = { "Misc", "dye" },   -- Cerulean Dye
  [1249631] = { "Misc", "dye" },   -- Magenta Dye
  [1249632] = { "Misc", "dye" },   -- Viridian Dye
  [1249633] = { "Misc", "material" },   -- Sulfuric Acid
  [1250775] = { "Util", "other" },   -- Revealing Draught
  [1250776] = { "Util", "other" },   -- Potion of Predatory Senses
  [1250777] = { "Special", "dual" },   -- Elixir of Cunning
  [1250778] = { "Special", "dual" },   -- Elixir of the Phalanx
  [1250779] = { "Stat", "cleric" },   -- Minor Cleric's Elixir
  [1250780] = { "Stat", "cleric" },   -- Lesser Cleric's Elixir
  [1250781] = { "Stat", "cleric" },   -- Cleric's Elixir
  [1250782] = { "Stat", "cleric" },   -- Greater Cleric's Elixir
  [1250783] = { "Stat", "fortitude" },   -- Elixir of Fortitude
  [1250784] = { "Stat", "fortitude" },   -- Elixir of Greater Fortitude
  [1250785] = { "Special", "dual" },   -- Elixir of Wicked Regeneration
  [1250786] = { "Special", "single" },   -- Elixir of the Owl
  [1250787] = { "Special", "single" },   -- Elixir of Sages
  [1250788] = { "Stat", "mageblood" },   -- Minor Mageblood Elixir
  [1250789] = { "Stat", "mageblood" },   -- Lesser Mageblood Elixir
  [1250790] = { "Stat", "mageblood" },   -- Greater Mageblood Elixir
  [1250791] = { "Stat", "arcane" },   -- Lesser Arcane Elixir
  [1250792] = { "Stat", "power" },   -- Elixir of Nature Power
  [1250793] = { "Stat", "spirit" },   -- Elixir of Minor Spirit
  [1250794] = { "Stat", "spirit" },   -- Elixir of Lesser Spirit
  [1250795] = { "Stat", "spirit" },   -- Elixir of Spirit
  [1250796] = { "Stat", "spirit" },   -- Elixir of Greater Spirit
  [1250797] = { "Special", "single" },   -- Elixir of the Whale
  [1250798] = { "Stat", "strength" },   -- Elixir of Strength
  [1250799] = { "Special", "dual" },   -- Elixir of Ferocity
  [1250800] = { "Special", "single" },   -- Elixir of the Grizzly
  [1250801] = { "Stat", "intellect" },   -- Elixir of Lesser Intellect
  [1250802] = { "Stat", "intellect" },   -- Elixir of Intellect
  [1251729] = { "Combat", "blast" },   -- Minor Spellblasting Potion
  [1251730] = { "Combat", "blast" },   -- Lesser Spellblasting Potion
  [1251731] = { "Combat", "blast" },   -- Spellblasting Potion
  [1251732] = { "Combat", "blast" },   -- Greater Spellblasting Potion
  [1251733] = { "Combat", "blast" },   -- Superior Spellblasting Potion
  [1251734] = { "Combat", "blast" },   -- Major Spellblasting Potion
  [1251735] = { "Combat", "frenzy" },   -- Minor Frenzy Potion
  [1251736] = { "Combat", "frenzy" },   -- Lesser Frenzy Potion
  [1251737] = { "Combat", "frenzy" },   -- Frenzy Potion
  [1251738] = { "Combat", "frenzy" },   -- Greater Frenzy Potion
  [1251739] = { "Combat", "frenzy" },   -- Superior Frenzy Potion
  [1251740] = { "Combat", "frenzy" },   -- Major Frenzy Potion
  [1251741] = { "Combat", "mender" },   -- Minor Mender's Potion
  [1251742] = { "Combat", "mender" },   -- Lesser Mender's Potion
  [1251743] = { "Combat", "mender" },   -- Mender's Potion
  [1251744] = { "Combat", "mender" },   -- Greater Mender's Potion
  [1251745] = { "Combat", "mender" },   -- Superior Mender's Potion
  [1251747] = { "Combat", "mender" },   -- Major Mender's Potion
  [1251748] = { "Combat", "other" },   -- Potion of Venomous Blood
  [1251749] = { "Combat", "other" },   -- Caustic Smog Potion
  [1251751] = { "Combat", "other" },   -- Dragonfire Potion
  [1251752] = { "Combat", "slay" },   -- Potion of Elemental Purging
  [1251753] = { "Combat", "slay" },   -- Potion of Beast Slaying
  [1263005] = { "Misc", "station" },   -- Fermenter
  [1263078] = { "Misc", "station" },   -- Alchemy Laboratory
  [1293559] = { "Flask", "natural" },   -- Flask of Natural Accuracy
  [1293560] = { "Flask", "natural" },   -- Flask of Natural Aggression
  [1293561] = { "Flask", "natural" },   -- Flask of Natural Precision
  [1293562] = { "Flask", "natural" },   -- Flask of Natural Swiftness
  [1317279] = { "Transmute", "stone" },   -- Transmute: Legionite
}

-- hidden: Season of Discovery, not in the game, or listed by AtlasLoot but missing from the Forever client
ns.ALCH_EXCLUDE = {
  [435969] = true,   -- SoD: Insulating Gniodine
  [435971] = true,   -- SoD: Mildly Irradiated Rejuvenation Potion
  [446226] = true,   -- SoD: Flask of Everlasting Nightmares
  [446851] = true,   -- SoD: Jar of Nightmarish Mojo
  [448085] = true,   -- SoD: Flask of Restless Dreams
  [2365] = true,   -- not in the game: Draught of Tongues
  [2330] = true,   -- replaced by the Discolored Healing Potions: item 118
  [2337] = true,   -- replaced by the Discolored Healing Potions: item 858
  [3447] = true,   -- replaced by the Discolored Healing Potions: item 929
  [7181] = true,   -- replaced by the Discolored Healing Potions: item 1710
  [11457] = true,   -- replaced by the Discolored Healing Potions: item 3928
  [17556] = true,   -- replaced by the Discolored Healing Potions: item 13446
}
