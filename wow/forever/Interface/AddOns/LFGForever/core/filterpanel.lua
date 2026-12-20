-- LFGForever -- core/filterpanel.lua
--
-- The right-hand column: filters that narrow the list of groups and players.
--
-- THE CONTRACT
-- ------------
-- This file is a FACTORY. It creates and fills its own inset and returns it
-- UNANCHORED; core/window.lua places it. That split keeps each concern where it
-- can be read in one piece:
--
--   * this file  -- what a filter panel IS and how wide it needs to be
--   * window.lua -- where the two columns sit relative to each other
--
-- If this file anchored itself, the two-column layout would be spread across
-- three files and nobody could see it whole.
--
-- THE SEARCH ROW -- the category and activity dropdowns and the Search
-- button, with the activity list and the search itself -- is built by
-- core/filterpanel_search.lua (LFGF.BuildSearchRow), first. This file places
-- it and hangs Role Check, the settings gear and every section off it.
local _, LFGF = ...
-- Every word this file shows, from core/locale.lua (loaded first).
local L = LFGF.L
-- The section builders and the grid they share with
-- core/filterpanel_miscellaneous.lua, core/filterpanel_groupclasses.lua and
-- core/filterpanel_playerclass.lua, from core/filterpanel_shared.lua (loaded
-- before this file). Taken as locals so this file reads as it did before
-- they moved.
local Shared = LFGF.FilterShared
local ROW_PADDING = Shared.ROW_PADDING
local SECTION_TOP_GAP = Shared.SECTION_TOP_GAP
local SECTION_TITLE_TO_RULE_GAP = Shared.SECTION_TITLE_TO_RULE_GAP
local SECTION_RULE_HEIGHT = Shared.SECTION_RULE_HEIGHT
local SECTION_RULE_TO_CONTENT_GAP = Shared.SECTION_RULE_TO_CONTENT_GAP
local ROLE_ROW_HEIGHT = Shared.ROLE_ROW_HEIGHT
local ROLE_ICON_SIZE = Shared.ROLE_ICON_SIZE
local ROLE_BOX_TO_ICON_GAP = Shared.ROLE_BOX_TO_ICON_GAP
local ROLE_ICON_TO_LABEL_GAP = Shared.ROLE_ICON_TO_LABEL_GAP
local BuildSection = Shared.BuildSection
local SizeSection = Shared.SizeSection
local GridCell = Shared.GridCell
local BuildRoleCheckSection = Shared.BuildRoleCheckSection
local SetSectionCollapsed = Shared.SetSectionCollapsed
local UpdateSectionWarning = Shared.UpdateSectionWarning
-- A title line's separator gaps and its dropdown's caret, for the width
-- measure (Shared.BuildSavedNames).
local HEADER_LINK_GAP = Shared.HEADER_LINK_GAP
local SAVED_NAMES_CARET_ROOM = Shared.SAVED_NAMES_CARET_GAP + Shared.SAVED_NAMES_CARET_WIDTH

-- How much room the filters need is a question about filters, so it lives here
-- rather than with the window's layout constants. Settings uses 199 for its
-- category column (Blizzard_SettingsPanel.xml:59); checkboxes, dropdowns and
-- their labels need considerably more if they are not to wrap.
-- 600, and it is the GROUP SECTION that sets it. Three checkboxes carrying
-- "Tank role available" / "Healer role available" / "Damage role available" on
-- one row need about 564 of content, plus 12 padding either side. The window is
-- 1165, so the list column still gets roughly 546 -- comfortably more than the
-- 312-wide rows Blizzard's own template draws.
--
-- The number and ROLE_TO_ROLE_GAP move together: at the 22 gap this row wanted
-- 608 and would overflow here. The "fits inside the panel" examples are what
-- hold the pair honest.
--
-- A MINIMUM since language packs (core/locale.lua): MeasureLayout widens the
-- panel only when a translated label would not fit it. English fits, so in
-- English the panel is exactly this.
local FILTER_PANEL_WIDTH = 600

-- The search row's sizes, from core/filterpanel_search.lua (loaded just
-- before this file), under the names this file has always used: Blizzard's
-- 9 gap after the activity dropdown, and the Search button's height.
local ACTIVITY_TO_SEARCH_GAP = LFGF.SEARCH_ROW_GAP
local SEARCH_BUTTON_HEIGHT = LFGF.SEARCH_BUTTON_HEIGHT



-- THE TAB STRIP sits in the gap between the window's title bar and this inset,
-- which is empty: the inset starts 60 below the frame's top (core/window.lua
-- INSET_TOP) and the title bar ends around 28, so a 32-high tab fits with room
-- to spare. That is exactly where MacroFrame puts its own top tabs
-- (Blizzard_MacroUI.xml:185, TOPLEFT x=51 y=-28).
--
-- The x inset is FriendsFrame's, the closest camelot analogue -- its TabSystem
-- hangs at x=18 (Camelot/FriendsFrame.xml:419).

-- ROLE CHECK IS THE SECONDARY BUTTON of the row, so it is narrower than
-- Search. It is fitted to its label by Blizzard's own
-- UIButtonFitToTextBehaviorMixin:FitToText (SecureUIPanelTemplates.lua:88-92),
-- which UIPanelButtonTemplate carries: width = label width + padding. The
-- template's padding is 40 (SecureUIPanelTemplates.xml:42), about 106 in
-- English and hardly narrower than Search's 111; 16, by the author's choice,
-- gives about 82. That is less than the template's two 12-wide end caps
-- (:44-57), so the label runs a little onto them. A longer translation of
-- ROLE_POLL widens the button rather than overflowing it. (Blizzard's own is a
-- fixed 120, Listing.xml:414, on a panel with nothing else to rank against.)
-- It takes the Search button's height, so the row keeps one top edge.
local ROLE_CHECK_LABEL_PADDING = 16

-- What the search row takes before Role Check: category, activity and Search
-- with their gaps. What the panel leaves over after these (searchRowSpare, in
-- MeasureLayout) is Role Check's: hung off Search, it takes its own width out
-- of that and the rest is the gap, so its right edge sits ROW_PADDING in from
-- the panel's, mirroring the category dropdown's inset on the left.
local SEARCH_ROW_FIXED_WIDTH = LFGF.SEARCH_ROW_WIDTH

-- THE SETTINGS GEAR ENDS THE ROW, beyond Role Check (BuildSettingsGear). Its
-- art is Blizzard's own camelot Group Finder gear, LFGOptionsButton
-- (Mainline/Blizzard_LFGVanilla_ParentFrame.xml:4-20): the OptionsIcon-Brown
-- atlas (16x16, AtlasInfo.lua) at alpha 0.8, full on hover, nudged (1, -1)
-- while pressed (Blizzard_LFGVanilla_ParentFrame.lua:290-306). Copied, not
-- inherited: that template is defined inside the LoadOnDemand Group Finder,
-- so CreateFrame against it would error until that addon is in. It hangs off
-- Role Check by the row's own gap, the activity dropdown's to Search.
local SETTINGS_GEAR_SIZE = 16
local SETTINGS_GEAR_ATLAS = "OptionsIcon-Brown"
local SETTINGS_GEAR_ALPHA = 0.8
local SETTINGS_GEAR_HOVER_ALPHA = 1.0
local SETTINGS_GEAR_GAP = ACTIVITY_TO_SEARCH_GAP
local SETTINGS_GEAR_PRESS_X, SETTINGS_GEAR_PRESS_Y = 1, -1

-- THE SECTION HEADERS END IN A TEXT LINK, not an icon: "Reset filters" on
-- "Find groups", "Clear chat" on "Messages from players", "Clear
-- player rating" on "Recent allies". Five icons were tried for Clear chat
-- (common-search-clearbutton, GM-raidMarker-remove, transmog-icon-remove,
-- communities-icon-redx, communities-chat-icon-minus) and none read right in
-- the client, and Reset filters' funnel (Map-Filter-Button) said "open
-- filters" as readily as "reset them". Words say it; see AddHeaderLink.

local TAB_STRIP_INSET_X = 18
-- Compact mode's toggle sits just left of the strip (core/window.lua).
LFGF.FILTER_TAB_STRIP_INSET_X = TAB_STRIP_INSET_X
-- Flush: a top tab's art is drawn to meet the panel it belongs to, and
-- FriendsFrame leaves no gap either. A seam here would be the first thing to
-- adjust after seeing it in the client.
local TAB_STRIP_GAP = 0

-- The least tab a label gets on each side, by the author's request (a
-- screenshot of the English Player ratings tab, its label all but touching
-- both edges). About what Blizzard's Transmog top tabs give theirs: textPadding
-- 17 plus the template's 10, halved (Blizzard_TransmogTemplates.xml:612,
-- TabSystemTemplates.lua:233-235). See GiveTabLabelsRoom.
local TAB_LABEL_MARGIN = 13

-- For the panel's width measure (MeasureLayout): what Blizzard gives a tab
-- with a short label, its two side pieces plus 20 (uiframe-tab-left 35 and
-- -right 37 at their atlas size, AtlasInfo.lua; TabSideExtraSpacing,
-- TabSystemTemplates.lua:2-4, :225-254); the strip's spacing between tabs
-- (TabSystemTemplates.xml:159); and the labels' font, the unselected one
-- (:16), the same size as the selected GameFontHighlight.
local TAB_MIN_WIDTH = 35 + 37 + 20
local TAB_SPACING = 1
local TAB_LABEL_FONT = "GameFontNormal"

-- The Search button is the filter row's tallest element -- 28 against the
-- dropdowns' 25 -- and it is centred on them, so it overhangs the dropdown's
-- bottom edge by half the difference.
local FILTER_ROW_OVERHANG = LFGF.SEARCH_ROW_OVERHANG

-- What the Raid manager tab's scroll bar takes off its right side
-- (core/raidmanager.lua), for the panel's width measure.
local RAID_MANAGER_SCROLL_BAR_ROOM = LFGF.RAID_MANAGER_SCROLL_BAR_ROOM



-- Sections lay out on a GRID: fixed column width, fixed row height, each box
-- at its own cell. That is what keeps "Has healer" under "Healer role
-- available" and every class box under the one above it, without any box
-- depending on how long its neighbour's label happens to be.
--
-- The cost is the other side of that coin: a label that outgrows its column
-- would OVERLAP the next one rather than pushing it along. So both widths are
-- MINIMUMS: MeasureLayout widens a grid's columns, all rows at once, only when
-- one of its labels would not fit -- which a translated label may not
-- (core/locale.lua). English fits, so in English they are exactly these. The
-- "stays inside its column" examples are what hold each of these honest.
--
--   player -- 4 columns, shared by the role boxes and the class boxes
--             (core/filterpanel_playerclass.lua), so a class sits under the
--             role above it; the widest item is ~100 ("Damage", "Warlock")
--   group  -- 3 columns; the widest item is ~184 ("Damage role available")
--
-- At 576 of usable width, 4x120 = 480 and 3x190 = 570 both fit.
local PLAYER_COLUMN_WIDTH = 120
local GROUP_COLUMN_WIDTH = 190

-- THE LEVEL LABEL STARTS AT THE SHARED INSET, so every word in the grid starts
-- at one place. At the cell edge it read as shifted left of the Tank box above
-- it: the checkbox frame is 32 wide and its art (Interface\Buttons\UI-CheckBox-Up,
-- CheckButtonTemplates.xml:43 -- a file, so no source states its margin)
-- draws the box inside that. Reported from the client. The 6 is by eye
-- (core/filterpanel_shared.lua).
local LEVEL_LABEL_INSET_X = Shared.ROW_LABEL_INSET_X

-- THE LEVEL BOXES AND THE DUNGEON DISTANCE DROPDOWN START UNDER THE HEALER
-- BOX, the author's request: the second column of the players grid, the boxes
-- 2 in and the dropdown 4 in. The dropdown's 4 is Has class's under the
-- Damage role available box (core/filterpanel_groupclasses.lua,
-- LFGF.GROUP_CLASS_DROPDOWN_INSET); the boxes' 2 keeps the dropdown 2 right of
-- them, which is what lined the two up by eye in the client (each template's
-- art has a margin no source states). Both numbers are by eye.
local CONTROL_COLUMN = 2
local LEVEL_RANGE_INSET_X = 2

-- The titles name the SUBJECT only, "Find players" and "Find groups", the
-- author's wording: each section holds several kinds of filter (roles and
-- the level range; roles and classes), so neither names a dimension. The
-- class section below them, "Find players by class", names its one
-- (L.CLASS_SECTION_TITLE, core/filterpanel_playerclass.lua).
--
-- FIND, not Filter, and they diverge from their neighbour on that: the activity
-- dropdown reads "Filter by activity", but that string is Blizzard's
-- (LFGBROWSE_ACTIVITY_HEADER_DEFAULT) and not ours to reword.
--
-- Published so the spec and any future section can name the same string rather
-- than repeating the text, which is what made rewording these a one-line
-- change. The cost, stated: a spec that names the field cannot also pin the
-- WORDS, so a reword is not something the suite notices. That is the right
-- trade for copy.
--
-- NONE of them has a GlobalString, unlike their neighbour the activity
-- dropdown's LFGBROWSE_ACTIVITY_HEADER_DEFAULT ("Filter by activity"), so each
-- is English unless a language pack replaces it (core/locale.lua).
--
-- Two of the four sections; Miscellaneous publishes its own title
-- (core/filterpanel_miscellaneous.lua), and the class section reads its own
-- from L.
LFGF.ROLE_SECTION_TITLE = L.ROLE_SECTION_TITLE
LFGF.GROUP_SECTION_TITLE = L.GROUP_SECTION_TITLE

-- The tab the sections live on. Its sibling, LFGF.WHISPERS_TAB_TITLE,
-- is published by core/whisperlog.lua -- each tab's title lives with the thing
-- it names.
LFGF.FILTERS_TAB_TITLE = L.FILTERS_TAB_TITLE

-- The two section-header links' labels, by the author's choice: "Reset
-- filters" and "Clear chat". RESET_TO_DEFAULT is a real global ("Reset To
-- Default", GlobalStrings/enUS.lua:18675) and is not used: this link resets
-- these filters, not the addon's settings. Neither label is a GlobalString.
LFGF.RESET_FILTERS_LABEL = L.RESET_FILTERS

LFGF.CLEAR_CHAT_LABEL = L.CLEAR_CHAT

-- The Level row's label, the author's wording (0.10.0-dev.4). It was
-- Blizzard's LEVEL ("Level"), which did not say whose level it filters. Ours,
-- like the section titles.
LFGF.LEVEL_ROW_LABEL = L.LEVEL_RANGE_LABEL

-- MY FILTERS, the author's wording (0.11.0-dev.3): a dropdown reading
-- "My filters" and a "Save new filter" link, left of "Reset filters" on the
-- same title line. Ours, like the section titles. The popup's buttons are
-- Blizzard's own OKAY ("Okay") and CANCEL by default, by the author's choice.
LFGF.MY_FILTERS_LABEL = L.MY_FILTERS
LFGF.SAVE_NEW_FILTER_LABEL = L.SAVE_NEW_FILTER
LFGF.MY_FILTER_POPUP = "LFGFOREVER_SAVE_MY_FILTER"


-- The three roles, in Blizzard's own order (LFGBROWSE_GROUPDATA_ROLE_ORDER,
-- Browse.lua:10). Each row carries what the UI needs and what the filter needs:
--
--   atlas -- the same icons the result rows use (Browse.lua:14-20), so the
--            filter and the list agree visually
--   label -- a GlobalString by default (core/locale.lua), so it localises.
--            Note DAMAGER is "Damage", not "DPS" (enUS.lua:5619)
--   field -- the LFGRoles key the list panel tests, which is `dps` where the
--            role token is DAMAGER. The mapping lives here, once, rather than
--            being re-derived at the point of use.
local PLAYER_ROLE_ROWS = { {
	{ set = "roles", field = "tank",   atlas = "groupfinder-icon-role-large-tank", label = L.ROLE_TANK },
	{ set = "roles", field = "healer", atlas = "groupfinder-icon-role-large-heal", label = L.ROLE_HEALER },
	{ set = "roles", field = "dps",    atlas = "groupfinder-icon-role-large-dps",  label = L.ROLE_DAMAGE },
} }

-- The group criteria, as ROWS. The same three icons as above, asking a
-- different question of a different subject -- and asking it twice, once each
-- way round:
--
--   row 1  "<role> role available" -- the group is SHORT of that role
--   row 2  "Has <role>"            -- it already has enough
--
-- Two rows because three of these labels do not share one with the other two,
-- and because the split is the meaning: the first row is what a group still
-- wants, the second is what it already brings.
--
-- All five labels are OUR words (core/locale.lua); the client has no strings for
-- any of them.
local GROUP_FILTER_ROWS = {
	{
		{ set = "group", field = "tankAvailable",   atlas = "groupfinder-icon-role-large-tank",
		  label = L.GROUP_TANK_AVAILABLE },
		{ set = "group", field = "healerAvailable", atlas = "groupfinder-icon-role-large-heal",
		  label = L.GROUP_HEALER_AVAILABLE },
		{ set = "group", field = "damageAvailable", atlas = "groupfinder-icon-role-large-dps",
		  label = L.GROUP_DAMAGE_AVAILABLE },
	},
	{
		{ set = "group", field = "hasTank",   atlas = "groupfinder-icon-role-large-tank",
		  label = L.GROUP_HAS_TANK },
		{ set = "group", field = "hasHealer", atlas = "groupfinder-icon-role-large-heal",
		  label = L.GROUP_HAS_HEALER },
	},
}

-------------------------------------------------------
---------- Sections
-------------------------------------------------------


-- A text link at the right end of a section's title line (Reset filters,
-- Clear chat, Clear player rating): Shared.AddHeaderLink,
-- core/filterpanel_shared.lua.
local AddHeaderLink = Shared.AddHeaderLink


--- The Level row: a "Level" label and Blizzard's min/max level control, as the
--- next grid row of `section` (the role section).
---
--- LevelRangeFrameTemplate, not two boxes of ours. It is Blizzard's own level
--- range control (InputBoxTemplates.xml:378-409) -- two numeric boxes of three
--- letters with a dash between them -- and its mixin already answers the range
--- (GetLevelRange), empties it (Reset), moves focus between the boxes on Tab
--- and lowers a min above the max (FixLevelRange, InputBoxTemplates.lua
--- :380-433). It lives in Blizzard_SharedXML, which loads on camelot, and
--- Blizzard's retail finder, Auction House and crafting orders all use it.
---
--- AN EMPTY BOX IS NO LIMIT, by the author's rule: GetNumber reads an empty box
--- as 0, which Blizzard's own FixLevelRange also treats as "no max" (:408-411).
---
--- ONLY SEARCH SEARCHES, by the author's rule. Typing changes nothing until
--- Search (the values ride on its snapshot like every checkbox), and Enter --
--- which the template leaves unhandled -- only lets go of the box.
---
--- The label is LFGF.LEVEL_ROW_LABEL ("Player level range"), in
--- GameFontNormalSmall: the font UICheckButtonTemplate gives
--- the role labels above it (CheckButtonTemplates.xml:54). LEFT to the row's
--- TOPLEFT, dropped by half a row: the label sits on the row's vertical centre,
--- where the checkboxes' labels sit on theirs. Nudged LEVEL_LABEL_INSET_X in
--- from the cell edge, to sit under the Tank box rather than its frame.
---
--- THE BOXES START UNDER THE HEALER BOX, LEVEL_RANGE_INSET_X into the grid's
--- second column, on the label's line. MeasureLayout widens the columns until
--- the label and its gap end before that column, so a longer translated label
--- moves the whole grid along rather than running under the boxes.
local function BuildLevelRow(panel, section)
	local rowIndex = section.RowCount + 1
	local x, rowTop = GridCell(1, rowIndex, panel.Layout.playerColumn)
	local controlX = GridCell(CONTROL_COLUMN, rowIndex, panel.Layout.playerColumn)
	local rowCentre = rowTop - ROLE_ROW_HEIGHT / 2

	local label = section.Content:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	label:SetText(LFGF.LEVEL_ROW_LABEL)
	label:SetPoint("LEFT", section.Content, "TOPLEFT", x + LEVEL_LABEL_INSET_X, rowCentre)

	local range = CreateFrame("Frame", nil, section.Content, "LevelRangeFrameTemplate")
	range:SetPoint("LEFT", section.Content, "TOPLEFT", controlX + LEVEL_RANGE_INSET_X, rowCentre)

	for _, box in ipairs({ range.MinLevel, range.MaxLevel }) do
		box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	end

	SizeSection(section, rowIndex)

	-- The level range is part of this section's defaults too, for the warning
	-- a collapsed section shows (core/filterpanel_shared.lua,
	-- UpdateSectionWarning): both boxes empty, which GetNumber reads as 0.
	-- GetNumber is documented Nilable (SimpleEditBoxAPIDocumentation.lua:288),
	-- so a nil counts as empty, as it does in FilterSnapshot.
	local boxesAtDefaults = section.IsAtDefaults
	function section:IsAtDefaults()
		local minLevel, maxLevel = range:GetLevelRange()
		return boxesAtDefaults(self) and (minLevel or 0) == 0 and (maxLevel or 0) == 0
	end

	panel.LevelLabel = label
	panel.LevelRange = range
end

-------------------------------------------------------
---------- The Dungeon distance row
-------------------------------------------------------
-- The players section's THIRD row: a "Dungeon distance" label and a dropdown
-- of four choices, how many zones a solo player may be from the dungeon's
-- entrance (core/dungeondistance.lua; the list panel's
-- SoloMatchesDistanceFilter). ONLY SEARCH SEARCHES, as with every filter: a
-- pick changes the dropdown and nothing else until Search takes the snapshot.
-- Everything about it: .claude/rules/dungeon-distance-filter.md.

-- The choices' words, by saved key. The menu's order is
-- LFGF.DUNGEON_DISTANCES': Anywhere first, then closest first.
local DUNGEON_DISTANCE_TEXT = {
	near = L.DUNGEON_DISTANCE_NEAR,
	within3 = L.DUNGEON_DISTANCE_WITHIN_3,
	continent = L.DUNGEON_DISTANCE_CONTINENT,
	anywhere = L.DUNGEON_DISTANCE_ANYWHERE,
}

--- The least width the dropdown needs: its longest choice in the template's
--- own font, GameFontHighlight (Mainline/MenuTemplates.xml:18), plus the
--- template's text insets. `Width(text, fontObject)` measures; MeasureLayout
--- hands its own.
local function DungeonDistanceChoicesWidth(Width)
	local widest = 0
	for _, key in ipairs(LFGF.DUNGEON_DISTANCES) do
		widest = math.max(widest, Width(DUNGEON_DISTANCE_TEXT[key], "GameFontHighlight"))
	end
	return widest + Shared.DROPDOWN_TEXT_INSETS
end

--- Show the picked choice. SET WITH OverrideText, from our own state, as the
--- Playstyle dropdown is (core/filterpanel_miscellaneous.lua, UpdateText): the
--- pick also changes from outside the menu (Reset filters, My filters, the
--- restore at build, Defaults).
local function UpdateDungeonDistanceText(panel)
	panel.DungeonDistanceDropdown:OverrideText(DUNGEON_DISTANCE_TEXT[panel.dungeonDistance])
end

--- The label on the row's centre at the Level label's inset, in its font.
--- THE DROPDOWN STARTS UNDER THE HEALER BOX, LFGF.GROUP_CLASS_DROPDOWN_INSET
--- into the grid's second column, 2 right of the level boxes, AND ENDS WHERE
--- THE DAMAGE LABEL ABOVE ENDS, the author's request: its width is
--- MeasureLayout's, which widens the columns until a longer translated label
--- ends before the dropdown and its longest choice fits.
---
--- The menu: the four choices as radios, Anywhere first, then closest first.
--- A pick closes the menu (a radio's responder answers nothing,
--- Menu.lua:2296).
---
--- The tooltip is the dropdown's own (DropdownSelectionTextMixin:SetTooltip,
--- MenuTemplates.lua): a white title and a gold, wrapped line, LFGF.ShowTooltip's
--- look. The dropdown is at least as wide as its longest choice, so no text is
--- cut short and Blizzard's full-text tooltip is never needed.
local function BuildDungeonDistanceRow(panel, section)
	local rowIndex = section.RowCount + 1
	local x, rowTop = GridCell(1, rowIndex, panel.Layout.playerColumn)
	local controlX = GridCell(CONTROL_COLUMN, rowIndex, panel.Layout.playerColumn)
	local rowCentre = rowTop - ROLE_ROW_HEIGHT / 2

	local label = section.Content:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	label:SetText(L.DUNGEON_DISTANCE)
	label:SetPoint("LEFT", section.Content, "TOPLEFT", x + LEVEL_LABEL_INSET_X, rowCentre)

	local dropdown = CreateFrame("DropdownButton", nil, section.Content, "WowStyle1DropdownTemplate")
	dropdown:SetWidth(panel.Layout.dungeonDistanceDropdownWidth)
	dropdown:SetPoint("LEFT", section.Content, "TOPLEFT",
		controlX + LFGF.GROUP_CLASS_DROPDOWN_INSET, rowCentre)

	panel.DungeonDistanceLabel = label
	panel.DungeonDistanceDropdown = dropdown
	panel.dungeonDistance = LFGF.DUNGEON_DISTANCE_DEFAULT

	local function IsSelected(key) return panel.dungeonDistance == key end
	local function SetSelected(key)
		panel.dungeonDistance = key
		UpdateDungeonDistanceText(panel)
	end
	dropdown:SetupMenu(function(_, rootDescription)
		rootDescription:SetTag("MENU_LFGF_DUNGEON_DISTANCE")
		for _, key in ipairs(LFGF.DUNGEON_DISTANCES) do
			rootDescription:CreateRadio(DUNGEON_DISTANCE_TEXT[key], IsSelected, SetSelected, key)
		end
	end)
	dropdown:SetTooltip(function(tooltip)
		GameTooltip_SetTitle(tooltip, L.DUNGEON_DISTANCE)
		GameTooltip_AddNormalLine(tooltip, L.DUNGEON_DISTANCE_TOOLTIP)
	end)

	SizeSection(section, rowIndex)

	-- Anywhere is part of the section's defaults too, for the warning a
	-- collapsed section shows (UpdateSectionWarning), as the level boxes are.
	local rowsAtDefaults = section.IsAtDefaults
	function section:IsAtDefaults()
		return rowsAtDefaults(self) and panel.dungeonDistance == LFGF.DUNGEON_DISTANCE_DEFAULT
	end

	UpdateDungeonDistanceText(panel)
end

--- What one row of boxes currently says.
local function RowSnapshot(checks)
	local snapshot = {}
	for _, check in ipairs(checks) do
		snapshot[check.roleField] = check:GetChecked()
	end
	return snapshot
end

--- Every section's state, as a plain table the list panel can consume.
---
--- ONE payload with a key per section rather than an argument per section: a
--- third filter is then another key, and the list panel keeps one thing to
--- store.
---
--- A FRESH TABLE every time. What travels with the search must be a snapshot --
--- a live reference would let a later search retroactively change what an
--- earlier one was filtered by.
local function FilterSnapshot(panel)
	-- 0 is "no limit" on that side. GetNumber is documented Nilable
	-- (SimpleEditBoxAPIDocumentation.lua:288), so a nil is read as 0 too.
	local minLevel, maxLevel = panel.LevelRange:GetLevelRange()
	return {
		playerRoles = RowSnapshot(panel.PlayerRoleChecks),
		-- The class boxes (core/filterpanel_playerclass.lua), every class
		-- named.
		playerClasses = RowSnapshot(panel.PlayerClassChecks),
		playerLevels = { min = minLevel or 0, max = maxLevel or 0 },
		-- The Dungeon distance dropdown's saved key (BuildDungeonDistanceRow).
		dungeonDistance = panel.dungeonDistance,
		groupFilters = RowSnapshot(panel.GroupFilterChecks),
		-- The Miscellaneous section's two dropdowns, each a fresh copy
		-- (core/filterpanel_miscellaneous.lua).
		playstyles = panel.MiscellaneousSection:GetPlaystyles(),
		languages = panel.MiscellaneousSection:GetLanguages(),
		-- The Groups section's two class dropdowns, a fresh copy each naming
		-- every class (core/filterpanel_groupclasses.lua).
		groupExcludedClasses = panel.GroupSection:GetGroupExcludedClasses(),
		groupRequiredClasses = panel.GroupSection:GetGroupRequiredClasses(),
	}
end

--- One level box: a number, or EMPTY for 0. Blizzard's SetMinLevel/SetMaxLevel
--- call SetNumber (InputBoxTemplates.lua:419-425), which would show "0" -- and
--- an empty box, not a 0, is what "no limit" looks like, as Reset leaves it
--- (:427-430).
local function SetLevelBox(box, level)
	if level > 0 then
		box:SetNumber(level)
	else
		box:SetText("")
	end
end

--- Put the Filters tab into the state `filters` describes: the shape
--- LFGF.SavedFilters answers, or nil for the defaults.
---
--- BOX BY BOX: a box the record does not name keeps the default it was built
--- with (defaultChecked), so a record from before a box existed still
--- restores what it can. LFGF.SavedFilters has already dropped anything that
--- is not a boolean.
---
--- Neither searches nor saves: restoring is not asking, and not choosing.
local function ApplyFilters(panel, filters)
	for key, checks in pairs({
		groupFilters = panel.GroupFilterChecks,
		playerRoles = panel.PlayerRoleChecks,
		playerClasses = panel.PlayerClassChecks,
	}) do
		local section = filters and filters[key]
		for _, check in ipairs(checks) do
			local value = section and section[check.roleField]
			if type(value) == "boolean" then
				check:SetChecked(value)
			else
				check:SetChecked(check.defaultChecked)
			end
		end
	end

	local levels = filters and filters.playerLevels
	SetLevelBox(panel.LevelRange.MinLevel, levels and levels.min or 0)
	SetLevelBox(panel.LevelRange.MaxLevel, levels and levels.max or 0)
	-- Search saves only after FixLevelRange, so a saved min above the max is a
	-- hand edit. Blizzard's own fix puts it right, as Search would have.
	panel.LevelRange:FixLevelRange()

	-- The Dungeon distance dropdown: a choice it does not offer, or none (an
	-- older record), is Anywhere.
	panel.dungeonDistance = LFGF.DungeonDistanceKey(filters and filters.dungeonDistance)
	UpdateDungeonDistanceText(panel)

	-- The Playstyle dropdown, the same way: a playstyle the record does not
	-- name takes its default, ticked.
	panel.MiscellaneousSection:SetPlaystyles(filters and filters.playstyles)
	-- And the Languages dropdown: only a language the record names with true is
	-- ticked beyond the locked ones, so nil, or an older record, is the default.
	panel.MiscellaneousSection:SetLanguages(filters and filters.languages)
	-- And the Groups section's two class dropdowns, the same way: only a class
	-- named with true is selected, so nil, or an older record, selects none.
	panel.GroupSection:SetGroupExcludedClasses(filters and filters.groupExcludedClasses)
	panel.GroupSection:SetGroupRequiredClasses(filters and filters.groupRequiredClasses)

	-- The only way a COLLAPSED section's boxes change (the restore at build,
	-- Reset filters, My filters, Defaults), so its warning follows here.
	for _, section in ipairs(panel.FilterSections) do
		UpdateSectionWarning(section)
	end
	-- And Compact mode's warning (core/window.lua), for the same reason: with
	-- the whole panel hidden, Blizzard's Defaults is the only way the boxes
	-- change. An event AFTER the boxes are set, because a listener of the
	-- Defaults event itself cannot know whether this panel's callback ran yet.
	EventRegistry:TriggerEvent(LFGF.EVENT_FILTERS_APPLIED)
end

-------------------------------------------------------
---------- The tabs
-------------------------------------------------------
-- THREE TABS over one column: FILTERS, holding the filter sections; WHISPERS,
-- holding the log core/whisperlog.lua builds; and PLAYER RATINGS, holding
-- Blizzard's Recent Allies (core/playerratings.lua), shown only while its
-- setting is on.
--
-- BLIZZARD'S TabSystem, not a pair of buttons of ours. Shared\TabSystem\ is
-- gated only [ExcludeLoadGameType vanilla tbc] (Blizzard_SharedXML.toc:131-134),
-- so all four files load here -- and Blizzard's own CAMELOT FriendsFrame is
-- built on them (Camelot/FriendsFrame.xml:411-418, FriendsFrame.lua:521-522),
-- which is better evidence than "the template exists".
--
-- IT IS FOUR PIECES AND THE SPLIT IS THE POINT:
--   TabSystemMixin        owns the BUTTONS  -- a pool, AddTab, selection art
--   TabSystemOwnerMixin   glues the two     -- AddNamedTab, SetTab
--   TabSystemTrackerMixin owns the CONTENT  -- tabID -> a set of frames
--
-- The tracker is what earns the dependency. On every SetTab it walks EVERY
-- registered element of EVERY tab and shows only the chosen tab's
-- (TabSystemOwner.lua:46-51). So "the players section belongs to Filters" is a
-- REGISTRATION, not a branch in a function someone has to remember to extend
-- when a new section arrives.
--
-- WHAT IS NOT ON A TAB: the category dropdown, the activity dropdown and the
-- Search button. They govern the LIST, which is on screen under both tabs, so
-- they sit above the strip and belong to neither. Registering them with a tab
-- is the mistake to avoid -- the tracker hides everything it knows about that
-- is not on the current tab, so one accidental registration takes the Search
-- button away whenever the player reads their whispers.

--- Put every checkbox on the Filters tab back the way the panel opened, and
--- empty the two level boxes (no limit either way, as the panel opens).
---
--- Run by the "Reset filters" link.
---
--- THE CHECKBOXES ONLY, by the author's decision. The link lives in the
--- "Find groups" header, among the filters it clears; the category and
--- activity dropdowns sit in the search row above, on neither tab, and keep
--- whatever the player chose. (When it was a button in their row it reset
--- those two as well.)
---
--- IT DOES NOT SEARCH. Resetting is not asking -- the same line the
--- auto-selected category draws.
---
--- IT SAVES, by the author's decision: the defaults become the saved Filters
--- tab, so the next session opens reset too. The list keeps the filters it
--- was searched with until the next Search; nothing is sent to it here.
---
--- It also empties both Add to whispers boxes (core/filterpanel_miscellaneous.lua),
--- by the author's decision (.claude/rules/whisper-addition.md). Not
--- ApplyFilters' job: My filters go through ApplyFilters too, and keep them.
local function ResetFilters(panel)
	ApplyFilters(panel, nil)
	LFGF.SaveFilters(FilterSnapshot(panel))
	panel.MiscellaneousSection:ClearWhisperAdditions()
end

-------------------------------------------------------
---------- My filters
-------------------------------------------------------
-- The player's NAMED filters (LFGForeverDB.myFilters, core/main.lua), reached
-- from the "Find groups" title line:
--
--   Find groups    [My filters v] | Save new filter | Reset filters
--
-- The controls, the popup and the menu are the shared named saves
-- (Shared.BuildSavedNames, core/filterpanel_shared.lua), which the Raid
-- manager's My templates use too. The author's decisions for My filters, one
-- at a time (.claude/rules/my-filters.md):
--   * a filter is the Filters tab only -- boxes and level range, never the
--     category or activities -- the same record Search and Reset save;
--   * picking a name fills the boxes and SAVES them as the current filters,
--     like Reset; it does not search, and the list waits for Search;
--   * the x on a row deletes at once, with no question, and the menu stays
--     open;
--   * "Save new filter" adds to My filters only, with the level range as
--     typed; the current filters are not saved;
--   * a name already saved is OVERWRITTEN: the popup warns in red and Okay
--     stays on, and saving deletes the old filter and saves the new one last;
--   * 20 filters, 20 letters, names trimmed and case-sensitive.

-- My filters as a kind of named saves (Shared.BuildSavedNames describes the
-- fields). Ours, like the labels (core/locale.lua); the limits are read from
-- core/main.lua rather than typed into the words, so they cannot drift. The
-- store's functions are looked up when called.
local MY_FILTERS = {
	popup = LFGF.MY_FILTER_POPUP,
	menuTag = "MENU_LFGF_MY_FILTERS",
	dropdownLabel = LFGF.MY_FILTERS_LABEL,
	saveLabel = LFGF.SAVE_NEW_FILTER_LABEL,
	prompt = L.MY_FILTER_PROMPT,
	maxLetters = LFGF.MY_FILTER_NAME_MAX_LETTERS,
	field = "filters",
	List = function() return LFGF.MyFilters() end,
	IsSaved = function(name) return LFGF.IsMyFilterSaved(name) end,
	NameProblem = function(name) return LFGF.MyFilterNameProblem(name) end,
	Save = function(name, filters) return LFGF.SaveMyFilter(name, filters) end,
	Delete = function(name) return LFGF.DeleteMyFilter(name) end,
	CleanName = function(name) return LFGF.CleanMyFilterName(name) end,
	Reasons = {
		empty = function() return L.MY_FILTER_EMPTY end,
		long = function() return L.MY_FILTER_TOO_LONG_FORMAT:format(LFGF.MY_FILTER_NAME_MAX_LETTERS) end,
		full = function() return L.MY_FILTERS_FULL_FORMAT:format(LFGF.MY_FILTERS_MAX) end,
	},
	Overwrite = function(shown) return L.MY_FILTER_OVERWRITE_WARNING_FORMAT:format(shown) end,
	Saved = function(shown) return L.MY_FILTER_SAVED_FORMAT:format(shown) end,
	Overwritten = function(shown) return L.MY_FILTER_OVERWRITTEN_FORMAT:format(shown) end,
	Applied = function(shown) return L.MY_FILTER_APPLIED_FORMAT:format(shown) end,
	Deleted = function(shown) return L.MY_FILTER_DELETED_FORMAT:format(shown) end,
}
Shared.DefineSavedNamesPopup(MY_FILTERS)

--- The title line's dropdown, "Save new filter" and their separators, left of
--- Reset filters.
---
--- "Save new filter" saves the boxes as they are when it is clicked. Picking a
--- filter goes through ApplyFilters, the same function that restores the
--- saved Filters tab, so a box the filter does not name takes its default, a 0
--- level is an empty box, and a min above the max is put right; then
--- SaveFilters, as Reset does. No search, and nothing is sent to the list: it
--- keeps the filters it was searched with until Search, by the author's
--- decision.
local function BuildMyFilterControls(panel)
	local controls = Shared.BuildSavedNames(panel.GroupSection, panel.ResetFiltersLink, MY_FILTERS,
		function()
			return FilterSnapshot(panel)
		end,
		function(filters)
			ApplyFilters(panel, filters)
			LFGF.SaveFilters(FilterSnapshot(panel))
		end)
	panel.MyFiltersDropdown = controls.Dropdown
	panel.SaveNewFilterLink = controls.SaveLink
	panel.MyFiltersSeparators = controls.Separators

	--- Show the dropdown and its separator only when something is saved.
	function panel:UpdateMyFilterControls()
		controls.Update()
	end

	-- Blizzard's Defaults button forgot them all (core/settings.lua ->
	-- LFGF.ForgetMyFilters): close an open menu, hide the dropdown, and bring
	-- an open popup up to date.
	EventRegistry:RegisterCallback(LFGF.EVENT_MY_FILTERS_FORGOTTEN, function()
		controls.Forgotten()
	end, panel)
end

--- Hang a glow on the Whispers tab and flash it when a whisper lands.
---
--- BORROWED FROM THE CHAT TAB, which is Blizzard's own answer to this exact
--- problem: FCF_StartAlertFlash lights a `glow` texture on the tab of a chat
--- window a whisper arrived in (Mainline/FloatingChatFrame.lua:1582-1595). The
--- art is theirs -- Interface\ChatFrame\ChatFrameTab-NewMessage, alphaMode
--- ADD, BORDER layer, inset 8 from each side (FloatingChatFrame.xml:82-87) --
--- and so is the cadence: their FlashAnim is 1.0s up then 1.0s down (:93-94),
--- so one full pulse is exactly the two seconds asked for.
---
--- That file loads on camelot (Blizzard_ChatFrameBase.toc:47, [Family] resolves
--- to Mainline) and ChatFrame1Tab / ChatFrame3Tab / ChatFrame10Tab are all in
--- the running-client frame dump, so the texture file ships here. It is a FILE,
--- not an atlas, so that inference is the evidence -- AtlasInfo.lua cannot
--- confirm it and an Interface\ path cannot be checked offline.
---
--- WHAT IS *NOT* BORROWED is the policy. ChatFrameUtil.FlashTabIfNotShown only
--- flashes a tab you are NOT looking at (ChatFrameUtil.lua:1049-1058), because
--- a chat tab IS its content. This tab sits in a window that can be behind
--- something with the Whispers tab already up, and then the flash is the only
--- thing that moves -- so it flashes either way, deliberately.
local TAB_FLASH_DURATION = 2
local TAB_FLASH_FADE = 1.0
local TAB_GLOW_INSET_X = 8
-- uiframe-tab-left / _uiframe-tab-center are 36 tall (AtlasInfo.lua:7333, :7336)
-- and HandleRotation anchors the tab art to the button's BOTTOM edge on a
-- top-facing tab (TabSystemTemplates.lua:14-22), so a 36-tall glow along that
-- edge covers the tab body and nothing above it.
local TAB_GLOW_HEIGHT = 36
local TAB_GLOW_TEXTURE = [[Interface\ChatFrame\ChatFrameTab-NewMessage]]

local function BuildTabGlow(panel)
	local button = panel:GetTabButton(panel.whispersTabID)
	-- BORDER, as Blizzard's is: above the tab art (BACKGROUND) and below the
	-- label (a ButtonText, so OVERLAY).
	local glow = button:CreateTexture(nil, "BORDER")
	glow:SetTexture(TAB_GLOW_TEXTURE)
	glow:SetBlendMode("ADD")
	glow:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", TAB_GLOW_INSET_X, 0)
	glow:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -TAB_GLOW_INSET_X, 0)
	-- Two anchors on ONE edge give an x-extent and no height, so the height is
	-- set rather than left to the file's own -- a region with a width and no
	-- height is not rectangle-valid.
	glow:SetHeight(TAB_GLOW_HEIGHT)
	glow:Hide()
	button.LFGFGlow = glow

	EventRegistry:RegisterCallback(LFGF.EVENT_WHISPER_RECEIVED, function()
		-- STOP FIRST. UIFrameFlash early-returns when the region is already
		-- flashing (FrameUtil.lua:465-468), so without this a whisper arriving
		-- mid-flash is swallowed AND the flash still ends two seconds after the
		-- first one. Stopping something that is not flashing is safe: it only
		-- deletes from a list that does not contain it.
		UIFrameFlashStop(glow)
		UIFrameFlash(glow, TAB_FLASH_FADE, TAB_FLASH_FADE, TAB_FLASH_DURATION,
			false, 0, 0)
	end, panel)
end

--- Show or hide a tab that has a setting of its own (Player ratings, Raid
--- manager), by that setting.
---
--- SetTabShown HIDES ONLY THE BUTTON (TabSystemTemplates.lua:328-331), as
--- Blizzard's camelot Friends frame uses it for its own Recent Allies tab
--- (Camelot/FriendsFrame.lua:622). So a tab hidden while it is the current one
--- would leave its content on screen: move to Filters first, which hides it
--- (TabSystemOwner.lua:46-51). Blizzard's Friends frame does the same after
--- hiding a tab (TryUpdateInvalidTabSelection, :634-640).
local function ShowOptionalTab(panel, tabID, shown)
	if not shown and panel:GetTab() == tabID then
		panel:SetTab(panel.filtersTabID)
	end
	panel.TabSystem:SetTabShown(tabID, shown)
end

--- Widen any tab whose label has less than TAB_LABEL_MARGIN of tab on a side.
---
--- Blizzard sizes a tab once, when it is added: the two side pieces plus 20
--- (92), or a label wider than that plus 10, which leaves it 5 px a side
--- (UpdateTabWidth, TabSystemTemplates.lua:225-254). Its own knob,
--- textPadding, is no way to promise a margin: it counts only once label and
--- padding pass 92, so a label near that width (the English "Player ratings")
--- gains nothing from it. So the width is set here, with the art mixin's own
--- setter (:78-80), and only ever raised: a short label keeps Blizzard's 92.
---
--- The label stays centred: Text is anchored to the tab's CENTER (:70) and
--- keeps the width Blizzard gave it. No relayout is asked for: adding a tab
--- has already marked the strip dirty, and it lays out on the next frame
--- (LayoutFrame.lua:78-100), with these widths.
local function GiveTabLabelsRoom(panel)
	for _, tabID in ipairs({ panel.filtersTabID, panel.whispersTabID, panel.ratingsTabID,
			panel.raidManagerTabID }) do
		local button = panel:GetTabButton(tabID)
		local needed = button.Text:GetStringWidth() + 2 * TAB_LABEL_MARGIN
		if button:GetWidth() < needed then
			button:SetTabWidth(needed)
		end
	end
end

--- Build the strip and hand the four tabs their contents.
---
--- THE POOL IS REBUILT ON PURPOSE. TabSystemMixin:OnLoad reads self.tabTemplate
--- when it creates the button pool (TabSystemTemplates.lua:281), and that field
--- arrives from the template's own KeyValue, which is the BOTTOM-facing
--- TabSystemButtonTemplate (:158). There is no way to pass a KeyValue through
--- CreateFrame, so the field is set and OnLoad re-run -- safe because all OnLoad
--- does is reset `tabs` and build the pool, and no tab has been added yet.
---
--- TabSystemTopButtonTemplate is the top-facing variant, carrying the
--- isTabOnTop KeyValue its art rotation reads (:132-142). Blizzard reaches for
--- it the same way where they want a top strip without a custom template
--- (Blizzard_HousingDashboardHouseInfoContent.xml:85).
local function BuildTabs(panel)
	local tabs = CreateFrame("Frame", nil, panel, "TabSystemTemplate")
	tabs.tabTemplate = "TabSystemTopButtonTemplate"
	TabSystemMixin.OnLoad(tabs)
	-- BOTTOMLEFT to the panel's TOPLEFT: the strip stands ON the inset's top
	-- edge and rises into the gap below the window's title bar.
	tabs:SetPoint("BOTTOMLEFT", panel, "TOPLEFT", TAB_STRIP_INSET_X, TAB_STRIP_GAP)
	panel.TabSystem = tabs

	-- Mixed in AFTER the panel's own methods are defined, so a future name
	-- clash overwrites the borrowed method rather than ours.
	Mixin(panel, TabSystemOwnerMixin)
	TabSystemOwnerMixin.OnLoad(panel)
	panel:SetTabSystem(tabs)

	-- The log is built by its own file and returned unanchored, the same
	-- division of labour core/window.lua has with the two columns. It fills the
	-- same content region the sections occupy, so the two tabs line up.
	--
	-- ANCHORED TO THE DROPDOWN, NOT TO THE LEADING SECTION, although that is
	-- where the number comes from. Every section is a tab ELEMENT, so each is
	-- hidden whenever this one is shown, and a layout that hangs off a frame the
	-- tab system switches off is a layout that depends on which tab is up. The
	-- category dropdown sits above the tabs and is never hidden, which makes it
	-- the stable thing to measure from -- and it is what the leading section is
	-- anchored to, so the two agree by construction rather than by a repeated
	-- constant. That holds whichever section leads.
	--
	-- THE LOG SITS IN A SECTION of its own, "Messages from players", built like
	-- the filter sections so the two tabs open on the same shape: a title, a
	-- rule, and the header button at the title's right end. The section has no
	-- rows, so its height is the title and the rule -- set, because a frame
	-- with a width and no height is not rectangle-valid, and the log hangs off
	-- it.
	local whispersSection = BuildSection(panel, LFGF.WHISPERS_SECTION_TITLE)
	whispersSection:SetHeight(whispersSection.Title:GetStringHeight()
		+ SECTION_TITLE_TO_RULE_GAP + SECTION_RULE_HEIGHT)
	whispersSection:SetPoint("TOPLEFT", panel.CategoryDropdown, "BOTTOMLEFT", 0,
		-(FILTER_ROW_OVERHANG + SECTION_TOP_GAP))
	panel.WhispersSection = whispersSection

	local whispers = LFGF.CreateWhisperLog(panel)
	whispers:SetPoint("TOPLEFT", whispersSection.Divider, "BOTTOMLEFT", 0,
		-SECTION_RULE_TO_CONTENT_GAP)
	whispers:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -ROW_PADDING, ROW_PADDING)
	panel.WhisperLog = whispers

	-- THE PLAYER RATINGS TAB: one section, "Recent allies", built and placed
	-- exactly as the Whispers one, with the list under its rule.
	local ratingsSection = BuildSection(panel, L.RECENT_ALLIES_SECTION_TITLE)
	ratingsSection:SetHeight(ratingsSection.Title:GetStringHeight()
		+ SECTION_TITLE_TO_RULE_GAP + SECTION_RULE_HEIGHT)
	ratingsSection:SetPoint("TOPLEFT", panel.CategoryDropdown, "BOTTOMLEFT", 0,
		-(FILTER_ROW_OVERHANG + SECTION_TOP_GAP))
	panel.RatingsSection = ratingsSection

	local ratings = LFGF.CreatePlayerRatings(panel)
	ratings:SetPoint("TOPLEFT", ratingsSection.Divider, "BOTTOMLEFT", 0,
		-SECTION_RULE_TO_CONTENT_GAP)
	ratings:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -ROW_PADDING, ROW_PADDING)
	panel.PlayerRatings = ratings

	-- THE RAID MANAGER TAB: its content is built by its own file
	-- (core/raidmanager.lua) and placed exactly where the Whispers section and
	-- its log sit, the section's top to the log's bottom right.
	-- .claude/rules/raid-manager.md
	local raidManager = LFGF.CreateRaidManager(panel)
	raidManager:SetPoint("TOPLEFT", panel.CategoryDropdown, "BOTTOMLEFT", 0,
		-(FILTER_ROW_OVERHANG + SECTION_TOP_GAP))
	raidManager:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -ROW_PADDING, ROW_PADDING)
	panel.RaidManager = raidManager

	-- Listed top to bottom, matching the stack. Membership is a REGISTRATION,
	-- not an order -- the tracker shows all of a tab's elements whatever order
	-- they arrive in -- so this is for the reader. Every section must be here:
	-- one left out stays on screen over the whisper log.
	panel.filtersTabID = panel:AddNamedTab(LFGF.FILTERS_TAB_TITLE,
		panel.GroupSection, panel.RoleSection, panel.ClassSection,
		panel.MiscellaneousSection)
	panel.whispersTabID = panel:AddNamedTab(LFGF.WHISPERS_TAB_TITLE,
		whispersSection, whispers)
	panel.ratingsTabID = panel:AddNamedTab(L.PLAYER_RATINGS, ratingsSection, ratings)
	panel.raidManagerTabID = panel:AddNamedTab(L.RAID_MANAGER, raidManager)
	GiveTabLabelsRoom(panel)

	-- One link per section header, in the same place on both tabs. Each is a
	-- child of its section, so the tabs show and hide it with no callback.
	panel.ResetFiltersLink = AddHeaderLink(panel.GroupSection,
		LFGF.RESET_FILTERS_LABEL, function() ResetFilters(panel) end)
	BuildMyFilterControls(panel)
	panel.ClearChatLink = AddHeaderLink(whispersSection,
		LFGF.CLEAR_CHAT_LABEL, function() whispers:Clear() end)
	-- Always on, by the author's decision (2026-11-14): with nobody rated the
	-- popup still opens, and its Okay says why it is off. Looked up when
	-- clicked; core/playerratings.lua owns the popup.
	panel.ClearPlayerRatingLink = AddHeaderLink(ratingsSection,
		L.CLEAR_PLAYER_RATING, function() LFGF.ShowClearPlayerRating() end)

	BuildTabGlow(panel)

	-- Filters is where a Group Finder starts. SetTab rather than
	-- SetTabVisuallySelected: the first one has to run the tracker too, or every
	-- element of every tab is left showing.
	panel:SetTab(panel.filtersTabID)

	-- The Player ratings and Raid manager tabs follow their settings, now and
	-- on every change (core/settings.lua announces each). Owned by the panel,
	-- whose other callbacks are on other events: one callback per owner per
	-- event.
	ShowOptionalTab(panel, panel.ratingsTabID, LFGF.ShowPlayerRatings())
	EventRegistry:RegisterCallback(LFGF.EVENT_PLAYER_RATINGS_CHANGED, function(_, shown)
		ShowOptionalTab(panel, panel.ratingsTabID, shown == true)
	end, panel)
	ShowOptionalTab(panel, panel.raidManagerTabID, LFGF.ShowRaidManager())
	EventRegistry:RegisterCallback(LFGF.EVENT_RAID_MANAGER_CHANGED, function(_, shown)
		ShowOptionalTab(panel, panel.raidManagerTabID, shown == true)
	end, panel)
end

-------------------------------------------------------
---------- The Role Check button
-------------------------------------------------------
-- BLIZZARD'S OWN, from the Listing tab of their camelot Group Finder
-- (Mainline/Blizzard_LFGVanilla_Listing.xml:413-433,
-- Blizzard_LFGVanilla_Listing.lua:612-637): a UIPanelButtonTemplate reading
-- ROLE_POLL, enabled for a group's leader or assistant, calling
-- InitiateRolePoll(). The API carries no HasRestrictions and no secret
-- annotation (UnitRoleDocumentation.lua:29-36); every member then gets
-- Blizzard's RolePollPopup (Blizzard_FrameXML/Mainline/RolePoll.lua), which
-- loads here and is in the running-client frame dump.
--
-- IT SITS IN THE SEARCH ROW, ON NEITHER TAB: it is about the group, not about
-- the filters or the whispers, so the player should not have to pick a tab to
-- find it.
--
-- ITS OWN LOCK, NOT THE ROW ACTIONS'. After a click it is disabled for
-- LFGF.ACTION_COOLDOWN_SECONDS, the addon's one delay (core/main.lua). Joining
-- the shared lock would have been less code and wrong: unlocking that one
-- enables every control it holds, and this button must stay off afterwards
-- for anyone who is no longer the leader. So its state is one rule, "may lead
-- a role check and not cooling down", re-applied from every input.

--- May the player start a role check? Blizzard's rule, Listing.lua:631-637.
---
--- UnitIsGroupLeader and UnitIsGroupAssistant are
--- SecretWhenUnitIdentityRestricted (UnitDocumentation.lua:2023, :2039) -- not
--- a combat predicate, so the out-of-combat assumption does not cover it. A
--- secret boolean cannot be tested from addon code, so each answer is checked
--- first, and an unreadable one FAILS OPEN: a non-leader's click only earns the
--- server's own refusal, while a leader shut out of the button has no way
--- round it. IsInGroup carries no documentation at all (it is in the client
--- dump, GlobalAPI.lua) and is guarded the same way.
local function CanStartRoleCheck()
	local inGroup = IsInGroup()
	if not canaccessvalue(inGroup) then
		return true
	end
	if not inGroup then
		return false
	end
	local leader = UnitIsGroupLeader("player")
	local assistant = UnitIsGroupAssistant("player")
	if not canaccessvalue(leader) or not canaccessvalue(assistant) then
		return true
	end
	return leader or assistant
end

local function UpdateRoleCheckButton(button)
	button:SetEnabled(not button.coolingDown and CanStartRoleCheck())
end

local function BuildRoleCheckButton(panel)
	local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	button:SetHeight(SEARCH_BUTTON_HEIGHT)
	button.fitTextWidthPadding = ROLE_CHECK_LABEL_PADDING
	button:SetTextToFit(L.ROLE_CHECK)
	-- As Blizzard's XML does (Listing.xml:413): the tooltip below is the reason
	-- the button is off, so it has to show while the button is off.
	button:SetMotionScriptsWhileDisabled(true)
	button.coolingDown = false

	-- HUNG OFF THE SEARCH BUTTON, the way Search hangs off the activity
	-- dropdown, so both are centred on one chain and round to the same pixels.
	-- It was anchored TOPRIGHT to the panel at the same computed top, and at a
	-- UI scale of about 1.16 the two routes snapped differently: in the client
	-- its top edge and label sat one pixel above Search's. The gap is whatever
	-- the row leaves over once the button's own width is taken out, so its
	-- right edge sits the settings gear and its gap in from the row's end; the
	-- gear (BuildSettingsGear) takes the last ROW_PADDING-inset spot.
	button:SetPoint("LEFT", panel.SearchButton, "RIGHT",
		panel.Layout.searchRowSpare - button:GetWidth()
			- SETTINGS_GEAR_GAP - SETTINGS_GEAR_SIZE, 0)

	button:SetScript("OnClick", function(self)
		-- The lock is checked here as well as enforced by Disable(), as the
		-- row actions do (core/main.lua, RunAction).
		if self.coolingDown or not CanStartRoleCheck() then
			return
		end
		LFGF.PlayClick()
		InitiateRolePoll()

		self.coolingDown = true
		UpdateRoleCheckButton(self)
		C_Timer.After(LFGF.ACTION_COOLDOWN_SECONDS, function()
			self.coolingDown = false
			UpdateRoleCheckButton(self)
		end)
	end)

	-- Blizzard's text, ERR_LFG_ROLE_CHECK_ONLY_LEADER (Listing.xml:422-428),
	-- shown only when that is actually why: during the cooldown it would be
	-- wrong, and while the button works it needs no explaining.
	button:SetScript("OnEnter", function(self)
		if CanStartRoleCheck() then
			return
		end
		-- The addon's shared tooltip (LFGF.ShowTooltip): the button's name,
		-- then Blizzard's reason.
		LFGF.ShowTooltip(self, L.ROLE_CHECK, L.ROLE_CHECK_ONLY_LEADER)
	end)
	button:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)

	-- Blizzard's two events (Listing.lua:613-614) and the roster, because
	-- Blizzard's panel picks up joining or leaving a group by being rebuilt on
	-- show, and this button never goes away.
	button:RegisterEvent("GROUP_ROSTER_UPDATE")
	button:RegisterEvent("PARTY_LEADER_CHANGED")
	button:RegisterEvent("PLAYER_ROLES_ASSIGNED")
	button:SetScript("OnEvent", UpdateRoleCheckButton)

	UpdateRoleCheckButton(button)
	return button
end

-------------------------------------------------------
---------- The settings gear
-------------------------------------------------------
-- OPENS OPTIONS > ADDONS > LFG FOREVER, through LFGF.OpenSettings
-- (core/main.lua): the same call as the minimap button's and the compartment
-- entry's right click. That function owns the combat refusal (Blizzard refuses
-- the panel from addon code in combat, observed in the client) and the "page
-- not registered yet" case, so the gear has no combat code of its own.
--
-- Showing Blizzard's Settings panel closes this window: it is a centre UI
-- panel (Blizzard_Registration.lua:3-10), and showing one runs CloseWindows,
-- which hides every UISpecialFrames window (UIParentPanelManager.lua:288-289,
-- :1168). Accepted by the author, as for the minimap's right click.
--
-- On neither tab, like Role Check: the tab system only hides what is
-- registered with a tab.

local function BuildSettingsGear(panel)
	local gear = CreateFrame("Button", nil, panel)
	gear:SetSize(SETTINGS_GEAR_SIZE, SETTINGS_GEAR_SIZE)
	-- Off Role Check on the same chain, so the whole row rounds alike (the
	-- reason Role Check hangs off Search). Its right edge lands ROW_PADDING in
	-- from the panel's, because Role Check's offset leaves exactly that room.
	gear:SetPoint("LEFT", panel.RoleCheckButton, "RIGHT", SETTINGS_GEAR_GAP, 0)

	local icon = gear:CreateTexture(nil, "ARTWORK")
	icon:SetAtlas(SETTINGS_GEAR_ATLAS)
	icon:SetSize(SETTINGS_GEAR_SIZE, SETTINGS_GEAR_SIZE)
	icon:SetPoint("CENTER", gear, "CENTER", 0, 0)
	icon:SetAlpha(SETTINGS_GEAR_ALPHA)
	gear.Icon = icon

	gear:SetScript("OnEnter", function(self)
		self.Icon:SetAlpha(SETTINGS_GEAR_HOVER_ALPHA)
		LFGF.ShowTextTooltip(self, L.SETTINGS)
	end)
	gear:SetScript("OnLeave", function(self)
		self.Icon:SetAlpha(SETTINGS_GEAR_ALPHA)
		GameTooltip:Hide()
	end)
	-- The press, as LFGOptionsButton:OnMouseDown / OnMouseUp do it.
	gear:SetScript("OnMouseDown", function(self)
		self.Icon:AdjustPointsOffset(SETTINGS_GEAR_PRESS_X, SETTINGS_GEAR_PRESS_Y)
	end)
	gear:SetScript("OnMouseUp", function(self)
		self.Icon:AdjustPointsOffset(-SETTINGS_GEAR_PRESS_X, -SETTINGS_GEAR_PRESS_Y)
	end)
	gear:SetScript("OnClick", function()
		LFGF.OpenSettings()
	end)
	return gear
end

-------------------------------------------------------
---------- Room for the words
-------------------------------------------------------
-- THE PANEL IS SIZED FOR ITS WORDS, never below the widths above. English fits
-- every minimum, so in English nothing here moves a pixel; a language pack
-- (core/locale.lua) can bring longer words, and then a grid's columns, the
-- panel, or both widen just enough. Nothing is ever narrowed. The window is
-- not resized: the list column takes whatever the filter panel leaves
-- (core/window.lua), so a wider panel only narrows the list.
--
-- Measured with hidden font strings in the fonts the real controls use, before
-- anything is built, because every section's width comes from the answer.
-- GetStringWidth is readable: these are our own strings, never secret.

-- Where a checkbox's label starts in its cell: the 32-wide box
-- (CheckButtonTemplates.xml:51), the gap, the icon and the gap after it --
-- the chain BuildRoleCheck anchors.
local CHECK_LABEL_X = 32 + ROLE_BOX_TO_ICON_GAP + ROLE_ICON_SIZE + ROLE_ICON_TO_LABEL_GAP

-- The least room between Role Check and Search, and between a section's title
-- and the links at its right end, when the words are long: Blizzard's own
-- activity-to-refresh gap (ACTIVITY_TO_SEARCH_GAP), so it reads as one row.
local MIN_ROW_GAP = ACTIVITY_TO_SEARCH_GAP

--- How wide the panel and its grids must be for the words they hold.
---
--- `headerRoom` is the width the window keeps for its own control at the
--- tab strip's right end (Report a bug, core/window.lua), or nil for none.
local function MeasureLayout(panel, headerRoom)
	local probes = {}
	local function Width(text, fontObject)
		local probe = probes[fontObject]
		if not probe then
			probe = panel:CreateFontString(nil, "ARTWORK", fontObject)
			probe:Hide()
			probes[fontObject] = probe
		end
		probe:SetText(text)
		return probe:GetStringWidth()
	end

	--- The column width a grid needs: its widest label's end, never below
	--- `minimum`. Checkbox labels are GameFontNormalSmall, UICheckButtonTemplate's
	--- own (CheckButtonTemplates.xml:54).
	local function Column(rows, minimum)
		local width = minimum
		for _, row in ipairs(rows) do
			for _, cell in ipairs(row) do
				width = math.max(width, CHECK_LABEL_X + Width(cell.label, "GameFontNormalSmall"))
			end
		end
		return width
	end

	local function MostColumns(rows)
		local most = 0
		for _, row in ipairs(rows) do
			most = math.max(most, #row)
		end
		return most
	end

	-- The players section's Level and Dungeon distance rows: each label at
	-- the shared inset, in the checkbox labels' font; their controls start
	-- under the Healer box, the dropdown ending where the Damage label above
	-- ends (BuildLevelRow, BuildDungeonDistanceRow). The Damage label starts
	-- CHECK_LABEL_X into its cell, the grid's third.
	local rowLabels = math.max(Width(LFGF.LEVEL_ROW_LABEL, "GameFontNormalSmall"),
		Width(L.DUNGEON_DISTANCE, "GameFontNormalSmall"))
	local damageLabel = Width(L.ROLE_DAMAGE, "GameFontNormalSmall")
	local dropdownInset = LFGF.GROUP_CLASS_DROPDOWN_INSET

	-- The player grid holds the role boxes, the class boxes and the class
	-- section's two links, each link nudged in by the shared label inset and
	-- as wide as its words (LFGF.BuildPlayerClassSection). It is also wide
	-- enough that the two rows' labels and their gap end before the second
	-- column, and that the dropdown, from 4 into the second column to the
	-- Damage label's end (one column plus CHECK_LABEL_X plus that label, less
	-- the 4), holds its longest choice. So the level boxes, 80 wide, and the
	-- dropdown always end inside the grid's three columns.
	local classRows = LFGF.PlayerClassRows()
	local playerColumn = math.max(Column(PLAYER_ROLE_ROWS, PLAYER_COLUMN_WIDTH),
		Column(classRows, PLAYER_COLUMN_WIDTH),
		Shared.ROW_LABEL_INSET_X + Width(L.UNSELECT_ALL, "GameFontNormalSmall"),
		Shared.ROW_LABEL_INSET_X + Width(L.SELECT_ALL, "GameFontNormalSmall"),
		Shared.ROW_LABEL_INSET_X + rowLabels + Shared.ROW_LABEL_TO_CONTROL_GAP,
		DungeonDistanceChoicesWidth(Width) + dropdownInset - CHECK_LABEL_X - damageLabel)
	local groupColumn = Column(GROUP_FILTER_ROWS, GROUP_COLUMN_WIDTH)
	local dungeonDistanceDropdownWidth = playerColumn + CHECK_LABEL_X + damageLabel - dropdownInset

	-- The search row: Role Check is fitted to its words plus its padding
	-- (BuildRoleCheckButton; UIPanelButtonTemplate's text is GameFontNormal),
	-- and the settings gear follows it.
	local roleCheckWidth = Width(L.ROLE_CHECK, "GameFontNormal") + ROLE_CHECK_LABEL_PADDING
	local searchRow = SEARCH_ROW_FIXED_WIDTH + MIN_ROW_GAP + roleCheckWidth
		+ SETTINGS_GEAR_GAP + SETTINGS_GEAR_SIZE

	-- The title lines: the title on the left, the links on the right
	-- (AddHeaderLink, Shared.BuildSavedNames), with everything that can show.
	local link, separator = "GameFontNormalSmall", "GameFontDisableSmall"
	local separatorWidth = HEADER_LINK_GAP + Width(LFGF.SEPARATOR, separator) + HEADER_LINK_GAP
	-- Every Filters-tab title starts after its +/- and the gap, and is followed
	-- by room for the warning a collapsed section can show (BuildHeader,
	-- core/filterpanel_shared.lua). The Whispers and Recent allies titles have
	-- neither.
	local headerIcons = Shared.COLLAPSE_ICON_WIDTH + Shared.COLLAPSE_ICON_TO_TITLE_GAP
		+ Shared.TITLE_TO_WARNING_GAP + Shared.WARNING_ICON_SIZE
	local function TitleWidth(text) return headerIcons + Width(text, "GameFontNormalLarge") end
	local groupTitleLine = TitleWidth(LFGF.GROUP_SECTION_TITLE) + MIN_ROW_GAP
		+ Width(LFGF.MY_FILTERS_LABEL, link) + SAVED_NAMES_CARET_ROOM
		+ separatorWidth + Width(LFGF.SAVE_NEW_FILTER_LABEL, link)
		+ separatorWidth + Width(LFGF.RESET_FILTERS_LABEL, link)
	local whispersTitleLine = Width(LFGF.WHISPERS_SECTION_TITLE, "GameFontNormalLarge")
		+ MIN_ROW_GAP + Width(LFGF.CLEAR_CHAT_LABEL, link)
	local ratingsTitleLine = Width(L.RECENT_ALLIES_SECTION_TITLE, "GameFontNormalLarge")
		+ MIN_ROW_GAP + Width(L.CLEAR_PLAYER_RATING, link)
	-- The Miscellaneous row (core/filterpanel_miscellaneous.lua): the Playstyle
	-- label in the checkbox labels' font, the gap and its dropdown's fixed
	-- width; then the least gap, and the Languages label, gap and dropdown,
	-- flush right. Its second row, the two Add to whispers boxes, spans the
	-- same controls, so it needs no room of its own.
	local playstyleRow = Shared.ROW_LABEL_INSET_X
		+ Width(LFGF.PLAYSTYLE_ROW_LABEL, "GameFontNormalSmall")
		+ Shared.ROW_LABEL_TO_CONTROL_GAP + LFGF.PLAYSTYLE_DROPDOWN_WIDTH
		+ MIN_ROW_GAP
		+ Width(LFGF.LANGUAGES_ROW_LABEL, "GameFontNormalSmall")
		+ Shared.ROW_LABEL_TO_CONTROL_GAP + LFGF.LANGUAGES_DROPDOWN_WIDTH
	-- The Groups section's two class dropdowns, one under the other
	-- (core/filterpanel_groupclasses.lua): the cells before them, their inset
	-- into their cell, their text insets, and the widest text either can
	-- show, in the template's own font, GameFontHighlight
	-- (Mainline/MenuTemplates.xml:18). They reach the content's right edge, so
	-- a longer text widens the panel rather than being cut short.
	local groupClassText = 0
	for _, text in ipairs(LFGF.GroupClassFilterTexts()) do
		groupClassText = math.max(groupClassText, Width(text, "GameFontHighlight"))
	end
	local groupClassRow = #GROUP_FILTER_ROWS[#GROUP_FILTER_ROWS] * groupColumn
		+ LFGF.GROUP_CLASS_DROPDOWN_INSET + Shared.DROPDOWN_TEXT_INSETS
		+ groupClassText

	-- The Raid manager tab's three titles, inside its scroll child: the tab's
	-- width less the scroll bar's room (core/raidmanager.lua). The Raid
	-- controls title carries My templates, Save new template and Reset raid.
	local raidControlsLine = TitleWidth(L.RAID_CONTROLS_SECTION_TITLE) + MIN_ROW_GAP
		+ Width(L.MY_TEMPLATES, link) + SAVED_NAMES_CARET_ROOM
		+ separatorWidth + Width(L.SAVE_NEW_TEMPLATE, link)
		+ separatorWidth + Width(L.RESET_RAID, link)
	local raidTitles = RAID_MANAGER_SCROLL_BAR_ROOM + math.max(
		raidControlsLine, TitleWidth(L.RAID_SETTINGS_SECTION_TITLE),
		TitleWidth(L.RAID_GROUPS_SECTION_TITLE))
	-- The loot rules' row of checkboxes in Raid settings
	-- (core/raidmanager_config.lua), and Raid controls' row of buttons,
	-- Auto-respond and Send loot rules (core/raidmanager.lua), in the same
	-- scroll child.
	local raidLootChecks = RAID_MANAGER_SCROLL_BAR_ROOM + LFGF.RaidLootCheckRowWidth(Width)
	local raidControlButtons = RAID_MANAGER_SCROLL_BAR_ROOM + LFGF.RaidControlsRowWidth(Width)

	local content = math.max(MostColumns(PLAYER_ROLE_ROWS) * playerColumn,
		MostColumns(classRows) * playerColumn,
		MostColumns(GROUP_FILTER_ROWS) * groupColumn,
		searchRow, groupTitleLine, whispersTitleLine, ratingsTitleLine, playstyleRow,
		groupClassRow,
		TitleWidth(LFGF.ROLE_SECTION_TITLE), TitleWidth(L.CLASS_SECTION_TITLE),
		TitleWidth(LFGF.MISCELLANEOUS_SECTION_TITLE), raidTitles, raidLootChecks, raidControlButtons)

	-- THE TAB STRIP shares its band with the window's header control: the tabs
	-- rise 32 above the panel (TabSystemTemplates.xml:133) and Report a bug
	-- sits 32 to 48 under the window's top, ending at the panel's right
	-- padding (core/window.lua). So the strip, from its inset, with every tab
	-- shown and each as wide as GiveTabLabelsRoom makes it, then the least
	-- row gap and the window's control, must end inside that padding. Measured
	-- with every tab shown, the widest the strip can be.
	local tabStrip = TAB_STRIP_INSET_X
	for index, label in ipairs({ LFGF.FILTERS_TAB_TITLE, LFGF.WHISPERS_TAB_TITLE,
			L.PLAYER_RATINGS, L.RAID_MANAGER }) do
		tabStrip = tabStrip + math.max(TAB_MIN_WIDTH,
			Width(label, TAB_LABEL_FONT) + 2 * TAB_LABEL_MARGIN)
		if index > 1 then
			tabStrip = tabStrip + TAB_SPACING
		end
	end
	local tabStripLine = tabStrip + MIN_ROW_GAP + (headerRoom or 0) + ROW_PADDING

	local panelWidth = math.max(FILTER_PANEL_WIDTH, 2 * ROW_PADDING + content, tabStripLine)

	return {
		panelWidth = panelWidth,
		playerColumn = playerColumn,
		groupColumn = groupColumn,
		-- The class boxes' rows, measured above and built from
		-- (LFGF.BuildPlayerClassSection).
		classRows = classRows,
		-- The Dungeon distance dropdown's width, measured above.
		dungeonDistanceDropdownWidth = dungeonDistanceDropdownWidth,
		-- What the search row leaves for Role Check, the settings gear and
		-- their gaps.
		searchRowSpare = panelWidth - 2 * ROW_PADDING - SEARCH_ROW_FIXED_WIDTH,
	}
end

--- Build the filter panel. Returns it unanchored -- the caller places it.
---
--- `headerRoom`: the width of the window's control at the tab strip's right
--- end (Report a bug, core/window.lua), which the panel widens to keep clear
--- of its tabs. Nil keeps no room.
function LFGF.CreateFilterPanel(parent, headerRoom)
	-- InsetFrameTemplate is Blizzard's "inner frame used for content by many
	-- panels" (SharedUIPanelTemplates.xml:386). Its tiled marble Bg and
	-- nine-slice border (:389-402) are what separate this column from the list
	-- without a single custom texture.
	local panel = CreateFrame("Frame", nil, parent, "InsetFrameTemplate")
	-- Measured before anything is built: every section, grid and the search
	-- row lay out from it.
	panel.Layout = MeasureLayout(panel, headerRoom)
	panel:SetWidth(panel.Layout.panelWidth)

	--- What the Filters tab says right now, as a fresh snapshot: what Search
	--- would send. core/window.lua hands it to the list when both are built,
	--- so the list starts filtered the way the restored boxes say.
	function panel:CurrentFilters() return FilterSnapshot(self) end

	--- Whether any Filters-tab section is off its defaults: the test a
	--- collapsed section's warning makes (UpdateSectionWarning,
	--- core/filterpanel_shared.lua), asked of every section. Compact mode's
	--- warning shows on it (core/window.lua). The boxes, not the last search:
	--- what the next Search sends. Category and activity choices are not
	--- filters here, by the author's decision.
	function panel:AnyFilterSet()
		for _, section in ipairs(self.FilterSections) do
			if section.IsAtDefaults and not section:IsAtDefaults() then
				return true
			end
		end
		return false
	end

	--- Switch to the Player ratings tab, while its setting shows it. Called by
	--- LFGF.OpenPlayerRatings (core/window.lua). SetTab, so the tab's list is
	--- shown and the other tabs' content hidden (TabSystemOwner.lua:46-51).
	function panel:ShowPlayerRatingsTab()
		if LFGF.ShowPlayerRatings() then
			self:SetTab(self.ratingsTabID)
		end
	end

	--- Switch to the Raid manager tab, while its setting shows it, on Raid
	--- controls (core/raidmanager.lua, ShowControls). Called by
	--- LFGF.OpenRaidManager (core/window.lua).
	function panel:ShowRaidManagerTab()
		if LFGF.ShowRaidManager() then
			self:SetTab(self.raidManagerTabID)
			self.RaidManager:ShowControls()
		end
	end

	-- The search row (core/filterpanel_search.lua): the category and activity
	-- dropdowns, the Search button and searching. Built first: Role Check and
	-- the gear hang off its Search button, and the sections off its category
	-- dropdown. It also chooses the first category. Its frame is the panel's
	-- sibling, so Compact mode (core/window.lua) can move it; this is where it
	-- sits in the full window.
	LFGF.BuildSearchRow(panel):SetPoint("TOPLEFT", panel, "TOPLEFT", ROW_PADDING, -ROW_PADDING)

	panel.RoleCheckButton = BuildRoleCheckButton(panel)
	panel.SettingsGear = BuildSettingsGear(panel)

	-- NOTHING BETWEEN THE FILTER ROW AND THE SECTIONS. A one-line notice with a
	-- link to the settings page ("You can configure the addon and report bugs
	-- in LFG Forever settings") sat here from 0.3.0 until 0.10.0-dev.1, when the
	-- author removed it to give the role section room for its Level row. The
	-- settings page is still one click away: right-click the minimap button or
	-- the addon compartment entry (core/minimap.lua), or Options > AddOns.

	-- Anchored to the CATEGORY dropdown, not the Search button: the dropdown
	-- is the row's left edge, which is where a section should line up. The
	-- Search button's overhang (FILTER_ROW_OVERHANG) is added so the rule
	-- clears it.
	-- GROUPS, PLAYERS, MISCELLANEOUS -- top to bottom.
	--
	-- Groups lead because browsing for a group is the common case.
	-- Miscellaneous, the catch-all, comes last; the bottom of the stack is the
	-- only place a section's height costs nothing, since nothing hangs off it.
	--
	-- THE ORDER LIVES HERE AND NOWHERE ELSE: panel.FilterSections, below.
	-- LayOutSections hangs each section off the one above it through its
	-- StackAnchor, so reordering is reordering that list -- no section knows
	-- what precedes it, which is the whole point of BuildSection.
	--
	-- EACH IS COLLAPSIBLE (0.22.0-dev.2): its +/- header saves its key under
	-- LFGForeverDB.collapsedFilterSections and calls LayOutSections, which
	-- hangs the next section off a collapsed one's rule instead of its content.
	-- .claude/rules/collapsible-filter-sections.md
	--
	-- ALL OFF for the group filters: these AND together, and "available" with
	-- "has" for the same role is a contradiction, so every box ticked would
	-- show nothing at all. No group filter until the player asks for one.
	local groupChecks
	panel.GroupSection, groupChecks = BuildRoleCheckSection(panel, LFGF.GROUP_SECTION_TITLE,
		GROUP_FILTER_ROWS, false, panel.Layout.groupColumn, "groups")
	panel.GroupFilterChecks = groupChecks.group
	-- The two class filters (core/filterpanel_groupclasses.lua): "Has class"
	-- takes the cell after the last box ("Has healer"), beside the
	-- boxes it reads like, and "No groups with..." the same cell of a THIRD
	-- row, right under it. PLACED FROM THE ROWS, each centred on its row like
	-- the boxes' labels. The section
	-- then grows by that row, as the role section does for its Level row
	-- (BuildLevelRow).
	do
		local lastRow = #GROUP_FILTER_ROWS
		local column = #GROUP_FILTER_ROWS[lastRow] + 1
		local x, requiredTop = GridCell(column, lastRow, panel.Layout.groupColumn)
		local _, excludedTop = GridCell(column, lastRow + 1, panel.Layout.groupColumn)
		LFGF.BuildGroupClassFilters(panel, panel.GroupSection, x,
			requiredTop - ROLE_ROW_HEIGHT / 2, excludedTop - ROLE_ROW_HEIGHT / 2)
		SizeSection(panel.GroupSection, lastRow + 1)
	end

	-- ALL ON for the players section: every role ticked means "show
	-- everyone", which is the right start for a filter nobody has touched.
	local roleChecks
	panel.RoleSection, roleChecks = BuildRoleCheckSection(panel, LFGF.ROLE_SECTION_TITLE,
		PLAYER_ROLE_ROWS, true, panel.Layout.playerColumn, "roles")
	panel.PlayerRoleChecks = roleChecks.roles
	-- The Level row is the section's second row: it narrows the same solo
	-- players the role boxes do, so it shares their heading.
	BuildLevelRow(panel, panel.RoleSection)
	-- The Dungeon distance row is its third: it narrows the same solo
	-- players.
	BuildDungeonDistanceRow(panel, panel.RoleSection)

	-- The class boxes, a section of their own (core/filterpanel_playerclass.lua),
	-- all ticked too.
	panel.ClassSection = LFGF.BuildPlayerClassSection(panel)

	-- Built by its own file (core/filterpanel_miscellaneous.lua), stacked here
	-- with the rest.
	panel.MiscellaneousSection = LFGF.BuildMiscellaneousSection(panel)

	panel.FilterSections = { panel.GroupSection, panel.RoleSection,
		panel.ClassSection, panel.MiscellaneousSection }

	--- Stack the sections, top to bottom, each off the one above's StackAnchor
	--- (its content, or its rule while collapsed) at SECTION_TOP_GAP. Run at
	--- build and by every section header's click. ClearAllPoints first, so a
	--- section only ever has the one anchor.
	---
	--- THE LEADING SECTION hangs off the category dropdown -- the filter row,
	--- which sits above the tabs and is never hidden by them -- and it is the
	--- one that clears the Search button's overhang.
	function panel:LayOutSections()
		local above, gap = self.CategoryDropdown, FILTER_ROW_OVERHANG + SECTION_TOP_GAP
		for _, section in ipairs(self.FilterSections) do
			section:ClearAllPoints()
			section:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -gap)
			above, gap = section.StackAnchor, SECTION_TOP_GAP
		end
	end

	-- THE SAVED COLLAPSED SECTIONS, restored here and only here, once a
	-- session like the saved Filters tab below. A key no section has is
	-- ignored.
	local collapsed = LFGF.CollapsedFilterSections()
	for _, section in ipairs(panel.FilterSections) do
		if collapsed[section.collapseKey] then
			SetSectionCollapsed(section, true)
		end
	end
	panel:LayOutSections()

	BuildTabs(panel)

	-- THE SAVED FILTERS TAB, restored here and only here. The panel is built
	-- once a session (core/window.lua builds the window lazily and never
	-- again), so this is "load once per session" by construction: a change
	-- not searched survives closing the window, and a /reload brings back
	-- what was last searched or reset. See .claude/rules/saved-filters.md.
	ApplyFilters(panel, LFGF.SavedFilters())

	-- Blizzard's Defaults button forgot the record (core/settings.lua ->
	-- LFGF.ForgetSavedFilters): put the boxes back to match, and empty both Add
	-- to whispers boxes, as Reset filters does. Nothing is saved, so the record
	-- stays forgotten, and the list is left to the next Search.
	EventRegistry:RegisterCallback(LFGF.EVENT_FILTERS_FORGOTTEN, function()
		ApplyFilters(panel, nil)
		panel.MiscellaneousSection:ClearWhisperAdditions()
	end, panel)

	-- Blizzard's Defaults button forgot the collapsed sections too
	-- (LFGF.ForgetCollapsedFilterSections): expand them all. Nothing is saved,
	-- so the record stays forgotten.
	EventRegistry:RegisterCallback(LFGF.EVENT_FILTER_SECTIONS_FORGOTTEN, function()
		for _, section in ipairs(panel.FilterSections) do
			SetSectionCollapsed(section, false)
		end
		panel:LayOutSections()
	end, panel)

	return panel
end
