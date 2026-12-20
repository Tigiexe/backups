-- LFGForever -- core/gamepadui.lua
--
-- Puts the LFG Forever window on Blizzard's Gamepad UI (Beta) list of open
-- windows, so Blizzard's own controller navigation moves over its controls:
-- the D-pad moves Blizzard's highlight, A presses, B closes.
--
-- Blizzard's gamepad manager follows UI panels by itself (it listens to
-- ShowUIPanel and HideUIPanel, Blizzard_GamepadSharedUtility/
-- FrameControlsManager.lua). This window is a plain frame, not a panel
-- (.claude/rules/groupfinder-window.md), so it tells the manager itself, from
-- its OnShow and OnHide, as Blizzard's own non-panel frames do: only while
-- Gamepad UI is on (FloatingChatFrame.lua, SetGamepadFocus / ClearGamepadFocus).
--
-- Never during the combat restriction: FrameShown and FrameHidden go through
-- Blizzard's barrier, which refuses an addon then and prints "Interface action
-- blocked" (Blizzard_GamepadSmartNavigation/SecureHelper.lua). So when combat
-- starts the window leaves the list while the restriction-state event still
-- allows it, which gives the D-pad and face buttons back to the game, and it
-- comes back after combat if it is still open.
--
-- With Gamepad UI on, any Blizzard menu an addon opens (our dropdowns, the
-- player rows' right-click menus) taints the manager, and Blizzard's own code
-- then raises ADDON_ACTION_FORBIDDEN 'SetPreferredGamepadInteractTarget()'
-- when its last window closes. That is Blizzard's, not fixed here; the
-- author's decisions and the chain are in .claude/rules/gamepad-ui.md.

local _, LFGF = ...

local COMBAT = Enum.AddOnRestrictionType.Combat

-- The window, from its first show. Nothing is told before it exists.
local window

local function Manager()
	local mode = _G.GamepadMode
	local manager = type(mode) == "table" and mode.FrameControlsManager or nil
	return type(manager) == "table" and manager or nil
end

--- Whether the manager may be told now. Off with Gamepad UI off: the manager
--- does nothing then, but its barrier would still refuse in combat and print
--- Blizzard's message, since it validates before its function runs. Off during
--- the combat restriction, which is exactly what the barrier refuses
--- (IsSecureOrOutOfCombatRestriction); IsAddOnRestrictionActive answers false
--- during the restriction-state event's dispatch, so a leave as combat starts
--- is allowed (RestrictedActionsDocumentation.lua).
local function CanTell()
	if not InputUtil.IsGamepadUIEnabled() then
		return false
	end
	return not C_RestrictedActions.IsAddOnRestrictionActive(COMBAT)
end

--- Tell Blizzard's manager whether the window is open. Both calls are safe to
--- repeat: FrameShown adds a window once, and FrameHidden does nothing for a
--- window it does not hold.
local function Tell(shown)
	if not window or not CanTell() then
		return
	end
	local manager = Manager()
	if not manager then
		return
	end
	if shown then
		manager:FrameShown(window)
	else
		manager:FrameHidden(window)
	end
end

--- Called by the window's OnShow, once it is placed: Blizzard sorts its
--- windows by where they are on screen (FrameControlsManager.lua, FrameShown).
function LFGF.GamepadUIWindowShown(frame)
	window = frame
	Tell(true)
end

--- Called by the window's OnHide.
function LFGF.GamepadUIWindowHidden(frame)
	window = frame
	Tell(false)
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED")
events:SetScript("OnEvent", function(_, _, restrictionType, state)
	if restrictionType ~= COMBAT or not window then
		return
	end
	if state == Enum.AddOnRestrictionState.Activating then
		-- Fired before the restriction is enforced: the last moment to leave.
		Tell(false)
	elseif state == Enum.AddOnRestrictionState.Inactive then
		-- Fired after it is lifted: back on the list if still open. A window
		-- closed in combat is told again too, which changes nothing.
		Tell(window:IsShown())
	end
end)
