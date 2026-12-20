-- LFGForever -- core/main.lua
--
-- The addon table every other file reads from: identity, the shared helpers,
-- and the row-button factory with its shared action cooldown. Plus the one
-- line it prints when the addon loads.
--
-- `...` at file scope is what the client passes every addon file:
--   (addonName, addonTable). The name is what ADDON_LOADED is matched on and
-- what the version is looked up by.
local addonName, LFGF = ...
-- Every word this file shows, from core/locale.lua (loaded first).
local L = LFGF.L

-------------------------------------------------------
---------- Addon identity
-------------------------------------------------------
-- These live here, in the first file the .toc loads after core/locale.lua,
-- because every other file wants them and none of them owns them. TWO NAMES, kept distinct:
-- "LFGForever" is the IDENTIFIER (the folder, this file's first
-- vararg, the stem of every global the addon publishes); LFGF.TITLE is what a
-- player reads.
LFGF.TITLE = "LFG Forever"

-------------------------------------------------------
---------- Chat output
-------------------------------------------------------
-- Every line LFG Forever writes in the player's chat window goes through
-- this section, so "Enable chat messages" can silence all of them in one
-- place. main_spec.lua fails on a print, AddMessage or DisplaySystemMessage
-- call in any other file. Whispers and raid lines sent to other players are
-- not chat output here. .claude/rules/enable-chat-messages.md

--- Is "Enable chat messages" on? True before ADDON_LOADED and for anything
--- but a saved boolean (LFGF.SavedSetting, core/db.lua). Read for every line,
--- so a change applies to the next one.
function LFGF.ShowChatMessages()
	return LFGF.SavedSetting("showChatMessages")
end

--- One chat line as given, unless the setting is off. print() is the FrameXML
--- global from Blizzard_PrintHandler.lua:93.
local function PrintLine(text)
	if not LFGF.ShowChatMessages() then
		return
	end
	print(text)
end

--- One chat line from the addon, prefixed with its name: "LFG Forever: text".
--- Nothing while "Enable chat messages" is off.
function LFGF.Print(text)
	PrintLine(LFGF.TITLE .. ": " .. text)
end

--- One line in Blizzard's own words, unprefixed and in the system colour, in
--- the main chat window, as Blizzard's TryInvite prints ERR_GROUP_FULL
--- (ChatFrameUtil.DisplaySystemMessageInPrimary, ChatFrameUtil.lua:297-300).
--- Nothing while "Enable chat messages" is off.
function LFGF.PrintSystemMessage(text)
	if not LFGF.ShowChatMessages() then
		return
	end
	ChatFrameUtil.DisplaySystemMessageInPrimary(text)
end

-- The addon's icon, shared by the window's portrait and by the tab it adds to
-- Blizzard's Group Finder, so the two read as one feature.
--
-- An ATLAS rather than an Interface\ICONS\ path, because an atlas is verifiable
-- offline: AtlasInfo.lua is dumped from a running client, so presence there is
-- proof, while the ICONS files are not in .libraries at all.
--   AtlasInfo.lua:7482  ["friends-icon-tab-quickJoin"] = {66, 66, ...}
-- "Quick Join" is the Friends UI's group-finding feature, so it is apt as well
-- as available.
LFGF.ICON_ATLAS = "friends-icon-tab-quickJoin"

-- THE ADDON'S ONE SEPARATOR: between the activity and the zone on a players-list
-- row, and between the links on a whisper's action line. One constant, so the
-- two cannot drift apart again (they did: a "-" in one, a "|" in the other).
--
-- WRITTEN DOUBLED ON PURPOSE. "|" opens an escape sequence in a FontString
-- (|c, |r, |T, |H...), and "||" is how a single pipe is shown -- Blizzard's own
-- RECENT_ALLY_ENTRY_CHARACTER_DATA_FORMAT is "%s ||%d||%s"
-- (GlobalStrings/enUS.lua:18377).
LFGF.SEPARATOR = "||"

-- EventRegistry event name, namespaced the way Blizzard namespaces its own
-- ("UIParentPanelManager.ShowUIPanel", UIParentPanelManager.lua:873). Declared
-- here so the panel that fires it and the panel that listens share one string
-- rather than two literals that can drift.
LFGF.EVENT_SEARCH_STARTED = "LFGForever.SearchStarted"

-- Raised by core/filterpanel.lua when a search it started has had no answer
-- for its timeout, and heard by core/listpanel.lua, which treats it as a
-- failed search. .claude/rules/list-result-updates.md, Search timeout.
LFGF.EVENT_SEARCH_TIMED_OUT = "LFGForever.SearchTimedOut"

-- Raised by core/whisperlog.lua when a whisper arrives FROM someone else, and
-- consumed by core/filterpanel.lua to flash the Whispers tab. Over
-- EventRegistry for the same reason the search is: neither file has to hold a
-- reference to the other.
LFGF.EVENT_WHISPER_RECEIVED = "LFGForever.WhisperReceived"

-- Raised by core/settings.lua when the player moves the whisper log size slider,
-- with the new size; core/whisperlog.lua listens and trims. EventRegistry again,
-- so the log never has to know the Settings API exists.
LFGF.EVENT_WHISPER_LOG_SIZE_CHANGED = "LFGForever.WhisperLogSizeChanged"

-- Raised by core/wholookup.lua, with the player's key, when a Location lookup
-- is asked, answered, or over; core/whisperlog.lua listens and redraws its
-- Location links. .claude/rules/whisper-location-lookup.md
LFGF.EVENT_LOCATION_LOOKUP_CHANGED = "LFGForever.LocationLookupChanged"

-- THE SAVED TABLES (LFGForeverDB account-wide, LFGForeverCharDB per
-- character), every key in them and every default live in core/db.lua. The
-- readers below are named wrappers over its LFGF.SavedSetting.

--- How many whispers the log keeps: the saved size, or the default.
---
--- DEFENSIVE ON PURPOSE. Saved variables are a file on disk that another addon
--- or a hand edit can change, and the log compares this against its length on
--- every whisper -- so anything but a finite number of at least 1 falls back
--- rather than erroring there (the entry's type and min, core/db.lua). NaN and
--- +inf are numbers that pass both, and the log could never trim to them.
--- Callable before ADDON_LOADED, when the table may not exist.
function LFGF.WhisperLogSize()
	local size = LFGF.SavedSetting("whisperLogSize")
	if not LFGF.IsFiniteNumber(size) then
		return LFGF.WHISPER_LOG_DEFAULT_SIZE
	end
	return size
end

-------------------------------------------------------
---------- The saved Filters tab
-------------------------------------------------------
-- LFGForeverCharDB.filters: the Filters tab as last searched, reset or applied
-- from My filters, per character (core/db.lua),
-- in the shape core/filterpanel.lua's FilterSnapshot hands the list --
--   { groupFilters = { field = bool }, playerRoles = { ... },
--     playerClasses = { CLASSFILE = bool }, playerLevels = { min = n, max = n },
--     playstyles = { Learning = bool, FunRelaxed = bool, ... },
--     languages = { enUS = bool, ... },
--     groupExcludedClasses = { CLASSFILE = bool },
--     groupRequiredClasses = { CLASSFILE = bool },
--     dungeonDistance = "near" | "within3" | "continent" | "anywhere" }
-- The category and activity dropdowns are NOT in it, by the author's decision.
--
-- WHO TOUCHES IT: the filter panel restores it once, when it is built (the
-- window is built on the first open of a session); Search and Reset filters
-- save it; Blizzard's Defaults button forgets it (core/settings.lua). Nothing
-- else: ticking a box waits for Search. See .claude/rules/saved-filters.md.

-- Raised by LFGF.ForgetSavedFilters; a filter panel that is already built puts
-- its boxes back to their defaults. Over EventRegistry, like the other events
-- here, so core/settings.lua never has to reach into the window.
LFGF.EVENT_FILTERS_FORGOTTEN = "LFGForever.FiltersForgotten"

-- Raised by the filter panel (core/filterpanel.lua) at the end of every
-- ApplyFilters -- the restore at build, Reset filters, one of My filters,
-- Blizzard's Defaults -- once the boxes say what they were given. Heard by
-- Compact mode's warning (core/window.lua), which asks the boxes afterwards.
LFGF.EVENT_FILTERS_APPLIED = "LFGForever.FiltersApplied"

-- The sections of on/off values: the three sections of boxes, and the
-- Playstyle, Languages and two group class dropdowns' ticks. Levels are
-- handled on their own.
local FILTER_BOX_SECTIONS = { "groupFilters", "playerRoles", "playerClasses", "playstyles", "languages",
	"groupExcludedClasses", "groupRequiredClasses" }

--- The four playstyles a listing can carry, read by the Playstyle dropdown
--- (core/filterpanel_miscellaneous.lua) and the list's filter
--- (core/listpanel.lua), so the two cannot disagree.
---
--- IN BLIZZARD'S ORDER, the order its camelot Listing tab offers them
--- (Blizzard_LFGVanilla_Listing.lua:945-948). `value` is the
--- Enum.LFGEntryGeneralPlaystyle member a listing's generalPlaystyle holds
--- (LFGConstantsDocumentation.lua; None = 0 is not a playstyle anyone picks).
---
--- `key` is what the filter record saves, the enum member's own name: a
--- string, which the saved-record cleaner keeps (CleanFilters), and one that
--- does not change with the client's language. Renaming one loses the
--- players' saved ticks.
LFGF.PLAYSTYLES = {
	{ key = "Learning", value = Enum.LFGEntryGeneralPlaystyle.Learning },
	{ key = "FunRelaxed", value = Enum.LFGEntryGeneralPlaystyle.FunRelaxed },
	{ key = "FunSerious", value = Enum.LFGEntryGeneralPlaystyle.FunSerious },
	{ key = "Expert", value = Enum.LFGEntryGeneralPlaystyle.Expert },
}

-- The level boxes are three-letter numeric edit boxes (LevelRangeEditBoxTemplate,
-- InputBoxTemplates.xml:378-409), and an empty box reads as 0 (GetNumber), the
-- filter's "no limit". So a usable saved level is a whole number the box could
-- have held; anything else is 0.
local FILTER_LEVEL_MAX = 999

local function SavedLevel(value)
	-- The whole-number test is also what stops NaN: NaN passes both range
	-- comparisons (every comparison with it is false), but NaN % 1 is NaN,
	-- which is ~= 0. The infinities fail the range.
	if type(value) ~= "number"
		or value < 1 or value > FILTER_LEVEL_MAX or value % 1 ~= 0 then
		return 0
	end
	return value
end

--- One filter record, cleaned: each box section keeps only string keys with
--- boolean values -- a box the record does not name, or names with anything
--- but a boolean, takes its own default when the panel applies this -- a
--- level the box could not hold reads as no limit, and a Dungeon distance
--- the dropdown does not offer reads as Anywhere (LFGF.DungeonDistanceKey,
--- core/dungeondistance.lua). A fresh table.
---
--- SHARED by the saved Filters tab and My filters (below), so the two records
--- cannot come to disagree about what a usable filter is.
local function CleanFilters(saved)
	local filters = {}
	for _, key in ipairs(FILTER_BOX_SECTIONS) do
		filters[key] = {}
		local section = saved[key]
		if type(section) == "table" then
			for field, value in pairs(section) do
				if type(field) == "string" and type(value) == "boolean" then
					filters[key][field] = value
				end
			end
		end
	end

	local levels = type(saved.playerLevels) == "table" and saved.playerLevels or {}
	filters.playerLevels = { min = SavedLevel(levels.min), max = SavedLevel(levels.max) }
	filters.dungeonDistance = LFGF.DungeonDistanceKey(saved.dungeonDistance)
	return filters
end

--- The saved Filters tab, cleaned, or nil when nothing usable is saved.
---
--- DEFENSIVE ON PURPOSE, the same way WhisperLogSize is: the record is a file on
--- disk. A fresh table every call, so the caller can keep it.
function LFGF.SavedFilters()
	local saved = LFGF.SavedValue("filters")
	if type(saved) ~= "table" then
		return nil
	end
	return CleanFilters(saved)
end

--- Save the Filters tab. A copy (CopyTable is deep, TableUtil.lua:218-228), so
--- the caller's snapshot can go on to be handed around. Creates the saved table
--- if the window is somehow used before ADDON_LOADED made it.
function LFGF.SaveFilters(snapshot)
	LFGF.SaveValue("filters", CopyTable(snapshot))
end

--- Forget the saved Filters tab (Blizzard's Defaults button) and announce it.
--- The key is cleared, not set to the defaults, so a future change to a
--- default reaches this player too.
function LFGF.ForgetSavedFilters()
	LFGF.SaveValue("filters", nil)
	EventRegistry:TriggerEvent(LFGF.EVENT_FILTERS_FORGOTTEN)
end

-------------------------------------------------------
---------- My filters
-------------------------------------------------------
-- LFGForeverDB.myFilters: the player's NAMED filters, account-wide, in the order
-- they were saved --
--   { { name = "Tanks", filters = <FilterSnapshot's shape> }, ... }
-- The "My filters" dropdown on the Filters tab lists them (core/filterpanel.lua).
-- Picking one fills the boxes and saves them as the current filters above; it
-- does not search. See .claude/rules/my-filters.md.
--
-- WHO TOUCHES IT: "Save new filter" adds one, the x on a menu row deletes one,
-- and Blizzard's Defaults button forgets them all (core/settings.lua), by the
-- author's decisions. Nothing else.

-- At most 20 filters, each named in at most 20 letters, by the author's
-- decision. The popup's edit box is limited to the same 20 (maxLetters), so
-- the letter check here only catches a hand-edited file or a pasted name.
LFGF.MY_FILTERS_MAX = 20
LFGF.MY_FILTER_NAME_MAX_LETTERS = 20

-- Raised by LFGF.ForgetMyFilters; a built filter panel hides its dropdown.
LFGF.EVENT_MY_FILTERS_FORGOTTEN = "LFGForever.MyFiltersForgotten"

-------------------------------------------------------
---------- Named saves: what My filters and My templates share
-------------------------------------------------------
-- My filters (above) and the Raid manager's My templates (below) are the same
-- kind of list: NAMED records in the account table, in save order, each name
-- trimmed and case-sensitive, at most `max` of them in at most `maxLetters`
-- letters, a name already saved overwritten and moved last. One function
-- builds that list's readers and writers for a saved key, so the two features
-- cannot come to disagree about a name. Each publishes them under its own
-- names (LFGF.MyFilters, LFGF.RaidTemplates, ...).
--
-- `def`:
--   key        -- the saved key (core/db.lua), e.g. "myFilters"
--   field      -- where an entry keeps its payload, e.g. "filters"
--   Clean      -- a fresh, usable copy of a payload read from disk
--   max        -- how many names
--   maxLetters -- how long a name may be, in letters (strlenutf8)
local function NamedSaves(def)
	local saves = {}

	--- A name as it is saved and compared: spaces trimmed from both ends
	--- (strtrim, GlobalAPI.lua), anything that is not a string read as "".
	--- Case is kept and counts, by the author's decision: "Tanks" and "tanks"
	--- are two.
	function saves.CleanName(name)
		if type(name) ~= "string" then
			return ""
		end
		return strtrim(name)
	end

	--- The list, cleaned: a fresh list of { name, <field> } in save order.
	---
	--- DEFENSIVE, the record being a file on disk: an entry that is not a
	--- table, has no usable name, or has no payload table is skipped, and each
	--- payload is cleaned. Names are unique by construction; should a hand edit
	--- repeat one, only the first counts, so what the menu lists, what "saved"
	--- means and what a click applies all agree.
	function saves.List()
		local saved = LFGF.SavedValue(def.key)
		local list = {}
		if type(saved) ~= "table" then
			return list
		end

		local seen = {}
		for _, entry in ipairs(saved) do
			if type(entry) == "table" and type(entry[def.field]) == "table" then
				local name = saves.CleanName(entry.name)
				if name ~= "" and not seen[name] then
					seen[name] = true
					table.insert(list, { name = name, [def.field] = def.Clean(entry[def.field]) })
				end
			end
		end
		return list
	end

	--- Whether something is saved under `name`, trimmed and matched exactly.
	--- Saving under such a name overwrites it.
	function saves.IsSaved(name)
		name = saves.CleanName(name)
		if name == "" then
			return false
		end
		for _, entry in ipairs(saves.List()) do
			if entry.name == name then
				return true
			end
		end
		return false
	end

	--- What is wrong with saving under `name`, or nil if nothing is:
	---   "empty" -- nothing left once trimmed
	---   "long"  -- more than maxLetters; strlenutf8 counts letters, not bytes
	---   "full"  -- max are saved and the name is new
	--- A name already saved is fine: saving overwrites it, which adds none, so
	--- it is never "full" (the author's decision). One answer, the first that
	--- applies, so the popup can say why its Okay is off and Save can refuse
	--- with the same word.
	function saves.NameProblem(name)
		name = saves.CleanName(name)
		if name == "" then
			return "empty"
		end
		if strlenutf8(name) > def.maxLetters then
			return "long"
		end
		if not saves.IsSaved(name) and #saves.List() >= def.max then
			return "full"
		end
		return nil
	end

	--- Save `payload` at the end of the list under the trimmed name. An entry
	--- already saved under that name is deleted first, so an overwrite moves
	--- the name to the end, as a new save would (the author's decision).
	--- Returns true and whether it overwrote one, or false and the problem (see
	--- NameProblem), saving nothing.
	---
	--- The payload is stored as given, a deep copy (CopyTable, TableUtil.lua:
	--- 218-228). Writing the CLEANED list back is what drops any entry a hand
	--- edit broke, the next time the player saves or deletes.
	function saves.Save(name, payload)
		local problem = saves.NameProblem(name)
		if problem then
			return false, problem
		end
		name = saves.CleanName(name)
		local list = saves.List()
		local overwritten = false
		for index, entry in ipairs(list) do
			if entry.name == name then
				table.remove(list, index)
				overwritten = true
				break
			end
		end
		table.insert(list, { name = name, [def.field] = CopyTable(payload) })
		LFGF.SaveValue(def.key, list)
		return true, overwritten
	end

	--- Delete the entry with exactly this name. Returns true if one was
	--- deleted. Every raw entry with the name goes, so a duplicate a hand edit
	--- made cannot step into the deleted one's place.
	function saves.Delete(name)
		local list = saves.List()
		for index, entry in ipairs(list) do
			if entry.name == name then
				table.remove(list, index)
				LFGF.SaveValue(def.key, list)
				return true
			end
		end
		return false
	end

	return saves
end

local myFilters = NamedSaves({
	key = "myFilters",
	field = "filters",
	Clean = CleanFilters,
	max = LFGF.MY_FILTERS_MAX,
	maxLetters = LFGF.MY_FILTER_NAME_MAX_LETTERS,
})

--- A filter's name as it is saved and compared (NamedSaves, CleanName).
LFGF.CleanMyFilterName = myFilters.CleanName

--- My filters, cleaned: a fresh list of { name, filters } in save order, each
--- filter cleaned by CleanFilters (the saved Filters tab's own cleaner).
LFGF.MyFilters = myFilters.List

--- Whether a filter is saved under `name`, trimmed and matched exactly.
LFGF.IsMyFilterSaved = myFilters.IsSaved

--- What is wrong with saving a filter under `name`: "empty", "long" (more than
--- 20 letters), "full" (20 saved and the name new), or nil.
LFGF.MyFilterNameProblem = myFilters.NameProblem

--- Save a filter under the trimmed name, overwriting one of that name. A min
--- level above the max is saved as typed, by the author's decision, and put
--- right by FixLevelRange when it is applied. Returns true and whether it
--- overwrote, or false and the problem.
LFGF.SaveMyFilter = myFilters.Save

--- Delete the filter with exactly this name. Returns true if one was deleted.
LFGF.DeleteMyFilter = myFilters.Delete

--- Forget every filter in My filters (Blizzard's Defaults button, both "All
--- Settings" and "These Settings" on this page, by the author's decision) and
--- announce it.
function LFGF.ForgetMyFilters()
	LFGF.SaveValue("myFilters", nil)
	EventRegistry:TriggerEvent(LFGF.EVENT_MY_FILTERS_FORGOTTEN)
end

-------------------------------------------------------
---------- My templates
-------------------------------------------------------
-- LFGForeverDB.raidTemplates: the Raid manager's NAMED setups, account-wide
-- (the author's decision 30), in the order they were saved --
--   { { name = "MC", parts = { [partKey] = <that part's saved value>, ... } }, ... }
-- The "My templates" dropdown on the Raid controls title line lists them
-- (core/raidmanager.lua). A template holds one value per entry of
-- LFGF.RAID_TEMPLATE_PARTS: every control of the Raid manager that keeps a
-- setting adds itself there: today the loot rules ("lootRules") and the
-- grid's cells ("cells").
-- See .claude/rules/raid-manager.md, "My templates".
--
-- WHO TOUCHES IT: "Save new template" adds one, the x on a menu row deletes
-- one, and Blizzard's Defaults button forgets them all (core/settings.lua), by
-- the author's decisions. Nothing else.

-- My filters' limits, by the author's decision: 20 templates, 20 letters.
LFGF.RAID_TEMPLATES_MAX = 20
LFGF.RAID_TEMPLATE_NAME_MAX_LETTERS = 20

-- Raised by LFGF.ForgetRaidTemplates; a built Raid manager hides its dropdown
-- and puts every part back to its default.
LFGF.EVENT_RAID_TEMPLATES_FORGOTTEN = "LFGForever.RaidTemplatesForgotten"

--- A template's parts, cleaned: a fresh table of the entries keyed by a
--- string, each value a copy. What a value MEANS is its part's business: each
--- part checks what it is handed when the template is applied, the value being
--- a file on disk.
local function CleanTemplateParts(saved)
	local parts = {}
	for key, value in pairs(saved) do
		if type(key) == "string" then
			parts[key] = type(value) == "table" and CopyTable(value) or value
		end
	end
	return parts
end

local raidTemplates = NamedSaves({
	key = "raidTemplates",
	field = "parts",
	Clean = CleanTemplateParts,
	max = LFGF.RAID_TEMPLATES_MAX,
	maxLetters = LFGF.RAID_TEMPLATE_NAME_MAX_LETTERS,
})

--- A template's name as it is saved and compared (NamedSaves, CleanName).
LFGF.CleanRaidTemplateName = raidTemplates.CleanName

--- My templates, cleaned: a fresh list of { name, parts } in save order.
LFGF.RaidTemplates = raidTemplates.List

--- Whether a template is saved under `name`, trimmed and matched exactly.
LFGF.IsRaidTemplateSaved = raidTemplates.IsSaved

--- What is wrong with saving a template under `name`: "empty", "long" (more
--- than 20 letters), "full" (20 saved and the name new), or nil.
LFGF.RaidTemplateNameProblem = raidTemplates.NameProblem

--- Save a template's parts under the trimmed name, overwriting one of that
--- name. Returns true and whether it overwrote, or false and the problem.
LFGF.SaveRaidTemplate = raidTemplates.Save

--- Delete the template with exactly this name. Returns true if one was deleted.
LFGF.DeleteRaidTemplate = raidTemplates.Delete

--- Forget every template (Blizzard's Defaults button, both "All Settings" and
--- "These Settings" on this page, by the author's decision) and announce it.
function LFGF.ForgetRaidTemplates()
	LFGF.SaveValue("raidTemplates", nil)
	EventRegistry:TriggerEvent(LFGF.EVENT_RAID_TEMPLATES_FORGOTTEN)
end

-------------------------------------------------------
---------- Collapsed filter sections
-------------------------------------------------------
-- WHICH FILTERS-TAB SECTIONS THE PLAYER COLLAPSED, per character, as a set of
-- section keys ({ classes = true }): LFGForeverCharDB.collapsedFilterSections.
-- The keys are the sections' collapseKey (core/filterpanel.lua,
-- core/filterpanel_miscellaneous.lua). A view choice, kept apart from the
-- filters themselves: a collapsed section's boxes still apply, and Reset
-- filters and My filters never touch this.
--
-- WHO TOUCHES IT: a section's header saves its own key on every click
-- (core/filterpanel_shared.lua); the filter panel restores it once, when it is
-- built; Blizzard's Defaults button forgets it (core/settings.lua).
-- .claude/rules/collapsible-filter-sections.md

-- Raised by LFGF.ForgetCollapsedFilterSections; a filter panel that is already
-- built expands every section.
LFGF.EVENT_FILTER_SECTIONS_FORGOTTEN = "LFGForever.FilterSectionsForgotten"

--- The collapsed sections, cleaned: only string keys set to true, so a hand
--- edit or another addon's junk reads as expanded. A fresh table every call.
function LFGF.CollapsedFilterSections()
	local collapsed = {}
	local saved = LFGF.SavedValue("collapsedFilterSections")
	if type(saved) == "table" then
		for key, value in pairs(saved) do
			if type(key) == "string" and value == true then
				collapsed[key] = true
			end
		end
	end
	return collapsed
end

--- Save one section's state. An expanded section's key is removed, and the
--- saved key is cleared when nothing is left collapsed, so a player who
--- collapses nothing keeps no record. Writes the cleaned set, which drops any
--- junk already saved.
function LFGF.SetFilterSectionCollapsed(key, collapsed)
	local sections = LFGF.CollapsedFilterSections()
	sections[key] = collapsed and true or nil
	LFGF.SaveValue("collapsedFilterSections", next(sections) ~= nil and sections or nil)
end

--- Forget them all (Blizzard's Defaults button) and announce it.
function LFGF.ForgetCollapsedFilterSections()
	LFGF.SaveValue("collapsedFilterSections", nil)
	EventRegistry:TriggerEvent(LFGF.EVENT_FILTER_SECTIONS_FORGOTTEN)
end

-- THE ON/OFF SETTINGS (their defaults and why: core/db.lua). Each reader is
-- DEFENSIVE: callable before ADDON_LOADED, and anything but a boolean on disk
-- reads as the default -- while a saved false stays false (LFGF.SavedSetting).

--- Is "Mark guild members" on? (core/relations.lua)
function LFGF.MarkGuildmates()
	return LFGF.SavedSetting("markGuildmates")
end

--- Is "Mark friends (Experimental)" on? (core/relations.lua)
function LFGF.MarkFriends()
	return LFGF.SavedSetting("markFriends")
end

--- Is "Show minimap button" on? (core/minimap.lua)
function LFGF.ShowMinimapButton()
	return LFGF.SavedSetting("showMinimapButton")
end

-- Raised by core/settings.lua when "Show minimap button" changes, with the new
-- value; core/minimap.lua shows or hides the button. EventRegistry, like the
-- whisper log size, so the button never has to know the Settings API exists.
LFGF.EVENT_MINIMAP_BUTTON_CHANGED = "LFGForever.MinimapButtonChanged"

--- Is "Player ratings" on? (core/filterpanel.lua shows the third tab by it)
function LFGF.ShowPlayerRatings()
	return LFGF.SavedSetting("showPlayerRatings")
end

-- Raised by core/settings.lua when "Player ratings" changes, with the new
-- value; the filter panel shows or hides the Player ratings tab, the players
-- list rebuilds in the new order, and the list of the last party members
-- (core/recentparty.lua) starts or stops recording.
LFGF.EVENT_PLAYER_RATINGS_CHANGED = "LFGForever.PlayerRatingsChanged"

--- Is "Enable Raid manager" on? (core/filterpanel.lua shows the fourth tab by
--- it.)
function LFGF.ShowRaidManager()
	return LFGF.SavedSetting("showRaidManager")
end

-- Raised by core/settings.lua when "Enable Raid manager" changes, with the new
-- value; the filter panel shows or hides the Raid manager tab.
LFGF.EVENT_RAID_MANAGER_CHANGED = "LFGForever.RaidManagerChanged"

--- Is "Enable advanced messaging" on? While it is, the Filters tab shows its
--- two Add to whispers boxes, and their text is added to the Ask to Join and
--- Invite whispers (.claude/rules/whisper-addition.md). Off for anything on
--- disk that is not a boolean, and before the saved table exists.
function LFGF.AdvancedMessaging()
	return LFGF.SavedSetting("advancedMessaging")
end

-- Raised by core/settings.lua when "Enable advanced messaging" changes, with
-- the new value; the Miscellaneous section shows or hides the two boxes (and
-- empties them when it goes off), and the window takes its new minimum height.
LFGF.EVENT_ADVANCED_MESSAGING_CHANGED = "LFGForever.AdvancedMessagingChanged"

-- Raised by core/raidroster.lua when who is in your group changes (a join, a
-- leave, a role, a connection, a name that arrived), with { joined, left,
-- roleChanged }, each a list of player keys, and whether the look was
-- SETTLED: it read the whole group, so whoever it misses has left (false
-- right after a load or a loading screen, while the group may still be on
-- its way; LFGF.RaidRosterTrusted). The first look after a load or after
-- "Enable Raid manager" is turned on names nobody. The Raid manager's plan
-- (core/raidmanager_placement.lua) places on it.
LFGF.EVENT_RAID_ROSTER_CHANGED = "LFGForever.RaidRosterChanged"

-- Raised by LFGF.ForgetSearchSelection (core/filterpanel_search.lua) when
-- Blizzard's Defaults forgets this character's saved category and
-- activities (core/settings.lua); a built search row goes back to the first
-- category with nothing ticked.
LFGF.EVENT_SEARCH_SELECTION_FORGOTTEN = "LFGForever.SearchSelectionForgotten"

-- Raised when the Raid manager's plan changes: a member placed, moved or
-- gone (core/raidmanager_placement.lua), or a cell changed
-- (core/raidmanager_cells.lua). Its argument is true when the placement put
-- everyone in their seats again for a new grid size, the placement's being
-- the one record of that size; false or nil otherwise. The grid redraws on
-- it, and Auto-respond judges "the raid is full" on it.
LFGF.EVENT_RAID_PLAN_CHANGED = "LFGForever.RaidPlanChanged"

-- Raised by core/raidautorespond.lua when Auto-respond turns ON or OFF, by
-- its button or by itself, with the new state; the button in the Raid
-- controls section (core/raidmanager.lua) redraws on it.
LFGF.EVENT_AUTO_RESPOND_CHANGED = "LFGForever.AutoRespondChanged"

-- Raised by core/raidapplygroups.lua when whether Apply groups can run may
-- have changed: the raid or the plan changed, combat or a restriction
-- started or ended, a run started or stopped. The Apply groups button in the
-- Raid controls section (core/raidmanager.lua) redraws on it.
LFGF.EVENT_RAID_APPLY_GROUPS_CHANGED = "LFGForever.RaidApplyGroupsChanged"

--- Is "Ask for a note when rating" on? (core/playerratings.lua: a star click
--- then opens the note popup.) Read on every click, so it needs no event.
function LFGF.AskForPlayerNote()
	return LFGF.SavedSetting("askForPlayerNote")
end

--- Is "Show all level activities" on? Our own setting, never Blizzard's CVar
--- (why: core/db.lua).
function LFGF.ShowAllLevelRanges()
	return LFGF.SavedSetting("showAllLevelRanges")
end

-- Raised by core/settings.lua when "Show all level activities" changes, with the
-- new value; core/filterpanel.lua rebuilds its dropdowns.
LFGF.EVENT_LEVEL_RANGES_CHANGED = "LFGForever.LevelRangesChanged"

--- Is "Show suggested level ranges" on? No change event: the activity menu
--- is rebuilt every time it opens (DropdownButton.lua:117-118), so it reads
--- this afresh.
function LFGF.ShowActivityLevelRanges()
	return LFGF.SavedSetting("showActivityLevelRanges")
end

--- Is "Show listing notes" on? No change event: the players list reads it
--- when it builds its tree (core/listpanel.lua), so a change shows on the
--- next search.
function LFGF.ShowListingNotes()
	return LFGF.SavedSetting("showListingNotes")
end

--- The orders "Sort players by" offers, in its dropdown's order
--- (core/settings.lua), for the Players box of the list (core/listpanel.lua).
--- Each is SAVED BY NAME, so reordering the menu never changes a player's
--- choice; renaming one loses it. .claude/rules/player-sort-order.md
LFGF.PLAYER_SORT_ORDERS = { "newest", "oldest", "levelHigh", "levelLow", "class", "role" }

--- The chosen order. Anything the list does not offer -- a hand edit, another
--- addon, a name from a later build -- reads as the default.
function LFGF.PlayerSortOrder()
	local order = LFGF.SavedSetting("playerSortOrder")
	for _, offered in ipairs(LFGF.PLAYER_SORT_ORDERS) do
		if order == offered then
			return order
		end
	end
	return LFGF.PLAYER_SORT_ORDER_DEFAULT
end

-- Raised by core/settings.lua when "Sort players by" changes, with the new
-- value; the list panel sorts its Players box again (core/listpanel.lua).
LFGF.EVENT_PLAYER_SORT_ORDER_CHANGED = "LFGForever.PlayerSortOrderChanged"

-- Settings.OpenToCategory(categoryID, scrollToElementName) is the call
-- Blizzard's guide for addon authors documents
-- (Blizzard_ImplementationReadme.lua:198-211); BugSack's build for this client
-- makes it from a click. It passes through the engine
-- (C_SettingsUtil.OpenSettingsPanel, HasRestrictions) and back into Blizzard's
-- own panel code as SETTINGS_PANEL_OPEN (Blizzard_SettingsPanel.lua:144-151).
--
-- REFUSED IN COMBAT, observed in the client: ADDON_ACTION_BLOCKED "tried to
-- call the protected function 'OpenSettingsPanel()'". So it checks first and
-- says why, the way the side tabs do before opening Blizzard's Group Finder.
-- A nil category (not registered yet) opens nothing.
local function OpenSettingsCategory(categoryID, scrollToElementName)
	if InCombatLockdown() then
		LFGF.Print(L.COMBAT_SETTINGS)
		return
	end
	if categoryID then
		Settings.OpenToCategory(categoryID, scrollToElementName)
	end
end

--- Open Options -> AddOns -> LFG Forever, the page core/settings.lua builds.
--- Every way in -- the settings gear, the minimap button's and the
--- compartment's right click -- comes through here. Does nothing until
--- core/settings.lua has registered the category on ADDON_LOADED.
function LFGF.OpenSettings()
	local category = LFGF.settingsCategory
	OpenSettingsCategory(category and category:GetID())
end

--- Open Blizzard's own Keybindings page at the LFG Forever section, where
--- Blizzard's code sets the key: the settings page's key binding button.
--- Blizzard links its Ping keybindings this way (PingSystem.lua:74-91), with
--- the page's ID from Keybindings.lua:282. The section is titled with the
--- binding's category, BINDING_HEADER_LFGFOREVER = LFGF.TITLE (core/slash.lua,
--- read as _G[category] at Keybindings.lua:220-226), and the panel scrolls to
--- the element of that name (Blizzard_SettingsList.lua:152-158).
---
--- Blizzard also expands the section before opening it, by writing its
--- initializer's data.expanded. That is a write onto Blizzard's own object,
--- so the section is left as it is: collapsed until the player clicks it.
function LFGF.OpenKeybindings()
	OpenSettingsCategory(Settings.KEYBINDINGS_CATEGORY_ID, LFGF.TITLE)
end

-------------------------------------------------------
---------- Copy boxes: text shown to copy with Ctrl+C
-------------------------------------------------------
-- TEXT IS SHOWN TO COPY, NEVER COPIED FOR THE PLAYER. Addon code may not write
-- the clipboard or open a browser: CopyToClipboard and LaunchURL are both
-- HasRestrictions (OsDocumentation.lua:12, URLDocumentation.lua:12), and
-- CopyToClipboard has already been refused from this addon in the client. So a
-- popup holds the text in a box, selected, for the player's own Ctrl+C -- what
-- every example addon that shows a link does. Two popups are built this way:
-- Report a bug (the Discord link) and Copy Character Name (a whisper's sender).
-- .claude/rules/report-bug-header.md, .claude/rules/copy-character-name.md

-- Wide enough to show the whole link; GameDialogMixin:SetupEditBox reads it
-- (GameDialog.lua:253). The default is 130 (GameDialog.xml:212).
local COPY_BOX_EDITBOX_WIDTH = 260

--- A copy box's dialog: `text` above the box, a Close button, and the box
--- holding the popup's data (the fourth argument to StaticPopup_Show, there
--- before OnShow runs, StaticPopup.lua:309), selected and read-only. Shared
--- with the Raid manager's Auto-response (core/raidmanager_config.lua).
---
--- maxLetters is ALWAYS SET, because the text box is shared. Blizzard reuses
--- four popup frames, one edit box each (GameDialog.xml:348-367,
--- StaticPopup.lua:389-393), and SetupEditBox applies a letter limit ONLY when
--- the dialog defines one (GameDialog.lua:248-251); nothing resets it. Without
--- it a popup inherits whatever limit the previous dialog left -- 24 after
--- Blizzard's generic input box (GameDialogDefs.lua:213), 31 after a guild note
--- -- and the text may not fit. A text longer than `maxLetters` raises the
--- limit to its own length when it shows, so a copy box never cuts what it
--- copies.
function LFGF.CopyBoxDialog(text, maxLetters)
	return {
		text = text,
		button1 = L.CLOSE,
		hasEditBox = 1,
		maxLetters = maxLetters,
		editBoxWidth = COPY_BOX_EDITBOX_WIDTH,

		-- Runs synchronously inside StaticPopup_Show, with the text as `data`
		-- (StaticPopup.lua:591-596). The text box is reached through the
		-- dialog's accessor (GameDialog.lua:242), not a field.
		OnShow = function(dialog, copied)
			local editBox = dialog:GetEditBox()
			-- Bytes, never fewer than the letters they hold, so it always fits.
			-- Before SetText, which a limit would cut.
			if #copied > maxLetters then
				editBox:SetMaxLetters(#copied)
			end
			editBox:SetText(copied)
			editBox:SetFocus()
			editBox:HighlightText()
		end,

		-- READ-ONLY, the way a copy box should be: anything typed over the text
		-- is put back at once. The hook is called with the dialog's data
		-- (SharedTemplates.lua:69-74), which is the text itself.
		EditBoxOnTextChanged = function(editBox, copied)
			if editBox:GetText() ~= copied then
				editBox:SetText(copied)
				editBox:HighlightText()
			end
		end,

		-- Escape in the box closes the popup -- Blizzard's own helper
		-- (StaticPopup.lua:152-154).
		EditBoxOnEscapePressed = StaticPopup_StandardEditBoxOnEscapePressed,

		timeout = 0,
		whileDead = 1,
		hideOnEscape = 1,
	}
end

-- REPORT A BUG: the Discord invite link. Two controls open it: the settings
-- page's Discord button (core/settings.lua) and the window header's Report a
-- bug (core/window.lua).
local DISCORD_URL = "https://discord.com/invite/z6BU5Rkdsy"
local REPORT_BUG_POPUP = "LFGFOREVER_REPORT_BUG"

-- Defined once, at file scope: StaticPopupDialogs is a shared registry, and the
-- key is namespaced because every addon's dialogs live in it. Exactly the
-- link's length keeps the copy box from growing; the link is plain ASCII, so
-- its byte length is its letter count.
StaticPopupDialogs[REPORT_BUG_POPUP] = LFGF.CopyBoxDialog(L.REPORT_BUG_POPUP_TEXT, #DISCORD_URL)

--- Open the Report a bug popup, the link passed as `data`. Opened again while
--- it shows, Blizzard reuses that dialog instead of opening a second one
--- (StaticPopup_Show -> StaticPopup_FindVisible). Works in combat:
--- StaticPopup_Show has no combat check, and its only issecure test is for
--- editBoxSecureText (StaticPopup.lua:323), which this popup does not set.
function LFGF.ShowReportBug()
	StaticPopup_Show(REPORT_BUG_POPUP, nil, nil, DISCORD_URL)
end

-- Blizzard's own limit for typing a player's name, its Ignore popup's:
-- `maxLetters = 12 + 1 + 64, --name space realm (77 max)`
-- (Blizzard_StaticPopup_Game/GameDialogDefs.lua, ADD_IGNORE). Shared by every
-- popup of ours that holds a player's name.
LFGF.PLAYER_NAME_MAX_LETTERS = 12 + 1 + 64

-- COPY CHARACTER NAME: a player's name. The Whispers tab's right-click menu
-- opens it in place of Blizzard's own Copy Character Name, whose CopyToClipboard
-- is refused from a menu this addon opened (core/playerrow.lua).
local CHARACTER_NAME_POPUP = "LFGFOREVER_COPY_CHARACTER_NAME"

StaticPopupDialogs[CHARACTER_NAME_POPUP] = LFGF.CopyBoxDialog(L.COPY_CHARACTER_NAME_POPUP_TEXT,
	LFGF.PLAYER_NAME_MAX_LETTERS)

--- Open the Copy Character Name popup for a player. The name is shown as LFG
--- Forever keys a player (LFGF.PlayerKey): "Firstname Surname", the form
--- Blizzard's own entry copies (NameUtil.GetFullNameWithoutRealm,
--- Camelot/NameUtil.lua), with the link form "Firstname-Surname" and stray
--- spaces folded. Opened again while it shows, Blizzard reuses the dialog, so
--- the newer name replaces the older. Works in combat, as Report a bug does.
---
--- Answers whether it opened: not for no name, a blank one, or one that cannot
--- be read (LFGF.PlayerKey answers nil for each).
function LFGF.ShowCopyCharacterName(name)
	local key = LFGF.PlayerKey(name)
	if key == nil then
		return false
	end
	StaticPopup_Show(CHARACTER_NAME_POPUP, nil, nil, key)
	return true
end

-------------------------------------------------------
---------- View character armory
-------------------------------------------------------
-- The three lists' right-click menus (core/whisperlog.lua,
-- core/playerratings.lua, core/listpanel.lua) offer the player's page on
-- Blizzard's armory site, in a popup to copy: addon code cannot open a browser
-- (LaunchURL is HasRestrictions). Always the site's English pages, by the
-- author's decision. .claude/rules/armory-link.md
local ARMORY_URL_FORMAT = "https://worldofwarcraft.blizzard.com/en-us/forever/%s/armory/character/%s"
local ARMORY_REGION_AUTO = "auto"

--- The choices "Armory region" offers (core/settings.lua), in its dropdown's
--- order: Auto, then the four armories. SAVED BY NAME, so reordering the menu
--- never changes a player's choice; renaming one loses it.
LFGF.ARMORY_REGIONS = { ARMORY_REGION_AUTO, "us", "eu", "kr", "tw" }

-- GetCurrentRegion's numbers. No Blizzard file maps them; AceDB-3.0's
-- regionTable, { "US", "KR", "EU", "TW", "CN" }, is the one table in the
-- sources, and the author's client (Americas) answered 1. China has no
-- armory for Forever, so 5 falls back like any number not listed.
local ARMORY_REGION_BY_NUMBER = { [1] = "us", [2] = "kr", [3] = "eu", [4] = "tw" }

--- The armory to link to: the region picked in "Armory region", or, on Auto,
--- the game's own (GetCurrentRegion, asked every time). A saved value the
--- dropdown does not offer reads as Auto; a region number not listed, or one
--- that cannot be read, gives the Americas.
function LFGF.ArmoryRegion()
	local saved = LFGF.SavedSetting("armoryRegion")
	if saved ~= ARMORY_REGION_AUTO then
		for _, offered in ipairs(LFGF.ARMORY_REGIONS) do
			if saved == offered then
				return saved
			end
		end
	end
	return ARMORY_REGION_BY_NUMBER[LFGF.Readable(GetCurrentRegion(), nil)] or "us"
end

-- The armory's names are lower case. Lua's string.lower follows the C locale
-- and leaves UTF-8 alone, so this lowers A-Z and, by the author's decision,
-- the Latin-1 capitals À-Þ: UTF-8 \195\128-\195\158, each lowered by adding
-- 32 to its second byte, except × (\195\151), which is not a letter. Every
-- other letter is left as typed.
local function ArmoryLower(text)
	text = text:gsub("[A-Z]", function(letter)
		return string.char(letter:byte() + 32)
	end)
	text = text:gsub("\195([\128-\158])", function(second)
		if second == "\151" then
			return nil
		end
		return "\195" .. string.char(second:byte() + 32)
	end)
	return text
end

--- The player's armory link, "firstname-surname" in the armory's region, or
--- nil for no name, a blank one, or one that cannot be read (LFGF.PlayerKey
--- answers nil for each). The name is keyed first, so the link form
--- "Firstname-Surname" and stray spaces give the same link.
function LFGF.ArmoryURL(name)
	local key = LFGF.PlayerKey(name)
	if key == nil then
		return nil
	end
	local path = ArmoryLower(key):gsub(" ", "-")
	return ARMORY_URL_FORMAT:format(LFGF.ArmoryRegion(), path)
end

local ARMORY_POPUP = "LFGFOREVER_ARMORY_LINK"

-- The link for the longest name Blizzard lets you type: the format less its
-- two %s, a two-letter region, and the name. A name of letters beyond ASCII
-- takes more bytes than letters; the copy box then raises its own limit.
StaticPopupDialogs[ARMORY_POPUP] = LFGF.CopyBoxDialog(L.REPORT_BUG_POPUP_TEXT,
	#ARMORY_URL_FORMAT - 4 + 2 + LFGF.PLAYER_NAME_MAX_LETTERS)

--- Open the popup with a player's armory link, the region read now. Opened
--- again while it shows, Blizzard reuses the dialog, so the newer link
--- replaces the older. Works in combat, as Report a bug does.
---
--- Answers whether it opened: not for a name LFGF.ArmoryURL cannot link.
function LFGF.ShowArmoryLink(name)
	local url = LFGF.ArmoryURL(name)
	if url == nil then
		return false
	end
	StaticPopup_Show(ARMORY_POPUP, nil, nil, url)
	return true
end

--- Add "View character armory" for `name` to a right-click menu. Nothing for a
--- name LFGF.PlayerKey cannot key. Its answer is nil, so the menu closes.
function LFGF.AddArmoryEntry(rootDescription, name)
	if LFGF.PlayerKey(name) == nil then
		return
	end
	rootDescription:CreateButton(L.VIEW_ARMORY, function()
		LFGF.ShowArmoryLink(name)
	end)
end

-------------------------------------------------------
---------- A popup's Okay, and why it is off
-------------------------------------------------------
-- A popup with a box keeps its Okay off until what is typed will do, and says
-- why on hover: Save new filter (core/filterpanel.lua) and Clear player rating
-- (core/playerratings.lua). Blizzard's popup has no tooltip for its buttons, so
-- it goes on the button itself. But that button is Blizzard's: the popups are
-- four reused frames (GameDialog.xml:348-367), each owning its buttons
-- (:181-184), and per dialog Blizzard resets only their text, enabled state
-- and pulse (GameDialogMixin:SetupButtons, GameDialog.lua:319-341). Left in
-- place, our scripts would reach the next dialog in that frame, one of
-- Blizzard's own, say. So OnShow keeps what was there, and OnHide puts it
-- back. Kept here, in a table of ours, not on Blizzard's frame. OnClick is
-- never touched.
local okayRestore = setmetatable({}, { __mode = "k" })

--- From a popup's OnShow: while `dialog`'s Okay is off, hovering it shows
--- `title` over `Reason(text)`, the reason for what the box holds (nil when
--- there is none). Undo it with LFGF.RestorePopupOkay from the popup's OnHide.
function LFGF.HookPopupOkayTooltip(dialog, title, Reason)
	local okay = dialog:GetButton1()
	okayRestore[okay] = {
		motion = okay:GetMotionScriptsWhileDisabled(),
		onEnter = okay:GetScript("OnEnter"),
		onLeave = okay:GetScript("OnLeave"),
	}
	-- A disabled button fires no OnEnter unless told to; Blizzard sets the
	-- same flag on its own Role Check button for its reason tooltip
	-- (Blizzard_LFGVanilla_Listing.xml:413).
	okay:SetMotionScriptsWhileDisabled(true)
	okay:SetScript("OnEnter", function(self)
		local reason = Reason(dialog:GetEditBox():GetText())
		if self:IsEnabled() or reason == nil then
			return
		end
		LFGF.ShowTooltip(self, title, reason)
	end)
	okay:SetScript("OnLeave", function(self)
		if GameTooltip:GetOwner() == self then
			GameTooltip:Hide()
		end
	end)
end

--- From a popup's OnHide: put back what LFGF.HookPopupOkayTooltip found on the
--- Okay button. Nothing for a button it never borrowed.
function LFGF.RestorePopupOkay(dialog)
	local okay = dialog:GetButton1()
	local saved = okayRestore[okay]
	if not saved then
		return
	end
	okayRestore[okay] = nil
	if GameTooltip:GetOwner() == okay then
		GameTooltip:Hide()
	end
	okay:SetMotionScriptsWhileDisabled(saved.motion)
	okay:SetScript("OnEnter", saved.onEnter)
	okay:SetScript("OnLeave", saved.onLeave)
end

-- THE ASK TO JOIN WHISPER. Its text is a setting (core/settings.lua), saved
-- per character as askToJoinMessage; its default and the placeholder rules
-- are with the key in core/db.lua.

-- THE WORD %class% BECOMES, per class: fixed, lower-case English, NEVER
-- translated, by the author's decision -- the leader reads the same word
-- whatever language the player's client is in, and it matches %talents%'s words
-- (core/talents.lua). Keyed by UnitClass's English token (its second return,
-- classFilename). The nine classes are the ones Blizzard's camelot talent UI
-- knows (Blizzard_PlayerSpells/Camelot/ClassTalents/Blizzard_ClassTalentUtil.lua
-- :1-11). Until 0.9.0-dev.3 this was the client's translated, capitalised name
-- from LOCALIZED_CLASS_NAMES_MALE.
LFGF.ASK_TO_JOIN_CLASS_NAMES = {
	WARRIOR = "warrior",
	PALADIN = "paladin",
	HUNTER = "hunter",
	ROGUE = "rogue",
	PRIEST = "priest",
	SHAMAN = "shaman",
	MAGE = "mage",
	WARLOCK = "warlock",
	DRUID = "druid",
}

--- "A", "A or B", "A, B or C"; "" for no names at all (nil or an empty list).
--- Fixed English, never translated, like the words %class% and %talents%
--- become.
local function JoinNames(names)
	if names == nil or #names == 0 then
		return ""
	end
	if #names == 1 then
		return names[1]
	end
	return table.concat(names, ", ", 1, #names - 1) .. " or " .. names[#names]
end

--- What %role% becomes: the roles ticked in Blizzard's Group Finder, the
--- author's English words in the order tank, heal, dps, joined like %dungeon%
--- ("tank or dps"). "" with nothing ticked, or when the client answers
--- nothing. Every class, with no class check, by the author's decision
--- (0.20.0-dev.4; dev.2 and dev.3 left it empty for rogue, hunter, mage and
--- warlock).
---
--- C_LFGListRoles.GetRoles holds the three role checkboxes of Blizzard's
--- Listing tab, which writes them on every click and reads them back
--- (Blizzard_LFGVanilla_Listing.lua:561-574). It is engine API, so it needs no
--- Group Finder loaded, and it carries no secret predicate and no restriction
--- (LFGListRolesDocumentation.lua:11-19); MayReturnNothing. Read when asked,
--- always the checkboxes, solo or grouped, by the author's decision; what is
--- ticked is sent as ticked, even a role the class is not suited to.
local function RoleWords()
	local roles = C_LFGListRoles.GetRoles()
	if roles == nil then
		return ""
	end
	local words = {}
	if roles.tank then table.insert(words, "tank") end
	if roles.healer then table.insert(words, "heal") end
	if roles.dps then table.insert(words, "dps") end
	return JoinNames(words)
end

-------------------------------------------------------
---------- The role table: how many of each role a group needs
-------------------------------------------------------

--- How many of each role a group needs, by its size: the author's table, one
--- for the Filters tab's "role available" boxes (core/listpanel.lua,
--- RoleSlotsFor) and the Raid manager's grid (its default cells). The 5-player
--- row is Blizzard's own dungeon party, LFGBROWSE_DUNGEON_NUM_TANKS_EXPECTED
--- = 1, _HEALERS_EXPECTED = 1, _DPS_EXPECTED = 3 (Browse.lua:27-29),
--- file-locals restated here rather than read. Each row adds up to its size.
--- .claude/rules/group-role-filters.md
LFGF.ROLE_SLOTS_BY_SIZE = {
	[5]  = { TANK = 1, HEALER = 1, DAMAGER = 3 },
	[10] = { TANK = 2, HEALER = 2, DAMAGER = 6 },
	[20] = { TANK = 2, HEALER = 4, DAMAGER = 14 },
	[40] = { TANK = 3, HEALER = 8, DAMAGER = 29 },
}

--- A size the table does not name keeps the 5-player party.
LFGF.DEFAULT_ROLE_SLOTS = LFGF.ROLE_SLOTS_BY_SIZE[5]

--- The sizes the Raid manager's grid comes in, smallest first.
LFGF.RAID_SIZES = { 5, 10, 20, 40 }

-------------------------------------------------------
---------- Text added to the end of each whisper
-------------------------------------------------------
-- The Filters tab's two Add to whispers boxes (core/filterpanel_miscellaneous.lua):
-- text the player adds for now, such as "Already have cape", to the end of
-- one whisper each, the Ask to Join box's to the Ask to Join whisper and the
-- Invite box's to the + button's (.claude/rules/whisper-addition.md). Held in
-- this file-scope table only, by the author's decision: never saved, so
-- /reload and logout empty both, and Reset filters and Blizzard's Defaults
-- empty both through the boxes. My filters never hold them. Added to a
-- whisper only while Enable advanced messaging is on, read on every whisper;
-- turning it off also empties both boxes.
local whisperAdditions = { askToJoin = nil, invite = nil }

--- The whispers that take an added text: "askToJoin" and "invite".
local WHISPER_ADDITION_KINDS = { askToJoin = true, invite = true }

local function CheckWhisperKind(whisper)
	if not WHISPER_ADDITION_KINDS[whisper] then
		error("LFGForever: no Add to whispers box for the whisper " .. tostring(whisper), 3)
	end
end

--- The text held for `whisper` ("askToJoin" or "invite"), as typed, or nil.
--- Any other `whisper` is an error, so a misspelt one fails at once.
function LFGF.WhisperAddition(whisper)
	CheckWhisperKind(whisper)
	return whisperAdditions[whisper]
end

--- Hold `text` to add to the end of `whisper` ("askToJoin" or "invite");
--- nil, or anything but a string, holds nothing. Any other `whisper` is an
--- error.
function LFGF.SetWhisperAddition(whisper, text)
	CheckWhisperKind(whisper)
	whisperAdditions[whisper] = type(text) == "string" and text or nil
end

--- What goes between `message` and `text` when one is added to the other,
--- looking past the message's trailing spaces and the text's leading ones:
--- ". " between a message that ends in a letter or a digit and a text that
--- does not start with punctuation, else " ". Only A-Z, a-z and 0-9 count as
--- an end, because Lua 5.1 cannot tell a letter from punctuation past English
--- (the Chinese full stop is three bytes), and a missing full stop reads
--- better than a wrong one; any byte past 127 counts as a start, so "Écrivez"
--- takes one. Reads nothing but its two strings. Published for the boxes'
--- tooltip examples (core/filterpanel_miscellaneous.lua), so they are joined
--- exactly as a whisper is.
function LFGF.WhisperAdditionSeparator(message, text)
	if message:find("[A-Za-z0-9]%s*$") and text:find("^%s*[A-Za-z0-9\128-\255]") then
		return ". "
	end
	return " "
end

--- `message` with `text` added at its end: the message's trailing spaces
--- dropped, then LFGF.WhisperAdditionSeparator, then the text trimmed at both
--- ends. A blank text, or one that is not a string, adds nothing, and so does
--- a message of nothing but spaces: the text is never sent on its own (the
--- author's decision A4). Plain text: no pattern reads it.
local function JoinWhisperAddition(message, text)
	local addition = type(text) == "string" and text:match("^%s*(.-)%s*$") or ""
	if addition == "" then
		return message
	end
	local trimmed = message:match("^(.-)%s*$")
	if trimmed == "" then
		return message
	end
	return trimmed .. LFGF.WhisperAdditionSeparator(trimmed, addition) .. addition
end

--- `message` with the text held for `whisper` added at its end, or `message`
--- alone while Enable advanced messaging is off. Called after the
--- placeholders are filled in, so a % in the text is never read as one.
local function AddWhisperAddition(whisper, message)
	if LFGF.AdvancedMessaging() ~= true then
		return message
	end
	return JoinWhisperAddition(message, whisperAdditions[whisper])
end

-------------------------------------------------------
---------- The names %dungeon% and %dungeon_en% become
-------------------------------------------------------
-- Shared by both whispers: Ask to Join names the group's activities, Invite
-- the player's own listing or the activity dropdown. One set of rules, so the
-- two name an activity the same way and in the same order
-- (.claude/rules/ask-to-join-dungeon.md, invite-whisper.md,
-- dungeon-en-placeholder.md).

-- Where the activity dropdown's selection comes from: a function answering
-- the ticked activity IDs, or nil. core/window.lua hands it over when it
-- builds the two columns (BuildContentPanels), the filter panel's
-- SelectedActivityIDs, so neither panel learns of the other -- the list
-- panel's buttons only ever ask LFGF.AskToJoinMessage and
-- LFGF.InviteWhisperMessage. Before the window is built there is no source,
-- and nothing counts as ticked.
local activityFilterSource

--- Hand over the activity dropdown's selection for both whispers. `source` is
--- a function answering a list of activity IDs (or nil).
function LFGF.SetActivityFilterSource(source)
	activityFilterSource = source
end

--- The activity IDs ticked in the activity dropdown right now, or nil when
--- there is no source or it answers no list. The source hands out a copy
--- (the filter panel's SelectedActivityIDs), and nothing here changes it.
--- Read by both whispers and by the Dungeon distance filter
--- (core/dungeondistance.lua), when it is built.
function LFGF.TickedActivityIDs()
	local activityIDs = activityFilterSource and activityFilterSource()
	if type(activityIDs) ~= "table" then
		return nil
	end
	return activityIDs
end

-- Quests & Zones: a local of Blizzard's (Mainline/LFGVanilla_Constants.lua:12),
-- so copied. Its listings are the one kind with no activity to pick:
-- Blizzard's Create Listing ticks every zone it offers for the category
-- (Blizzard_LFGVanilla_Listing.lua:373-374, :453-457), so their activities do
-- not say what the group is doing.
LFGF.QUESTS_CATEGORY_ID = 116

--- Is the game in English? GetLocale names the client's language, one string
--- that is never nil or secret (LocaleDocumentation.lua). Blizzard's own
--- localization tables list "enGB" beside "enUS" (Blizzard_SharedXMLGame/
--- Shared/Localization.lua), so both count.
local function ClientIsEnglish()
	local locale = GetLocale()
	return locale == "enUS" or locale == "enGB"
end

--- The names of these activities, in Blizzard's order, or nil; and second,
--- the same names for %dungeon_en%, one for one.
---
--- THE ORDER IS BLIZZARD'S, the one its Listing tab draws a listing in
--- (Blizzard_LFGVanilla_Listing.lua:1219-1222): groups by their orderIndex,
--- then name; activities within a group the same way
--- (Blizzard_LFGVanilla_ParentFrame.lua:175-244). Those helpers live in the
--- LoadOnDemand Group Finder; a players-list row cannot exist without it, so
--- their absence is a belt, answered with nil.
---
--- THE NAME IS THE ONE THE LIST SHOWS: LFGUtil_GetActivityInfoName, the short
--- name when there is one (:270-273), as core/listpanel.lua's rows do. Left
--- out of both lists: an activity the client has no info for
--- (GetActivityInfoTable MayReturnNothing, LFGListInfoDocumentation.lua:184-198;
--- Blizzard's organiser skips it too, ParentFrame.lua:231), and every Quests &
--- Zones zone (LFGF.QUESTS_CATEGORY_ID), by the author's decision.
---
--- THE ENGLISH NAME, by the author's rules: on an English client, the client's
--- own name, so a dungeon Blizzard renames is sent as it is now; on any other,
--- the name LFGF.ENGLISH_ACTIVITY_NAMES (core/activitynames.lua) holds for that
--- activity, and the client's name for one it has none for. The ORDER stays the
--- client's: both lists name the same activities in the same order.
local function ActivityNames(activityIDs)
	if type(LFGUtil_OrganizeActivitiesByActivityGroup) ~= "function"
		or type(LFGUtil_SortActivityGroupIDs) ~= "function" then
		return nil
	end

	local organized = LFGUtil_OrganizeActivitiesByActivityGroup(activityIDs)
	local groupIDs = {}
	for groupID in pairs(organized) do
		table.insert(groupIDs, groupID)
	end
	LFGUtil_SortActivityGroupIDs(groupIDs)

	local english = not ClientIsEnglish() and LFGF.ENGLISH_ACTIVITY_NAMES or {}
	local names, englishNames = {}, {}
	for _, groupID in ipairs(groupIDs) do
		for _, activityID in ipairs(organized[groupID]) do
			local activityInfo = C_LFGList.GetActivityInfoTable(activityID)
			if activityInfo and activityInfo.categoryID ~= LFGF.QUESTS_CATEGORY_ID then
				local name = LFGUtil_GetActivityInfoName(activityInfo)
				if type(name) == "string" and name ~= "" then
					table.insert(names, name)
					table.insert(englishNames, english[activityID] or name)
				end
			end
		end
	end
	if #names == 0 then
		return nil
	end
	return names, englishNames
end

--- `message` with %dungeon% and %dungeon_en% filled in: the names joined
--- (JoinNames), "" when there are none. Replaced as plain text: the patterns
--- are the literal tokens, and the replacement goes through a function so
--- nothing in a name is read as a capture reference. %dungeon% first, then
--- %dungeon_en% in what is left; activity names hold no "%dungeon_en%" for
--- the second pass to find.
local function FillDungeons(message, names, englishNames)
	local dungeon = JoinNames(names)
	local dungeonEnglish = JoinNames(englishNames)
	message = message:gsub("%%dungeon%%", function() return dungeon end)
	return (message:gsub("%%dungeon_en%%", function() return dungeonEnglish end))
end

-- How many names Ask to Join's %dungeon% takes at most, by the author's
-- decision: the first ones in Blizzard's order.
local ASK_TO_JOIN_MAX_DUNGEONS = 3

--- The names Ask to Join's %dungeon% becomes for a group listed for these
--- activities, and their English names for %dungeon_en%; nil when there is
--- nothing to name. The author's rules:
---   * the group's activities that are also ticked in the activity dropdown,
---     read now; with nothing ticked, or none of the group's ticked, all of
---     the group's;
---   * named as ActivityNames names them: Blizzard's order, the name the list
---     shows, an activity with no info and every Quests & Zones zone left out;
---   * then the first ASK_TO_JOIN_MAX_DUNGEONS of those NAMES, so an activity
---     left out does not take a place.
--- `groupActivityIDs` is the readable list the players list drew the row with
--- (core/listpanel.lua reads it through LFGF.Readable), or nil. Neither it nor
--- the ticks are changed.
local function GroupActivityNames(groupActivityIDs)
	if groupActivityIDs == nil then
		return nil
	end

	local chosen = {}
	local ticked = LFGF.TickedActivityIDs()
	if ticked ~= nil then
		local isTicked = {}
		for _, activityID in ipairs(ticked) do
			isTicked[activityID] = true
		end
		for _, activityID in ipairs(groupActivityIDs) do
			if isTicked[activityID] then
				table.insert(chosen, activityID)
			end
		end
	end
	if #chosen == 0 then
		chosen = groupActivityIDs
	end

	local names, englishNames = ActivityNames(chosen)
	if names == nil then
		return nil
	end
	for index = #names, ASK_TO_JOIN_MAX_DUNGEONS + 1, -1 do
		names[index] = nil
		englishNames[index] = nil
	end
	return names, englishNames
end

--- The whisper Ask to Join sends, or nil when it should open a whisper box
--- for the player to type in instead.
---
--- Nil when the "Auto-whisper on Ask to Join" checkbox is off, and when the
--- character's message is empty or blank -- the player asked for both to
--- behave the same. The checkbox is account-wide and ON unless saved off.
---
--- THE MESSAGE IS READ FROM THIS CHARACTER'S TABLE ONLY, with no default of
--- its own, by the author's decision: core/settings.lua always leaves one in
--- LFGForeverCharDB on ADDON_LOADED (the default, for a character that has
--- none), long before anyone can click Ask to Join. Before that there is
--- nothing, so nil -- a whisper box -- rather than an error.
---
--- BOTH VALUES ARE READABLE BY CONSTRUCTION: UnitClass's classFilename carries
--- no ConditionalSecret (UnitDocumentation.lua:925, unlike className at
--- :924), and UnitLevel carries no secret predicate at all (:2474-2487). The
--- class WORD comes from LFGF.ASK_TO_JOIN_CLASS_NAMES by that filename: fixed
--- English, never translated. A class without a word sends nothing (nil), as a
--- missing name always did.
---
--- %talents% IS THE MAIN TALENT TREE'S WORD (LFGF.TalentRole, core/talents.lua),
--- from the points read when the window last OPENED (LFGF.talentPoints) --
--- nothing is read here. It becomes "" when there is nothing to go on, and
--- the rest of the message is still sent (the default then reads "a  warrior",
--- with two spaces, as the author accepted).
---
--- %role% IS THE ROLES TICKED IN BLIZZARD'S GROUP FINDER (RoleWords above),
--- read now, not when the window opened. "" in the same way, leaving the same
--- double space where the player typed it.
---
--- %dungeon% AND %dungeon_en% ARE THE GROUP'S ACTIVITIES (GroupActivityNames
--- above): `groupActivityIDs`, the readable list the players list drew the
--- group's row with, or nil. With nothing to name -- a Quests & Zones group,
--- an activity the game does not describe, no list -- both become "" and the
--- rest is sent, as for %talents% and %role%, by the author's decision. No
--- leadership is asked: anyone may ask to join a group.
---
--- REPLACED AS PLAIN TEXT: the patterns are the literal tokens, and the
--- replacement goes through a function so nothing in it is read as a capture
--- reference -- any other % the player typed is left exactly as it is. The
--- dungeons go in LAST, so a dungeon's name is never searched for another
--- placeholder.
---
--- THE ASK TO JOIN BOX'S TEXT ENDS IT (AddWhisperAddition above), after every
--- placeholder, and only when there is a message to send: with the checkbox
--- off or a blank message it is still nil, a whisper box.
function LFGF.AskToJoinMessage(groupActivityIDs)
	if not LFGF.SavedSetting("askToJoinAutoWhisper") then
		return nil
	end

	local template = LFGF.SavedValue("askToJoinMessage")
	if type(template) ~= "string" or not template:find("%S") then
		return nil
	end

	local _, classFilename = UnitClass("player")
	local className = classFilename and LFGF.ASK_TO_JOIN_CLASS_NAMES[classFilename]
	local level = UnitLevel("player")
	if className == nil or type(level) ~= "number" then
		return nil
	end

	local message = template:gsub("%%class%%", function() return className end)
	message = message:gsub("%%level%%", function() return tostring(level) end)
	local talents = LFGF.TalentRole(classFilename, LFGF.talentPoints)
	message = message:gsub("%%talents%%", function() return talents end)
	local roles = RoleWords()
	message = message:gsub("%%role%%", function() return roles end)
	local names, englishNames = GroupActivityNames(groupActivityIDs)
	return AddWhisperAddition("askToJoin", FillDungeons(message, names, englishNames))
end

-- THE INVITE WHISPER (.claude/rules/invite-whisper.md). The players list's
-- invite button invites a solo player and then whispers them this, with
-- %dungeon% filled in from the player's OWN listing -- or, with no listing,
-- from the activities ticked in the filter panel's activity dropdown (all of
-- them, as for a listing). %dungeon_en% is the same with English dungeon and
-- raid names (.claude/rules/dungeon-en-placeholder.md). Saved per character as
-- inviteMessage, the checkbox account-wide as inviteAutoWhisper; the default
-- is with the key in core/db.lua.

--- Does the player's listing count for %dungeon%? Only a listing the player
--- LEADS: their own, while in no group, or their group's, as its leader. Not
--- an assistant's, by the author's decision, although an assistant can invite.
--- The same gate decides whose activity dropdown counts when there is no
--- listing (since 0.15.0-dev.1, the author's decision): solo or leader only.
---
--- BOTH ANSWERS ARE GUARDED, and an unreadable one counts as NO. IsInGroup is
--- undocumented; UnitIsGroupLeader is SecretWhenUnitIdentityRestricted
--- (UnitDocumentation.lua:2039), which is not a combat predicate, and testing
--- a secret boolean from addon code errors. Role Check fails the other way
--- (core/filterpanel.lua, CanStartRoleCheck), because there the worst case is
--- the server's own refusal; here it is a whisper to a stranger.
---
--- PUBLISHED for the players list's Delist x (core/listpanel.lua), which
--- Blizzard shows by the same rule (Browse.lua:916). Failing closed costs that
--- x little: a leader the client will not answer about delists on Blizzard's
--- own tab.
local function LeadsOwnListing()
	local inGroup = IsInGroup()
	if not canaccessvalue(inGroup) then
		return false
	end
	if not inGroup then
		return true
	end
	local leader = UnitIsGroupLeader("player")
	return canaccessvalue(leader) and leader == true
end
LFGF.LeadsOwnListing = LeadsOwnListing

--- The names of the listing's activities, or nil; and their English names
--- (ActivityNames).
---
--- GetActiveEntryInfo is SecretInChatMessagingLockdown and MayReturnNothing
--- (LFGListInfoDocumentation.lua:139-148), but its activityIDs field is
--- NeverSecret (:938), and that is the only field read. A listing holds up to
--- GROUP_FINDER_MAX_ACTIVITY_CAPACITY (16) activities (LuaEnum.lua:9729), and
--- every one is named.
local function ListingActivityNames(entry)
	if type(entry.activityIDs) ~= "table" then
		return nil
	end
	return ActivityNames(entry.activityIDs)
end

--- The names of the activities ticked in the activity dropdown, or nil when
--- none is ticked or none of them has a name; and their English names
--- (ActivityNames).
---
--- EVERY TICKED ACTIVITY IS NAMED, the same as a listing's: no limit of its
--- own (0.15.0-dev.1 ignored more than 3; removed in 0.15.0-dev.2 by the
--- author's decision), and no length cap on the whisper either (see
--- InviteWhisperMessage). Every ticked ID came from the menu,
--- which lists only what LFGF.Activities offers; an activity with no info is
--- left out of the names, as for a listing.
---
--- Read at click time, from whatever is ticked now -- a Search is not needed.
--- Nothing read is secret: the IDs are the addon's own, and
--- GetActivityInfoTable's returns carry no secret flag.
local function DropdownActivityNames()
	local activityIDs = LFGF.TickedActivityIDs()
	-- Nothing ticked needs no check of its own: ActivityNames answers nil for
	-- an empty list.
	if activityIDs == nil then
		return nil
	end
	return ActivityNames(activityIDs)
end

--- The whisper the players list's invite button sends after inviting, or nil
--- for "invite only". Every rule is the author's (2026-10-01):
---
---   * nil when the checkbox is off, or this character's message is empty or
---     blank. No whisper box either: unlike Ask to Join, an invite says
---     something on its own;
---   * nil when the player does not lead (LeadsOwnListing): solo, or the
---     leader of their group. An assistant or member is only ever invited;
---   * with a listing (GetActiveEntryInfo answers an entry), its activities,
---     every one of them; nil when none has a name. The dropdown is not asked:
---     never a dungeon the player is not listed for;
---   * with no listing, since 0.15.0-dev.1 (the author's rules, 2026-10-05),
---     the activities ticked in the activity dropdown, every one of them
---     (DropdownActivityNames); nil when nothing is ticked;
---   * nil, whatever the message says, %dungeon% or not, when neither names
---     a dungeon. A Quests & Zones zone is never named (ActivityNames), so a
---     Quests & Zones listing, or ticked zones alone, only invites;
---   * %dungeon% becomes the names, all of them, joined, and %dungeon_en% the
---     same names in English (ActivityNames; the author's rules, 2026-11-16).
---     The only two placeholders, filled in by FillDungeons, as Ask to Join's
---     are;
---   * the Invite box's text ends it (AddWhisperAddition), only when there
---     is a message: with any nil above, nothing is whispered, the text
---     included (the author's decision, 2026-12-03);
---   * NO LENGTH CAP here, by the author's decision (2026-10-12), like Ask to
---     Join. The + button sends LFGF.InviteWhispers (below), which leaves out
---     a message the client would refuse: over 255 bytes it raises a Lua error
---     and sends nothing.
---
--- READ AT CLICK TIME: the listing and the ticked activities are whatever
--- they are when the button is clicked. Nothing here is secret: the activity
--- names come from GetActivityInfoTable, whose returns carry no secret flag.
---
--- FilledInviteMessage answers all of it but the Invite box's text, which
--- LFGF.InviteWhisperMessage adds; LFGF.InviteWhispers adds it only while the
--- Raid manager is OFF.
local function FilledInviteMessage()
	if not LFGF.SavedSetting("inviteAutoWhisper") then
		return nil
	end

	local template = LFGF.SavedValue("inviteMessage")
	if type(template) ~= "string" or not template:find("%S") then
		return nil
	end

	if not LeadsOwnListing() then
		return nil
	end
	local entry = C_LFGList.GetActiveEntryInfo()
	local names, englishNames
	if entry then
		names, englishNames = ListingActivityNames(entry)
	else
		names, englishNames = DropdownActivityNames()
	end
	if names == nil then
		return nil
	end
	return FillDungeons(template, names, englishNames)
end

--- The invite whisper by the rules above, the Invite box's text at its end,
--- or nil.
function LFGF.InviteWhisperMessage()
	local message = FilledInviteMessage()
	if message == nil then
		return nil
	end
	return AddWhisperAddition("invite", message)
end

-- The loot rules the + button's whisper ends with: a function handed over by
-- core/raidautorespond.lua, which loads after the players list. It answers
-- nil while Auto-respond (the Raid manager: ON / OFF button) is OFF, and a
-- string while ON, "" with no loot rule ticked (LFGF.RaidLootRulesText), so
-- its answer also says which. None until it loads: OFF.
local inviteLootRulesSource

--- Hand over what answers the loot rules for the + button's whisper (a
--- function answering text or nil), or nil for none.
function LFGF.SetInviteLootRulesSource(source)
	inviteLootRulesSource = source
end

--- The whispers the players list's + button sends after inviting, in order,
--- or an empty list for "invite only". The author's rules (2026-12-01,
--- .claude/rules/raid-manager.md, "The loot rules on an invite"):
---
---   * the message is FilledInviteMessage()'s, LFGF.InviteWhisperMessage()
---     without the Invite box's text; with none, nothing is whispered, loot
---     rules included: they never start a whisper of their own (IW2);
---   * the Invite box's text (Add to whispers) ends it only while the Raid
---     manager is OFF (the source answers nil). While ON it is left out,
---     even with no loot rule ticked: the loot rules alone end the whisper
---     (.claude/rules/whisper-addition.md, W9-W11);
---   * a message over 255 bytes is not whispered either, loot rules
---     included: the client would refuse it with a Lua error, after the
---     invite. While OFF that counts the Invite box's text: the player is
---     invited and nothing is whispered (A5);
---   * the loot rules (the source's answer, %loot_rules%'s short form while
---     Auto-respond is ON, IW5) go after the message, its own trailing spaces
---     dropped, one space between and no label (IW1);
---   * over 255 bytes together, the message goes alone and the loot rules
---     follow in a whisper of their own, split again at 255 (IW3).
---
--- Read when the + is clicked.
function LFGF.InviteWhispers()
	local max = LFGF.CHAT_MESSAGE_MAX_BYTES
	local message = FilledInviteMessage()
	if message == nil then
		return {}
	end
	local rules = inviteLootRulesSource and inviteLootRulesSource()
	if rules == nil then
		message = AddWhisperAddition("invite", message)
	end
	if #message > max then
		return {}
	end
	if rules == nil or not rules:find("%S") then
		return { message }
	end
	local joined = message:match("^(.-)%s*$") .. " " .. rules
	if #joined <= max then
		return { joined }
	end
	local whispers = { message }
	for _, piece in ipairs(LFGF.ChatMessages(rules)) do
		table.insert(whispers, piece)
	end
	return whispers
end

-- The slash command, in ONE place. core/slash.lua registers with it and the
-- greeting below names it, so a greeting that tells the player to type
-- something nobody can type is not a state this addon can reach. Published
-- here rather than in slash.lua because main.lua loads first (LFGForever.toc)
-- and this file is where the shared constants live.
LFGF.SLASH_COMMAND = "/lfg"


-------------------------------------------------------
---------- Reading secret-capable data
-------------------------------------------------------
-- SHARED BY BOTH PANELS THAT READ IT. core/listpanel.lua reads search results;
-- core/whisperlog.lua reads chat. Different APIs, same three hazards -- compare,
-- concatenate, use as a table key -- so the guards live here rather than in two
-- copies that can drift.

--- Read a field only when the caller may actually touch it.
--- Returns fallback when it may not, so every caller has a defined answer and
--- none of them has to repeat the guard.
---
--- canaccessvalue is the question Blizzard's own chat filter registry asks
--- (ChatFrameFilters.lua:115-118) and is stricter than issecretvalue: false for
--- a secret AND for a value the caller may not touch.
function LFGF.Readable(value, fallback)
	if value == nil then
		return fallback
	end
	if not canaccessvalue(value) then
		return fallback
	end
	return value
end

--- Whether a value is a number that can go into SetPoint or a trig function:
--- not NaN (the only value not equal to itself) and not an infinity, whose
--- cos and sin are NaN. For saved numbers -- a file on disk -- never secrets.
function LFGF.IsFiniteNumber(value)
	return type(value) == "number" and value == value
		and value ~= math.huge and value ~= -math.huge
end

--- Every value given, or nil when any of them cannot be used: secret, or
--- missing. For geometry reads (GetCenter, GetSize, GetScale, GetWidth), which
--- are SecretWhenAnchoringSecret, GetCenter also MayReturnNothing
--- (SimpleScriptRegionAPIDocumentation.lua:145, :276), so every value is
--- checked before any of them is compared or used in arithmetic.
---
--- ACCESS FIRST, THEN NIL: canaccessallvalues before any `== nil`, so a secret
--- is never compared (the open question in
--- .claude/rules/lfgforever-code-style.md). select("#") counts a trailing nil,
--- which ipairs over {...} would not.
function LFGF.ReadableNumbers(...)
	if not canaccessallvalues(...) then
		return nil
	end
	for index = 1, select("#", ...) do
		if select(index, ...) == nil then
			return nil
		end
	end
	return ...
end

-------------------------------------------------------
---------- Player ratings
-------------------------------------------------------
-- ONE KEY PER PLAYER, whatever list the name came from: the Player ratings tab
-- saves by it (core/playerratings.lua), and the player listings are to look it
-- up. The rules are the forever_notes skill's (assets/notes/NoteKey.lua,
-- FromName): a Forever character is "Firstname Surname", the parts joined by a
-- space, with no realms (LuaEnum.lua:9530-9534), and the same player also
-- arrives in the link form "Firstname-Surname" (ChatFrameEditBox.lua:84-85).
-- .claude/rules/player-ratings.md

--- The key for a player's name: its ends trimmed, every run of spaces made
--- one, and the link form "Firstname-Surname" folded into "Firstname Surname".
--- Nil for no name, an empty one, or one that cannot be read: a hidden name is
--- never a table key.
---
--- NO TYPE TEST AFTER THE READ. A name an API answers is a string, and the
--- harness's secret is a table, so string.gsub errors on it if the guard ever
--- goes (patterns-taint.md, A Type Check Can Hide A Missing Secret Guard).
function LFGF.PlayerKey(name)
	name = LFGF.Readable(name, nil)
	if name == nil then
		return nil
	end
	name = (string.gsub(name, "%s+", " "))
	name = (string.gsub(name, "^ ", ""))
	name = (string.gsub(name, " $", ""))
	if name == "" then
		return nil
	end
	if not string.find(name, " ", 1, true) then
		local first, surname = string.match(name, "^([^%-]+)%-([^%-]+)$")
		if first then
			return first .. " " .. surname
		end
	end
	return name
end

local function IsRating(rating)
	return rating == 1 or rating == 2 or rating == 3
end

--- A player's rating, 1, 2 or 3 stars, or nil when nobody rated them. `key` is
--- LFGF.PlayerKey's. Anything else on disk (a hand edit, another addon) reads
--- as not rated.
function LFGF.PlayerRating(key)
	if key == nil then
		return nil
	end
	local ratings = LFGF.SavedValue("playerRatings")
	if type(ratings) ~= "table" then
		return nil
	end
	local record = ratings[key]
	if type(record) ~= "table" or not IsRating(record.rating) then
		return nil
	end
	return record.rating
end

--- Save `rating`, 1, 2 or 3 stars, for the player `key` (LFGF.PlayerKey's),
--- with their GUID beside it when it can be read, and the server time.
--- Answers whether it saved: false, saving nothing, for no key or any other
--- rating. The stars only change a rating; Clear player rating clears one, by
--- name (LFGF.ClearPlayerRating).
---
--- THE GUID IS KEPT, NEVER THE KEY: the player listings carry no GUID
--- (LfgSearchResultPlayerInfo, LFGListInfoDocumentation.lua:1013-1027), so a
--- name is what every list can look up.
function LFGF.SetPlayerRating(key, rating, guid)
	if key == nil or not IsRating(rating) then
		return false
	end
	local ratings = LFGF.SavedValue("playerRatings")
	if type(ratings) ~= "table" then
		ratings = {}
	end
	ratings[key] = { rating = rating, guid = LFGF.Readable(guid, nil), time = GetServerTime() }
	LFGF.SaveValue("playerRatings", ratings)
	EventRegistry:TriggerEvent(LFGF.EVENT_PLAYER_RATING_CHANGED, key, rating)
	return true
end

--- Clear the saved rating of the player `key` (LFGF.PlayerKey's), exactly that
--- key: case is kept, so "water boi" is not "Water Boi". Answers whether a
--- rating was cleared: false, changing nothing, for no key, a player nobody
--- rated, or a record on disk that is not a rating (LFGF.PlayerRating's rule).
--- The record goes entirely; rating the player again starts afresh.
function LFGF.ClearPlayerRating(key)
	if LFGF.PlayerRating(key) == nil then
		return false
	end
	local ratings = LFGF.SavedValue("playerRatings")
	ratings[key] = nil
	LFGF.SaveValue("playerRatings", ratings)
	EventRegistry:TriggerEvent(LFGF.EVENT_PLAYER_RATING_CHANGED, key, nil)
	return true
end

--- How many players have a saved rating, counted by LFGF.PlayerRating's rule:
--- a record on disk that is not a rating is not counted. 0 with nothing saved.
function LFGF.PlayerRatingCount()
	local ratings = LFGF.SavedValue("playerRatings")
	if type(ratings) ~= "table" then
		return 0
	end
	local count = 0
	for key in pairs(ratings) do
		if LFGF.PlayerRating(key) ~= nil then
			count = count + 1
		end
	end
	return count
end

--- Delete every saved rating of the account, broken records included, and
--- raise LFGF.EVENT_PLAYER_RATING_CHANGED with no key and no rating, so every
--- mark and star goes at once. Creates no saved table when there is none.
--- The settings page's Reset player ratings and notes (reset-player-ratings.md).
function LFGF.DeleteAllPlayerRatings()
	LFGF.SaveValue("playerRatings", nil)
	EventRegistry:TriggerEvent(LFGF.EVENT_PLAYER_RATING_CHANGED)
end

--- Raised after a rating is saved (LFGF.SetPlayerRating) or cleared
--- (LFGF.ClearPlayerRating), with (key, rating), the rating nil for a clear;
--- and with no key at all after every rating is deleted
--- (LFGF.DeleteAllPlayerRatings).
--- The players list, the whisper log and the Player ratings tab listen, each
--- with itself as the owner: the players list rebuilds in the new order
--- (rate-a-player.md), the other two redraw their marks and stars in place.
LFGF.EVENT_PLAYER_RATING_CHANGED = "LFGForever.PlayerRatingChanged"

--- Raised by core/recentparty.lua each time its list of the last five party
--- members changes. The Player ratings tab listens, with itself as the owner,
--- and draws its list again while it is shown.
LFGF.EVENT_RECENT_PARTY_MEMBERS_CHANGED = "LFGForever.RecentPartyMembersChanged"

-------------------------------------------------------
---------- The rating marks in the lists (Phase 3)
-------------------------------------------------------
-- THE AUTHOR'S DECISIONS (2026-11-13): a rated player's row in the players
-- list (a solo player, a group by its leader) and in the whisper log gets a
-- 2 px strip in the rating's colour over the left edge of its band; the whisper
-- log's tooltip gets the rating's line too. .claude/rules/player-ratings.md
--
-- 2 PX IS BLIZZARD'S OWN WIDTH: its Event Scheduler draws a 2 px solid line down
-- the left edge of its rows (Mainline/EventScheduler.xml:96-106), the nearest
-- thing to a strip on a row in Blizzard's UI. Nothing of Blizzard's marks a
-- row's status with one.
local RATING_STRIP_WIDTH = 2
-- Where both lists' rows start their band: the players list's template
-- (Blizzard_LFGVanilla_Browse.xml:214-219, TOPLEFT 3, -2 / BOTTOMRIGHT -3, 0) and
-- the shared player row, which copies it (core/playerrow.lua).
local BAND_INSET_X, BAND_INSET_TOP = 3, -2
-- Blizzard's own silver, the |cffc0c0c0 its Group Finder writes its "Silver
-- Tank" rank in (LFG_LIST_PROVING_TANK_SILVER, GlobalStrings/enUS.lua).
local SILVER = 192 / 255
-- Blizzard's own dim green, the |cff40c040 its Wardrobe writes a set in progress
-- in (Blizzard_Collections/Shared/Blizzard_Wardrobe_Sets.lua) and its Group
-- Finder the dash of "Pending" (LFG_LIST_PENDING, GlobalStrings/enUS.lua):
-- DIM_GREEN_FONT_COLOR's value (vscode-wow-api GlobalColors.lua). As a number,
-- because no Lua file of this client reads that global. Its green is the
-- silver's brightness, so the three marks look alike in strength.
local DIM_GREEN_RED_BLUE, DIM_GREEN_GREEN = 64 / 255, 192 / 255

--- The colour a rating is marked in, as r, g, b: 1 star RED_FONT_COLOR, 2
--- Blizzard's silver, 3 Blizzard's dim green (player-ratings.md). Nothing for
--- anything else. RED_FONT_COLOR is generated at load from the client's colour
--- database, so it is read here, at call time.
function LFGF.PlayerRatingRGB(rating)
	if rating == 1 then
		return RED_FONT_COLOR:GetRGB()
	elseif rating == 2 then
		return SILVER, SILVER, SILVER
	elseif rating == 3 then
		return DIM_GREEN_RED_BLUE, DIM_GREEN_GREEN, DIM_GREEN_RED_BLUE
	end
end

--- The rating to MARK a player with: their saved rating while the Player
--- ratings setting is on, by LFGF.PlayerKey (so the link form and a hidden name
--- are handled there), and nothing otherwise. The setting off hides every mark
--- and keeps the ratings (decision 7).
function LFGF.PlayerRatingFor(name)
	if not LFGF.ShowPlayerRatings() then
		return nil
	end
	return LFGF.PlayerRating(LFGF.PlayerKey(name))
end

--- A row's rating strip: a white colour texture tinted per rating, in the
--- BORDER layer, so over the band (BACKGROUND) and under the text and the hover
--- bar. The band's own height, its first 2 px. Starts hidden.
function LFGF.CreateRatingStrip(row)
	local strip = row:CreateTexture(nil, "BORDER")
	strip:SetColorTexture(1, 1, 1)
	strip:SetWidth(RATING_STRIP_WIDTH)
	strip:SetPoint("TOPLEFT", row, "TOPLEFT", BAND_INSET_X, BAND_INSET_TOP)
	strip:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", BAND_INSET_X, 0)
	strip:Hide()
	return strip
end

--- Show the strip in `rating`'s colour (1, 2 or 3 stars), or hide it for nil.
--- Written both ways on every call: rows are pooled.
function LFGF.PaintRatingStrip(strip, rating)
	if rating == nil then
		strip:Hide()
		return
	end
	strip:SetVertexColor(LFGF.PlayerRatingRGB(rating))
	strip:Show()
end

--- Show the strip for `name`'s rating (LFGF.PlayerRatingFor), or hide it.
function LFGF.ShowRatingStrip(strip, name)
	LFGF.PaintRatingStrip(strip, LFGF.PlayerRatingFor(name))
end

--- The tooltip line for `name`'s rating, and its colour: the stars tooltip's own
--- line for that rating ("2 stars - I'm fine grouping with this player"), as
--- text, r, g, b. Nothing for someone not marked.
function LFGF.PlayerRatingLine(name)
	local rating = LFGF.PlayerRatingFor(name)
	if rating == nil then
		return nil
	end
	local lines = { L.PLAYER_RATING_ONE_STAR_LINE, L.PLAYER_RATING_TWO_STARS_LINE,
		L.PLAYER_RATING_THREE_STARS_LINE }
	return lines[rating], LFGF.PlayerRatingRGB(rating)
end

-- Blizzard's own table is a FILE-LOCAL in Browse.lua:12-25 -- not a global, so
-- it cannot be borrowed -- and it is built by iterating CLASS_SORT_ORDER:
--     LFGBROWSE_GROUPDATA_ATLASES[CLASS_SORT_ORDER[i]] =
--         "groupfinder-icon-class-" .. string.lower(CLASS_SORT_ORDER[i])
-- This rebuilds it the same way rather than concatenating on demand, and the
-- difference is not cosmetic: CLASS_SORT_ORDER on camelot is the VANILLA NINE
-- (Camelot/Constants.lua:1-11, reached via Blizzard_FrameXMLBase.toc:16), so
-- building the name by hand would happily ask for
-- "groupfinder-icon-class-demonhunter" -- an atlas that exists in the dump but
-- for a class this client does not have -- where the table simply answers nil.
local CLASS_ICON_ATLAS = {}
for _, classFilename in ipairs(CLASS_SORT_ORDER) do
	CLASS_ICON_ATLAS[classFilename] = "groupfinder-icon-class-" .. string.lower(classFilename)
end

--- Look the atlas up, guarding the LOOKUP ITSELF.
---
--- A classFilename can arrive secret -- LfgSearchResultPlayerInfo grants
--- NeverSecret to nothing at all -- and "use as a table key" is on the list of
--- operations that error on one, alongside arithmetic, comparison and
--- concatenation (wow_addon_coder/references/secrets.md:69-70).
---
--- NOTE the predicate name that looks apt and is not:
--- SecretWhenLuaTableHasSecretKeys governs the guarded table APIs -- table.count,
--- table.isempty, table.getcountinfo -- returning a SECRET when the table they
--- are handed holds secret keys (LuaValuePredicatesDocumentation.lua:10-12,
--- LuaTableExtensionsDocumentation.lua:30, :113, :148). It is not the rule
--- being guarded against here.
---
--- Plain Lua does not notice either way: a lookup by a secret key fires no
--- metamethod and quietly returns nil, which is why the test harness cannot
--- falsify this guard.
function LFGF.ClassIconAtlas(classFilename)
	if classFilename == nil or not canaccessvalue(classFilename) then
		return nil
	end
	return CLASS_ICON_ATLAS[classFilename]
end

--- The class colour, or nil when there is none to be had.
---
--- Same hazard as the atlas: RAID_CLASS_COLORS is indexed BY the class name.
--- Blizzard does it unguarded (Browse.lua:442), which is legal for their
--- untainted code and not for ours.
function LFGF.ClassColor(classFilename)
	local readable = LFGF.Readable(classFilename, nil)
	if readable == nil then
		return nil
	end
	return RAID_CLASS_COLORS[readable]
end

--- The classes one of the Groups section's two class dropdowns selects, from
--- what a search carries: a fresh list, in the class filter's order
--- (CLASS_SORT_ORDER), of every class the client has that is selected with
--- true, and SECOND the same classes as a set (class -> true), or nil while
--- the dropdown narrows nothing.
---
--- EMPTY WHEN NOTHING NARROWS, by the author's rule for both dropdowns: no
--- class selected, and every class selected, both mean no filter, as the
--- Playstyle filter reads its four (.claude/rules/group-class-filter.md).
--- Anything but a table selects nothing.
local function SelectedGroupClasses(selected)
	local list, set = {}, {}
	if type(selected) ~= "table" then
		return list, nil
	end
	for _, classFilename in ipairs(CLASS_SORT_ORDER) do
		if selected[classFilename] == true then
			table.insert(list, classFilename)
			set[classFilename] = true
		end
	end
	if #list == 0 or #list == #CLASS_SORT_ORDER then
		return {}, nil
	end
	return list, set
end

--- The classes "No groups with..." hides groups by (FilterSnapshot's
--- `groupExcludedClasses`, core/filterpanel.lua), by SelectedGroupClasses'
--- rule. The dropdown's text and tooltip (core/filterpanel_groupclasses.lua)
--- and the list (core/listpanel.lua) all ask this one function, so they
--- cannot disagree.
function LFGF.GroupClassesToHide(selected)
	return SelectedGroupClasses(selected)
end

--- The classes "Has class" needs a group to have a player of, every one
--- of them (FilterSnapshot's `groupRequiredClasses`), by the same rule: the
--- class dropdown in the cell after Has healer, above "No groups with...".
--- Its text, tooltip and the list ask this one function.
function LFGF.GroupClassesToRequire(selected)
	return SelectedGroupClasses(selected)
end

-------------------------------------------------------
---------- Lists and text
-------------------------------------------------------

--- A name, or any text a player typed, as a font string should be given it:
--- every | doubled, because a font string reads | as the start of an escape
--- sequence (patterns-ui.md, "| In A FontString Needs Doubling"). What is saved
--- stays as typed.
function LFGF.ShownName(name)
	return (string.gsub(name, "|", "||"))
end

-- The list's place in its parent: 4 in on every side, with a 22 gutter on the
-- right for the scroll bar, which sits 4 beside the list.
local SCROLL_LIST_INSET = 4
-- Published for the players list's room above it in Compact mode
-- (panel:ReserveTop, core/listpanel.lua), counted from this same inset.
LFGF.SCROLL_LIST_INSET = SCROLL_LIST_INSET
local SCROLL_LIST_GUTTER = 22
local SCROLL_BAR_GAP = 4
-- Published for the Raid manager tab's scroll bar (core/raidmanager.lua), so
-- every bar in the window sits the same distance from what it scrolls.
LFGF.SCROLL_BAR_GAP = SCROLL_BAR_GAP
-- The empty notice keeps this far in from each side of the list.
local NOTICE_INSET = 8

--- The scrolling list both panels draw (core/listpanel.lua, core/whisperlog.lua):
--- a WowScrollBoxList, a MinimalScrollBar beside it, and an empty notice in
--- the middle with no text and its default visibility. The caller sets the
--- notice's text and when it shows, and hands the box a view with
--- ScrollUtil.InitScrollBoxListWithScrollBar.
---
--- The notice spans the list and wraps, centred, so a sentence longer than
--- one line (a language pack's) breaks into lines instead of running past the
--- panel. Blizzard's Group Browser wraps its own at a fixed 240
--- (Blizzard_LFGVanilla_Browse.xml:457-462); this one wraps only when the text
--- needs it. LEFT and RIGHT also pin the vertical centre: it sits mid-list.
---
--- Returns box, bar, notice.
function LFGF.CreateScrollList(parent)
	local box = CreateFrame("Frame", nil, parent, "WowScrollBoxList")
	box:SetPoint("TOPLEFT", parent, "TOPLEFT", SCROLL_LIST_INSET, -SCROLL_LIST_INSET)
	box:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -SCROLL_LIST_GUTTER, SCROLL_LIST_INSET)

	local bar = CreateFrame("EventFrame", nil, parent, "MinimalScrollBar")
	bar:SetPoint("TOPLEFT", box, "TOPRIGHT", SCROLL_BAR_GAP, 0)
	bar:SetPoint("BOTTOMLEFT", box, "BOTTOMRIGHT", SCROLL_BAR_GAP, 0)

	local notice = parent:CreateFontString(nil, "ARTWORK", "GameFontDisable")
	notice:SetPoint("LEFT", box, "LEFT", NOTICE_INSET, 0)
	notice:SetPoint("RIGHT", box, "RIGHT", -NOTICE_INSET, 0)
	notice:SetJustifyH("CENTER")
	notice:SetWordWrap(true)
	return box, bar, notice
end

--- Set `text` on a one-line font string, as wide as its words up to
--- `maxWidth`.
---
--- SetWidth(0) auto-sizes, so GetWidth then reports the rendered width
--- (Blizzard's own clamp, Blizzard_LFGVanilla_Browse.lua:456-470). Setting the
--- width to 0 first also lets a reused string shrink back.
---
--- A SECRET TEXT GIVES A SECRET WIDTH (GetWidth is SecretWhenAnchoringSecret,
--- SimpleScriptRegionAPIDocumentation.lua:325), and comparing one errors from
--- addon code. The setter takes the secret. The width is then left at its
--- natural size, or pinned to `unreadableWidth` when the caller gives one.
--- Leaving it is right for a name, whose neighbours hang off its right edge:
--- pinning every short name to the maximum would push them across the row.
function LFGF.SetClampedText(fontString, text, maxWidth, unreadableWidth)
	fontString:SetWidth(0)
	fontString:SetText(text)
	local width = fontString:GetWidth()
	if canaccessvalue(width) then
		if width > maxWidth then
			fontString:SetWidth(maxWidth)
		end
	elseif unreadableWidth then
		fontString:SetWidth(unreadableWidth)
	end
end

--- The click every control of the addon makes when it acts: Blizzard's
--- checkbox sound, as their own check buttons play it.
function LFGF.PlayClick()
	PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
end

--- Whisper `text` to the player `name`, the way Blizzard's own /tell sends
--- one (SlashCommands.lua:886): "WHISPER" with the target fourth, languageID
--- nil, the documented default (ChatInfoDocumentation.lua:574).
---
--- The target is SecretArguments = "AllowedWhenUntainted"
--- (ChatInfoDocumentation.lua:568), so a name this code may not read would be
--- refused. A text over LFGF.CHAT_MESSAGE_MAX_BYTES would raise a Lua error
--- and send nothing. Either way nothing is sent. Returns whether it was sent.
function LFGF.Whisper(name, text)
	if not canaccessvalue(name) or #text > LFGF.CHAT_MESSAGE_MAX_BYTES then
		return false
	end
	C_ChatInfo.SendChatMessage(text, "WHISPER", nil, name)
	return true
end

--- The most one chat message may hold, in bytes. Over it the client raises
--- "SendChatMessage(): Chat message limits exceeded" and sends nothing (the
--- author's client probe, 2026-11-30); Blizzard's chat box holds as much
--- (visibleBytes="255", Blizzard_ChatFrameBase/Mainline/ChatFrameEditBox.xml:3).
LFGF.CHAT_MESSAGE_MAX_BYTES = 255

--- The first message's worth of `text`, which is longer than one, and the
--- rest. At the last space that leaves at least half a message, so the
--- words stay whole; with none (a long link, or a script without spaces),
--- before the letter that does not fit: a UTF-8 letter's later bytes are
--- 128 to 191, so the cut moves back off them and never splits a letter.
--- Bytes that are no letter at all (only a hand edit of a saved file can
--- put them there) are cut at the full message, so every call shortens the
--- text and LFGF.ChatMessages' loop ends.
local function BreakChatText(text, max)
	local space = text:sub(1, max + 1):match(".*() ")
	if space and space > max / 2 then
		return (text:sub(1, space - 1):match("^(.-)%s*$")), (text:sub(space + 1):match("^%s*(.*)$"))
	end
	local cut = max + 1
	while cut > 1 and text:byte(cut) >= 128 and text:byte(cut) < 192 do
		cut = cut - 1
	end
	if cut == 1 then
		cut = max + 1
	end
	return text:sub(1, cut - 1), text:sub(cut)
end

--- `text` as the chat messages it takes: itself when it fits in one, else
--- broken (BreakChatText) until every piece fits. Shared by Send loot rules
--- (core/raidmanager_text.lua) and the + button's whispers (below).
function LFGF.ChatMessages(text)
	local max = LFGF.CHAT_MESSAGE_MAX_BYTES
	local pieces = {}
	local head
	while #text > max do
		head, text = BreakChatText(text, max)
		table.insert(pieces, head)
	end
	table.insert(pieces, text)
	return pieces
end

-- The restrictions during which the Raid manager sends nothing to chat
-- (Auto-respond and Send loot rules, core/raidautorespond.lua and
-- core/raidlootrules.lua). Combat and Map alone are not among them: a whisper's
-- sender reads plain there (RestrictedActionsConstantsDocumentation.lua names
-- each type; SecretPredicatesDocumentation.lua, SecretInChatMessagingLockdown).
local CHAT_LOCKING_RESTRICTIONS = { "Encounter", "ChallengeMode", "PvPMatch", "Chat" }

--- Whether chat is locked down for the Raid manager's own messages: chat-
--- messaging lockdown (a dungeon or raid boss, a restricted map), or the
--- Encounter, ChallengeMode, PvPMatch or Chat restriction. Both questions
--- answer plain booleans.
function LFGF.ChatLockedDown()
	if C_ChatInfo.InChatMessagingLockdown() then
		return true
	end
	for _, name in ipairs(CHAT_LOCKING_RESTRICTIONS) do
		if C_RestrictedActions.IsAddOnRestrictionActive(Enum.AddOnRestrictionType[name]) then
			return true
		end
	end
	return false
end

-- The restrictions during which the Raid manager's own game actions wait:
-- setting a member's real role (core/raidmanager_placement.lua) and moving
-- players between groups (core/raidapplygroups.lua). A boss fight can leave
-- combat with the Encounter restriction still on, and whether those calls are
-- refused then is not in the sources (raid-manager-grid.md, *A role waits
-- out an encounter too*). Map and Chat do not hold them.
local RAID_ACTION_LOCKING_RESTRICTIONS = { "Encounter", "ChallengeMode", "PvPMatch" }

--- Whether the Raid manager's own game actions must wait: in combat, or under
--- the Encounter, ChallengeMode or PvPMatch restriction. Both questions answer
--- plain booleans.
function LFGF.RaidActionsLockedDown()
	if InCombatLockdown() then
		return true
	end
	for _, name in ipairs(RAID_ACTION_LOCKING_RESTRICTIONS) do
		if C_RestrictedActions.IsAddOnRestrictionActive(Enum.AddOnRestrictionType[name]) then
			return true
		end
	end
	return false
end

-------------------------------------------------------
---------- Row action buttons
-------------------------------------------------------
-- ONE LOCK, TWO LISTS. core/listpanel.lua puts an invite and an ask-to-join on
-- a search result as icon buttons; core/whisperlog.lua puts Invite under an
-- incoming whisper as a text link (CreateRowActionLink, below). Sharing
-- the SHAPE is tidiness. Sharing the COOLDOWN is correctness: two copies would
-- be two independent locks, and the property worth having is that one action
-- paces every control the player can see, wherever it sits and however it is
-- drawn.
--
-- THE SHAPE IS BLIZZARD'S OWN IN-ROW BUTTON. A search-entry row already
-- contains one of these when the listing is yours: the delist button is a
-- UIMenuButtonStretchTemplate at 24x22 carrying a 12x12 icon
-- (Browse.xml:114-134). Matching it is why these look like they belong.
--
-- The template earns its keep beyond the chrome: its mixin owns the press,
-- swapping the silver art AND nudging self.Icon by a pixel
-- (SharedUIPanelTemplates.lua:929-945). So no button here is given an
-- OnMouseDown or OnMouseUp of its own -- setting either would silently take
-- both away. Naming the child texture `Icon` is what plugs into it, and the
-- hover tooltip is opt-in through tooltipText (:956-968).
local ROW_BUTTON_WIDTH, ROW_BUTTON_HEIGHT = 24, 22
local ROW_BUTTON_ICON_SIZE = 13

-- Natively 13x13 in the running client's atlas dump (AtlasInfo.lua:3276), so it
-- is drawn 1:1 rather than scaled.
LFGF.INVITE_ICON_ATLAS = "common-button-list-plus"

-- Acting on a listing or a whisper locks every one of these for two seconds.
-- Each sends something to another human being, so what is worth pacing is the
-- PLAYER, not the button: a per-button cooldown would leave a list of thirty
-- rows thirty clicks deep, which is the thing being prevented.
--
-- It does NOT cover the right-click menus, by decision -- their rows are
-- Blizzard's actions (the players list's is a copy of Blizzard's, Suggest
-- Invite included), they are several clicks deep, and the one-click path is
-- the one that needed pacing.
--
-- PUBLISHED because it is the addon's one delay: every control that locks
-- itself after a click waits this long, by the author's decision -- the Role
-- Check button (core/filterpanel.lua) keeps its own lock but reads this number.
LFGF.ACTION_COOLDOWN_SECONDS = 2
local ACTION_COOLDOWN_SECONDS = LFGF.ACTION_COOLDOWN_SECONDS

-- DISABLING IS INVISIBLE ON THIS TEMPLATE, so the greying is ours to do.
-- UIMenuButtonStretchTemplate declares an OnEnable and NO OnDisable
-- (SharedUIPanelTemplates.xml:846-853), and carries a DisabledFont but no
-- disabled TEXTURE (:861) -- that font is for a text button, and these hold an
-- icon. So Disable() alone stops the click and leaves the silver art exactly as
-- it was: a button that looks live and is not.
--
-- Desaturating is what "greyed out" means, and the alpha goes with it because
-- these icons are near-monochrome to begin with -- desaturating a white plus
-- changes nothing anyone can see.
local DISABLED_ICON_ALPHA = 0.5

-- Every button ever built, so the lock reaches the ones on rows that are
-- currently pooled or scrolled out of view as well. A plain table rather than a
-- weak one: frames are never garbage collected, so there is nothing to collect.
local rowButtons = {}
local actionsLocked = false

--- Put one button in step with the lock.
---
--- Called on EVERY row update as well as when the lock changes, because rows
--- are pooled and re-rendered whenever data arrives -- and data arrives on the
--- server's schedule, so a refresh lands mid-cooldown as a matter of course. A
--- lock applied only at click time would be undone by the next refresh.
---
--- A LINK needs only the first line: its disabled font object IS its greying
--- (see CreateRowActionLink). Only the icon buttons carry an Icon to dim, and
--- Ask to Join also a Check (core/listpanel.lua), dimmed with it.
local function DimIcon(texture)
	texture:SetDesaturated(actionsLocked)
	texture:SetAlpha(actionsLocked and DISABLED_ICON_ALPHA or 1)
end

function LFGF.ApplyActionLockTo(button)
	button:SetEnabled(not actionsLocked)
	if button.Icon then
		DimIcon(button.Icon)
	end
	if button.Check then
		DimIcon(button.Check)
	end
end

local function ApplyLockToAll()
	for _, button in ipairs(rowButtons) do
		LFGF.ApplyActionLockTo(button)
	end
end

--- Start the cooldown. Only ever called from an action that actually happened.
local function LockActions()
	actionsLocked = true
	ApplyLockToAll()

	C_Timer.After(ACTION_COOLDOWN_SECONDS, function()
		actionsLocked = false
		ApplyLockToAll()
	end)
end

-- ONE HANDLER FOR EVERY BUTTON AND LINK, because what differs between them is
-- the action, not the click. `action` is nil whenever the control is hidden, so
-- a click that somehow arrives on a stale frame does nothing rather than
-- repeating the last row's action.
--
-- THE LOCK IS CHECKED HERE AS WELL AS ENFORCED BY Disable(), a belt-and-braces
-- the stakes justify: Disable() is IsProtectedFunction
-- (SimpleButtonAPIDocumentation.lua:54-66), and if it were ever refused the
-- failure mode without this line is pestering a stranger repeatedly. With it,
-- the failure mode is a click that does nothing. A spec re-enables a locked
-- control behind the addon's back to prove this branch is live.
--
-- AN ACTION THAT RETURNS false STARTS NO COOLDOWN. The cooldown paces what
-- reaches other players; an action that ends up sending nothing -- Ask to Join
-- opening a whisper box for the player to type in -- says so, and leaves every
-- button live. Any other return, including none, locks as before.
local function RunAction(self)
	if actionsLocked or not self.action then
		return
	end
	LFGF.PlayClick()
	if self.action() ~= false then
		LockActions()
	end
end

--- One row button, built to the shared shape and wired to the shared lock.
---
--- Anchored to its row's RIGHT. Callers that have something else at that end --
--- a role display, a message -- re-anchor that thing to this button's LEFT, so
--- the space is reserved whether or not the button is showing.
function LFGF.CreateRowActionButton(row, atlas, tooltipText)
	local button = CreateFrame("Button", nil, row, "UIMenuButtonStretchTemplate")
	button:SetSize(ROW_BUTTON_WIDTH, ROW_BUTTON_HEIGHT)
	button:SetPoint("RIGHT", row, "RIGHT", -4, 0)
	button.tooltipText = tooltipText
	button:Hide()

	-- Named `Icon` because the template's mixin looks for exactly that when it
	-- nudges on press (SharedUIPanelTemplates.lua:932, :941).
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetAtlas(atlas)
	icon:SetSize(ROW_BUTTON_ICON_SIZE, ROW_BUTTON_ICON_SIZE)
	icon:SetPoint("CENTER", button, "CENTER", 0, 0)
	button.Icon = icon

	-- The same highlight the delist button uses (Browse.xml:134).
	button:SetHighlightTexture([[Interface\Buttons\UI-Common-MouseHilight]], "ADD")

	button:SetScript("OnClick", RunAction)

	table.insert(rowButtons, button)
	return button
end

-- A LINK'S LOOK: the font UICheckButtonTemplate gives its own label
-- (CheckButtonTemplates.xml:54), white on hover, and GameFontDisableSmall, its
-- grey counterpart (FontStyles.xml), when disabled. Blizzard ships no
-- hyperlink template, so the look is defined here, for every link the addon
-- draws.
local ROW_LINK_HEIGHT = 16

--- A text link in the addon's link look, and nothing else: a bare Button with
--- a font string and three font objects, sized to its words so the hit area is
--- what looks clickable. NOT on the action cooldown -- the caller sets its own
--- OnClick. For a link whose action only touches this addon's own UI, such as
--- the whisper log's Remove.
---
--- Returned unanchored: where a link sits is the caller's business.
function LFGF.CreateRowLink(parent, label)
	local link = CreateFrame("Button", nil, parent)
	local text = link:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	link:SetFontString(text)
	link:SetNormalFontObject(GameFontNormalSmall)
	link:SetHighlightFontObject(GameFontHighlightSmall)
	link:SetDisabledFontObject(GameFontDisableSmall)
	link:SetText(label)
	link:SetSize(text:GetStringWidth(), ROW_LINK_HEIGHT)
	return link
end

-- THE "?" LIST'S LOOK, Blizzard's own, shared by the settings page's message
-- rows and the Raid manager's Note. Each placeholder is one line: the quest
-- bullet, the very markup this client's strings use for a list
-- (HOUSING_ADD_NEIGHBORHOOD_MANAGER_CONFIRMATION, GlobalStrings/enUS.lua
-- :11260), then the keyword in the tooltip's highlight white -- WoW text has no
-- bold, and white in a gold line is how Blizzard marks a word out
-- (CROSS_FACTION_INVITE_TOOLTIP, :5502) -- then its description, which the
-- caller adds as a gold line.
local PLACEHOLDER_BULLET = "|TInterface/QuestFrame/UI-Quest-BulletPoint.blp:0|t "

--- One placeholder's line for a "?" list: the bullet, `keyword` in white and
--- " - " `description`. HIGHLIGHT_FONT_COLOR is made at load from the client's
--- colour table, so no file assigns it; the plain keyword is kept if it is
--- ever missing.
function LFGF.PlaceholderLine(keyword, description)
	if HIGHLIGHT_FONT_COLOR then
		keyword = HIGHLIGHT_FONT_COLOR:WrapTextInColorCode(keyword)
	end
	return PLACEHOLDER_BULLET .. keyword .. " - " .. description
end

--- The addon's one tooltip for a control that explains itself: `title` in
--- white, then `text` as a gold, wrapped line, anchored to the control's right.
--- Blizzard's usual informational tooltip (GameTooltip_SetTitle,
--- GameTooltip_AddNormalLine, Blizzard_SharedXML/SharedTooltipTemplates.lua:
--- 128, :142); gold, not red, which Blizzard keeps for errors and lockouts.
--- GameTooltip_SetTitle clears the lines first, so each call starts afresh.
---
--- Used by every "why is this off" tooltip (Role Check, Save new filter, a
--- popup's Okay) and by a collapsed filter section's warning.
function LFGF.ShowTooltip(owner, title, text)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip_SetTitle(GameTooltip, title)
	GameTooltip_AddNormalLine(GameTooltip, text)
	GameTooltip:Show()
end

--- The addon's one plain tooltip: `text` alone, in white, anchored to the
--- control's right. Word-wrapped only when `wrap` is true.
---
--- SetText takes SIX arguments, (text, r, g, b, alpha, wrap), and the colour is
--- not optional (FrameAPITooltipDocumentation.lua, SetText: colorR/G/B
--- Nilable = false). Alpha comes BEFORE wrap, so a five-argument call puts
--- `wrap` into alpha. SetText accepts a secret text (ConditionalSecret), but
--- not nil.
function LFGF.ShowTextTooltip(owner, text, wrap)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(text, 1, 1, 1, 1, wrap)
	GameTooltip:Show()
end

--- A small icon that explains itself on hover: a Frame `size` square on
--- `parent`, one texture covering it (`icon.Icon`, for the caller to dress),
--- `showTooltip` as its OnEnter and GameTooltip_Hide as its OnLeave. Starts
--- hidden.
---
--- A FRAME, not a bare texture, so it can take the mouse for its tooltip. But
--- only the MOTION half: clicks are left off, so a click on the icon lands on
--- whatever is beneath it. Blizzard's own shape for a region that only
--- explains itself (CooldownViewer.lua:326-328; the player frame's health bar,
--- Mainline/PlayerFrame.xml:196). Both setters are in the running client's
--- widget dump (WidgetAPI.lua:123-124).
---
--- The cost, known and accepted: moving onto the icon is leaving whatever is
--- beneath it, so that frame's own hover (tooltip, highlight) gives way to the
--- icon's while the mouse is over it.
---
--- Shared by the guild/friend icon (core/relations.lua) and a collapsed filter
--- section's warning (core/filterpanel_shared.lua).
function LFGF.CreateTooltipIcon(parent, size, showTooltip)
	local icon = CreateFrame("Frame", nil, parent)
	icon:SetSize(size, size)
	icon:SetMouseMotionEnabled(true)
	icon:SetMouseClickEnabled(false)

	local texture = icon:CreateTexture(nil, "ARTWORK")
	texture:SetAllPoints(icon)
	icon.Icon = texture

	icon:SetScript("OnEnter", showTooltip)
	icon:SetScript("OnLeave", GameTooltip_Hide)
	icon:Hide()
	return icon
end

--- The same kind of action as CreateRowActionButton, drawn as a text link
--- (CreateRowLink above).
---
--- SAME LIST, SAME HANDLER, SAME LOCK. Being in rowButtons is what makes the
--- cooldown reach it, and the disabled font object is what makes the lock
--- visible -- which is why ApplyActionLockTo needs nothing extra for a link.
function LFGF.CreateRowActionLink(parent, label)
	local link = LFGF.CreateRowLink(parent, label)
	link:SetScript("OnClick", RunAction)

	table.insert(rowButtons, link)
	return link
end

-- REMOVED 2026-09-22: the restriction guard (LFGF.ProtectedActionsAllowed /
-- ProtectedActionBlocker). Why, at the one call it guarded: RequestSearch, now in
-- core/filterpanel_search.lua; history in .claude/rules/groupfinder-window.md.

-------------------------------------------------------
---------- The load greeting
-------------------------------------------------------

-- ONE LINE, NAMING THE BUILD AND THE WAY IN.
--
-- Not decoration. This addon is hand-copied to a test machine, and without it
-- "did the version I just copied actually load" is a question only a file
-- listing can answer -- which is exactly how two silent non-updates were
-- diagnosed during development. It carries what a tester and a bug report
-- both need: which build, and how to open it.
--
-- Unticking "Enable chat messages" silences it too, by the author's
-- decision: a tester keeps that setting on. The client restores the saved
-- tables before ADDON_LOADED, so the setting is read here.
--
-- THE VERSION COMES FROM THE TOC, via C_AddOns.GetAddOnMetadata
-- (GlobalAPI.lua:205). A version typed in here would be a second place to bump
-- on every release, and the one that gets forgotten. Nilable -- a TOC without
-- a Version line is legal -- and losing the version is not a reason to lose
-- the line saying the addon loaded, so the format drops that segment instead.
--
-- EventUtil.ContinueOnAddOnLoaded(addOnName, callback)
--   Blizzard_SharedXML/EventUtil.lua:67-75, loaded unconditionally by
--   Blizzard_SharedXML.toc:37 (verified with `element_check.py global
--   EventUtil`).
--
-- Preferred over a hand-rolled ADDON_LOADED frame for two reasons:
--   * it unregisters itself after the first matching event, so the callback
--     cannot run twice;
--   * it fires straight away if the addon is somehow already loaded, so there
--     is no path where the message is silently lost.
--
-- Called with our own name from our own file, C_AddOns.IsAddOnLoaded returns
-- isLoaded = false (we are still *loading*), so this takes the register branch
-- and fires on our own ADDON_LOADED.
EventUtil.ContinueOnAddOnLoaded(addonName, function()
	local version = C_AddOns.GetAddOnMetadata(addonName, "Version")

	-- No "LFG Forever: " prefix: the translated sentence places the title.
	if version then
		PrintLine(L.LOADED_VERSION_FORMAT:format(LFGF.TITLE, version, LFGF.SLASH_COMMAND))
	else
		PrintLine(L.LOADED_FORMAT:format(LFGF.TITLE, LFGF.SLASH_COMMAND))
	end
end)
