-- LFGForever -- core/raidmanager.lua
--
-- The Raid manager tab's content, where a player plans and manages a raid,
-- the same for everyone, leader or not: the frame and three sections, "Raid
-- controls" (the Raid manager: ON / OFF and Send loot rules buttons, the
-- template controls on its title line), "Raid settings" (the Raid size, the
-- loot rules and the Auto-response) and "Raid groups" (the raid grid).
--
-- A FACTORY, like the filter panel's other files: LFGF.CreateRaidManager
-- returns its frame UNANCHORED. core/filterpanel.lua places it where the
-- Whispers tab's section sits, under the search row, and registers it as the
-- Raid manager tab's one element, so the tab system shows and hides it.
--
-- IT SCROLLS, by the author's decision: the sections will outgrow the tab. The
-- shape is Blizzard's own ScrollFrameTemplate's (ScrollFrame_OnLoad,
-- SecureUIPanelTemplates.lua:1-32): an engine ScrollFrame with one scroll
-- child, and a MinimalScrollBar beside it wired by
-- ScrollUtil.InitScrollFrameWithScrollBar (ScrollUtil.lua:214-269), which hides
-- the bar while everything fits. Not a ScrollBox: that is for lists of rows,
-- and these are free-form sections.
--
-- THE SECTIONS ARE THE FILTERS TAB'S KIND (core/filterpanel_shared.lua): a
-- +/- header, a title and a rule. Expanded until the player collapses one,
-- and the collapse is remembered per character beside the Filters tab's, in
-- the same saved set, under keys of their own. Blizzard's Defaults expands
-- them with the rest. They hold no filters, so they are not the panel's
-- FilterSections. Collapsed, Raid settings and Raid groups show the Filters
-- tab's warning triangle with words of their own, while their loot rules are
-- off their defaults or a player does not fit their cell
-- (core/raidmanager_config.lua, core/raidmanager_grid.lua).
--
-- THE RAID CONTROLS TITLE LINE holds My templates, Save new template and Reset
-- raid (below): every control that keeps a setting adds itself to
-- LFGF.RAID_TEMPLATE_PARTS, so a template saves it and Reset raid resets it.
-- Its body holds two buttons (below): Auto-respond, shown as "Raid manager:
-- ON / OFF" (the switching itself is core/raidautorespond.lua's), and Send
-- loot rules (the sending is core/raidlootrules.lua's). Neither keeps
-- anything, so neither is a template part. Raid settings holds the Raid size,
-- the loot rules and the Auto-response (core/raidmanager_config.lua), Raid
-- groups the grid (core/raidmanager_grid.lua): the two template parts.
-- .claude/rules/raid-manager.md
local _, LFGF = ...
-- Every word this file shows, from core/locale.lua (loaded first).
local L = LFGF.L
-- The section builders, from core/filterpanel_shared.lua (loaded before).
local Shared = LFGF.FilterShared

local ROW_PADDING = Shared.ROW_PADDING
local SECTION_TOP_GAP = Shared.SECTION_TOP_GAP

-- The bar: Blizzard's MinimalScrollBar, 8 wide (MinimalScrollBar.xml:16), the
-- lists' gap beside what it scrolls (LFGF.CreateScrollList, core/main.lua).
local SCROLL_BAR_WIDTH = 8
local SCROLL_BAR_GAP = LFGF.SCROLL_BAR_GAP
-- What the bar takes off the tab's right side. Published for the panel's
-- width measure (MeasureLayout, core/filterpanel.lua).
local SCROLL_BAR_ROOM = SCROLL_BAR_GAP + SCROLL_BAR_WIDTH
LFGF.RAID_MANAGER_SCROLL_BAR_ROOM = SCROLL_BAR_ROOM

-- What LFGForeverCharDB.collapsedFilterSections saves for each section
-- (core/filterpanel_shared.lua, BuildHeader). Never renamed: the key is the
-- saved state.
local CONTROLS_KEY = "raidControls"
local SETTINGS_KEY = "raidSettings"
local GROUPS_KEY = "raidGroups"

-- An empty section's content is 1 tall, not 0: a frame with a width and no
-- height is not rectangle-valid, nothing anchored to it resolves, and the next
-- section hangs off it (filterpanel_shared.lua, BuildSection).
local EMPTY_CONTENT_HEIGHT = 1

-------------------------------------------------------
---------- My templates and Reset raid
-------------------------------------------------------
-- The Raid controls title line, the author's decisions (2026-11-29; on Raid
-- settings' title line until the author moved them, 2026-11-30):
--
--   Raid controls      [My templates v] | Save new template | Reset raid
--
-- My filters' controls through the shared named saves
-- (Shared.BuildSavedNames, core/filterpanel_shared.lua): a template is saved
-- per account (decision 30), 20 of them in 20 letters, picked from a dropdown
-- whose words never change, deleted with the x on its row. Reset raid ASKS
-- FIRST, the author's one difference from Reset filters (decision 30).
--
-- WHAT A TEMPLATE HOLDS: one value per entry of LFGF.RAID_TEMPLATE_PARTS. Two
-- so far, added at file scope in TOC order and applied in that order:
-- "lootRules" (core/raidmanager_config.lua, the Raid size among them), then
-- "cells" (core/raidmanager_grid.lua, which seats everyone again), so a
-- template's size is set before its cells place anyone. EVERY LATER CONTROL
-- OF THE RAID MANAGER THAT KEEPS A SETTING MUST ADD ITSELF HERE, the author's
-- rule, so Save new template, a picked template and Reset raid all reach it:
--
--   table.insert(LFGF.RAID_TEMPLATE_PARTS, {
--       key = "lootRules",                        -- saved in templates: never renamed
--       Snapshot = function(manager) ... end,     -- what to save now
--       Apply = function(manager, value) ... end, -- show and save `value`;
--   })                                            -- nil means the default
--
-- Apply is handed nil for Reset raid, for Blizzard's Defaults, and for a
-- template saved before the part existed: nil puts the part back to its
-- default. Anything else came from a file on disk, so Apply checks it.
-- .claude/rules/raid-manager.md, "My templates"
LFGF.RAID_TEMPLATE_PARTS = {}

LFGF.RAID_TEMPLATE_POPUP = "LFGFOREVER_SAVE_RAID_TEMPLATE"
LFGF.RESET_RAID_POPUP = "LFGFOREVER_RESET_RAID"

-- My templates as a kind of named saves (Shared.BuildSavedNames describes the
-- fields): My filters' words with "template" for "filter", by the author's
-- decision. The store is core/main.lua's, looked up when called.
local MY_TEMPLATES = {
	popup = LFGF.RAID_TEMPLATE_POPUP,
	menuTag = "MENU_LFGF_MY_TEMPLATES",
	dropdownLabel = L.MY_TEMPLATES,
	saveLabel = L.SAVE_NEW_TEMPLATE,
	prompt = L.RAID_TEMPLATE_PROMPT,
	maxLetters = LFGF.RAID_TEMPLATE_NAME_MAX_LETTERS,
	field = "parts",
	List = function() return LFGF.RaidTemplates() end,
	IsSaved = function(name) return LFGF.IsRaidTemplateSaved(name) end,
	NameProblem = function(name) return LFGF.RaidTemplateNameProblem(name) end,
	Save = function(name, parts) return LFGF.SaveRaidTemplate(name, parts) end,
	Delete = function(name) return LFGF.DeleteRaidTemplate(name) end,
	CleanName = function(name) return LFGF.CleanRaidTemplateName(name) end,
	Reasons = {
		empty = function() return L.RAID_TEMPLATE_EMPTY end,
		long = function()
			return L.RAID_TEMPLATE_TOO_LONG_FORMAT:format(LFGF.RAID_TEMPLATE_NAME_MAX_LETTERS)
		end,
		full = function() return L.RAID_TEMPLATES_FULL_FORMAT:format(LFGF.RAID_TEMPLATES_MAX) end,
	},
	Overwrite = function(shown) return L.RAID_TEMPLATE_OVERWRITE_WARNING_FORMAT:format(shown) end,
	Saved = function(shown) return L.RAID_TEMPLATE_SAVED_FORMAT:format(shown) end,
	Overwritten = function(shown) return L.RAID_TEMPLATE_OVERWRITTEN_FORMAT:format(shown) end,
	Applied = function(shown) return L.RAID_TEMPLATE_APPLIED_FORMAT:format(shown) end,
	Deleted = function(shown) return L.RAID_TEMPLATE_DELETED_FORMAT:format(shown) end,
}
Shared.DefineSavedNamesPopup(MY_TEMPLATES)

-- Reset raid's question: Okay puts every part back to its default, Cancel
-- and Escape change nothing, and the saved templates are kept. No chat line,
-- as Reset filters prints none. The data, StaticPopup_Show's fourth argument,
-- is the Raid manager to reset (StaticPopup.lua:309). A popup of this kind
-- already showing is reused, Blizzard's StaticPopup_Show, so a second click
-- shows one.
StaticPopupDialogs[LFGF.RESET_RAID_POPUP] = {
	text = L.RESET_RAID_CONFIRM,
	button1 = L.OKAY,
	button2 = L.CANCEL,
	OnAccept = function(_, manager)
		manager:ApplyTemplate({})
	end,
	hideOnEscape = 1,
	timeout = 0,
	whileDead = 1,
}

--- What every part holds now, by its key: what Save new template saves. Each
--- value a copy, so a part that hands out its own live table cannot change a
--- snapshot after the click.
local function TemplateSnapshot(manager)
	local parts = {}
	for _, part in ipairs(LFGF.RAID_TEMPLATE_PARTS) do
		local value = part.Snapshot(manager)
		parts[part.key] = type(value) == "table" and CopyTable(value) or value
	end
	return parts
end

--- Hand every part, in the list's order, its value from `parts` (a picked
--- template's, cleaned by LFGF.RaidTemplates), or nil for its default: what a
--- template, Reset raid and Defaults all do. A new plan switches Auto-respond
--- OFF first (the author's decision), so the reason it prints is this one and
--- not a part's change.
local function ApplyTemplate(manager, parts)
	LFGF.SetAutoRespond(false, L.RAID_AUTO_RESPOND_OFF_PLAN)
	for _, part in ipairs(LFGF.RAID_TEMPLATE_PARTS) do
		part.Apply(manager, parts[part.key])
	end
end

local built = false

--- Whether a Raid manager is built: it then puts every part back when the
--- templates are forgotten (Blizzard's Defaults), re-seating everyone through
--- the cells part, so Defaults does not re-seat them again
--- (core/settings.lua, ResetOnDefaults).
function LFGF.RaidManagerBuilt()
	return built
end

--- The Raid controls title line: Reset raid at its right end, then My
--- templates' dropdown and Save new template chained off it. Children of the
--- Raid controls section, so they stay on its title line while it is
--- collapsed, lifted over its +/- header.
local function BuildTemplateControls(manager, section)
	function manager:TemplateSnapshot()
		return TemplateSnapshot(self)
	end
	function manager:ApplyTemplate(parts)
		ApplyTemplate(self, parts)
	end

	manager.ResetRaidLink = Shared.AddHeaderLink(section, L.RESET_RAID, function()
		StaticPopup_Show(LFGF.RESET_RAID_POPUP, nil, nil, manager)
	end)

	local controls = Shared.BuildSavedNames(section, manager.ResetRaidLink, MY_TEMPLATES,
		function()
			return manager:TemplateSnapshot()
		end,
		function(parts)
			manager:ApplyTemplate(parts)
		end)
	manager.TemplatesDropdown = controls.Dropdown
	manager.SaveNewTemplateLink = controls.SaveLink
	manager.TemplatesSeparators = controls.Separators

	--- Show the dropdown and its separator only when something is saved.
	function manager:UpdateTemplateControls()
		controls.Update()
	end

	-- Blizzard's Defaults button forgot every template (core/settings.lua ->
	-- LFGF.ForgetRaidTemplates), by the author's decision, like My filters:
	-- close an open menu, hide the dropdown, bring an open popup up to date,
	-- and put every part back to its default. Owned by the Raid manager's own
	-- frame, a new event for it.
	EventRegistry:RegisterCallback(LFGF.EVENT_RAID_TEMPLATES_FORGOTTEN, function()
		controls.Forgotten()
		manager:ApplyTemplate({})
	end, manager)
	built = true
end

-------------------------------------------------------
---------- Auto-respond
-------------------------------------------------------
-- The Raid controls section's body, the author's decisions (2026-12-01):
--
--   Raid controls      [My templates v] | Save new template | Reset raid
--   [ Raid manager: OFF ]
--
-- Blizzard's red panel button (UIPanelButtonTemplate) reading
-- "Raid manager: OFF"; ON, the same button greyed and tinted green, reading
-- "Raid manager: ON". Blizzard has no green panel button, so the three
-- pieces of the red one are desaturated and tinted. White words. A white
-- title and a gold line on hover, and in red why nothing would be sent.
-- Never greyed: anyone may switch it, at any time.
--
-- Blizzard's own scripts on the button set the pieces' files on a press, a
-- release, a show, an enable and a disable (UIPanelButton_OnMouseDown and
-- the rest, SecureUIPanelTemplates.lua). Whether a new file keeps a tint is
-- not in the sources, so the tint is set again after each, hooked so
-- Blizzard's still run first.
-- .claude/rules/raid-manager.md, "Auto-respond"
-- As tall as the search row's buttons, Search and Role Check
-- (core/filterpanel_search.lua, loaded before this file), the author's
-- request (2026-12-01); it still fits Raid controls' 32 grid row.
local AUTO_RESPOND_HEIGHT = LFGF.SEARCH_BUTTON_HEIGHT
-- What the button keeps beside its words: Copy's (core/raidmanager_config.lua).
local AUTO_RESPOND_LABEL_PADDING = 16

--- The green of a tinted piece: Blizzard's GREEN_FONT_COLOR, made at load
--- from the client's colour table, so no file assigns it; its own value if
--- it is ever missing.
local function Green()
	if GREEN_FONT_COLOR then
		return GREEN_FONT_COLOR:GetRGB()
	end
	return 0.1, 1, 0.1
end

local function Tint(button)
	local on = LFGF.AutoRespondOn()
	local r, g, b = 1, 1, 1
	if on then
		r, g, b = Green()
	end
	for _, piece in ipairs({ button.Left, button.Middle, button.Right }) do
		piece:SetDesaturated(on)
		piece:SetVertexColor(r, g, b)
	end
end

local function UpdateAutoRespond(button)
	button:SetText(LFGF.AutoRespondOn() and L.RAID_AUTO_RESPOND_ON or L.RAID_AUTO_RESPOND_OFF)
	Tint(button)
end

--- A red line in GameTooltip, wrapped: why a Raid controls button would send
--- nothing. RED_FONT_COLOR is made at load like the green: gold if it is
--- missing.
local function AddRedLine(text)
	if RED_FONT_COLOR then
		GameTooltip_AddColoredLine(GameTooltip, text, RED_FONT_COLOR)
	else
		GameTooltip_AddNormalLine(GameTooltip, text)
	end
end

--- The title, what it does, and in red why nothing would be sent now (an
--- empty or a too long Auto-response, LFGF.AutoRespondProblem). The
--- template's own OnLeave hides it (UIPanelButtonTemplate,
--- Mainline/SharedUIPanelTemplates.xml:315-320).
local function ShowAutoRespondTooltip(button)
	LFGF.ShowTooltip(button, L.RAID_AUTO_RESPOND, L.RAID_AUTO_RESPOND_TOOLTIP)
	local problem = LFGF.AutoRespondProblem()
	if problem then
		AddRedLine(problem)
		GameTooltip:Show()
	end
end

--- The Auto-respond button, at the left of Raid controls' body, which takes
--- one grid row. As wide as its longer label, so switching never moves it.
local function BuildAutoRespond(manager, section)
	local content = section.Content
	local button = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
	button:SetHeight(AUTO_RESPOND_HEIGHT)
	button.fitTextWidthPadding = AUTO_RESPOND_LABEL_PADDING
	local width = 0
	for _, label in ipairs({ L.RAID_AUTO_RESPOND_OFF, L.RAID_AUTO_RESPOND_ON }) do
		button:SetTextToFit(label)
		width = math.max(width, button:GetWidth())
	end
	button:SetWidth(width)
	button:SetNormalFontObject(GameFontHighlight)
	button:SetPoint("LEFT", content, "TOPLEFT", Shared.ROW_LABEL_INSET_X, -Shared.ROLE_ROW_HEIGHT / 2)

	for _, script in ipairs({ "OnMouseDown", "OnMouseUp", "OnShow", "OnEnable", "OnDisable" }) do
		button:HookScript(script, Tint)
	end
	button:SetScript("OnEnter", ShowAutoRespondTooltip)
	button:SetScript("OnClick", function(self)
		LFGF.PlayClick()
		LFGF.SetAutoRespond(not LFGF.AutoRespondOn())
		if GameTooltip:IsOwned(self) then
			ShowAutoRespondTooltip(self)
		end
	end)

	-- Switched by the button or by itself: the button follows. Owned by the
	-- button, a new owner for this event.
	EventRegistry:RegisterCallback(LFGF.EVENT_AUTO_RESPOND_CHANGED, function()
		UpdateAutoRespond(button)
	end, button)
	UpdateAutoRespond(button)

	Shared.SizeSection(section, 1)
	manager.AutoRespondButton = button
end

-------------------------------------------------------
---------- Send loot rules
-------------------------------------------------------
-- The Raid controls section's second button, right of Auto-respond, the
-- author's request and decisions (2026-12-01):
--
--   [ Raid manager: OFF ]  [ Send loot rules ]
--
-- Blizzard's red panel button, as tall as Auto-respond, as wide as its label
-- (SL5), with the template's own gold words, white under the mouse and grey
-- while locked, like Search and Role Check (the author's request, 2026-12-01:
-- "like a Search button with yellow text"); Auto-respond keeps its white.
-- A click sends the loot rules to raid chat in a raid, party chat in a party
-- (SL1, core/raidlootrules.lua), several messages when they take more than
-- one (SL3, core/raidmanager_text.lua), then locks the button for the shared
-- action time, 2 seconds (SL8). Always clickable: solo, with nothing to send,
-- or in a boss fight, a chat line says why and nothing is sent or locked (SL2,
-- SL4). On hover, a white title, a gold line, a blank line, then the message
-- as it would be sent, each chat message on a line of its own, and in red why
-- nothing would be sent (SL6). Not saved, so not a template part.
-- .claude/rules/raid-manager.md, "Send loot rules"

--- The title, what it does, the message as it would be sent now (every |
--- shown as one, LFGF.ShownNote, core/playernotes.lua: an edit box hands a
--- typed | back doubled), and in red why nothing would be sent. Shown on a
--- locked button too (SetMotionScriptsWhileDisabled); the template's own
--- OnLeave hides it.
local function ShowSendLootRulesTooltip(button)
	local lines, _, problem = LFGF.RaidLootRulesSendState()
	LFGF.ShowTooltip(button, L.RAID_SEND_LOOT_RULES, L.RAID_SEND_LOOT_RULES_TOOLTIP)
	if #lines > 0 then
		GameTooltip_AddBlankLineToTooltip(GameTooltip)
		for _, line in ipairs(lines) do
			GameTooltip_AddHighlightLine(GameTooltip, LFGF.ShownNote(line))
		end
	end
	if problem then
		AddRedLine(problem)
	end
	GameTooltip:Show()
end

--- The Send loot rules button, right of `autoRespond`, the search row's gap
--- apart (core/filterpanel_search.lua).
local function BuildSendLootRules(manager, section, autoRespond)
	local button = CreateFrame("Button", nil, section.Content, "UIPanelButtonTemplate")
	button:SetHeight(AUTO_RESPOND_HEIGHT)
	button.fitTextWidthPadding = AUTO_RESPOND_LABEL_PADDING
	button:SetTextToFit(L.RAID_SEND_LOOT_RULES)
	button:SetPoint("LEFT", autoRespond, "RIGHT", LFGF.SEARCH_ROW_GAP, 0)
	button:SetMotionScriptsWhileDisabled(true)
	button:SetScript("OnEnter", ShowSendLootRulesTooltip)
	-- A disabled button fires no OnClick, so the lock needs no flag of its own.
	button:SetScript("OnClick", function(self)
		LFGF.PlayClick()
		if LFGF.SendRaidLootRules() then
			self:Disable()
			C_Timer.After(LFGF.ACTION_COOLDOWN_SECONDS, function()
				self:Enable()
			end)
		end
	end)
	manager.SendLootRulesButton = button
end

--- The title, what it does, and in red why it is greyed, then the raid
--- members in combat when that is why, each in white. Shown on a greyed
--- button too (SetMotionScriptsWhileDisabled); the template's own OnLeave
--- hides it.
local function ShowApplyGroupsTooltip(button)
	local can, reason, names = LFGF.RaidApplyGroupsState()
	LFGF.ShowTooltip(button, L.RAID_APPLY_GROUPS, L.RAID_APPLY_GROUPS_TOOLTIP)
	if not can then
		AddRedLine(reason)
		for _, name in ipairs(names or {}) do
			GameTooltip_AddHighlightLine(GameTooltip, name)
		end
	end
	GameTooltip:Show()
end

--- The Apply groups button, right of `sendLootRules`, the search row's gap
--- apart: it moves the raid's players into the groups the grid plans for
--- them (core/raidapplygroups.lua), lit only while that can run.
local function BuildApplyGroups(manager, section, sendLootRules)
	local button = CreateFrame("Button", nil, section.Content, "UIPanelButtonTemplate")
	button:SetHeight(AUTO_RESPOND_HEIGHT)
	button.fitTextWidthPadding = AUTO_RESPOND_LABEL_PADDING
	button:SetTextToFit(L.RAID_APPLY_GROUPS)
	button:SetPoint("LEFT", sendLootRules, "RIGHT", LFGF.SEARCH_ROW_GAP, 0)
	button:SetMotionScriptsWhileDisabled(true)
	button:SetScript("OnEnter", ShowApplyGroupsTooltip)

	--- Lit while Apply groups can run, and the tooltip drawn again when this
	--- button owns it. While hidden it waits for its OnShow: a raid's
	--- UNIT_FLAGS come often.
	local function Update(self)
		self:SetEnabled((LFGF.RaidApplyGroupsState()))
		if GameTooltip:IsOwned(self) then
			ShowApplyGroupsTooltip(self)
		end
	end
	button:SetScript("OnShow", Update)
	EventRegistry:RegisterCallback(LFGF.EVENT_RAID_APPLY_GROUPS_CHANGED, function()
		if button:IsVisible() then
			Update(button)
		end
	end, button)

	-- A greyed button fires no OnClick. Starting a run raises
	-- EVENT_RAID_APPLY_GROUPS_CHANGED, which greys it.
	button:SetScript("OnClick", function()
		LFGF.PlayClick()
		LFGF.ApplyRaidGroups()
	end)
	Update(button)
	manager.ApplyGroupsButton = button
end

--- How wide Raid controls' row of buttons is, for the filter panel's width
--- measure (MeasureLayout, core/filterpanel.lua), which hands over its own way
--- of measuring a text in a font: the labels' inset, Auto-respond at its
--- longer label, the gap, Send loot rules, the gap, Apply groups, each label
--- with the 16 beside it, in the template's own font, GameFontNormal
--- (Blizzard's FitToText measures Auto-respond's label before its white font
--- is set; both are the same face and size).
--- So a language pack's longer words widen the panel instead of running Apply
--- groups past the section's edge.
function LFGF.RaidControlsRowWidth(Width)
	local autoRespond = math.max(Width(L.RAID_AUTO_RESPOND_OFF, "GameFontNormal"),
		Width(L.RAID_AUTO_RESPOND_ON, "GameFontNormal"))
	return Shared.ROW_LABEL_INSET_X + autoRespond + AUTO_RESPOND_LABEL_PADDING
		+ LFGF.SEARCH_ROW_GAP + Width(L.RAID_SEND_LOOT_RULES, "GameFontNormal")
		+ AUTO_RESPOND_LABEL_PADDING
		+ LFGF.SEARCH_ROW_GAP + Width(L.RAID_APPLY_GROUPS, "GameFontNormal")
		+ AUTO_RESPOND_LABEL_PADDING
end

--- Build the Raid manager tab's content for `panel`, the filter panel, whose
--- measured width decides the sections'. Returns the frame, unanchored, with
--- ScrollFrame, ScrollBar, ScrollChild, ControlsSection, SettingsSection and
--- GroupsSection; on
--- the Raid controls title line, ResetRaidLink, TemplatesDropdown,
--- SaveNewTemplateLink and TemplatesSeparators; in its body,
--- AutoRespondButton and SendLootRulesButton; and the methods
--- TemplateSnapshot, ApplyTemplate, UpdateTemplateControls and ShowControls.
function LFGF.CreateRaidManager(panel)
	local manager = CreateFrame("Frame", nil, panel)

	local scrollFrame = CreateFrame("ScrollFrame", nil, manager)
	scrollFrame:SetPoint("TOPLEFT", manager, "TOPLEFT", 0, 0)
	scrollFrame:SetPoint("BOTTOMRIGHT", manager, "BOTTOMRIGHT", -SCROLL_BAR_ROOM, 0)
	manager.ScrollFrame = scrollFrame

	-- Blizzard's own order (ScrollFrame_OnLoad): the bar hides itself while
	-- nothing can scroll, then is wired to the frame.
	local bar = CreateFrame("EventFrame", nil, manager, "MinimalScrollBar")
	bar:SetPoint("TOPLEFT", scrollFrame, "TOPRIGHT", SCROLL_BAR_GAP, 0)
	bar:SetPoint("BOTTOMLEFT", scrollFrame, "BOTTOMRIGHT", SCROLL_BAR_GAP, 0)
	bar:SetHideIfUnscrollable(true)
	ScrollUtil.InitScrollFrameWithScrollBar(scrollFrame, bar)
	manager.ScrollBar = bar

	-- The tab is the panel's width less its padding on both sides; the child is
	-- that less the bar's room. A width AND a height, so it is a rectangle;
	-- LayOutSections gives it the stack's height.
	local width = panel.Layout.panelWidth - 2 * ROW_PADDING - SCROLL_BAR_ROOM
	local child = CreateFrame("Frame", nil, scrollFrame)
	child:SetSize(width, EMPTY_CONTENT_HEIGHT)
	scrollFrame:SetScrollChild(child)
	manager.ScrollChild = child

	-- Raid controls first, the author's request: its title line holds My
	-- templates and Reset raid, its body the Auto-respond button (below).
	local controlsSection = Shared.BuildSection(child, L.RAID_CONTROLS_SECTION_TITLE,
		CONTROLS_KEY, width)
	local settingsSection = Shared.BuildSection(child, L.RAID_SETTINGS_SECTION_TITLE,
		SETTINGS_KEY, width)
	local groupsSection = Shared.BuildSection(child, L.RAID_GROUPS_SECTION_TITLE,
		GROUPS_KEY, width)
	manager.ControlsSection = controlsSection
	manager.SettingsSection = settingsSection
	manager.GroupsSection = groupsSection
	child.Sections = { controlsSection, settingsSection, groupsSection }

	--- Stack the sections from the child's top, each later one off the one
	--- above's StackAnchor (its content, or its rule while collapsed) at
	--- SECTION_TOP_GAP, and make the child exactly as tall as the stack, so
	--- the scroll frame scrolls just that far. Run at build, by every section
	--- header's click (filterpanel_shared.lua, ToggleSection) and by the grid
	--- whenever the plan changes.
	---
	--- The height is added up rather than taken from an anchor: a section's
	--- bottom is its StackAnchor's, so each section's own height counts it,
	--- and pinning the child to its last section would be the cycle the
	--- client refuses (filterpanel_shared.lua, BuildSection).
	function child:LayOutSections()
		local above, height = nil, 0
		for _, section in ipairs(self.Sections) do
			section:ClearAllPoints()
			if above then
				section:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -SECTION_TOP_GAP)
				height = height + SECTION_TOP_GAP
			else
				section:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0)
			end
			height = height + section:GetHeight()
			above = section.StackAnchor
		end
		self:SetHeight(height)
	end

	-- Empty at first, and each restored as it was saved: expanded unless the
	-- player collapsed it, once a session, as the panel restores the Filters
	-- tab's sections (core/filterpanel.lua). SetSectionCollapsed also gives
	-- the section the height of its new content.
	local collapsed = LFGF.CollapsedFilterSections()
	for _, section in ipairs(child.Sections) do
		section.Content:SetHeight(EMPTY_CONTENT_HEIGHT)
		Shared.SetSectionCollapsed(section, collapsed[section.collapseKey] == true)
	end
	child:LayOutSections()

	BuildTemplateControls(manager, controlsSection)
	BuildAutoRespond(manager, controlsSection)
	BuildSendLootRules(manager, controlsSection, manager.AutoRespondButton)
	BuildApplyGroups(manager, controlsSection, manager.SendLootRulesButton)

	-- The loot rules (core/raidmanager_config.lua): they give Raid settings
	-- its height and lay the stack out again whenever a row comes or goes.
	LFGF.BuildRaidConfig(manager, settingsSection, width)

	-- The Raid groups grid (core/raidmanager_grid.lua): it gives the section
	-- its height and lays the stack out again whenever the plan changes.
	manager.Grid = LFGF.BuildRaidGrid(manager, groupsSection, width)

	--- Bring Raid controls, and its Auto-respond button, into view: expanded
	--- if it was collapsed, saved as a header click saves it
	--- (filterpanel_shared.lua, ToggleSection), and the tab scrolled back to
	--- its top, where Raid controls is the first section. The header's
	--- "Raid manager: ON" line calls it through LFGF.OpenRaidManager
	--- (core/window.lua). The other sections stay as the player left them.
	--- SetVerticalScroll(0) reaches the bar through the scroll frame's
	--- OnVerticalScroll (ScrollUtil.InitScrollFrameWithScrollBar).
	function manager:ShowControls()
		if controlsSection.collapsed then
			Shared.SetSectionCollapsed(controlsSection, false)
			LFGF.SetFilterSectionCollapsed(CONTROLS_KEY, false)
			child:LayOutSections()
		end
		scrollFrame:SetVerticalScroll(0)
	end

	-- Blizzard's Defaults button forgot the collapsed sections
	-- (LFGF.ForgetCollapsedFilterSections, core/main.lua): expand them all. Owned
	-- by this frame, because the filter panel already listens for this event
	-- for its own sections: one callback per owner per event.
	EventRegistry:RegisterCallback(LFGF.EVENT_FILTER_SECTIONS_FORGOTTEN, function()
		for _, section in ipairs(child.Sections) do
			Shared.SetSectionCollapsed(section, false)
		end
		child:LayOutSections()
	end, manager)

	return manager
end
