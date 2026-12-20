-- LFGForever -- core/raidroster.lua
--
-- Who is in your group, for the Raid manager's grid: no UI. Solo it is you
-- alone, in a party you and party1-4, in a raid raid1 to GetNumGroupMembers()
-- (you among them, as Blizzard's raid tab walks it, Blizzard_RaidUI.lua). Each
-- member's key ("Firstname Surname", LFGF.PlayerKey), first name, class,
-- role, online, lead, GUID and unit token, every value read through
-- Readable. It compares each look with the last and announces
-- LFGF.EVENT_RAID_ROSTER_CHANGED, only while "Enable Raid manager" is on.
-- The event's second argument says whether that look can tell who LEFT
-- (a settled look; "Keeping the plan across a reload").
-- .claude/rules/raid-manager.md, "The roster reader"
local addonName, LFGF = ...
local Readable = LFGF.Readable

-------------------------------------------------------
---------- One member
-------------------------------------------------------
-- The roles UnitGroupRolesAssigned answers (UnitDocumentation.lua); anything
-- else, NONE included, is no role.
local ROLES = { TANK = true, HEALER = true, DAMAGER = true }

--- A unit's member record, or nil while its name cannot be read or is still
--- UNKNOWNOBJECT (Blizzard's raid frames wait for another,
--- Blizzard_RaidUI.lua): the author's decision G10, not seated until it
--- arrives. Every unit function here is SecretWhenUnitIdentityRestricted,
--- secret only for a unit outside your group (SecretPredicatesDocumentation.lua),
--- so a member's values are readable; each is read through Readable anyway.
local function ReadMember(unit, isPlayer)
	local first, surname = UnitNameUnmodified(unit)
	first, surname = Readable(first, nil), Readable(surname, nil)
	if first == nil or first == "" or first == UNKNOWNOBJECT then
		return nil
	end
	local key = LFGF.PlayerKey(surname and surname ~= "" and (first .. " " .. surname) or first)
	if key == nil then
		return nil
	end
	local role = Readable(UnitGroupRolesAssigned(unit), nil)
	return {
		key = key,
		-- The first name alone, which the grid shows (decision G48).
		name = first,
		class = Readable(select(2, UnitClass(unit)), nil),
		role = ROLES[role] and role or "NONE",
		online = Readable(UnitIsConnected(unit), true) ~= false,
		leader = Readable(UnitIsGroupLeader(unit), false) == true,
		assistant = Readable(UnitIsGroupAssistant(unit), false) == true,
		guid = Readable(UnitGUID(unit), nil),
		isPlayer = isPlayer,
		-- The unit token this look read them from. Raid tokens shift when
		-- someone leaves, and a look that cannot read a name keeps the
		-- members it knew with their old token, so nothing is sent to it
		-- unchecked: LFGF.RaidRosterUnit.
		unit = unit,
	}
end

local function Copy(member)
	local copy = {}
	for field, value in pairs(member) do
		copy[field] = value
	end
	return copy
end

local function Same(a, b)
	for field, value in pairs(a) do
		if b[field] ~= value then return false end
	end
	for field in pairs(b) do
		if a[field] == nil then return false end
	end
	return true
end

-------------------------------------------------------
---------- The look
-------------------------------------------------------
local members = {}      -- the last look, in group order
local kind = "solo"
-- false until a look since a load (or turning the setting on) read every
-- member's name: until then nobody "joined", so names that arrive late at a
-- login are seeded, not counted as joins (recentparty.lua's settling).
local looked = false
-- false after a load, a loading screen or turning the setting on, until a look
-- in a party or raid reads every member's name. Before that the game can
-- report you solo, or a name as "Unknown", while the group is still on its
-- way, so a look says who is there but not who LEFT. A look that reads every
-- name while trusted, a solo one included (you left), is settled too.
local trusted = false
local settledLook = false   -- whether the last look was settled

--- The group's units, its kind, and whether it could be read. A raid's size
--- that cannot be read keeps the last look (nil units).
local function GroupUnits()
	local inRaid = Readable(IsInRaid(), nil)
	if inRaid == nil then
		return nil
	end
	local units = {}
	if inRaid then
		local count = Readable(GetNumGroupMembers(), nil)
		if count == nil then
			return nil
		end
		for index = 1, count do
			table.insert(units, "raid" .. index)
		end
		return units, "raid"
	end
	table.insert(units, "player")
	if Readable(IsInGroup(), false) == true then
		local count = Readable(GetNumSubgroupMembers(), nil)
		if count == nil then
			return nil
		end
		for index = 1, count do
			table.insert(units, "party" .. index)
		end
		return units, "party"
	end
	return units, "solo"
end

local function Look()
	if not LFGF.ShowRaidManager() then
		members, kind, looked, trusted, settledLook = {}, "solo", false, false, false
		return
	end
	local units, newKind = GroupUnits()
	if units == nil then
		return
	end

	local playerGUID = Readable(UnitGUID("player"), nil)
	local fresh, unread = {}, false
	for _, unit in ipairs(units) do
		local isPlayer = unit == "player"
		if not isPlayer and playerGUID ~= nil then
			isPlayer = Readable(UnitGUID(unit), nil) == playerGUID
		end
		local member = ReadMember(unit, isPlayer)
		if member then
			table.insert(fresh, member)
		else
			unread = true
		end
	end

	local before = {}
	for _, member in ipairs(members) do
		before[member.key] = member
	end
	local now, changes = {}, { joined = {}, left = {}, roleChanged = {} }
	for _, member in ipairs(fresh) do
		now[member.key] = true
		local old = before[member.key]
		if looked and not old then
			table.insert(changes.joined, member.key)
		elseif old and old.role ~= member.role then
			table.insert(changes.roleChanged, member.key)
		end
	end
	-- A member we knew whose name cannot be read this look stays, and is not
	-- called gone: one unreadable unit could be any of them.
	if unread then
		for _, member in ipairs(members) do
			if not now[member.key] then
				table.insert(fresh, member)
				now[member.key] = true
			end
		end
	end
	for _, member in ipairs(members) do
		if not now[member.key] then
			table.insert(changes.left, member.key)
		end
	end

	local changed = not looked or #fresh ~= #members or newKind ~= kind
	if not changed then
		for index, member in ipairs(fresh) do
			if not Same(member, members[index]) then
				changed = true
				break
			end
		end
	end
	members, kind = fresh, newKind
	looked = looked or not unread
	local settled = not unread and (trusted or newKind ~= "solo")
	settledLook = settled
	-- The first settled look is announced even when nothing changed: the
	-- listeners wait for it to forget who is gone. trusted turns on only after
	-- that announcement, so a listener can tell the first settled look
	-- (LFGF.RaidRosterTrusted() still false) from the ones after it.
	if changed or (settled and not trusted) then
		EventRegistry:TriggerEvent(LFGF.EVENT_RAID_ROSTER_CHANGED, changes, settled)
	end
	trusted = trusted or settled
end

-------------------------------------------------------
---------- Published
-------------------------------------------------------
--- The last look: fresh copies, in group order; empty while "Enable Raid
--- manager" is off.
function LFGF.RaidRosterMembers()
	local copies = {}
	for index, member in ipairs(members) do
		copies[index] = Copy(member)
	end
	return copies
end

--- The group unit that is `member` now: their own token while it still
--- answers their GUID, else the group unit that does. nil when no group unit
--- answers it (they left) or their GUID could not be read. UnitGUID is
--- SecretWhenUnitIdentityRestricted, readable for a group unit
--- (SecretPredicatesDocumentation.lua); read through Readable anyway.
function LFGF.RaidRosterUnit(member)
	local guid = member and member.guid
	if guid == nil then
		return nil
	end
	if member.unit ~= nil and Readable(UnitGUID(member.unit), nil) == guid then
		return member.unit
	end
	for _, unit in ipairs(GroupUnits() or {}) do
		if Readable(UnitGUID(unit), nil) == guid then
			return unit
		end
	end
	return nil
end

--- "solo", "party" or "raid", from the last look.
function LFGF.RaidRosterKind()
	return kind
end

--- Whether a look since the last load, loading screen or turning the setting
--- on has read the whole group (see trusted, above).
function LFGF.RaidRosterTrusted()
	return trusted
end

--- Whether the last look was settled: it read the whole group, so whoever it
--- misses has left. False while a name cannot be read, and for every look
--- after a load or loading screen until the group is read whole.
function LFGF.RaidRosterSettled()
	return settledLook
end

-------------------------------------------------------
---------- When to look
-------------------------------------------------------
-- A group unit's name: the party's, the raid's or yours.
local function IsGroupUnit(unit)
	unit = Readable(unit, nil)
	return unit == "player" or (type(unit) == "string" and (unit:find("^party%d") or unit:find("^raid%d")) ~= nil)
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("GROUP_ROSTER_UPDATE")
frame:RegisterEvent("UNIT_NAME_UPDATE")
frame:RegisterEvent("PLAYER_ROLES_ASSIGNED")
frame:RegisterEvent("ROLE_CHANGED_INFORM")
frame:RegisterEvent("UNIT_CONNECTION")
frame:RegisterEvent("PARTY_LEADER_CHANGED")
-- A loading screen (entering or leaving an instance, a long flight) can show
-- the group half loaded: trust no look until the group is read whole again,
-- and look as soon as it ends (LoadingScreenDocumentation.lua; both in Events.lua).
frame:RegisterEvent("LOADING_SCREEN_ENABLED")
frame:RegisterEvent("LOADING_SCREEN_DISABLED")
frame:SetScript("OnEvent", function(_, event, unit)
	if event == "UNIT_NAME_UPDATE" and not IsGroupUnit(unit) then
		return
	end
	if event == "LOADING_SCREEN_ENABLED" then
		trusted, settledLook = false, false
		return
	end
	-- At once, not a frame later: a look that finds nothing new announces
	-- nothing, so a burst of roster events in one frame costs reads only.
	Look()
end)

EventRegistry:RegisterCallback(LFGF.EVENT_RAID_MANAGER_CHANGED, Look, frame)

EventUtil.ContinueOnAddOnLoaded(addonName, Look)
EventUtil.ContinueOnPlayerLogin(Look)
