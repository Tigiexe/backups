-- LFGForever -- core/filterpanel_groupclasses.lua
--
-- The Groups section's two class filters, one dropdown each:
--
--   "Has class"           in the free cell after "Has healer": keeps, on
--                         Search, only groups with a player of EVERY class
--                         selected in it;
--   "No groups with..."   right under it, in a third row: hides every group
--                         with a player of a class selected in it.
--
-- Solo players and your own listing are left alone; the list applies both
-- (core/listpanel.lua, GroupMatchesClassFilter). Nothing stops a class being
-- selected in both, by the author's decision: that simply shows no group.
--
-- A BUILDER, called once the Groups section exists: core/filterpanel.lua hands
-- LFGF.BuildGroupClassFilters the cells to fill, and still owns where every
-- control sits, what Search sends and what ApplyFilters restores. This file
-- owns the dropdowns, their menus, texts and tooltips, and the selections.
--
-- ONE BUILDER FOR BOTH (BuildClassDropdown), handed a KIND: what differs
-- between the two -- the words, the class names they put in the text and in
-- the tooltip, the rule, the menu's tag -- so the two cannot come to behave
-- differently.
-- .claude/rules/group-class-filter.md
local _, LFGF = ...
-- Every word this file shows, from core/locale.lua (loaded first).
local L = LFGF.L
-- The menu rows and the joined class names, from core/filterpanel_shared.lua
-- (loaded first).
local Shared = LFGF.FilterShared

-- How far into its cell each dropdown's frame starts. BY EYE, from the client:
-- the template draws its background 8 past the frame
-- (Mainline/MenuTemplates.xml:9-10), but that art has a transparent margin of
-- its own, and 8 in put the visible edge to the right of the "Damage role
-- available" box above. 4 lines it up. No source states the margin.
-- Published for MeasureLayout (core/filterpanel.lua).
LFGF.GROUP_CLASS_DROPDOWN_INSET = 4

-------------------------------------------------------
---------- The two kinds
-------------------------------------------------------
-- Each kind's words are read from L when asked (Words, and the three
-- sentences with a gap: One, Count, Listing), never copied into a table at
-- load, so a language pack's text is the one shown.

--- "No groups with...": hides a group with a player of any selected class.
local EXCLUDED = {
	tag = "MENU_LFGF_GROUP_CLASSES",
	-- The section's own selection, class -> true.
	selection = "excludedClasses",
	-- Where the dropdown is kept, on the section and on the panel.
	dropdownKey = "GroupClassDropdown",
	Rule = function(selected) return LFGF.GroupClassesToHide(selected) end,
	--- A class in the plural, as it follows "No" in the text ("No Paladins")
	--- and the tooltip.
	TextName = function(classFilename) return L["CLASS_PLURAL_" .. classFilename] end,
	ListName = function(classFilename) return L["CLASS_PLURAL_" .. classFilename] end,
	Words = function()
		return {
			none = L.GROUP_CLASSES_NONE,
			tooltip = L.GROUP_CLASSES_TOOLTIP,
			separator = L.GROUP_CLASSES_LIST_SEPARATOR,
			lastSeparator = L.GROUP_CLASSES_LIST_LAST_SEPARATOR,
		}
	end,
	One = function(name) return L.GROUP_CLASSES_ONE_FORMAT:format(name) end,
	Count = function(count) return L.GROUP_CLASSES_COUNT_FORMAT:format(count) end,
	Listing = function(names) return L.GROUP_CLASSES_EXCLUDED_TOOLTIP_FORMAT:format(names) end,
}

--- "Has class": keeps only a group with a player of every selected
--- class, so its tooltip joins the classes with "and" rather than "or".
local REQUIRED = {
	tag = "MENU_LFGF_GROUP_WITH_CLASSES",
	selection = "requiredClasses",
	dropdownKey = "GroupWithClassDropdown",
	Rule = function(selected) return LFGF.GroupClassesToRequire(selected) end,
	--- A class as it follows "Has" in the text: the singular ("Has Warlock",
	--- the author's words), another case in a language that changes a noun
	--- there (Czech's accusative, Ukrainian's instrumental).
	TextName = function(classFilename) return L["CLASS_HAS_" .. classFilename] end,
	--- A class as it follows "with" in the tooltip: the plural in English
	--- ("Show groups with Druids, Mages and Warlocks."), another case in a
	--- language that changes a noun after "with" (German's dative).
	ListName = function(classFilename) return L["CLASS_WITH_" .. classFilename] end,
	Words = function()
		return {
			none = L.GROUP_WITH_CLASSES_NONE,
			tooltip = L.GROUP_WITH_CLASSES_TOOLTIP,
			separator = L.GROUP_WITH_CLASSES_LIST_SEPARATOR,
			lastSeparator = L.GROUP_WITH_CLASSES_LIST_LAST_SEPARATOR,
		}
	end,
	One = function(name) return L.GROUP_WITH_CLASSES_HAS_FORMAT:format(name) end,
	Count = function(count) return L.GROUP_WITH_CLASSES_COUNT_FORMAT:format(count) end,
	Listing = function(names) return L.GROUP_WITH_CLASSES_REQUIRED_TOOLTIP_FORMAT:format(names) end,
}

-------------------------------------------------------
---------- Text and tooltip
-------------------------------------------------------

--- What a dropdown says, by the author's rule: NONE while it narrows nothing
--- (no class selected, or every class), the one class ("No Paladins", "Has
--- Paladin"), and the count from two on ("No 2 classes", "Has 2 classes"),
--- in every language.
local function TextFor(kind, classes)
	if #classes == 0 then
		return kind.Words().none
	elseif #classes == 1 then
		return kind.One(kind.TextName(classes[1]))
	end
	return kind.Count(#classes)
end

--- Every text either dropdown can show, for MeasureLayout to find the widest.
function LFGF.GroupClassFilterTexts()
	local texts = {}
	for _, kind in ipairs({ EXCLUDED, REQUIRED }) do
		table.insert(texts, kind.Words().none)
		for _, classFilename in ipairs(CLASS_SORT_ORDER) do
			table.insert(texts, kind.One(kind.TextName(classFilename)))
		end
		for count = 2, #CLASS_SORT_ORDER - 1 do
			table.insert(texts, kind.Count(count))
		end
	end
	return texts
end

--- The classes a dropdown selects, each named as its tooltip's sentence
--- needs and in its class colour, joined "A, B or C" ("A, B and C") with the
--- language's own separators.
local function JoinColoured(kind, classes)
	local words = kind.Words()
	return Shared.JoinClassNames(classes, kind.ListName, words.separator, words.lastSeparator, true)
end

--- A dropdown's tooltip, one gold line that wraps: what it does while it
--- narrows nothing, and otherwise which groups it shows. Handed to Blizzard's
--- SetTooltip, which shows it on every hover (DropdownSelectionTextMixin,
--- MenuTemplates.lua:875-897); it reads the selection then, so it is never
--- out of date.
local function Tooltip(section, kind)
	return function(tooltip)
		local classes = kind.Rule(section[kind.selection])
		local text = kind.Words().tooltip
		if #classes > 0 then
			text = kind.Listing(JoinColoured(kind, classes))
		end
		GameTooltip_AddNormalLine(tooltip, text, true)
	end
end

--- Bring a dropdown's text in line with its selection. SET WITH OverrideText
--- from our own state, as the Playstyle and Languages dropdowns are
--- (core/filterpanel_miscellaneous.lua): the selection also changes from
--- outside the menu (Reset filters, My filters, the restore, Defaults).
local function UpdateText(section, kind)
	section[kind.dropdownKey]:OverrideText(TextFor(kind, kind.Rule(section[kind.selection])))
end

-------------------------------------------------------
---------- The menu
-------------------------------------------------------

--- The menu: Select all and Unselect all first, each answering Refresh so the
--- menu stays open, as the Languages menu's do; then the classes, each row its
--- icon and name (Shared.ClassMenuText), in the client's order. A tick
--- keeps the menu open too: a checkbox's default response is Refresh
--- (MenuTemplates.lua:369-382). Every class selected is no filter, so Select
--- all leaves the dropdown saying NONE. Each menu changes its own selection
--- only: nothing is locked or moved between the two.
local function SetupMenu(section, kind)
	section[kind.dropdownKey]:SetupMenu(function(_, rootDescription)
		rootDescription:SetTag(kind.tag)

		local function SetAll(selected)
			for _, classFilename in ipairs(CLASS_SORT_ORDER) do
				section[kind.selection][classFilename] = selected
			end
			UpdateText(section, kind)
			return MenuResponse.Refresh
		end
		local function IsSelected(classFilename)
			return section[kind.selection][classFilename] == true
		end
		local function SetSelected(classFilename)
			section[kind.selection][classFilename] = not IsSelected(classFilename)
			UpdateText(section, kind)
		end

		rootDescription:CreateButton(L.SELECT_ALL, SetAll, true)
		rootDescription:CreateButton(L.UNSELECT_ALL, SetAll, false)
		for _, classFilename in ipairs(CLASS_SORT_ORDER) do
			rootDescription:CreateCheckbox(Shared.ClassMenuText(classFilename), IsSelected, SetSelected, classFilename)
		end
	end)
end

-------------------------------------------------------
---------- Building them
-------------------------------------------------------

--- What a dropdown says right now, as a fresh table naming every class the
--- client has.
local function GetSelection(section, kind)
	local classes = {}
	for _, classFilename in ipairs(CLASS_SORT_ORDER) do
		classes[classFilename] = section[kind.selection][classFilename] == true
	end
	return classes
end

--- Put a dropdown into the state `classes` describes, or nothing selected for
--- nil. Only a class the client has, named with true, is selected, so a record
--- from before the filter existed selects nothing.
local function SetSelection(section, kind, classes)
	section[kind.selection] = {}
	if type(classes) == "table" then
		for _, classFilename in ipairs(CLASS_SORT_ORDER) do
			if classes[classFilename] == true then
				section[kind.selection][classFilename] = true
			end
		end
	end
	UpdateText(section, kind)
end

--- One dropdown of `kind` in `section`, its frame `left` into the content,
--- centred on `rowCentre`, reaching the content's right edge. A child of the
--- section's content, so the tab system and collapsing hide it with the
--- section. Nothing selected at first: the start for a filter nobody has
--- touched.
local function BuildClassDropdown(panel, section, kind, left, rowCentre)
	local dropdown = CreateFrame("DropdownButton", nil, section.Content, "WowStyle1DropdownTemplate")
	dropdown:SetPoint("LEFT", section.Content, "TOPLEFT", left, rowCentre)
	dropdown:SetWidth(section.Content:GetWidth() - left)
	dropdown:SetTooltip(Tooltip(section, kind))

	section[kind.dropdownKey] = dropdown
	panel[kind.dropdownKey] = dropdown
	section[kind.selection] = {}

	SetupMenu(section, kind)
	UpdateText(section, kind)
	return dropdown
end

--- Build both class filters into `section` (the Groups section), their cell
--- starting `x` into the content: "Has class" centred on
--- `requiredRowCentre`, "No groups with..." right under it on
--- `excludedRowCentre`.
function LFGF.BuildGroupClassFilters(panel, section, x, requiredRowCentre, excludedRowCentre)
	local left = x + LFGF.GROUP_CLASS_DROPDOWN_INSET
	BuildClassDropdown(panel, section, REQUIRED, left, requiredRowCentre)
	BuildClassDropdown(panel, section, EXCLUDED, left, excludedRowCentre)

	--- FilterSnapshot's `groupExcludedClasses` and `groupRequiredClasses`: a
	--- fresh table each, naming every class the client has.
	function section:GetGroupExcludedClasses() return GetSelection(self, EXCLUDED) end
	function section:GetGroupRequiredClasses() return GetSelection(self, REQUIRED) end

	--- ApplyFilters (the restore at build, Reset filters, My filters,
	--- Defaults) puts each back, or nothing selected for nil. A class saved in
	--- both is restored in both: nothing stops that, by the author's decision.
	function section:SetGroupExcludedClasses(classes) SetSelection(self, EXCLUDED, classes) end
	function section:SetGroupRequiredClasses(classes) SetSelection(self, REQUIRED, classes) end

	-- The collapsed section's warning (core/filterpanel_shared.lua,
	-- UpdateSectionWarning) asks whether the section is at its defaults: the
	-- boxes, and neither dropdown narrowing anything.
	local boxesAtDefaults = section.IsAtDefaults
	function section:IsAtDefaults()
		return boxesAtDefaults(self)
			and #EXCLUDED.Rule(self[EXCLUDED.selection]) == 0
			and #REQUIRED.Rule(self[REQUIRED.selection]) == 0
	end
end
