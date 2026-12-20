-- LFGForever -- core/raidapplygroups.lua
--
-- Apply groups, no UI: moves the players in your raid into the groups the
-- Raid groups grid plans for them, one move at a time. Only the group number
-- counts, a cell's group being its slot's (math.ceil(slot / 5)); the order
-- inside a group is never checked. Players the grid has no cell for go to the
-- groups after the grid's. Every move reads the raid again and finds its
-- players by GUID, so the right player moves when the raid's indexes shift.
-- The Raid manager tab's button (core/raidmanager.lua) asks
-- LFGF.RaidApplyGroupsState and calls LFGF.ApplyRaidGroups.
-- .claude/rules/raid-manager-apply-groups.md
local _, LFGF = ...
local L = LFGF.L
local Readable = LFGF.Readable

-- MEMBERS_PER_RAID_GROUP and NUM_RAID_GROUPS (Blizzard_FrameXMLBase/Shared/
-- Constants.lua).
local GROUP_SIZE = 5
local GROUPS = 8

-- A raid member's group, as GetRaidRosterInfo answers it: anything else (a
-- hidden value, nil, a fraction, a string) cannot be read.
local VALID_GROUPS = {}
for group = 1, GROUPS do
	VALID_GROUPS[group] = true
end

-- The raid's unit tokens, for UNIT_FLAGS.
local RAID_UNITS = {}
for index = 1, GROUPS * GROUP_SIZE do
	RAID_UNITS["raid" .. index] = true
end

-- One move at a time: the next one 0.5 s after the raid shows the last
-- (GROUP_ROSTER_UPDATE follows a move, the author's probe PR2), or 3 s after
-- it was sent if no roster event came. A move that has not landed by then
-- (refused by the server, a throttle) stops the run.
local PACE_SECONDS = 0.5
local STALL_SECONDS = 3

-------------------------------------------------------
---------- The raid and the plan
-------------------------------------------------------
--- The raid as it is now, in raid order: { index, guid, group } each, or nil
--- when any of it cannot be read (its size, a member's group or GUID).
--- GetRaidRosterInfo is engine API with no documentation entry (in the client
--- dump, GlobalAPI.lua); UnitGUID is SecretWhenUnitIdentityRestricted,
--- readable for a group unit (SecretPredicatesDocumentation.lua). Both are
--- read through Readable anyway.
local function ReadRaid()
	local count = Readable(GetNumGroupMembers(), nil)
	if count == nil then
		return nil
	end
	local raid = {}
	for index = 1, count do
		local group = Readable(select(3, GetRaidRosterInfo(index)), nil)
		local guid = Readable(UnitGUID("raid" .. index), nil)
		if not VALID_GROUPS[group] or guid == nil then
			return nil
		end
		raid[index] = { index = index, guid = guid, group = group }
	end
	return raid
end

--- Each planned member by GUID: their key and their group, a cell's group or
--- false for a member the grid has no cell for. With the grid's group count.
local function ReadPlan()
	local plan = LFGF.RaidPlan()
	local planned = {}
	for slot, member in pairs(plan.cells) do
		if member.guid ~= nil then
			planned[member.guid] = { key = member.key, group = math.ceil(slot / GROUP_SIZE) }
		end
	end
	for _, member in ipairs(plan.hidden) do
		if member.guid ~= nil and planned[member.guid] == nil then
			planned[member.guid] = { key = member.key, group = false }
		end
	end
	return planned, plan.size / GROUP_SIZE
end

--- The raid read whole, each member given their target (a group, or false),
--- or nil when it cannot be read or holds anyone the plan does not list yet
--- (a joiner the roster has not read).
local function Read()
	local raid = ReadRaid()
	if raid == nil then
		return nil
	end
	local planned, gridGroups = ReadPlan()
	for _, member in ipairs(raid) do
		local entry = planned[member.guid]
		if entry == nil then
			return nil
		end
		member.key, member.target = entry.key, entry.group
	end
	return raid, gridGroups
end

-------------------------------------------------------
---------- The next move
-------------------------------------------------------
local function Counts(raid)
	local counts = {}
	for group = 1, GROUPS do
		counts[group] = 0
	end
	for _, member in ipairs(raid) do
		counts[member.group] = counts[member.group] + 1
	end
	return counts
end

--- Whether `member` would be in their group sitting in `group`.
local function FitsIn(member, group, gridGroups)
	if member.target then
		return member.target == group
	end
	return group > gridGroups
end

--- A member of `group` who is not planned for it, to trade places with
--- `mover`: first one who would be in place in the mover's group, else the
--- first one. nil when everyone there belongs there.
local function Partner(raid, group, mover, gridGroups)
	local first
	for _, member in ipairs(raid) do
		if member.group == group and member.target ~= group then
			if FitsIn(member, mover.group, gridGroups) then
				return member
			end
			first = first or member
		end
	end
	return first
end

--- The next move, { call, mover, group or partner }, or nil when everyone is
--- in their group or no move can bring anyone closer. Each move puts its
--- mover where the plan wants them, and a partner is never someone planned
--- for that group, so no move undoes another: the moves come to an end.
--- First the planned members in raid order, each into their group (a set
--- while it has room, as Blizzard's raid window does, else a swap), then
--- those the grid has no cell for who sit in its groups, each to the first
--- group past the grid with room.
local function NextMove(raid, gridGroups)
	local counts = Counts(raid)
	for _, mover in ipairs(raid) do
		local group = mover.target
		if group and mover.group ~= group then
			if counts[group] < GROUP_SIZE then
				return { call = "set", mover = mover, group = group }
			end
			local partner = Partner(raid, group, mover, gridGroups)
			if partner then
				return { call = "swap", mover = mover, partner = partner }
			end
		end
	end
	for _, mover in ipairs(raid) do
		if mover.target == false and mover.group <= gridGroups then
			for group = gridGroups + 1, GROUPS do
				if counts[group] < GROUP_SIZE then
					return { call = "set", mover = mover, group = group }
				end
			end
		end
	end
	return nil
end

--- Whether two moves are the same move, by the players' GUIDs: indexes shift
--- when someone leaves.
local function SameMove(a, b)
	if a == nil or b == nil or a.call ~= b.call or a.mover.guid ~= b.mover.guid then
		return false
	end
	if a.call == "set" then
		return a.group == b.group
	end
	return a.partner.guid == b.partner.guid
end

--- The raid members in combat, by key in raid order. UnitAffectingCombat
--- answers a plain boolean (UnitDocumentation.lua: AllowedWhenUntainted, no
--- secret return), read through Readable anyway.
local function InCombat(raid)
	local names = {}
	for _, member in ipairs(raid) do
		if Readable(UnitAffectingCombat("raid" .. member.index), false) == true then
			table.insert(names, member.key)
		end
	end
	return names
end

-------------------------------------------------------
---------- Whether it can run
-------------------------------------------------------
local running = false

--- Whether you lead the raid or assist: only they may move its players, as
--- Blizzard's raid window lets only them drag (Blizzard_RaidUI.lua,
--- RaidGroupButton_OnDragStart). Both answer plain booleans for your own unit
--- (UnitDocumentation.lua: SecretWhenUnitIdentityRestricted), read through
--- Readable anyway.
local function LeadsOrAssists()
	return Readable(UnitIsGroupLeader("player"), false) == true
		or Readable(UnitIsGroupAssistant("player"), false) == true
end

--- Whether Apply groups can run now, and if not, why (a line of L) and, while
--- raid members are in combat, their names. In this order: not in a raid,
--- neither leading nor assisting, already moving, a raid that cannot be read,
--- everyone in their group, you in combat or a boss fight
--- (LFGF.RaidActionsLockedDown), a raid member in combat.
function LFGF.RaidApplyGroupsState()
	if Readable(IsInRaid(), false) ~= true then
		return false, L.RAID_APPLY_GROUPS_NOT_RAID
	end
	if not LeadsOrAssists() then
		return false, L.RAID_APPLY_GROUPS_NOT_LEADER
	end
	if running then
		return false, L.RAID_APPLY_GROUPS_MOVING
	end
	local raid, gridGroups = Read()
	if raid == nil then
		return false, L.RAID_APPLY_GROUPS_UNREAD
	end
	if NextMove(raid, gridGroups) == nil then
		return false, L.RAID_APPLY_GROUPS_IN_PLACE
	end
	if LFGF.RaidActionsLockedDown() then
		return false, L.RAID_APPLY_GROUPS_COMBAT
	end
	local names = InCombat(raid)
	if #names > 0 then
		return false, L.RAID_APPLY_GROUPS_IN_COMBAT, names
	end
	return true
end

-------------------------------------------------------
---------- Moving
-------------------------------------------------------
local watcher = CreateFrame("Frame")
local lastMove, moves, maxMoves
local paceTimer, stallTimer

--- Tell the button its answer may have changed.
local function Changed()
	EventRegistry:TriggerEvent(LFGF.EVENT_RAID_APPLY_GROUPS_CHANGED)
end

local function CancelTimers()
	if paceTimer then paceTimer:Cancel() end
	if stallTimer then stallTimer:Cancel() end
	paceTimer, stallTimer = nil, nil
end

--- End the run; `failed` prints the one chat line (a stop the player did not
--- ask for and the grid does not show). Leaving the raid, Raid manager turned
--- off and everyone in place end it with no line.
local function Stop(failed)
	if not running then
		return
	end
	running, lastMove, moves, maxMoves = false, nil, nil, nil
	CancelTimers()
	if failed then
		LFGF.Print(L.RAID_APPLY_GROUPS_STOPPED_FORMAT:format(L.RAID_APPLY_GROUPS))
	end
	Changed()
end

local Step

--- Send `move`, and wait for the raid to show it.
local function Send(move)
	lastMove, moves = move, moves + 1
	if move.call == "set" then
		SetRaidSubgroup(move.mover.index, move.group)
	else
		SwapRaidSubgroup(move.mover.index, move.partner.index)
	end
	CancelTimers()
	stallTimer = C_Timer.NewTimer(STALL_SECONDS, function()
		stallTimer = nil
		Step(true)
	end)
end

--- Look at the raid again and send the next move. `stalled`: the last move
--- had its 3 s; if it is still the next move, it did not land.
function Step(stalled)
	if not running then
		return
	end
	if Readable(IsInRaid(), false) ~= true then
		Stop(false)
		return
	end
	local raid, gridGroups = Read()
	if not LeadsOrAssists() or raid == nil or LFGF.RaidActionsLockedDown() or #InCombat(raid) > 0 then
		Stop(true)
		return
	end
	local move = NextMove(raid, gridGroups)
	if move == nil then
		Stop(false)
		return
	end
	if SameMove(move, lastMove) then
		if stalled then
			Stop(true)
		end
		return
	end
	if moves >= maxMoves then
		Stop(true)
		return
	end
	Send(move)
end

--- Start moving the players into their groups. Answers whether it started:
--- false, moving nobody, whenever LFGF.RaidApplyGroupsState says it cannot.
--- SetRaidSubgroup and SwapRaidSubgroup are refused in combat (the author's
--- probe P4), which the state already excludes.
function LFGF.ApplyRaidGroups()
	if not LFGF.RaidApplyGroupsState() then
		return false
	end
	local raid, gridGroups = Read()
	-- At most twice the raid's size in moves: a safety net should the server
	-- answer a move otherwise than the plan expects.
	running, moves, maxMoves = true, 0, 2 * #raid
	Send(NextMove(raid, gridGroups))
	Changed()
	return true
end

-------------------------------------------------------
---------- When to look again
-------------------------------------------------------
local restrictionPending = false

watcher:RegisterEvent("GROUP_ROSTER_UPDATE")
-- The lead passing on; a promotion to assistant comes as GROUP_ROSTER_UPDATE.
-- Blizzard's leader-or-assistant controls redraw on both
-- (Blizzard_CompactRaidFrameManager.lua, RestrictPingsButtonShownEvents).
watcher:RegisterEvent("PARTY_LEADER_CHANGED")
watcher:RegisterEvent("UNIT_FLAGS")
watcher:RegisterEvent("PLAYER_REGEN_DISABLED")
watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
watcher:RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED")
watcher:SetScript("OnEvent", function(_, event, unit)
	if event == "GROUP_ROSTER_UPDATE" then
		-- A move landed, or the raid changed: the next move once the roster
		-- and the plan have read it (Step ends a run outside a raid).
		if running then
			if paceTimer == nil then
				paceTimer = C_Timer.NewTimer(PACE_SECONDS, function()
					paceTimer = nil
					Step(false)
				end)
			end
		end
	elseif event == "UNIT_FLAGS" then
		-- A raid unit's flags changed, combat among them: payload unitTarget
		-- (UnitDocumentation.lua). That it fires when another member's combat
		-- changes is not in the sources (Blizzard's raid frame manager counts
		-- its members on it, Blizzard_CompactRaidFrameManager.lua); Step looks
		-- for combat again before every move whatever this does.
		unit = Readable(unit, nil)
		if not RAID_UNITS[unit] then
			return
		end
		if running and Readable(UnitAffectingCombat(unit), false) == true then
			Stop(true)
			return
		end
	elseif event == "PLAYER_REGEN_DISABLED" then
		if running then
			Stop(true)
			return
		end
	elseif event == "ADDON_RESTRICTION_STATE_CHANGED" then
		-- IsAddOnRestrictionActive answers false during this event's dispatch
		-- (RestrictedActionsDocumentation.lua): look a frame later, once.
		if not restrictionPending then
			restrictionPending = true
			C_Timer.After(0, function()
				restrictionPending = false
				if running and LFGF.RaidActionsLockedDown() then
					Stop(true)
					return
				end
				Changed()
			end)
		end
		return
	end
	Changed()
end)

-- The plan changing (a drag, a cell edit, a new size, a joiner) changes who is
-- out of place. Owned by the watcher: one callback per owner per event.
EventRegistry:RegisterCallback(LFGF.EVENT_RAID_PLAN_CHANGED, Changed, watcher)

EventRegistry:RegisterCallback(LFGF.EVENT_RAID_MANAGER_CHANGED, function()
	if running and not LFGF.ShowRaidManager() then
		Stop(false)
		return
	end
	Changed()
end, watcher)
