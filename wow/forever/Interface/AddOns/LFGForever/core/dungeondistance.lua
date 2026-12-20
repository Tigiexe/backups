-- LFGForever -- core/dungeondistance.lua
--
-- How many zones a player in the players list is from the dungeon's entrance,
-- for the Dungeon distance filter in "Find players": the four choices, the
-- map of Azeroth's zones and land borders, which zone each dungeon and raid
-- is entered from, and the filter the list builds from them. Everything about
-- it, and every decision below: .claude/rules/dungeon-distance-filter.md.
--
-- WHY A MAP OF OUR OWN: the client has no entrance API that answers here
-- (C_EncounterJournal.GetDungeonEntrancesForMap returned nothing for every
-- zone in the author's probe, P4) and no border API at all. So the
-- zones are named by uiMapID, and their names are asked of the client
-- (C_Map.GetMapInfo), in the client's own language, when a filter is built.
--
-- WHAT A PLAYER'S LOCATION IS: LfgSearchResultPlayerInfo.areaName, which the
-- probe (P9) found to be a zone's name (C_Map, mapType Zone; a capital city
-- is a zone of its own) or, inside a dungeon, the dungeon's name
-- (GetRealZoneText of the activity's instance map). Never a subzone.

local _, LFGF = ...

-------------------------------------------------------
---------- The choices
-------------------------------------------------------
-- Saved by these names in the filter record (FilterSnapshot's
-- dungeonDistance), in the dropdown's order: Anywhere, the default, first,
-- then closest first. Renaming one loses the players' saved choice.
LFGF.DUNGEON_DISTANCES = { "anywhere", "near", "within3", "continent" }
LFGF.DUNGEON_DISTANCE_DEFAULT = "anywhere"

-- The most border crossings each choice allows: 1 for Near the dungeon,
-- 3 for Within 3 zones (the author's D4). Same continent and Anywhere are
-- not counted in crossings.
local MAX_STEPS = { near = 1, within3 = 3 }

--- `value` when it is one of LFGF.DUNGEON_DISTANCES, else Anywhere. The
--- record is a file on disk, so anything else (another string, a number, a
--- table, nil) reads as the default, which narrows nothing.
function LFGF.DungeonDistanceKey(value)
	for _, key in ipairs(LFGF.DUNGEON_DISTANCES) do
		if value == key then
			return key
		end
	end
	return LFGF.DUNGEON_DISTANCE_DEFAULT
end

-------------------------------------------------------
---------- The zones
-------------------------------------------------------
-- The continents, as this file counts them. The client answers two map IDs
-- for each (1414 and 1464 Kalimdor, 1415 and 1463 the Eastern Kingdoms, the
-- probe's P3), so a zone's continent is written here rather than read from
-- its parentMapID.
local KALIMDOR = "Kalimdor"
local EASTERN_KINGDOMS = "EasternKingdoms"

-- uiMapID -> continent, for every zone a player can be in, from the probe's
-- P3 (every zone 1411-1458, Mount Hyjal 2482, Riverglades 2548, Shen'dralas
-- 2652 and Zephras Isle, twice). Zephras Isle is on no continent: the client
-- parents it to Azeroth (2521) or to nothing (2665), and it has no land
-- border, so only Anywhere keeps a player there.
local ZONES = {
	-- Kalimdor
	[1411] = KALIMDOR, -- Durotar
	[1412] = KALIMDOR, -- Mulgore
	[1413] = KALIMDOR, -- The Barrens
	[1438] = KALIMDOR, -- Teldrassil
	[1439] = KALIMDOR, -- Darkshore
	[1440] = KALIMDOR, -- Ashenvale
	[1441] = KALIMDOR, -- Thousand Needles
	[1442] = KALIMDOR, -- Stonetalon Mountains
	[1443] = KALIMDOR, -- Desolace
	[1444] = KALIMDOR, -- Feralas
	[1445] = KALIMDOR, -- Dustwallow Marsh
	[1446] = KALIMDOR, -- Tanaris
	[1447] = KALIMDOR, -- Azshara
	[1448] = KALIMDOR, -- Felwood
	[1449] = KALIMDOR, -- Un'Goro Crater
	[1450] = KALIMDOR, -- Moonglade
	[1451] = KALIMDOR, -- Silithus
	[1452] = KALIMDOR, -- Winterspring
	[1454] = KALIMDOR, -- Orgrimmar
	[1456] = KALIMDOR, -- Thunder Bluff
	[1457] = KALIMDOR, -- Darnassus
	[2482] = KALIMDOR, -- Mount Hyjal
	[2652] = KALIMDOR, -- Shen'dralas

	-- The Eastern Kingdoms
	[1416] = EASTERN_KINGDOMS, -- Alterac Mountains
	[1417] = EASTERN_KINGDOMS, -- Arathi Highlands
	[1418] = EASTERN_KINGDOMS, -- Badlands
	[1419] = EASTERN_KINGDOMS, -- Blasted Lands
	[1420] = EASTERN_KINGDOMS, -- Tirisfal Glades
	[1421] = EASTERN_KINGDOMS, -- Silverpine Forest
	[1422] = EASTERN_KINGDOMS, -- Western Plaguelands
	[1423] = EASTERN_KINGDOMS, -- Eastern Plaguelands
	[1424] = EASTERN_KINGDOMS, -- Hillsbrad Foothills
	[1425] = EASTERN_KINGDOMS, -- The Hinterlands
	[1426] = EASTERN_KINGDOMS, -- Dun Morogh
	[1427] = EASTERN_KINGDOMS, -- Searing Gorge
	[1428] = EASTERN_KINGDOMS, -- Burning Steppes
	[1429] = EASTERN_KINGDOMS, -- Elwynn Forest
	[1430] = EASTERN_KINGDOMS, -- Deadwind Pass
	[1431] = EASTERN_KINGDOMS, -- Duskwood
	[1432] = EASTERN_KINGDOMS, -- Loch Modan
	[1433] = EASTERN_KINGDOMS, -- Redridge Mountains
	[1434] = EASTERN_KINGDOMS, -- Stranglethorn Vale
	[1435] = EASTERN_KINGDOMS, -- Swamp of Sorrows
	[1436] = EASTERN_KINGDOMS, -- Westfall
	[1437] = EASTERN_KINGDOMS, -- Wetlands
	[1453] = EASTERN_KINGDOMS, -- Stormwind City
	[1455] = EASTERN_KINGDOMS, -- Ironforge
	[1458] = EASTERN_KINGDOMS, -- Undercity
	[2548] = EASTERN_KINGDOMS, -- Riverglades

	-- On no continent
	[2521] = false, -- Zephras Isle (parented to Azeroth)
	[2665] = false, -- Zephras Isle (parented to nothing)
}

-- A capital city counts as the zone it stands in (the author's D7), for a
-- player there and for a dungeon entered from it.
local CITY_HOME = {
	[1454] = 1411, -- Orgrimmar: Durotar
	[1456] = 1412, -- Thunder Bluff: Mulgore
	[1458] = 1420, -- Undercity: Tirisfal Glades
	[1453] = 1429, -- Stormwind City: Elwynn Forest
	[1455] = 1426, -- Ironforge: Dun Morogh
	[1457] = 1438, -- Darnassus: Teldrassil
}

local function HomeZone(zoneID)
	return CITY_HOME[zoneID] or zoneID
end

-- Land borders only, no boats or zeppelins (D8), each written once and
-- walked both ways. Forever's own zones from Blizzard's news posts
-- (the rules file lists them): Riverglades borders Badlands, Redridge,
-- Burning Steppes and the Swamp of Sorrows; Shen'dralas is reached from
-- Desolace only; Mount Hyjal borders Winterspring only (the author's D15).
-- Teldrassil and Zephras Isle have none.
local BORDERS = {
	-- The Eastern Kingdoms
	{ 1420, 1421 }, -- Tirisfal Glades, Silverpine Forest
	{ 1420, 1422 }, -- Tirisfal Glades, Western Plaguelands
	{ 1421, 1424 }, -- Silverpine Forest, Hillsbrad Foothills
	{ 1424, 1416 }, -- Hillsbrad Foothills, Alterac Mountains
	{ 1424, 1417 }, -- Hillsbrad Foothills, Arathi Highlands
	{ 1424, 1425 }, -- Hillsbrad Foothills, The Hinterlands
	{ 1422, 1416 }, -- Western Plaguelands, Alterac Mountains
	{ 1422, 1423 }, -- Western Plaguelands, Eastern Plaguelands
	{ 1422, 1425 }, -- Western Plaguelands, The Hinterlands
	{ 1417, 1437 }, -- Arathi Highlands, Wetlands
	{ 1437, 1432 }, -- Wetlands, Loch Modan
	{ 1432, 1426 }, -- Loch Modan, Dun Morogh
	{ 1432, 1418 }, -- Loch Modan, Badlands
	{ 1432, 1427 }, -- Loch Modan, Searing Gorge
	{ 1427, 1418 }, -- Searing Gorge, Badlands
	{ 1427, 1428 }, -- Searing Gorge, Burning Steppes
	{ 1428, 1433 }, -- Burning Steppes, Redridge Mountains
	{ 1429, 1436 }, -- Elwynn Forest, Westfall
	{ 1429, 1431 }, -- Elwynn Forest, Duskwood
	{ 1429, 1433 }, -- Elwynn Forest, Redridge Mountains
	{ 1431, 1436 }, -- Duskwood, Westfall
	{ 1431, 1433 }, -- Duskwood, Redridge Mountains
	{ 1431, 1430 }, -- Duskwood, Deadwind Pass
	{ 1431, 1434 }, -- Duskwood, Stranglethorn Vale
	{ 1430, 1435 }, -- Deadwind Pass, Swamp of Sorrows
	{ 1435, 1419 }, -- Swamp of Sorrows, Blasted Lands
	{ 2548, 1418 }, -- Riverglades, Badlands
	{ 2548, 1433 }, -- Riverglades, Redridge Mountains
	{ 2548, 1428 }, -- Riverglades, Burning Steppes
	{ 2548, 1435 }, -- Riverglades, Swamp of Sorrows

	-- Kalimdor
	{ 1413, 1411 }, -- The Barrens, Durotar
	{ 1413, 1412 }, -- The Barrens, Mulgore
	{ 1413, 1440 }, -- The Barrens, Ashenvale
	{ 1413, 1442 }, -- The Barrens, Stonetalon Mountains
	{ 1413, 1445 }, -- The Barrens, Dustwallow Marsh
	{ 1413, 1441 }, -- The Barrens, Thousand Needles
	{ 1440, 1439 }, -- Ashenvale, Darkshore
	{ 1440, 1448 }, -- Ashenvale, Felwood
	{ 1440, 1447 }, -- Ashenvale, Azshara
	{ 1440, 1442 }, -- Ashenvale, Stonetalon Mountains
	{ 1442, 1443 }, -- Stonetalon Mountains, Desolace
	{ 1443, 1444 }, -- Desolace, Feralas
	{ 1443, 2652 }, -- Desolace, Shen'dralas
	{ 1444, 1441 }, -- Feralas, Thousand Needles
	{ 1441, 1446 }, -- Thousand Needles, Tanaris
	{ 1446, 1449 }, -- Tanaris, Un'Goro Crater
	{ 1449, 1451 }, -- Un'Goro Crater, Silithus
	{ 1448, 1452 }, -- Felwood, Winterspring
	{ 1448, 1450 }, -- Felwood, Moonglade
	{ 1450, 1452 }, -- Moonglade, Winterspring
	{ 1452, 2482 }, -- Winterspring, Mount Hyjal
}

local NEIGHBOURS = {}
for _, border in ipairs(BORDERS) do
	local a, b = border[1], border[2]
	NEIGHBOURS[a] = NEIGHBOURS[a] or {}
	NEIGHBOURS[b] = NEIGHBOURS[b] or {}
	table.insert(NEIGHBOURS[a], b)
	table.insert(NEIGHBOURS[b], a)
end

-------------------------------------------------------
---------- The entrances
-------------------------------------------------------
-- Activity ID -> the zones it is entered from, for every dungeon and raid
-- in core/activitynames.lua but two: Nightmare Grove (1610), which has no
-- one entrance, and the Scarlet Enclave (1710), whose zone no source on disk
-- gives. A listing for those keeps every player (D5). Blackrock Mountain is
-- entered from two zones; The Barrow Deeps from Mount Hyjal and Winterspring
-- (the author's D16). Where each was checked: the rules file.
local ENTRANCES = {
	-- Dungeons
	[796] = { 1413 },        -- Wailing Caverns: The Barrens
	[797] = { 1422 },        -- Scholomance: Western Plaguelands
	[798] = { 1454 },        -- Ragefire Chasm: Orgrimmar
	[799] = { 1436 },        -- Deadmines: Westfall
	[800] = { 1421 },        -- Shadowfang Keep: Silverpine Forest
	[801] = { 1440 },        -- Blackfathom Deeps: Ashenvale
	[802] = { 1453 },        -- Stormwind Stockades: Stormwind City
	[803] = { 1426 },        -- Gnomeregan: Dun Morogh
	[804] = { 1413 },        -- Razorfen Kraul: The Barrens
	[805] = { 1420 },        -- Scarlet Graveyard: Tirisfal Glades
	[806] = { 1413 },        -- Razorfen Downs: The Barrens
	[807] = { 1418 },        -- Uldaman: Badlands
	[808] = { 1446 },        -- Zul'Farrak: Tanaris
	[809] = { 1443 },        -- Maraudon: Desolace
	[810] = { 1435 },        -- Sunken Temple: Swamp of Sorrows
	[811] = { 1427, 1428 },  -- Blackrock Depths: Blackrock Mountain
	[812] = { 1427, 1428 },  -- Lower Blackrock Spire
	[813] = { 1444 },        -- Dire Maul (East): Feralas
	[814] = { 1444 },        -- Dire Maul (West)
	[815] = { 1444 },        -- Dire Maul (North)
	[816] = { 1423 },        -- Stratholme (Main Gate): Eastern Plaguelands
	[827] = { 1420 },        -- Scarlet Armory: Tirisfal Glades
	[828] = { 1420 },        -- Scarlet Cathedral
	[829] = { 1420 },        -- Scarlet Library
	[837] = { 1427, 1428 },  -- Upper Blackrock Spire: Blackrock Mountain
	[1603] = { 1423 },       -- Stratholme (Service Gate)
	[1607] = { 1440 },       -- Demon Fall Canyon: Ashenvale
	[1693] = { 1430 },       -- Karazhan Crypts: Deadwind Pass
	[1978] = { 1449 },       -- The Shaper's Terrace: Un'Goro Crater
	[1979] = { 1447 },       -- Blackmaw Hold: Azshara
	[1980] = { 1445 },       -- Alcaz Prison: Dustwallow Marsh
	[1981] = { 1437 },       -- Excavation Site: Wetlands
	[1982] = { 1420 },       -- Ruins of Lordaeron: Tirisfal Glades
	[1983] = { 1416 },       -- City of Dalaran: Alterac Mountains
	[1984] = { 1455 },       -- Hall of Thanes: Ironforge
	[1985] = { 1434 },       -- The Drowned City: Stranglethorn Vale
	[1986] = { 2548 },       -- Krol'dok Stronghold: Riverglades

	-- Raids
	[836] = { 1434 },        -- Zul'Gurub: Stranglethorn Vale
	[838] = { 1445 },        -- Onyxia's Lair: Dustwallow Marsh
	[839] = { 1427, 1428 },  -- Molten Core: Blackrock Mountain
	[840] = { 1427, 1428 },  -- Blackwing Lair: Blackrock Mountain
	[841] = { 1423 },        -- Naxxramas: Eastern Plaguelands
	[842] = { 1451 },        -- Ahn'Qiraj Ruins: Silithus
	[843] = { 1451 },        -- Ahn'Qiraj Temple: Silithus
	[1604] = { 1440 },       -- Blackfathom Deeps: Ashenvale
	[1605] = { 1426 },       -- Gnomeregan: Dun Morogh
	[1606] = { 1435 },       -- Sunken Temple: Swamp of Sorrows
	[1608] = { 1447 },       -- Storm Cliffs: Azshara
	[1609] = { 1419 },       -- The Tainted Scar: Blasted Lands
	[1611] = { 1451 },       -- The Crystal Vale: Silithus
	[1612] = { 1445 },       -- Onyxia's Lair: Dustwallow Marsh
	[1613] = { 1427, 1428 }, -- Molten Core: Blackrock Mountain
	[1614] = { 1451 },       -- Ahn'Qiraj Temple: Silithus
	[1615] = { 1451 },       -- Ahn'Qiraj Ruins: Silithus
	[1987] = { 2482 },       -- Hyjal Summit: Mount Hyjal
	[1988] = { 2482, 1452 }, -- The Barrow Deeps: Mount Hyjal, Winterspring
}

-------------------------------------------------------
---------- Names, from the client
-------------------------------------------------------
--- A name the client answered, or nil for anything that is not a non-empty
--- string. Neither API below carries a secret return; the check is for a
--- missing map.
local function UsableName(name)
	if type(name) ~= "string" or name == "" then
		return nil
	end
	return name
end

--- Every location name a player's row can carry, mapped to the zones it
--- stands for: name -> { zoneID, ... }, the home zone for a city.
---
--- A zone's name is C_Map.GetMapInfo's (MapDocumentation.lua: MayReturnNothing,
--- no secret return; the argument is our own ID). An instance's name is
--- GetRealZoneText of the activity's mapID (ZoneScriptDocumentation.lua; the
--- probe's P9), and stands for the activity's entrance zones. A zone's name
--- wins over an instance's of the same name. Asked every time a filter is
--- built, so nothing goes stale.
local function LocationZones()
	local zonesByName = {}
	for zoneID in pairs(ZONES) do
		local info = C_Map.GetMapInfo(zoneID)
		local name = info and UsableName(info.name)
		if name then
			zonesByName[name] = zonesByName[name] or {}
			table.insert(zonesByName[name], HomeZone(zoneID))
		end
	end

	local instanceZones = {}
	for activityID, entrances in pairs(ENTRANCES) do
		local info = C_LFGList.GetActivityInfoTable(activityID)
		local mapID = info and info.mapID
		if type(mapID) == "number" and mapID > 0 then
			local name = UsableName(GetRealZoneText(mapID))
			if name and not zonesByName[name] then
				instanceZones[name] = instanceZones[name] or {}
				for _, zoneID in ipairs(entrances) do
					table.insert(instanceZones[name], HomeZone(zoneID))
				end
			end
		end
	end
	for name, zones in pairs(instanceZones) do
		zonesByName[name] = zones
	end
	return zonesByName
end

-------------------------------------------------------
---------- The filter
-------------------------------------------------------
--- The entrance zones (home zones) of the activities in `activityIDs` that
--- have a known entrance, as a set, or nil when none has, or for no list.
--- Leaves the list as it is.
---
--- `activityIDs` is a readable list or nil: every caller reads it first
--- (the list panel through Readable; your own listing's is NeverSecret; the
--- ticks are our own), so it is tested for nil, never for a type
--- (lfgforever-code-style.md, Secret values).
local function EntranceZones(activityIDs)
	if activityIDs == nil then
		return nil
	end
	local zones, any = {}, false
	for _, activityID in ipairs(activityIDs) do
		local entrances = ENTRANCES[activityID]
		if entrances then
			for _, zoneID in ipairs(entrances) do
				zones[HomeZone(zoneID)] = true
				any = true
			end
		end
	end
	return any and zones or nil
end

--- The searcher's own dungeon (D1): the listing's activities, else the
--- ticked ones, each only when one of them has a known entrance. nil when
--- neither names one, and then each player is measured to their own listing.
---
--- GetActiveEntryInfo is SecretInChatMessagingLockdown and MayReturnNothing,
--- but its activityIDs field is NeverSecret (LFGListInfoDocumentation.lua:938),
--- so it is read as it is.
local function SearcherEntranceZones()
	local entry = C_LFGList.GetActiveEntryInfo()
	if entry then
		local zones = EntranceZones(entry.activityIDs)
		if zones then
			return zones
		end
	end
	return EntranceZones(LFGF.TickedActivityIDs())
end

--- Border crossings from the `targets` set to every zone it reaches in at
--- most `maxSteps`: zoneID -> steps. A zone not in the answer is further.
local function StepsFrom(targets, maxSteps)
	local steps, frontier = {}, {}
	for zoneID in pairs(targets) do
		steps[zoneID] = 0
		table.insert(frontier, zoneID)
	end
	for step = 1, maxSteps do
		local nextFrontier = {}
		for _, zoneID in ipairs(frontier) do
			for _, neighbour in ipairs(NEIGHBOURS[zoneID] or {}) do
				if steps[neighbour] == nil then
					steps[neighbour] = step
					table.insert(nextFrontier, neighbour)
				end
			end
		end
		frontier = nextFrontier
	end
	return steps
end

--- Whether any of `playerZones` is close enough to `targets` for `distance`.
local function Near(distance, playerZones, targets)
	local maxSteps = MAX_STEPS[distance]
	if maxSteps then
		local steps = StepsFrom(targets, maxSteps)
		for _, zoneID in ipairs(playerZones) do
			if steps[zoneID] then
				return true
			end
		end
		return false
	end

	-- Same continent: any entrance's continent. A zone on no continent
	-- (Zephras Isle) matches none.
	local continents = {}
	for zoneID in pairs(targets) do
		if ZONES[zoneID] then
			continents[ZONES[zoneID]] = true
		end
	end
	for _, zoneID in ipairs(playerZones) do
		if ZONES[zoneID] and continents[ZONES[zoneID]] then
			return true
		end
	end
	return false
end

--- The Dungeon distance filter for `distance` (a saved choice, read through
--- LFGF.DungeonDistanceKey), or nil for Anywhere, which narrows nothing.
---
--- The answer is `function(areaName, playerActivityIDs) -> boolean`: whether
--- the players list keeps a solo player whose row says `areaName` and who
--- listed `playerActivityIDs`, both already read through LFGF.Readable by the
--- caller (nil when hidden or missing). It keeps a player whose location it
--- cannot tell, or when no dungeon with a known entrance is named (D5).
---
--- The searcher's listing, the ticks and every name are read ONCE, here, so
--- one tree of results is judged by one dungeon.
function LFGF.DungeonDistanceFilter(distance)
	distance = LFGF.DungeonDistanceKey(distance)
	if distance == LFGF.DUNGEON_DISTANCE_DEFAULT then
		return nil
	end

	local zonesByName = LocationZones()
	local searcherTargets = SearcherEntranceZones()

	return function(areaName, playerActivityIDs)
		local playerZones = areaName ~= nil and zonesByName[areaName] or nil
		if playerZones == nil then
			return true
		end
		local targets = searcherTargets or EntranceZones(playerActivityIDs)
		if targets == nil then
			return true
		end
		return Near(distance, playerZones, targets)
	end
end
