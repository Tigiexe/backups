-- If we are on a SoD realm, ignore everything in this file
if C_Seasons and C_Seasons.GetActiveSeason and C_Seasons.GetActiveSeason() == 2 then return end

-----------------------------------------------------------------------
-- Upvalued Lua API.
-----------------------------------------------------------------------
local _G = getfenv(0)
local string = _G.string
local format = string.format

-- WoW

-- ----------------------------------------------------------------------------
-- AddOn namespace.
-- ----------------------------------------------------------------------------
local addonname = ...
local AtlasLoot = _G.AtlasLoot
local data = AtlasLoot.ItemDB:Add(addonname, 1, 1)

local MERCHANTS_FAVOR_ID = 12219 -- Native item using icon 135725 (Coin)

-----------------------------------------------------------------------
-- Tooltip Override: Replace Item 12219 with "Merchant's Favor"
-----------------------------------------------------------------------
pcall(function()
	if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, tooltipData)
			if not tooltipData or tooltipData.id ~= MERCHANTS_FAVOR_ID then return end

			local owner = tooltip and tooltip.GetOwner and tooltip:GetOwner()
			if not owner then return end

			local parent = owner.GetParent and owner:GetParent()
			local isSecButton = parent and parent.secButton == owner
			local isAtlasLoot = owner.__atlaslootinfo or (parent and parent.__atlaslootinfo)
			if not isAtlasLoot then
				local name = owner.GetName and owner:GetName()
				isAtlasLoot = name and name:sub(1, 9) == "AtlasLoot"
			end
			if not isAtlasLoot then return end

			local selected = AtlasLoot.db and AtlasLoot.db.GUI and AtlasLoot.db.GUI.selected
			local dataID = selected and selected[2]
			if not (isSecButton or dataID == "AzerothCommerceAuthority" or dataID == "DurotarSupplyLogistics") then
				return
			end

			tooltip:ClearLines()
			tooltip:AddLine("Merchant's Favor", 1, 1, 1)
			tooltip:AddLine("Currency", 0.6, 0.6, 0.6)
			tooltip:AddLine("Used to purchase goods from the Azeroth Commerce Authority.", 1, 0.82, 0, true)
		end)
	end
end)

local AL = AtlasLoot.Locales
local ALIL = AtlasLoot.IngameLocales
local NORMAL_DIFF = data:AddDifficulty(AL["Normal"], "n", 1, nil, true)
local ALLIANCE_DIFF
local HORDE_DIFF
local LOAD_DIFF
if UnitFactionGroup("player") == "Horde" then
	HORDE_DIFF = data:AddDifficulty(FACTION_HORDE, "horde", nil, 1)
	ALLIANCE_DIFF = data:AddDifficulty(FACTION_ALLIANCE, "alliance", nil, 1)
	LOAD_DIFF = HORDE_DIFF
else
	ALLIANCE_DIFF = data:AddDifficulty(FACTION_ALLIANCE, "alliance", nil, 1)
	HORDE_DIFF = data:AddDifficulty(FACTION_HORDE, "horde", nil, 1)
	LOAD_DIFF = ALLIANCE_DIFF
end

local NORMAL_ITTYPE = data:AddItemTableType("Item", "Item")

local QUEST_EXTRA_ITTYPE = data:AddExtraItemTableType("Quest")
local PRICE_EXTRA_ITTYPE = data:AddExtraItemTableType("Price")
local SET_EXTRA_ITTYPE = data:AddExtraItemTableType("Set")

local FOREVER_FACTIONS_CONTENT = data:AddContentType("Forever Factions", { 0.30, 0.50, 0.70, 1 })
local FOREVER_TRADING_FACTIONS_CONTENT = data:AddContentType("Forever Trading Factions", { 0.30, 0.50, 0.50, 1 })
local FACTIONS_CONTENT = data:AddContentType(AL["Factions"], ATLASLOOT_FACTION_COLOR)
local FACTIONS2_CONTENT = data:AddContentType(AL["Secondary factions"], { 0.1, 0.3, 0.1, 1 })

--[[
0 - Unknown
1 - Hated
2 - Hostile
3 - Unfriendly
4 - Neutral
5 - Friendly
6 - Honored
7 - Revered
8 - Exalted
]]                                                                                          --

local AD_INSIGNIA_FORMAT_BLUE, AD_INSIGNIA_FORMAT_EPIC = "|cff0070dd%d|r", "|cffa335ee%d|r" -- format(AD_INSIGNIA_FORMAT, 30)

data["BootyBay"] = {
	name = "Booty Bay",
	FactionID = 21,
	ContentType = FOREVER_FACTIONS_CONTENT,
	LoadDifficulty = LOAD_DIFF,
	items = {
		{ -- BB
			name = "Gezzy Gunkgear",
			[NORMAL_DIFF] = {
				{ 1, 274747 }, -- Soggy Boots
				{ 2, 274022 }, -- Tough Guy's Eyepatch
				{ 3, 274749 }, -- Souvenir Sea Shell
				{ 4, 274746 }, -- Sea Giant's Toe Ring
				{ 5, 274748 }, -- Booty Bay Bruiser's Buckshot
				{ 6, 274745 }, -- Deckswabber's Mitts
			},
		},
	},
}

data["ArgentDawn"] = {
	FactionID = 529,
	ContentType = FACTIONS_CONTENT,
	LoadDifficulty = LOAD_DIFF,
	items = {
		{ -- Exalted
			name = ALIL["Exalted"],
			[NORMAL_DIFF] = {
				{ 1,  "f529rep8" },
				{ 2,  18182 },                                                                                                                            -- Chromatic Mantle of the Dawn
				{ 17, 22523,     22524, [ATLASLOOT_IT_AMOUNT1] = format(AD_INSIGNIA_FORMAT_EPIC, 27), [ATLASLOOT_IT_AMOUNT2] = format(AD_INSIGNIA_FORMAT_EPIC, 27) }, -- Insignia of the Dawn / Crusade
				{ 18, 22523,     22524, [ATLASLOOT_IT_AMOUNT1] = format(AD_INSIGNIA_FORMAT_BLUE, 6),  [ATLASLOOT_IT_AMOUNT2] = format(AD_INSIGNIA_FORMAT_BLUE, 6) }, -- Insignia of the Dawn / Crusade
			},
		},
		{ -- Revered
			name = ALIL["Revered"],
			[NORMAL_DIFF] = {
				{ 1,  "f529rep7" },
				{ 2,  13810 },                                                                                                                            -- Blessed Sunfruit
				{ 3,  13813 },                                                                                                                            -- Blessed Sunfruit Juice
				{ 5,  19217 },                                                                                                                            -- Pattern: Argent Shoulders
				{ 6,  19329 },                                                                                                                            -- Pattern: Golden Mantle of the Dawn
				{ 7,  19205 },                                                                                                                            -- Plans: Gloves of the Dawn
				{ 8,  19447 },                                                                                                                            -- Formula: Enchant Bracer - Healing
				{ 10, 18171 },                                                                                                                            -- Arcane Mantle of the Dawn
				{ 11, 18169 },                                                                                                                            -- Flame Mantle of the Dawn
				{ 12, 18170 },                                                                                                                            -- Frost Mantle of the Dawn
				{ 13, 18172 },                                                                                                                            -- Nature Mantle of the Dawn
				{ 14, 18173 },                                                                                                                            -- Shadow Mantle of the Dawn
				{ 17, 22523,     22524, [ATLASLOOT_IT_AMOUNT1] = format(AD_INSIGNIA_FORMAT_EPIC, 45), [ATLASLOOT_IT_AMOUNT2] = format(AD_INSIGNIA_FORMAT_EPIC, 45) }, -- Insignia of the Dawn / Crusade
				{ 18, 22523,     22524, [ATLASLOOT_IT_AMOUNT1] = format(AD_INSIGNIA_FORMAT_BLUE, 7),  [ATLASLOOT_IT_AMOUNT2] = format(AD_INSIGNIA_FORMAT_BLUE, 7) }, -- Insignia of the Dawn / Crusade
			},
		},
		{ -- Honored
			name = ALIL["Honored"],
			[NORMAL_DIFF] = {
				{ 1,  "f529rep6" },
				{ 2,  19216 },                                                                                                                            -- Pattern: Argent Boots
				{ 3,  19328 },                                                                                                                            -- Pattern: Dawn Treaders
				{ 4,  19203 },                                                                                                                            -- Plans: Girdle of the Dawn
				{ 5,  19442 },                                                                                                                            -- Formula: Powerful Anti-Venom
				{ 6,  19446 },                                                                                                                            -- Formula: Enchant Bracer - Mana Regeneration
				{ 7,  13482 },                                                                                                                            -- Recipe: Transmute Air to Fire
				{ 17, 22523,     22524, [ATLASLOOT_IT_AMOUNT1] = format(AD_INSIGNIA_FORMAT_EPIC, 75), [ATLASLOOT_IT_AMOUNT2] = format(AD_INSIGNIA_FORMAT_EPIC, 75) }, -- Insignia of the Dawn / Crusade
				{ 18, 22523,     22524, [ATLASLOOT_IT_AMOUNT1] = format(AD_INSIGNIA_FORMAT_BLUE, 20), [ATLASLOOT_IT_AMOUNT2] = format(AD_INSIGNIA_FORMAT_BLUE, 20) }, -- Insignia of the Dawn / Crusade
			},
		},
		{ -- Friendly
			name = ALIL["Friendly"],
			[NORMAL_DIFF] = {
				{ 1,  "f529rep5" },
				{ 2,  13724 },                                                                                                                              -- Enriched Manna Biscuit
				{ 17, 22523,     22524, [ATLASLOOT_IT_AMOUNT1] = format(AD_INSIGNIA_FORMAT_EPIC, 110), [ATLASLOOT_IT_AMOUNT2] = format(AD_INSIGNIA_FORMAT_EPIC, 110) }, -- Insignia of the Dawn / Crusade
				{ 18, 22523,     22524, [ATLASLOOT_IT_AMOUNT1] = format(AD_INSIGNIA_FORMAT_BLUE, 30),  [ATLASLOOT_IT_AMOUNT2] = format(AD_INSIGNIA_FORMAT_BLUE, 30) }, -- Insignia of the Dawn / Crusade
			},
		},
	},
}

data["Timbermaw"] = {
	FactionID = 576,
	ContentType = FACTIONS_CONTENT,
	LoadDifficulty = LOAD_DIFF,
	items = {
		{ -- Exalted
			name = ALIL["Exalted"],
			[NORMAL_DIFF] = {
				{ 1, "f576rep8" },
				{ 2, 21326 }, -- Defender of the Timbermaw
			},
		},
		{ -- Revered
			name = ALIL["Revered"],
			[NORMAL_DIFF] = {
				{ 1, "f576rep7" },
				{ 2, 19218 }, -- Pattern: Mantle of the Timbermaw
				{ 3, 19327 }, -- Pattern: Timbermaw Brawlers
				{ 4, 19204 }, -- Plans: Heavy Timbermaw Boots
			},
		},
		{ -- Honored
			name = ALIL["Honored"],
			[NORMAL_DIFF] = {
				{ 1, "f576rep6" },
				{ 2, 16768 }, -- Furbolg Medicine Pouch
				{ 3, 16769 }, -- Furbolg Medicine Totem
				{ 4, 19202 }, -- Plans: Heavy Timbermaw Belt
				{ 5, 19326 }, -- Pattern: Might of the Timbermaw
				{ 6, 19215 }, -- Pattern: Wisdom of the Timbermaw
				{ 7, 19445 }, -- Formula: Enchant Weapon - Agility
			},
		},
		{ -- Friendly
			name = ALIL["Friendly"],
			[NORMAL_DIFF] = {
				{ 1, "f576rep5" },
				{ 2, 13484 }, -- Recipe: Transmute Earth to Water
				{ 3, 15754 }, -- Pattern: Warbear Woolies
				{ 4, 15742 }, -- Pattern: Warbear Harness
				{ 5, 22392 }, -- Formula: Enchant 2H Weapon - Agility
			},
		},
	},
}

data["ThoriumBrotherhood"] = {
	FactionID = 59,
	ContentType = FACTIONS_CONTENT,
	LoadDifficulty = LOAD_DIFF,
	items = {
		{ -- Exalted
			name = ALIL["Exalted"],
			[NORMAL_DIFF] = {
				{ 1, "f59rep8" },
				{ 2, 20040 }, -- Plans: Dark Iron Boots
				{ 3, 19210 }, -- Plans: Ebon Hand
				{ 4, 19211 }, -- Plans: Blackguard
				{ 5, 19212 }, -- Plans: Nightfall
			},
		},
		{ -- Revered
			name = ALIL["Revered"],
			[NORMAL_DIFF] = {
				{ 1,  "f59rep7" },
				{ 2,  19220 }, -- Pattern: Flarecore Leggings
				{ 3,  19333 }, -- Pattern: Molten Belt
				{ 4,  19332 }, -- Pattern: Corehound Belt
				{ 5,  17053 }, -- Plans: Fiery Chain Shoulders
				{ 6,  19331 }, -- Pattern: Chromatic Gauntlets
				{ 7,  19207 }, -- Plans: Dark Iron Gauntlets
				{ 8,  17052 }, -- Plans: Dark Iron Leggings
				{ 9,  19208 }, -- Plans: Black Amnesty
				{ 10, 19209 }, -- Plans: Blackfury
				{ 11, 19449 }, -- Formula: Enchant Weapon - Mighty Intellect
			},
		},
		{ -- Honored
			name = ALIL["Honored"],
			[NORMAL_DIFF] = {
				{ 1,  "f59rep6" },
				{ 2,  17017 }, -- Pattern: Flarecore Mantle
				{ 3,  19219 }, -- Pattern: Flarecore Robe
				{ 4,  19330 }, -- Pattern: Lava Belt
				{ 5,  17049 }, -- Plans: Fiery Chain Girdle
				{ 6,  17025 }, -- Pattern: Black Dragonscale Boots
				{ 7,  19206 }, -- Plans: Dark Iron Helm
				{ 8,  17059 }, -- Plans: Dark Iron Reaver
				{ 9,  17060 }, -- Plans: Dark Iron Destroyer
				{ 10, 19448 }, -- Formula: Enchant Weapon - Mighty Spirit
			},
		},
		{ -- Friendly
			name = ALIL["Friendly"],
			[NORMAL_DIFF] = {
				{ 1, "f59rep5" },
				{ 2, 17018 }, -- Pattern: Flarecore Gloves
				{ 3, 17023 }, -- Pattern: Molten Helm
				{ 4, 17022 }, -- Pattern: Corehound Boots
				{ 5, 17051 }, -- Plans: Dark Iron Bracers
				{ 6, 20761 }, -- Recipe: Transmute Elemental Fire
				{ 7, 19444 }, -- Formula: Enchant Weapon - Strength
			},
		},
	},
}

data["CenarionCircle"] = {
	FactionID = 609,
	ContentType = FACTIONS_CONTENT,
	LoadDifficulty = LOAD_DIFF,
	items = {
		{ -- Exalted
			name = ALIL["Exalted"],
			[NORMAL_DIFF] = {
				{ 1,  "f609rep8" },
				{ 2,  20382 }, -- Pattern: Dreamscale Breastplate
				{ 17, 21188 }, -- Fist of Cenarius
				{ 18, 21180 }, -- Earthstrike
				{ 19, 21190 }, -- Wrath of Cenarius
			},
		},
		{ -- Revered
			name = ALIL["Revered"],
			[NORMAL_DIFF] = {
				{ 1,  "f609rep7" },
				{ 2,  22683 }, -- Pattern: Gaea's Embrace
				{ 3,  22312 }, -- Pattern: Satchel of Cenarius
				{ 4,  22774 }, -- Pattern: Sylvan Vest
				{ 5,  22771 }, -- Pattern: Bramblewood Helm
				{ 6,  20508 }, -- Pattern: Spitfire Breastplate
				{ 7,  20511 }, -- Pattern: Sandstalker Breastplate
				{ 8,  22766 }, -- Plans: Ironvine Breastplate
				{ 9,  22219 }, -- Plans: Jagged Obsidian Shield
				{ 17, 21184 }, -- Deeprock Bracers
				{ 18, 21186 }, -- Rockfury Bracers
				{ 19, 21185 }, -- Earthcalm Orb
				{ 20, 21189 }, -- Might of Cenarius
			},
		},
		{ -- Honored
			name = ALIL["Honored"],
			[NORMAL_DIFF] = {
				{ 1,  "f609rep6" },
				{ 2,  22773 }, -- Pattern: Sylvan Crown
				{ 3,  22770 }, -- Pattern: Bramblewood Boots
				{ 4,  20507 }, -- Pattern: Spitfire Gauntlets
				{ 5,  20510 }, -- Pattern: Sandstalker Gauntlets
				{ 6,  22767 }, -- Plans: Ironvine Gloves
				{ 7,  22214 }, -- Plans: Light Obsidian Belt
				{ 8,  20733 }, -- Formula: Enchant Cloak - Greater Nature Resistance
				{ 17, 21181 }, -- Grace of Earth
				{ 18, 21183 }, -- Earthpower Vest
				{ 19, 21182 }, -- Band of Earthen Might
			},
		},
		{ -- Friendly
			name = ALIL["Friendly"],
			[NORMAL_DIFF] = {
				{ 1,  "f609rep5" },
				{ 2,  22772 }, -- Pattern: Sylvan Shoulders
				{ 3,  22310 }, -- Pattern: Cenarion Herb Bag
				{ 4,  22769 }, -- Pattern: Bramblewood Belt
				{ 5,  20506 }, -- Pattern: Spitfire Bracers
				{ 6,  20509 }, -- Pattern: Sandstalker Bracers
				{ 7,  22768 }, -- Plans: Ironvine Belt
				{ 8,  22209 }, -- Plans: Heavy Obsidian Belt
				{ 9,  20732 }, -- Formula: Enchant Cloak - Greater Fire Resistance
				{ 17, 21178 }, -- Gloves of Earthen Power
				{ 18, 21187 }, -- Earthweave Cloak
				{ 19, 21179 }, -- Band of Earthen Wrath
			},
		},
	},
}

data["ZandalarTribe"] = {
	FactionID = 270,
	ContentType = FACTIONS_CONTENT,
	LoadDifficulty = LOAD_DIFF,
	items = {
		{ -- Exalted
			name = ALIL["Exalted"],
			[NORMAL_DIFF] = {
				{ 1, "f270rep8" },
				{ 2, 20013 }, -- Recipe: Living Action Potion
				{ 3, 20077 }, -- Zandalar Signet of Might
				{ 4, 20076 }, -- Zandalar Signet of Mojo
				{ 5, 20078 }, -- Zandalar Signet of Serenity
			},
		},
		{ -- Revered
			name = ALIL["Revered"],
			[NORMAL_DIFF] = {
				{ 1,  "f270rep7" },
				{ 2,  19764 }, -- Pattern: Bloodvine Vest
				{ 3,  19769 }, -- Pattern: Primal Batskin Jerkin
				{ 4,  19772 }, -- Pattern: Blood Tiger Breastplate
				{ 5,  19776 }, -- Plans: Bloodsoul Breastplate
				{ 6,  19779 }, -- Plans: Darksoul Breastplate
				{ 7,  20011 }, -- Recipe: Mageblood Potion
				{ 17, 20080 }, -- Sheen of Zanza
				{ 18, 20079 }, -- Spirit of Zanza
				{ 19, 20081 }, -- Swiftness of Zanza
			},
		},
		{ -- Honored
			name = ALIL["Honored"],
			[NORMAL_DIFF] = {
				{ 1,  "f270rep6" },
				{ 2,  19765 }, -- Pattern: Bloodvine Leggings
				{ 3,  20000 }, -- Schematic: Bloodvine Goggles
				{ 4,  19770 }, -- Pattern: Primal Batskin Gloves
				{ 5,  19773 }, -- Pattern: Blood Tiger Shoulders
				{ 6,  19777 }, -- Plans: Bloodsoul Shoulders
				{ 7,  19780 }, -- Plans: Darksoul Leggings
				{ 8,  20014 }, -- Recipe: Major Troll's Blood Potion
				{ 9,  20756 }, -- Formula: Brilliant Wizard Oil
				{ 10, 20031 }, -- Essence Mango
			},
		},
		{ -- Friendly
			name = ALIL["Friendly"],
			[NORMAL_DIFF] = {
				{ 1, "f270rep5" },
				{ 2, 19766 }, -- Pattern: Bloodvine Boots
				{ 3, 19771 }, -- Pattern: Primal Batskin Bracers
				{ 4, 20001 }, -- Schematic: Bloodvine Lens
				{ 5, 19778 }, -- Plans: Bloodsoul Gauntlets
				{ 6, 19781 }, -- Plans: Darksoul Shoulders
				{ 7, 20012 }, -- Recipe: Greater Dreamless Sleep
				{ 8, 20757 }, -- Formula: Brilliant Mana Oil
			},
		},
	},
}

data["BroodOfNozdormu"] = {
	FactionID = 910,
	ContentType = FACTIONS_CONTENT,
	LoadDifficulty = LOAD_DIFF,
	items = {
		{ -- Exalted
			name = ALIL["Exalted"],
			[NORMAL_DIFF] = {
				{ 1, "f910rep8" },
				{ 2, 21210 }, --Signet Ring of the Bronze Dragonflight / 80
				{ 3, 21205 }, --Signet Ring of the Bronze Dragonflight / 80
				{ 4, 21200 }, --Signet Ring of the Bronze Dragonflight / 80
			},
		},
		{ -- Revered
			name = ALIL["Revered"],
			[NORMAL_DIFF] = {
				{ 1, "f910rep7" },
				{ 2, 21209 }, --Signet Ring of the Bronze Dragonflight / 75
				{ 3, 21204 }, --Signet Ring of the Bronze Dragonflight / 75
				{ 4, 21199 }, --Signet Ring of the Bronze Dragonflight / 75
			},
		},
		{ -- Honored
			name = ALIL["Honored"],
			[NORMAL_DIFF] = {
				{ 1, "f910rep6" },
				{ 2, 21208 }, --Signet Ring of the Bronze Dragonflight / 70
				{ 3, 21203 }, --Signet Ring of the Bronze Dragonflight / 70
				{ 4, 21198 }, --Signet Ring of the Bronze Dragonflight / 70
			},
		},
		{ -- Friendly
			name = ALIL["Friendly"],
			[NORMAL_DIFF] = {
				{ 1, "f910rep5" },
				{ 2, 21207 }, --Signet Ring of the Bronze Dragonflight / 65
				{ 3, 21202 }, --Signet Ring of the Bronze Dragonflight / 65
				{ 4, 21197 }, --Signet Ring of the Bronze Dragonflight / 65
			},
		},
		{ -- Neutral
			name = ALIL["Neutral"],
			[NORMAL_DIFF] = {
				{ 1, "f910rep4" },
				{ 2, 21206 }, --Signet Ring of the Bronze Dragonflight / 60
				{ 3, 21201 }, --Signet Ring of the Bronze Dragonflight / 60
				{ 4, 21196 }, --Signet Ring of the Bronze Dragonflight / 60
			},
		},
	},
}

data["HydraxianWaterlords"] = {
	FactionID = 749,
	ContentType = FACTIONS_CONTENT,
	LoadDifficulty = LOAD_DIFF,
	items = {
		{ -- Revered
			name = ALIL["Revered"],
			[NORMAL_DIFF] = {
				{ 1,  "f749rep7" },
				{ 2,  22687 }, -- Pattern: Glacial Wrists
				{ 3,  22698 }, -- Pattern: Icy Scale Bracers
				{ 4,  22705 }, -- Plans: Icebane Bracers
				{ 5,  22695 }, -- Pattern: Polar Bracers
				{ 17, 22754 }, -- Eternal Quintessence
			},
		},
		{ -- Honored
			name = ALIL["Honored"],
			[NORMAL_DIFF] = {
				{ 1, "f749rep6" },
				{ 2, 17333 }, -- Aqual Quintessence
			},
		},
	},
}

data["BloodsailBuccaneers"] = {
	FactionID = 87,
	ContentType = FACTIONS2_CONTENT,
	LoadDifficulty = LOAD_DIFF,
	items = {
		{ -- Friendly
			name = ALIL["Friendly"],
			[NORMAL_DIFF] = {
				{ 1, "f87rep5" },
				{ 2, 12185 }, -- Bloodsail Admiral's Hat
				{ 3, 22742 }, -- Bloodsail Shirt
				{ 4, 22743 }, -- Bloodsail Sash
				{ 5, 22745 }, -- Bloodsail Pants
			},
		},
	},
}

data["WintersaberTrainers"] = {
	FactionID = 589,
	ContentType = FACTIONS2_CONTENT,
	LoadDifficulty = LOAD_DIFF,
	items = {
		{ -- Exalted
			name = ALIL["Exalted"],
			[ALLIANCE_DIFF] = {
				{ 1, "f589rep8", [ATLASLOOT_IT_ALLIANCE] = true },
				{ 2, 13086,      [ATLASLOOT_IT_ALLIANCE] = true }, -- Reins of the Winterspring Frostsaber
			},
		},
	},
}

data["NightclawDruids"] = {
	name = "Nightclaw Druids",
	FactionID = 2758,
	ContentType = FOREVER_FACTIONS_CONTENT,
	LoadDifficulty = LOAD_DIFF,
	items = {
		{ -- Patterns
			name = "Cloudy Crafting Patterns",
			[NORMAL_DIFF] = {
				{ 1,  276941 }, -- Pattern: Cloudy Windraveled Armguards
				{ 2,  276935 }, -- Pattern: Cloudy Gustwoven Bracers
				{ 3,  276948 }, -- Pattern: Cloudy Stormsewn Handwraps
				{ 4,  276931 }, -- Plans: Cloudy Skyforged Chain
				{ 5,  276946 }, -- Pattern: Cloudy Stormsewn Vest
				{ 6,  276937 }, -- Pattern: Cloudy Gustwoven Belt
				{ 7,  276951 }, -- Pattern: Cloudy Stormsewn Shoes
				{ 8,  276930 }, -- Plans: Cloudy Skyforged Gauntlets
				{ 9,  276943 }, -- Pattern: Cloudy Windraveled Strap
				{ 10, 276947 }, -- Pattern: Cloudy Stormsewn Cuffs
				{ 11, 276933 }, -- Plans: Cloudy Skyforged Greaves
				{ 12, 276928 }, -- Plans: Cloudy Skyforged Chainmail
				{ 13, 276942 }, -- Pattern: Cloudy Windraveled Mitts
				{ 14, 276939 }, -- Pattern: Cloudy Gustwoven Boots
				{ 15, 276949 }, -- Pattern: Cloudy Stormsewn Cord
				{ 16, 276934 }, -- Pattern: Cloudy Gustwoven Harness
				{ 17, 276944 }, -- Pattern: Cloudy Windraveled Pants
				{ 18, 276936 }, -- Pattern: Cloudy Gustwoven Gloves
				{ 19, 276929 }, -- Plans: Cloudy Skyforged Wristguards
				{ 20, 276940 }, -- Pattern: Cloudy Windraveled Jerkin
				{ 21, 276950 }, -- Pattern: Cloudy Stormsewn Leggings
				{ 22, 276932 }, -- Plans: Cloudy Skyforged Legguards
				{ 23, 276945 }, -- Pattern: Cloudy Windraveled Footwraps
				{ 24, 276938 }, -- Pattern: Cloudy Gustwoven Trousers
			},
		},
		{ -- Patterns
			name = "Azure Crafting Patterns",
			[NORMAL_DIFF] = {
				{ 1,  276967 }, -- Pattern: Azure Windraveled Strap
				{ 2,  276955 }, -- Plans: Azure Skyforged Chain
				{ 3,  276961 }, -- Pattern: Azure Gustwoven Belt
				{ 4,  276974 }, -- Pattern: Azure Stormsewn Leggings
				{ 5,  276953 }, -- Plans: Azure Skyforged Wristguards
				{ 6,  276963 }, -- Pattern: Azure Gustwoven Boots
				{ 7,  276966 }, -- Pattern: Azure Windraveled Mitts
				{ 8,  276971 }, -- Pattern: Azure Stormsewn Cuffs
				{ 9,  276958 }, -- Pattern: Azure Gustwoven Harness
				{ 10, 276975 }, -- Pattern: Azure Stormsewn Shoes
				{ 11, 276964 }, -- Pattern: Azure Windraveled Jerkin
				{ 12, 276952 }, -- Plans: Azure Skyforged Chainmail
				{ 13, 276960 }, -- Pattern: Azure Gustwoven Gloves
				{ 14, 276969 }, -- Pattern: Azure Windraveled Footwraps
				{ 15, 276973 }, -- Pattern: Azure Stormsewn Cord
				{ 16, 276954 }, -- Plans: Azure Skyforged Gauntlets
				{ 17, 276965 }, -- Pattern: Azure Windraveled Armguards
				{ 18, 276957 }, -- Plans: Azure Skyforged Greaves
				{ 19, 276970 }, -- Pattern: Azure Stormsewn Vest
				{ 20, 276959 }, -- Pattern: Azure Gustwoven Bracers
				{ 21, 276968 }, -- Pattern: Azure Windraveled Pants
				{ 22, 276972 }, -- Pattern: Azure Stormsewn Handwraps
				{ 23, 276956 }, -- Plans: Azure Skyforged Legguards
				{ 24, 276962 }, -- Pattern: Azure Gustwoven Trousers
			},
		},
		{ -- Misc
			name = "Misc",
			[NORMAL_DIFF] = {
				{ 1, 280363 }, -- Nightclaw Mantle
				{ 2, 280347 }, -- Shadowgale Squirrel
			},
		},
	},
}

data["EarthenRing"] = {
	name = "Earthen Ring (Horde)",
	FactionID = 2787,
	ContentType = FOREVER_FACTIONS_CONTENT,
	LoadDifficulty = LOAD_DIFF,
	items = {
		{ -- SP
			name = "Sutara Plainstalker",
			[NORMAL_DIFF] = {
				{ 1, 276978 }, -- Pattern: Cloudy Gustwoven Hood
				{ 2, 276983 }, -- Pattern: Cloudy Stormsewn Epaulets
				{ 3, 276976 }, -- Plans: Cloudy Skyforged Helm
				{ 4, 276981 }, -- Pattern: Cloudy Windraveled Drapes
				{ 5, 276979 }, -- Pattern: Cloudy Gustwoven Spaulders
				{ 6, 276977 }, -- Plans: Cloudy Skyforged Pauldrons
				{ 7, 276982 }, -- Pattern: Cloudy Stormsewn Cowl
				{ 8, 276980 }, -- Pattern: Cloudy Windraveled Cover
			},
		},
	},
}

data["KirinTor"] = {
	name = "Kirin Tor (Alliance)",
	FactionID = 2740,
	ContentType = FOREVER_FACTIONS_CONTENT,
	LoadDifficulty = LOAD_DIFF,
	items = {
		{ -- AA
			name = "Archmage Alvareaux",
			[NORMAL_DIFF] = {
				{ 1, 276989 }, -- Pattern: Azure Windraveled Drapes
				{ 2, 276986 }, -- Pattern: Azure Gustwoven Hood
				{ 3, 276984 }, -- Plans: Azure Skyforged Helm
				{ 4, 285327 }, -- Kirin Tor Tabard
				{ 5, 276987 }, -- Pattern: Azure Gustwoven Spaulders
				{ 6, 276991 }, -- Pattern: Azure Stormsewn Epaulets
				{ 7, 276985 }, -- Plans: Azure Skyforged Pauldrons
				{ 8, 276990 }, -- Pattern: Azure Stormsewn Cowl
				{ 9, 276988 }, -- Pattern: Azure Windraveled Cover
			},
		},
	},
}

data["TheWatchers"] = {
	name = "The Watchers",
	FactionID = 2819,
	ContentType = FOREVER_FACTIONS_CONTENT,
	LoadDifficulty = LOAD_DIFF,
		items = {
		{ 
			name = ALIL["Friendly"],
			[NORMAL_DIFF] = {
				{ 1,  275968 }, -- Initiate's Signet of Ferocity
				{ 2,  275969 }, -- Initiate's Signet of Brilliance
				{ 3,  275970 }, -- Initiate's Signet of Resolve
				{ 4,  275971 }, -- Initiate's Signet of Vigilance
			},
		},
		{ 
			name = ALIL["Honored"],
			[NORMAL_DIFF] = {
				{ 1,  275972 }, -- Tracker's Signet of Ferocity
				{ 2,  275973 }, -- Tracker's Signet of Brilliance
				{ 3,  275974 }, -- Tracker's Signet of Resolve
				{ 4, 275975 }, -- Tracker's Signet of Vigilance
				{ 6, 277153 }, -- Intricate Filigree
				{ 7, 277519 }, -- Nelanna's Enchanted Jewel
			},
		},
		{ 
			name = ALIL["Revered"],
			[NORMAL_DIFF] = {
				{ 1, 275976 }, -- Watcher's Signet of Ferocity
				{ 2, 275977 }, -- Watcher's Signet of Brilliance
				{ 3, 275979 }, -- Watcher's Signet of Resolve
				{ 4, 275980 }, -- Watcher's Signet of Vigilance
			},
		},
		{ 
			name = ALIL["Exalted"],
			[NORMAL_DIFF] = {
				{ 1, 275981 }, -- Warden's Signet of Ferocity
				{ 2, 275982 }, -- Warden's Signet of Brilliance
				{ 3, 275983 }, -- Warden's Signet of Resolve
				{ 4, 275984 }, -- Warden's Signet of Vigilance
			},
		},
	},
}

data["GuardiansOfHyjal"] = {
	name = "Guardians of Hyjal",
	FactionID = 2765,
	ContentType = FOREVER_FACTIONS_CONTENT,
	LoadDifficulty = LOAD_DIFF,
	items = {
		{ -- RS
			name = "Rhylin Stonethorn",
			[NORMAL_DIFF] = {
				{ 1, 274379 }, -- Rousing Seed Pod
				{ 2, 274025 }, -- Guardians of Hyjal Tabard
			},
		},
	},
}

data["Powderfuse"] = {
	name = "Powderfuse",
	FactionID = 2827,
	ContentType = FOREVER_FACTIONS_CONTENT,
	LoadDifficulty = LOAD_DIFF,
	items = {
		{ -- FF
			name = "Friz Frazzlespark",
			[NORMAL_DIFF] = {
				{ 1, 276202 }, -- Disengagement Ring
				{ 2, 276204 }, -- Thrash's Trash
				{ 3, 276199 }, -- Haughty Fellow's Monocle
				{ 4, 276203 }, -- Primitive Fishing Pole
				{ 5, 276201 }, -- Misplaced Pantaloons
				{ 6, 276200 }, -- Crawler's Clackers
			},
		},
	},
}

data["Gadgetzan"] = {
	name = "Gadgetzan",
	FactionID = 369,
	ContentType = FOREVER_FACTIONS_CONTENT,
	LoadDifficulty = LOAD_DIFF,
	items = {
		{ -- R
			name = "Rettrick",
			[NORMAL_DIFF] = {
				{ 1, 274753 }, -- Jhordy's Misplaced Screwdriver
				{ 2, 274751 }, -- Sunburn Spaulders
				{ 3, 274023 }, -- Stolen Wastewander Cowl
				{ 4, 274754 }, -- Suspicious Spare Part
				{ 5, 274750 }, -- Reflective Wristguards
				{ 6, 274752 }, -- Sandstorm Cover
			},
		},
	},
}

data["Ratchet"] = {
	name = "Ratchet",
	FactionID = 470,
	ContentType = FOREVER_FACTIONS_CONTENT,
	LoadDifficulty = LOAD_DIFF,
	items = {
		{ -- WS
			name = "Winklespark",
			[NORMAL_DIFF] = {
				{ 1, 274744 }, -- Barrens Basher
				{ 2, 274741 }, -- Rumpled Kilt
				{ 3, 274021 }, -- Barrens Headband
				{ 4, 274743 }, -- Defective Samophlange
				{ 5, 274740 }, -- Quilted Cloak
				{ 6, 274742 }, -- Ratchet Wristwraps
			},
		},
	},
}

data["Everlook"] = {
	name = "Everlook",
	FactionID = 577,
	ContentType = FOREVER_FACTIONS_CONTENT,
	LoadDifficulty = LOAD_DIFF,
	items = {
		{ -- Zippie Fizzbolt
			name = "Zippie Fizzbolt",
			[NORMAL_DIFF] = {
				{ 1, 274757 }, -- Substandard Belt Chain
				{ 2, 274761 }, -- Parachute-Priest Pager
				{ 3, 274024 }, -- Fizzbolt's Fashionable Fedora
				{ 4, 274756 }, -- Impractical Headwarmer
				{ 5, 274759 }, -- Everlook Pathcarver
				{ 6, 274755 }, -- Steamwheedle Grips
				{ 7, 274758 }, -- Coldmetal Guard
				{ 8, 274760 }, -- Everlook Delivery Bot
			},
		},
	},
}

data["BarkskinBurrow"] = {
	name = "Barkskin Burrow",
	FactionID = 2747,
	ContentType = FOREVER_FACTIONS_CONTENT,
	LoadDifficulty = LOAD_DIFF,
	items = {
		{ 
			name = ALIL["Exalted"],
			[NORMAL_DIFF] = {
				{ 1, 13517 },  -- Recipe: Alchemist's Stone
				{ 2, 268873 }, -- Defender of the Barkskin
				{ 3, 263439 }, -- Deadwood Tribal Beads
			},
		},
		{ 
			name = ALIL["Revered"],
			[NORMAL_DIFF] = {
				{ 1, 274420 }, -- Wisepaw Totem
				{ 2, 274417 }, -- Barkskin Baubles
				{ 3, 263439 }, -- Deadwood Tribal Beads
				{ 4, 274419 }, -- Bear Poking Stick
				{ 5, 274418 }, -- Burrow Barricade
			},
		},
		{ 
			name = ALIL["Honored"],
			[NORMAL_DIFF] = {
				{ 1, 274424 }, -- Formula: Enchant Gloves - Lotus Claw
				{ 2, 262801 }, -- Barkskin Satchel
				{ 3, 263439 }, -- Deadwood Tribal Beads
				{ 4, 254134 }, -- Pattern: Mooncloth Reagent Bag
			},
		},
		{ 
			name = ALIL["Friendly"],
			[NORMAL_DIFF] = {
				{ 1, 263439 }, -- Deadwood Tribal Beads
				{ 2, 274415 }, -- Recipe: Sweetpaw Jam
			},
		},
		{ 
			name = AL["Quest Reward"],
			[NORMAL_DIFF] = {
				{ 1, 275293 }, -- Barkskin Scepter
				{ 2, 275390 }, -- Shallow Bindings
				{ 3, 18253 },  -- Major Rejuvenation Potion
				{ 4, 267341 }, -- Sweetpaw Jam
				{ 5, 275296 }, -- Deadwood Boomstick
				{ 6, 269741 }, -- Scented Runewood Brooch
				{ 7, 275434 }, -- Murkborn Girdle
				{ 8, 275291 }, -- Staff of the Deeproar
			},
		},
	},
}

data["AzerothCommerceAuthority"] = {
	name = "Azeroth Commerce Authority (Alliance)",
	FactionID = 2586,
	ContentType = FOREVER_TRADING_FACTIONS_CONTENT,
	LoadDifficulty = LOAD_DIFF,
	items = {
		{ -- General Rewards, Mounts & Certifications
			name = "Mounts & Reputation Rewards",
			[NORMAL_DIFF] = {
				{ 1,  262766, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 6000 }, -- Reins of the Pack Kodo
				{ 2,  284664, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1500 }, -- Packmule Treat
				{ 3,  262765, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 200 },  -- Azeroth Commerce Authority Tabard
				{ 4,  270888, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1200 }, -- Advertising License Application
				{ 5,  262902, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 15 },   -- Forged Delivery Receipt
				{ 16, 271621, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1000 }, -- Alchemy Certification
				{ 17, 271622, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1000 }, -- Blacksmithing Certification
				{ 18, 271624, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1000 }, -- Enchanting Certification
				{ 19, 271625, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1000 }, -- Engineering Certification
				{ 20, 271626, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1000 }, -- Leatherworking Certification
				{ 21, 271627, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1000 }, -- Tailoring Certification
			},
		},
		{ -- Alchemy
			name = "Alchemy",
			[NORMAL_DIFF] = {
				{ 1,  250381, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Recipe: Elixir of Lesser Spirit
				{ 2,  250376, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Recipe: Lesser Mageblood Elixir
				{ 3,  250388, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Recipe: Elixir of Lesser Intellect
				{ 4,  250367, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Recipe: Lesser Cleric's Elixir
				{ 5,  250378, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Recipe: Lesser Arcane Elixir
				{ 6,  250990, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Recipe: Mender's Potion
				{ 7,  250978, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Recipe: Spellblasting Potion
				{ 8,  250984, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Recipe: Frenzy Potion
				{ 9,  250383, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 },  -- Recipe: Elixir of Greater Spirit
				{ 10, 250377, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 },  -- Recipe: Greater Mageblood Elixir
				{ 11, 250996, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 },  -- Recipe: Disorienting Smog Potion
				{ 12, 250369, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 },  -- Recipe: Greater Cleric's Elixir
				{ 13, 250371, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 },  -- Recipe: Elixir of Greater Fortitude
				{ 14, 250997, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 },  -- Recipe: Dragonfire Potion
				{ 15, 250365, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Recipe: Elixir of the Phalanx
				{ 16, 250995, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Recipe: Caustic Smog Potion
				{ 17, 250364, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Recipe: Elixir of Cunning
				{ 18, 250386, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Recipe: Elixir of Ferocity
				{ 19, 250374, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Recipe: Elixir of Sages
				{ 20, 250384, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Recipe: Elixir of the Whale
				{ 21, 250994, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Recipe: Potion of Venomous Blood
				{ 22, 250373, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Recipe: Elixir of the Owl
				{ 23, 250993, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Recipe: Major Mender's Potion
				{ 24, 250998, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Recipe: Potion of Elemental Purging
				{ 25, 250379, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Recipe: Elixir of Nature Power
				{ 26, 250372, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Recipe: Elixir of Wicked Regeneration
				{ 27, 250981, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Recipe: Major Spellblasting Potion
				{ 28, 250987, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Recipe: Major Frenzy Potion
				{ 29, 250387, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Recipe: Elixir of the Grizzly
				{ 30, 271621, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1000 }, -- Alchemy Certification
			},
		},
		{ -- Blacksmithing (Skill 45 - 125)
			name = "Blacksmithing (45-125)",
			[NORMAL_DIFF] = {
				{ 1,  251368, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Acolyte's Chain Belt
				{ 2,  251369, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Crusader's Chain Belt
				{ 3,  251366, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Guard's Chain Belt
				{ 4,  251367, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Protector's Chain Belt
				{ 5,  251365, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Veteran's Chain Belt
				{ 6,  251363, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Acolyte's Gloves
				{ 7,  251364, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Crusader's Gloves
				{ 8,  251361, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Guard's Gloves
				{ 9,  251362, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Protector's Gloves
				{ 10, 251360, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Veteran's Gloves
				{ 11, 251358, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Acolyte's Boots
				{ 12, 251359, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Crusader's Boots
				{ 13, 251356, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Guard's Boots
				{ 14, 251357, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Protector's Boots
				{ 15, 251355, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Veteran's Boots
				{ 16, 251383, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Acolyte's Silvered Chain Helm
				{ 17, 251384, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Crusader's Silvered Chain Helm
				{ 18, 251381, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Guard's Silvered Chain Helm
				{ 19, 251382, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Protector's Silvered Chain Helm
				{ 20, 251380, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Veteran's Silvered Chain Helm
				{ 21, 251373, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Acolyte's Silvered Chain Shirt
				{ 22, 251374, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Crusader's Silvered Chain Shirt
				{ 23, 251371, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Guard's Silvered Chain Shirt
				{ 24, 251372, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Protector's Silvered Chain Shirt
				{ 25, 251370, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Veteran's Silvered Chain Shirt
				{ 26, 251378, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Acolyte's Silvered Chain Leggings
				{ 27, 251379, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Crusader's Silvered Chain Leggings
				{ 28, 251376, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Guard's Silvered Chain Leggings
				{ 29, 251377, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Protector's Silvered Chain Leggings
				{ 30, 251375, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Veteran's Silvered Chain Leggings
			},
		},
		{ -- Blacksmithing (Skill 175 - 240)
			name = "Blacksmithing (175-240)",
			[NORMAL_DIFF] = {
				{ 1,  251422, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Plans: Justicar's Gauntlet
				{ 2,  251418, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Plans: Officer's Gauntlet
				{ 3,  251421, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Plans: Prefect's Gauntlet
				{ 4,  251419, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Plans: Sentinel's Gauntlet
				{ 5,  251420, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Plans: Warder's Gauntlet
				{ 6,  251432, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Plans: Justicar's Pauldrons
				{ 7,  251428, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Plans: Officer's Pauldrons
				{ 8,  251431, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Plans: Prefect's Pauldrons
				{ 9,  251429, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Plans: Sentinel's Pauldrons
				{ 10, 251430, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Plans: Warder's Pauldrons
				{ 11, 251437, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Plans: Justicar's Wristguards
				{ 12, 251433, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Plans: Officer's Wristguard
				{ 13, 251436, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Plans: Prefect's Wristguard
				{ 14, 251434, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Plans: Sentinel's Wristguard
				{ 15, 251435, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Plans: Warder's Wristguard
				{ 16, 251417, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Plans: Justicar's Sabatons
				{ 17, 251413, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Plans: Officer's Sabatons
				{ 18, 251416, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Plans: Prefect's Sabatons
				{ 19, 251414, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Plans: Sentinel's Sabatons
				{ 20, 251415, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Plans: Warder's Sabatons
			},
		},
		{ -- Blacksmithing (Skill 250 - 300)
			name = "Blacksmithing (250-300)",
			[NORMAL_DIFF] = {
				{ 1,  251427, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Plans: Justicar's Waistguard
				{ 2,  251423, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Plans: Officer's Waistguard
				{ 3,  251426, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Plans: Prefect's Waistguard
				{ 4,  251424, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Plans: Sentinel's Waistguard
				{ 5,  251425, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Plans: Warder's Waistguard
				{ 6,  251466, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Plans: Thorium Cestus
				{ 7,  251465, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Plans: Thorium Greatmace
				{ 8,  251447, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 },  -- Plans: Enriched Thorium Breastplate
				{ 9,  251449, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 },  -- Plans: Enriched Thorium Helm
				{ 10, 251448, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 },  -- Plans: Enriched Thorium Leggings
				{ 11, 251471, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 },  -- Plans: Legionite Glaive
				{ 12, 271622, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1000 }, -- Blacksmithing Certification
			},
		},
		{ -- Cooking
			name = "Cooking",
			[NORMAL_DIFF] = {
				{ 1, 249885, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Recipe: Venomous Smoothie
				{ 2, 249886, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Recipe: Slimy Smoothie
				{ 3, 249887, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Recipe: Mrrggl Smrrthle
				{ 4, 249888, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Recipe: Calcified Smoothie
				{ 5, 249889, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Recipe: Spicy Smoothie
				{ 6, 249890, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Recipe: Wicked Smoothie
			},
		},
		{ -- Enchanting (Skill 130 - 220)
			name = "Enchanting (130-220)",
			[NORMAL_DIFF] = {
				{ 1,  249476, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },  -- Formula: Mystic Mushroom
				{ 2,  249478, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },  -- Formula: Polished Driftwood Icon
				{ 3,  249477, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },  -- Formula: Tenets of the Silver Hand
				{ 4,  249479, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },  -- Formula: Enchant Weapon - Insight
				{ 5,  249480, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },  -- Formula: Enchant Weapon - Recovery
				{ 6,  249481, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },  -- Formula: Enchant Weapon - Revelation
				{ 7,  249482, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },  -- Formula: Glimmering Staff
				{ 8,  249484, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },  -- Formula: Orb of Mystic Insight
				{ 9,  249485, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },  -- Formula: Orb of Souls
				{ 10, 249483, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },  -- Formula: Soulstaff
				{ 11, 249504, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 }, -- Formula: Enchant Necklace - Agility
				{ 12, 249505, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 }, -- Formula: Enchant Necklace - Deflection
				{ 13, 249503, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 }, -- Formula: Enchant Necklace - Healing Power
				{ 14, 249502, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 }, -- Formula: Enchant Necklace - Spell Power
				{ 15, 249496, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 }, -- Formula: Enchant Necklace - Strength
				{ 16, 249494, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 }, -- Formula: Libram of Invocation
				{ 17, 249493, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 }, -- Formula: Talons of Wrath
				{ 18, 249495, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 }, -- Formula: Totem of Ancestral Protection
				{ 19, 249507, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 }, -- Formula: Dreamstaff
				{ 20, 249510, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 }, -- Formula: Enchant Chest - Absorption
				{ 21, 249506, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 }, -- Formula: Radiant Staff
				{ 22, 249508, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 }, -- Formula: Truesilver Conduit
				{ 23, 249509, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 }, -- Formula: Twisting Essence Jar
			},
		},
		{ -- Enchanting (Skill 275 - 300)
			name = "Enchanting (275-300)",
			[NORMAL_DIFF] = {
				{ 1,  249537, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Formula: Brilliant Wand
				{ 2,  249526, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Enchant 2H Weapon - Mighty Healing Power
				{ 3,  249525, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Enchant 2H Weapon - Mighty Spell Power
				{ 4,  274394, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Enchant 2H Weapon - Spellblasting
				{ 5,  274401, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Enchant Bracer - Greater Spellpower
				{ 6,  249539, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Enchant Bracer - Superior Deflection
				{ 7,  249538, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Enchant Bracer - Superior Intellect
				{ 8,  274399, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Enchant Cloak - Agility
				{ 9,  249534, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Enchant Gloves - Arcane Power
				{ 10, 249536, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Enchant Gloves - Holy Power
				{ 11, 249535, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Enchant Gloves - Natural Power
				{ 12, 274398, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Enchant Gloves - Superior Strength
				{ 13, 274393, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Enchant Off Hand - Wisdom
				{ 14, 249529, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Idol of the Dream
				{ 15, 249530, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Libram of Holy Alacrity
				{ 16, 249532, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Totem of Thunder
				{ 17, 271624, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1000 }, -- Enchanting Certification
			},
		},
		{ -- Engineering
			name = "Engineering",
			[NORMAL_DIFF] = {
				{ 1,  264202, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Schematic: SAF-T Dynamite
				{ 2,  264201, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Schematic: SAF-T Tabs
				{ 3,  264203, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Schematic: SAF-T Copper Bomb
				{ 4,  285285, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Schematic: Satchel of Copper Bombs
				{ 5,  264204, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Schematic: EZ-Thro Wrap
				{ 6,  264205, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Schematic: EZ-Thro Copper Bomb XL
				{ 7,  264206, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Schematic: No Slip SAF-T Padding
				{ 8,  285286, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Schematic: Satchel of Bronze Bombs
				{ 9,  280323, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Schematic: Clanking Cord
				{ 10, 280322, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Schematic: Gizmo Girdle
				{ 11, 264209, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Schematic: SAF-T Bell
				{ 12, 280321, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Schematic: Whimsical Waistwrap
				{ 13, 264211, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Schematic: EZ-Thro Fireproof Fuse
				{ 14, 280326, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Schematic: Bent Goggles
				{ 15, 280328, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Schematic: Dented Goggles
				{ 16, 280325, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Schematic: Floppy Goggles
				{ 17, 280327, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Schematic: Stuckbutton Goggles
				{ 18, 264217, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 270 },  -- Schematic: Compact Critter Carrier
				{ 19, 264216, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 270 },  -- Schematic: Emergency Field Cloak
				{ 20, 285287, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 270 },  -- Schematic: Satchel of Iron Bombs
				{ 21, 264220, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 270 },  -- Schematic: SAF-T Disposable Parachute
				{ 22, 285288, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 270 },  -- Schematic: Satchel of Dark Iron Bombs
				{ 23, 264234, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 360 },  -- Schematic: Gnomish Poultryizer
				{ 24, 264237, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 360 },  -- Schematic: Stealthman 52
				{ 25, 264235, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 360 },  -- Schematic: Ultralight Goblin Glider
				{ 26, 264232, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 360 },  -- Schematic: Ultrasafe Rechargeable Battery
				{ 27, 271625, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1000 }, -- Engineering Certification
			},
		},
		{ -- Leatherworking (Skill 60 - 90)
			name = "Leatherworking (60-90)",
			[NORMAL_DIFF] = {
				{ 1,  252765, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Brawler's Leather Belt
				{ 2,  252767, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Defender's Leather Belt
				{ 3,  252769, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Stormrider's Leather Belt
				{ 4,  252768, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Totemic Leather Belt
				{ 5,  252766, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Trapper's Leather Belt
				{ 6,  252770, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Wisdom's Leather Belt
				{ 7,  252786, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Brawler's Leather Boots
				{ 8,  252788, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Defender's Leather Boots
				{ 9,  252790, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Stormrider's Leather Boots
				{ 10, 252789, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Totemic Leather Boots
				{ 11, 252787, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Trapper's Leather Boots
				{ 12, 252791, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Wisdom's Leather Boots
				{ 13, 252805, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Brawler's Leather Tunic
				{ 14, 252807, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Defender's Leather Tunic
				{ 15, 252809, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Stormrider's Leather Tunic
				{ 16, 252808, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Totemic Leather Tunic
				{ 17, 252806, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Trapper's Leather Tunic
				{ 18, 252810, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Wisdom's Leather Tunic
				{ 19, 252777, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Brawler's Leather Gloves
				{ 20, 252779, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Defender's Leather Gloves
				{ 21, 252781, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Stormrider's Leather Gloves
				{ 22, 252780, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Totemic Leather Gloves
				{ 23, 252778, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Trapper's Leather Gloves
				{ 24, 252782, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Wisdom's Leather Gloves
			},
		},
		{ -- Leatherworking (Skill 100 - 200)
			name = "Leatherworking (100-200)",
			[NORMAL_DIFF] = {
				{ 1,  252820, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Brawler's Leather Legguards
				{ 2,  252822, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Defender's Leather Kilt
				{ 3,  252824, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Stormrider's Leather Kilt
				{ 4,  252823, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Totemic Leather Leggings
				{ 5,  252821, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Trapper's Leather Legguards
				{ 6,  252825, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Wisdom's Leather Leggings
				{ 7,  252798, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Brawler's Leather Hood
				{ 8,  252800, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Defender's Leather Hood
				{ 9,  252802, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Stormrider's Leather Hood
				{ 10, 252801, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Totemic Leather Hood
				{ 11, 252799, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Trapper's Leather Hood
				{ 12, 252803, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Wisdom's Leather Hood
				{ 13, 252840, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Skirmisher's Leather Gloves
				{ 14, 252834, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Forceful Thick Armor Kit
				{ 15, 252842, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Mender's Leather Gloves
				{ 16, 252836, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Prowler's Leather Gloves
				{ 17, 252837, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Skulker's Leather Gloves
				{ 18, 252841, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Skycaller's Leather Gloves
				{ 19, 252838, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Stalker's Leather Gloves
				{ 20, 252839, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Warden's Leather Gloves
			},
		},
		{ -- Leatherworking (Skill 210 - 220)
			name = "Leatherworking (210-220)",
			[NORMAL_DIFF] = {
				{ 1,  252852, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Mender's Leather Shoulders
				{ 2,  252903, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Mender's Mail Shoulders
				{ 3,  252848, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Prowler's Leather Shoulders
				{ 4,  252902, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Skirmisher's Mail Shoulders
				{ 5,  252849, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Skulker's Leather Shoulder
				{ 6,  252851, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Skycaller's Leather Shoulders
				{ 7,  252901, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Skycaller's Mail Shoulders
				{ 8,  252900, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Stalker's Mail Shoulders
				{ 9,  252850, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Warden's Leather Shoulders
				{ 10, 252857, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Pattern: Mender's Leather Bracers
				{ 11, 252907, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Pattern: Mender's Mail Bracers
				{ 12, 252853, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Pattern: Prowler's Leather Bracers
				{ 13, 252906, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Pattern: Skirmisher's Mail Bracers
				{ 14, 252854, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Pattern: Skulker's Leather Bracers
				{ 15, 252856, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Pattern: Skycaller's Leather Bracers
				{ 16, 252905, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Pattern: Skycaller's Mail Bracers
				{ 17, 252904, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Pattern: Stalker's Mail Bracers
				{ 18, 252855, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Pattern: Warden's Leather Bracers
			},
		},
		{ -- Leatherworking (Skill 225 - 300)
			name = "Leatherworking (225-300)",
			[NORMAL_DIFF] = {
				{ 1,  252876, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Mender's Leather Waistguard
				{ 2,  252925, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Mender's Mail Belt
				{ 3,  252872, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Prowler's Leather Waistguard
				{ 4,  252924, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Skirmisher's Mail Belt
				{ 5,  252873, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Skulker's Leather Waistguard
				{ 6,  252875, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Skycaller's Leather Waistguard
				{ 7,  252923, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Skycaller's Mail Belt
				{ 8,  252922, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Stalker's Mail Belt
				{ 9,  252874, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Warden's Leather Waistguard
				{ 10, 252941, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Mystic Rugged Armor Kit
				{ 11, 252864, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Mender's Leather Boots
				{ 12, 252913, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Mender's Mail Sabatons
				{ 13, 252860, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Prowler's Leather Boots
				{ 14, 252912, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Skirmisher's Mail Sabatons
				{ 15, 252861, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Skulker's Leather Boots
				{ 16, 252863, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Skycaller's Leather Boots
				{ 17, 252911, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Skycaller's Mail Sabatons
				{ 18, 252910, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Stalker's Mail Sabatons
				{ 19, 252862, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Warden's Leather Boots
				{ 20, 271626, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1000 }, -- Leatherworking Certification
			},
		},
		{ -- Tailoring (Skill 60 - 100)
			name = "Tailoring (60-100)",
			[NORMAL_DIFF] = {
				{ 1,  253894, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Flame Boots
				{ 2,  253898, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Pearly Boots
				{ 3,  253890, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Pristine Boots
				{ 4,  253896, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Shadow Boots
				{ 5,  253900, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Shining Boots
				{ 6,  253892, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Silky Boots
				{ 7,  253918, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Flame Gloves
				{ 8,  253922, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Pearly Gloves
				{ 9,  253914, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Pristine Gloves
				{ 10, 253920, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Shadow Gloves
				{ 11, 253924, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Shining Gloves
				{ 12, 253916, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Silky Gloves
				{ 13, 253930, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Flame Sash
				{ 14, 253934, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Pearly Sash
				{ 15, 253926, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Pristine Sash
				{ 16, 253932, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Shadow Sash
				{ 17, 253936, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Shining Sash
				{ 18, 253928, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Silky Sash
				{ 19, 253954, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Flame Circlet
				{ 20, 253958, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Pearly Circlet
				{ 21, 253950, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Pristine Circlet
				{ 22, 253956, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Shadow Circlet
				{ 23, 253960, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Shining Circlet
				{ 24, 253952, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Silky Circlet
			},
		},
		{ -- Tailoring (Skill 110 - 195)
			name = "Tailoring (110-195)",
			[NORMAL_DIFF] = {
				{ 1,  253966, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Flame Gown
				{ 2,  253970, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Pearly Gown
				{ 3,  253962, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Pristine Gown
				{ 4,  253968, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Shadow Gown
				{ 5,  253972, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Shining Gown
				{ 6,  253964, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Silky Gown
				{ 7,  253992, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Flame Leggings
				{ 8,  253996, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Pearly Leggings
				{ 9,  253988, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Pristine Leggings
				{ 10, 253994, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Shadow Leggings
				{ 11, 253998, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Shining Leggings
				{ 12, 253990, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Silky Leggings
				{ 13, 254028, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Black Handwraps
				{ 14, 254026, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Fiery Handwraps
				{ 15, 254024, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Frothing Handwraps
				{ 16, 254030, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Golden Handwraps
				{ 17, 254032, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Radiant Handwraps
				{ 18, 254036, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Mageweave Reagent Bag
				{ 19, 254054, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Netherflame Shoulders
				{ 20, 254052, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Netherfroth Shoulders
				{ 21, 254050, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Nethergeld Shoulders
				{ 22, 254060, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Netherlight Shoulders
				{ 23, 254056, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Netherpearl Shoulders
				{ 24, 254058, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Nethershine Shoulders
			},
		},
		{ -- Tailoring (Skill 205 - 300)
			name = "Tailoring (205-300)",
			[NORMAL_DIFF] = {
				{ 1,  254066, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 },   -- Pattern: Netherflame Cuffs
				{ 2,  254064, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 },   -- Pattern: Netherfroth Cuffs
				{ 3,  254062, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 },   -- Pattern: Nethergeld Cuffs
				{ 4,  254072, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 },   -- Pattern: Netherlight Cuffs
				{ 5,  254068, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 },   -- Pattern: Netherpearl Cuffs
				{ 6,  254070, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 },   -- Pattern: Nethershine Cuffs
				{ 7,  254088, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 },   -- Pattern: Black Waistcord
				{ 8,  254086, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 },   -- Pattern: Fiery Waistcord
				{ 9,  254084, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 },   -- Pattern: Frothing Waistcord
				{ 10, 254082, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 },   -- Pattern: Gilded Waistcord
				{ 11, 254090, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 },   -- Pattern: Golden Waistcord
				{ 12, 254092, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 },   -- Pattern: Radiant Waistcord
				{ 13, 254080, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 },   -- Pattern: Runecloth Reagent Bag
				{ 14, 254114, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Black Sandals
				{ 15, 254112, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Fiery Sandals
				{ 16, 254110, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Frothing Sandals
				{ 17, 254108, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Gilded Sandals
				{ 18, 254116, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Golden Sandals
				{ 19, 254118, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Radiant Sandals
				{ 20, 271627, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1000 }, -- Tailoring Certification
			},
		},
	},
}

data["DurotarSupplyLogistics"] = {
	name = "Durotar Supply and Logistics (Horde)",
	FactionID = 2587,
	ContentType = FOREVER_TRADING_FACTIONS_CONTENT,
	LoadDifficulty = LOAD_DIFF,
	items = {
		{ -- General Rewards, Mounts & Certifications
			name = "Mounts & Reputation Rewards",
			[NORMAL_DIFF] = {
				{ 1,  262766, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 6000 }, -- Reins of the Pack Kodo
				{ 2,  284664, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1500 }, -- Packmule Treat
				{ 3,  262764, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 200 },  -- Durotar Supply and Logistics Tabard
				{ 4,  270887, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1200 }, -- Advertising License Application
				{ 5,  262902, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 15 },   -- Forged Delivery Receipt
				{ 16, 271621, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1000 }, -- Alchemy Certification
				{ 17, 271622, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1000 }, -- Blacksmithing Certification
				{ 18, 271624, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1000 }, -- Enchanting Certification
				{ 19, 271625, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1000 }, -- Engineering Certification
				{ 20, 271626, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1000 }, -- Leatherworking Certification
				{ 21, 271627, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1000 }, -- Tailoring Certification
			},
		},
		{ -- Alchemy
			name = "Alchemy",
			[NORMAL_DIFF] = {
				{ 1,  250381, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Recipe: Elixir of Lesser Spirit
				{ 2,  250376, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Recipe: Lesser Mageblood Elixir
				{ 3,  250388, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Recipe: Elixir of Lesser Intellect
				{ 4,  250367, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Recipe: Lesser Cleric's Elixir
				{ 5,  250378, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Recipe: Lesser Arcane Elixir
				{ 6,  250990, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Recipe: Mender's Potion
				{ 7,  250978, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Recipe: Spellblasting Potion
				{ 8,  250984, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Recipe: Frenzy Potion
				{ 9,  250383, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 },  -- Recipe: Elixir of Greater Spirit
				{ 10, 250377, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 },  -- Recipe: Greater Mageblood Elixir
				{ 11, 250996, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 },  -- Recipe: Disorienting Smog Potion
				{ 12, 250369, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 },  -- Recipe: Greater Cleric's Elixir
				{ 13, 250371, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 },  -- Recipe: Elixir of Greater Fortitude
				{ 14, 250997, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 },  -- Recipe: Dragonfire Potion
				{ 15, 250365, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Recipe: Elixir of the Phalanx
				{ 16, 250995, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Recipe: Caustic Smog Potion
				{ 17, 250364, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Recipe: Elixir of Cunning
				{ 18, 250386, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Recipe: Elixir of Ferocity
				{ 19, 250374, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Recipe: Elixir of Sages
				{ 20, 250384, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Recipe: Elixir of the Whale
				{ 21, 250994, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Recipe: Potion of Venomous Blood
				{ 22, 250373, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Recipe: Elixir of the Owl
				{ 23, 250993, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Recipe: Major Mender's Potion
				{ 24, 250998, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Recipe: Potion of Elemental Purging
				{ 25, 250379, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Recipe: Elixir of Nature Power
				{ 26, 250372, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Recipe: Elixir of Wicked Regeneration
				{ 27, 250981, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Recipe: Major Spellblasting Potion
				{ 28, 250987, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Recipe: Major Frenzy Potion
				{ 29, 250387, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Recipe: Elixir of the Grizzly
				{ 30, 271621, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1000 }, -- Alchemy Certification
			},
		},
		{ -- Blacksmithing (Skill 45 - 125)
			name = "Blacksmithing (45-125)",
			[NORMAL_DIFF] = {
				{ 1,  251368, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Acolyte's Chain Belt
				{ 2,  251369, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Crusader's Chain Belt
				{ 3,  251366, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Guard's Chain Belt
				{ 4,  251367, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Protector's Chain Belt
				{ 5,  251365, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Veteran's Chain Belt
				{ 6,  251363, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Acolyte's Gloves
				{ 7,  251364, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Crusader's Gloves
				{ 8,  251361, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Guard's Gloves
				{ 9,  251362, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Protector's Gloves
				{ 10, 251360, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Veteran's Gloves
				{ 11, 251358, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Acolyte's Boots
				{ 12, 251359, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Crusader's Boots
				{ 13, 251356, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Guard's Boots
				{ 14, 251357, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Protector's Boots
				{ 15, 251355, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Veteran's Boots
				{ 16, 251383, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Acolyte's Silvered Chain Helm
				{ 17, 251384, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Crusader's Silvered Chain Helm
				{ 18, 251381, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Guard's Silvered Chain Helm
				{ 19, 251382, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Protector's Silvered Chain Helm
				{ 20, 251380, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Veteran's Silvered Chain Helm
				{ 21, 251373, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Acolyte's Silvered Chain Shirt
				{ 22, 251374, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Crusader's Silvered Chain Shirt
				{ 23, 251371, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Guard's Silvered Chain Shirt
				{ 24, 251372, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Protector's Silvered Chain Shirt
				{ 25, 251370, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Veteran's Silvered Chain Shirt
				{ 26, 251378, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Acolyte's Silvered Chain Leggings
				{ 27, 251379, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Crusader's Silvered Chain Leggings
				{ 28, 251376, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Guard's Silvered Chain Leggings
				{ 29, 251377, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Protector's Silvered Chain Leggings
				{ 30, 251375, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Plans: Veteran's Silvered Chain Leggings
			},
		},
		{ -- Blacksmithing (Skill 175 - 240)
			name = "Blacksmithing (175-240)",
			[NORMAL_DIFF] = {
				{ 1,  251422, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Plans: Justicar's Gauntlet
				{ 2,  251418, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Plans: Officer's Gauntlet
				{ 3,  251421, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Plans: Prefect's Gauntlet
				{ 4,  251419, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Plans: Sentinel's Gauntlet
				{ 5,  251420, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Plans: Warder's Gauntlet
				{ 6,  251432, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Plans: Justicar's Pauldrons
				{ 7,  251428, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Plans: Officer's Pauldrons
				{ 8,  251431, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Plans: Prefect's Pauldrons
				{ 9,  251429, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Plans: Sentinel's Pauldrons
				{ 10, 251430, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Plans: Warder's Pauldrons
				{ 11, 251437, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Plans: Justicar's Wristguards
				{ 12, 251433, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Plans: Officer's Wristguard
				{ 13, 251436, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Plans: Prefect's Wristguard
				{ 14, 251434, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Plans: Sentinel's Wristguard
				{ 15, 251435, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Plans: Warder's Wristguard
				{ 16, 251417, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Plans: Justicar's Sabatons
				{ 17, 251413, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Plans: Officer's Sabatons
				{ 18, 251416, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Plans: Prefect's Sabatons
				{ 19, 251414, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Plans: Sentinel's Sabatons
				{ 20, 251415, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Plans: Warder's Sabatons
			},
		},
		{ -- Blacksmithing (Skill 250 - 300)
			name = "Blacksmithing (250-300)",
			[NORMAL_DIFF] = {
				{ 1,  251427, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Plans: Justicar's Waistguard
				{ 2,  251423, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Plans: Officer's Waistguard
				{ 3,  251426, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Plans: Prefect's Waistguard
				{ 4,  251424, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Plans: Sentinel's Waistguard
				{ 5,  251425, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Plans: Warder's Waistguard
				{ 6,  251466, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Plans: Thorium Cestus
				{ 7,  251465, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Plans: Thorium Greatmace
				{ 8,  251447, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 },  -- Plans: Enriched Thorium Breastplate
				{ 9,  251449, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 },  -- Plans: Enriched Thorium Helm
				{ 10, 251448, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 },  -- Plans: Enriched Thorium Leggings
				{ 11, 251471, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 },  -- Plans: Legionite Glaive
				{ 12, 271622, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1000 }, -- Blacksmithing Certification
			},
		},
		{ -- Cooking
			name = "Cooking",
			[NORMAL_DIFF] = {
				{ 1, 249885, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Recipe: Venomous Smoothie
				{ 2, 249886, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Recipe: Slimy Smoothie
				{ 3, 249887, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Recipe: Mrrggl Smrrthle
				{ 4, 249888, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Recipe: Calcified Smoothie
				{ 5, 249889, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Recipe: Spicy Smoothie
				{ 6, 249890, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Recipe: Wicked Smoothie
			},
		},
		{ -- Enchanting (Skill 130 - 220)
			name = "Enchanting (130-220)",
			[NORMAL_DIFF] = {
				{ 1,  249476, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },  -- Formula: Mystic Mushroom
				{ 2,  249478, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },  -- Formula: Polished Driftwood Icon
				{ 3,  249477, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },  -- Formula: Tenets of the Silver Hand
				{ 4,  249479, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },  -- Formula: Enchant Weapon - Insight
				{ 5,  249480, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },  -- Formula: Enchant Weapon - Recovery
				{ 6,  249481, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },  -- Formula: Enchant Weapon - Revelation
				{ 7,  249482, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },  -- Formula: Glimmering Staff
				{ 8,  249484, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },  -- Formula: Orb of Mystic Insight
				{ 9,  249485, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },  -- Formula: Orb of Souls
				{ 10, 249483, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },  -- Formula: Soulstaff
				{ 11, 249504, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 }, -- Formula: Enchant Necklace - Agility
				{ 12, 249505, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 }, -- Formula: Enchant Necklace - Deflection
				{ 13, 249503, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 }, -- Formula: Enchant Necklace - Healing Power
				{ 14, 249502, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 }, -- Formula: Enchant Necklace - Spell Power
				{ 15, 249496, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 }, -- Formula: Enchant Necklace - Strength
				{ 16, 249494, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 }, -- Formula: Libram of Invocation
				{ 17, 249493, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 }, -- Formula: Talons of Wrath
				{ 18, 249495, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 }, -- Formula: Totem of Ancestral Protection
				{ 19, 249507, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 }, -- Formula: Dreamstaff
				{ 20, 249510, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 }, -- Formula: Enchant Chest - Absorption
				{ 21, 249506, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 }, -- Formula: Radiant Staff
				{ 22, 249508, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 }, -- Formula: Truesilver Conduit
				{ 23, 249509, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 120 }, -- Formula: Twisting Essence Jar
			},
		},
		{ -- Enchanting (Skill 275 - 300)
			name = "Enchanting (275-300)",
			[NORMAL_DIFF] = {
				{ 1,  249537, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Formula: Brilliant Wand
				{ 2,  249526, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Enchant 2H Weapon - Mighty Healing Power
				{ 3,  249525, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Enchant 2H Weapon - Mighty Spell Power
				{ 4,  274394, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Enchant 2H Weapon - Spellblasting
				{ 5,  274401, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Enchant Bracer - Greater Spellpower
				{ 6,  249539, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Enchant Bracer - Superior Deflection
				{ 7,  249538, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Enchant Bracer - Superior Intellect
				{ 8,  274399, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Enchant Cloak - Agility
				{ 9,  249534, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Enchant Gloves - Arcane Power
				{ 10, 249536, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Enchant Gloves - Holy Power
				{ 11, 249535, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Enchant Gloves - Natural Power
				{ 12, 274398, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Enchant Gloves - Superior Strength
				{ 13, 274393, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Enchant Off Hand - Wisdom
				{ 14, 249529, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Idol of the Dream
				{ 15, 249530, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Libram of Holy Alacrity
				{ 16, 249532, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 240 },  -- Formula: Totem of Thunder
				{ 17, 271624, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1000 }, -- Enchanting Certification
			},
		},
		{ -- Engineering
			name = "Engineering",
			[NORMAL_DIFF] = {
				{ 1,  264202, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Schematic: SAF-T Dynamite
				{ 2,  264201, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Schematic: SAF-T Tabs
				{ 3,  264203, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Schematic: SAF-T Copper Bomb
				{ 4,  285285, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Schematic: Satchel of Copper Bombs
				{ 5,  264204, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Schematic: EZ-Thro Wrap
				{ 6,  264205, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Schematic: EZ-Thro Copper Bomb XL
				{ 7,  264206, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 45 },   -- Schematic: No Slip SAF-T Padding
				{ 8,  285286, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Schematic: Satchel of Bronze Bombs
				{ 9,  280323, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Schematic: Clanking Cord
				{ 10, 280322, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Schematic: Gizmo Girdle
				{ 11, 264209, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Schematic: SAF-T Bell
				{ 12, 280321, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Schematic: Whimsical Waistwrap
				{ 13, 264211, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Schematic: EZ-Thro Fireproof Fuse
				{ 14, 280326, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Schematic: Bent Goggles
				{ 15, 280328, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Schematic: Dented Goggles
				{ 16, 280325, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Schematic: Floppy Goggles
				{ 17, 280327, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 180 },  -- Schematic: Stuckbutton Goggles
				{ 18, 264217, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 270 },  -- Schematic: Compact Critter Carrier
				{ 19, 264216, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 270 },  -- Schematic: Emergency Field Cloak
				{ 20, 264221, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 270 },  -- Schematic: Gnomish Army Knife
				{ 21, 264220, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 270 },  -- Schematic: SAF-T Disposable Parachute
				{ 22, 264222, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 270 },  -- Schematic: Loot-A-Rang
				{ 23, 285287, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 270 },  -- Schematic: Satchel of Iron Bombs
				{ 24, 285288, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 270 },  -- Schematic: Satchel of Dark Iron Bombs
				{ 25, 264234, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 360 },  -- Schematic: Gnomish Poultryizer
				{ 26, 264237, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 360 },  -- Schematic: Stealthman 52
				{ 27, 264235, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 360 },  -- Schematic: Ultralight Goblin Glider
				{ 28, 264232, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 360 },  -- Schematic: Ultrasafe Rechargeable Battery
				{ 29, 271625, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1000 }, -- Engineering Certification
			},
		},
		{ -- Leatherworking (Skill 60 - 90)
			name = "Leatherworking (60-90)",
			[NORMAL_DIFF] = {
				{ 1,  252765, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Brawler's Leather Belt
				{ 2,  252767, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Defender's Leather Belt
				{ 3,  252769, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Stormrider's Leather Belt
				{ 4,  252768, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Totemic Leather Belt
				{ 5,  252766, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Trapper's Leather Belt
				{ 6,  252770, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Wisdom's Leather Belt
				{ 7,  252786, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Brawler's Leather Boots
				{ 8,  252788, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Defender's Leather Boots
				{ 9,  252790, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Stormrider's Leather Boots
				{ 10, 252789, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Totemic Leather Boots
				{ 11, 252787, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Trapper's Leather Boots
				{ 12, 252791, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Wisdom's Leather Boots
				{ 13, 252805, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Brawler's Leather Tunic
				{ 14, 252807, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Defender's Leather Tunic
				{ 15, 252809, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Stormrider's Leather Tunic
				{ 16, 252808, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Totemic Leather Tunic
				{ 17, 252806, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Trapper's Leather Tunic
				{ 18, 252810, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Wisdom's Leather Tunic
				{ 19, 252777, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Brawler's Leather Gloves
				{ 20, 252779, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Defender's Leather Gloves
				{ 21, 252781, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Stormrider's Leather Gloves
				{ 22, 252780, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Totemic Leather Gloves
				{ 23, 252778, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Trapper's Leather Gloves
				{ 24, 252782, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Wisdom's Leather Gloves
			},
		},
		{ -- Leatherworking (Skill 100 - 200)
			name = "Leatherworking (100-200)",
			[NORMAL_DIFF] = {
				{ 1,  252820, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Brawler's Leather Legguards
				{ 2,  252822, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Defender's Leather Kilt
				{ 3,  252824, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Stormrider's Leather Kilt
				{ 4,  252823, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Totemic Leather Leggings
				{ 5,  252821, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Trapper's Leather Legguards
				{ 6,  252825, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Wisdom's Leather Leggings
				{ 7,  252798, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Brawler's Leather Hood
				{ 8,  252800, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Defender's Leather Hood
				{ 9,  252802, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Stormrider's Leather Hood
				{ 10, 252801, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Totemic Leather Hood
				{ 11, 252799, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Trapper's Leather Hood
				{ 12, 252803, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Wisdom's Leather Hood
				{ 13, 252840, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Skirmisher's Leather Gloves
				{ 14, 252834, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Forceful Thick Armor Kit
				{ 15, 252842, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Mender's Leather Gloves
				{ 16, 252836, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Prowler's Leather Gloves
				{ 17, 252837, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Skulker's Leather Gloves
				{ 18, 252841, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Skycaller's Leather Gloves
				{ 19, 252838, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Stalker's Leather Gloves
				{ 20, 252839, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Warden's Leather Gloves
			},
		},
		{ -- Leatherworking (Skill 210 - 220)
			name = "Leatherworking (210-220)",
			[NORMAL_DIFF] = {
				{ 1,  252852, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Mender's Leather Shoulders
				{ 2,  252903, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Mender's Mail Shoulders
				{ 3,  252848, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Prowler's Leather Shoulders
				{ 4,  252902, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Skirmisher's Mail Shoulders
				{ 5,  252849, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Skulker's Leather Shoulder
				{ 6,  252851, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Skycaller's Leather Shoulders
				{ 7,  252901, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Skycaller's Mail Shoulders
				{ 8,  252900, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Stalker's Mail Shoulders
				{ 9,  252850, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Warden's Leather Shoulders
				{ 10, 252857, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Pattern: Mender's Leather Bracers
				{ 11, 252907, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Pattern: Mender's Mail Bracers
				{ 12, 252853, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Pattern: Prowler's Leather Bracers
				{ 13, 252906, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Pattern: Skirmisher's Mail Bracers
				{ 14, 252854, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Pattern: Skulker's Leather Bracers
				{ 15, 252856, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Pattern: Skycaller's Leather Bracers
				{ 16, 252905, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Pattern: Skycaller's Mail Bracers
				{ 17, 252904, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Pattern: Stalker's Mail Bracers
				{ 18, 252855, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 }, -- Pattern: Warden's Leather Bracers
			},
		},
		{ -- Leatherworking (Skill 225 - 300)
			name = "Leatherworking (225-300)",
			[NORMAL_DIFF] = {
				{ 1,  252876, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Mender's Leather Waistguard
				{ 2,  252925, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Mender's Mail Belt
				{ 3,  252872, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Prowler's Leather Waistguard
				{ 4,  252924, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Skirmisher's Mail Belt
				{ 5,  252873, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Skulker's Leather Waistguard
				{ 6,  252875, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Skycaller's Leather Waistguard
				{ 7,  252923, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Skycaller's Mail Belt
				{ 8,  252922, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Stalker's Mail Belt
				{ 9,  252874, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Warden's Leather Waistguard
				{ 10, 252941, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Mystic Rugged Armor Kit
				{ 11, 252864, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Mender's Leather Boots
				{ 12, 252913, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Mender's Mail Sabatons
				{ 13, 252860, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Prowler's Leather Boots
				{ 14, 252912, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Skirmisher's Mail Sabatons
				{ 15, 252861, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Skulker's Leather Boots
				{ 16, 252863, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Skycaller's Leather Boots
				{ 17, 252911, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Skycaller's Mail Sabatons
				{ 18, 252910, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Stalker's Mail Sabatons
				{ 19, 252862, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Warden's Leather Boots
				{ 20, 271626, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1000 }, -- Leatherworking Certification
			},
		},
		{ -- Tailoring (Skill 60 - 100)
			name = "Tailoring (60-100)",
			[NORMAL_DIFF] = {
				{ 1,  253894, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Flame Boots
				{ 2,  253898, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Pearly Boots
				{ 3,  253890, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Pristine Boots
				{ 4,  253896, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Shadow Boots
				{ 5,  253900, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Shining Boots
				{ 6,  253892, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Silky Boots
				{ 7,  253918, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Flame Gloves
				{ 8,  253922, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Pearly Gloves
				{ 9,  253914, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Pristine Gloves
				{ 10, 253920, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Shadow Gloves
				{ 11, 253924, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Shining Gloves
				{ 12, 253916, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Silky Gloves
				{ 13, 253930, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Flame Sash
				{ 14, 253934, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Pearly Sash
				{ 15, 253926, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Pristine Sash
				{ 16, 253932, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Shadow Sash
				{ 17, 253936, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Shining Sash
				{ 18, 253928, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Silky Sash
				{ 19, 253954, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Flame Circlet
				{ 20, 253958, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Pearly Circlet
				{ 21, 253950, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Pristine Circlet
				{ 22, 253956, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Shadow Circlet
				{ 23, 253960, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Shining Circlet
				{ 24, 253952, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Silky Circlet
			},
		},
		{ -- Tailoring (Skill 110 - 195)
			name = "Tailoring (110-195)",
			[NORMAL_DIFF] = {
				{ 1,  253966, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Flame Gown
				{ 2,  253970, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Pearly Gown
				{ 3,  253962, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Pristine Gown
				{ 4,  253968, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Shadow Gown
				{ 5,  253972, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Shining Gown
				{ 6,  253964, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Silky Gown
				{ 7,  253992, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Flame Leggings
				{ 8,  253996, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Pearly Leggings
				{ 9,  253988, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Pristine Leggings
				{ 10, 253994, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Shadow Leggings
				{ 11, 253998, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Shining Leggings
				{ 12, 253990, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 30 }, -- Pattern: Silky Leggings
				{ 13, 254028, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Black Handwraps
				{ 14, 254026, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Fiery Handwraps
				{ 15, 254024, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Frothing Handwraps
				{ 16, 254030, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Golden Handwraps
				{ 17, 254032, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Radiant Handwraps
				{ 18, 254036, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Mageweave Reagent Bag
				{ 19, 254054, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Netherflame Shoulders
				{ 20, 254052, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Netherfroth Shoulders
				{ 21, 254050, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Nethergeld Shoulders
				{ 22, 254060, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Netherlight Shoulders
				{ 23, 254056, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Netherpearl Shoulders
				{ 24, 254058, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 }, -- Pattern: Nethershine Shoulders
			},
		},
		{ -- Tailoring (Skill 205 - 300)
			name = "Tailoring (205-300)",
			[NORMAL_DIFF] = {
				{ 1,  254066, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 },   -- Pattern: Netherflame Cuffs
				{ 2,  254064, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 },   -- Pattern: Netherfroth Cuffs
				{ 3,  254062, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 },   -- Pattern: Nethergeld Cuffs
				{ 4,  254072, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 },   -- Pattern: Netherlight Cuffs
				{ 5,  254068, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 },   -- Pattern: Netherpearl Cuffs
				{ 6,  254070, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 },   -- Pattern: Nethershine Cuffs
				{ 7,  254088, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 },   -- Pattern: Black Waistcord
				{ 8,  254086, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 },   -- Pattern: Fiery Waistcord
				{ 9,  254084, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 },   -- Pattern: Frothing Waistcord
				{ 10, 254082, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 },   -- Pattern: Gilded Waistcord
				{ 11, 254090, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 },   -- Pattern: Golden Waistcord
				{ 12, 254092, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 },   -- Pattern: Radiant Waistcord
				{ 13, 254080, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 60 },   -- Pattern: Runecloth Reagent Bag
				{ 14, 254114, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Black Sandals
				{ 15, 254112, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Fiery Sandals
				{ 16, 254110, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Frothing Sandals
				{ 17, 254108, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Gilded Sandals
				{ 18, 254116, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Golden Sandals
				{ 19, 254118, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 90 },   -- Pattern: Radiant Sandals
				{ 20, 271627, MERCHANTS_FAVOR_ID, [ATLASLOOT_IT_AMOUNT2] = 1000 }, -- Tailoring Certification
			},
		},
	},
}