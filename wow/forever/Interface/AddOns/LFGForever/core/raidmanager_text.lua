-- LFGForever -- core/raidmanager_text.lua
--
-- The Raid settings Note's variables, no UI: %wanted% (who the raid still
-- needs), %loot_rules%, %sr_number%, %sr_link% and %hr_items%, and the note
-- filled in. Every word is English, like every message LFG Forever sends
-- (.claude/rules/language-packs.md): the class words of %class%
-- (LFGF.ASK_TO_JOIN_CLASS_NAMES) and the tree words of %talents%
-- (LFGF.TALENT_TREE_ROLES), both read at call time.
-- .claude/rules/raid-manager.md, "The Note"
local _, LFGF = ...

--- The note a new install, Reset raid and Defaults start from (decision N10).
LFGF.RAID_NOTE_DEFAULT = "Need %wanted%. Loot: %loot_rules%"

--- A chat line's limit: the chat box holds 255 bytes (visibleBytes,
--- Blizzard_ChatFrameBase/Mainline/ChatFrameEditBox.xml:3), so the note is
--- measured in bytes (decision N11).
LFGF.RAID_NOTE_MAX_BYTES = 255

-------------------------------------------------------
---------- The words
-------------------------------------------------------
local ROLE_WORDS = { TANK = "tank", HEALER = "healer", DAMAGER = "dps" }
-- The order wants are listed in: tanks, healers, dps, then an Any cell whose
-- picks share no role (decision N7).
local GROUPS = { TANK = 1, HEALER = 2, DAMAGER = 3 }
local ANY_GROUP = 4
-- A group's plain word: an Any group reads as dps, as an Any cell with no
-- picks does (decision N6).
local GROUP_WORDS = { "tank", "healer", "dps", "dps" }
-- Over this many SPECIFIC wants, a role with several shrinks to its plain
-- word (decisions N7, N12).
local MAX_WANTS = 5

local specs              -- id -> { class, role, word, twoRoles }, built on first use
local damageOnly         -- class -> true when every tree only deals damage

--- The trees' words, from %talents%'s table by the tree's place in its class.
--- Feral is listed twice in the cells (a tank and a damage tree, the plan's
--- thought 16), so a tree's place counts each name once, and a name with two
--- roles is marked: it says its role too ("feral druid tank").
local function BuildSpecs()
	specs, damageOnly = {}, {}
	for class, list in pairs(LFGF.RAID_SPECS) do
		local words = LFGF.TALENT_TREE_ROLES[class]
		local places, count, roles = {}, 0, {}
		for _, spec in ipairs(list) do
			local tree = spec.id:match(":(.+)$"):gsub("_TANK$", ""):gsub("_DAMAGE$", "")
			if places[tree] == nil then
				count = count + 1
				places[tree] = count
			end
			roles[tree] = (roles[tree] or 0) + 1
		end
		local onlyDamage = true
		for _, spec in ipairs(list) do
			local tree = spec.id:match(":(.+)$"):gsub("_TANK$", ""):gsub("_DAMAGE$", "")
			specs[spec.id] = { class = class, role = spec.role, word = words[places[tree]],
				twoRoles = roles[tree] > 1 }
			if spec.role ~= "DAMAGER" then
				onlyDamage = false
			end
		end
		damageOnly[class] = onlyDamage
	end
end

local function ClassWord(class)
	return LFGF.ASK_TO_JOIN_CLASS_NAMES[class]
end

--- "A", "A and B", "A, B and C".
local function JoinAnd(list)
	if #list == 1 then
		return list[1]
	end
	return table.concat(list, ", ", 1, #list - 1) .. " and " .. list[#list]
end

-------------------------------------------------------
---------- %wanted%
-------------------------------------------------------
--- The group a cell's want is listed under: its role's, and for an Any cell
--- the role its picks all play (a tree's role, damage for a damage-only
--- class), else after dps. An Any cell with no picks reads as dps (N6).
local function GroupOf(cell)
	if cell.role ~= "ANY" then
		return GROUPS[cell.role]
	end
	if #cell.picks == 0 then
		return GROUPS.DAMAGER
	end
	local role
	for _, pick in ipairs(cell.picks) do
		local spec = specs[pick]
		local played = spec and spec.role or (damageOnly[pick] and "DAMAGER" or nil)
		if played == nil or (role ~= nil and role ~= played) then
			return ANY_GROUP
		end
		role = played
	end
	return GROUPS[role]
end

--- One cell's want (decisions N4, N5): its classes first, "warrior/paladin
--- tank", the role word left off on an Any cell and for damage-only classes
--- on a damage cell; then its trees, one class's trees sharing the class word,
--- "holy/disc priest", a tree of two roles in full, "feral druid tank"; all
--- joined "/".
local function CellWant(cell)
	local classes, pieces = {}, {}
	local treesOf, classOrder = {}, {}
	for _, pick in ipairs(cell.picks) do
		local spec = specs[pick]
		if spec == nil then
			table.insert(classes, pick)
		elseif spec.twoRoles then
			table.insert(classOrder, { full = spec.word .. " " .. ClassWord(spec.class)
				.. " " .. ROLE_WORDS[spec.role] })
		else
			if treesOf[spec.class] == nil then
				treesOf[spec.class] = {}
				table.insert(classOrder, { class = spec.class })
			end
			table.insert(treesOf[spec.class], spec.word)
		end
	end
	if #classes > 0 then
		local words, allDamage = {}, true
		for _, class in ipairs(classes) do
			table.insert(words, ClassWord(class))
			allDamage = allDamage and damageOnly[class]
		end
		local text = table.concat(words, "/")
		if cell.role ~= "ANY" and not (cell.role == "DAMAGER" and allDamage) then
			text = text .. " " .. ROLE_WORDS[cell.role]
		end
		table.insert(pieces, text)
	end
	for _, entry in ipairs(classOrder) do
		if entry.full then
			table.insert(pieces, entry.full)
		else
			table.insert(pieces, table.concat(treesOf[entry.class], "/") .. " " .. ClassWord(entry.class))
		end
	end
	return table.concat(pieces, "/")
end

--- A pick's need, what %wanted% names once however many cells want it
--- (decisions N21-N25): a tree plays its own role; a class plays its cell's,
--- "ANY" on an Any cell. One class on two roles is two needs (N24).
local function NeedOf(role, pick)
	local spec = specs[pick]
	if spec then
		return { key = spec.role .. "|" .. pick, role = spec.role, class = spec.class }
	end
	return { key = role .. "|" .. pick, role = role, class = pick, isClass = true }
end

--- Does a wider need among `all` (key -> true) name `need` already? An Any
--- cell's class names its class on every role and every tree of it (N23); a
--- class on a role names its trees of that role (N22). An Any cell's class is
--- the widest, so nothing covers it, not even its own key.
local function Covered(need, all)
	if need.isClass and need.role == "ANY" then
		return false
	end
	if all["ANY|" .. need.class] then
		return true
	end
	return not need.isClass and all[need.role .. "|" .. need.class] == true
end

--- Does every need of `small` sit in `big`?
local function NeedsWithin(small, big)
	for key in pairs(small.needs) do
		if not big.needs[key] then
			return false
		end
	end
	return true
end

--- Is `entry` a smaller part of another cell, its needs all there and that
--- cell's more (N25)? Two cells with the same needs both stay: the first in
--- list order keeps them.
local function InsideBigger(entry, entries)
	for _, other in ipairs(entries) do
		if NeedsWithin(entry, other) and not NeedsWithin(other, entry) then
			return true
		end
	end
	return false
end

--- The cells with picks, each cut to the needs %wanted% names from it, in
--- list order (tanks, healers, dps, Any; grid order within). A need a wider
--- one covers leaves every cell (N22, N23); a cell whose needs all sit in a
--- bigger cell drops; then each cell keeps only the needs no cell before it
--- kept (N25), and a cell left with none drops. Each is a new
--- { role, picks }, its picks in the cell's own order, so CellWant writes it
--- as it writes a cell (N21) and the cells are left untouched.
local function UniqueCells(cells)
	local all = {}
	for _, cell in ipairs(cells) do
		for _, pick in ipairs(cell.picks) do
			all[NeedOf(cell.role, pick).key] = true
		end
	end

	-- Each cell's needs left after covering: `needs` is need key -> true,
	-- `pickKey` pick -> need key. A cell left with none (no picks, or all
	-- covered) needs no filter: it sits inside any cell with a need, and the
	-- claims below drop what stays empty.
	local entries = {}
	for index, cell in ipairs(cells) do
		local entry = { role = cell.role, index = index, group = GroupOf(cell), picks = {}, needs = {},
			pickKey = {} }
		for _, pick in ipairs(cell.picks) do
			local need = NeedOf(cell.role, pick)
			if not Covered(need, all) then
				entry.needs[need.key] = true
				entry.pickKey[pick] = need.key
				table.insert(entry.picks, pick)
			end
		end
		table.insert(entries, entry)
	end
	table.sort(entries, function(a, b)
		if a.group ~= b.group then
			return a.group < b.group
		end
		return a.index < b.index
	end)

	local kept, claimed = {}, {}
	for _, entry in ipairs(entries) do
		if not InsideBigger(entry, entries) then
			local cell = { role = entry.role, picks = {} }
			for _, pick in ipairs(entry.picks) do
				local key = entry.pickKey[pick]
				if not claimed[key] then
					claimed[key] = true
					table.insert(cell.picks, pick)
				end
			end
			if #cell.picks > 0 then
				table.insert(kept, cell)
			end
		end
	end
	return kept
end

--- What %wanted% says for these empty cells (decisions N2-N7, N21-N25): each
--- need once, every cell with picks written from what UniqueCells leaves it,
--- tanks, healers, dps, then Any cells whose picks share no role; a plain role
--- beside a specific want of its role reads "any tank"; over 5 specific wants
--- (a plain role never counts, N12), a role with several shrinks to its plain
--- word; "A, B and C", or "none" with nothing empty. With `rolesOnly`, each
--- cell's plain role word alone (decision N11). The cells are left untouched.
function LFGF.RaidWantedText(cells, rolesOnly)
	if specs == nil then
		BuildSpecs()
	end
	-- Per group, its specific wants in list order and its plain word.
	local specific, plain = { {}, {}, {}, {} }, {}
	for _, cell in ipairs(cells) do
		if rolesOnly or #cell.picks == 0 then
			plain[GroupOf(cell)] = true
		end
	end
	if not rolesOnly then
		-- A cell's leftover picks are filed by the role they play now, so an
		-- Any cell left with a shadow priest reads among the dps.
		for _, cell in ipairs(UniqueCells(cells)) do
			table.insert(specific[GroupOf(cell)], CellWant(cell))
		end
	end

	-- Each group's specific wants, then its plain word last, "any tank" when
	-- it is not alone. Only the specific wants count toward the limit, so a
	-- plain role never hides the picks beside it (decision N12).
	local groups, count = {}, 0
	for index = 1, ANY_GROUP do
		local wants = specific[index]
		count = count + #wants
		if plain[index] then
			table.insert(wants, (#wants > 0 and "any " or "") .. GROUP_WORDS[index])
		end
		groups[index] = wants
	end

	local list, listed = {}, {}
	for index, wants in ipairs(groups) do
		if count > MAX_WANTS and #wants > 1 then
			wants = { GROUP_WORDS[index] }
		end
		for _, want in ipairs(wants) do
			if not listed[want] then
				listed[want] = true
				table.insert(list, want)
			end
		end
	end
	if #list == 0 then
		return "none"
	end
	return JoinAnd(list)
end

--- The empty cells of the grid's current size, in grid order: a cell with no
--- member, a red-bordered member filling theirs (decision N3).
local function EmptyCells()
	local plan = LFGF.RaidPlan()
	local cells = {}
	for slot = 1, plan.size do
		if plan.cells[slot] == nil then
			table.insert(cells, LFGF.RaidCell(plan.size, slot))
		end
	end
	return cells
end

--- %wanted% for the plan now.
function LFGF.RaidWanted(rolesOnly)
	return LFGF.RaidWantedText(EmptyCells(), rolesOnly)
end

-------------------------------------------------------
---------- The loot rules
-------------------------------------------------------
--- A box's text with its ends trimmed.
local function Trim(text)
	return (text:match("^%s*(.-)%s*$"))
end

--- %loot_rules% for the loot rules record (core/raidmanager_config.lua),
--- each part only while ticked: "2 SR, HR: items, MS>OS, Loot Council: rules";
--- "HR" and "Loot Council" alone for an empty box; "" with nothing ticked
--- (decisions N8, N8a).
function LFGF.RaidLootRulesText(rules)
	local parts = {}
	if rules.softReserve then
		table.insert(parts, rules.softReserveCount .. " SR")
	end
	if rules.hardReserve then
		local items = Trim(rules.hardReserveItems)
		table.insert(parts, items == "" and "HR" or "HR: " .. items)
	end
	if rules.msos then
		table.insert(parts, "MS>OS")
	end
	if rules.lootCouncil then
		local text = Trim(rules.lootCouncilRules)
		table.insert(parts, text == "" and "Loot Council" or "Loot Council: " .. text)
	end
	return table.concat(parts, ", ")
end

-------------------------------------------------------
---------- The Send loot rules message
-------------------------------------------------------
-- The author's format (2026-12-01): "<number> SR <link>. HR: <items>.
-- <Loot council text>. MS>OS". Each part only while its checkbox is ticked;
-- HR and the loot council also only with text in their box; SR with no link
-- is its count alone ("2 SR."). English, as everything LFG Forever sends to
-- other players. Apart from %loot_rules%, which keeps its own short form
-- (decision SL7). .claude/rules/raid-manager.md, "Send loot rules"

--- `text` as a sentence: a period added, unless it already ends in one,
--- or in ! or ?.
local function Sentence(text)
	if text:find("[%.!?]$") then
		return text
	end
	return text .. "."
end

--- The message's parts, in the author's order, each already a sentence
--- but MS>OS.
local function SendParts(rules)
	local parts = {}
	if rules.softReserve then
		local link = Trim(rules.softReserveLink)
		local reserve = rules.softReserveCount .. " SR"
		table.insert(parts, Sentence(link == "" and reserve or reserve .. " " .. link))
	end
	if rules.hardReserve then
		local items = Trim(rules.hardReserveItems)
		if items ~= "" then
			table.insert(parts, Sentence("HR: " .. items))
		end
	end
	if rules.lootCouncil then
		local text = Trim(rules.lootCouncilRules)
		if text ~= "" then
			table.insert(parts, Sentence(text))
		end
	end
	if rules.msos then
		table.insert(parts, "MS>OS")
	end
	return parts
end

--- The Send loot rules message for `rules` (core/raidlootrules.lua's
--- record), as the chat messages it takes: one, or, over 255 bytes, several
--- (decision SL3). Parts joined with a space while they fit in one message; a
--- part longer than one starts a message of its own and is broken
--- (LFGF.ChatMessages, core/main.lua), and the next part may join its last
--- piece. An empty list when nothing would be written.
function LFGF.RaidLootRulesLines(rules)
	local max = LFGF.CHAT_MESSAGE_MAX_BYTES
	local lines, line = {}, nil
	local function Close()
		if line then
			table.insert(lines, line)
		end
		line = nil
	end
	for _, part in ipairs(SendParts(rules)) do
		if #part > max then
			Close()
			local pieces = LFGF.ChatMessages(part)
			for i = 1, #pieces - 1 do
				table.insert(lines, pieces[i])
			end
			part = pieces[#pieces]
		elseif line and #line + 1 + #part <= max then
			part = line .. " " .. part
		else
			Close()
		end
		line = part
	end
	Close()
	return lines
end

-------------------------------------------------------
---------- The note filled in
-------------------------------------------------------
--- The variables' values; the soft and hard reserve ones only while their
--- checkbox is ticked (decision N9).
local function Values(rules, rolesOnly)
	return {
		wanted = LFGF.RaidWanted(rolesOnly),
		loot_rules = LFGF.RaidLootRulesText(rules),
		sr_number = rules.softReserve and tostring(rules.softReserveCount) or "",
		sr_link = rules.softReserve and Trim(rules.softReserveLink) or "",
		hr_items = rules.hardReserve and Trim(rules.hardReserveItems) or "",
	}
end

--- `note` with every %name% it knows filled in, in one pass, so a value is
--- put in as plain text and never filled again; a name it does not know, or
--- in other letters, stays as typed.
local function Fill(note, values)
	return (note:gsub("%%([%a_]+)%%", function(name)
		return values[name]
	end))
end

--- Whether a filled note is longer than one chat line, in bytes.
function LFGF.RaidNoteTooLong(text)
	return #text > LFGF.RAID_NOTE_MAX_BYTES
end

--- The note filled in for the plan now. Over one chat line, %wanted% is
--- rebuilt from roles only (decision N11). Returns the text, whether that
--- shortened it, and the full text's length in bytes.
function LFGF.RaidFillNote(note, rules)
	local text = Fill(note, Values(rules))
	local fullLength = #text
	if LFGF.RaidNoteTooLong(text) then
		local short = Fill(note, Values(rules, true))
		if short ~= text then
			return short, true, fullLength
		end
	end
	return text, false, fullLength
end
