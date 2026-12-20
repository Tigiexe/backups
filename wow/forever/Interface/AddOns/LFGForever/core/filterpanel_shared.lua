-- LFGForever -- core/filterpanel_shared.lua
--
-- What the filter panel's files share: the section builders and the grid
-- they lay their checkboxes out on. core/filterpanel.lua builds the search row,
-- the tabs and the first two sections; core/filterpanel_playerclass.lua builds
-- the third (Find players by class), core/filterpanel_miscellaneous.lua the
-- fourth, and core/filterpanel_groupclasses.lua builds rows inside the first.
-- All read this file's one table, LFGF.FilterShared,
-- at FILE scope, which is why it loads before any of them (the TOC, and
-- window_spec's "every file reads at load only what an earlier file defined").
--
-- Moved here unchanged from core/filterpanel.lua in 0.22.0-dev.1, when the
-- Miscellaneous section became the first section built in a file of its own.
-- What only one file uses stays in that file: the search row, MeasureLayout
-- and the tabs are filterpanel.lua's. The title-line links and the named saves
-- (My filters, and the Raid manager's My templates) are shared: two files
-- use them.
--
-- NOTHING HERE IS BUILT AT LOAD: these are functions the panel files call while
-- the panel is being built, on the first /lfg.
local _, LFGF = ...
-- Every word this file shows, from core/locale.lua (loaded first).
local L = LFGF.L

local Shared = {}
LFGF.FilterShared = Shared

-- Where the search row and every section start is ours, not Blizzard's --
-- theirs hangs at x=70 inside a full-width panel, this one is left-aligned in
-- the filter column (core/filterpanel.lua's FILTER_PANEL_WIDTH). The padding has
-- to clear the dropdown's own background art, which overhangs the frame by 8
-- horizontally and 7 vertically (common-dropdown-textholder,
-- Mainline/MenuTemplates.xml:7-11), or it would clip the inset's border.
local ROW_PADDING = 12

-- SECTIONS
-- --------
-- A section is a title, a rule under it, and whatever the caller puts below.
-- BuildSection is a factory so the NEXT filter is a call rather than a
-- copy-paste -- which is the point of having a section at all.
--
-- Not SettingsListSectionHeaderTemplate. It loads on camelot, but it drags
-- SettingsListSectionHeaderMixin and NewFeatureLabelTemplate, is a fixed 45
-- tall built for the Settings LIST layout, and its OnLoad is a mixin method
-- written for that context. A FontString and a texture get the same look
-- without inheriting someone else's lifecycle.
local SECTION_TITLE_TO_RULE_GAP = 4
local SECTION_RULE_HEIGHT = 4          -- UI-LFG-DividerLine is 368x4
local SECTION_RULE_TO_CONTENT_GAP = 8

-- ONE gap, used both above the first section and between sections, so "the
-- same offset" is a property of the layout rather than two constants that
-- happen to agree. Every later section inherits it (the class section, the
-- third, in core/filterpanel_playerclass.lua; Miscellaneous, the fourth, in
-- core/filterpanel_miscellaneous.lua).
--
-- A chosen number, not a derived one, and in the neighbourhood of Blizzard's:
-- SettingsListSectionHeaderTemplate leads its own title by 16
-- (Blizzard_SettingControls.xml:18, TOPLEFT y="-16"). A little more than that
-- here because these sections sit directly under live controls rather than in
-- a scrolling list of other headers.
local SECTION_TOP_GAP = 20

-- The role row: a 32x32 checkbox (CheckButtonTemplates.xml:51), then the icon,
-- then the label. The icon is sized by us rather than by the atlas, as
-- Blizzard does for these (SetAtlas(..., false), Browse.lua:383, :1484).
local ROLE_ICON_SIZE = 20
local ROLE_BOX_TO_ICON_GAP = 2
local ROLE_ICON_TO_LABEL_GAP = 4

-- A COLLAPSIBLE SECTION'S +/- (0.22.0-dev.2): Blizzard's own list +/-, the
-- pair our players list shows on its Groups / Players boxes
-- (Mainline/Blizzard_LFGVanilla_Browse.xml:289-298) and Blizzard's camelot
-- Reputation, Skills and Currency headers set by hand
-- (Camelot/ReputationFrame.lua:281-286). "+" means collapsed, click to expand;
-- "-" means expanded. At their atlas sizes the plus is 13x13 and the minus
-- 13x4 (AtlasInfo.lua, interface/common/commonbuttonlist), so the icon is
-- centred in a slot 13 wide and the title starts after the slot and a gap: the
-- 4 Blizzard's camelot sub-headers leave between their toggle and their name
-- (Camelot/ReputationFrame.xml:38-52). .claude/rules/collapsible-filter-sections.md
local EXPAND_ATLAS = "common-button-list-plus"
local COLLAPSE_ATLAS = "common-button-list-minus"
local COLLAPSE_ICON_WIDTH = 13
local COLLAPSE_ICON_TO_TITLE_GAP = 4

-- A COLLAPSED SECTION'S WARNING (0.22.0-dev.3): shown right of the title while
-- the section is collapsed and its filters are not at their defaults, so the
-- player knows filters they cannot see still apply. Blizzard's camelot Group
-- Finder shows exactly this beside an activity name: a 16x16 frame holding
-- UI-EJ-WarningTextIcon, LEFT to the name's RIGHT at x = 2
-- (Mainline/Blizzard_LFGVanilla_Listing.xml:199-224). A file, not an atlas, so
-- that camelot XML is the evidence it exists.
local WARNING_ICON_FILE = [[Interface\EncounterJournal\UI-EJ-WarningTextIcon]]
local WARNING_ICON_SIZE = 16
local TITLE_TO_WARNING_GAP = 2

-- A WORD THAT STARTS A GRID ROW, before a control of its own: the Level row
-- (core/filterpanel.lua) and the Playstyle row
-- (core/filterpanel_miscellaneous.lua); the class section's Unselect all and
-- Select all take the same inset in their cells
-- (core/filterpanel_playerclass.lua). One inset, so every word in the grids
-- starts at the same place: 6 is a nudge by eye (at the cell edge a label
-- read as shifted left of the checkbox above it, whose art is drawn inside its
-- 32-wide frame; reported from the client). The gap is the Level row's, from
-- its label to Blizzard's LevelRangeFrameTemplate.
local ROW_LABEL_INSET_X = 6
local ROW_LABEL_TO_CONTROL_GAP = 4

-- One grid row is the checkbox's height, and the rows are this far apart.
local ROLE_ROW_HEIGHT = 32             -- the checkbox, CheckButtonTemplates.xml:51
local ROLE_ROW_TO_ROW_GAP = 4

-------------------------------------------------------
---------- Sections
-------------------------------------------------------

--- Give a section the height of what it shows: the title and the rule, and
--- below them the content unless the section is collapsed.
---
--- A plain SetHeight, NOT an anchor to the content -- anchoring the section to
--- something that hangs off it is the cycle the client refuses outright (see
--- StackAnchor in BuildSection).
local function SetSectionHeight(section)
	local height = section.Title:GetStringHeight()
		+ SECTION_TITLE_TO_RULE_GAP + SECTION_RULE_HEIGHT
	if not section.collapsed then
		height = height + SECTION_RULE_TO_CONTENT_GAP + section.Content:GetHeight()
	end
	section:SetHeight(height)
end

--- Are these boxes all showing their defaults? The default is remembered on
--- each box (`defaultChecked`, BuildRoleCheck). True for no boxes.
local function ChecksAtDefaults(checks)
	for _, check in ipairs(checks) do
		if check:GetChecked() ~= check.defaultChecked then
			return false
		end
	end
	return true
end

--- The warning's tooltip: the addon's shared title-and-line tooltip
--- (LFGF.ShowTooltip, core/main.lua). A section that is not a filter section
--- says its own words in warningTitle and warningText (the Raid manager's,
--- core/raidmanager_config.lua and core/raidmanager_grid.lua); every other
--- one says the filters still apply. Read on every hover. The icon's parent
--- is the header, and the header's is the section (BuildHeader).
local function ShowWarningTooltip(self)
	local section = self:GetParent():GetParent()
	LFGF.ShowTooltip(self, section.warningTitle or L.COLLAPSED_FILTERS_TITLE,
		section.warningText or L.COLLAPSED_FILTERS_TOOLTIP)
end

--- Show a collapsible section's warning when, and only when, the section is
--- collapsed AND its filters are not at their defaults. A section says what
--- its defaults are with an IsAtDefaults method (BuildRoleCheckSection gives
--- one; BuildLevelRow in core/filterpanel.lua extends it); a section with none
--- (Raid controls) never warns. The Raid manager's sections answer the same
--- question their own way: Raid settings, its checkboxes at their defaults;
--- Raid groups, nobody seated who does not fit. Does nothing on a section
--- with no header.
---
--- CALLED WHERE A COLLAPSED SECTION'S STATE CAN CHANGE: SetSectionCollapsed
--- (the header's click, the restore at build, Defaults), and the end of
--- core/filterpanel.lua's ApplyFilters (the restore, Reset filters, My
--- filters, Defaults). Nothing else changes a hidden box, so nothing else
--- needs to call it. The Raid manager calls it as its rows are laid out and
--- as its grid is drawn.
---
--- A TOOLTIP THE ICON OWNS GOES WITH IT: the icon can be hidden under the
--- mouse (a click falls through it and expands the section), and the sources
--- do not say a tooltip hides with its owner. Blizzard checks ownership before
--- hiding the same way (TabSystemTemplates.lua:73).
local function UpdateSectionWarning(section)
	local header = section.Header
	if not header then
		return
	end
	local show = false
	if section.collapsed and section.IsAtDefaults then
		show = not section:IsAtDefaults()
	end
	if not show and GameTooltip:IsOwned(header.Warning) then
		GameTooltip:Hide()
	end
	header.Warning:SetShown(show)
end

--- Show a collapsible section collapsed or expanded: its +/-, its content, its
--- height, and what the next section stacks under. Saves nothing and moves no
--- other section: the header's click does both, and the panel restores and
--- forgets through here too.
---
--- COLLAPSED, THE NEXT SECTION HANGS OFF THE RULE. Hiding the content alone
--- would leave its whole height empty: an anchor to a hidden region still
--- resolves to its full rect (Blizzard re-anchors around a button it hides for
--- exactly that reason, Blizzard_AccountStoreCardTemplates.lua:149-150). The
--- rule is always shown, so the panel's LayOutSections re-anchors the next
--- section to it.
---
--- THE BOXES KEEP THEIR STATE while hidden, and the search snapshot reads them
--- whether shown or not, so a collapsed section still filters.
local function SetSectionCollapsed(section, collapsed)
	section.collapsed = collapsed
	section.Header.Icon:SetAtlas(collapsed and EXPAND_ATLAS or COLLAPSE_ATLAS,
		TextureKitConstants.UseAtlasSize)
	section.Content:SetShown(not collapsed)
	section.StackAnchor = collapsed and section.Divider or section.Content
	SetSectionHeight(section)
	-- Last, after the content is shown or hidden: hiding the role section runs
	-- Blizzard's LevelRangeFrameMixin:OnHide, which may fix the level range.
	UpdateSectionWarning(section)
end

--- The header's click: flip the section, save its key (core/main.lua), and
--- have the panel stack its sections again. No sound, like Blizzard's camelot
--- headers and our players list's +/-.
local function ToggleSection(panel, section)
	local collapsed = not section.collapsed
	SetSectionCollapsed(section, collapsed)
	LFGF.SetFilterSectionCollapsed(section.collapseKey, collapsed)
	panel:LayOutSections()
end

--- A collapsible section's header: one Button across the whole title row,
--- holding the +/- and the title, the shape of Blizzard's camelot Reputation
--- and Skills headers, where the whole row is a Button
--- (Camelot/ReputationFrame.xml:3-35).
---
--- THE TITLE IS THE BUTTON'S OWN FONT STRING, so the engine turns it white on
--- hover with no script: GameFontHighlightLarge is GameFontNormalLarge's white
--- twin (Blizzard_Fonts_Shared/Shared/FontStyles.xml:196), the pair our text
--- links use in small (LFGF.CreateRowLink, core/main.lua).
---
--- LEFT CLICK ONLY, the default registration, like Blizzard's headers. No
--- press nudge, by the author's choice.
---
--- THE ROW'S OWN CONTROLS STAY CLICKABLE: anything a caller puts on the title
--- row (Reset filters, Save new filter, My filters) is lifted above the header
--- with RaiseOverHeader below. The header is as tall as the title, so it never
--- reaches the content under the rule.
local function BuildHeader(panel, section, titleText)
	local header = CreateFrame("Button", nil, section)
	header:SetPoint("TOPLEFT", section, "TOPLEFT", 0, 0)

	local icon = header:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("CENTER", header, "LEFT", COLLAPSE_ICON_WIDTH / 2, 0)
	header.Icon = icon

	local title = header:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("LEFT", header, "LEFT", COLLAPSE_ICON_WIDTH + COLLAPSE_ICON_TO_TITLE_GAP, 0)
	header:SetFontString(title)
	header:SetNormalFontObject(GameFontNormalLarge)
	header:SetHighlightFontObject(GameFontHighlightLarge)
	header:SetText(titleText)

	-- A width AND a height, so the header is rectangle-valid; the height is
	-- the title's, measured after SetText (our own string, never secret).
	header:SetSize(section:GetWidth(), title:GetStringHeight())

	-- The warning, hidden until UpdateSectionWarning shows it. The addon's
	-- tooltip icon (LFGF.CreateTooltipIcon, core/main.lua) takes hover only,
	-- so a click on it reaches this header and expands the section.
	local warning = LFGF.CreateTooltipIcon(header, WARNING_ICON_SIZE, ShowWarningTooltip)
	warning.Icon:SetTexture(WARNING_ICON_FILE)
	warning:SetPoint("LEFT", title, "RIGHT", TITLE_TO_WARNING_GAP, 0)
	header.Warning = warning

	header:SetScript("OnClick", function()
		ToggleSection(panel, section)
	end)

	section.Header = header
	return title
end

--- Lift a control on a collapsible section's title row one frame level above
--- its header, so the control keeps its own clicks. Children of one frame
--- share a level, and the header covers the whole row. Does nothing on a
--- section with no header.
local function RaiseOverHeader(section, frame)
	if section.Header then
		frame:SetFrameLevel(section.Header:GetFrameLevel() + 1)
	end
end

--- A titled section: header, rule, and a Content anchor to hang controls off.
---
--- Returned UNANCHORED, like the panel itself, so the caller decides where
--- sections sit relative to each other. The second one anchors to the first's
--- bottom and needs to know nothing about the filter row above it.
---
--- WITH A collapseKey the section is COLLAPSIBLE: a +/- header (BuildHeader)
--- holds the title, and the key is what LFGForeverDB.collapsedFilterSections
--- saves. Its panel must then have a LayOutSections method, which the header
--- calls on every click. Without a key (the Whispers tab's section) the title
--- is a plain FontString, as before.
---
--- `panel` is the section's parent and host. It is the filter panel, whose
--- measured width less the padding on both sides is the section's width,
--- unless `width` is given: the Raid manager tab's sections live in a scroll
--- child narrower than the panel, which passes its own (core/raidmanager.lua).
local function BuildSection(panel, titleText, collapseKey, width)
	-- WIDTH, NOT A RIGHT ANCHOR -- for the section and for everything in it.
	--
	-- RIGHT is a CENTRE-BEARING point: it pins the right edge AND the vertical
	-- centre. On a frame given no height that centre sits on its top edge, so
	-- `content:SetPoint("RIGHT", section, "RIGHT")` fought both the content's
	-- own TOPLEFT and its SetHeight, and the client resolved it by putting the
	-- rows somewhere they overlapped the next section's title.
	--
	-- A plain SetWidth carries no vertical constraint, so the top anchor and
	-- the height are the only things deciding the rect -- which is what this
	-- layout wants.
	--
	-- AND IT MUST HAVE BOTH. A frame with a width but no height is not
	-- RECTANGLE-VALID, and in the client nothing anchored to it resolves
	-- either: the first version of this fix dropped the section's RIGHT anchor
	-- without replacing the height it had been deriving, and every filter
	-- disappeared -- title, rule, checkboxes, the lot. The height is set by
	-- SizeSection, once the rows are known.
	local section = CreateFrame("Frame", nil, panel)
	section:SetWidth(width or (panel.Layout.panelWidth - 2 * ROW_PADDING))

	local title
	if collapseKey then
		section.collapseKey = collapseKey
		title = BuildHeader(panel, section, titleText)
	else
		title = section:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
		title:SetPoint("TOPLEFT", section, "TOPLEFT", 0, 0)
		title:SetText(titleText)
	end
	section.Title = title

	-- UI-LFG-DividerLine (AtlasInfo.lua:17077) -- Blizzard's own section rule,
	-- used exactly this way in Blizzard_LFGUtil/Mainline/PVPHelper.xml:273.
	-- That addon is NOT LoadOnDemand, so it is live on camelot.
	local divider = section:CreateTexture(nil, "ARTWORK")
	divider:SetAtlas("UI-LFG-DividerLine", false)
	divider:SetHeight(SECTION_RULE_HEIGHT)
	-- Off the SECTION's top, a title's height and the gap down -- not off the
	-- title, which on a collapsible section starts after its +/-. The rule
	-- stays at the section's left edge either way.
	divider:SetPoint("TOPLEFT", section, "TOPLEFT", 0,
		-(title:GetStringHeight() + SECTION_TITLE_TO_RULE_GAP))
	divider:SetWidth(section:GetWidth())
	section.Divider = divider

	-- An empty anchor frame rather than a sized one: whatever goes in decides
	-- the height, the same way the list column's width comes from its anchors.
	local content = CreateFrame("Frame", nil, section)
	content:SetPoint("TOPLEFT", divider, "BOTTOMLEFT", 0, -SECTION_RULE_TO_CONTENT_GAP)
	content:SetWidth(section:GetWidth())
	section.Content = content

	-- WHAT THE NEXT SECTION HANGS OFF, and it is the content rather than the
	-- section frame itself. The section is never given a height.
	--
	-- Pinning the section's own BOTTOM to its content to get an automatic
	-- height is the obvious move and the client REFUSES it:
	--
	--   Action[SetPoint] failed because[Cannot anchor to a region dependent
	--   on it] ... Dependent ancestors: [...Divider] [...Content]
	--
	-- because Content hangs off the section's TOP through the title and the
	-- rule, so the section would depend on something depending on it.
	-- Dependency is tracked per REGION, not per axis -- "the y-chain has no
	-- cycle" is not a thing the client evaluates.
	--
	-- Anchoring the next section to THIS one's content inverts the
	-- dependency instead of creating one, and needs no height arithmetic.
	section.StackAnchor = content

	if collapseKey then
		SetSectionCollapsed(section, false)
	end

	return section
end

--- One role: checkbox, icon, label.
---
--- UICheckButtonTemplate (CheckButtonTemplates.xml:50) rather than Blizzard's
--- own LFGListingRoleButtonTemplate, which looks like the obvious reuse and is
--- a trap: its CheckButton OnClick ends with
---     if (not LFGListingFrame:SaveSoloRoles()) then
--- (Mainline/Blizzard_LFGVanilla_Listing.xml:57), so every click here would try
--- to save the PLAYER'S OWN listing roles. Its base LFGListingRoleTemplate is
--- cleaner but is 64x64 and greys itself out via UnitGetAvailableRoles in
--- OnLoad -- right for choosing your own roles, wrong for a browse filter. Both
--- also live in the LoadOnDemand addon, while this panel is built on first
--- /lfg and may precede it.
local function BuildRoleCheck(parent, role, checked)
	local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	check.roleField = role.field
	check:SetChecked(checked)
	-- REMEMBERED ON THE BOX, so resetting does not have to know which section a
	-- box came from. The sections do not agree on a default -- roles start
	-- ON, group filters OFF -- so a reset that ticked everything, or unticked
	-- everything, would be right about one section and wrong about another.
	check.defaultChecked = checked

	local icon = check:CreateTexture(nil, "ARTWORK")
	icon:SetAtlas(role.atlas, false)
	icon:SetSize(ROLE_ICON_SIZE, ROLE_ICON_SIZE)
	icon:SetPoint("LEFT", check, "RIGHT", ROLE_BOX_TO_ICON_GAP, 0)
	check.Icon = icon

	-- The template anchors Text LEFT to the checkbox's RIGHT
	-- (CheckButtonTemplates.xml:54-57), which is where the icon now sits. Same
	-- anchor point, so this REPLACES that anchor rather than adding to it.
	check.Text:SetText(role.label)
	check.Text:SetPoint("LEFT", icon, "RIGHT", ROLE_ICON_TO_LABEL_GAP, 0)

	return check
end

--- Where one cell of a section's grid sits, relative to section.Content.
---
--- SHARED BY EVERY ROW OF THE FILTERS TAB (the checkboxes, the group class
--- dropdowns, the Level row, Miscellaneous), which is the
--- whole point of pulling it out: "the cell right of Has healer" has to mean
--- the same thing to all of them, and copies of this arithmetic would drift the
--- first time a gap changed.
local function GridCell(column, rowIndex, columnWidth)
	return (column - 1) * columnWidth,
		-(rowIndex - 1) * (ROLE_ROW_HEIGHT + ROLE_ROW_TO_ROW_GAP)
end

--- Give a section's content and the section itself the height of `rowCount`
--- grid rows, and remember the count so a row added later knows where it goes.
---
--- The content frame is what the next section stacks under, so it is the one
--- that needs a height -- see StackAnchor. Every row, or a section with more
--- than one would have whatever follows it sitting on its last row.
---
--- The section's own height follows. A plain SetHeight, NOT an anchor to the
--- content -- anchoring the section to something that hangs off it is the
--- cycle the client refuses outright.
---
--- GetStringHeight is the title's rendered height
--- (SimpleFontStringAPIDocumentation.lua; SecretWhenAnchoringSecret only, so
--- it is readable here). Measuring beats guessing a line height for
--- GameFontNormalLarge, which is not a number any source states.
local function SizeSection(section, rowCount)
	local contentHeight = rowCount * ROLE_ROW_HEIGHT
		+ (rowCount - 1) * ROLE_ROW_TO_ROW_GAP
	section.Content:SetHeight(contentHeight)
	section.RowCount = rowCount

	-- A collapsed section stays as tall as its title and rule: the content
	-- keeps its height for when it is expanded.
	SetSectionHeight(section)
end

--- A section whose content is one row of role checkboxes, all checked.
---
--- Returns the section and the checks, so the caller names them -- the two
--- sections differ only in their title and their labels, and nothing about
--- building them should know which is which.
local function BuildRoleCheckSection(panel, title, rows, checkedByDefault, columnWidth, collapseKey)
	local section = BuildSection(panel, title, collapseKey)

	local bySet = {}
	local all = {}

	for rowIndex, row in ipairs(rows) do
		for column, role in ipairs(row) do
			local check = BuildRoleCheck(section.Content, role, checkedByDefault)

			-- A GRID: every box at its own cell, so nothing depends on how long
			-- its neighbour's label happens to be. That is what keeps "Has
			-- healer" under "Healer role available", and every class under the
			-- role above it.
			check:SetPoint("TOPLEFT", section.Content, "TOPLEFT",
				GridCell(column, rowIndex, columnWidth))

			bySet[role.set] = bySet[role.set] or {}
			table.insert(bySet[role.set], check)
			table.insert(all, check)
		end
	end

	SizeSection(section, #rows)

	-- What the collapsed section's warning asks (UpdateSectionWarning): every
	-- box at its default. A section that holds more than boxes extends this
	-- (BuildLevelRow, core/filterpanel.lua).
	section.FilterChecks = all
	function section:IsAtDefaults()
		return ChecksAtDefaults(self.FilterChecks)
	end

	return section, bySet
end

-------------------------------------------------------
---------- Title-line links, and named saves
-------------------------------------------------------
-- The gap around a title line's separators, the whisper log's
-- (core/whisperlog.lua, ACTION_LINK_GAP), so the link lines in this addon
-- read alike.
local HEADER_LINK_GAP = 4

--- A text link at the right end of a section's title line.
---
--- THE LOOK OF EVERY TEXT LINK: LFGF.CreateRowLink (core/main.lua),
--- GameFontNormalSmall, white on hover, sized to its words.
---
--- OWNED BY THE SECTION, so it is shown and hidden with it: the tab system
--- already hides a tab's sections (TabSystemOwner.lua:46-51), so a link that
--- belongs to one needs no tab code at all. That is why there is one per
--- section rather than one control re-dressed on every tab switch.
---
--- TOPRIGHT TO TOPRIGHT, never RIGHT. RIGHT is centre-bearing, and a section
--- that holds rows has its vertical centre halfway down them. Dropped by half
--- the difference between the title's height and the link's, so the small text
--- is centred on the large title's line. GetStringHeight is readable here: the
--- title is our own constant string, never a secret.
local function AddHeaderLink(section, label, action)
	local link = LFGF.CreateRowLink(section, label)
	link:SetPoint("TOPRIGHT", section, "TOPRIGHT", 0,
		-(section.Title:GetStringHeight() - link:GetHeight()) / 2)
	link:SetScript("OnClick", function()
		LFGF.PlayClick()
		action()
	end)
	-- Above the section's +/- header, which covers the whole title row, so the
	-- link keeps its own click (RaiseOverHeader, above).
	RaiseOverHeader(section, link)
	section.HeaderLink = link
	return link
end

-- NAMED SAVES ON A TITLE LINE: a dropdown of saved names and a "Save new"
-- link, left of a reset link on the same line. Two features use it, one
-- shape, by the author's decision (2026-11-29):
--
--   Find groups    [My filters v] | Save new filter | Reset filters
--   Raid settings      [My templates v] | Save new template | Reset raid
--
-- My filters' rules, which My templates follows (.claude/rules/my-filters.md,
-- raid-manager.md):
--   * picking a name applies what was saved, through the host's Apply; it
--     prints a chat line, and the dropdown's words never change;
--   * the x on a row deletes at once, with no question, and the menu stays
--     open;
--   * "Save new" saves what the host's Snapshot answers when it is clicked;
--   * a name already saved is OVERWRITTEN: the popup warns in red and Okay
--     stays on, and saving deletes the old entry and saves the new one last;
--   * the names and their limits are the store's (NamedSaves, core/main.lua).
--
-- A KIND describes one feature, once, at its file's scope:
--   popup, menuTag      -- its StaticPopupDialogs key, its menu's tag
--   dropdownLabel       -- the dropdown's fixed words
--   saveLabel           -- the "Save new" link, also the Okay tooltip's title
--   prompt, maxLetters  -- the popup's text and its box's letter limit
--   field               -- where a saved entry keeps its payload
--   List, IsSaved, NameProblem, Save, Delete, CleanName -- its store
--   Reasons             -- { empty, long, full }: functions answering the
--                          words for why Okay is off
--   Overwrite           -- function(shownName): the red warning
--   Saved, Overwritten, Applied, Deleted -- function(shownName): a chat line
-- The words are functions so every _FORMAT key is formatted where the feature
-- names it (locale_spec's rule), and only words holding a %d are formatted.

-- The caret after the dropdown's words: Blizzard's small-dropdown arrow, 12x5
-- (AtlasInfo.lua, interface/common/commondropdown), SAVED_NAMES_CARET_GAP
-- after the words.
local SAVED_NAMES_CARET_ATLAS = "common-dropdown-c-button-hover-arrow"
local SAVED_NAMES_CARET_WIDTH = 12
local SAVED_NAMES_CARET_GAP = 2

--- A name as it is SHOWN, every | doubled (core/main.lua). The saved name stays
--- as typed.
local ShownName = LFGF.ShownName

--- Why Okay is off for what the box holds, or nil when it is on.
local function SavedNameReason(kind, text)
	local problem = kind.NameProblem(text)
	if problem == nil then
		return nil
	end
	return kind.Reasons[problem]()
end

--- Okay follows the name: on only when nothing is wrong with it. Blizzard's
--- own pattern for a popup that needs input (StaticPopup_StandardNonEmptyText-
--- Handler, StaticPopup.lua:146-150), with the store's rule in place of "not
--- empty".
local function UpdateSavedNameOkay(kind, dialog)
	dialog:GetButton1():SetEnabled(SavedNameReason(kind, dialog:GetEditBox():GetText()) == nil)
end

-- THE OVERWRITE WARNING. A name already saved does not turn Okay off: the
-- popup says, in red, that saving will overwrite it (the author's decisions,
-- 2026-11-16, .claude/rules/my-filters.md). It goes on Blizzard's own second
-- line, the popup's SubText, small text ABOVE the box (GameDialog.xml,
-- parentKey="SubText"). Blizzard shows and lays out that line only for a
-- dialog that defines `subText` (GameDialogMixin:SetupText and
-- SetupElementAnchoring, GameDialog.lua), so the dialog below sets one, a
-- blank, and its text is ours from then on.
--
-- THE SPACE IS ALWAYS KEPT, so the popup never changes size while the player
-- types: as many lines as the longest warning any saved name can make,
-- counted when the popup opens, with every state padded to that many lines
-- ("\n " per line). Counting needs the line's real width, which Blizzard's
-- Resize gives it (SubText:SetDesiredWidth, GameDialog.lua), hence a Resize
-- before counting. After a change, Resize again, as Blizzard does after
-- changing a shown dialog's second line (StaticPopup_OnUpdate, StaticPopup.lua).
--
-- TAINT: nothing new. StaticPopup_Show runs from our click, so Blizzard's Init
-- and Resize already run in our call for this popup; Blizzard's SetupText puts
-- the line right for the next dialog in the frame (its own text, or hidden).
-- Nothing is written onto Blizzard's frame: what we remember about it is kept
-- in weak tables of ours, and on the kind, which is ours.
local warningLines = setmetatable({}, { __mode = "k" })   -- dialog -> lines kept
local shownWarning = setmetatable({}, { __mode = "k" })   -- dialog -> the text last shown

--- Red, Blizzard's error colour, generated at load from the client's colour
--- table; plain text if it is ever missing.
local function Red(text)
	if RED_FONT_COLOR then
		return RED_FONT_COLOR:WrapTextInColorCode(text)
	end
	return text
end

--- The warning for overwriting the entry saved as `name` (trimmed already).
local function WarningFor(kind, name)
	return Red(kind.Overwrite(ShownName(name)))
end

--- The warning for what the box holds, or nil when nothing has that name.
local function OverwriteWarning(kind, text)
	if not kind.IsSaved(text) then
		return nil
	end
	return WarningFor(kind, kind.CleanName(text))
end

--- How many lines `text` takes on `line`. GetNumLines is
--- SecretWhenAnchoringSecret (SimpleFontStringAPIDocumentation.lua); our own
--- text never is, but an unreadable answer counts as one line.
local function LinesOf(line, text)
	line:SetText(text)
	local lines = LFGF.ReadableNumbers(line:GetNumLines())
	return math.max(lines or 1, 1)
end

--- Count the lines to keep: the longest warning any saved name can make.
local function ReserveWarningLines(kind, dialog)
	local most = 1
	for _, entry in ipairs(kind.List()) do
		most = math.max(most, LinesOf(dialog.SubText, WarningFor(kind, entry.name)))
	end
	warningLines[dialog] = most
end

--- The warning for what the box holds, or the kept space blank, padded to the
--- kept lines. Resize only when the line changed.
local function UpdateOverwriteWarning(kind, dialog)
	local line = dialog.SubText
	local warning = OverwriteWarning(kind, dialog:GetEditBox():GetText())
	local text, used = " ", 1
	if warning then
		text, used = warning, LinesOf(line, warning)
	end
	text = text .. string.rep("\n ", (warningLines[dialog] or 1) - used)
	line:SetText(text)
	if shownWarning[dialog] ~= text then
		shownWarning[dialog] = text
		dialog:Resize()
	end
end

--- Okay and the warning, both following what the box holds.
local function UpdateSavedNamePopup(kind, dialog)
	UpdateSavedNameOkay(kind, dialog)
	UpdateOverwriteWarning(kind, dialog)
end

--- After the list changed under an open popup (a delete from the menu,
--- Blizzard's Defaults): Okay and the warning again. `kind.openPopup` is the
--- popup from its OnShow to its OnHide; cleared on hide, because the frame is
--- one of Blizzard's four and the next dialog shown in it is not ours.
local function RefreshSavedNamePopup(kind)
	if kind.openPopup then
		UpdateSavedNamePopup(kind, kind.openPopup)
	end
end

--- Save what the popup was opened for under the typed name, overwriting an
--- entry of that name. Checked again here, because the list may have changed
--- since the box was last typed in. Returns true to keep the dialog open
--- (StaticPopup_OnClick hides it otherwise, StaticPopup.lua:728-752), so a
--- refused name stays on screen with Okay off and its reason one hover away.
local function SaveFromPopup(kind, dialog, data)
	local name = dialog:GetEditBox():GetText()
	local saved, overwritten = kind.Save(name, data.payload)
	if not saved then
		UpdateSavedNamePopup(kind, dialog)
		return true
	end
	local shown = ShownName(kind.CleanName(name))
	LFGF.Print(overwritten and kind.Overwritten(shown) or kind.Saved(shown))
	data.controls.Update()
	return false
end

--- Define a kind's name popup in Blizzard's shared registry, once, at the
--- feature's file scope. The data -- the controls and the snapshot taken when
--- "Save new" was clicked -- is StaticPopup_Show's FOURTH argument, so OnShow
--- already has it (StaticPopup.lua:309).
---
--- maxLetters IS REQUIRED, not decoration: the edit box belongs to the reused
--- frame and keeps the last dialog's limit unless this one sets its own
--- (GameDialog.lua:248-251).
---
--- Enter saves only a name Okay would accept, as Blizzard's own name-entry
--- popup does (GENERIC_INPUT_BOX, GameDialogDefs.lua:226-233). Theirs asks the
--- button; here SaveFromPopup checks the very rule the button follows, so a
--- second check would be the same question twice.
---
--- THE OKAY TOOLTIP is the shared one (LFGF.HookPopupOkayTooltip, core/main.lua),
--- titled with the "Save new" link's words.
local function DefineSavedNamesPopup(kind)
	local function Reason(text)
		return SavedNameReason(kind, text)
	end
	StaticPopupDialogs[kind.popup] = {
		text = kind.prompt,
		-- A blank: Blizzard then shows and lays out its second line, which
		-- holds the overwrite warning (above).
		subText = " ",
		button1 = L.OKAY,
		button2 = L.CANCEL,
		hasEditBox = 1,
		maxLetters = kind.maxLetters,
		OnShow = function(dialog)
			kind.openPopup = dialog
			LFGF.HookPopupOkayTooltip(dialog, kind.saveLabel, Reason)
			dialog:Resize()   -- gives the second line its width before counting
			ReserveWarningLines(kind, dialog)
			shownWarning[dialog] = nil
			dialog:GetEditBox():SetText("")
			dialog:GetEditBox():SetFocus()
			UpdateSavedNamePopup(kind, dialog)
		end,
		OnHide = function(dialog)
			LFGF.RestorePopupOkay(dialog)
			warningLines[dialog], shownWarning[dialog] = nil, nil
			if kind.openPopup == dialog then
				kind.openPopup = nil
			end
		end,
		OnAccept = function(dialog, data)
			return SaveFromPopup(kind, dialog, data)
		end,
		EditBoxOnTextChanged = function(editBox)
			UpdateSavedNamePopup(kind, editBox:GetParent())
		end,
		EditBoxOnEnterPressed = function(editBox, data)
			local dialog = editBox:GetParent()
			if not SaveFromPopup(kind, dialog, data) then
				dialog:Hide()
			end
		end,
		EditBoxOnEscapePressed = StaticPopup_StandardEditBoxOnEscapePressed,
		hideOnEscape = 1,
		timeout = 0,
		whileDead = 1,
	}
end

--- A name was picked: hand the host what was saved under it, and say so. The
--- host's Apply decides what applying means (My filters fills the boxes and
--- saves them as the current filters; My templates hands every part its
--- value). No search, and nothing else.
local function ApplySavedName(kind, controls, name)
	for _, entry in ipairs(kind.List()) do
		if entry.name == name then
			controls.Apply(entry[kind.field])
			LFGF.Print(kind.Applied(ShownName(name)))
			return
		end
	end
end

--- The x on a row: delete at once, no question. The menu stays OPEN and is
--- rebuilt without the row -- GenerateMenu on an open dropdown hands the menu
--- its new description without closing it (DropdownButton.lua:195-200). With
--- nothing left, the menu closes and the dropdown goes.
local function DeleteSavedName(kind, controls, name)
	if not kind.Delete(name) then
		return
	end
	LFGF.Print(kind.Deleted(ShownName(name)))
	RefreshSavedNamePopup(kind)
	local dropdown = controls.Dropdown
	if #kind.List() == 0 then
		dropdown:CloseMenu()
	elseif dropdown:IsMenuOpen() then
		dropdown:GenerateMenu()
	end
	controls.Update()
end

--- The menu: one row per saved name, in save order. A row is a plain button,
--- not a radio -- nothing is ever "selected", and the dropdown's words never
--- change. A button's nil response closes the menu (Menu.lua:2296).
---
--- THE x IS BLIZZARD'S, the recipe of their Cooldown Viewer layout menu
--- (CooldownViewerSettings.lua:1149-1165): an initializer attaches
--- MenuTemplates' auto-hide cancel button, shown while the row is hovered,
--- with DELETE as its tooltip. It takes the GEAR's anchor, RIGHT to the row's
--- RIGHT (MenuVariants.lua:9): the cancel anchor hangs it LEFT of whatever it
--- is given -- the gear, in Blizzard's rows -- which here would be outside the
--- menu. The menu sizes each row to everything attached to it
--- (MeasureExtents, Menu.lua:988-1050), so the x gets room of its own.
local function SetupSavedNamesMenu(kind, controls)
	controls.Dropdown:SetupMenu(function(_, rootDescription)
		rootDescription:SetTag(kind.menuTag)
		for _, entry in ipairs(kind.List()) do
			local name = entry.name
			local row = rootDescription:CreateButton(ShownName(name), function()
				ApplySavedName(kind, controls, name)
			end)
			row:AddInitializer(function(button)
				local delete = MenuTemplates.AttachAutoHideCancelButton(button)
				MenuTemplates.SetUtilityButtonTooltipText(delete, L.DELETE)
				MenuTemplates.SetUtilityButtonAnchor(delete, MenuVariants.GearButtonAnchor, button)
				MenuTemplates.SetUtilityButtonClickHandler(delete, function()
					DeleteSavedName(kind, controls, name)
				end)
			end)
		end
	end)
end

--- The dropdown, the "Save new" link and their separators, on `section`'s
--- title line, chained right to left off `rightOf` (the reset link): each
--- hangs its RIGHT off the LEFT of the one after it, y 0, so the row is one
--- anchor chain and rounds as one (patterns-ui.md, "Controls In One Row Share
--- One Anchor Chain"). All are children of `section`, so the tab system shows
--- and hides them with it (TabSystemOwner.lua:46-51), and all are lifted over
--- its +/- header so each keeps its own click.
---
--- `Snapshot()` answers what "Save new" saves, read when the link is clicked;
--- `Apply(payload)` applies a picked entry's payload.
---
--- Returns the controls: Dropdown, SaveLink, Separators ({ left, right }),
--- Update() (the dropdown and its separator shown only with something saved),
--- and Forgotten() (after the kind's store was forgotten: close the menu,
--- Update, and bring an open popup up to date). The caller listens for its own
--- "forgotten" event and calls Forgotten, so each listener keeps its owner.
local function BuildSavedNames(section, rightOf, kind, Snapshot, Apply)
	local controls = { Apply = Apply }

	local function Separator(rightOfFrame)
		local separator = section:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
		separator:SetText(LFGF.SEPARATOR)
		separator:SetPoint("RIGHT", rightOfFrame, "LEFT", -HEADER_LINK_GAP, 0)
		return separator
	end

	local rightSeparator = Separator(rightOf)

	local save = LFGF.CreateRowLink(section, kind.saveLabel)
	save:SetPoint("RIGHT", rightSeparator, "LEFT", -HEADER_LINK_GAP, 0)
	save:SetScript("OnClick", function()
		LFGF.PlayClick()
		-- What the host holds NOW: a change while the popup is open does not
		-- change what this click saves.
		StaticPopup_Show(kind.popup, nil, nil, { controls = controls, payload = Snapshot() })
	end)
	-- Never off, not even when full: a name already saved overwrites, which
	-- adds none (the author's decision). A new name when full is refused by the
	-- popup's Okay, which says why.
	RaiseOverHeader(section, save)

	local leftSeparator = Separator(save)

	-- THE WORDS AND BLIZZARD'S DROPDOWN CARET, the author's choice (2026-10-01,
	-- after an in-game preview of eleven arrows), for My filters first. The
	-- caret is the arrow Blizzard's own small dropdown shows
	-- (WowStyle2DropdownTemplate, MenuTemplates.xml:28).
	--
	-- ONE DropdownButton WITH NO TEMPLATE holds both, sized to them, the way
	-- Blizzard builds the Minimap tracking button (Mainline/MinimapTrackingButton.xml:3).
	-- The intrinsic brings the menu and opens it on mouse down
	-- (DropdownButton.lua:100-106); the words are inside the button, so they
	-- are as clickable as the caret with no hit-rect trick. Like a link, it is
	-- exactly as wide as what it shows and a link's height, and the words turn
	-- white on hover. HookScript, not SetScript: the intrinsic's own scripts
	-- must stay.
	local dropdown = CreateFrame("DropdownButton", nil, section)
	dropdown:SetPoint("RIGHT", leftSeparator, "LEFT", -HEADER_LINK_GAP, 0)

	local label = dropdown:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	label:SetText(kind.dropdownLabel)
	label:SetPoint("LEFT", dropdown, "LEFT", 0, 0)
	dropdown.Label = label

	local caret = dropdown:CreateTexture(nil, "OVERLAY")
	caret:SetAtlas(SAVED_NAMES_CARET_ATLAS, TextureKitConstants.UseAtlasSize)
	caret:SetPoint("RIGHT", dropdown, "RIGHT", 0, 0)
	dropdown.Arrow = caret

	dropdown:SetSize(label:GetStringWidth() + SAVED_NAMES_CARET_GAP + SAVED_NAMES_CARET_WIDTH,
		save:GetHeight())

	dropdown:HookScript("OnEnter", function(self)
		self.Label:SetFontObject(GameFontHighlightSmall)
	end)
	dropdown:HookScript("OnLeave", function(self)
		self.Label:SetFontObject(GameFontNormalSmall)
	end)
	-- Its menu opens on mouse DOWN, and the header under it must not see that
	-- press either: lifted like the links.
	RaiseOverHeader(section, dropdown)

	controls.Dropdown = dropdown
	controls.SaveLink = save
	controls.Separators = { leftSeparator, rightSeparator }

	function controls.Update()
		local count = #kind.List()
		dropdown:SetShown(count > 0)
		leftSeparator:SetShown(count > 0)
	end

	function controls.Forgotten()
		dropdown:CloseMenu()
		controls.Update()
		RefreshSavedNamePopup(kind)
	end

	SetupSavedNamesMenu(kind, controls)
	controls.Update()
	return controls
end

-------------------------------------------------------
---------- Class dropdowns
-------------------------------------------------------
-- What the Groups section's two class dropdowns share
-- (core/filterpanel_groupclasses.lua).

-- The template's text runs from 8 in to the left of its 27-wide arrow, which
-- sits 1 past the right edge (Mainline/MenuTemplates.xml:14-24): 34 of a
-- WowStyle1DropdownTemplate's width is never text. For the panel's width
-- measure (MeasureLayout, core/filterpanel.lua).
local DROPDOWN_TEXT_INSETS = 34

-- The class icon written into each menu row's text, the size Blizzard gives an
-- icon on a menu row (WorldMapBountyBoard.lua:668, RaidFinder.lua:261).
local MENU_ICON_SIZE = 16

--- A class's menu row: its icon, then its name, written into the row's own
--- text as Blizzard's menus write an icon (Blizzard_GuildControlUI.lua:74-75,
--- WorldMapBountyBoard.lua:668-671). The same name in all three menus. A class
--- with no icon is its name alone.
local function ClassMenuText(classFilename)
	local name = L["CLASS_" .. classFilename]
	local atlas = LFGF.ClassIconAtlas(classFilename)
	if atlas then
		return CreateAtlasMarkup(atlas, MENU_ICON_SIZE, MENU_ICON_SIZE) .. " " .. name
	end
	return name
end

--- `classes` (a list of class files) named by `NameOf` and joined "A, B or C"
--- with the language's own `separator` and `lastSeparator`; each name in its
--- class colour when `coloured`, plain where it has none. "" for no class.
local function JoinClassNames(classes, NameOf, separator, lastSeparator, coloured)
	local names = {}
	for index, classFilename in ipairs(classes) do
		local name = NameOf(classFilename)
		local color = coloured and LFGF.ClassColor(classFilename)
		names[index] = color and color:WrapTextInColorCode(name) or name
	end
	if #names <= 1 then
		return names[1] or ""
	end
	return table.concat(names, separator, 1, #names - 1) .. lastSeparator .. names[#names]
end

-- Published as one table, read by the filter panel's files: only what another
-- file reads. The rest
-- (BuildRoleCheck, ChecksAtDefaults, the +/- atlases, the warning file, the
-- row gap) stays local until a second file needs it.
Shared.ROW_PADDING = ROW_PADDING
Shared.SECTION_TOP_GAP = SECTION_TOP_GAP
Shared.SECTION_TITLE_TO_RULE_GAP = SECTION_TITLE_TO_RULE_GAP
Shared.SECTION_RULE_HEIGHT = SECTION_RULE_HEIGHT
Shared.SECTION_RULE_TO_CONTENT_GAP = SECTION_RULE_TO_CONTENT_GAP
Shared.ROLE_ROW_HEIGHT = ROLE_ROW_HEIGHT
Shared.ROLE_ICON_SIZE = ROLE_ICON_SIZE
Shared.ROLE_BOX_TO_ICON_GAP = ROLE_BOX_TO_ICON_GAP
Shared.ROLE_ICON_TO_LABEL_GAP = ROLE_ICON_TO_LABEL_GAP
Shared.COLLAPSE_ICON_WIDTH = COLLAPSE_ICON_WIDTH
Shared.COLLAPSE_ICON_TO_TITLE_GAP = COLLAPSE_ICON_TO_TITLE_GAP
Shared.WARNING_ICON_SIZE = WARNING_ICON_SIZE
-- Compact mode's warning uses the same icon (core/window.lua).
Shared.WARNING_ICON_FILE = WARNING_ICON_FILE
Shared.TITLE_TO_WARNING_GAP = TITLE_TO_WARNING_GAP
Shared.ROW_LABEL_INSET_X = ROW_LABEL_INSET_X
Shared.ROW_LABEL_TO_CONTROL_GAP = ROW_LABEL_TO_CONTROL_GAP

Shared.BuildSection = BuildSection
Shared.SizeSection = SizeSection
Shared.GridCell = GridCell
Shared.BuildRoleCheckSection = BuildRoleCheckSection
Shared.SetSectionCollapsed = SetSectionCollapsed
Shared.RaiseOverHeader = RaiseOverHeader
Shared.UpdateSectionWarning = UpdateSectionWarning

-- The title-line links and named saves: core/filterpanel.lua (Reset filters,
-- My filters) and core/raidmanager.lua (Reset raid, My templates). The gap and
-- the caret's room are read by the panel's width measure (MeasureLayout).
Shared.HEADER_LINK_GAP = HEADER_LINK_GAP
Shared.SAVED_NAMES_CARET_GAP = SAVED_NAMES_CARET_GAP
Shared.SAVED_NAMES_CARET_WIDTH = SAVED_NAMES_CARET_WIDTH
Shared.AddHeaderLink = AddHeaderLink
Shared.DefineSavedNamesPopup = DefineSavedNamesPopup
Shared.BuildSavedNames = BuildSavedNames

-- The class dropdowns: core/filterpanel_groupclasses.lua, and MeasureLayout
-- for the insets.
Shared.DROPDOWN_TEXT_INSETS = DROPDOWN_TEXT_INSETS
Shared.ClassMenuText = ClassMenuText
Shared.JoinClassNames = JoinClassNames
