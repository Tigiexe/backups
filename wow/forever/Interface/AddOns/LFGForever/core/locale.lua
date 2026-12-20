-- LFGForever -- core/locale.lua
--
-- Every word LFG Forever shows, by key, in English -- and the one place a
-- LANGUAGE PACK can replace them. The first file the .toc loads, so by the time
-- any other file runs, LFGF.L already holds the words it should show.
--
-- A LANGUAGE PACK is a separate addon, LoadOnDemand, whose TOC carries
--   ## X-LFGForever-LanguagePack: 1
--   ## AllowAddOnTableAccess: 1
-- and whose only file fills its OWN addon table (the second vararg every file
-- gets) with { api = 1, language = "...", strings = { KEY = "...", ... } }.
-- This file walks the addon list, loads the FIRST such addon that works, reads
-- that table back, and copies each string it accepts over the English one.
-- Enabling or disabling the pack in the AddOns list is the language switch;
-- with no pack, nothing here changes a word. .claude/rules/language-packs.md
--
-- NOT HERE, by the author's decisions: the whisper text sent to other players
-- (the two default messages, the class and talent words, the "or" joiner; all
-- in core/main.lua and core/talents.lua), which stays English whatever the
-- pack; the %class%-style placeholders; the name "LFG Forever"; and anything
-- the game itself names -- dungeons, zones, categories, playstyles.
local addonName, LFGF = ...

--- The client's own string, so a German client keeps Blizzard's German for
--- these words when no pack is installed, as it always did; the English is
--- only for a client that lacks the global. Read once, here: GlobalStrings
--- are loaded before any addon file runs, and never change after.
local function Blizzard(globalName, english)
	local value = _G[globalName]
	if type(value) == "string" and value ~= "" then
		return value
	end
	return english
end

--- A class's name the way the client says it -- LOCALIZED_CLASS_NAMES_MALE,
--- built by Blizzard_FrameXMLBase/Constants.lua:37 before any addon loads --
--- with the English behind it.
local function ClassName(token, english)
	local names = LOCALIZED_CLASS_NAMES_MALE
	local value = type(names) == "table" and names[token]
	if type(value) == "string" and value ~= "" then
		return value
	end
	return english
end

-- KEY RULES (a spec holds the code to them):
--   * a key whose value is passed to string.format / SetFormattedText ends in
--     _FORMAT, and only those do -- what a pack's value is checked against;
--   * a key is never reused with a new meaning: change the English meaning,
--     change the key, so an older pack falls back to English instead of
--     showing the wrong words.
local L = {
	-- core/main.lua
	COMBAT_SETTINGS = "settings can't be opened during combat.",
	LOADED_VERSION_FORMAT = "%s %s loaded. Type %s",
	LOADED_FORMAT = "%s loaded. Type %s",

	-- core/relations.lua
	RELATION_GUILD = Blizzard("LFG_LIST_GUILD_MEMBER", "Guild Member"),
	RELATION_FRIEND = Blizzard("LFG_LIST_FRIEND", "Friend"),

	-- core/settings.lua. A *_LABEL here is a Settings row label: one line, no
	-- wrap, about 28 characters (Blizzard_SettingControls.lua:338-341).
	SETTINGS_WHISPER_LOG_SIZE_LABEL = "Whisper log size",
	SETTINGS_WHISPER_LOG_SIZE_TOOLTIP =
		"How many received whispers the Whispers tab keeps. When there are more, the oldest are removed.",
	SETTINGS_ASK_TO_JOIN_AUTO_WHISPER_LABEL = "Auto-whisper on Ask to Join",
	SETTINGS_ASK_TO_JOIN_AUTO_WHISPER_TOOLTIP = "When on, Ask to Join whispers the group leader your message. "
		.. "When off, it opens a whisper so you can type your own.",
	SETTINGS_ASK_TO_JOIN_MESSAGE_LABEL = "Message",
	SETTINGS_ASK_TO_JOIN_MESSAGE_TOOLTIP = "%class% and %level% become your class and level. %talents% becomes your active talent tree: the one you have spent the most points in. %role% becomes the roles you selected in Blizzard's Group Finder. "
		.. "%dungeon% becomes the dungeon you are trying to join, in your game's client language. "
		.. "%dungeon_en% becomes the dungeon you are trying to join, in English. "
		.. "Up to 200 characters. Saved for this character.",
	-- The "?" beside each message box: a title, then one bulleted line per
	-- keyword, "<keyword> - <description>". Only the description is here: the
	-- keyword, its colour and the bullet are added by core/settings.lua.
	SETTINGS_PLACEHOLDERS_TITLE = "Placeholders",
	SETTINGS_PLACEHOLDER_CLASS = "your class",
	SETTINGS_PLACEHOLDER_LEVEL = "your level",
	SETTINGS_PLACEHOLDER_TALENTS = "your main talent tree: the one with the most points",
	SETTINGS_PLACEHOLDER_ROLE = "the roles you selected in Blizzard's Group Finder",
	-- Ask to Join's %dungeon% and %dungeon_en%: the GROUP's activities, not the
	-- player's own listing (the two SETTINGS_PLACEHOLDER_DUNGEON keys are Invite's).
	SETTINGS_PLACEHOLDER_GROUP_DUNGEON = "the dungeon you are trying to join, in your game's client language",
	SETTINGS_PLACEHOLDER_GROUP_DUNGEON_EN = "the dungeon you are trying to join, in English",
	SETTINGS_PLACEHOLDER_DUNGEON = "the dungeons of your listing in your game's client language, "
		.. "or with no listing, the activities selected in the activity filter",
	SETTINGS_PLACEHOLDER_DUNGEON_EN = "the dungeons of your listing in English, "
		.. "or with no listing, the activities selected in the activity filter",
	SETTINGS_INVITE_AUTO_WHISPER_LABEL = "Auto-whisper on Invite",
	SETTINGS_INVITE_AUTO_WHISPER_TOOLTIP = "When on, inviting a player from the players list also "
		.. "whispers them your message. When off, it only invites.",
	SETTINGS_INVITE_MESSAGE_LABEL = "Message",
	SETTINGS_INVITE_MESSAGE_TOOLTIP = "%dungeon% becomes the dungeon of your listing in your game's "
		.. "client language, or all of them if it has several (\"Deadmines, Wailing Caverns or Shadowfang Keep\"). "
		.. "With no listing, it becomes the activities selected in the activity filter. "
		.. "%dungeon_en% becomes the dungeons of your listing in English, "
		.. "or with no listing, the activities selected in the activity filter. "
		.. "Up to 200 characters. Saved for this character.",
	-- The last row of Whispers (.claude/rules/whisper-addition.md, decisions
	-- W12-W16): shows the Filters tab's two Add to whispers boxes.
	SETTINGS_ENABLE_ADVANCED_MESSAGING_LABEL = "Enable advanced messaging",
	SETTINGS_ADVANCED_MESSAGING_TOOLTIP = "Adds two boxes under Playstyle and Languages on the "
		.. "Filters tab. Text you type there is added to the end of your Ask to Join and Invite "
		.. "whispers.",
	SETTINGS_SEARCH_HEADER = "Search",
	SETTINGS_SHOW_ALL_LEVELS_LABEL = "Show all level activities",
	SETTINGS_SHOW_ALL_LEVELS_TOOLTIP = "Show activities for every dungeon and raid, not only the "
		.. "ones suggested for your level.",
	SETTINGS_SHOW_LEVEL_RANGES_LABEL = "Show suggested level ranges",
	SETTINGS_SHOW_LEVEL_RANGES_TOOLTIP = "Show each activity's suggested level range after "
		.. "its name in the activity dropdown, for example Deadmines (17 - 24).",
	SETTINGS_MARK_GUILDMATES_LABEL = "Mark guild members",
	SETTINGS_MARK_GUILDMATES_TOOLTIP = "Show a guild icon beside guildmates and list them first.",
	SETTINGS_MARK_FRIENDS_LABEL = "Mark friends",
	SETTINGS_MARK_FRIENDS_TOOLTIP = "Show a friends icon beside your WoW and Battle.net friends "
		.. "and list them first.",
	-- "Sort players by", in Search: a dropdown whose tooltip adds
	-- one "<name>: <line>" per order (Blizzard_Settings.lua:416-496). Keep each
	-- name short: the dropdown is 220 wide (Blizzard_SettingControls.lua:818).
	SETTINGS_PLAYER_SORT_LABEL = "Sort players by",
	SETTINGS_PLAYER_SORT_PARTS_TOOLTIP = "How players are ordered in the Players list. Your own listing "
		.. "comes first, then friends, players you rated 3 stars and guild members. "
		.. "Players you rated 1 star come last.",
	PLAYER_SORT_NEWEST = "Newest listings",
	PLAYER_SORT_NEWEST_TOOLTIP = "New listings at the top.",
	PLAYER_SORT_OLDEST = "Oldest listings",
	PLAYER_SORT_OLDEST_TOOLTIP = "The longest-listed players at the top.",
	PLAYER_SORT_LEVEL_HIGH = "Highest level",
	PLAYER_SORT_LEVEL_HIGH_TOOLTIP = "Higher levels at the top.",
	PLAYER_SORT_LEVEL_LOW = "Lowest level",
	PLAYER_SORT_LEVEL_LOW_TOOLTIP = "Lower levels at the top.",
	PLAYER_SORT_CLASS = Blizzard("CLASS", "Class"),
	PLAYER_SORT_CLASS_TOOLTIP = "Listings grouped by class.",
	PLAYER_SORT_ROLE = Blizzard("ROLE", "Role"),
	PLAYER_SORT_ROLE_TOOLTIP = "Tanks at the top, then healers, then damage.",
	-- "Show listing notes", the last row of Search: a listing's details text on
	-- a line of its own in the players list (core/listpanel.lua, InlineNote).
	SETTINGS_SHOW_LISTING_NOTES_LABEL = "Show listing notes",
	SETTINGS_SHOW_LISTING_NOTES_TOOLTIP = "Show the details text players and groups wrote for "
		.. "their listing on a line of its own in the players list. Takes effect on your next search.",
	-- The Raid manager: one key for the settings section's header and the
	-- window's fourth tab (core/filterpanel.lua), so the two read alike; the
	-- section's one checkbox and its tooltip, the author's sentence; and the
	-- tab's three section titles (core/raidmanager.lua).
	RAID_MANAGER = "Raid manager",
	SETTINGS_ENABLE_RAID_MANAGER_LABEL = "Enable Raid manager",
	SETTINGS_RAID_MANAGER_TOOLTIP = "Adds a Raid manager tab to plan and manage your raid: "
		.. "its groups, roles and loot rules.",
	RAID_CONTROLS_SECTION_TITLE = "Raid controls",
	RAID_SETTINGS_SECTION_TITLE = "Raid settings",
	RAID_GROUPS_SECTION_TITLE = "Raid groups",
	-- The warning triangle on a collapsed Raid settings, while a loot rule
	-- checkbox is off its default, and on a collapsed Raid groups, while a
	-- seated player has the red border: a white title and a gold line, the
	-- author's choices (core/raidmanager_config.lua, core/raidmanager_grid.lua).
	RAID_SETTINGS_COLLAPSED_TITLE = "Raid settings still apply",
	RAID_SETTINGS_COLLAPSED_TOOLTIP = "This section is collapsed, but its loot rules are still in use.",
	RAID_GROUPS_COLLAPSED_TITLE = "Players don't fit their cells",
	RAID_GROUPS_COLLAPSED_TOOLTIP = "Some players do not match their cell's required class or role.",
	-- The loot rules in Raid settings (core/raidmanager_config.lua), the
	-- author's words: four checkboxes and their tooltips, then the form's
	-- labels for the rows a ticked Soft reserve, Hard reserve or Loot council
	-- shows, with the boxes' grey placeholders.
	RAID_SOFT_RESERVE = "Soft reserve",
	RAID_SOFT_RESERVE_TOOLTIP = "Players reserve items before the raid on a site such as "
		.. "https://softres.it/. A reserved item is rolled for only by the players who reserved it.",
	RAID_HARD_RESERVE = "Hard reserve",
	RAID_HARD_RESERVE_TOOLTIP = "Items hard reserved by the raid leader.",
	RAID_MS_OS = "MS>OS",
	RAID_MS_OS_TOOLTIP = "Main spec over off spec rolls.",
	RAID_SOFT_RESERVES = "Reserves per player",
	RAID_SOFT_RESERVE_LINK = "Soft reserve link",
	RAID_SOFT_RESERVE_LINK_PLACEHOLDER = "Paste the raid's soft reserve link",
	RAID_HARD_RESERVES = "Hard reserved items",
	RAID_HARD_RESERVE_ITEMS_PLACEHOLDER = "Item names, separated by commas",
	RAID_LOOT_COUNCIL = "Loot council",
	RAID_LOOT_COUNCIL_TOOLTIP = "Custom rules for the raid's loot council.",
	RAID_LOOT_COUNCIL_RULES = "Loot council rules",
	RAID_LOOT_COUNCIL_PLACEHOLDER = "Type the loot council's rules",
	-- Raid size, the first row of the form (core/raidmanager_config.lua): its
	-- label, the dropdown's Auto, and its tooltip: what it does, then where
	-- Auto takes the size from.
	RAID_SIZE = "Raid size",
	RAID_SIZE_AUTO = "Auto",
	RAID_SIZE_TOOLTIP = "How many players the Raid groups grid plans for.",
	RAID_SIZE_AUTO_TOOLTIP = "Auto takes the size from your Group Finder listing.",
	-- The Auto-response, the last row of Raid settings
	-- (core/raidmanager_config.lua): its label and grey placeholder; the box's
	-- hover, its label as the title, then what the message is for and that it
	-- is sent only while Raid manager is ON, then the
	-- message filled in, with two red lines when it is long (the first takes
	-- the full message's length and the keyword %wanted%, which code puts in
	-- so it is never translated; the second the length and the 255 limit);
	-- the Copy button, its tooltip and the popup it opens; and what the "?"
	-- says each placeholder becomes. The message itself and what the
	-- placeholders write stay English, like every message LFG Forever sends
	-- (core/raidmanager_text.lua).
	RAID_AUTO_MESSAGE = "Auto-response",
	RAID_AUTO_MESSAGE_PLACEHOLDER = "Type your auto-response",
	RAID_AUTO_MESSAGE_TOOLTIP = "While Raid manager is ON, this message is added to your invites and sent "
		.. "as an automatic reply to whispers, with its placeholders filled in as below.",
	RAID_AUTO_MESSAGE_COPY = "Copy",
	RAID_AUTO_MESSAGE_COPY_TOOLTIP = "Copy the auto-response.",
	RAID_AUTO_MESSAGE_COPY_POPUP_TEXT = "Copy the message with Ctrl+C.",
	RAID_NOTE_SHORTENED_FORMAT = "Longer than one chat message (%d characters), so %s lists roles only.",
	RAID_NOTE_TOO_LONG_FORMAT = "Too long for one chat message: %d / %d characters.",
	RAID_NOTE_HELP_WANTED = "who the raid still needs, from its empty cells: roles, classes and talent trees, "
		.. "or \"none\"",
	RAID_NOTE_HELP_LOOT_RULES = "the ticked loot rules, such as \"2 SR, HR: items, MS>OS, Loot Council: rules\"",
	RAID_NOTE_HELP_SR_NUMBER = "how many items each player may soft reserve, while Soft reserve is ticked",
	RAID_NOTE_HELP_SR_LINK = "the soft reserve link, while Soft reserve is ticked",
	RAID_NOTE_HELP_HR_ITEMS = "the hard reserved items, while Hard reserve is ticked",
	-- The Raid controls section's ON / OFF button, which answers whispers
	-- with the Auto-response and adds the loot rules to invites
	-- (core/raidmanager.lua, core/raidautorespond.lua, which call it
	-- Auto-respond): its two labels, its tooltip's title and line, why nothing
	-- is sent (in red in the tooltip, and in chat the first time; the second
	-- takes the message's length and the 255 limit), and the chat line for
	-- each way it switches itself OFF.
	RAID_AUTO_RESPOND = "Raid manager",
	RAID_AUTO_RESPOND_ON = "Raid manager: ON",
	RAID_AUTO_RESPOND_OFF = "Raid manager: OFF",
	RAID_AUTO_RESPOND_TOOLTIP = "Turn it ON to answer whispers with your Auto-response and add your loot rules "
		.. "to the invites you send.",
	RAID_AUTO_RESPOND_EMPTY = "Raid manager sends nothing while your Auto-response is empty.",
	RAID_AUTO_RESPOND_TOO_LONG_FORMAT = "Raid manager sends nothing while your Auto-response is too long "
		.. "for one chat message (%d / %d characters).",
	RAID_AUTO_RESPOND_OFF_FULL = "Raid manager is OFF: your raid is full.",
	RAID_AUTO_RESPOND_OFF_LISTING = "Raid manager is OFF: your Group Finder listing ended.",
	RAID_AUTO_RESPOND_OFF_PLAN = "Raid manager is OFF: the raid was reset or a template was applied.",
	-- The window header's pulsing "Raid manager: ON" line (core/window.lua):
	-- its tooltip's line, under RAID_AUTO_RESPOND_ON as the title.
	RAID_AUTO_RESPOND_INDICATOR_TOOLTIP = "Answers whispers with your Auto-response and adds your loot rules "
		.. "to the invites you send. Click to open the Raid manager.",
	-- Send loot rules, the Raid controls section's second button
	-- (core/raidmanager.lua, core/raidlootrules.lua): its label, its tooltip's
	-- line, and why nothing is sent (in red in the tooltip, and in chat on a
	-- click). The message itself stays English (core/raidmanager_text.lua).
	RAID_SEND_LOOT_RULES = "Send loot rules",
	RAID_SEND_LOOT_RULES_TOOLTIP = "Post your loot rules in party or raid chat.",
	RAID_SEND_LOOT_RULES_NOTHING = "Send loot rules has nothing to send: tick a loot rule in Raid settings, "
		.. "or fill in its text.",
	RAID_SEND_LOOT_RULES_SOLO = "Join a party or raid to send your loot rules.",
	RAID_SEND_LOOT_RULES_LOCKED = "Your loot rules can't be sent during a boss fight or while the game hides chat.",
	-- Apply groups, the Raid controls section's third button (core/raidmanager.lua,
	-- core/raidapplygroups.lua): its label, its tooltip's line, why it is
	-- greyed (in red in the tooltip; IN_COMBAT is followed by the players'
	-- names), and the chat line when it stops before everyone is moved, with
	-- the button's label for %s.
	RAID_APPLY_GROUPS = "Apply groups",
	RAID_APPLY_GROUPS_TOOLTIP = "Move everyone in your raid into the group the Raid groups grid shows them in.",
	RAID_APPLY_GROUPS_NOT_RAID = "Join a raid to move its players into groups.",
	RAID_APPLY_GROUPS_NOT_LEADER = "Only the raid leader or an assistant can move players into groups.",
	RAID_APPLY_GROUPS_MOVING = "Moving players into their groups...",
	RAID_APPLY_GROUPS_UNREAD = "Some players in your raid can't be read yet. Try again in a moment.",
	RAID_APPLY_GROUPS_IN_PLACE = "Everyone is already in their group.",
	RAID_APPLY_GROUPS_COMBAT = "Groups can't be changed during combat or a boss fight.",
	RAID_APPLY_GROUPS_IN_COMBAT = "Groups can't be changed while these players are in combat:",
	RAID_APPLY_GROUPS_STOPPED_FORMAT = "%s stopped before everyone was in their group.",
	-- My templates, the Raid manager's named setups, on the Raid controls title
	-- line: "My templates | Save new template | Reset raid" (core/raidmanager.lua),
	-- the author's words, mirroring My filters'. The rest are My filters'
	-- sentences with "template" for "filter", by the author's decision.
	MY_TEMPLATES = "My templates",
	SAVE_NEW_TEMPLATE = "Save new template",
	RESET_RAID = "Reset raid",
	RAID_TEMPLATE_PROMPT = "Name your new template:",
	RAID_TEMPLATES_FULL_FORMAT = "My templates holds up to %d templates. Delete one to save a new template.",
	RAID_TEMPLATE_EMPTY = "Type a name for your new template.",
	RAID_TEMPLATE_TOO_LONG_FORMAT = "Use at most %d letters.",
	-- In red, above the box, while the name typed is one already saved.
	RAID_TEMPLATE_OVERWRITE_WARNING_FORMAT = 'You already have a template named "%s". It will be overwritten.',
	-- Chat lines, after "LFG Forever: ".
	RAID_TEMPLATE_SAVED_FORMAT = 'template "%s" saved.',
	RAID_TEMPLATE_OVERWRITTEN_FORMAT = 'template "%s" overwritten.',
	RAID_TEMPLATE_APPLIED_FORMAT = 'template "%s" applied.',
	RAID_TEMPLATE_DELETED_FORMAT = 'template "%s" deleted.',
	-- Reset raid asks first, the author's one difference from Reset filters
	-- (decision 30). One line.
	RESET_RAID_CONFIRM = "Reset Raid settings and Raid groups to their defaults?",
	-- The Raid groups grid (core/raidmanager_grid.lua, core/raidmanager_cells.lua,
	-- .claude/rules/raid-manager.md): a group's header, the game's "Group %d";
	-- the line under the groups counting the players the grid has no cell for,
	-- one key for exactly 1 and one for any other count, and its tooltip's
	-- last line; what an empty cell wants, in its tooltip ("Tank", "Warrior
	-- (Tank)", "Mage or Warlock", "Any"); the cell's menu; and a filled box's
	-- tooltip.
	RAID_GROUP_NUMBER_FORMAT = Blizzard("GROUP_NUMBER", "Group %d"),
	RAID_NOT_VISIBLE_ONE = "1 player is not visible due to the raid size.",
	RAID_NOT_VISIBLE_FORMAT = "%d players are not visible due to the raid size.",
	RAID_NOT_VISIBLE_TOOLTIP = "Choose a bigger Raid size in Raid settings to see them.",
	RAID_CELL_ANY = "Any",
	RAID_CELL_CLASS_ROLE_FORMAT = "%s (%s)",
	-- A role cell's words: the role once, then its picks joined with the
	-- separator, "Damage: Warrior, Hunter"; an Any cell's picks alone.
	RAID_CELL_ROLE_PICKS_FORMAT = "%s: %s",
	RAID_CELL_PICKS_SEPARATOR = ", ",
	RAID_CELL_ROLE = Blizzard("ROLE", "Role"),
	RAID_CELL_CLASSES = "Classes",
	RAID_CELL_RESET = "Reset cell",
	-- The cell menu's first entry, on a member whose role is all that keeps
	-- them from fitting: the cell's role, its icon then its word ("Set role
	-- to [icon] Tank"). Blizzard's party menu says "Set Role".
	RAID_CELL_SET_ROLE_FORMAT = "Set role to %s",
	RAID_CELL_CLICK_TO_CHANGE = "Click to choose what this cell wants.",
	RAID_MEMBER_WANTS_FORMAT = "This cell wants %s.",
	RAID_MEMBER_NO_ROLE = "No role chosen yet.",
	RAID_MEMBER_OFFLINE = Blizzard("PLAYER_OFFLINE", "Offline"),
	RAID_MEMBER_DRAG_HINT = "Drag to move this player in your plan.",
	-- A chat line: the member's full name, then the role's word (ROLE_TANK,
	-- ROLE_HEALER, ROLE_DAMAGE). Blizzard refuses the role in combat.
	RAID_ROLE_AFTER_COMBAT_FORMAT = "%s's role will be set to %s when combat ends.",
	-- The talent trees a cell can ask for, by class and tree (read by code,
	-- L["RAID_SPEC_" .. id], core/raidmanager_cells.lua). Feral is listed
	-- twice, as a tank and as damage.
	RAID_SPEC_WARRIOR_ARMS = "Arms Warrior",
	RAID_SPEC_WARRIOR_FURY = "Fury Warrior",
	RAID_SPEC_WARRIOR_PROTECTION = "Protection Warrior",
	RAID_SPEC_PALADIN_HOLY = "Holy Paladin",
	RAID_SPEC_PALADIN_PROTECTION = "Protection Paladin",
	RAID_SPEC_PALADIN_RETRIBUTION = "Retribution Paladin",
	RAID_SPEC_HUNTER_BEAST_MASTERY = "Beast Mastery Hunter",
	RAID_SPEC_HUNTER_MARKSMANSHIP = "Marksmanship Hunter",
	RAID_SPEC_HUNTER_SURVIVAL = "Survival Hunter",
	RAID_SPEC_ROGUE_ASSASSINATION = "Assassination Rogue",
	RAID_SPEC_ROGUE_COMBAT = "Combat Rogue",
	RAID_SPEC_ROGUE_SUBTLETY = "Subtlety Rogue",
	RAID_SPEC_PRIEST_DISCIPLINE = "Discipline Priest",
	RAID_SPEC_PRIEST_HOLY = "Holy Priest",
	RAID_SPEC_PRIEST_SHADOW = "Shadow Priest",
	RAID_SPEC_SHAMAN_ELEMENTAL = "Elemental Shaman",
	RAID_SPEC_SHAMAN_ENHANCEMENT = "Enhancement Shaman",
	RAID_SPEC_SHAMAN_RESTORATION = "Restoration Shaman",
	RAID_SPEC_MAGE_ARCANE = "Arcane Mage",
	RAID_SPEC_MAGE_FIRE = "Fire Mage",
	RAID_SPEC_MAGE_FROST = "Frost Mage",
	RAID_SPEC_WARLOCK_AFFLICTION = "Affliction Warlock",
	RAID_SPEC_WARLOCK_DEMONOLOGY = "Demonology Warlock",
	RAID_SPEC_WARLOCK_DESTRUCTION = "Destruction Warlock",
	RAID_SPEC_DRUID_BALANCE = "Balance Druid",
	RAID_SPEC_DRUID_FERAL_TANK = "Feral Druid (Tank)",
	RAID_SPEC_DRUID_FERAL_DAMAGE = "Feral Druid (Damage)",
	RAID_SPEC_DRUID_RESTORATION = "Restoration Druid",
	-- The key binding's label, on Blizzard's Keybindings page (core/slash.lua)
	-- and on the key binding row of LFG Forever's page. The key opens and
	-- closes it. The row's button opens Blizzard's Keybindings page.
	BINDING_OPEN_WINDOW = "Open LFG Forever",
	KEYBINDINGS = Blizzard("SETTINGS_KEYBINDINGS_LABEL", "Keybindings"),
	SETTINGS_KEYBINDING_TOOLTIP = "Set the key on Blizzard's Keybindings page.",
	-- Player ratings: one key for the tab's title (core/playerratings.lua) and
	-- the settings page's section header, so the two read alike; the
	-- section's first row, its on/off checkbox, worded like Enable Raid
	-- manager, and that row's tooltip.
	PLAYER_RATINGS = "Player ratings",
	SETTINGS_ENABLE_PLAYER_RATINGS_LABEL = "Enable player ratings",
	SETTINGS_PLAYER_RATINGS_TOOLTIP = "Rate recent allies on how they behaved and played, "
		.. "so next time you know who to invite and who to avoid.",
	SETTINGS_MINIMAP_BUTTON_LABEL = "Show minimap button",
	SETTINGS_MINIMAP_BUTTON_TOOLTIP = "Show a button on the edge of the minimap that opens and "
		.. "closes LFG Forever. Drag it to move it. /lfg works either way.",
	-- The row after Show minimap button, worded like Enable Raid manager; the
	-- tooltip chosen by the author (.claude/rules/enable-chat-messages.md).
	SETTINGS_ENABLE_CHAT_MESSAGES_LABEL = "Enable chat messages",
	SETTINGS_CHAT_MESSAGES_TOOLTIP = "Shows LFG Forever's messages in your chat, "
		.. "including the load message. Whispers you send are not affected.",
	-- The row after Enable chat messages (.claude/rules/armory-link.md): which
	-- armory View character armory links to, and its five options. Europe,
	-- Korea and Taiwan are Blizzard's own words; Blizzard has none for the
	-- Americas and Oceania region.
	SETTINGS_ARMORY_REGION_LABEL = "Armory region",
	SETTINGS_ARMORY_REGION_TOOLTIP = "Which armory View character armory links to. "
		.. "Auto uses your game's region.",
	ARMORY_REGION_AUTO = "Auto",
	ARMORY_REGION_US = "Americas",
	ARMORY_REGION_EU = Blizzard("EUROPE", "Europe"),
	ARMORY_REGION_KR = Blizzard("KOREA", "Korea"),
	ARMORY_REGION_TW = Blizzard("TAIWAN", "Taiwan"),
	-- The settings page's sentence above Report a bug. %s is a language
	-- pack's exact title, which stays English; the quote marks around it are
	-- the translation's.
	SETTINGS_LANGUAGE_PACKS_FORMAT = "LFG Forever is also available in other languages. "
		.. "Each one is a separate addon on CurseForge, for example \"%s\".",
	SETTINGS_REPORT_BUG_LABEL = "Found a bug or have an idea?",
	SETTINGS_REPORT_BUG_TOOLTIP = "Tell us on Discord.",
	REPORT_BUG_POPUP_TEXT = "Copy the link with Ctrl+C and paste it into your browser.",
	-- The window header's Report a bug, beside Blizzard's bug icon. Its
	-- tooltip is the two sentences above.
	REPORT_BUG = "Report a bug",
	-- core/main.lua: the popup the Whispers tab's Copy Character Name opens.
	-- The player's name is in the box under it, selected.
	COPY_CHARACTER_NAME_POPUP_TEXT = "Copy the name with Ctrl+C.",
	-- core/main.lua: the three lists' right-click menu entry that opens a
	-- popup with the player's armory link to copy; the popup says
	-- REPORT_BUG_POPUP_TEXT.
	VIEW_ARMORY = "View character armory",
	-- core/window.lua: Compact mode's toggle, left of the Filters tab, and the
	-- warning beside it while a hidden filter is set (its title is
	-- COLLAPSED_FILTERS_TITLE). The toggle's titles are Blizzard's own words.
	COMPACT_COLLAPSE = Blizzard("CONTEXT_ACTION_LABEL_COLLAPSE", "Collapse"),
	COMPACT_COLLAPSE_TOOLTIP = "Hide the filters, whispers and player ratings to make the window narrower. Your filters still apply.",
	COMPACT_EXPAND = Blizzard("CONTEXT_ACTION_LABEL_EXPAND", "Expand"),
	COMPACT_EXPAND_TOOLTIP = "Show the filters, whispers and player ratings again.",
	COMPACT_FILTERS_TOOLTIP = "The filters are hidden, but they are still used in your search.",
	-- The settings page's Reset player ratings and notes row, the last of the
	-- Player ratings section (core/settings.lua); its button is RESET.
	SETTINGS_RESET_PLAYER_RATINGS_LABEL = "Player ratings and notes",
	SETTINGS_RESET_PLAYER_RATINGS_TOOLTIP = "Delete every rating and note you gave to other players, on all your characters.",
	SETTINGS_RESET_WINDOW_LABEL = "Window position and size",
	SETTINGS_RESET_WINDOW_TOOLTIP = "Move the LFG Forever window back to where it first opened, at its original size.",
	MISCELLANEOUS = Blizzard("MISCELLANEOUS", "Miscellaneous"),
	RESET = Blizzard("RESET", "Reset"),
	CLOSE = Blizzard("CLOSE", "Close"),

	-- core/listpanel.lua
	ASK_TO_JOIN = "Ask to Join",
	-- The same button's tooltip once the group was asked this session.
	ASK_TO_JOIN_AGAIN = "Ask to join again",
	GROUP_INVITE = Blizzard("GROUP_INVITE", "Group Invite"),
	-- The other rows of the players list's right-click menu, LFG Forever's copy
	-- of Blizzard's, in Blizzard's own words. Suggest Invite takes Group
	-- Invite's place for a group member who cannot invite.
	SEND_MESSAGE = Blizzard("SEND_MESSAGE", "Send Message"),
	SUGGEST_INVITE = Blizzard("SUGGEST_INVITE", "Suggest Invite"),
	REPORT_ADVERTISEMENT = Blizzard("REPORT_GROUP_FINDER_ADVERTISEMENT", "Report Advertisement"),
	-- The chat line Suggest Invite prints instead when the party is full.
	PARTY_FULL = Blizzard("ERR_GROUP_FULL", "Your party is full."),
	-- The menu's last row, LFG Forever's own (.claude/rules/hide-listing.md):
	-- on a player's listing, then on a group's.
	HIDE_PLAYER = "Hide this player",
	HIDE_GROUP = "Hide this group",
	-- The tooltip of the x on your own listing's row, Blizzard's own word.
	DELIST = Blizzard("LFG_LIST_UNLIST", "Delist"),
	LEVEL_ABBR = Blizzard("LEVEL_ABBR", "Lvl"),
	ACTIVITY_COUNT_FORMAT = Blizzard("LFGBROWSE_ACTIVITY_COUNT", "%d |4activity:activities;"),
	SEARCHING = Blizzard("SEARCHING", "Searching..."),
	LIST_DIVIDER_PLAYERS = Blizzard("LFG_LIST_CATEGORY_SOLO_PLAYERS", "Players"),
	LIST_DIVIDER_GROUPS = Blizzard("LFG_LIST_CATEGORY_GROUPS", "Groups"),
	-- The tooltip of each box's header: what a click on it does.
	LIST_COLLAPSE_GROUPS = "Collapse the Groups list",
	LIST_COLLAPSE_PLAYERS = "Collapse the Players list",
	LIST_EXPAND_GROUPS = "Expand the Groups list",
	LIST_EXPAND_PLAYERS = "Expand the Players list",
	NO_RESULTS = Blizzard("LFG_LIST_NO_RESULTS_FOUND",
		"No groups found. If you can't find what you're looking for, consider starting a group."),
	SEARCH_FAILED = Blizzard("LFG_LIST_SEARCH_FAILED",
		"Search Failed. Please wait a moment and try again."),
	-- In place of the rows while the game hides every listing (a boss fight),
	-- until a search answers readably.
	LISTINGS_HIDDEN = "Listings are hidden during boss fights. Click Search after the fight.",

	-- core/whisperlog.lua
	WHISPERS_TAB_TITLE = "Whispers",
	WHISPERS_SECTION_TITLE = "Messages from players",
	LOCATION = "Location",
	-- The Location link once /who did not find the sender, its tooltip before
	-- any lookup, and after one: %s is how long ago, in the client's own words
	-- for a span ("5 Minutes", "< 1 Minute", "1 Hour").
	LOCATION_NOT_FOUND = "Not found",
	LOCATION_TOOLTIP = "Look up where this player is now, with /who.",
	LOCATION_LOOKED_UP_FORMAT = "Looked up %s ago. Click to look again.",
	NO_WHISPERS = "No whispers yet.",
	REMOVE = Blizzard("REMOVE", "Remove"),
	INVITE = Blizzard("INVITE", "Invite"),
	CONTINUED = Blizzard("CONTINUED", "..."),

	-- core/playerratings.lua: the Player ratings tab's one section, its notices,
	-- the "<time> ago" of a row's second line, and the words of Blizzard's own
	-- Recent Allies tooltip (Blizzard_RecentAlliesTemplates.lua:153-225), all
	-- Blizzard's. The two tab names in the not-ready sentence are Blizzard's too,
	-- so a client keeps its own words.
	RECENT_ALLIES_SECTION_TITLE = "Recent allies",
	NO_RECENT_ALLIES = "No recent allies yet.",
	RECENT_ALLIES_UNAVAILABLE = "Recent Allies are not available.",
	RECENT_ALLIES_NOT_READY_FORMAT = "Open %s > %s to load your allies.",
	FRIENDS = Blizzard("FRIENDS", "Friends"),
	RECENT_ALLIES = Blizzard("CONTACTS_RECENT_ALLIES_TAB_NAME", "Recent Allies"),
	RECENT_ACTIVITIES = Blizzard("RECENT_ALLY_RECENT_ACTIVITIES_LABEL", "Recent Activities"),
	RECENT_ALLY_TIME_FORMAT = Blizzard("RECENT_ALLY_INTERACTION_TIME_FORMAT", "%s ago"),
	RECENT_ALLY_LEVEL_RACE_FORMAT = Blizzard("RECENT_ALLY_TOOLTIP_LEVEL_RACE_FORMAT", "Level %d  %s  %s"),
	RECENT_ALLY_NOTE_FORMAT = Blizzard("RECENT_ALLY_NOTE_FORMAT",
		"|TInterface\\FriendsFrame\\UI-FriendsFrame-Note:0:0:0:0:1:1:0:1:0:1:255:209:0|t %s"),
	-- A player from LFG Forever's own list of the last party members
	-- (core/recentparty.lua) on top of the tab: the activity on their second
	-- line and in their tooltip, worded like the server's "Fought Together" (the
	-- author's choice), and the tooltip's level line, Blizzard's.
	PARTY_MEMBER_ACTIVITY = "Grouped Together",
	PARTY_MEMBER_LEVEL_FORMAT = Blizzard("UNIT_LEVEL_TEMPLATE", "Level %d"),
	-- The chat line printed after "LFG Forever: " when a player you rated 1
	-- star joins your party (core/recentparty.lua), the author's wording. The
	-- first %s is the player's name (in red), the second the gold star icon,
	-- which comes right after "1 star".
	PARTY_ONE_STAR_JOINED_FORMAT = "%s joined your party. You rated the player 1 star %s.",
	-- The rating stars' tooltip, the author's wording (option A of six): the
	-- sentence comes first and is drawn as the tooltip's title, then one line
	-- per rating, each a key of its own.
	PLAYER_RATING_MARKED = "Rated players are marked in red, silver or green in the LFG player listings and the Whispers tab.",
	PLAYER_RATING_ONE_STAR_LINE = "1 star - I don't want to group with this player",
	PLAYER_RATING_TWO_STARS_LINE = "2 stars - I'm fine grouping with this player",
	PLAYER_RATING_THREE_STARS_LINE = "3 stars - I want to group with this player",
	-- Clear player rating: the link at the right end of the Recent allies
	-- title line, the popup it opens (the label above the box, and the two
	-- reasons its Okay is off, after the link's words as the tooltip's title)
	-- and the chat line printed after "LFG Forever: " once a rating is
	-- cleared. Each %s is the player's name as the rating is saved under it.
	CLEAR_PLAYER_RATING = "Clear player rating",
	CLEAR_PLAYER_RATING_PROMPT = "Enter the player's character name:",
	CLEAR_PLAYER_RATING_EMPTY = "Type a player's name.",
	CLEAR_PLAYER_RATING_UNKNOWN_FORMAT = 'No rating saved for "%s".',
	PLAYER_RATING_CLEARED_FORMAT = 'rating for "%s" cleared.',
	-- Reset player ratings and notes (.claude/rules/reset-player-ratings.md):
	-- the popup the settings page's Reset button opens, the question on its
	-- first line, then how many ratings (the first %d) and notes (the second)
	-- it will delete; and the chat line printed after "LFG Forever: " once
	-- they are deleted.
	RESET_PLAYER_RATINGS_CONFIRM_FORMAT = "Delete all player ratings and notes?\nRatings: %d. Notes: %d. This can't be undone.",
	PLAYER_RATINGS_DELETED = "all player ratings and notes deleted.",
	-- Player notes (.claude/rules/player-notes.md): the tooltips' label,
	-- Blizzard's own words in every client language; and "Ask for a note when
	-- rating", the row after Enable player ratings on the settings page.
	NOTE_COLON = Blizzard("NOTE_COLON", "Note:"),
	-- Rate a player (.claude/rules/rate-a-player.md): the menus' entry; the
	-- popup's first line, above the three stars, its %s the player's name as
	-- the rating is saved under it; and the small label over the note box.
	RATE_PLAYER = "Rate a player",
	RATE_PLAYER_PROMPT_FORMAT = "Rate %s",
	PLAYER_NOTE_OPTIONAL = "Note (optional):",
	SETTINGS_ASK_FOR_PLAYER_NOTE_LABEL = "Ask for a note when rating",
	SETTINGS_ASK_FOR_PLAYER_NOTE_TOOLTIP = "After you rate a player with the stars, open a box "
		.. "to write a note about them.",

	-- core/rateleavers.lua: the chat line posted after players leave your party,
	-- the author's wording. %s is the link, whose words are the second key; a
	-- click opens the Player ratings tab. The third is printed after
	-- "LFG Forever: " when the link is clicked while Player ratings is off, and
	-- its %s is PLAYER_RATINGS.
	RATE_LEAVERS_FORMAT = "Players left your party. Do you want to rate them? %s",
	RATE_LEAVERS_LINK = "Rate them",
	RATE_LEAVERS_TURNED_OFF_FORMAT = "turn on %s in the settings to rate players.",

	-- core/filterpanel.lua
	ROLE_SECTION_TITLE = "Find players",
	GROUP_SECTION_TITLE = "Find groups",
	-- core/filterpanel_playerclass.lua: the class boxes' section, under Find
	-- players.
	CLASS_SECTION_TITLE = "Find players by class",
	-- core/filterpanel_shared.lua: the tooltip of the warning a collapsed
	-- section shows while its filters are not at their defaults.
	COLLAPSED_FILTERS_TITLE = "Filters still apply",
	COLLAPSED_FILTERS_TOOLTIP = "This section is collapsed, but its filters are still used in your search.",
	FILTERS_TAB_TITLE = "Filters",
	RESET_FILTERS = "Reset filters",
	-- The first two rows of every multi-select menu on the Filters tab (the
	-- Languages and group class menus) and the class section's two links
	-- (core/filterpanel_playerclass.lua), so the panel says it one way.
	UNSELECT_ALL = "Unselect all",
	SELECT_ALL = "Select all",
	CLEAR_CHAT = "Clear chat",
	LEVEL_RANGE_LABEL = "Player level range",
	-- core/filterpanel.lua: the Dungeon distance row, the third of Find
	-- players, and its four choices, Anywhere first, then closest first
	-- (.claude/rules/dungeon-distance-filter.md).
	DUNGEON_DISTANCE = "Dungeon distance",
	DUNGEON_DISTANCE_NEAR = "Near the dungeon",
	DUNGEON_DISTANCE_WITHIN_3 = "Within 3 zones",
	DUNGEON_DISTANCE_CONTINENT = "Same continent",
	DUNGEON_DISTANCE_ANYWHERE = "Anywhere",
	DUNGEON_DISTANCE_TOOLTIP = "How many zones players are from the dungeon's entrance. "
		.. "Players whose location is unknown stay shown.",
	MY_FILTERS = "My filters",
	SAVE_NEW_FILTER = "Save new filter",
	-- core/filterpanel_miscellaneous.lua: the Playstyle row. Its label is
	-- Blizzard's own over the retail filter's playstyles
	-- (Blizzard_GroupFinder/Mainline/LFGList.lua:2675); the dropdown says ALL
	-- when every playstyle is ticked or none is, the one name when one is, and
	-- the count otherwise. The names themselves stay the game's
	-- (GetGeneralPlaystyleString), as on the list rows.
	PLAYSTYLE_ROW_LABEL = Blizzard("GROUP_FINDER_FILTER_PLAYSTYLE", "Playstyle"),
	PLAYSTYLE_ALL = Blizzard("ALL", "All"),
	PLAYSTYLES_SELECTED_FORMAT = "%d selected",
	-- core/filterpanel_miscellaneous.lua: the Languages row, flush right on the
	-- Playstyle row. The label is Blizzard's own over its retail language menu
	-- (Blizzard_GroupFinder/Mainline/LFGList.lua:2686); its two bulk rows are
	-- Select all and Unselect all, above. The dropdown names
	-- the one language ticked (by default, the player's own), says ALL when
	-- every one is, and the count otherwise.
	LANGUAGES_ROW_LABEL = Blizzard("LANGUAGES_LABEL", "Languages"),
	LANGUAGES_ALL = Blizzard("ALL", "All"),
	LANGUAGES_SELECTED_FORMAT = "%d selected",
	-- On a locked row of the menu, under the language's name.
	LANGUAGE_LOCKED_BY_BLIZZARD_TOOLTIP = "Default languages are locked by Blizzard. They are always searched and can't be unselected.",
	-- A greyed-out row, alone after the bulk rows, when the game offers none.
	LANGUAGES_NONE_AVAILABLE = "No languages available.",
	-- core/filterpanel_miscellaneous.lua: the two Add to whispers boxes, the
	-- Miscellaneous section's second row, with no label. Text typed in a box
	-- is added to the end of its own whisper until /reload, logout or Reset
	-- filters (.claude/rules/whisper-addition.md). Each box shows its grey
	-- hint while empty; its tooltip is that hint as a title, the box's
	-- sentence, then the example line, whose %s is this character's message
	-- with the box's example text at its end ("Just need reels" for Ask to
	-- Join, "Lava skip" for Invite), built in code. The message and the
	-- example text stay as typed in every pack: whispers go out in English.
	ASK_TO_JOIN_ADDITION_PLACEHOLDER = "Add to Ask to Join whisper",
	INVITE_ADDITION_PLACEHOLDER = "Add to Invite whisper",
	ASK_TO_JOIN_ADDITION_TOOLTIP = "Temporary text added to the end of your Ask to Join whisper.",
	INVITE_ADDITION_TOOLTIP = "Temporary text added to the end of your Invite whisper.",
	WHISPER_ADDITION_EXAMPLE_FORMAT = 'For example: "%s"',
	-- Read by code, L["LANGUAGE_NAME_" .. string.upper(code)]: one per locale
	-- the WowLocale structure holds (LFGListInfoDocumentation.lua:1045-1060).
	-- Blizzard's retail language names (LFG_LIST_LANGUAGE_*), except for the
	-- two pairs those name alike: Chinese takes the names
	-- LocaleUtil.GetLocaleDisplayName prefers (LOCALE_DISPLAY_NAME_*,
	-- Blizzard_SharedXMLBase/LocaleUtil.lua:12-24), Spanish the client's ESES
	-- and ESMX.
	LANGUAGE_NAME_DEDE = Blizzard("LFG_LIST_LANGUAGE_DEDE", "German"),
	LANGUAGE_NAME_ENUS = Blizzard("LFG_LIST_LANGUAGE_ENUS", "English"),
	LANGUAGE_NAME_ESES = Blizzard("ESES", "Spanish (EU)"),
	LANGUAGE_NAME_ESMX = Blizzard("ESMX", "Spanish (Latin American)"),
	LANGUAGE_NAME_FRFR = Blizzard("LFG_LIST_LANGUAGE_FRFR", "French"),
	LANGUAGE_NAME_ITIT = Blizzard("LFG_LIST_LANGUAGE_ITIT", "Italian"),
	LANGUAGE_NAME_KOKR = Blizzard("LFG_LIST_LANGUAGE_KOKR", "Korean"),
	LANGUAGE_NAME_PTBR = Blizzard("LFG_LIST_LANGUAGE_PTBR", "Portuguese"),
	LANGUAGE_NAME_RURU = Blizzard("LFG_LIST_LANGUAGE_RURU", "Russian"),
	LANGUAGE_NAME_ZHCN = Blizzard("LOCALE_DISPLAY_NAME_ZHCN", "Chinese (Simplified)"),
	LANGUAGE_NAME_ZHTW = Blizzard("LOCALE_DISPLAY_NAME_ZHTW", "Chinese (Traditional)"),
	ROLE_TANK = Blizzard("TANK", "Tank"),
	ROLE_HEALER = Blizzard("HEALER", "Healer"),
	ROLE_DAMAGE = Blizzard("DAMAGER", "Damage"),
	-- Read by token, L["CLASS_" .. classFilename]: the camelot nine
	-- (CLASS_SORT_ORDER, Camelot/Constants.lua:1-11).
	CLASS_WARRIOR = ClassName("WARRIOR", "Warrior"),
	CLASS_PALADIN = ClassName("PALADIN", "Paladin"),
	CLASS_HUNTER = ClassName("HUNTER", "Hunter"),
	CLASS_ROGUE = ClassName("ROGUE", "Rogue"),
	CLASS_PRIEST = ClassName("PRIEST", "Priest"),
	CLASS_SHAMAN = ClassName("SHAMAN", "Shaman"),
	CLASS_MAGE = ClassName("MAGE", "Mage"),
	CLASS_WARLOCK = ClassName("WARLOCK", "Warlock"),
	CLASS_DRUID = ClassName("DRUID", "Druid"),
	GROUP_TANK_AVAILABLE = "Tank role available",
	GROUP_HEALER_AVAILABLE = "Healer role available",
	GROUP_DAMAGE_AVAILABLE = "Damage role available",
	GROUP_HAS_TANK = "Has tank",
	GROUP_HAS_HEALER = "Has healer",
	-- core/filterpanel_groupclasses.lua: "No groups with...", the Groups
	-- section's second class filter, in the third row under "Has class":
	-- a dropdown with no label of its own, so its text says what it does. NONE
	-- while it hides nothing (no class selected, or every class), then the one
	-- class in the plural, then the count from two on. Three dots, never the
	-- one-character ellipsis: Blizzard's English strings use "..." and never
	-- that glyph, which the game font may lack.
	GROUP_CLASSES_NONE = "No groups with...",
	GROUP_CLASSES_ONE_FORMAT = "No %s",
	GROUP_CLASSES_COUNT_FORMAT = "No %d classes",
	-- Its tooltip, one short plain sentence (players found a longer one hard
	-- to read): the rule while it hides nothing, and the same sentence with the
	-- classes it hides by, each in its class colour, joined "A, B or C" with
	-- the two separators below (a translator picks the words for this sentence:
	-- "ni", "i", "a", ...).
	GROUP_CLASSES_TOOLTIP = "Show groups without chosen classes.",
	GROUP_CLASSES_EXCLUDED_TOOLTIP_FORMAT = "Show groups without %s.",
	GROUP_CLASSES_LIST_SEPARATOR = ", ",
	GROUP_CLASSES_LIST_LAST_SEPARATOR = " or ",
	-- Read by token, L["CLASS_PLURAL_" .. classFilename]: each class in the
	-- plural, as it follows "No" in the two texts above ("No Paladins", "no
	-- Druids, Mages or Warlocks"). A language that changes a noun after "no"
	-- writes that form here. Ours, not the client's: it has no plural names.
	CLASS_PLURAL_WARRIOR = "Warriors",
	CLASS_PLURAL_PALADIN = "Paladins",
	CLASS_PLURAL_HUNTER = "Hunters",
	CLASS_PLURAL_ROGUE = "Rogues",
	CLASS_PLURAL_PRIEST = "Priests",
	CLASS_PLURAL_SHAMAN = "Shamans",
	CLASS_PLURAL_MAGE = "Mages",
	CLASS_PLURAL_WARLOCK = "Warlocks",
	CLASS_PLURAL_DRUID = "Druids",
	-- The Groups section's first class filter, in the cell after Has healer:
	-- "Has class", which keeps only groups with a player of EVERY class
	-- selected in it. The same shape as "No groups with...": NONE while it
	-- narrows nothing (no class selected, or every class), then the one class in the
	-- singular after "Has" ("Has Warlock"), then the count from two on ("Has
	-- 2 classes"); its tooltip names the classes, each in its class colour,
	-- joined "A, B and C" with the two separators below ("and", because a
	-- group needs every one). NONE is singular with no dots, so it reads
	-- like the Has tank and Has healer boxes beside it, though more than one
	-- class can be selected.
	GROUP_WITH_CLASSES_NONE = "Has class",
	GROUP_WITH_CLASSES_HAS_FORMAT = "Has %s",
	GROUP_WITH_CLASSES_COUNT_FORMAT = "Has %d classes",
	GROUP_WITH_CLASSES_TOOLTIP = "Show groups with chosen classes.",
	GROUP_WITH_CLASSES_REQUIRED_TOOLTIP_FORMAT = "Show groups with %s.",
	GROUP_WITH_CLASSES_LIST_SEPARATOR = ", ",
	GROUP_WITH_CLASSES_LIST_LAST_SEPARATOR = " and ",
	-- Read by token, L["CLASS_HAS_" .. classFilename]: each class as it
	-- follows "Has" in the dropdown's text ("Has Warlock"). The singular; a
	-- language that changes a noun there (Czech's accusative, Ukrainian's
	-- instrumental) writes that form here. Ours, not the client's, so the
	-- English text stays English on any client.
	CLASS_HAS_WARRIOR = "Warrior",
	CLASS_HAS_PALADIN = "Paladin",
	CLASS_HAS_HUNTER = "Hunter",
	CLASS_HAS_ROGUE = "Rogue",
	CLASS_HAS_PRIEST = "Priest",
	CLASS_HAS_SHAMAN = "Shaman",
	CLASS_HAS_MAGE = "Mage",
	CLASS_HAS_WARLOCK = "Warlock",
	CLASS_HAS_DRUID = "Druid",
	-- Read by token, L["CLASS_WITH_" .. classFilename]: each class as it
	-- follows "with" in the tooltip ("Show groups with Druids, Mages and
	-- Warlocks."). The plural in English; a language that changes a noun
	-- after "with" writes that form here.
	CLASS_WITH_WARRIOR = "Warriors",
	CLASS_WITH_PALADIN = "Paladins",
	CLASS_WITH_HUNTER = "Hunters",
	CLASS_WITH_ROGUE = "Rogues",
	CLASS_WITH_PRIEST = "Priests",
	CLASS_WITH_SHAMAN = "Shamans",
	CLASS_WITH_MAGE = "Mages",
	CLASS_WITH_WARLOCK = "Warlocks",
	CLASS_WITH_DRUID = "Druids",
	CATEGORY_NONE = Blizzard("LFG_TYPE_NONE", "None"),
	LEVEL_SINGLE_FORMAT = Blizzard("LFD_LEVEL_FORMAT_SINGLE", "(%d)"),
	LEVEL_RANGE_FORMAT = Blizzard("LFD_LEVEL_FORMAT_RANGE", "(%d - %d)"),
	SEARCH = Blizzard("SEARCH", "Search"),
	-- The Search button's tooltip, Blizzard's refresh button's (Browse.xml:540).
	SEARCH_AGAIN = Blizzard("LFG_LIST_SEARCH_AGAIN", "Search Again"),
	MY_FILTER_PROMPT = "Name your new filter:",
	MY_FILTERS_FULL_FORMAT = "My filters holds up to %d filters. Delete one to save a new filter.",
	MY_FILTER_EMPTY = "Type a name for your new filter.",
	MY_FILTER_TOO_LONG_FORMAT = "Use at most %d letters.",
	-- Red, above the popup's box, while the name typed is already saved.
	MY_FILTER_OVERWRITE_WARNING_FORMAT = 'You already have a filter named "%s". It will be overwritten.',
	-- Chat lines, each printed after "LFG Forever: ".
	MY_FILTER_SAVED_FORMAT = 'filter "%s" saved.',
	MY_FILTER_OVERWRITTEN_FORMAT = 'filter "%s" overwritten.',
	MY_FILTER_APPLIED_FORMAT = 'filter "%s" applied. Click Search to use it.',
	MY_FILTER_DELETED_FORMAT = 'filter "%s" deleted.',
	OKAY = Blizzard("OKAY", "Okay"),
	CANCEL = Blizzard("CANCEL", "Cancel"),
	DELETE = Blizzard("DELETE", "Delete"),
	ROLE_CHECK = Blizzard("ROLE_POLL", "Role Check"),
	ROLE_CHECK_ONLY_LEADER = Blizzard("ERR_LFG_ROLE_CHECK_ONLY_LEADER",
		"Only your group leader can initiate a Role Check."),
	-- The settings gear's tooltip, at the end of the search row.
	SETTINGS = Blizzard("SETTINGS", "Settings"),
	ACTIVITY_HEADER_DEFAULT = Blizzard("LFGBROWSE_ACTIVITY_HEADER_DEFAULT", "Filter by activity"),
	ACTIVITY_HEADER_FORMAT = Blizzard("LFGBROWSE_ACTIVITY_HEADER", "%d |4activity:activities; selected"),
	-- The activity menu's one row while its search box finds nothing: the
	-- quest log's words for its own search.
	ACTIVITY_SEARCH_NO_RESULTS = Blizzard("QUEST_LOG_NO_RESULTS", "No results found"),
	-- The favorite star's tooltip on an activity row: the words of the
	-- Auction House's own favorite menu.
	SET_FAVORITE = Blizzard("AUCTION_HOUSE_DROPDOWN_SET_FAVORITE", "Set Favorite"),
	REMOVE_FAVORITE = Blizzard("AUCTION_HOUSE_DROPDOWN_REMOVE_FAVORITE", "Remove Favorite"),
	-- The gold line under the star's tooltip title, on both stars.
	FAVORITES_LISTED_AT_TOP = "Favorites are listed at the top of this list.",
	-- A ticked activity the activity menu no longer offers (a level-up, a
	-- listing that ended) is unticked, and ONE line, printed after
	-- "LFG Forever: ", names what was. The last %s is
	-- SETTINGS_SHOW_ALL_LEVELS_LABEL, the setting as its row names it.
	ACTIVITY_NO_LONGER_OFFERED_FORMAT = '%s is no longer offered at your level and was unselected.'
		.. ' If you still want to join %s, turn on "%s" in the settings.',
	ACTIVITIES_NO_LONGER_OFFERED_FORMAT = '%s are no longer offered at your level and were unselected.'
		.. ' If you still want to join them, turn on "%s" in the settings.',
	-- Two or more names: "A and B", "A, B and C", at most three and then a
	-- count, "A, B, C and 2 more".
	ACTIVITY_LIST_SEPARATOR = ", ",
	ACTIVITY_LIST_LAST_SEPARATOR = " and ",
	ACTIVITY_LIST_MORE_FORMAT = "%d more",
	CATEGORY = Blizzard("CATEGORY", "Category"),

	-- core/window.lua. COMBAT_WINDOW is printed after "LFG Forever: ".
	COMBAT_WINDOW = "the group finder can't be opened during combat.",
	TAB_CREATE_LISTING = Blizzard("LFG_LIST_TAB_1", "Create Listing"),
	TAB_GROUP_BROWSER = Blizzard("LFG_LIST_TAB_2", "Group Browser"),
	TAB_WHO_LIST = Blizzard("LFG_LIST_TAB_3", "Who List"),

	-- core/minimap.lua
	MINIMAP_LEFT_CLICK = "Left-click to open or close.",
	MINIMAP_RIGHT_CLICK = "Right-click for settings.",
	MINIMAP_DRAG = "Drag to move.",
}
LFGF.L = L

-------------------------------------------------------
---------- Language packs
-------------------------------------------------------

-- The pack table layout this file reads. A pack with another number is
-- skipped, so the layout can change later without an old pack breaking
-- anything: it just shows English.
LFGF.LANGUAGE_PACK_API = 1

-- The TOC field that marks an addon as an LFG Forever language pack. Read with
-- C_AddOns.GetAddOnMetadata, which answers for addons not loaded yet -- the way
-- AtlasLoot Classic reads its LoadOnDemand modules' X- fields on this client.
local PACK_FIELD = "X-LFGForever-LanguagePack"

local function ValidPack(pack)
	return type(pack) == "table" and pack.api == LFGF.LANGUAGE_PACK_API
		and type(pack.strings) == "table"
end

--- Load one pack and return its table, or nil.
---
--- LoadAddOn runs the pack's file NOW, before it returns
--- (AddOnsDocumentation.lua:347-361: loaded, reason). A pack that is disabled,
--- out of date, missing or broken does not load -- false plus a reason, or an
--- error the pcall catches. GetAddOnLocalTable (:149-163) returns the pack's
--- own table only when its TOC opted in with AllowAddOnTableAccess; otherwise
--- it errors, also caught. Every failure is nil, and the caller tries the next.
local function LoadPack(name)
	local ok, loaded = pcall(C_AddOns.LoadAddOn, name)
	if not (ok and loaded) then
		return nil
	end
	local readOk, pack = pcall(C_AddOns.GetAddOnLocalTable, name)
	if readOk and ValidPack(pack) then
		return pack
	end
	return nil
end

--- The FIRST pack in addon-list order that loads and is valid. The search
--- stops there, so a second enabled pack is never even loaded -- it cannot
--- interfere, and costs nothing.
local function FindPack()
	for i = 1, C_AddOns.GetNumAddOns() do
		local name = C_AddOns.GetAddOnInfo(i)
		if name and name ~= addonName then
			local field = C_AddOns.GetAddOnMetadata(name, PACK_FIELD)
			if field and field ~= "" then
				local pack = LoadPack(name)
				if pack then
					return pack
				end
			end
		end
	end
	return nil
end

--- The sorted conversion letters of a format string ("%s ... %d" -> "ds"),
--- or nil when it holds a % that is neither a conversion nor "%%".
local function Conversions(text)
	text = text:gsub("%%%%", "")
	local letters = {}
	for letter in text:gmatch("%%%d*%$?[-+ #0]*%d*%.?%d*(%a)") do
		letters[#letters + 1] = letter
	end
	local _, percents = text:gsub("%%", "")
	if percents ~= #letters then
		return nil
	end
	table.sort(letters)
	return table.concat(letters)
end

--- Whether a pack's value may replace the English one under this key. Built
--- so that nothing a pack holds can make string.format error in this addon.
local function Accepts(key, english, value)
	if type(english) ~= "string" or type(value) ~= "string" or value == "" then
		return false
	end
	if key:sub(-7) == "_FORMAT" then
		-- No positional %2$s: the client's format reads it, but the busted
		-- runtime (stock Lua 5.1) does not, so it could not be tested.
		if value:find("%%%d+%$") then
			return false
		end
		local want = Conversions(english)
		return want ~= nil and Conversions(value) == want
	end
	-- Not a format string: a % only where the English has one -- the
	-- %class%-style placeholders in two Settings tooltips.
	return english:find("%", 1, true) ~= nil or value:find("%", 1, true) == nil
end

local pack = FindPack()
if pack then
	for key, value in pairs(pack.strings) do
		if type(key) == "string" and Accepts(key, L[key], value) then
			L[key] = value
		end
	end
end
