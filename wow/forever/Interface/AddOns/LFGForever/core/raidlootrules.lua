-- LFGForever -- core/raidlootrules.lua
--
-- The Raid manager's loot rules record, no UI: the Raid settings section's
-- ticks, soft reserve count, link, hard reserved items, loot council rules,
-- the Auto-response and the Raid size (core/raidmanager_config.lua shows and
-- changes it; core/raidmanager_placement.lua sizes the grid by it).
--
-- SAVED PER CHARACTER (the author's decision of 2026-12-01; the plan's
-- decision 30 had it per account) as one record, LFGForeverCharDB.raidLootRules,
-- written whole on every change. THE SAVED RECORD
-- IS THE ONE SOURCE OF TRUTH: every read cleans a fresh copy of it, so
-- nothing kept here can go stale when Blizzard's Defaults clears the key
-- (core/settings.lua, ResetOnDefaults) or when the window was never built.
-- Readable from load, with no frame: Auto-respond fills the Auto-response
-- from it (core/raidautorespond.lua).
--
-- It also SENDS THE RULES to the group's chat, the Raid controls' Send loot
-- rules button (core/raidmanager.lua); the message itself is
-- core/raidmanager_text.lua's.
-- .claude/rules/raid-manager.md, "The loot rules record, no UI" and
-- "Send loot rules"
local _, LFGF = ...
-- Every word this file shows, from core/locale.lua (loaded first).
local L = LFGF.L

local SAVED_KEY = "raidLootRules"

--- How many items each player may soft reserve: 1 to 10, the author's range,
--- 2 by default (decision L5). Published for the count dropdown.
LFGF.RAID_SOFT_RESERVE_COUNT_MAX = 10
local DEFAULT_SOFT_RESERVE_COUNT = 2

-- The record's checkboxes, and its texts.
local FLAGS = { "softReserve", "hardReserve", "msos", "lootCouncil" }
local TEXTS = { "softReserveLink", "hardReserveItems", "lootCouncilRules", "note" }

--- The rules with nothing chosen: no reserves, 2 soft reserves each, no loot
--- council, empty boxes, MS>OS ticked (decision L8), the default
--- Auto-response (decision N10, LFGF.RAID_NOTE_DEFAULT, read at call time),
--- and the Raid size on Auto (raidSize nil: the grid takes your listing's
--- size). A record or a template saved before a field existed reads that
--- field's default.
local function Defaults()
	return {
		softReserve = false,
		softReserveCount = DEFAULT_SOFT_RESERVE_COUNT,
		softReserveLink = "",
		hardReserve = false,
		hardReserveItems = "",
		msos = true,
		lootCouncil = false,
		lootCouncilRules = "",
		note = LFGF.RAID_NOTE_DEFAULT,
	}
end

--- A record from disk or from a template, made safe field by field: a tick
--- only from a boolean, the count only a whole number from 1 to 10, a text
--- only from a string, the Raid size only one the grid comes in
--- (LFGF.RAID_SIZES); anything else, or a record that is not a table, is
--- that field's default. Always a fresh table, and only the record's fields.
local function Clean(saved)
	local rules = Defaults()
	if type(saved) ~= "table" then
		return rules
	end
	for _, key in ipairs(FLAGS) do
		if type(saved[key]) == "boolean" then
			rules[key] = saved[key]
		end
	end
	local count = saved.softReserveCount
	if LFGF.IsFiniteNumber(count) and count % 1 == 0
			and count >= 1 and count <= LFGF.RAID_SOFT_RESERVE_COUNT_MAX then
		rules.softReserveCount = count
	end
	for _, key in ipairs(TEXTS) do
		if type(saved[key]) == "string" then
			rules[key] = saved[key]
		end
	end
	for _, size in ipairs(LFGF.RAID_SIZES) do
		if saved.raidSize == size then
			rules.raidSize = size
		end
	end
	return rules
end

--- The loot rules now: a fresh, cleaned copy of what is saved, the defaults
--- when nothing is. Changing it changes nothing; SetRaidLootRule does.
function LFGF.RaidLootRules()
	return Clean(LFGF.SavedValue(SAVED_KEY))
end

--- Save `rules` whole, cleaned (so a copy), or forget the saved record for
--- nil: the defaults again. What a template, Reset raid and Defaults do.
function LFGF.SetRaidLootRules(rules)
	if rules == nil then
		LFGF.SaveValue(SAVED_KEY, nil)
		return
	end
	LFGF.SaveValue(SAVED_KEY, Clean(rules))
end

--- Save one field of the record, keeping the others; a value the field may
--- not hold leaves its default.
function LFGF.SetRaidLootRule(key, value)
	local rules = LFGF.RaidLootRules()
	rules[key] = value
	LFGF.SetRaidLootRules(rules)
end

--- Whether every checkbox of `rules` is at its default: what the collapsed
--- Raid settings' warning asks (decision W2). A number or a text under an
--- unticked rule is kept, not used, so only the ticks count; nor does the
--- Raid size, which the grid below shows.
function LFGF.RaidLootRulesAtDefaults(rules)
	local defaults = Defaults()
	for _, key in ipairs(FLAGS) do
		if rules[key] ~= defaults[key] then
			return false
		end
	end
	return true
end

-------------------------------------------------------
---------- Sending the rules
-------------------------------------------------------
-- The author's decisions (2026-12-01): RAID in a raid, PARTY in a party
-- (SL1); solo, or nothing to send, a chat line says why (SL2); over 255 bytes,
-- several messages (SL3, core/raidmanager_text.lua); in a boss fight or while
-- the game hides chat, nothing sent and a chat line says why (SL4,
-- LFGF.ChatLockedDown, core/main.lua). Whoever presses it, leader or not:
-- RAID and PARTY are open to every member.

--- The group chat to send to: "RAID" in a raid, "PARTY" in a party, nil solo.
--- An answer that cannot be read counts as no.
local function GroupChat()
	if LFGF.Readable(IsInRaid(), false) == true then
		return "RAID"
	end
	if LFGF.Readable(IsInGroup(), false) == true then
		return "PARTY"
	end
	return nil
end

--- What Send loot rules would do now: the messages (the rules read afresh),
--- the chat to send them to, and why nothing can be sent, or nil. The reason
--- in this order: nothing to send, solo, chat locked down. The button's
--- tooltip shows it all; nothing is sent or printed.
function LFGF.RaidLootRulesSendState()
	local lines = LFGF.RaidLootRulesLines(LFGF.RaidLootRules())
	local chatType = GroupChat()
	local problem
	if #lines == 0 then
		problem = L.RAID_SEND_LOOT_RULES_NOTHING
	elseif chatType == nil then
		problem = L.RAID_SEND_LOOT_RULES_SOLO
	elseif LFGF.ChatLockedDown() then
		problem = L.RAID_SEND_LOOT_RULES_LOCKED
	end
	return lines, chatType, problem
end

--- Send the loot rules to the group's chat, each message in turn. When they
--- cannot be sent, nothing is, and a chat line says why. Returns whether they
--- were sent.
function LFGF.SendRaidLootRules()
	local lines, chatType, problem = LFGF.RaidLootRulesSendState()
	if problem then
		LFGF.Print(problem)
		return false
	end
	for _, line in ipairs(lines) do
		C_ChatInfo.SendChatMessage(line, chatType)
	end
	return true
end
