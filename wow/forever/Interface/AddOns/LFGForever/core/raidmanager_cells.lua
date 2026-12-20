-- LFGForever -- core/raidmanager_cells.lua
--
-- What each cell of the Raid manager's grid wants, no UI: ONE role (or Any)
-- and picks, any class and any talent tree ("spec") on any cell. A tree of
-- another role changes the cell's role to the tree's, or to Any when its
-- trees play two roles; an Any cell stays Any (the author's decisions G21,
-- G22). The default cells come from the role table (LFGF.ROLE_SLOTS_BY_SIZE),
-- tanks first, then healers, then damage (G24); a cell
-- the player changes is saved PER CHARACTER, per size, only where it differs
-- from the default (the author's decision of 2026-12-01; G12 had it per
-- account: only My templates are shared now). It also says whether a member
-- fits a cell, how well, and what a cell wants in words.
-- .claude/rules/raid-manager.md, "The cells"
local _, LFGF = ...
local L = LFGF.L

local KEY = "raidManagerCells"
local ROLES = { TANK = true, HEALER = true, DAMAGER = true, ANY = true }

-------------------------------------------------------
---------- The specs
-------------------------------------------------------
-- Each class's talent trees in LFGF.TALENT_TREE_ROLES's order (core/talents.lua),
-- each with the role it plays. Feral is listed twice, as a tank and as damage
-- (the plan's thought 16). No API names another class's trees (C_Traits
-- answers only for the player's own class, .claude/rules/player-talents.md), so
-- the names are the addon's own, L["RAID_SPEC_" .. id].
local SPEC_TREES = {
	WARRIOR = { { "ARMS", "DAMAGER" }, { "FURY", "DAMAGER" }, { "PROTECTION", "TANK" } },
	PALADIN = { { "HOLY", "HEALER" }, { "PROTECTION", "TANK" }, { "RETRIBUTION", "DAMAGER" } },
	HUNTER = { { "BEAST_MASTERY", "DAMAGER" }, { "MARKSMANSHIP", "DAMAGER" }, { "SURVIVAL", "DAMAGER" } },
	ROGUE = { { "ASSASSINATION", "DAMAGER" }, { "COMBAT", "DAMAGER" }, { "SUBTLETY", "DAMAGER" } },
	PRIEST = { { "DISCIPLINE", "HEALER" }, { "HOLY", "HEALER" }, { "SHADOW", "DAMAGER" } },
	SHAMAN = { { "ELEMENTAL", "DAMAGER" }, { "ENHANCEMENT", "DAMAGER" }, { "RESTORATION", "HEALER" } },
	MAGE = { { "ARCANE", "DAMAGER" }, { "FIRE", "DAMAGER" }, { "FROST", "DAMAGER" } },
	WARLOCK = { { "AFFLICTION", "DAMAGER" }, { "DEMONOLOGY", "DAMAGER" }, { "DESTRUCTION", "DAMAGER" } },
	DRUID = { { "BALANCE", "DAMAGER" }, { "FERAL_TANK", "TANK" }, { "FERAL_DAMAGE", "DAMAGER" },
		{ "RESTORATION", "HEALER" } },
}

--- LFGF.RAID_SPECS[class] = { { id = "PRIEST:SHADOW", class, role, key }, ... }
LFGF.RAID_SPECS = {}
local specs = {}   -- id -> spec
for class, trees in pairs(SPEC_TREES) do
	LFGF.RAID_SPECS[class] = {}
	for _, tree in ipairs(trees) do
		local spec = {
			id = class .. ":" .. tree[1], class = class, role = tree[2],
			key = "RAID_SPEC_" .. class .. "_" .. tree[1],
		}
		table.insert(LFGF.RAID_SPECS[class], spec)
		specs[spec.id] = spec
	end
end

local function IsClass(pick)
	return type(pick) == "string" and SPEC_TREES[pick] ~= nil
end

--- A pick's name: a class's or a spec's, from the language strings.
function LFGF.RaidPickName(pick)
	local spec = specs[pick]
	if spec then
		return L["RAID_SPEC_" .. spec.class .. "_" .. spec.id:match(":(.+)$")]
	end
	return L["CLASS_" .. pick]
end

-------------------------------------------------------
---------- The default cells
-------------------------------------------------------
--- The role of a cell by default, in grid order: the size's tanks first,
--- its healers right after them, then damage (LFGF.ROLE_SLOTS_BY_SIZE). So a
--- 5-man group is tank, healer, three damage (decision G5), and a 10-man's
--- two healers sit under its two tanks in group 1, not one per group (the
--- author's decision G24).
local function DefaultRole(size, slot)
	local slots = LFGF.ROLE_SLOTS_BY_SIZE[size] or LFGF.DEFAULT_ROLE_SLOTS
	if slot <= slots.TANK then
		return "TANK"
	end
	if slot <= slots.TANK + slots.HEALER then
		return "HEALER"
	end
	return "DAMAGER"
end

function LFGF.RaidDefaultCell(size, slot)
	return { role = DefaultRole(size, slot), picks = {} }
end

-------------------------------------------------------
---------- Saved cells
-------------------------------------------------------
--- The role a cell's trees give it: nil when it has none; else the one role
--- they all play, or Any when they play two (decisions G21, G22).
local function TreesRole(picks)
	local played, count = nil, 0
	local seen = {}
	for _, pick in ipairs(picks) do
		local spec = specs[pick]
		if spec and not seen[spec.role] then
			seen[spec.role] = true
			played, count = spec.role, count + 1
		end
	end
	if count == 0 then
		return nil
	end
	return count == 1 and played or "ANY"
end

--- A cell as a file on disk may hold it, cleaned: a known role (else Any),
--- the known classes and trees, each once. A role cell whose trees play
--- another role takes the trees' role, or Any for two; an Any cell stays Any.
--- nil for anything that is not a table. Every reader and writer goes through
--- it, so a tick in the menu, a saved file and a template all agree.
local function CleanCell(cell)
	if type(cell) ~= "table" then
		return nil
	end
	local clean = { role = ROLES[cell.role] and cell.role or "ANY", picks = {} }
	local seen = {}
	if type(cell.picks) == "table" then
		for _, pick in ipairs(cell.picks) do
			if (IsClass(pick) or specs[pick] ~= nil) and not seen[pick] then
				seen[pick] = true
				table.insert(clean.picks, pick)
			end
		end
	end
	if clean.role ~= "ANY" then
		clean.role = TreesRole(clean.picks) or clean.role
	end
	return clean
end

--- `cell` with the role picked in the menu: a copy that keeps every class and
--- the trees `role` plays, every tree for Any, so the trees do not turn the
--- role back (the role is the player's choice there).
function LFGF.RaidCellWithRole(cell, role)
	local copy = { role = role, picks = {} }
	for _, pick in ipairs(cell.picks) do
		local spec = specs[pick]
		if spec == nil or role == "ANY" or spec.role == role then
			table.insert(copy.picks, pick)
		end
	end
	return copy
end

local function IsDefault(size, slot, cell)
	return cell.role == DefaultRole(size, slot) and #cell.picks == 0
end

--- The saved cells, cleaned: size -> slot -> cell. Only the four sizes and
--- their slots count.
local function SavedCells()
	local saved = LFGF.SavedValue(KEY)
	local cells = {}
	if type(saved) ~= "table" then
		return cells
	end
	for _, size in ipairs(LFGF.RAID_SIZES) do
		if type(saved[size]) == "table" then
			for slot = 1, size do
				local cell = CleanCell(saved[size][slot])
				if cell and not IsDefault(size, slot, cell) then
					cells[size] = cells[size] or {}
					cells[size][slot] = cell
				end
			end
		end
	end
	return cells
end

local function Save(cells)
	LFGF.SaveValue(KEY, next(cells) ~= nil and cells or nil)
	EventRegistry:TriggerEvent(LFGF.EVENT_RAID_PLAN_CHANGED)
end

--- What a cell wants: a fresh copy, the saved one cleaned or the default.
--- Reads and cleans that one cell alone: the grid, the placement, %wanted%
--- and a cell's menu ask cell by cell, up to 40 times a pass. Only the four
--- sizes and their slots count, as in SavedCells.
function LFGF.RaidCell(size, slot)
	local saved = LFGF.SavedValue(KEY)
	local ofSize = type(saved) == "table" and tContains(LFGF.RAID_SIZES, size) and saved[size]
	local cell = type(ofSize) == "table" and slot >= 1 and slot <= size and CleanCell(ofSize[slot])
	return cell or LFGF.RaidDefaultCell(size, slot)
end

--- Save what a cell wants (a copy of it); nil, or the default, forgets it.
function LFGF.SetRaidCell(size, slot, cell)
	local cells = SavedCells()
	cell = CleanCell(cell)
	if cell == nil or IsDefault(size, slot, cell) then
		if cells[size] then
			cells[size][slot] = nil
			if next(cells[size]) == nil then
				cells[size] = nil
			end
		end
	else
		cells[size] = cells[size] or {}
		cells[size][slot] = cell
	end
	Save(cells)
end

--- Every changed cell of every size, for a template (a copy).
function LFGF.RaidCellsSnapshot()
	return SavedCells()
end

--- A template's cells, or nil for the defaults (Reset raid, Defaults).
function LFGF.ApplyRaidCells(cells)
	LFGF.SaveValue(KEY, type(cells) == "table" and cells or nil)
	Save(SavedCells())
end

-------------------------------------------------------
---------- Fitting a member
-------------------------------------------------------
--- A role fits: the same, or the member has none (decision 10: a member
--- with no role fits any role, with the warning), or the cell wants Any.
local function RoleFits(wanted, role)
	return wanted == "ANY" or role == "NONE" or role == nil or wanted == role
end

--- Does `member` ({ class, role }) fit `cell`, and how well? Returns fits,
--- score: a spec, or a class with a role, 3; a role alone 2; a class alone 1;
--- Any 0 (decisions 11, 27). A spec is never checked beyond its role: other
--- players' talents cannot be read without inspecting each one.
function LFGF.RaidCellFit(cell, member)
	if #cell.picks == 0 then
		if not RoleFits(cell.role, member.role) then
			return false, nil
		end
		return true, cell.role == "ANY" and 0 or 2
	end
	local best
	for _, pick in ipairs(cell.picks) do
		local spec = specs[pick]
		local score
		if spec then
			if member.class == spec.class and RoleFits(spec.role, member.role) then
				score = 3
			end
		elseif member.class == pick and RoleFits(cell.role, member.role) then
			score = cell.role == "ANY" and 1 or 3
		end
		if score and (best == nil or score > best) then
			best = score
		end
	end
	return best ~= nil, best
end

-------------------------------------------------------
---------- The words
-------------------------------------------------------
local ROLE_WORDS = { TANK = "ROLE_TANK", HEALER = "ROLE_HEALER", DAMAGER = "ROLE_DAMAGE" }

--- A role's word (the language strings' ROLE_TANK, ROLE_HEALER, ROLE_DAMAGE), or
--- nil for Any or none.
function LFGF.RaidRoleWord(role)
	local key = ROLE_WORDS[role]
	return key and L[key] or nil
end

--- What a cell wants, in words: "Tank" or "Any" with no picks; the role
--- once, then the picks, "Damage: Warrior, Hunter, Rogue"; an Any cell's
--- picks alone, "Mage, Warlock" (the author's decisions G32, G33).
function LFGF.RaidCellWords(cell)
	if #cell.picks == 0 then
		return LFGF.RaidRoleWord(cell.role) or L.RAID_CELL_ANY
	end
	local names = {}
	for _, pick in ipairs(cell.picks) do
		table.insert(names, LFGF.RaidPickName(pick))
	end
	local list = table.concat(names, L.RAID_CELL_PICKS_SEPARATOR)
	local role = LFGF.RaidRoleWord(cell.role)
	if role == nil then
		return list
	end
	return L.RAID_CELL_ROLE_PICKS_FORMAT:format(role, list)
end
