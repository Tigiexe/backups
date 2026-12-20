-- LFGForever -- core/raidmanager_grid.lua
--
-- The Raid groups grid, drawn in the Raid manager tab's Raid groups section:
-- the plan's groups, each "Group N" over five boxes, four columns across, and
-- under them one line counting the members the grid has no cell for. The
-- author's decisions (.claude/rules/raid-manager.md, "The Raid groups grid"):
--   * boxes of Blizzard's raid art, 36 tall: a filled box takes the class
--     colour under the member's first name in white at the players list's
--     name size, the full name in its tooltip; an offline member turns grey
--     (G1, G10, G43, G47, G48);
--   * the players list's round role icons, at 27, their art's own size (G41);
--   * an empty cell shows icons only: ONE role icon (none for Any), then one
--     icon per class, Blizzard's 128 px class art at 27, at most four, in full
--     colour, or the dim word "Any"; its tooltip says what it wants in words
--     (G7, G7a, G15, G44, G46);
--   * groups fill columns from the left, every size with its headers (G8);
--   * no bench (RS9): the members with no cell are counted on one line under
--     the groups, "3 players are not visible due to the raid size.", named in
--     its tooltip with how to see them; it takes no click, so nobody is
--     dragged from it or onto it (RS12);
--   * a left or a right click opens the cell's menu (G39): first, on a member
--     whose role is all that keeps them from fitting, "Set role to <role>"
--     (G74-G78); every class, then
--     every tree (G40); a tree of another role changes the cell's role
--     (core/raidmanager_cells.lua, G21, G22); a left drag from anywhere on a
--     filled box moves its member, with Blizzard's move cursor while it is
--     held; no handle and no drag icon (G45); no lock (G19); the same for
--     every player, leader or not (the author, 2026-12-01, replacing G6 and
--     G6a); a drag does not scroll (G11);
--   * no warning icon: a misfit is said in red in the box's tooltip (G28); no
--     "Group N, slot N" in a tooltip or the menu (G29).
--
-- NOT BLIZZARD'S RAID TEMPLATES: every one is secure or LoadOnDemand
-- (RaidGroupButtonTemplate inherits SecureUnitButtonTemplate, Blizzard_RaidUI is
-- loaded only by RaidFrame_LoadUI), so the boxes are plain Buttons of our own
-- with Blizzard's raid art. Nothing here is protected: menus, drags and drops
-- work in combat. Nothing in the real raid moves (decision 18).
local _, LFGF = ...
local L = LFGF.L
local Readable = LFGF.Readable

-------------------------------------------------------
---------- Sizes and art
-------------------------------------------------------
local COLUMNS = 4
local COLUMN_GAP = 8
local BOX_HEIGHT = 36                -- decision G47
local BOX_GAP = 2
local HEADER_HEIGHT = 14             -- GameFontNormalSmall's line (CompactRaidGroup.lua:50)
local HEADER_GAP = 2
local BAND_GAP = 12
local GROUP_SIZE = 5
local GROUP_HEIGHT = HEADER_HEIGHT + HEADER_GAP + GROUP_SIZE * BOX_HEIGHT + (GROUP_SIZE - 1) * BOX_GAP
-- The grid's icons (the author's decisions G41, G54). The round role icons
-- are 27, the size of their camelot art (the groupfinderc60 atlases, 54 at
-- 2x) and the size Blizzard's camelot Browse tab draws them at on a group's
-- row (Mainline/Blizzard_LFGVanilla_Browse.xml, Icon1-Icon5); drawn at
-- another size the client resamples them and they look soft (G34). The class
-- icons are 22, from art made far larger (ClassArt, below), so they are
-- shrunk, never stretched. 2 apart.
local ROLE_ICON_SIZE = 27
local CLASS_ICON_SIZE = 22
local ICON_GAP = 2
-- A role icon and three classes (4 + 27 + 3 x 22 + 3 x 2 = 103), or four
-- classes, fit a 135-wide box (the panel's default); more are named in the
-- tooltip only (G44).
local MAX_ICONS = 4
-- The cell menu keeps 16 px icons inside its text, Blizzard's usual menu
-- size (decision G35).
local MENU_ICON_SIZE = 16
-- While a member is dragged, the cursor is Blizzard's move cursor, the one
-- its drag bars ask for (PanelDragBarMixin:UpdateCursor,
-- SharedUIPanelTemplates.lua, "UI_MOVE_CURSOR"; G26, G27). A drag starts
-- from anywhere on a filled box: there is no handle and no drag icon (G45).
local MOVE_CURSOR = "UI_MOVE_CURSOR"
local INSET = 4
local NAME_LEFT = INSET + ROLE_ICON_SIZE + 3
local NAME_RIGHT = -INSET
-- The release that ends a drag may also arrive as a click (not settled by
-- the sources): no menu opens this soon after a drop.
local CLICK_AFTER_DROP = 0.3

-- The raid frames' background art, raidframe-hp-bg-white
-- (CompactUnitFrame.xml:9), tinted about 20% grey: their own FF141414, the
-- raidFramesHealthBarColorBG CVar's default (CVars.lua:1249), blended into
-- the panel's marble (the author's decision G51). The fill,
-- RaidFrame-Hp-Fill inset 1 (CompactUnitFrame.xml:55); the highlight,
-- RaidFrame-TargetFrame (:50).
local BACKGROUND_ATLAS = "raidframe-hp-bg-white"
local BACKGROUND_GREY = 0x33 / 255
local FILL_ATLAS = "RaidFrame-Hp-Fill"
local HIGHLIGHT_ATLAS = "RaidFrame-TargetFrame"
-- A member who does not fit the cell: the raid frames' aggro border, the
-- border Blizzard tints red over a player with aggro (CompactUnitFrame.xml:47,
-- CompactUnitFrame_UpdateAggroHighlight), in the red the tooltip uses to say
-- why (the author's decisions G52, G53).
local MISFIT_ATLAS = "RaidFrame-AgroFrame"
-- An offline member's fill and name: grey, as Blizzard's raid frames turn a
-- disconnected member (CompactUnitFrame.lua, UpdateHealthColor).
local OFFLINE_GREY = 0.5
local NO_CLASS_GREY = 0.6
-- The players list's round role icons, a shield, a cross and a sword in a
-- circle (the author's decision G41): Blizzard's camelot Browse tab draws a
-- group's roles with them (Blizzard_LFGVanilla_Browse.lua,
-- LFGBROWSE_GROUPDATA_ATLASES), as the Filters tab does. An empty cell's
-- icons are in full colour (G44).
local ROLE_ATLAS = {
	TANK = "groupfinder-icon-role-large-tank",
	HEALER = "groupfinder-icon-role-large-heal",
	DAMAGER = "groupfinder-icon-role-large-dps",
}
-- The cell menu keeps Blizzard's micro role icons at 16, made for small sizes
-- (decision G35); the round ones are made for 27 and look jagged that small.
local MENU_ROLE_ATLAS = {
	TANK = "groupfinder-icon-role-micro-tank",
	HEALER = "groupfinder-icon-role-micro-heal",
	DAMAGER = "groupfinder-icon-role-micro-dps",
}

--- A class's icon in the grid: Blizzard's class art, classicon-<class>
--- (decision G46), 128 x 128 in Forever's character creation icons
--- (AtlasInfo.lua; Camelot/Blizzard_CharacterCreate.lua draws it) and drawn
--- small by Blizzard's Damage Meter, which loads on camelot
--- (DamageMeterEntry.xml, a 24 x 24 icon). Blizzard's own GetClassAtlas
--- writes the name the same way (SharedConstants.lua:44). The group finder's
--- class icons are made at 22 (44 at 2x), so at 27 they would be stretched or
--- shrunk to an odd size. The cell menu keeps those at 16.
local function ClassArt(class)
	return "classicon-" .. string.lower(class)
end
local MENU_ROLES = { "ANY", "TANK", "HEALER", "DAMAGER" }

-------------------------------------------------------
---------- The cells, as a part of a template
-------------------------------------------------------
-- The cells keep a setting, so they join the Raid manager's templates (the
-- author's rule, raid-manager.md, "The rule for every later control"): Save
-- new template saves them, a picked template brings them back, and Reset raid
-- and Blizzard's Defaults hand nil, the default cells. A new plan places
-- everyone again by its cells.
table.insert(LFGF.RAID_TEMPLATE_PARTS, {
	key = "cells",
	Snapshot = function() return LFGF.RaidCellsSnapshot() end,
	Apply = function(_, cells)
		LFGF.ApplyRaidCells(cells)
		LFGF.ReplaceRaidMembers()
	end,
})

-------------------------------------------------------
---------- Words
-------------------------------------------------------
local function ClassName(class)
	return class and L["CLASS_" .. class] or nil
end

--- "Priest (Healer)", "Priest", or nil.
local function ClassAndRole(member)
	local class = ClassName(member.class)
	local role = LFGF.RaidRoleWord(member.role)
	if class and role then
		return L.RAID_CELL_CLASS_ROLE_FORMAT:format(class, role)
	end
	return class or role
end

--- Whether a seated member does not fit their cell: its class or role is not
--- what the cell wants. A member with no role fits any role
--- (LFGF.RaidCellFit), so only their class can make them a misfit (the
--- author's decision G53).
local function Misfits(box)
	return box.member ~= nil and not LFGF.RaidCellFit(box.cell, box.member)
end

--- Why a filled box's member does not fit, as lines, or an empty list: said
--- in red in its tooltip (no warning icon, decision G28).
local function WarningLines(box)
	local lines = {}
	local member = box.member
	if member == nil then
		return lines
	end
	if member.role == "NONE" then
		table.insert(lines, L.RAID_MEMBER_NO_ROLE)
	end
	if Misfits(box) then
		table.insert(lines, L.RAID_MEMBER_WANTS_FORMAT:format(LFGF.RaidCellWords(box.cell)))
	end
	return lines
end

local function ShowBoxTooltip(box)
	local member = box.member
	if member == nil then
		LFGF.ShowTooltip(box, LFGF.RaidCellWords(box.cell), L.RAID_CELL_CLICK_TO_CHANGE)
		return
	end
	GameTooltip:SetOwner(box, "ANCHOR_RIGHT")
	local colour = LFGF.ClassColor(member.class)
	GameTooltip_SetTitle(GameTooltip, colour and colour:WrapTextInColorCode(member.key) or member.key)
	local classAndRole = ClassAndRole(member)
	if classAndRole then
		GameTooltip_AddHighlightLine(GameTooltip, classAndRole)
	end
	if not member.online then
		GameTooltip_AddNormalLine(GameTooltip, L.RAID_MEMBER_OFFLINE)
	end
	for _, line in ipairs(WarningLines(box)) do
		GameTooltip_AddColoredLine(GameTooltip, line, RED_FONT_COLOR, true)
	end
	GameTooltip_AddNormalLine(GameTooltip, L.RAID_CELL_CLICK_TO_CHANGE, true)
	-- With no handle, the tooltip is where a drag is offered (G45).
	GameTooltip_AddNormalLine(GameTooltip, L.RAID_MEMBER_DRAG_HINT, true)
	GameTooltip:Show()
end

-------------------------------------------------------
---------- A box
-------------------------------------------------------
--- The icons an empty cell shows, as { atlas, size }: ONE role icon (none for
--- Any, which is also what a cell with trees of two roles is, decision G22),
--- then one icon per class its picks name, in pick order, a class picked
--- twice (two trees, or a tree and the class) once (decision G15).
local function CellIcons(cell)
	local icons = {}
	if cell.role ~= "ANY" then
		table.insert(icons, { ROLE_ATLAS[cell.role], ROLE_ICON_SIZE })
	end
	local shown = {}
	for _, pick in ipairs(cell.picks) do
		local class = pick:match("^([^:]+)")
		if class and not shown[class] then
			shown[class] = true
			table.insert(icons, { ClassArt(class), CLASS_ICON_SIZE })
		end
	end
	return icons
end

--- Dress a box (or the drag's proxy) for a member: the class fill, the white
--- first name (the full name is in the tooltip, decision G48), the role icon;
--- grey when offline.
local function DressMember(box, member)
	box.Fill:Show()
	box.Name:SetText(member.name)
	if member.online then
		local colour = LFGF.ClassColor(member.class)
		if colour then
			box.Fill:SetVertexColor(colour.r, colour.g, colour.b)
		else
			box.Fill:SetVertexColor(NO_CLASS_GREY, NO_CLASS_GREY, NO_CLASS_GREY)
		end
		box.Name:SetTextColor(1, 1, 1)
	else
		box.Fill:SetVertexColor(OFFLINE_GREY, OFFLINE_GREY, OFFLINE_GREY)
		box.Name:SetTextColor(OFFLINE_GREY, OFFLINE_GREY, OFFLINE_GREY)
	end
	local atlas = ROLE_ATLAS[member.role]
	if atlas then
		box.Role:SetAtlas(atlas)
		box.Role:SetAlpha(1)
		box.Role:Show()
	else
		box.Role:Hide()
	end
end

--- Every property written on every fill: boxes are reused as the plan changes.
local function FillBox(box, slot, member, cell)
	box.slot, box.member, box.cell = slot, member, cell
	box.Misfit:SetShown(Misfits(box))
	for _, icon in ipairs(box.Icons) do icon:Hide() end
	box.Any:Hide()
	if member then
		DressMember(box, member)
		return
	end
	box.Fill:Hide()
	box.Name:SetText("")
	box.Role:Hide()
	if cell.role == "ANY" and #cell.picks == 0 then
		box.Any:Show()
		return
	end
	-- Laid out left to right on every fill: a pooled icon moves when a cell's
	-- role icon comes or goes. SetPoint on the same point replaces the old
	-- anchor.
	local x = INSET
	for index, entry in ipairs(CellIcons(cell)) do
		local icon = box.Icons[index]
		if icon == nil then break end
		local atlas, size = entry[1], entry[2]
		icon:SetSize(size, size)
		icon:SetPoint("LEFT", box, "LEFT", x, 0)
		icon:SetAtlas(atlas)
		icon:Show()
		x = x + size + ICON_GAP
	end
end

local function BuildArt(box, width)
	box:SetSize(width, BOX_HEIGHT)
	local background = box:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints(box)
	background:SetAtlas(BACKGROUND_ATLAS)
	background:SetVertexColor(BACKGROUND_GREY, BACKGROUND_GREY, BACKGROUND_GREY)
	box.Background = background

	local fill = box:CreateTexture(nil, "BORDER")
	fill:SetPoint("TOPLEFT", box, "TOPLEFT", 1, -1)
	fill:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -1, 1)
	fill:SetAtlas(FILL_ATLAS)
	fill:Hide()
	box.Fill = fill

	-- Over the fill, under the role icon and the name (G52).
	local misfit = box:CreateTexture(nil, "BORDER")
	misfit:SetDrawLayer("BORDER", 1)
	misfit:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
	misfit:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
	misfit:SetAtlas(MISFIT_ATLAS)
	if RED_FONT_COLOR then
		misfit:SetVertexColor(RED_FONT_COLOR:GetRGB())
	end
	misfit:Hide()
	box.Misfit = misfit

	local role = box:CreateTexture(nil, "ARTWORK")
	role:SetSize(ROLE_ICON_SIZE, ROLE_ICON_SIZE)
	role:SetPoint("LEFT", box, "LEFT", INSET, 0)
	role:Hide()
	box.Role = role

	-- The players list's name size, GameFontNormalLarge (16, FRIZQT__) in
	-- white (decision G43); a long name is cut with "..." at the box's edge.
	local name = box:CreateFontString(nil, "ARTWORK", "GameFontHighlightLarge")
	name:SetPoint("LEFT", box, "LEFT", NAME_LEFT, 0)
	name:SetPoint("RIGHT", box, "RIGHT", NAME_RIGHT, 0)
	name:SetJustifyH("LEFT")
	name:SetWordWrap(false)
	box.Name = name
end

local function NewBox(grid, width)
	local box = CreateFrame("Button", nil, grid)
	BuildArt(box, width)
	box:SetHighlightAtlas(HIGHLIGHT_ATLAS)

	local any = box:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	any:SetPoint("LEFT", box, "LEFT", INSET + 2, 0)
	any:SetText(L.RAID_CELL_ANY)
	any:Hide()
	box.Any = any

	box.Icons = {}
	for index = 1, MAX_ICONS do
		local icon = box:CreateTexture(nil, "ARTWORK")
		icon:Hide()
		box.Icons[index] = icon
	end

	box:SetScript("OnEnter", function(self) ShowBoxTooltip(self) end)
	box:SetScript("OnLeave", function() GameTooltip_Hide() end)
	-- A left drag from anywhere on the box (decision G45); StartDrag starts
	-- nothing on an empty cell. A plain
	-- click, with no movement, is still a click: it opens the menu.
	box:RegisterForDrag("LeftButton")
	box:SetScript("OnDragStart", function(self) grid:StartDrag(self) end)
	-- A right click opens the same menu as a left one (decision G39). A
	-- Button answers only the clicks it registered for, and the default is
	-- the left button alone (Browse.lua:508 registers both for the same
	-- reason).
	box:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	box:SetScript("OnClick", function(self, button) grid:OnBoxClick(self, button) end)
	return box
end

-------------------------------------------------------
---------- The cell menu
-------------------------------------------------------
--- Save a cell changed in its menu. When the change gives the cell another
--- role, the member sitting there takes it (the author's decisions G58,
--- G62): the Role radio, a tree that turns the role, Reset cell. A template,
--- Reset raid and Defaults set cells without this, so they set no role.
local function EditCell(size, slot, cell)
	local before = LFGF.RaidCell(size, slot).role
	LFGF.SetRaidCell(size, slot, cell)
	if LFGF.RaidCell(size, slot).role ~= before then
		local member = LFGF.RaidPlan().cells[slot]
		if member then
			LFGF.MatchRaidRoleToCell(member.key)
		end
	end
end

local function TogglePick(size, slot, pick)
	local cell = LFGF.RaidCell(size, slot)
	local kept, found = {}, false
	for _, existing in ipairs(cell.picks) do
		if existing == pick then
			found = true
		else
			table.insert(kept, existing)
		end
	end
	if not found then
		table.insert(kept, pick)
	end
	cell.picks = kept
	EditCell(size, slot, cell)
end

--- A role in the menu: its micro icon at 16 inside the text (decision G35),
--- then its word.
local function MenuRoleText(role)
	return CreateAtlasMarkup(MENU_ROLE_ATLAS[role], MENU_ICON_SIZE, MENU_ICON_SIZE) .. " " .. LFGF.RaidRoleWord(role)
end

--- The role "Set role to ..." offers whoever sits at `slot` of a `size` grid,
--- read from the plan now, and their key; nil when it offers nothing. It is
--- the role a drop back on their own cell would set (LFGF.RaidRoleFromCell,
--- decision G63), offered only when it makes them fit, so their red border
--- goes once the game sets it (the author's decision G75), a member with no
--- role included (G76). Nothing for a member whose class does not fit either,
--- one who fits, an empty or Any cell, while solo, or when no unit answers
--- the member's GUID: nothing would be sent. The menu is opened at the
--- grid's size and closed when it changes (Grid:Draw, G72).
local function RoleToOffer(size, slot)
	local member = LFGF.RaidPlan().cells[slot]
	if member == nil then
		return nil
	end
	local role = LFGF.RaidRoleFromCell(member.key)
	if role == nil or not LFGF.RaidCellFit(LFGF.RaidCell(size, slot), { class = member.class, role = role }) then
		return nil
	end
	return role, member.key
end

--- First, on a member whose role is all that keeps them from fitting: "Set
--- role to <role>", which sets their real role to the cell's as a drop back
--- on their own cell does, in combat too (G74-G77; LFGF.MatchRaidRoleToCell).
--- Then Role: Any, Tank, Healer, Damage; Classes: one row per class, every
--- class (decision G20), each with the class itself and every tree of the
--- class (G40), whatever the cell's role (G21), several ticked at once
--- (decision 25); Reset cell. No "Group N, slot N" title (G29). Every change
--- is saved at once. A tree of another role changes the role
--- (core/raidmanager_cells.lua); a role picked here keeps only the trees it
--- plays (LFGF.RaidCellWithRole). The menu stays open: its lists no longer
--- depend on the role, and a Refresh re-reads the ticks and the radios.
local function CellMenu(size, slot)
	return function(_, root)
		local offered, offeredKey = RoleToOffer(size, slot)
		local function StillOffered()
			local role, key = RoleToOffer(size, slot)
			return role == offered and key == offeredKey
		end
		local setRole
		if offered then
			-- Returns nothing, so the menu closes (Menu.lua, AttributeRespond),
			-- as Blizzard's own Set Role entries close theirs
			-- (UnitPopupSetRoleNoneButton:OnClick, UnitPopupSharedButtonMixins.lua).
			-- Asked again at the click: the plan can change while the menu is open.
			setRole = root:CreateButton(L.RAID_CELL_SET_ROLE_FORMAT:format(MenuRoleText(offered)), function()
				if StillOffered() then
					LFGF.MatchRaidRoleToCell(offeredKey)
				end
			end)
			root:CreateDivider()
		end
		-- After an edit below the menu stays open, and its Refresh draws every
		-- entry again, reading IsEnabled (Menu.lua, AttributeRespond and
		-- ReinitializeHierarchy; MenuTemplates.lua, ButtonFinalInitializer).
		-- So an edit that changes what the entry would do greys it. A plain
		-- boolean: a function there would be polled on a ticker of Blizzard's
		-- pooled menu button (MenuTemplates.lua, ShouldPollEnabled).
		local function Edited()
			if setRole then
				setRole:SetEnabled(StillOffered())
			end
		end
		root:CreateTitle(L.RAID_CELL_ROLE)
		for _, role in ipairs(MENU_ROLES) do
			local text = role == "ANY" and L.RAID_CELL_ANY or MenuRoleText(role)
			root:CreateRadio(text, function(value)
				return LFGF.RaidCell(size, slot).role == value
			end, function(value)
				EditCell(size, slot, LFGF.RaidCellWithRole(LFGF.RaidCell(size, slot), value))
				Edited()
				return MenuResponse.Refresh
			end, role)
		end
		root:CreateDivider()
		root:CreateTitle(L.RAID_CELL_CLASSES)
		local function IsPicked(pick)
			return tContains(LFGF.RaidCell(size, slot).picks, pick)
		end
		local function Pick(pick)
			TogglePick(size, slot, pick)
			Edited()
		end
		for _, class in ipairs(CLASS_SORT_ORDER) do
			local specs = LFGF.RAID_SPECS[class]
			if specs then
				local atlas = LFGF.ClassIconAtlas(class)
				local markup = atlas and (CreateAtlasMarkup(atlas, MENU_ICON_SIZE, MENU_ICON_SIZE) .. " ") or ""
				local sub = root:CreateButton(markup .. ClassName(class), nil, class)
				sub:CreateCheckbox(ClassName(class), IsPicked, Pick, class)
				for _, spec in ipairs(specs) do
					sub:CreateCheckbox(L[spec.key], IsPicked, Pick, spec.id)
				end
			end
		end
		root:CreateDivider()
		root:CreateButton(L.RAID_CELL_RESET, function()
			EditCell(size, slot, nil)
		end)
	end
end

-------------------------------------------------------
---------- The line for members with no cell
-------------------------------------------------------
--- The line's words for `count` members with no cell (RS12): a key of its
--- own for exactly one.
local function NotVisibleText(count)
	if count == 1 then
		return L.RAID_NOT_VISIBLE_ONE
	end
	return L.RAID_NOT_VISIBLE_FORMAT:format(count)
end

--- The line's tooltip: its words again as the white title, each member it
--- counts by full name in class colour (white when the class cannot be
--- read), then how to see them, in gold.
local function ShowNotVisibleTooltip(line)
	GameTooltip:SetOwner(line, "ANCHOR_RIGHT")
	GameTooltip_SetTitle(GameTooltip, line.Text:GetText())
	for _, member in ipairs(line.members) do
		GameTooltip_AddColoredLine(GameTooltip, member.key,
			LFGF.ClassColor(member.class) or HIGHLIGHT_FONT_COLOR, false)
	end
	GameTooltip_AddNormalLine(GameTooltip, L.RAID_NOT_VISIBLE_TOOLTIP, true)
	GameTooltip:Show()
end

-------------------------------------------------------
---------- The grid
-------------------------------------------------------
local Grid = {}

function Grid:Box(list, index)
	local box = list[index]
	if box == nil then
		box = NewBox(self, self.boxWidth)
		list[index] = box
	end
	return box
end

function Grid:Header(index)
	local header = self.Headers[index]
	if header == nil then
		header = self:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
		header:SetHeight(HEADER_HEIGHT)
		header:SetJustifyH("LEFT")
		self.Headers[index] = header
	end
	return header
end

--- Where `key` sits in `plan`: their cell's slot, or nil when they have no
--- cell or the plan does not have them (they left).
local function SeatOf(plan, key)
	for slot, member in pairs(plan.cells) do
		if member.key == key then
			return slot
		end
	end
	return nil
end

function Grid:Draw()
	local plan = LFGF.RaidPlan()
	local size = plan.size
	self.size = size
	-- A cell menu opened for another size edits that size's cell and sets the
	-- role of whoever this plan seats at its slot: someone else. Closed.
	if self.menu and self.menuSize ~= size then
		local menu = self.menu
		self.menu, self.menuSize = nil, nil
		menu:Close()
	end
	local groups = size / GROUP_SIZE
	local step = self.boxWidth + COLUMN_GAP

	for index, header in ipairs(self.Headers) do
		header:SetShown(index <= groups)
	end
	for _, box in ipairs(self.CellBoxes) do
		box:Hide()
	end
	for group = 1, groups do
		local x = ((group - 1) % COLUMNS) * step
		local y = -math.floor((group - 1) / COLUMNS) * (GROUP_HEIGHT + BAND_GAP)
		local header = self:Header(group)
		header:ClearAllPoints()
		header:SetPoint("TOPLEFT", self, "TOPLEFT", x, y)
		header:SetText(L.RAID_GROUP_NUMBER_FORMAT:format(group))
		header:Show()
		for position = 1, GROUP_SIZE do
			local slot = (group - 1) * GROUP_SIZE + position
			local box = self:Box(self.CellBoxes, slot)
			box:ClearAllPoints()
			box:SetPoint("TOPLEFT", self, "TOPLEFT", x,
				y - HEADER_HEIGHT - HEADER_GAP - (position - 1) * (BOX_HEIGHT + BOX_GAP))
			FillBox(box, slot, plan.cells[slot], LFGF.RaidCell(size, slot))
			box:Show()
		end
	end

	local bands = math.ceil(groups / COLUMNS)
	local height = bands * GROUP_HEIGHT + (bands - 1) * BAND_GAP

	-- The members with no cell (RS12): counted on one line under the groups,
	-- named in its tooltip, which is drawn again while the line owns it.
	local line = self.NotVisibleLine
	line.members = plan.hidden
	if #plan.hidden > 0 then
		line.Text:SetText(NotVisibleText(#plan.hidden))
		-- Measured after SetText: our own string, never secret.
		line:SetSize(line.Text:GetStringWidth(), HEADER_HEIGHT)
		line:ClearAllPoints()
		line:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -(height + BAND_GAP))
		line:Show()
		if GameTooltip:IsOwned(line) then
			ShowNotVisibleTooltip(line)
		end
		height = height + BAND_GAP + HEADER_HEIGHT
	else
		if GameTooltip:IsOwned(line) then
			GameTooltip:Hide()
		end
		line:Hide()
	end

	self:SetHeight(height)
	self.section.Content:SetHeight(height)
	LFGF.FilterShared.SetSectionCollapsed(self.section, self.section.collapsed == true)
	self.child:LayOutSections()
end

function Grid:OnBoxClick(box, button)
	if button ~= "LeftButton" and button ~= "RightButton" then
		return
	end
	-- Whether the client hands a box a click while another drag is held is
	-- not in the sources; no menu opens mid-drag either way.
	if self.dragging then
		return
	end
	if self.droppedAt and GetTime() - self.droppedAt < CLICK_AFTER_DROP then
		return
	end
	GameTooltip_Hide()
	local size, cellMenu = self.size, CellMenu(self.size, box.slot)
	-- Kept until it closes, and forgotten then: Blizzard hands a closed
	-- menu's frame to the next menu opened (Menu.lua, RemoveMenu's
	-- frameFactory:Release), so a kept one's Close would close that one.
	local menu = MenuUtil.CreateContextMenu(box, function(owner, root)
		cellMenu(owner, root)
		root:AddMenuReleasedCallback(function(released)
			if self.menu == released then
				self.menu, self.menuSize = nil, nil
			end
		end)
	end)
	self.menu, self.menuSize = menu, size
end

--- The box under the cursor while the scroll frame is, or nil.
function Grid:TargetUnderCursor()
	if Readable(self.scrollFrame:IsMouseOver(), false) ~= true then
		return nil
	end
	for _, box in ipairs(self.CellBoxes) do
		if box:IsShown() and Readable(box:IsMouseOver(), false) == true then
			return box
		end
	end
	return nil
end

local function FollowCursor(proxy)
	local x, y = GetCursorPosition()
	local scale = LFGF.ReadableNumbers(UIParent:GetEffectiveScale()) or 1
	proxy:ClearAllPoints()
	proxy:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
end

function Grid:LightTarget(target)
	if self.lit and self.lit ~= target then
		self.lit:UnlockHighlight()
	end
	self.lit = target
	if target then
		target:LockHighlight()
	end
end

--- A drag starts on a filled `box`. The drag is handed to the grid's
--- delegate first, which stays shown: the client ends a drag when the frame
--- holding it is hidden, and every redraw hides and shows every box. The
--- grid redraws during a drag as at any time, so only the dragged member's
--- key is kept: the boxes can show someone else by the drop.
--- Blizzard's own drag code does the same, "so that the dragging continues
--- after the frame the OnDragStart actually originated from becomes hidden"
--- (Blizzard_SharedXML/Shared/Scroll/ScrollUtil.lua, OnDragStartInternal).
function Grid:StartDrag(box)
	if self.dragging or box.member == nil then
		return
	end
	if not box:InterceptStartDrag(self.DragDelegate) then
		-- The drag was already over (the box hid before this arrived).
		return
	end
	GameTooltip_Hide()
	SetCursor(MOVE_CURSOR)
	self.dragging = { key = box.member.key }
	local proxy = self.Proxy
	DressMember(proxy, box.member)
	FollowCursor(proxy)
	proxy:Show()
	proxy:SetScript("OnUpdate", function()
		FollowCursor(proxy)
		self:LightTarget(self:TargetUnderCursor())
	end)
	-- A safety net: the mouse let go somewhere OnDragStop does not hear.
	self:RegisterEvent("GLOBAL_MOUSE_UP")
	self:Draw()
end

local function EndDrag(grid)
	local drag = grid.dragging
	grid.dragging = nil
	grid.Proxy:SetScript("OnUpdate", nil)
	grid.Proxy:Hide()
	grid:LightTarget(nil)
	grid:UnregisterEvent("GLOBAL_MOUSE_UP")
	SetCursor(nil)
	return drag
end

--- Let go: on an empty cell a move, on a member a swap, on nothing back where
--- it was. Both stay where they are put (LFGF.MoveRaidMember); nothing locks
--- them. Whoever a drop seats in a cell takes the cell's role (the author's
--- request, decision G55; LFGF.MatchRaidRoleToCell), a drop back on the
--- member's own cell included, which moves nobody (decision G63). Where the dragged member
--- sits and who sits in the target are read from the plan at the drop, not
--- from the boxes (G70). A member who left meanwhile moves nobody:
--- LFGF.MoveRaidMember and LFGF.MatchRaidRoleToCell refuse anyone the plan
--- does not have.
function Grid:FinishDrag()
	if not self.dragging then
		return
	end
	local target = self:TargetUnderCursor()
	local key = EndDrag(self).key
	self.droppedAt = GetTime()
	local plan = LFGF.RaidPlan()
	local from = SeatOf(plan, key)
	local other = target and plan.cells[target.slot]
	other = other and other.key
	local seated = {}
	if other == key then
		-- Back on their own box: nobody moves, and they take its role.
		target = nil
		seated = { key }
	end
	if target then
		LFGF.MoveRaidMember(key, target.slot)
		-- The one swapped out takes the dragged member's cell, and its role,
		-- unless the dragged member had none (a new size mid-drag, G70).
		seated = { key, from and other or nil }
	end
	for _, seatedKey in ipairs(seated) do
		LFGF.MatchRaidRoleToCell(seatedKey)
	end
	self:Draw()
end

function Grid:CancelDrag()
	if self.dragging then
		EndDrag(self)
		self:Draw()
	end
end

--- Build the grid in `section` (the Raid groups section) of `manager`,
--- `width` wide. Returns the grid frame, kept as manager.Grid.
function LFGF.BuildRaidGrid(manager, section, width)
	local grid = CreateFrame("Frame", nil, section.Content)
	Mixin(grid, Grid)
	grid:SetPoint("TOPLEFT", section.Content, "TOPLEFT", 0, 0)
	grid:SetSize(width, GROUP_HEIGHT)
	grid.section, grid.child, grid.scrollFrame = section, manager.ScrollChild, manager.ScrollFrame
	grid.boxWidth = math.floor((width - (COLUMNS - 1) * COLUMN_GAP) / COLUMNS)
	grid.CellBoxes, grid.Headers = {}, {}

	-- The section's collapsed warning (decision W3): shown while a seated
	-- member has the red border, read from the drawn cells. Draw ends in
	-- SetSectionCollapsed, which asks again (Shared.UpdateSectionWarning), so
	-- it follows every change of the plan, the roster and the cells. Our own
	-- section frame (Shared.BuildSection), so these are fields of ours.
	section.warningTitle = L.RAID_GROUPS_COLLAPSED_TITLE
	section.warningText = L.RAID_GROUPS_COLLAPSED_TOOLTIP
	function section:IsAtDefaults()
		for _, box in ipairs(grid.CellBoxes) do
			if box:IsShown() and Misfits(box) then
				return false
			end
		end
		return true
	end

	-- The line for the members with no cell (RS12): hover only, as the shared
	-- tooltip icon is (LFGF.CreateTooltipIcon), so no click or drag starts
	-- on it and a drag held over it finds no box.
	local line = CreateFrame("Frame", nil, grid)
	line:SetMouseMotionEnabled(true)
	line:SetMouseClickEnabled(false)
	local text = line:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	text:SetPoint("LEFT", line, "LEFT", 0, 0)
	text:SetJustifyH("LEFT")
	line.Text = text
	line.members = {}
	line:SetScript("OnEnter", ShowNotVisibleTooltip)
	line:SetScript("OnLeave", GameTooltip_Hide)
	line:Hide()
	grid.NotVisibleLine = line

	-- The dragged member, following the cursor above everything, taking no
	-- mouse so the boxes under it are found (Blizzard's ScrollBox drag uses the
	-- same proxy shape, ScrollUtil.lua).
	local proxy = CreateFrame("Frame", nil, UIParent)
	proxy:SetFrameStrata("DIALOG")
	proxy:EnableMouse(false)
	BuildArt(proxy, grid.boxWidth)
	proxy:Hide()
	grid.Proxy = proxy

	-- The frame a drag is handed to (StartDrag): a child of the grid, so it is
	-- shown while the tab is, as Blizzard's ScrollBox keeps its DragDelegate
	-- (ScrollUtil.lua, ScrollBoxDragBehavior:Init). The release ends the drag
	-- here.
	local delegate = CreateFrame("Frame", nil, grid)
	delegate:SetScript("OnDragStop", function() grid:FinishDrag() end)
	grid.DragDelegate = delegate

	-- Only the left button's release ends the drag, the button it started
	-- with (RegisterForDrag above): GLOBAL_MOUSE_UP fires for every button
	-- (its payload, SystemDocumentation.lua), and a right-click must not drop
	-- the player. Blizzard's Cooldown Manager reads the button the same way
	-- (CooldownViewerSettings.lua, OnGlobalMouseUp).
	grid:SetScript("OnEvent", function(self, _, button)
		if button == "LeftButton" then
			self:FinishDrag()
		end
	end)
	manager:HookScript("OnHide", function() grid:CancelDrag() end)

	-- Anyone the roster lists with no place yet is placed before the first
	-- draw, so the grid never opens on a member it has not seated.
	LFGF.PlaceRaidMembers()
	-- Redrawn at once, a drag held or not (G70): the drag lives on the
	-- delegate, and the drop reads the plan.
	EventRegistry:RegisterCallback(LFGF.EVENT_RAID_PLAN_CHANGED, function()
		grid:Draw()
	end, grid)

	grid:Draw()
	return grid
end
