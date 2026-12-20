-- LFGForever -- core/raidmanager_placement.lua
--
-- Where each member sits in the Raid manager's plan, no UI. The plan is the
-- addon's own: nobody moves in the real raid (decision 18). A member is
-- placed when they join (the author's decision G59): the best fitting free
-- cell (LFGF.RaidCellFit), a tie to the first in grid order; none fits, the
-- first free cell; none free, no cell. There is no bench (RS9): a member
-- with no cell is only counted under the grid, and stays out, even when a
-- cell frees up, until a new size or a new plan seats them (RS13). After
-- that nothing moves them but you: not a role change, a cell's change or a
-- freed cell (G59). A new size places everyone again (R1), as a new plan does (a
-- template, Reset raid, Defaults, G61): who fits first, best fits first,
-- then the free cells, then no cell (R3, R8). NO LOCKS (G19).
-- Where each sits is saved PER CHARACTER, at logout, and kept across a login,
-- /reload or loading screen until a look that reads the whole group misses
-- them ("Keeping the plan across a reload"). It also sets a seated member's
-- real role to their cell's (LFGF.MatchRaidRoleToCell, G55-G58), answers
-- which role that would be (LFGF.RaidRoleFromCell, G74-G78), and owns the
-- grid's size: chosen in Raid settings, Auto from your listing, or your last
-- listing once it ends (R4). .claude/rules/raid-manager-grid.md,
-- "Placement", "The grid's size: chosen in Raid settings", "A new size
-- places everyone again" and "No bench"
local addonName, LFGF = ...
local L = LFGF.L

local KEY = "raidManagerMembers"
local LISTING_KEY = "raidListingSize"

-------------------------------------------------------
---------- The grid's size
-------------------------------------------------------
--- The size the activities set: the largest one's maxNumPlayers
--- (GroupFinderActivityInfo, LFGListInfoDocumentation.lua), rounded up to
--- 5, 10, 20 or 40. nil when none sets one, or the client describes none.
--- Static activity data: GetActivityInfoTable has no secret return
--- (:183-200).
local function ActivitiesSize(activityIDs)
	local largest = 0
	for _, activityID in ipairs(type(activityIDs) == "table" and activityIDs or {}) do
		local info = C_LFGList.GetActivityInfoTable(activityID)
		if info and type(info.maxNumPlayers) == "number" and info.maxNumPlayers > largest then
			largest = info.maxNumPlayers
		end
	end
	if largest == 0 then
		return nil
	end
	local sizes = LFGF.RAID_SIZES
	for _, size in ipairs(sizes) do
		if size >= largest then return size end
	end
	return sizes[#sizes]
end

--- The size of your Group Finder listing, its largest activity's rounded up
--- to a grid size. nil with no listing (GetActiveEntryInfo is
--- MayReturnNothing) or none its activities set. activityIDs is NeverSecret
--- (LFGListInfoDocumentation.lua:938).
function LFGF.RaidListingSize()
	local entry = C_LFGList.GetActiveEntryInfo()
	return ActivitiesSize(entry and entry.activityIDs)
end

--- Your listing's size while you have one: its activities' (above), or 5
--- when they set none. nil with no listing. HasActiveEntryInfo answers a
--- plain boolean (LFGListInfoDocumentation.lua).
local function ListedSize()
	if not C_LFGList.HasActiveEntryInfo() then
		return nil
	end
	return LFGF.RaidListingSize() or LFGF.RAID_SIZES[1]
end

--- The size of your last Group Finder listing, kept for this character once
--- it ends: 5, 10, 20 or 40, read from a file on disk, so anything else is
--- nil. The server ends a listing itself when the group fills or after a
--- while (LFG_LIST_ENTRY_EXPIRED_TOO_MANY_PLAYERS, _TIMEOUT, GlobalStrings),
--- and a 40-player plan must not fall to 5 then (R4).
function LFGF.RaidLastListingSize()
	local saved = LFGF.SavedValue(LISTING_KEY)
	for _, size in ipairs(LFGF.RAID_SIZES) do
		if saved == size then
			return size
		end
	end
	return nil
end

--- Keep the size of the listing you have now, written at once: it changes
--- only when a listing goes up or changes.
local function RememberListing()
	local size = ListedSize()
	if size and size ~= LFGF.RaidLastListingSize() then
		LFGF.SaveValue(LISTING_KEY, size)
	end
end

--- The size of the grid: the one chosen in Raid settings (the loot rules
--- record's raidSize, core/raidlootrules.lua); with Auto, your listing's;
--- with no listing, your last listing's (R4); never listed, 5. Never the
--- ticked activities or the head count (raid-manager-grid.md, "The grid's
--- size: chosen in Raid settings").
function LFGF.RaidGridSize()
	return LFGF.RaidLootRules().raidSize or ListedSize() or LFGF.RaidLastListingSize() or LFGF.RAID_SIZES[1]
end

--- Choose the grid's size, as Raid settings' Raid size dropdown does: 5, 10,
--- 20 or 40, or nil for Auto; anything else is Auto. Saved for this
--- character with the loot rules. A size the grid does not have yet places
--- everyone again by its cells (R1); the same size moves nobody.
function LFGF.SetRaidSize(size)
	LFGF.SetRaidLootRule("raidSize", size)
	LFGF.PlaceRaidMembers()
end

-------------------------------------------------------
---------- The saved places
-------------------------------------------------------
-- key -> { slot (a number, or nil with no cell), guid }. Any other field on
-- disk (a `bench` flag) is not read, so the next logout drops it. KEPT IN
-- MEMORY and written to this character's saved table at PLAYER_LOGOUT, which
-- the client sends on a /reload as on a logout (AceDB-3.0 writes its tables
-- on it too, AceDB-3.0.lua:391-442). So opening the window, ticking an
-- activity or a join writes nothing while you play.
local kept

--- The saved places, cleaned, read once from the saved table.
local function Loaded()
	if kept then
		return kept
	end
	kept = {}
	local saved = LFGF.SavedValue(KEY)
	if type(saved) ~= "table" then
		return kept
	end
	for key, record in pairs(saved) do
		if type(key) == "string" and type(record) == "table" then
			local slot = record.slot
			slot = LFGF.IsFiniteNumber(slot) and slot >= 1 and slot % 1 == 0 and slot or nil
			kept[key] = {
				slot = slot,
				guid = type(record.guid) == "string" and record.guid or nil,
			}
		end
	end
	return kept
end

--- A copy of the places, to change and hand to Save.
local function SavedRecords()
	local copy = {}
	for key, record in pairs(Loaded()) do
		copy[key] = { slot = record.slot, guid = record.guid }
	end
	return copy
end

--- Keep `changed` as the places, and tell who listens. `resized`: this
--- change placed everyone again for a new grid size (seatedSize), which
--- Auto-respond must not take for the raid filling up.
local function Save(changed, resized)
	kept = changed
	EventRegistry:TriggerEvent(LFGF.EVENT_RAID_PLAN_CHANGED, resized == true)
end

-------------------------------------------------------
---------- Placing
-------------------------------------------------------
-- The size the seats were placed for, in memory, and the one record of the
-- grid's size there is: a look at another size places everyone again (R1),
-- and the plan's event says so (Save). Taken when the addon loads, from the
-- saved Raid size and the last listing's, the sizes the saved seats were
-- placed for, so a /reload moves nobody, and a size changed while the group
-- is still arriving after one is seen.
local seatedSize

--- A member with a role: one with none fits any cell (decision 10), so they
--- are seated last, in the cells nobody with a role fitted (R3).
local function HasRole(member)
	return member.role ~= nil and member.role ~= "NONE"
end

--- Seat `entries` ({ member, prev, index }: prev the cell they sat in, index
--- their place in the roster) in the cells of a `size` grid that `occupied`
--- leaves free, and mark them taken. Returns key -> slot, nil for no cell.
--- In order, those with a role first, then by the cell they sat in (ties to
--- the earlier, none last), then by the roster (R3):
---   1. each takes their best fitting free cell, a tie to the first;
---   2. whoever fitted none takes the first free cell;
---   3. no cell free: none (RS9).
local function Seat(entries, size, occupied)
	table.sort(entries, function(a, b)
		local aRole, bRole = HasRole(a.member), HasRole(b.member)
		if aRole ~= bRole then
			return aRole
		end
		local aPrev, bPrev = a.prev or math.huge, b.prev or math.huge
		if aPrev ~= bPrev then
			return aPrev < bPrev
		end
		return a.index < b.index
	end)
	local cells = {}
	for slot = 1, size do
		cells[slot] = LFGF.RaidCell(size, slot)
	end

	local seats, unfitted = {}, {}
	for _, entry in ipairs(entries) do
		local best, bestScore
		for slot = 1, size do
			if not occupied[slot] then
				local fits, score = LFGF.RaidCellFit(cells[slot], entry.member)
				if fits and (bestScore == nil or score > bestScore) then
					best, bestScore = slot, score
				end
			end
		end
		if best then
			occupied[best] = entry.member.key
			seats[entry.member.key] = best
		else
			table.insert(unfitted, entry)
		end
	end
	for _, entry in ipairs(unfitted) do
		for slot = 1, size do
			if not occupied[slot] then
				occupied[slot] = entry.member.key
				seats[entry.member.key] = slot
				break
			end
		end
	end
	return seats
end

--- Place every member with no place yet: one who just joined (decision G59).
--- With `fresh`, or at a size the seats were not placed for, everyone is
--- placed again (a new plan, G61; a new size, R1). A saved member the roster
--- does not list keeps their record, and holds their cell, until a SETTLED
--- look misses them: one that read the whole group (LFGF.RaidRosterSettled).
--- Right after a login, /reload or loading screen the game can report you
--- solo, or a name as "Unknown", while the group is still on its way
--- ("Keeping the plan across a reload"); placed again then, they are seated
--- as joiners when they show. Keeps your listing's size first. Does nothing
--- else before the roster has looked.
local function Place(fresh)
	RememberListing()
	local members = LFGF.RaidRosterMembers()
	if #members == 0 then
		return
	end
	local size = LFGF.RaidGridSize()
	local resized = size ~= (seatedSize or size)
	if resized then
		fresh = true
	end
	seatedSize = size
	local saved = SavedRecords()

	local records, occupied, listed = {}, {}, {}
	for _, member in ipairs(members) do
		listed[member.key] = true
		local record = saved[member.key]
		if record and not fresh then
			records[member.key] = record
			if record.slot and record.slot <= size and not occupied[record.slot] then
				occupied[record.slot] = member.key
			elseif record.slot and record.slot <= size then
				record.slot = nil   -- two on one cell (a hand-edited file): the second moves
			end
		end
	end
	if not fresh and not LFGF.RaidRosterSettled() then
		for key, record in pairs(saved) do
			if not listed[key] then
				records[key] = record
				if record.slot and record.slot <= size and not occupied[record.slot] then
					occupied[record.slot] = key
				end
			end
		end
	end

	local joiners = {}
	for index, member in ipairs(members) do
		local record = records[member.key]
		if record == nil then
			-- Placed again, the cell they sat in orders them (R3); a joiner has none.
			local was = saved[member.key]
			table.insert(joiners, { member = member, prev = was and was.slot or nil, index = index })
		elseif member.guid then
			record.guid = member.guid
		end
	end
	local seats = Seat(joiners, size, occupied)
	for _, entry in ipairs(joiners) do
		records[entry.member.key] = { slot = seats[entry.member.key], guid = entry.member.guid }
	end
	Save(records, resized)
end

-------------------------------------------------------
---------- Published
-------------------------------------------------------
--- The plan now: { size, cells = { [slot] = member }, hidden = { member, ... },
--- members = { [key] = { slot, guid } } }. Each member is the roster's
--- record plus its slot. `hidden` lists, in roster order, the members with
--- no cell in this size: none, or one past the size. The grid only counts
--- them (RS12).
function LFGF.RaidPlan()
	local members = LFGF.RaidRosterMembers()
	local size = LFGF.RaidGridSize()
	local records = SavedRecords()
	local plan = { size = size, cells = {}, hidden = {}, members = {} }
	for _, member in ipairs(members) do
		local record = records[member.key] or {}
		member.slot = record.slot
		plan.members[member.key] = { slot = record.slot, guid = record.guid }
		if record.slot and record.slot <= size and not plan.cells[record.slot] then
			plan.cells[record.slot] = member
		else
			table.insert(plan.hidden, member)
		end
	end
	return plan
end

--- Move a member by hand to the cell `target`, a swap when it is taken. Both
--- stay where they are put (no lock: placement leaves a placed member alone).
--- A member with no cell can be moved in (a drag that outlived a new size,
--- G70), and whoever sat there then has none. Nothing for a member not in
--- the plan, a target that is no cell of this size, or the cell they are in.
function LFGF.MoveRaidMember(key, target)
	local members = LFGF.RaidRosterMembers()
	local size = LFGF.RaidGridSize()
	local records = SavedRecords()
	local record = records[key]
	if record == nil then
		return
	end
	local present = false
	for _, member in ipairs(members) do
		if member.key == key then present = true end
	end
	if not present then
		return
	end
	local from = record.slot and record.slot <= size and record.slot or nil
	if type(target) ~= "number" or target < 1 or target > size or target == from then
		return
	end
	for otherKey, other in pairs(records) do
		if otherKey ~= key and other.slot == target then
			other.slot = from
		end
	end
	record.slot = target
	Save(records)
end

--- Place everyone who needs a cell now (the grid, when it is built).
function LFGF.PlaceRaidMembers()
	Place()
end

--- A new plan (a template, Reset raid, Defaults): everyone placed again by
--- the cells, those with no cell included (decision G61). No role is set.
function LFGF.ReplaceRaidMembers()
	Place(true)
end

-------------------------------------------------------
---------- Setting a member's real role
-------------------------------------------------------
-- A drop on a cell, and a change of a filled cell's role in its menu, set the
-- seated member's real group role to the cell's (the author's request and
-- decisions G55, G58). This is what Blizzard's own Set Role entry does on a
-- party or raid member's menu (UnitPopupSelectRoleButtonMixin,
-- UnitPopupSharedButtonMixins.lua, offered on Forever's menus,
-- Camelot/UnitPopupMenus.lua): offered in a group to the leader or an
-- assistant (and to anyone for themselves). LFG Forever asks whoever
-- drops, and leaves that rule to the game, by the author's decision
-- (2026-12-01: "rely on Blizzard restrictions"), as the Raid manager works
-- the same for every player. Any role for any class while
-- AreClassRolesSoftSuggestions(), which answered true in the author's client
-- (2026-11-19; decision G57). UnitSetRole is HasRestrictions
-- (UnitRoleDocumentation.lua); from addon code it worked out of combat and
-- was refused in combat (the same probe), so in combat the member is
-- remembered and their cell's role set when combat ends (G56). The
-- Encounter, ChallengeMode and PvPMatch restrictions are waited out the same
-- way: a boss fight can leave combat with the Encounter restriction still on,
-- and whether UnitSetRole is refused then is not in the sources
-- (raid-manager-grid.md, *A role waits out an encounter too*):
-- LFGF.RaidActionsLockedDown (core/main.lua).
local waiting = {}   -- key -> the role it waits for, told in chat once
local roles = CreateFrame("Frame")

--- Whether a role must wait: in combat, or under the Encounter,
--- ChallengeMode or PvPMatch restriction.
local function RoleMustWait()
	return LFGF.RaidActionsLockedDown()
end

--- The seated member `key`, the role of the cell they sit in and the unit
--- that answers their GUID now (LFGF.RaidRosterUnit), when that role is one
--- to set; nothing while solo (no group), for a member with no cell or not
--- in the group, an Any cell, a member who already has that role, or when
--- no unit answers.
local function RoleFromCell(key)
	if LFGF.RaidRosterKind() == "solo" then
		return nil
	end
	local plan = LFGF.RaidPlan()
	local member, slot
	for cellSlot, seated in pairs(plan.cells) do
		if seated.key == key then
			member, slot = seated, cellSlot
		end
	end
	if member == nil then
		return nil
	end
	local role = LFGF.RaidCell(plan.size, slot).role
	if role == "ANY" or role == member.role then
		return nil
	end
	local unit = LFGF.RaidRosterUnit(member)
	if unit == nil then
		return nil
	end
	return member, role, unit
end

--- The role LFGF.MatchRaidRoleToCell would set for `key` now ("TANK",
--- "HEALER" or "DAMAGER"), in combat too, where it would wait; nil when it
--- would set none. Sets and says nothing. The cell menu's "Set role to ..."
--- offers it (core/raidmanager_grid.lua).
function LFGF.RaidRoleFromCell(key)
	local _, role = RoleFromCell(key)
	return role
end

--- Set the real role of `key` to the role of the cell they sit in. Nothing
--- for a member with no cell or not in the group, an Any cell, a member who
--- already has that role, or while solo (no group). Sent only to the unit
--- that answers the member's GUID now (LFGF.RaidRosterUnit): nothing when
--- none does. Asked whether you lead or not: the game refuses what you may
--- not do. In combat, or during an encounter, a Mythic+ run or a PvP match,
--- the role waits, with one chat line: none when the member already waits
--- for that role, a new one when they now wait for another.
function LFGF.MatchRaidRoleToCell(key)
	local member, role, unit = RoleFromCell(key)
	if member == nil then
		return
	end
	if RoleMustWait() then
		local told = waiting[key] == role
		waiting[key] = role
		roles:RegisterEvent("PLAYER_REGEN_ENABLED")
		roles:RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED")
		if not told then
			LFGF.Print(L.RAID_ROLE_AFTER_COMBAT_FORMAT:format(member.key, LFGF.RaidRoleWord(role)))
		end
		return
	end
	UnitSetRole(unit, role)
end

--- Match every waiting key again, once nothing makes a role wait; until then
--- keep waiting, the events still registered.
local function SetWaitingRoles()
	if RoleMustWait() then
		return
	end
	roles:UnregisterAllEvents()
	local keys = waiting
	waiting = {}
	for key in pairs(keys) do
		LFGF.MatchRaidRoleToCell(key)
	end
end

roles:SetScript("OnEvent", function(_, event, _, state)
	if event == "PLAYER_REGEN_ENABLED" then
		SetWaitingRoles()
	elseif state == Enum.AddOnRestrictionState.Inactive then
		-- IsAddOnRestrictionActive answers false for every type while this
		-- event is dispatched (RestrictedActionsDocumentation.lua), so look a
		-- frame later, when it can say whether another restriction is still on.
		C_Timer.After(0, SetWaitingRoles)
	end
end)

-------------------------------------------------------
---------- When to place
-------------------------------------------------------
local owner = CreateFrame("Frame")
owner:RegisterEvent("PLAYER_LOGOUT")
-- Your listing went up, changed or ended: with Auto the grid's size follows
-- it (LFGListInfoDocumentation.lua, LFG_LIST_ACTIVE_ENTRY_UPDATE).
owner:RegisterEvent("LFG_LIST_ACTIVE_ENTRY_UPDATE")
owner:SetScript("OnEvent", function(_, event)
	if event == "LFG_LIST_ACTIVE_ENTRY_UPDATE" then
		Place()
		return
	end
	if kept then
		LFGF.SaveValue(KEY, next(kept) ~= nil and kept or nil)
	end
end)
EventRegistry:RegisterCallback(LFGF.EVENT_RAID_ROSTER_CHANGED, function() Place() end, owner)
EventUtil.ContinueOnAddOnLoaded(addonName, function()
	seatedSize = LFGF.RaidGridSize()
	Place()
end)
