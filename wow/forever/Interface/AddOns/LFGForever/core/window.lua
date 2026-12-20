-- LFGForever -- core/window.lua
--
-- The window /lfg opens, shaped after Blizzard's own Group Finder.
--
-- THE SHAPE IS NOT THE OBVIOUS ONE. LFGParentFrame carries no chrome at all: it
-- is a bare Frame holding a close button, a portrait and tabs
-- (Mainline/Blizzard_LFGVanilla_ParentFrame.xml:29-32). The visible border,
-- title bar and portrait ring come from whichever TAB PANEL is showing, and each
-- of those inherits PortraitFrameTemplateNoCloseButton with setAllPoints="true"
-- (Blizzard_LFGVanilla_Listing.xml:278, Browse.xml:378, WhoList.xml:89).
--
-- That two-layer split is reproduced here even though there is only one content
-- panel (the Filters / Whispers tabs live inside it, core/filterpanel.lua),
-- because it is what lets window-level tabs be added later by swapping the
-- panel instead of rebuilding the frame.
--
-- Templates used, each confirmed to load on camelot with
-- `element_check.py template <Name>`:
--   PortraitFrameTemplateNoCloseButton  SharedUIPanelTemplates.xml:656
--   UIPanelCloseButtonNoScripts         SharedUIPanelTemplates.xml (the art of
--                                       UIPanelCloseButton, :148, without its
--                                       OnClick)
--   PanelDragBarTemplate                SharedUIPanelTemplates.xml:1628
-- Deliberately NOT used: any LFG* template. They live inside the LoadOnDemand
-- Blizzard_GroupFinder_VanillaStyle, so CreateFrame against them errors until
-- that addon is pulled in.
--
-- COMPACT MODE (section below): a toggle left of the Filters tab hides the
-- filter column and narrows the window; the search row moves over the list.
-- .claude/rules/compact-mode.md
local _, LFGF = ...
-- Every word this file shows, from core/locale.lua (loaded first).
local L = LFGF.L

local FRAME_NAME = "LFGForeverFrame"

-- 1165 x 692, or 1165 x 728 while Enable advanced messaging is on. The width
-- is WeeklyRewardsFrame's (Blizzard_WeeklyRewards.xml), picked as a real
-- Blizzard panel of this size rather than an arbitrary number. The height is
-- what the filter column needs, by the author's choice: the panels' top and
-- bottom insets (60 + 26, INSET_TOP and INSET_BOTTOM below), the Filters
-- tab's stack (the search row, then Find groups, Find players with its
-- Dungeon distance row, Find players by class and Miscellaneous with their
-- gaps: about 590 with ~16 titles, 626 with the Add to whispers row,
-- core/filterpanel.lua), and about 16 free under the last section. The
-- other tabs scroll, so they set no minimum.
-- The titles' height is GameFontNormalLarge's line (16 in the font, 17 on
-- Chinese clients, Fonts.xml SystemFont_Shadow_Large), which no source
-- measures, so the fit is confirmed in the client.
-- .claude/rules/groupfinder-window.md, *Resizing*;
-- .claude/rules/filter-miscellaneous-section.md, *The height*
--
-- It is also the SMALLEST the window gets: the player can make it bigger with
-- the grip in its bottom-right corner (BuildResizeButton below), never smaller.
-- The content panel is anchored with SetAllPoints rather than sized -- its rect
-- is DERIVED from the parent's -- so the chrome, the title and the close button
-- follow a resize with no other edit.
--
-- At this width the window no longer fits every screen, which is what the
-- fit on show (FitToScreen below) is for.
local WIDTH = 1165

-- The full window's height, by the author's choice: 692 while Enable
-- advanced messaging is off, 728 while it is on, when Miscellaneous holds the
-- Add to whispers row (36 more: a 32 row and its 4 gap). Read through
-- FullHeight, never kept, so the window follows the setting at once.
-- .claude/rules/whisper-addition.md; .claude/rules/dungeon-distance-filter.md
local FULL_HEIGHT, ADVANCED_MESSAGING_HEIGHT = 692, 728

--- The full window's default and smallest height for the setting as it is now.
local function FullHeight()
	if LFGF.AdvancedMessaging() == true then
		return ADVANCED_MESSAGING_HEIGHT
	end
	return FULL_HEIGHT
end

-- Compact mode's smallest height, 610 by the author's choice: it has no
-- filter column, so the Filters tab's stack sets nothing there. Its height
-- before any compact resize still follows the full window's (ModeSize).
-- .claude/rules/groupfinder-window.md, *Back to 692 for the class section*
local COMPACT_MIN_HEIGHT = 610
-- Addon identity lives in core/main.lua, which the .toc loads first.
local TITLE = LFGF.TITLE

-- The addon's icon also lives in core/main.lua; both the window's portrait and
-- the tab on Blizzard's Group Finder read it from there.

-- NOT A UI PANEL. This window used to be registered with Blizzard's panel
-- manager (RegisterUIPanel, area "left"), and that registration cost three
-- things the player asked for:
--
--   * it could not be moved: on every panel show or hide the manager clears a
--     left-area panel's anchors and writes its own TOPLEFT
--     (UIParentPanelManager.lua:643-644), so a drag lost to the next panel;
--   * it could not be opened or closed in combat: ShowUIPanel and HideUIPanel
--     refuse addon code under InCombatLockdown (:852-861);
--   * it touched other windows: a left panel with allowOtherPanels = 0
--     replaces whatever holds the left slot (:387-404), and the centre-panel
--     alternative closes every panel and every UISpecialFrames window when it
--     opens (:288-292).
--
-- So it is a plain frame, as every addon window in examples/ is: Show() and
-- Hide(), Escape through UISpecialFrames, its own position. Blizzard's panels
-- open and close beside it and it never closes one of them. See
-- .claude/rules/groupfinder-window.md, "Why it is not a UI panel".

-- The extra room the fit leaves around the window: the panel manager's own
-- default checkFit buffers, CHECK_FIT_DEFAULT_EXTRA_WIDTH / _HEIGHT
-- (UIParentPanelManager.lua:29-30), so the window shrinks exactly where it did
-- while it was a checkFit panel.
local FIT_EXTRA_WIDTH, FIT_EXTRA_HEIGHT = 20, 20

-- THE SAVED POSITION is LFGForeverDB.windowX / windowY: the offset of the
-- window's CENTRE from the screen's (UIParent's) centre, in UIParent units.
-- Account-wide, like every other key in the table.
--
-- WITH NOTHING SAVED -- a first install, or after Reset -- the window is centred
-- across, with its TOP where Blizzard's Group Finder's top sits (the author's
-- choice: the screen centre sat too low). A left UI panel's top is the
-- manager's TOP_OFFSET, -116 below the top of the screen (UIPanelLayoutFrame.lua
-- :3), passed through ClampUIPanelY, which moves a tall panel up until its
-- bottom is 140 above the screen's bottom, but never above -10
-- (UIParentPanelManager.lua:641-644, :1007-1019). The window asks those same
-- globals about ITSELF (see DefaultTop), so it lands where LFGParentFrame would.
-- The literal is the fallback if they are ever missing.
local DEFAULT_TOP_OFFSET = -116

-- Frames are never garbage collected, so this is built once and reused.
local window

-- COMPACT MODE: the filter column hidden and the window that much narrower,
-- Category, Activity and Search at the top of the players list instead
-- (SetCompact, below). SAVED PER CHARACTER (compactMode), by the author's
-- decision: every switch writes it, and the window is built in the mode this
-- character last left it. Its SIZE is saved, apart from the full window's
-- (compactWindowWidth / Height); its PLACE is the full window's, sharing the
-- top-left corner. This flag is what the window is in now; false until the
-- window is built.
-- .claude/rules/compact-mode.md
local compact = false
-- What Compact mode takes off the window, in its own units: the filter
-- panel's width and the gutter before it. Set when the columns are built:
-- the filter panel widens for a language pack's longer words.
local filterColumnWidth = 0

-- THE CONTENT SPLIT
-- -----------------
-- Two InsetFrameTemplate panels side by side: the group/player list on the
-- left, filters on the right.
--
-- The template is Blizzard's own words -- "the inner frame used for content by
-- many panels" (SharedUIPanelTemplates.xml:386) -- and contributes a tiled
-- marble background plus a nine-slice border (:389-402). Two of them with a
-- gutter between therefore read as two separate wells with no custom art at
-- all. TradeFrame does exactly this for its two item columns
-- (TradeFrame.xml:282-378, left x 4..166 and right x 175..338).
--
-- The ANCHORING is the Settings recipe (Blizzard_SettingsPanel.xml:58-70),
-- mirrored: there the fixed-width column is on the left and the flexible one
-- fills what is left; here the filters are the fixed column on the right.
--
-- What that buys: the list is given NO width. It is anchored to Content's left
-- edge and to the filter panel's left edge, and two opposite anchors fully
-- determine a rect (see .claude/context/patterns-ui.md). So the list absorbs
-- every width change the window ever makes, for free -- the same property that
-- made widening the window a one-constant edit.

-- The filter panel's own width lives in core/filterpanel.lua, because how much
-- room filters need is a question about filters. At the window's 1165 its 600
-- leaves ~546 for the list (1155 usable after the insets, minus 600, minus the
-- gutter below). A wider window keeps the filters at 600 and gives the list
-- everything else, by the author's decision.

-- The gap between the two insets. TradeFrame puts its two columns 9 apart
-- (TradeFrame.xml:342 x=4..166, :285 x=175..338).
local PANEL_GUTTER = 9

-- The content region inside a portrait-style frame, taken from
-- ButtonFrameTemplate's own $parentInset (SharedUIPanelTemplates.xml:713-718):
-- TOPLEFT (4, -60), BOTTOMRIGHT (-6, 26). Reusing Blizzard's numbers means the
-- split lines up with every other window of this shape instead of floating at
-- offsets invented here. -60 clears the title bar; 26 leaves a footer strip for
-- buttons later.
local INSET_LEFT, INSET_TOP = 4, -60
local INSET_RIGHT, INSET_BOTTOM = -6, 26

--- Place the two content columns. Each panel is BUILT by its own file --
--- core/listpanel.lua and core/filterpanel.lua -- which return it unanchored;
--- the arrangement is this file's job, so the whole layout reads in one place.
local function BuildContentPanels(content)
	-- Fixed column first: the flexible one is anchored to it. Its tab strip
	-- shares a band with Report a bug, which is built first so the panel can
	-- keep its width clear (MeasureLayout, core/filterpanel.lua).
	local filter = LFGF.CreateFilterPanel(content, content.ReportBug:GetWidth())
	filter:SetPoint("TOPRIGHT", content, "TOPRIGHT", INSET_RIGHT, INSET_TOP)
	filter:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", INSET_RIGHT, INSET_BOTTOM)
	content.FilterPanel = filter
	-- Its width is the measured one, a plain number of ours (MeasureLayout,
	-- core/filterpanel.lua), never read back from the frame.
	filterColumnWidth = filter.Layout.panelWidth + PANEL_GUTTER

	-- The list gets no width from anywhere -- see core/listpanel.lua. TOPLEFT
	-- against the content region and BOTTOMRIGHT against the filter panel's left
	-- edge is the whole layout.
	local list = LFGF.CreateListPanel(content)
	list:SetPoint("TOPLEFT", content, "TOPLEFT", INSET_LEFT, INSET_TOP)
	list:SetPoint("BOTTOMRIGHT", filter, "BOTTOMLEFT", -PANEL_GUTTER, 0)
	content.ListPanel = list

	-- The filter panel restored the saved Filters tab as it was built; the list
	-- starts filtered the same way, so the two agree before the first Search.
	-- Handed over HERE rather than over EventRegistry because the list does
	-- not exist yet while the filter panel is being built; the window already
	-- wires the two columns together, and neither panel learns of the other.
	-- Not a search: no spinner, no query. See .claude/rules/saved-filters.md.
	list:UseFilters(filter:CurrentFilters())

	-- Both whispers read the activities ticked in the filter panel
	-- (core/main.lua): the invite whisper names them when the player has no
	-- listing, and Ask to Join names the group's ticked ones. The list panel's
	-- buttons ask main.lua, and main.lua asks the filter panel through this,
	-- so the two panels still never learn of each other. Read at click time,
	-- so a tick counts before any Search.
	LFGF.SetActivityFilterSource(function() return filter:SelectedActivityIDs() end)
end

-- The side tab strip, mirroring Blizzard's own so a player can move between all
-- four views from whichever window is open. The first three are LINKS to
-- Blizzard's finder, not alternative states of this window.
--
-- Metadata transcribed from ParentFrame.xml:94-121: the icons are the
-- iconTexture KeyValues, the tooltips are the LFG_LIST_TAB_* globals
-- (GlobalStrings/enUS.lua:13678-13680), and `tab` is the index
-- LFGVanilla_ToggleFrame takes -- 1 Listing, 2 Browse, 3 Who List.
-- Each tooltip is Blizzard's own tab name by default (LFG_LIST_TAB_1..3,
-- through core/locale.lua), so it names the tab it opens in the client's words.
local BLIZZARD_TABS = {
	{ key = "ListingTab",    tab = 1, icon = "Interface\\ICONS\\INV_SideTab_GroupFinder_c60",
	  tooltip = L.TAB_CREATE_LISTING },
	{ key = "BrowsingTab",   tab = 2, icon = "Interface\\ICONS\\INV_SideTab_GroupBrowsing_c60",
	  tooltip = L.TAB_GROUP_BROWSER },
	{ key = "WhoListingTab", tab = 3, icon = "Interface\\ICONS\\INV_SideTab_WhoList_c60",
	  tooltip = L.TAB_WHO_LIST },
}

--- Hand off to Blizzard's Group Finder on `tab`.
---
--- LFGVanilla_ToggleFrame rather than LFGVanilla_ShowFrame, because it carries
--- Blizzard's own guards (ParentFrame.lua:144-148): it refuses when
--- GetPremadeGroupFinderStyle() is not Vanilla, or CanPlayerUsePremadeGroup() is
--- false. ShowFrame checks neither. Letting Blizzard decide is both less code
--- and the behaviour that stays correct if those rules change.
---
--- Their window opens beside this one, which stays open: this window is not
--- a UI panel, so the manager neither replaces it nor pushes it.
---
--- TAINT, stated plainly because it is the cost of this feature: the call runs
--- from our handler, so Blizzard's tab-switch code executes inside a tainted
--- stack, and LFGBrowseMixin:OnShow / LFGListingMixin:OnShow read data whose
--- getters are SecretArguments = "AllowedWhenUntainted". This is the same shape
--- as Blizzard's own TOGGLEGROUPFINDER binding, and it is unavoidable for any
--- addon-initiated tab switch -- there is no way to launder taint. See
--- .claude/rules/groupfinder-blizzard-tab.md.
---
--- KNOWN COST, reproduced in the client: Blizzard's OnShow writes
--- LFGParentFrame.selectedTab inside this call (ParentFrame.lua:56-57 ->
--- SharedUIPanelTemplates.lua:442), and LFGVanilla_ToggleFrame reads that
--- field before ShowUIPanel (:138). After one of these side tabs is used, the
--- player's own Group Finder key is refused in combat
--- (UIParentPanelManager.lua:854-861) until they click one of Blizzard's tabs.
--- The whisper log's Location link used to come through here too and no longer
--- does, for that reason: it pre-fills /who in chat instead.
function LFGF.GoToBlizzardTab(tab)
	-- Blizzard's own words at UIParentPanelManager.lua:852:
	--     "We no longer allow addons to show or hide UI panels in combat."
	-- CheckProtectedFunctionsAllowed (:853-861) refuses when InCombatLockdown()
	-- is true and the caller is not secure -- which an addon never is -- and
	-- prints INTERFACE_ACTION_BLOCKED naming this addon. This window is not a UI
	-- panel, so it opens in combat; Blizzard's Group Finder IS one, so the side
	-- tabs that open it check first and say a sentence of ours instead.
	if InCombatLockdown() then
		LFGF.Print(L.COMBAT_WINDOW)
		return
	end

	-- The finder is LoadOnDemand, so /lfg can have opened this window while it is
	-- still unloaded and LFGVanilla_ToggleFrame does not exist yet.
	-- GroupFinderVanillaStyle_LoadUI is always available: its file is [Bootstrap]
	-- (Blizzard_GroupFinder_VanillaStyle_Bootstrap.lua:3-5).
	if not LFGVanilla_ToggleFrame then
		GroupFinderVanillaStyle_LoadUI()
	end

	if LFGVanilla_ToggleFrame then
		LFGVanilla_ToggleFrame(tab)
	end
end

local function BuildSideTabs(frame)
	local previous

	local function AddTab(key)
		local t = CreateFrame("Frame", nil, frame, "LargeSideTabButtonTemplate")
		t.Icon:SetSize(30, 30)
		t:SetFillToInterior(true)

		if previous then
			t:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -2)
		else
			-- ParentFrame.xml:100 -- the strip hangs off the frame's TOPRIGHT.
			t:SetPoint("TOPLEFT", frame, "TOPRIGHT", 0, -60)
		end

		frame[key] = t
		previous = t
		return t
	end

	for _, info in ipairs(BLIZZARD_TABS) do
		local t = AddTab(info.key)
		-- SetTexture plus the crop Blizzard applies to a square ICONS file
		-- (LFGParentFrameRightTabMixin:OnLoad, ParentFrame.lua:101-112).
		t.Icon:SetTexture(info.icon)
		t.Icon:SetTexCoord(0.03125, 0.96875, 0.03125, 0.96875)
		t.tooltipText = info.tooltip
		t:SetChecked(false)
		t:SetCustomOnMouseUpHandler(function(_, button, upInside)
			if button == "LeftButton" and upInside then
				LFGF.GoToBlizzardTab(info.tab)
			end
		end)
	end

	-- This window's own tab, checked because this window IS that view. It takes
	-- no click handler: there is nowhere to go.
	local own = AddTab("BetterTab")
	own.Icon:SetAtlas(LFGF.ICON_ATLAS)
	own.tooltipText = TITLE
	own:SetChecked(true)
end

--- The saved centre offset, or nothing when there is no usable one.
--- DEFENSIVE, like every reader of LFGForeverDB: it is a file on disk, and a
--- string, a NaN or an infinity must not reach SetPoint (LFGF.IsFiniteNumber,
--- core/main.lua). Both values or neither -- half a position is not one.
local function SavedPosition()
	local x, y = LFGF.SavedValue("windowX"), LFGF.SavedValue("windowY")
	if LFGF.IsFiniteNumber(x) and LFGF.IsFiniteNumber(y) then
		return x, y
	end
	return nil
end

--- The window's scale, or 1 if it cannot be read. GetScale is
--- SecretReturnsForAspect Scale (SimpleFrameAPIDocumentation.lua:620); nothing
--- here gives the window a secret scale, but a secret would error in the
--- division below.
local function ReadableScale(frame)
	local scale = LFGF.ReadableNumbers(frame:GetScale())
	if scale == nil or scale <= 0 then
		return 1
	end
	return scale
end

-- THE SAVED SIZE is LFGForeverDB.windowWidth / windowHeight, in the window's
-- own units (before the fit scales it), account-wide. Both values or neither:
-- a hand edit that leaves one, or anything that is not a finite number, is
-- unusable, and the window opens at the default size.
--
-- A USABLE VALUE BELOW ITS MINIMUM IS RAISED TO IT, and the other is kept,
-- by the author's decision (groupfinder-window.md, *Resizing*). The default
-- height grows when the filter column gains a row, so a size an older
-- version saved can be a real choice and still short of the new minimum;
-- throwing it away would lose the player's width too. The saved values are
-- left as they are until the next resize writes new ones.
--
-- This is the FULL window's size, in either mode: Compact mode's is apart
-- (ModeSize), and the full window's place is measured from this one.
local function SavedSize()
	local width, height = LFGF.SavedValue("windowWidth"), LFGF.SavedValue("windowHeight")
	if LFGF.IsFiniteNumber(width) and LFGF.IsFiniteNumber(height) then
		return math.max(width, WIDTH), math.max(height, FullHeight())
	end
	return WIDTH, FullHeight()
end

--- The smallest Compact mode gets: the default full window less the filter
--- column, and COMPACT_MIN_HEIGHT (556 x 610 in English), but never narrower
--- than the search row it carries needs -- the row's own width, its padding
--- each side and the content insets -- which matters only if a language pack
--- widened the filter panel a long way.
local function CompactMinimumSize()
	local rowRoom = INSET_LEFT - INSET_RIGHT + 2 * LFGF.FilterShared.ROW_PADDING
		+ LFGF.SEARCH_ROW_WIDTH
	return math.max(WIDTH - filterColumnWidth, rowRoom), COMPACT_MIN_HEIGHT
end

--- The smallest the window may be in the mode it is in.
local function MinimumSize()
	if compact then
		return CompactMinimumSize()
	end
	return WIDTH, FullHeight()
end

--- The size the window takes in the mode it is in. The full window's is
--- SavedSize. Compact mode's is its own saved size, by the author's decision
--- (2026-11-23) -- the same rules as the full window's: both or neither,
--- finite, raised to the minimum -- and until there is one, the full size
--- less the filter column, so the list keeps its width.
local function ModeSize()
	if not compact then
		return SavedSize()
	end
	local minWidth, minHeight = CompactMinimumSize()
	local width, height = LFGF.SavedValue("compactWindowWidth"), LFGF.SavedValue("compactWindowHeight")
	if LFGF.IsFiniteNumber(width) and LFGF.IsFiniteNumber(height) then
		return math.max(width, minWidth), math.max(height, minHeight)
	end
	local fullWidth, fullHeight = SavedSize()
	return math.max(fullWidth - filterColumnWidth, minWidth), fullHeight
end

--- How far this window's centre is from the FULL window's centre, in its own
--- units, when the two share their top-left corner: half the difference in
--- size, rightwards and upwards. Nothing in the full window. In Compact mode
--- -- narrower, and maybe of another height -- it is what keeps the left edge
--- and the top where the full window has them, so the saved place
--- (windowX / windowY, always the full window's centre) serves both modes.
local function OffsetFromFull(frame)
	local fullWidth, fullHeight = SavedSize()
	local width, height = LFGF.ReadableNumbers(frame:GetSize())
	if width == nil then
		return 0, 0
	end
	return (width - fullWidth) / 2, (fullHeight - height) / 2
end

--- Put the window where the full window's centre is (x, y) from the screen's
--- centre, in UIParent units: there itself in the full window, sharing that
--- window's top-left corner in Compact mode (OffsetFromFull). One anchor,
--- replaced each time. SetPoint offsets are in the frame's OWN scaled units,
--- which is why they are divided by the scale -- what the panel manager does
--- with every placement (UIParentPanelManager.lua:644, :696).
local function Place(frame, x, y)
	local scale = ReadableScale(frame)
	local dx, dy = OffsetFromFull(frame)
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", UIParent, "CENTER", x / scale + dx, y / scale + dy)
end

--- Where Blizzard's panel manager would put this window's top, from the top of
--- the screen, in UIParent units. GetUIPanelLayoutAttribute and ClampUIPanelY
--- are globals of the always-loaded Blizzard_UIParentPanelManager
--- (`element_check.py global` -> loads on camelot). On a frame that is not a
--- registered panel, GetUIPanelHeight -- which ClampUIPanelY calls -- falls back
--- to the frame's own height times its scale (UIParentPanelManager.lua:968-985),
--- so it measures this window as it is now, after the fit.
local function DefaultTop(frame)
	if not (GetUIPanelLayoutAttribute and ClampUIPanelY) then
		return DEFAULT_TOP_OFFSET
	end
	local top = LFGF.ReadableNumbers(
		ClampUIPanelY(frame, GetUIPanelLayoutAttribute("TOP_OFFSET") or DEFAULT_TOP_OFFSET))
	if type(top) ~= "number" then
		return DEFAULT_TOP_OFFSET
	end
	return top
end

--- Centred across, the top at DefaultTop. Divided by the scale for the same
--- reason as Place, and as the manager does (UIParentPanelManager.lua:644).
--- In Compact mode the full window's default left edge is kept: the TOP
--- point is moved by OffsetFromFull's x. The top is measured for the window
--- as it is, which differs from the full window's only on a screen short
--- enough for ClampUIPanelY to move it.
local function PlaceAtDefault(frame)
	local scale = ReadableScale(frame)
	local dx = OffsetFromFull(frame)
	frame:ClearAllPoints()
	frame:SetPoint("TOP", UIParent, "TOP", dx, DefaultTop(frame) / scale)
end

--- Where the window belongs now: the saved position, or the default.
local function Restore(frame)
	local x, y = SavedPosition()
	if x == nil then
		PlaceAtDefault(frame)
	else
		Place(frame, x, y)
	end
end

--- Where the FULL window's centre is now, as an offset from the screen's
--- centre in UIParent units -- or nothing, if that cannot be read. In Compact
--- mode, the centre of the full window sharing this one's top-left corner
--- (Place, the other way round).
---
--- GetCenter is MayReturnNothing and SecretWhenAnchoringSecret
--- (SimpleScriptRegionAPIDocumentation.lua:145). Neither is expected for this
--- window, but either would error in the arithmetic, so every value is checked
--- (LFGF.ReadableNumbers) BEFORE anything else touches it.
local function CurrentPosition(frame)
	local centerX, centerY = frame:GetCenter()
	local parentX, parentY = UIParent:GetCenter()
	centerX, centerY, parentX, parentY = LFGF.ReadableNumbers(centerX, centerY, parentX, parentY)
	if centerX == nil then
		return nil
	end
	local scale = ReadableScale(frame)
	local dx, dy = OffsetFromFull(frame)
	return (centerX - dx) * scale - parentX, (centerY - dy) * scale - parentY
end

--- After a drag: save where the window was dropped and take the anchor back.
---
--- The anchor StartMoving leaves behind is the client's choice, and the
--- sources do not say what it is; re-anchoring makes it ours again.
--- SetUserPlaced(false) keeps the client's own position cache out of it:
--- StartMoving marks the frame user-placed, and Blizzard clears the flag after
--- a drag "So that we don't save the position" (FloatingChatFrame.xml:680-682).
---
--- If the drop position cannot be read, nothing is saved and the window goes
--- back to the last saved position (or the default). The next readable drag
--- saves as usual.
local function SavePosition(frame)
	frame:SetUserPlaced(false)

	local x, y = CurrentPosition(frame)
	if x == nil then
		Restore(frame)
		return
	end
	LFGF.SaveValue("windowX", x)
	LFGF.SaveValue("windowY", y)
	Place(frame, x, y)
end

--- The window's centre and size, in its own units, or nothing if any of them
--- cannot be read. GetCenter is MayReturnNothing, and both GetCenter and
--- GetSize are SecretWhenAnchoringSecret (SimpleScriptRegionAPIDocumentation
--- .lua:145, :276), so every value is checked before any arithmetic.
local function ReadableRect(frame)
	local centerX, centerY = frame:GetCenter()
	local width, height = frame:GetSize()
	return LFGF.ReadableNumbers(centerX, centerY, width, height)
end

--- Before a resize: pin the window's TOPLEFT where it is, so the corner under
--- the cursor is the one that moves and the top-left stays put, as Blizzard's
--- resizable windows do (the chat frames, the Damage Meter -- all anchored by
--- a corner). The resize grip calls this as the window's onResizeStartCallback
--- just before StartSizing (SharedUIPanelTemplates.lua:1693-1714); false stops
--- the resize from starting, which is the answer when the window cannot be
--- read. GetCenter and SetPoint offsets are in the same units, the window's
--- own, so the corner is the centre less half the size.
local function PinTopLeft(frame)
	local centerX, centerY, width, height = ReadableRect(frame)
	if centerX == nil then
		return false
	end
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", centerX - width / 2, centerY + height / 2)
	return true
end

--- After a resize: save the new size, as the size of the mode the window is
--- in (Compact mode's apart, by the author's decision), then the centre it
--- moved to (the top-left stayed, so the centre did not) with SavePosition,
--- which also takes the anchor back and keeps the client's layout cache out
--- of it. In that order: SavePosition measures the full window's place from
--- the full window's size. If the size cannot be read, the saved one is kept.
local function SaveSize(frame)
	local _, _, width, height = ReadableRect(frame)
	if width ~= nil then
		LFGF.SaveValue(compact and "compactWindowWidth" or "windowWidth", width)
		LFGF.SaveValue(compact and "compactWindowHeight" or "windowHeight", height)
	end
	SavePosition(frame)
end

--- Scale the window down if it would not fit the screen, then put it where it
--- was saved, or at the default. In that order: the saved offset is divided by
--- the scale, and the default's clamp measures the scaled height.
---
--- FrameUtil.UpdateScaleForFit is what the panel manager's checkFit calls
--- (FrameUtil.lua:162-179, via UIParentPanelManager.lua:245-246, :983-985):
--- SetScale(1), then the smaller of the two fit ratios if the window is too
--- big. `element_check.py global FrameUtil` -> Blizzard_SharedXMLBase, loads
--- on camelot.
local function FitAndPlace(frame)
	FrameUtil.UpdateScaleForFit(frame, FIT_EXTRA_WIDTH, FIT_EXTRA_HEIGHT)
	Restore(frame)
end

--- The title bar is the drag handle, and nothing else is: a drag that started
--- on a list row or a checkbox would fight the control under it.
---
--- PanelDragBarTemplate is Blizzard's own title-bar drag handle
--- (SharedUIPanelTemplates.xml:1628-1640, mixin at SharedUIPanelTemplates.lua
--- :1537-1633), used by ColorPickerFrame and EventTrace. It moves its parent
--- unless told otherwise, so Init points it at the outer window.
---
--- It covers TitleContainer, the portrait frame's own title strip -- x 58 to
--- -24, 20 tall (SharedUIPanelTemplates.xml:600-604) -- which stops short of
--- the portrait on the left and the close button on the right.
---
--- The save is a HookScript on OnDragStop, not the template's stop callback:
--- the callback runs BEFORE its StopMovingOrSizing (:1583-1605), while a hook
--- runs after the whole script, when the move has ended.
local function BuildDragBar(frame, content)
	local dragBar = CreateFrame("Button", nil, content, "PanelDragBarTemplate")
	dragBar:SetAllPoints(content.TitleContainer)
	dragBar:Init(frame)
	dragBar:HookScript("OnDragStop", function()
		SavePosition(frame)
	end)
	frame.DragBar = dragBar
end

-- REPORT A BUG, in the header: the strip under the title bar
-- (TopTileStreaks, y -21 down, SharedUIPanelTemplates.xml:634-640), at its
-- right end, above the filter panel. Blizzard's camelot Group Browser puts
-- its 16-high gear in the same strip, at TOPRIGHT (-12, -32)
-- (Blizzard_LFGVanilla_Browse.xml:593-596). Ours sits at the same height and
-- ends where LFG Forever's settings gear below it ends: the filter panel's
-- right edge (INSET_RIGHT) less its row padding. Below the title bar, so the
-- drag bar never takes its clicks; above the panels (INSET_TOP).
--
-- The icon is Blizzard's own bug, a FILE that only Blizzard's PTR issue
-- reporter uses (Blizzard_PTRFeedback_FrameTemplates.xml:11, OnlyBetaAndPTR),
-- so whether the live client ships it is a client check.
-- .claude/rules/report-bug-header.md
local REPORT_BUG_ICON_FILE = "Interface\\HelpFrame\\HelpIcon-Bug"
local REPORT_BUG_ICON_SIZE = 16
local REPORT_BUG_ICON_TO_TEXT_GAP = 2
local REPORT_BUG_HEIGHT = 16
local REPORT_BUG_TOP = -32

--- The header's Report a bug: one Button holding the icon and the words, sized
--- to both so the whole of it is clickable. The words are the button's own
--- font string, in LFGF.CreateRowLink's fonts, so the engine turns them white
--- on hover with no script -- as the filter sections' headers do
--- (BuildHeader, core/filterpanel_shared.lua). A left click opens the Report
--- a bug popup (core/main.lua), which plays its own sound; a Button answers
--- left clicks only by default. No combat check: the popup has none.
local function BuildReportBug(content)
	local button = CreateFrame("Button", nil, content)

	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetTexture(REPORT_BUG_ICON_FILE)
	icon:SetSize(REPORT_BUG_ICON_SIZE, REPORT_BUG_ICON_SIZE)
	icon:SetPoint("LEFT", button, "LEFT", 0, 0)
	button.Icon = icon

	local text = button:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	text:SetPoint("LEFT", icon, "RIGHT", REPORT_BUG_ICON_TO_TEXT_GAP, 0)
	button:SetFontString(text)
	button:SetNormalFontObject(GameFontNormalSmall)
	button:SetHighlightFontObject(GameFontHighlightSmall)
	button:SetText(L.REPORT_BUG)
	-- Measured after SetText: our own string, never secret.
	button:SetSize(REPORT_BUG_ICON_SIZE + REPORT_BUG_ICON_TO_TEXT_GAP + text:GetStringWidth(),
		REPORT_BUG_HEIGHT)
	button:SetPoint("TOPRIGHT", content, "TOPRIGHT",
		INSET_RIGHT - LFGF.FilterShared.ROW_PADDING, REPORT_BUG_TOP)

	button:SetScript("OnEnter", function(self)
		LFGF.ShowTooltip(self, L.SETTINGS_REPORT_BUG_LABEL, L.SETTINGS_REPORT_BUG_TOOLTIP)
	end)
	button:SetScript("OnLeave", GameTooltip_Hide)
	button:SetScript("OnClick", function()
		LFGF.ShowReportBug()
	end)

	content.ReportBug = button
end

--- The resize grip: Blizzard's PanelResizeButtonTemplate
--- (Mainline/SharedUIPanelTemplates.xml:1642, mixin SharedUIPanelTemplates.lua
--- :1635-1778), the one Event Trace uses, at Event Trace's offsets
--- (Blizzard_EventTrace.xml:183-187), in the footer strip under the columns.
--- `element_check.py template PanelResizeButtonTemplate` -> loads on camelot.
---
--- Init(target, minWidth, minHeight): the minimums are required -- the mixin
--- compares against them unguarded -- and the maximums are left out, so there
--- is none. Init only holds the minimum while its own grip is held (it wraps
--- the target's OnSizeChanged); SetResizeBounds in BuildWindow gives the client
--- the same minimum.
---
--- The save is the stopped callback, which runs AFTER StopMovingOrSizing; the
--- target's onResizeStopCallback would run before it (:1699-1719).
---
--- No combat check: the window is a plain frame, like the drag bar's.
local function BuildResizeButton(frame, content)
	local grip = CreateFrame("Button", nil, content, "PanelResizeButtonTemplate")
	grip:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", -4, 4)
	grip:Init(frame, WIDTH, FullHeight())
	grip:SetOnResizeStoppedCallback(SaveSize)
	frame.onResizeStartCallback = function()
		return PinTopLeft(frame)
	end
	frame.ResizeButton = grip
end

--- Keep the window on the screen, side tabs included, so it can never be
--- dragged or restored somewhere it cannot be dragged back from.
---
--- The tab strip hangs off the window's TOPRIGHT at x 0 (BuildSideTabs), so it
--- reaches one tab's width past the window's own rect. A POSITIVE right inset
--- pushes the clamp edge outwards: Blizzard's own uses show the convention --
--- GMChat's (-35, 0, 30, 0) takes in buttons on its left and top
--- (Blizzard_GMChatUI.lua:37), the console's (-10, 10, 10, -10) a margin all
--- round (Blizzard_Console_AutoComplete.xml:125). The tab's width is set by
--- its template's OnLoad, from its atlas (SharedUIPanelTemplates.lua:328-331).
local function ClampToScreen(frame)
	local tabWidth = LFGF.ReadableNumbers(frame.BetterTab:GetWidth()) or 0
	frame:SetClampedToScreen(true)
	frame:SetClampRectInsets(0, tabWidth, 0, 0)
end

-------------------------------------------------------
---------- Compact mode
-------------------------------------------------------
-- THE TOGGLE is Blizzard's own, from its camelot Character frame, whose
-- button hides that window's right pane the same way: a 28x28 button with
-- the spellbook's page arrows, back to collapse and forward to expand, and an
-- ADD highlight (Camelot/CharacterFrame.xml:553-566, the arrows swapped at
-- Camelot/CharacterFrame.lua:325-337), the window's open and close sounds
-- (:286). Files, not atlases: that the client ships them rests on Blizzard's
-- camelot frame using them.
--
-- WHERE: in the full window, left of the Filters tab, at the tabs' middle --
-- the tab strip starts LFGF.FILTER_TAB_STRIP_INSET_X in from the filter panel
-- and a tab body is 36 high (uiframe-tab-left, AtlasInfo.lua), standing on the
-- panel's top. In Compact mode, at the same height on the window's right
-- edge, which is the list's, so it moves a little left; Report a bug, which
-- sat there, is hidden (the author's decision).
--
-- THE WARNING left of it, in Compact mode only, is a collapsed section's
-- (core/filterpanel_shared.lua): its icon, its title, a line of its own. It
-- shows while any filter is set (panel:AnyFilterSet).
-- .claude/rules/compact-mode.md
local TOGGLE_SIZE = 28
local TOGGLE_COLLAPSE_UP = "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up"
local TOGGLE_COLLAPSE_DOWN = "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Down"
local TOGGLE_EXPAND_UP = "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up"
local TOGGLE_EXPAND_DOWN = "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Down"
local TOGGLE_HIGHLIGHT = "Interface\\Buttons\\UI-Common-MouseHilight"
-- The toggle's centre above the panels' top edge. Half a tab body's 36
-- (18) sat about 2 px above the tab labels in the client, so 16, by eye.
local TOGGLE_ABOVE_PANELS = 16
local TOGGLE_TO_TABS_GAP = 2
local WARNING_TO_TOGGLE_GAP = 2
-- Below the compact search row and above the Groups list: the row is
-- ROW_PADDING in from the list's top, as it is from the filter panel's, and
-- the Search button overhangs the dropdowns by LFGF.SEARCH_ROW_OVERHANG.
local COMPACT_ROW_TO_LIST_GAP = 8

--- Point the toggle the way it acts, and put it where the mode has it.
local function LayOutToggle(frame)
	local content = frame.Content
	local toggle = frame.CompactToggle
	toggle:ClearAllPoints()
	if compact then
		toggle:SetPoint("RIGHT", content, "TOPRIGHT", INSET_RIGHT, INSET_TOP + TOGGLE_ABOVE_PANELS)
		toggle:SetNormalTexture(TOGGLE_EXPAND_UP)
		toggle:SetPushedTexture(TOGGLE_EXPAND_DOWN)
	else
		toggle:SetPoint("RIGHT", content.FilterPanel, "TOPLEFT",
			LFGF.FILTER_TAB_STRIP_INSET_X - TOGGLE_TO_TABS_GAP, TOGGLE_ABOVE_PANELS)
		toggle:SetNormalTexture(TOGGLE_COLLAPSE_UP)
		toggle:SetPushedTexture(TOGGLE_COLLAPSE_DOWN)
	end
end

-- THE AUTO-RESPOND LINE: while the Raid manager's Auto-respond is ON
-- (core/raidautorespond.lua), "Raid manager: ON", the Raid controls button's
-- own words, pulses in the header, so a player never forgets that every
-- whisper is being answered. Small and green: GameFontNormalSmall's size,
-- Report a bug's, in green (GameFontGreenSmall, FontStyles.xml), white under
-- the mouse. Left of the toggle in the full window; in Compact mode left of
-- the warning while it shows, else of the toggle. A left click opens the Raid
-- manager on Raid controls (LFGF.OpenRaidManager), expanding the window first.
-- The author's decisions (2026-12-01).
--
-- THE PULSE is an animation group of its own, not UIFrameFlash: that one keeps
-- its regions in Blizzard's shared FLASHFRAMES and fades them through
-- UIFrameFade (FrameUtil.lua), and a fade list that carried our taint broke
-- Blizzard's own chat fades in a dungeon (.claude/rules/chat-box-taint.md).
-- Blizzard pulses the same way: an Alpha animation in a BOUNCE group
-- (Mainline/LowHealthFrame.xml). It plays for as long as Auto-respond is ON;
-- whether hiding a region stops a playing group is not in the sources, so
-- every show starts it again if it stopped.
-- .claude/rules/raid-manager.md, *The pulsing header line*
local INDICATOR_HEIGHT = 16
local INDICATOR_GAP = 4
local PULSE_LOW_ALPHA = 0.35
local PULSE_SECONDS = 0.8

--- Put the Auto-respond line left of whatever is leftmost beside the toggle:
--- the warning while it shows (Compact mode, a filter set), else the toggle.
--- Run on every switch and whenever the warning comes or goes
--- (UpdateCompactWarning).
local function LayOutIndicator(frame)
	local warning = frame.CompactWarning
	local beside = warning:IsShown() and warning or frame.CompactToggle
	local indicator = frame.AutoRespondIndicator
	indicator:ClearAllPoints()
	indicator:SetPoint("RIGHT", beside, "LEFT", -INDICATOR_GAP, 0)
end

--- Show the warning in Compact mode while a filter is set; hide it, with a
--- tooltip it owns, otherwise -- the icon can go from under the mouse, and the
--- sources do not say a tooltip hides with its owner (TabSystemTemplates.lua
--- :73 hides it the same way). The Auto-respond line follows it.
local function UpdateCompactWarning(frame)
	local warning = frame.CompactWarning
	local show = compact and frame.Content.FilterPanel:AnyFilterSet() or false
	if not show and GameTooltip:IsOwned(warning) then
		GameTooltip:Hide()
	end
	warning:SetShown(show)
	LayOutIndicator(frame)
end

--- The window's minimum in the mode it is in, for the client and for the
--- grip. The grip keeps its own copy, read while it is held
--- (PanelResizeButtonMixin:Init, SharedUIPanelTemplates.lua:1637-1674): set as
--- its fields, because calling Init again would wrap the window's
--- OnSizeChanged once more on every switch. The grip is a frame of ours.
local function ApplyMinimumSize(frame)
	local width, height = MinimumSize()
	frame:SetResizeBounds(width, height)
	frame.ResizeButton.minWidth = width
	frame.ResizeButton.minHeight = height
end

--- Switch Compact mode on or off. Every piece is a plain frame of ours, so
--- this is allowed in combat (none of it is protected).
---
--- The filter panel is hidden WHOLE: its tabs, sections, Role Check and the
--- settings gear go with it (the author's decision). The list's right edge
--- moves to the content's, and the list keeps its width, as it is given none.
--- The search row's frame (the panel's sibling, core/filterpanel_search.lua)
--- moves to the list's top, ROW_PADDING in, as it sits on the panel; the list
--- starts below it. Then the window takes the mode's size and is fitted and
--- placed again, so the top-left corner stays where the full window has it.
---
--- Every switch is saved for this character, whoever makes it: the toggle,
--- [Rate them], the "Raid manager: ON" line, Reset (the author's decision).
--- True while compact, nil otherwise, as Auto-respond's is saved.
local function SetCompact(frame, on)
	if compact == on then
		return
	end
	compact = on
	LFGF.SaveValue("compactMode", on and true or nil)

	local content = frame.Content
	local filter, list, row = content.FilterPanel, content.ListPanel, content.FilterPanel.SearchRow
	local padding = LFGF.FilterShared.ROW_PADDING

	filter:SetShown(not on)
	row:ClearAllPoints()
	if on then
		list:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", INSET_RIGHT, INSET_BOTTOM)
		row:SetPoint("TOPLEFT", list, "TOPLEFT", padding, -padding)
		list:ReserveTop(padding + row:GetHeight() + LFGF.SEARCH_ROW_OVERHANG
			+ COMPACT_ROW_TO_LIST_GAP - LFGF.SCROLL_LIST_INSET)
	else
		list:SetPoint("BOTTOMRIGHT", filter, "BOTTOMLEFT", -PANEL_GUTTER, 0)
		row:SetPoint("TOPLEFT", filter, "TOPLEFT", padding, -padding)
		list:ReserveTop(0)
	end
	content.ReportBug:SetShown(not on)

	LayOutToggle(frame)
	UpdateCompactWarning(frame)
	ApplyMinimumSize(frame)
	frame:SetSize(ModeSize())
	FitAndPlace(frame)
end

--- Show the Auto-respond line, pulsing, while Auto-respond is ON; hide it,
--- stopped and with a tooltip it owns, while it is OFF.
local function UpdateIndicator(indicator)
	local on = LFGF.AutoRespondOn()
	if not on and GameTooltip:IsOwned(indicator) then
		GameTooltip:Hide()
	end
	indicator:SetShown(on)
	if not on then
		indicator.Pulse:Stop()
	elseif not indicator.Pulse:IsPlaying() then
		indicator.Pulse:Play()
	end
end

--- Build the Auto-respond line: one Button holding its words as its own font
--- string, sized to them, so the words are what takes the click (Report a
--- bug's shape, BuildReportBug). Left click only, a Button's default. Its
--- tooltip is the addon's usual shape (LFGF.ShowTooltip), titled with its own
--- words; a click hides it, as the window may change under the mouse.
local function BuildAutoRespondIndicator(frame, content)
	local indicator = CreateFrame("Button", nil, content)
	local text = indicator:CreateFontString(nil, "ARTWORK", "GameFontGreenSmall")
	text:SetPoint("LEFT", indicator, "LEFT", 0, 0)
	indicator:SetFontString(text)
	indicator:SetNormalFontObject(GameFontGreenSmall)
	indicator:SetHighlightFontObject(GameFontHighlightSmall)
	indicator:SetText(L.RAID_AUTO_RESPOND_ON)
	-- Measured after SetText: our own string, never secret.
	indicator:SetSize(text:GetStringWidth(), INDICATOR_HEIGHT)

	local pulse = indicator:CreateAnimationGroup()
	pulse:SetLooping("BOUNCE")
	local fade = pulse:CreateAnimation("Alpha")
	fade:SetFromAlpha(1)
	fade:SetToAlpha(PULSE_LOW_ALPHA)
	fade:SetDuration(PULSE_SECONDS)
	fade:SetSmoothing("IN_OUT")
	indicator.Pulse = pulse

	-- Shown only while ON (UpdateIndicator), so a show is a reason to pulse:
	-- the window opening, or Auto-respond coming ON.
	indicator:SetScript("OnShow", function(self)
		if not self.Pulse:IsPlaying() then
			self.Pulse:Play()
		end
	end)
	indicator:SetScript("OnEnter", function(self)
		LFGF.ShowTooltip(self, L.RAID_AUTO_RESPOND_ON, L.RAID_AUTO_RESPOND_INDICATOR_TOOLTIP)
	end)
	indicator:SetScript("OnLeave", GameTooltip_Hide)
	indicator:SetScript("OnClick", function(self)
		if GameTooltip:IsOwned(self) then
			GameTooltip:Hide()
		end
		LFGF.PlayClick()
		LFGF.OpenRaidManager()
	end)
	frame.AutoRespondIndicator = indicator

	-- Switched by the Raid controls button or by itself: the line follows.
	-- Owned by the line, a new owner for this event.
	EventRegistry:RegisterCallback(LFGF.EVENT_AUTO_RESPOND_CHANGED, function()
		UpdateIndicator(indicator)
	end, indicator)
	UpdateIndicator(indicator)
end

--- Build the toggle and its warning. The toggle's tooltip is the addon's
--- usual shape (LFGF.ShowTooltip), titled with Blizzard's own Collapse /
--- Expand. A click hides that tooltip: the button moves out from under the
--- mouse, and the next hover shows the new words.
local function BuildCompactToggle(frame, content)
	local toggle = CreateFrame("Button", nil, content)
	toggle:SetSize(TOGGLE_SIZE, TOGGLE_SIZE)
	toggle:SetHighlightTexture(TOGGLE_HIGHLIGHT, "ADD")
	toggle:SetScript("OnEnter", function(self)
		if compact then
			LFGF.ShowTooltip(self, L.COMPACT_EXPAND, L.COMPACT_EXPAND_TOOLTIP)
		else
			LFGF.ShowTooltip(self, L.COMPACT_COLLAPSE, L.COMPACT_COLLAPSE_TOOLTIP)
		end
	end)
	toggle:SetScript("OnLeave", GameTooltip_Hide)
	toggle:SetScript("OnClick", function(self)
		if GameTooltip:IsOwned(self) then
			GameTooltip:Hide()
		end
		SetCompact(frame, not compact)
		PlaySound(compact and SOUNDKIT.IG_CHARACTER_INFO_CLOSE or SOUNDKIT.IG_CHARACTER_INFO_OPEN)
	end)
	frame.CompactToggle = toggle

	-- LFGF.CreateTooltipIcon (core/main.lua): hover only, hidden until shown.
	local warning = LFGF.CreateTooltipIcon(content, LFGF.FilterShared.WARNING_ICON_SIZE, function(self)
		LFGF.ShowTooltip(self, L.COLLAPSED_FILTERS_TITLE, L.COMPACT_FILTERS_TOOLTIP)
	end)
	warning.Icon:SetTexture(LFGF.FilterShared.WARNING_ICON_FILE)
	warning:SetPoint("RIGHT", toggle, "LEFT", -WARNING_TO_TOGGLE_GAP, 0)
	frame.CompactWarning = warning
	-- Before anything lays out: UpdateCompactWarning places it.
	BuildAutoRespondIndicator(frame, content)
	-- The filters can change while Compact mode hides them only through
	-- Blizzard's Defaults; the filter panel announces after it has put the
	-- boxes back (core/filterpanel.lua, ApplyFilters). Owned by the warning:
	-- one callback per owner per event.
	EventRegistry:RegisterCallback(LFGF.EVENT_FILTERS_APPLIED, function()
		UpdateCompactWarning(frame)
	end, warning)

	LayOutToggle(frame)
	LayOutIndicator(frame)
end

local function BuildWindow()
	local frame = CreateFrame("Frame", FRAME_NAME, UIParent)
	frame:SetSize(SavedSize())
	frame:SetToplevel(true)
	frame:EnableMouse(true)
	frame:SetMovable(true)
	-- Resizable from its grip (BuildResizeButton), never below the default
	-- size and with no maximum. SetResizeBounds's maximums are optional
	-- (SimpleFrameAPIDocumentation.lua:1445-1456).
	frame:SetResizable(true)
	frame:SetResizeBounds(WIDTH, FullHeight())
	-- Hidden BEFORE the OnShow/OnHide scripts are attached, so building the
	-- window does not play the close sound.
	frame:Hide()

	local content = CreateFrame("Frame", nil, frame, "PortraitFrameTemplateNoCloseButton")
	content:SetAllPoints(frame)
	content:SetTitle(TITLE)
	-- SetPortraitAtlasRaw, not SetPortraitToAsset: the icon is an atlas
	-- (PortraitFrame.lua:63-65 -> GetPortrait():SetAtlas).
	content:SetPortraitAtlasRaw(LFGF.ICON_ATLAS)
	frame.Content = content

	-- On the PARENT, not the content panel -- which is why the panel inherits the
	-- NoCloseButton variant. Blizzard's is on the parent too (ParentFrame.xml:39).
	--
	-- The NoScripts variant with our own OnClick. UIPanelCloseButton's OnClick
	-- is UIPanelCloseButton_OnClick, which calls HideUIPanel(parent)
	-- (SharedUIPanelTemplates.lua:152-164) -- and HideUIPanel runs its combat
	-- refusal BEFORE it checks whether the frame is a panel at all
	-- (UIParentPanelManager.lua:910-925). A plain Hide() is never refused.
	local closeButton = CreateFrame("Button", nil, frame, "UIPanelCloseButtonNoScripts")
	closeButton:SetPoint("TOPRIGHT")
	closeButton:SetScript("OnClick", function()
		frame:Hide()
	end)
	frame.CloseButton = closeButton

	-- The same two sounds Blizzard's finder plays (ParentFrame.lua:51, :59).
	frame:SetScript("OnShow", function(self)
		FitAndPlace(self)
		PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN)
		-- Ask for the guild roster, so the next search can mark guildmates.
		-- Blizzard only asks when a guild-related window opens; see
		-- LFGF.RequestGuildRoster in core/relations.lua. A request, not a
		-- listener: nothing here waits for the answer.
		LFGF.RequestGuildRoster()
		-- The player's talent points per tree, for the active spec
		-- (core/talents.lua). Read on every open; nothing listens for changes.
		LFGF.LoadTalentPoints()
		-- Last, once placed: onto Blizzard's Gamepad UI list of open windows
		-- (core/gamepadui.lua), which Blizzard sorts by screen position.
		LFGF.GamepadUIWindowShown(self)
	end)
	frame:SetScript("OnHide", function(self)
		PlaySound(SOUNDKIT.IG_CHARACTER_INFO_CLOSE)
		LFGF.GamepadUIWindowHidden(self)
	end)

	-- Report a bug before the columns: the filter panel measures its tab
	-- strip against it. Neither depends on the other's place.
	BuildReportBug(content)
	BuildContentPanels(content)
	BuildSideTabs(frame)
	BuildDragBar(frame, content)
	BuildResizeButton(frame, content)
	BuildCompactToggle(frame, content)
	ClampToScreen(frame)

	-- Compact mode as this character last left it. Built full, then switched,
	-- so SetCompact alone lays it out, as a click on the toggle does; with no
	-- sound, which only a click plays. Before the window first shows: OnShow
	-- fits and places it at the compact size.
	if LFGF.SavedValue("compactMode") == true then
		SetCompact(frame, true)
	end

	-- Enable advanced messaging changes the full window's height
	-- (FullHeight): the minimum follows in either mode, then the size (a
	-- saved one is kept when it is taller) and the place, as Reset does.
	-- Allowed in combat: a plain frame's SetSize and SetPoint are not refused.
	EventRegistry:RegisterCallback(LFGF.EVENT_ADVANCED_MESSAGING_CHANGED, function()
		ApplyMinimumSize(frame)
		frame:SetSize(ModeSize())
		FitAndPlace(frame)
	end, frame)

	-- Escape closes it: CloseAllWindows, Blizzard's Escape handler, ends in
	-- CloseSpecialWindows, which hides every shown frame named here
	-- (UIParentPanelManager.lua:1106-1116, :1168, :1190). Added once, because
	-- the window is built once.
	tinsert(UISpecialFrames, FRAME_NAME)

	return frame
end

--- Build the window if it does not exist yet. Shared by the two entry points
--- below so the lazy build cannot drift apart. No combat check: a plain
--- frame's Show and Hide are not refused in combat.
local function Prepare()
	window = window or BuildWindow()
	return window
end

--- Forget the saved position, both saved sizes, the full window's and
--- Compact mode's, and this character's Compact mode, and put the window back
--- in full at its default size, scale and place if it exists -- open or
--- closed, in combat or not (a plain frame's SetSize and SetPoint are not
--- refused). Ending Compact mode is the author's decision: the window goes
--- back to how it first opened. The fit runs again because a big saved size
--- may have scaled the window down. A window not built yet needs nothing
--- more: it opens that way. Called by the settings page's Reset button and on
--- Blizzard's Defaults (core/settings.lua).
function LFGF.ResetWindowPosition()
	for _, key in ipairs({ "windowX", "windowY", "windowWidth", "windowHeight",
		"compactWindowWidth", "compactWindowHeight", "compactMode" }) do
		LFGF.SaveValue(key, nil)
	end
	if window then
		SetCompact(window, false)
		window:SetSize(ModeSize())
		FitAndPlace(window)
	end
end

--- Toggle the window. Used by /lfg, the minimap button and the addon
--- compartment.
function LFGF.ToggleWindow()
	local frame = Prepare()
	frame:SetShown(not frame:IsShown())
end

--- Open the window, never close it. Used by the tab on Blizzard's Group Finder
--- (core/blizzardtab.lua): a launcher means "show me that window". Blizzard's
--- Group Finder stays open beside it -- this window touches no other window.
function LFGF.OpenWindow()
	Prepare():Show()
end

--- Search from the Search key (core/slash.lua's key-bound button): open the
--- window, building it if needed, then run the Search button's own search.
--- Shown first, so the list hears the search start while it is on screen.
--- When Search cannot run (a search still running, no category yet) nothing
--- more happens, as with a click on the greyed button; the click sound plays
--- only when the search goes out.
function LFGF.SearchFromKey()
	local frame = Prepare()
	frame:Show()
	if frame.Content.FilterPanel:RequestSearch() then
		LFGF.PlayClick()
	end
end

--- Open the window on the player's own listing, building it if needed. Used
--- once the player's click on Blizzard's Create Listing post button is
--- answered with a listing (core/blizzardlisting.lua). Shown first, so the
--- list hears the wait for Blizzard's search start while it is on screen, as
--- with the Search key. Whichever tab was up stays up: the search row and the
--- players list are on every tab.
function LFGF.OpenForListing(activityIDs)
	local frame = Prepare()
	frame:Show()
	frame.Content.FilterPanel:FollowListing(activityIDs)
end

--- Open the window on the Player ratings tab, building it if needed. Used by
--- the "rate players who left" chat link (core/rateleavers.lua). Compact mode
--- hides the tabs, so it ends first (the author's decision), before the
--- window shows, so a closed window opens once, full; that is saved, as every
--- switch is, so a /reload then opens the full window. Shown before the tab
--- switch, so the tab's list is shown once, when the switch reaches it.
function LFGF.OpenPlayerRatings()
	local frame = Prepare()
	SetCompact(frame, false)
	frame:Show()
	frame.Content.FilterPanel:ShowPlayerRatingsTab()
end

--- Open the window on the Raid manager's Raid controls, building it if
--- needed: expanded and scrolled to the top (the filter panel's
--- ShowRaidManagerTab). Used by the header's "Raid manager: ON" line. Compact
--- mode hides the tabs, so it ends first, as for LFGF.OpenPlayerRatings.
--- While Raid manager is turned off the window opens and the tab stays.
function LFGF.OpenRaidManager()
	local frame = Prepare()
	SetCompact(frame, false)
	frame:Show()
	frame.Content.FilterPanel:ShowRaidManagerTab()
end
