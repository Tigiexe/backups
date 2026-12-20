-- LFGForever -- core/raidmanager_config.lua
--
-- The Raid settings section's content: the raid's size and loot rules, no
-- layout of the tab's own. One row of four checkboxes packed to the left,
-- MS>OS first, and under them a form with one label column, its rows shown
-- while their rule is ticked, the author's decisions (2026-11-30):
--
--   [x] MS>OS  [x] Soft reserve  [x] Hard reserve  [x] Loot council
--   Raid size            [Auto v]
--   Reserves per player  [2 v]
--   Soft reserve link    [Paste the raid's soft reserve link             ]
--   Hard reserved items  [Item names, separated by commas                ]
--   Loot council rules   [Type the loot council's rules                  ]
--   Auto-response        [Need %wanted%. Loot: %loot_rules%      ] ? [Copy]
--
-- RAID SIZE is the first row, always shown (the author, 2026-12-01): Auto,
-- the size of your Group Finder listing (your last listing's once it has
-- ended, 5 if you never listed), or 5, 10, 20 or 40 chosen, which sizes the
-- Raid groups grid (LFGF.RaidGridSize, core/raidmanager_placement.lua); a new
-- size places everyone again. Kept in the loot rules record, so a template
-- carries it; not a checkbox, so the collapsed warning ignores it.
--
-- THE AUTO-RESPONSE is the last row, always shown (decisions N1-N20, AR24): a
-- text with placeholders the "?" lists, filled in by core/raidmanager_text.lua,
-- shown filled in when the mouse is on the box, and handed over filled in by
-- Copy, in a popup to copy from with Ctrl+C (an addon cannot write the
-- clipboard). While Raid manager: ON, it is whispered back to whoever
-- whispers you (core/raidautorespond.lua). Its hover also says it is added to
-- invites: the + button's invite whisper gets the loot rules instead, not
-- this message, and the hover was kept as it is by the author's choice
-- (decision IW4).
--
-- LFGF.BuildRaidConfig(manager, section, width) fills the section's content and
-- gives it its height; the Raid manager (core/raidmanager.lua) calls it once,
-- when the tab is built, and lays the tab out again whenever a row comes or
-- goes. A row hidden by unticking keeps its text for the next time.
--
-- THE RECORD IS core/raidlootrules.lua's, with no UI: saved for this
-- character, read fresh (LFGF.RaidLootRules) and written field by field
-- (LFGF.SetRaidLootRule) on every change. ONE PART OF A TEMPLATE ("lootRules"
-- in LFGF.RAID_TEMPLATE_PARTS, the author's rule for every control of the
-- Raid manager), so My templates saves it, a picked template restores it,
-- and Reset raid and Blizzard's Defaults put it back.
--
-- COLLAPSED, IT STILL APPLIES: while a checkbox is off its default, the
-- section's header shows the warning triangle the Filters tab's sections show
-- (Shared.UpdateSectionWarning), in its own words (decision W2).
--
-- THE SAME FOR EVERY PLAYER, leader or not (the author, 2026-12-01): nothing
-- here is ever greyed out.
-- .claude/rules/raid-manager-loot-rules.md
local _, LFGF = ...
-- Every word this file shows, from core/locale.lua (loaded first).
local L = LFGF.L
-- The Filters tab's grid, from core/filterpanel_shared.lua (loaded before).
local Shared = LFGF.FilterShared

-- The template part: never renamed, it is a key in every saved template.
local PART_KEY = "lootRules"

-- The boxes' limit: the addon's message boxes' 200 letters (decisions L7,
-- LC4); the Auto-response's, a chat line's 255 (decision N11).
local TEXT_MAX_LETTERS = 200
local NOTE_MAX_LETTERS = LFGF.RAID_NOTE_MAX_BYTES
-- The Auto-response's "?": the settings page's message rows' 20 square
-- (core/settings.xml, Help), 4 after the box and 4 before Copy.
local HELP_SIZE = 20
local HELP_GAP = 4
-- Copy: Blizzard's red button fitted to its word with Role Check's padding
-- (core/filterpanel.lua, ROLE_CHECK_LABEL_PADDING), 22 tall, the height of
-- Blizzard's own Role Check button on its camelot Create Listing tab
-- (Mainline/Blizzard_LFGVanilla_Listing.xml:414).
local COPY_LABEL_PADDING = 16
local COPY_HEIGHT = 22
local COPY_POPUP = "LFGFOREVER_COPY_AUTO_MESSAGE"

-- A grid row (Shared.ROLE_ROW_HEIGHT, the checkbox's 32) per line, the
-- Filters tab's rows, so the section sizes itself with Shared.SizeSection.
local ROW_HEIGHT = Shared.ROLE_ROW_HEIGHT
local LABEL_INSET_X = Shared.ROW_LABEL_INSET_X
local LABEL_TO_CONTROL_GAP = Shared.ROW_LABEL_TO_CONTROL_GAP
-- Every word of the section in the normal gold font, the checkboxes' too: one
-- size, the one the author found easy to read (decision LB2). Set by name, as
-- Blizzard's own menus do (MenuTemplates.lua:403).
local LABEL_FONT = "GameFontNormal"
-- Blizzard's checkbox is 32 square (CheckButtonTemplates.xml:51).
local CHECK_SIZE = 32
-- Between a checkbox's words and the next checkbox: packed to the left, not a
-- quarter of the width each (decision LB1).
local CHECK_TO_CHECK_GAP = 16
-- A checkbox's words start 2 inside its right edge
-- (CheckButtonTemplates.xml:54-57), so its click area grows by their width
-- less those 2 to take a click on them (decision LB3).
local CHECK_TEXT_OVERLAP = 2
-- The count dropdown: wide enough for "10" beside the template's 34 of art
-- that is never text (Mainline/MenuTemplates.xml:14-24). Its art draws about
-- 4 left of the frame, as the group class dropdown's does in its cell
-- (filterpanel_groupclasses.lua, decision 18), so it starts 4 into the
-- control column, its edge on the column.
local COUNT_DROPDOWN_WIDTH = 56
local COUNT_DROPDOWN_ART_INSET = 4
-- The Raid size dropdown: wide enough for "Auto" and its translations beside
-- the same 34 of art.
local SIZE_DROPDOWN_WIDTH = 80
-- The Auto radio's data: no size chosen (nil in the record).
local SIZE_AUTO = 0
-- Blizzard's input box draws its left border 5 left of the box
-- (InputBoxTemplates.xml, InputBoxVisualTemplate's Left at x -5); 5 into the
-- control column put that border about 2 left of the dropdown's edge in the
-- client, so a box starts 7 in (by eye, the author's look, decision LB7).
-- Its right border is inside.
local BOX_ART_INSET = 7
-- The border art's own height (InputBoxVisualTemplate, 20).
local BOX_HEIGHT = 20

-------------------------------------------------------
---------- Showing the record
-------------------------------------------------------
--- Set a box's text and its placeholder to match. The client's SetText also
--- fires OnTextChanged, whose Blizzard handler does the same, and our hook
--- saves nothing for it (not the player's typing).
local function SetBoxText(box, text)
	box:SetText(text)
	box.Instructions:SetShown(text == "")
end

--- Show the shown rows, each at the next grid row under the checkboxes, give
--- the section their height, and lay the tab out again.
local function LayOutRows(config)
	local rules = LFGF.RaidLootRules()
	local rowIndex = 1
	for _, row in ipairs(config.Rows) do
		-- A row with no rule (the Auto-response) is always shown.
		local shown = row.ruleKey == nil or rules[row.ruleKey] == true
		row:SetShown(shown)
		if shown then
			rowIndex = rowIndex + 1
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", config.section.Content, "TOPLEFT",
				Shared.GridCell(1, rowIndex, config.width))
		end
	end
	Shared.SizeSection(config.section, rowIndex)
	config.manager.ScrollChild:LayOutSections()
	-- Every change of a tick comes through here (a click, the restore, a
	-- template, Reset raid, Defaults), so the warning follows them all.
	Shared.UpdateSectionWarning(config.section)
end

--- The Raid size dropdown's text: the chosen size, or Auto.
local function SizeText(size)
	return size and tostring(size) or L.RAID_SIZE_AUTO
end

--- Everything the record says: the size, the ticks, the count, the boxes,
--- the rows.
local function Show(config)
	local rules = LFGF.RaidLootRules()
	config.SizeDropdown:OverrideText(SizeText(rules.raidSize))
	config.SoftReserveCheck:SetChecked(rules.softReserve)
	config.HardReserveCheck:SetChecked(rules.hardReserve)
	config.MsOsCheck:SetChecked(rules.msos)
	config.LootCouncilCheck:SetChecked(rules.lootCouncil)
	config.CountDropdown:OverrideText(tostring(rules.softReserveCount))
	SetBoxText(config.LinkBox, rules.softReserveLink)
	SetBoxText(config.ItemsBox, rules.hardReserveItems)
	SetBoxText(config.CouncilBox, rules.lootCouncilRules)
	SetBoxText(config.NoteBox, rules.note)
	LayOutRows(config)
end

-------------------------------------------------------
---------- Building it
-------------------------------------------------------
--- One of Blizzard's checkboxes in the content's first grid row: at its left
--- for the first, else `after` (the checkbox before it) plus the gap. Its
--- words in the normal font, and a click on them ticks it too. The engine has
--- already toggled it when OnClick runs, so the record takes its state. Its
--- tooltip: its label in white and the author's line in gold
--- (LFGF.ShowTooltip).
local function BuildCheck(config, after, ruleKey, label, tooltip)
	local content = config.section.Content
	local check = CreateFrame("CheckButton", nil, content, "UICheckButtonTemplate")
	if after then
		check:SetPoint("LEFT", after.Text, "RIGHT", CHECK_TO_CHECK_GAP, 0)
	else
		check:SetPoint("TOPLEFT", content, "TOPLEFT", Shared.GridCell(1, 1, config.width))
	end
	check.Text:SetFontObject(LABEL_FONT)
	check.Text:SetText(label)
	-- Our own words, never a secret, measured once.
	check:SetHitRectInsets(0, -(check.Text:GetStringWidth() - CHECK_TEXT_OVERLAP), 0, 0)
	check:SetScript("OnEnter", function(self)
		LFGF.ShowTooltip(self, label, tooltip)
	end)
	check:SetScript("OnLeave", GameTooltip_Hide)
	check:SetScript("OnClick", function(self)
		LFGF.SetRaidLootRule(ruleKey, self:GetChecked() == true)
		LayOutRows(config)
	end)
	return check
end

--- A row of the form, as wide as the content and a grid row tall, shown
--- while `ruleKey` is ticked, always with none (LayOutRows places it), its
--- label at the left.
--- The control goes in later, once the column is measured (PlaceControls).
local function BuildRow(config, ruleKey, text)
	local row = CreateFrame("Frame", nil, config.section.Content)
	row:SetSize(config.width, ROW_HEIGHT)
	row.ruleKey = ruleKey
	row:Hide()
	table.insert(config.Rows, row)

	local label = row:CreateFontString(nil, "ARTWORK", LABEL_FONT)
	label:SetPoint("LEFT", row, "LEFT", LABEL_INSET_X, 0)
	label:SetText(text)
	return row, label
end

--- Blizzard's input box with a grey placeholder (InputBoxInstructionsTemplate,
--- InputBoxTemplates.xml:180-205), placed with the column (PlaceControls). Its
--- placeholder drops the template's 16
--- indent, as Blizzard's own LFG edit box does (LFGEditBoxMixin:OnLoad,
--- Blizzard_GroupFinder/Mainline/LFGList.lua), so it sits where typed text
--- starts. What the player types is saved as typed, hooked so Blizzard's own
--- handler still shows the placeholder; Enter lets go, Escape already does
--- (the template's).
local function BuildBox(row, placeholder, textKey)
	local box = CreateFrame("EditBox", nil, row, "InputBoxInstructionsTemplate")
	box:SetAutoFocus(false)
	box:SetMaxLetters(TEXT_MAX_LETTERS)
	box:SetHeight(BOX_HEIGHT)
	box.Instructions:ClearAllPoints()
	box.Instructions:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
	box.Instructions:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
	box.Instructions:SetText(placeholder)
	box:HookScript("OnTextChanged", function(self, userInput)
		if userInput then
			LFGF.SetRaidLootRule(textKey, self:GetText())
		end
	end)
	box:SetScript("OnEnterPressed", function(self)
		self:ClearFocus()
	end)
	return box
end

--- The Raid size dropdown's tooltip: its name, what it does, and where Auto
--- takes the size from. It names no size and reads nothing of the listing
--- (decision S7). Handed to Blizzard's SetTooltip, which shows it on hover
--- (DropdownSelectionTextMixin, MenuTemplates.lua:875-897).
local function SizeTooltip(tooltip)
	GameTooltip_SetTitle(tooltip, L.RAID_SIZE)
	GameTooltip_AddNormalLine(tooltip, L.RAID_SIZE_TOOLTIP, true)
	GameTooltip_AddNormalLine(tooltip, L.RAID_SIZE_AUTO_TOOLTIP, true)
end

--- The Raid size row, the form's first, always shown: "Raid size" and a
--- dropdown of Auto, 5, 10, 20 and 40 (radios). A pick is saved for this
--- character and sizes the grid at once (LFGF.SetRaidSize); a new size
--- places everyone again (R1).
local function BuildSizeRow(config)
	local row, label = BuildRow(config, nil, L.RAID_SIZE)
	config.SizeRow, config.SizeLabel = row, label

	local dropdown = CreateFrame("DropdownButton", nil, row, "WowStyle1DropdownTemplate")
	dropdown:SetWidth(SIZE_DROPDOWN_WIDTH)
	local function IsSize(size)
		return (LFGF.RaidLootRules().raidSize or SIZE_AUTO) == size
	end
	local function SetSize(size)
		local chosen = size ~= SIZE_AUTO and size or nil
		LFGF.SetRaidSize(chosen)
		dropdown:OverrideText(SizeText(chosen))
	end
	dropdown:SetupMenu(function(_, rootDescription)
		rootDescription:CreateRadio(L.RAID_SIZE_AUTO, IsSize, SetSize, SIZE_AUTO)
		for _, size in ipairs(LFGF.RAID_SIZES) do
			rootDescription:CreateRadio(tostring(size), IsSize, SetSize, size)
		end
	end)
	dropdown:SetTooltip(SizeTooltip)
	config.SizeDropdown = dropdown
end

--- The Soft reserve rows: "Reserves per player" and the count dropdown (1 to
--- 10, radios), then "Soft reserve link" and the link box.
local function BuildSoftReserveRows(config)
	local countRow, countLabel = BuildRow(config, "softReserve", L.RAID_SOFT_RESERVES)
	config.CountRow, config.CountLabel = countRow, countLabel

	local dropdown = CreateFrame("DropdownButton", nil, countRow, "WowStyle1DropdownTemplate")
	dropdown:SetWidth(COUNT_DROPDOWN_WIDTH)
	local function IsCount(count)
		return LFGF.RaidLootRules().softReserveCount == count
	end
	local function SetCount(count)
		LFGF.SetRaidLootRule("softReserveCount", count)
		dropdown:OverrideText(tostring(count))
	end
	dropdown:SetupMenu(function(_, rootDescription)
		for count = 1, LFGF.RAID_SOFT_RESERVE_COUNT_MAX do
			rootDescription:CreateRadio(tostring(count), IsCount, SetCount, count)
		end
	end)
	config.CountDropdown = dropdown

	local linkRow, linkLabel = BuildRow(config, "softReserve", L.RAID_SOFT_RESERVE_LINK)
	config.LinkRow, config.LinkLabel = linkRow, linkLabel
	config.LinkBox = BuildBox(linkRow, L.RAID_SOFT_RESERVE_LINK_PLACEHOLDER,
		"softReserveLink")
end

--- The Hard reserve row: "Hard reserved items" and the items box.
local function BuildHardReserveRow(config)
	local row, label = BuildRow(config, "hardReserve", L.RAID_HARD_RESERVES)
	config.ItemsRow, config.ItemsLabel = row, label
	config.ItemsBox = BuildBox(row, L.RAID_HARD_RESERVE_ITEMS_PLACEHOLDER,
		"hardReserveItems")
end

--- The Loot council row: "Loot council rules" and the rules box, typed
--- (decisions LC2-LC4).
local function BuildLootCouncilRow(config)
	local row, label = BuildRow(config, "lootCouncil", L.RAID_LOOT_COUNCIL_RULES)
	config.CouncilRow, config.CouncilLabel = row, label
	config.CouncilBox = BuildBox(row, L.RAID_LOOT_COUNCIL_PLACEHOLDER,
		"lootCouncilRules")
end

--- The Auto-response's hover, read when the mouse arrives (decisions N1,
--- N14, N18): its name as the title, what it is for in gold, a blank line, then
--- the message filled in for the plan and the rules now, in white and
--- wrapped (GameTooltip_AddColoredLine wraps unless told not to), every |
--- shown as one (LFGF.ShownNote, core/playernotes.lua: an edit box hands a
--- typed | back doubled); then in red, when it is longer than one chat line,
--- that %wanted% was shortened to roles and the count still over (N11).
local function ShowNotePreview(box)
	local rules = LFGF.RaidLootRules()
	local text, shortened, fullLength = LFGF.RaidFillNote(rules.note, rules)
	LFGF.ShowTooltip(box, L.RAID_AUTO_MESSAGE, L.RAID_AUTO_MESSAGE_TOOLTIP)
	GameTooltip_AddBlankLineToTooltip(GameTooltip)
	GameTooltip_AddHighlightLine(GameTooltip, LFGF.ShownNote(text))
	-- RED_FONT_COLOR is made at load from the client's colour table, so no
	-- file assigns it; a plain gold line if it is ever missing.
	local function Warn(line)
		if RED_FONT_COLOR then
			GameTooltip_AddColoredLine(GameTooltip, line, RED_FONT_COLOR, true)
		else
			GameTooltip_AddNormalLine(GameTooltip, line, true)
		end
	end
	if shortened then
		Warn(L.RAID_NOTE_SHORTENED_FORMAT:format(fullLength, "%wanted%"))
	end
	if LFGF.RaidNoteTooLong(text) then
		Warn(L.RAID_NOTE_TOO_LONG_FORMAT:format(#text, LFGF.RAID_NOTE_MAX_BYTES))
	end
	GameTooltip:Show()
end

-- The Auto-response's "?" list: each placeholder and what it becomes,
-- the settings page's look (LFGF.PlaceholderLine). The keywords are code, never translated;
-- the descriptions are read when the list shows.
local function NotePlaceholders()
	return {
		{ "%wanted%", L.RAID_NOTE_HELP_WANTED },
		{ "%loot_rules%", L.RAID_NOTE_HELP_LOOT_RULES },
		{ "%sr_number%", L.RAID_NOTE_HELP_SR_NUMBER },
		{ "%sr_link%", L.RAID_NOTE_HELP_SR_LINK },
		{ "%hr_items%", L.RAID_NOTE_HELP_HR_ITEMS },
	}
end

--- The "?" before Copy: a gold ?, the settings page's (core/settings.xml,
--- Help), that takes the mouse's motion and not its clicks (a plain Frame
--- takes none until asked).
local function BuildNoteHelp(row, copy)
	local help = CreateFrame("Frame", nil, row)
	help:SetSize(HELP_SIZE, HELP_SIZE)
	help:SetPoint("RIGHT", copy, "LEFT", -HELP_GAP, 0)
	help.Text = help:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	help.Text:SetPoint("CENTER")
	help.Text:SetText("?")
	help:SetMouseMotionEnabled(true)
	help:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip_SetTitle(GameTooltip, L.SETTINGS_PLACEHOLDERS_TITLE)
		for _, placeholder in ipairs(NotePlaceholders()) do
			GameTooltip_AddNormalLine(GameTooltip, LFGF.PlaceholderLine(placeholder[1], placeholder[2]))
		end
		GameTooltip:Show()
	end)
	help:SetScript("OnLeave", GameTooltip_Hide)
	return help
end

-- The Copy popup: the filled-in message, selected for Ctrl+C, the way Copy
-- Character Name and Report a bug hand over their text (core/main.lua). An
-- addon cannot write the clipboard: CopyToClipboard is HasRestrictions
-- (OsDocumentation.lua) and was refused from LFG Forever in the client. The
-- limit starts at a chat line's and rises to a longer message's own length.
StaticPopupDialogs[COPY_POPUP] = LFGF.CopyBoxDialog(L.RAID_AUTO_MESSAGE_COPY_POPUP_TEXT, NOTE_MAX_LETTERS)

--- Copy, at the row's right end (decisions N15-N17): Blizzard's red button
--- with a white "Copy" title and a gold line on hover. A click opens the
--- popup with the message filled in as it will be sent, for the plan and the
--- rules at the click: %wanted% as roles once too long (N11). Open to anyone;
--- it works in combat (StaticPopup_Show has no combat check). No click sound: the popup
--- plays its own as it opens (GameDialog.lua:758). Opened again while it
--- shows, Blizzard reuses the dialog, so the newer message replaces the older.
local function BuildCopyButton(row)
	local copy = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
	copy:SetHeight(COPY_HEIGHT)
	copy.fitTextWidthPadding = COPY_LABEL_PADDING
	copy:SetTextToFit(L.RAID_AUTO_MESSAGE_COPY)
	copy:SetPoint("RIGHT", row, "RIGHT", 0, 0)
	-- The template's own OnLeave hides the tooltip (UIPanelButtonTemplate,
	-- Mainline/SharedUIPanelTemplates.xml:315-320; DisabledTooltipButtonMixin,
	-- SharedTooltipTemplates.lua:331-334).
	copy:SetScript("OnEnter", function(self)
		LFGF.ShowTooltip(self, L.RAID_AUTO_MESSAGE_COPY, L.RAID_AUTO_MESSAGE_COPY_TOOLTIP)
	end)
	copy:SetScript("OnClick", function()
		local rules = LFGF.RaidLootRules()
		local text = LFGF.RaidFillNote(rules.note, rules)
		StaticPopup_Show(COPY_POPUP, nil, nil, text)
	end)
	return copy
end

--- The Auto-response row (decisions N1-N20): its label, its box of 255
--- letters with the default message, the "?", Copy, and the box's hover.
--- Hooked, so Blizzard's own hover scripts on the box still run
--- (InputBoxInstructions_OnEnter, InputBoxTemplates.lua:149-161, for a
--- truncated placeholder).
local function BuildNoteRow(config)
	local row, label = BuildRow(config, nil, L.RAID_AUTO_MESSAGE)
	config.NoteRow, config.NoteLabel = row, label
	local box = BuildBox(row, L.RAID_AUTO_MESSAGE_PLACEHOLDER, "note")
	box:SetMaxLetters(NOTE_MAX_LETTERS)
	box:HookScript("OnEnter", function(self)
		ShowNotePreview(self)
	end)
	box:HookScript("OnLeave", GameTooltip_Hide)
	config.NoteBox = box
	config.NoteCopy = BuildCopyButton(row)
	config.NoteHelp = BuildNoteHelp(row, config.NoteCopy)
end

--- Start every control of the form at one column, just after the widest
--- label, so the boxes and the dropdown line up whatever a language pack
--- calls them. Our own words, never a secret.
local function PlaceControls(config)
	local widest = 0
	for _, label in ipairs({ config.SizeLabel, config.CountLabel, config.LinkLabel,
			config.ItemsLabel, config.CouncilLabel, config.NoteLabel }) do
		widest = math.max(widest, label:GetStringWidth())
	end
	local column = LABEL_INSET_X + widest + LABEL_TO_CONTROL_GAP
	config.SizeDropdown:SetPoint("LEFT", config.SizeRow, "LEFT", column + COUNT_DROPDOWN_ART_INSET, 0)
	config.CountDropdown:SetPoint("LEFT", config.CountRow, "LEFT", column + COUNT_DROPDOWN_ART_INSET, 0)
	-- Each box from the column to its row's right end; the
	-- Auto-response's to its "?".
	for _, box in ipairs({ config.LinkBox, config.ItemsBox, config.CouncilBox, config.NoteBox }) do
		local row = box:GetParent()
		box:SetPoint("LEFT", row, "LEFT", column + BOX_ART_INSET, 0)
		if box == config.NoteBox then
			box:SetPoint("RIGHT", config.NoteHelp, "LEFT", -HELP_GAP, 0)
		else
			box:SetPoint("RIGHT", row, "RIGHT", 0, 0)
		end
	end
end

--- Fill `section` (the Raid settings section) of `manager`, `width` wide, with
--- the raid's size and loot rules, restored from what is saved, and give it
--- its height. Returns the content's frame, which holds SizeRow, SizeLabel,
--- SizeDropdown, SoftReserveCheck, HardReserveCheck, MsOsCheck,
--- LootCouncilCheck, CountRow, LinkRow, ItemsRow, CouncilRow, CountLabel, LinkLabel,
--- ItemsLabel, CouncilLabel, CountDropdown, LinkBox, ItemsBox and
--- CouncilBox, and the Auto-response's NoteRow, NoteLabel, NoteBox,
--- NoteHelp and NoteCopy; also
--- manager.LootRules.
function LFGF.BuildRaidConfig(manager, section, width)
	local config = CreateFrame("Frame", nil, section.Content)
	config:SetAllPoints(section.Content)
	config.manager, config.section, config.width = manager, section, width
	config.Rows = {}
	manager.LootRules = config

	-- The section's collapsed warning (decision W2): shown while any checkbox
	-- is off its default, which is all that changes what the raid uses (a
	-- number or a text under an unticked rule is kept, not used). Our own
	-- section frame (Shared.BuildSection), so these are fields of ours.
	section.warningTitle = L.RAID_SETTINGS_COLLAPSED_TITLE
	section.warningText = L.RAID_SETTINGS_COLLAPSED_TOOLTIP
	function section:IsAtDefaults()
		return LFGF.RaidLootRulesAtDefaults(LFGF.RaidLootRules())
	end

	-- MS>OS first (the author's request, decision W1).
	config.MsOsCheck = BuildCheck(config, nil, "msos",
		L.RAID_MS_OS, L.RAID_MS_OS_TOOLTIP)
	config.SoftReserveCheck = BuildCheck(config, config.MsOsCheck, "softReserve",
		L.RAID_SOFT_RESERVE, L.RAID_SOFT_RESERVE_TOOLTIP)
	config.HardReserveCheck = BuildCheck(config, config.SoftReserveCheck, "hardReserve",
		L.RAID_HARD_RESERVE, L.RAID_HARD_RESERVE_TOOLTIP)
	config.LootCouncilCheck = BuildCheck(config, config.HardReserveCheck, "lootCouncil",
		L.RAID_LOOT_COUNCIL, L.RAID_LOOT_COUNCIL_TOOLTIP)
	-- The form's rows in their order: Raid size first, always shown.
	BuildSizeRow(config)
	BuildSoftReserveRows(config)
	BuildHardReserveRow(config)
	BuildLootCouncilRow(config)
	BuildNoteRow(config)
	PlaceControls(config)

	Show(config)
	return config
end

--- How wide the row of checkboxes is, for the filter panel's width measure
--- (MeasureLayout, core/filterpanel.lua), which hands over its own way of
--- measuring a text in a font: each box, its words less the 2 they start
--- inside it, and the gaps. So a language pack's longer words widen the
--- panel instead of running the last checkbox past the section's edge.
function LFGF.RaidLootCheckRowWidth(Width)
	local labels = { L.RAID_MS_OS, L.RAID_SOFT_RESERVE, L.RAID_HARD_RESERVE, L.RAID_LOOT_COUNCIL }
	local width = (#labels - 1) * CHECK_TO_CHECK_GAP
	for _, label in ipairs(labels) do
		width = width + CHECK_SIZE - CHECK_TEXT_OVERLAP + Width(label, LABEL_FONT)
	end
	return width
end

-------------------------------------------------------
---------- The template part
-------------------------------------------------------
-- What a template saves, restores and resets (core/raidmanager.lua,
-- "My templates"): the whole record, a fresh copy. Apply gets nil for Reset
-- raid, for Blizzard's Defaults and for a template saved before this part
-- existed: the defaults, and the saved record forgotten. Anything else came
-- from a file on disk, so LFGF.SetRaidLootRules cleans it.
table.insert(LFGF.RAID_TEMPLATE_PARTS, {
	key = PART_KEY,
	Snapshot = function()
		return LFGF.RaidLootRules()
	end,
	Apply = function(manager, value)
		LFGF.SetRaidLootRules(value)
		Show(manager.LootRules)
	end,
})
