-- LFGForever -- core/raidautorespond.lua
--
-- The Raid manager's Auto-respond, no UI: while it is ON, everyone who
-- whispers you gets your Auto-response back (core/raidlootrules.lua's note,
-- filled in by core/raidmanager_text.lua, as the Copy button fills it), once
-- per player. The button that switches it, which the player sees as
-- "Raid manager: ON" / "Raid manager: OFF", sits in the Raid controls section
-- (core/raidmanager.lua).
--
-- The author's decisions (2026-12-01):
--   * REMEMBERED ON PER CHARACTER: left ON, it is ON again after a /reload or
--     login, with one chat line once logged in, only while Raid manager is on
--     and a Group Finder listing is up at the login; otherwise it is
--     forgotten. The players already answered are forgotten whenever it
--     turns OFF, by the button or by itself, and at every load;
--   * NOBODY IS SKIPPED but a player already answered: GMs, yourself, your
--     group. Once per player also stops a loop with another auto-responder,
--     or with yourself. Battle.net whispers are another event: no reply;
--   * A CHANGED MESSAGE STARTS THE LIST AGAIN (2026-12-01): on every whisper
--     the message is filled in afresh; when it differs from the one kept in
--     memory (a move in Raid groups, 2 SR to 3 SR, a new Auto-response), the
--     whole answered list is emptied and the new text kept, then the whisper
--     is answered as usual. Nobody is whispered unprompted;
--   * A WHISPER IS DROPPED, never answered later, in chat lockdown or during
--     the Encounter, ChallengeMode, PvPMatch or Chat restriction, or when its
--     sender cannot be read: the sender is SecretInChatMessagingLockdown
--     (CHAT_MSG_WHISPER, ChatInfoDocumentation.lua), and SendChatMessage may
--     not be handed a hidden name (AllowedWhenUntainted);
--   * AN EMPTY OR TOO LONG MESSAGE sends nothing and marks nobody, with a chat
--     line the first time; it stays ON. Over 255 bytes the client raises a
--     Lua error and sends nothing (a client probe, 2026-11-30);
--   * IT SWITCHES ITSELF OFF, with a chat line, when the raid fills up, when
--     the Group Finder listing that was up ends, and on a template, Reset raid
--     or Defaults (core/raidmanager.lua); with NO line when Raid manager is
--     turned off in the settings. Each only on a CHANGE while ON: switched ON with a full raid or no
--     listing, it stays ON. Leaving the group or losing the lead never
--     switches it OFF. The raid's fullness is read only from a SETTLED
--     roster look (LFGF.RaidRosterSettled): after a load or a loading screen
--     the group can read half there. Turned ON (by the login or the button)
--     while the group is read only in part, "full" is taken afresh at the
--     first settled look; turned ON in a group read whole, at once;
--   * WHILE ON, THE + BUTTON'S WHISPER ENDS WITH THE LOOT RULES (2026-12-01):
--     the players list's + button whispers %loot_rules%'s short form after
--     its message, which core/main.lua puts together (LFGF.InviteWhispers);
--     never a whisper of its own.
-- .claude/rules/raid-manager.md, "Auto-respond" and "The loot rules on an
-- invite"
local _, LFGF = ...
-- Every word this file shows, from core/locale.lua (loaded first).
local L = LFGF.L

local SAVED_KEY = "raidAutoRespond"

local on = false
local answered = {}   -- player key -> true, while ON
local kept            -- the message as last filled in for a whisper
local warned = false  -- the "sends nothing" line printed, while ON
local wasFull         -- the raid had no empty cell at the last settled look;
                      -- nil after a load, until the first settled look
local hadListing      -- a listing was up at the last look
local listedInGroup   -- ...and you were in a group then

local frame = CreateFrame("Frame")

local function Full()
	return LFGF.RaidWanted() == "none"
end

local function Listed()
	return C_LFGList.HasActiveEntryInfo() == true
end

local function InGroup()
	return LFGF.Readable(IsInGroup(), false) == true
end

--- The message now: the Auto-response filled in (%wanted% from roles only
--- when that makes it fit, LFGF.RaidFillNote), whether or not it can be sent.
local function Message()
	local rules = LFGF.RaidLootRules()
	return (LFGF.RaidFillNote(rules.note, rules))
end

--- Why `text` cannot be sent (empty, or over 255 bytes), or nil.
local function Problem(text)
	if not text:find("%S") then
		return L.RAID_AUTO_RESPOND_EMPTY
	end
	if LFGF.RaidNoteTooLong(text) then
		return L.RAID_AUTO_RESPOND_TOO_LONG_FORMAT:format(#text, LFGF.RAID_NOTE_MAX_BYTES)
	end
	return nil
end

--- Is Auto-respond ON?
function LFGF.AutoRespondOn()
	return on
end

--- Why nothing would be sent now (the message is empty or too long), or nil:
--- the button's tooltip shows it in red.
function LFGF.AutoRespondProblem()
	return Problem(Message())
end

-- What the + button's whisper ends with: the loot rules, %loot_rules%'s
-- short form, while ON, read when the + is clicked; nothing while OFF.
LFGF.SetInviteLootRulesSource(function()
	if not on then
		return nil
	end
	return LFGF.RaidLootRulesText(LFGF.RaidLootRules())
end)

--- Switch Auto-respond ON or OFF. `offLine`, the sentence a chat line prints,
--- is handed over when it switches itself OFF; by the button, nothing is
--- printed. Either way the players already answered are forgotten. Nothing
--- when it is already so. Switched ON in a group the roster has read only in
--- part, its "full" baseline waits for the first settled look (CheckFull), as
--- after a login: a name still "Unknown" is not an empty cell. Solo there is
--- no group to wait for.
function LFGF.SetAutoRespond(turnOn, offLine)
	turnOn = turnOn == true
	if turnOn == on then
		return
	end
	on = turnOn
	answered, warned = {}, false
	LFGF.SaveValue(SAVED_KEY, on or nil)
	if on then
		wasFull = Full()
		if LFGF.RaidRosterKind() ~= "solo" and not LFGF.RaidRosterSettled() then
			wasFull = nil
		end
		hadListing, listedInGroup = Listed(), InGroup()
		frame:RegisterEvent("CHAT_MSG_WHISPER")
		frame:RegisterEvent("LFG_LIST_ACTIVE_ENTRY_UPDATE")
	else
		frame:UnregisterAllEvents()
		if offLine then
			LFGF.Print(offLine)
		end
	end
	EventRegistry:TriggerEvent(LFGF.EVENT_AUTO_RESPOND_CHANGED, on)
end

local function OnWhisper(sender)
	-- In chat lockdown or during the Encounter, ChallengeMode, PvPMatch or
	-- Chat restriction (core/main.lua): dropped, never answered later.
	if LFGF.ChatLockedDown() then
		return
	end
	-- No key for a sender who cannot be read (LFGF.PlayerKey reads through
	-- LFGF.Readable), so a hidden name is never handed on.
	local key = LFGF.PlayerKey(sender)
	if key == nil then
		return
	end
	-- Filled in afresh for every whisper. A different message from the one
	-- kept means everyone answered so far has an older one: the list starts
	-- again. A message that cannot be sent counts too, so whoever was
	-- answered before it was emptied is answered again once it is put back.
	local message = Message()
	if message ~= kept then
		answered, kept = {}, message
	end
	if answered[key] then
		return
	end
	local problem = Problem(message)
	if problem then
		if not warned then
			warned = true
			LFGF.Print(problem)
		end
		return
	end
	-- Marked first, so a send the client refuses is not tried again.
	answered[key] = true
	LFGF.Whisper(sender, message)
end

--- The raid filled up: its last empty cell taken, by a join or a move. Read
--- only while the roster's last look was settled: a group half there (after
--- a load, a loading screen, an "Unknown" name) is not a raid that emptied
--- and fills again. When "full" waits (a load or a click in a group read in
--- part), the first settled look takes it, and whether you are in a group,
--- afresh: the earlier reading came before the group. Not whether you are
--- listed: that was read at the login or the click, and every listing update
--- since keeps it, so a listing that ends in the same moment still counts.
--- A new grid size (Raid size, or Auto following your listing), which the
--- placement's event names (`resized`), is never the raid filling up: it
--- takes the baseline afresh, at the next settled look when this one is not,
--- so only a later join or move into the last empty cell switches it OFF.
local function CheckFull(_, resized)
	if not on then
		return
	end
	if not LFGF.RaidRosterSettled() then
		if resized == true then
			wasFull = nil
		end
		return
	end
	local full = Full()
	if wasFull == nil then
		wasFull = full
		listedInGroup = InGroup()
		return
	end
	if resized == true then
		wasFull = full
		return
	end
	if full and not wasFull then
		LFGF.SetAutoRespond(false, L.RAID_AUTO_RESPOND_OFF_FULL)
		return
	end
	wasFull = full
end

--- The listing that was up ended, and you did not leave the group meanwhile:
--- leaving a listed group ends the listing for you, and leaving never switches
--- Auto-respond OFF. Only grouped then and solo now is a leave; someone joining
--- your solo listing can change the roster with no listing update of its own.
--- Asked a frame after the listing's update, so the roster's own update,
--- whichever came first, is in.
local function CheckListing()
	if not on then
		return
	end
	local listed, grouped = Listed(), InGroup()
	local left = listedInGroup and not grouped
	if hadListing and not listed and not left then
		LFGF.SetAutoRespond(false, L.RAID_AUTO_RESPOND_OFF_LISTING)
		return
	end
	hadListing, listedInGroup = listed, grouped
end

frame:SetScript("OnEvent", function(_, event, _, sender)
	if event == "CHAT_MSG_WHISPER" then
		OnWhisper(sender)
	elseif event == "LFG_LIST_ACTIVE_ENTRY_UPDATE" then
		C_Timer.After(0, CheckListing)
	end
end)

-- Every join, leave and move ends in the placement's plan change
-- (core/raidmanager_placement.lua), and so does a change of the grid's size
-- (Raid size, or your listing under Auto), which it names: the placement
-- keeps the one record of the size.
EventRegistry:RegisterCallback(LFGF.EVENT_RAID_PLAN_CHANGED, CheckFull, frame)

-- Raid manager turned off in the settings: OFF, with no chat line.
EventRegistry:RegisterCallback(LFGF.EVENT_RAID_MANAGER_CHANGED, function(_, shown)
	if not shown then
		LFGF.SetAutoRespond(false)
	end
end, frame)

-- Left ON: ON again once logged in, with one line to say so. Its "full"
-- baseline is kept when the group was read whole at the load (an ordinary
-- /reload in a group), so the first change after it is judged like any
-- other; otherwise it waits for the first settled roster look (CheckFull).
-- A solo look after a load is never settled, so solo it waits too: the group
-- may not have arrived yet. After PLAYER_LOGIN, so the line comes after the
-- load greeting. Only a saved true counts, only while Raid manager is on, and
-- only with a Group Finder listing up at that moment: the listing auto-off
-- fires only when a listing it saw ends, so one that ended while you were
-- away could never switch it OFF.
-- Otherwise it is forgotten, with no line, and never comes back by itself.
EventUtil.ContinueOnPlayerLogin(function()
	if on or LFGF.SavedValue(SAVED_KEY) ~= true then
		return
	end
	if not LFGF.ShowRaidManager() or not Listed() then
		LFGF.SaveValue(SAVED_KEY, nil)
		return
	end
	LFGF.SetAutoRespond(true)
	if not LFGF.RaidRosterSettled() then
		wasFull = nil
	end
	LFGF.Print(L.RAID_AUTO_RESPOND_ON)
end)
