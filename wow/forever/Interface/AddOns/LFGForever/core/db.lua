-- LFGForever -- core/db.lua
--
-- THE SAVED TABLES: every key LFG Forever keeps on disk, its default, and the
-- four helpers every other file reads and writes them through. Loads SECOND,
-- after core/locale.lua, so every later file can read a default at file scope.
--
--   LFGForeverDB      ## SavedVariables               account-wide
--   LFGForeverCharDB  ## SavedVariablesPerCharacter   per character
--
-- The client assigns both before the addon's ADDON_LOADED, or leaves them nil
-- on a first install (and on a character's first load); core/settings.lua
-- creates them then, through LFGF.SavedTable.
--
-- ONE OWNER. No other file names LFGForeverDB or LFGForeverCharDB: they read
-- with LFGF.SavedValue / LFGF.SavedSetting and write with LFGF.SaveValue, so a
-- key is spelled once, here (spec/LFGForever/db_spec.lua holds both). The keys
-- are the ones 0.20.0 writes, unchanged: a renamed key would lose the
-- player's value, so renaming one needs a migration, and there are none.
--
-- NO REPAIR ON LOAD, by the author's decision (2026-10-11). A saved value of
-- the wrong type stays on disk; each reader falls back when it reads it, as
-- before. .claude/rules/saved-variables-db.md

local _, LFGF = ...

local ACCOUNT, CHARACTER = "account", "character"

local GLOBAL_NAMES = {
	[ACCOUNT] = "LFGForeverDB",
	[CHARACTER] = "LFGForeverCharDB",
}

--- Every key on disk, in the order the settings page shows its settings, then
--- the state the addon keeps by itself. Fields:
---   key       the name in the saved table
---   scope     "account" (LFGForeverDB) or "character" (LFGForeverCharDB)
---   variable  the Blizzard Settings variable, for the eleven that are settings
---             (prefixed with the addon's name: variables share one registry
---             across every addon, Blizzard_Setting.lua:390-395)
---   type      the Lua type a usable value has
---   default   what a reader answers when nothing usable is saved, and what
---             Settings.RegisterAddOnSetting writes for a missing setting
---   min       (whisperLogSize only) the smallest usable number
LFGF.SAVED_KEYS = {
	-- How many received whispers the Whispers tab keeps.
	{ key = "whisperLogSize", scope = ACCOUNT, variable = "LFGFOREVER_WHISPER_LOG_SIZE",
		type = "number", default = 200, min = 1 },

	-- Ask to Join: whisper the leader with the message, or open a whisper box.
	{ key = "askToJoinAutoWhisper", scope = ACCOUNT, variable = "LFGFOREVER_ASK_TO_JOIN_AUTO_WHISPER",
		type = "boolean", default = true },
	-- The Ask to Join whisper, PER CHARACTER since 0.11.0. Six placeholders are
	-- filled in when the button is clicked (LFGF.AskToJoinMessage, core/main.lua):
	-- %class%, %level%, %talents%, %role%, and the group's %dungeon% and
	-- %dungeon_en%, rather than string.format's %s and %d, because the player
	-- edits this text and a stray % must not be read as a format directive. No
	-- addon tag: the leader reads a greeting from a player, not an advert. %role%
	-- is not in the default, by the author's decision: players add it themselves
	-- (.claude/rules/role-placeholder.md). %dungeon_en% is, at the end, by the
	-- author's decision: a group with nothing to name (Quests & Zones) then
	-- reads "...Inv please to ". core/settings.lua moves a character still
	-- holding an older default to this one (.claude/rules/ask-to-join-dungeon.md).
	{ key = "askToJoinMessage", scope = CHARACTER, variable = "LFGFOREVER_ASK_TO_JOIN_MESSAGE",
		type = "string", default = "Hi! I am a %talents% %class%, %level%. Inv please to %dungeon_en%" },

	-- Invite: whisper the invited player with the message (0.12.0-dev.1).
	{ key = "inviteAutoWhisper", scope = ACCOUNT, variable = "LFGFOREVER_INVITE_AUTO_WHISPER",
		type = "boolean", default = true },
	-- The Invite whisper, per character from the start, %dungeon% filled in from
	-- the player's own listing or the ticked activities (LFGF.InviteWhisperMessage,
	-- core/main.lua; .claude/rules/invite-whisper.md). The wording is the author's.
	-- The default names them in English (%dungeon_en%), by the author's decision:
	-- Forever is mostly English-speaking. core/settings.lua moves a character
	-- still holding the older "%dungeon%" default to this one
	-- (.claude/rules/dungeon-en-placeholder.md).
	{ key = "inviteMessage", scope = CHARACTER, variable = "LFGFOREVER_INVITE_MESSAGE",
		type = "string", default = "Hey! Want to join %dungeon_en%?" },
	-- ENABLE ADVANCED MESSAGING: shows the Filters tab's two Add to whispers
	-- boxes, under Playstyle and Languages, and lets their text reach the Ask
	-- to Join and Invite whispers (LFGF.AdvancedMessaging, core/main.lua).
	-- Off by default, account-wide, by the author's decisions.
	-- .claude/rules/whisper-addition.md
	{ key = "advancedMessaging", scope = ACCOUNT, variable = "LFGFOREVER_ADVANCED_MESSAGING",
		type = "boolean", default = false },

	-- SHOW ALL LEVEL ACTIVITIES: when on, the filter panel offers and searches
	-- every activity, not only those whose suggested level range holds the
	-- player's level (LFGF.Activities, core/filterpanel_search.lua). OUR OWN SETTING,
	-- not Blizzard's CVar disableSuggestedLevelActivityFilter, which this addon
	-- neither reads nor writes: writing it from addon code would leave a value
	-- set by tainted code in Blizzard's CVarCallbackRegistry cache
	-- (CvarUtil.lua:132-138), which their finder then reads. Off by default, like
	-- the CVar (CVars.lua:625). .claude/rules/level-range-filter.md
	{ key = "showAllLevelRanges", scope = ACCOUNT, variable = "LFGFOREVER_SHOW_ALL_LEVEL_RANGES",
		type = "boolean", default = false },
	-- SHOW SUGGESTED LEVEL RANGES: each activity menu row ends in its range,
	-- "Deadmines (17 - 24)" (LFGF.ActivityMenuText, core/filterpanel_search.lua).
	{ key = "showActivityLevelRanges", scope = ACCOUNT, variable = "LFGFOREVER_SHOW_ACTIVITY_LEVEL_RANGES",
		type = "boolean", default = true },

	-- THE GUILD AND FRIEND MARKS (core/relations.lua). Off means no icon, no
	-- moving up, and no call to that API at all, in both lists. Friends were OFF
	-- and labelled Experimental until 0.21.0-dev.7, while the friend system was
	-- disabled in the Forever beta; confirmed working in the client on
	-- 2026-10-12, now ON by default. A new default only reaches players with
	-- nothing saved: every older file holds false, and keeps it, by the
	-- author's decision (.claude/rules/relation-icons.md).
	{ key = "markGuildmates", scope = ACCOUNT, variable = "LFGFOREVER_MARK_GUILDMATES",
		type = "boolean", default = true },
	{ key = "markFriends", scope = ACCOUNT, variable = "LFGFOREVER_MARK_FRIENDS",
		type = "boolean", default = true },
	-- SORT PLAYERS BY: the order of the players list's Players box, one of
	-- LFGF.PLAYER_SORT_ORDERS (core/main.lua), saved by name. "newest" is the
	-- order the list always kept before the setting existed.
	-- .claude/rules/player-sort-order.md
	{ key = "playerSortOrder", scope = ACCOUNT, variable = "LFGFOREVER_PLAYER_SORT_ORDER",
		type = "string", default = "newest" },
	-- SHOW LISTING NOTES: a listing's details text on a line of its own in the
	-- players list, in every category (InlineNote, core/listpanel.lua). Read
	-- when the list is built. On by default, so Quests & Zones keep the note
	-- they always had. .claude/rules/inline-note.md
	{ key = "showListingNotes", scope = ACCOUNT, variable = "LFGFOREVER_SHOW_LISTING_NOTES",
		type = "boolean", default = true },

	-- THE MINIMAP BUTTON (core/minimap.lua). The addon compartment entry is
	-- declared in the TOC and is not governed by this: it is Blizzard's menu.
	{ key = "showMinimapButton", scope = ACCOUNT, variable = "LFGFOREVER_SHOW_MINIMAP_BUTTON",
		type = "boolean", default = true },
	-- ENABLE CHAT MESSAGES: while off, LFG Forever writes nothing in the
	-- player's chat window, the load greeting included (LFGF.Print and
	-- LFGF.PrintSystemMessage, core/main.lua). Whispers and raid lines sent to
	-- other players are not affected. On by default, account-wide, by the
	-- author's decisions. .claude/rules/enable-chat-messages.md
	{ key = "showChatMessages", scope = ACCOUNT, variable = "LFGFOREVER_SHOW_CHAT_MESSAGES",
		type = "boolean", default = true },
	-- ARMORY REGION: which of Blizzard's armories View character armory links
	-- to, "auto" (the game's own region) or one of us / eu / kr / tw, saved by
	-- name (LFGF.ARMORY_REGIONS, LFGF.ArmoryRegion, core/main.lua). Auto by
	-- default, account-wide, by the author's decisions.
	-- .claude/rules/armory-link.md
	{ key = "armoryRegion", scope = ACCOUNT, variable = "LFGFOREVER_ARMORY_REGION",
		type = "string", default = "auto" },
	-- PLAYER RATINGS: the window's third tab, listing Blizzard's Recent Allies
	-- with one to three stars each (core/playerratings.lua), the marks in the
	-- lists, the rating order, the "Do you want to rate them?" chat line and
	-- the last party members list. ON by default, by the author's decision. A
	-- saved off stays off. .claude/rules/player-ratings.md
	{ key = "showPlayerRatings", scope = ACCOUNT, variable = "LFGFOREVER_SHOW_PLAYER_RATINGS",
		type = "boolean", default = true },
	-- ASK FOR A NOTE WHEN RATING: a star click on the Player ratings tab opens
	-- the note popup for that player (core/playerratings.lua). ON by default,
	-- by the author's decision; a saved off stays off.
	-- .claude/rules/player-notes.md
	{ key = "askForPlayerNote", scope = ACCOUNT, variable = "LFGFOREVER_ASK_FOR_PLAYER_NOTE",
		type = "boolean", default = true },
	-- ENABLE RAID MANAGER: the window's fourth tab, where a player plans the
	-- raid, leader or not (core/raidmanager.lua). ON by default, account-wide, in a
	-- settings section of its own, by the author's decisions.
	-- .claude/rules/raid-manager.md
	{ key = "showRaidManager", scope = ACCOUNT, variable = "LFGFOREVER_SHOW_RAID_MANAGER",
		type = "boolean", default = true },
	-- My templates, the Raid manager's named setups, in save order (core/main.lua,
	-- LFGF.RaidTemplates). Account-wide, by the author's decision 30.
	-- .claude/rules/raid-manager.md, "My templates"
	{ key = "raidTemplates", scope = ACCOUNT, type = "table" },
	-- The Raid groups grid's cells (core/raidmanager_cells.lua): what each cell
	-- wants, per size, only where it differs from the default. PER CHARACTER,
	-- by the author's decision of 2026-12-01 (G12 had it account-wide): each
	-- character's raid plan is its own; only My templates are shared.
	-- .claude/rules/raid-manager.md, "Keeping the plan across a reload"
	{ key = "raidManagerCells", scope = CHARACTER, type = "table" },
	-- The Raid settings section's Raid size, loot rules and Auto-response
	-- (core/raidlootrules.lua): the four ticks, the soft reserve count and
	-- link, the hard reserved items, the loot council's rules, the note (the
	-- Auto-response) and raidSize (5, 10, 20 or 40; nil for Auto), which sizes
	-- the Raid groups grid. Per character, by the same decision (decision 30
	-- had it account-wide).
	{ key = "raidLootRules", scope = CHARACTER, type = "table" },
	-- Where each member sits in this character's plan (core/raidmanager_placement.lua):
	-- player key -> { slot, guid }, slot nil for a member with no cell. Per
	-- character: it is this character's own raid.
	{ key = "raidManagerMembers", scope = CHARACTER, type = "table" },
	-- The size of this character's last Group Finder listing (5, 10, 20 or
	-- 40), which Raid size's Auto keeps once the listing ends
	-- (core/raidmanager_placement.lua, LFGF.RaidLastListingSize; decision R4,
	-- raid-manager-grid.md, "A new size places everyone again"). Blizzard's
	-- Defaults forgets it.
	{ key = "raidListingSize", scope = CHARACTER, type = "number" },
	-- Auto-respond left ON (core/raidautorespond.lua), so it is ON again after
	-- a /reload or login; cleared whenever it turns OFF. Per character, by the
	-- author's decision of 2026-12-01 (AR3 had it in memory only).
	{ key = "raidAutoRespond", scope = CHARACTER, type = "boolean" },

	-- The search row's category and ticked activities
	-- (core/filterpanel_search.lua): { category, activities = { id, ... } },
	-- saved on every change and restored when the window is built. PER
	-- CHARACTER, by the author's decision of 2026-12-01 (saved-filters.md
	-- decisions 1 and 19 had them unsaved); Blizzard's Defaults forgets it.
	{ key = "searchSelection", scope = CHARACTER, type = "table" },
	-- The Filters tab as last searched, reset or applied from My filters
	-- (core/main.lua, LFGF.SavedFilters; .claude/rules/saved-filters.md). PER
	-- CHARACTER, by the author's decision: a level-60 main and a level-20 alt
	-- want different filters. The account-wide record older versions wrote is
	-- never read.
	{ key = "filters", scope = CHARACTER, type = "table" },
	-- My filters, in save order (core/main.lua, LFGF.MyFilters; my-filters.md).
	-- Account-wide, by the author's decision: every character can apply them.
	{ key = "myFilters", scope = ACCOUNT, type = "table" },
	-- The Filters tab sections the player collapsed, a set of section keys
	-- (core/main.lua, LFGF.CollapsedFilterSections;
	-- .claude/rules/collapsible-filter-sections.md). Per character, like the
	-- filters.
	{ key = "collapsedFilterSections", scope = CHARACTER, type = "table" },
	-- The activity menu's favorite dungeons and raids, activity ID -> true
	-- (core/filterpanel_search.lua). Per character, by the author's decision;
	-- Blizzard's Defaults forgets them (core/settings.lua).
	{ key = "favoriteActivities", scope = CHARACTER, type = "table" },
	-- The players' ratings, one to three stars each, keyed by "Firstname Surname"
	-- (core/main.lua, LFGF.PlayerRating; added in 1.5.0-dev.5,
	-- .claude/rules/player-ratings.md). Kept when the Player ratings setting is
	-- off, and when the player is no longer a recent ally.
	{ key = "playerRatings", scope = ACCOUNT, type = "table" },
	-- The players' notes, up to 127 letters each, keyed like the ratings and
	-- account-wide like them, but apart from them: a note needs no rating
	-- (core/playernotes.lua, LFGF.PlayerNote; added in 2.10.0-dev.1,
	-- .claude/rules/player-notes.md). A removed setting once saved a boolean
	-- under this name; anything but a table reads as no notes.
	{ key = "playerNotes", scope = ACCOUNT, type = "table" },
	-- The last five players who joined your party, newest first, each with
	-- their name, class, level, GUID, your zone and the time they joined
	-- (core/recentparty.lua; added in 1.5.0-dev.14,
	-- .claude/rules/player-ratings.md). Per character, by the author's
	-- decision: Blizzard's Recent Allies are each character's own.
	{ key = "recentPartyMembers", scope = CHARACTER, type = "table" },

	-- The window's centre, as an offset from UIParent's centre in UIParent
	-- units, and its size in its own units (core/window.lua). No default: with
	-- nothing saved the window opens at its own default place and size.
	{ key = "windowX", scope = ACCOUNT, type = "number" },
	{ key = "windowY", scope = ACCOUNT, type = "number" },
	{ key = "windowWidth", scope = ACCOUNT, type = "number" },
	{ key = "windowHeight", scope = ACCOUNT, type = "number" },
	-- The window's size in Compact mode, saved apart from the full window's
	-- by the author's decision (core/window.lua; .claude/rules/compact-mode.md).
	-- With nothing saved, Compact mode is the full size less the filter column.
	{ key = "compactWindowWidth", scope = ACCOUNT, type = "number" },
	{ key = "compactWindowHeight", scope = ACCOUNT, type = "number" },
	-- Compact mode itself: true while this character left the window compact,
	-- nil otherwise; anything else reads as the full window. Written on every
	-- switch and read when the window is built (core/window.lua). PER
	-- CHARACTER, by the author's decision; Reset window position and size,
	-- and so Blizzard's Defaults, forget it.
	{ key = "compactMode", scope = CHARACTER, type = "boolean" },

	-- Where on the minimap's rim the button sits, in degrees counter-clockwise
	-- from the right (core/minimap.lua). 225 -- bottom left -- is LibDBIcon's
	-- default (LibDBIcon-1.0.lua:157), so a first install lands where players
	-- expect minimap buttons.
	{ key = "minimapAngle", scope = ACCOUNT, type = "number", default = 225 },
}

local byKey = {}
for _, entry in ipairs(LFGF.SAVED_KEYS) do
	byKey[entry.key] = entry
end

local function EntryFor(key)
	local entry = byKey[key]
	if not entry then
		-- A typo in a key would otherwise read nil forever, silently.
		error("LFG Forever: no saved key named " .. tostring(key), 3)
	end
	return entry
end

local function GlobalNameFor(scope)
	local name = GLOBAL_NAMES[scope]
	if not name then
		error("LFG Forever: no saved table for scope " .. tostring(scope), 3)
	end
	return name
end

--- The saved table for a scope ("account" or "character"), created if it is
--- missing or is not a table. Creating it as a global is what makes the client
--- save it on logout: that is what the TOC's SavedVariables lines mean.
function LFGF.SavedTable(scope)
	local name = GlobalNameFor(scope)
	if type(_G[name]) ~= "table" then
		_G[name] = {}
	end
	return _G[name]
end

--- The raw saved value of a key, or nil. Never creates a table: callable
--- before ADDON_LOADED, when the tables may not exist, and anything can be on
--- disk -- the caller decides what is usable.
function LFGF.SavedValue(key)
	local entry = EntryFor(key)
	local saved = _G[GLOBAL_NAMES[entry.scope]]
	if type(saved) ~= "table" then
		return nil
	end
	return saved[entry.key]
end

--- Write a key, creating its table if needed. Writing nil clears the key and
--- never creates a table just to clear it.
function LFGF.SaveValue(key, value)
	local entry = EntryFor(key)
	local name = GLOBAL_NAMES[entry.scope]
	if value == nil then
		if type(_G[name]) == "table" then
			_G[name][entry.key] = nil
		end
		return
	end
	LFGF.SavedTable(entry.scope)[entry.key] = value
end

--- The saved value when it has the key's type (and, for a number with a
--- `min`, is not below it); the default otherwise.
---
--- NOT `value or default`: that would read a saved false as missing and turn
--- an option the player switched off back on.
function LFGF.SavedSetting(key)
	local entry = EntryFor(key)
	local value = LFGF.SavedValue(key)
	if type(value) ~= entry.type then
		return entry.default
	end
	if entry.min and value < entry.min then
		return entry.default
	end
	return value
end

-- THE OLD DEFAULT CONSTANTS, kept as names (settings.lua and the specs read
-- them) and taken from the table, so each value exists once.
LFGF.WHISPER_LOG_DEFAULT_SIZE = byKey.whisperLogSize.default
LFGF.ASK_TO_JOIN_DEFAULT_MESSAGE = byKey.askToJoinMessage.default
LFGF.INVITE_WHISPER_DEFAULT_MESSAGE = byKey.inviteMessage.default
LFGF.SHOW_ALL_LEVEL_RANGES_DEFAULT = byKey.showAllLevelRanges.default
LFGF.SHOW_ACTIVITY_LEVEL_RANGES_DEFAULT = byKey.showActivityLevelRanges.default
LFGF.MARK_GUILDMATES_DEFAULT = byKey.markGuildmates.default
LFGF.MARK_FRIENDS_DEFAULT = byKey.markFriends.default
LFGF.SHOW_MINIMAP_BUTTON_DEFAULT = byKey.showMinimapButton.default
LFGF.MINIMAP_DEFAULT_ANGLE = byKey.minimapAngle.default
LFGF.PLAYER_SORT_ORDER_DEFAULT = byKey.playerSortOrder.default
