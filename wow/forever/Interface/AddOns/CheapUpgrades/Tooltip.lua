-- Tooltip.lua: adds Cheap Upgrades info to every item tooltip (bags, loot, AH, links):
-- the lowest AH price, and how big an upgrade gear is for each spec you follow (ticked in the settings),
-- with a per-stat breakdown for the first of them.
local _, CU = ...
local L = CU.L

local Scoring = CU.Scoring
local Engine = CU.Engine
local History = CU.History

-- Our lines sit in one block under a clear header (the name in the logo's green), so it's obvious
-- which addon they come from - like other big addons mark theirs.

local function Hex(r, g, b) return ("|cff%02x%02x%02x"):format(r * 255, g * 255, b * 255) end

-- Everything about how an item compares to what you wear, for one spec (ctx: CU:SpecContext;
-- default: the spec chosen in the window). Returns nil for non-gear, or a table:
--   state = "upgrade" | "worse" | "equipped" | "armor" | "unusable"
--   gain, old, new, pct, slot, slotName, specName, reqLevel, size (+ color), equiv + equivStat,
--   diff = per-stat list from Scoring.Diff, replaced = links of the items it replaces
function CU:UpgradeInfo(link, ctx)
	ctx = ctx or self.ctx
	if not ctx or not link then return nil end
	local _, _, _, equipLoc, _, classID, subclassID = Engine.GetItemInfoInstant(link)
	if not Scoring.EQUIP[equipLoc] then return nil end
	local stats = Engine.ItemStats(link)
	if not stats then return nil end
	local spec = ctx.spec or self:GetSpec()
	local info = { specName = spec and spec.name or "?" }

	for _, e in pairs(ctx.equippedAll or ctx.equipped) do
		if e.link == link then info.state = "equipped"; return info end
	end
	if CU.WeaponRules.IsPole(classID, subclassID) then return nil end -- fishing poles: never a verdict
	-- the weapon setting: a kind of weapon you chose not to use says so instead of a verdict
	local def0 = Scoring.EQUIP[equipLoc]
	if def0 and not Engine.WeaponAllowed(ctx.weaponPref, def0.kind) then info.state = "weaponpref"; info.weaponPref = ctx.weaponPref; return info end
	local itemID0 = Engine.GetItemInfoInstant(link)
	if not Scoring.CanUse(ctx.class, ctx.level, classID, subclassID, equipLoc, itemID0) or not Engine.SkillFits(ctx, itemID0, link)
		or not Engine.HandOK(equipLoc, ctx.canDualWield) or not CU.WeaponRules.ClassLineOK(ctx.class, itemID0, link) then
		info.state = "unusable"; return info
	end
	if Scoring.Useless(ctx.class, classID, subclassID) then info.state = "noshots"; return info end
	local rules = CU.WeaponRules
	local resolved, why, need = rules.Resolve(ctx, classID, subclassID, equipLoc)
	if not resolved then
		if why == "pole" then return nil end -- never measured, so no verdict at all
		info.state = why
		-- an alt saved before 0.18.6: nobody knows what they learned, so don't say they haven't (N2)
		if why == "untrained" and ctx.who and ctx.trained == nil then info.needsLogin = true end
		if why == "ability" then
			info.ability = rules.AbilityText(ctx, need)
			info.canTick = rules.TickLifts(ctx, need, classID, subclassID, equipLoc)
		end
		return info
	end
	if not ctx.who and not rules.RequirementsMet(link, itemID0) then info.state = "requirement"; return info end
	-- not your armor type: never an upgrade, but still show how it compares (you may wear it anyway)
	local wrongArmor = not rules.ArmorOK(ctx, classID, subclassID, equipLoc)
	-- a one-hander your abilities allow in one hand only is compared as that hand's weapon from here on
	stats = rules.StatsFor(stats, equipLoc, resolved)
	equipLoc = resolved
	local score = Scoring.Score(stats, ctx.weights, ctx.level)
	-- a one-hander for a dual wielder may go in the off hand, where it is worth less
	local offScore = (equipLoc == "INVTYPE_WEAPON" and ctx.canDualWield)
		and (Scoring.Score(Scoring.AsOffhand(stats), ctx.weights, ctx.level)) or nil
	local uid = Engine.UniqueID((Engine.GetItemInfoInstant(link)))
	-- fishing: the bag weapon that stands in as the item to beat is one item, so it can't also go in the other hand
	for _, s in ipairs({ Scoring.SLOTS.MAINHAND, Scoring.SLOTS.OFFHAND }) do
		local e = ctx.equipped[s]
		if e and e.fromBags and e.link == link then uid = e.itemID end
	end
	-- hit and expertise count only up to their caps (Scoring.HitCap): in the gain, in which ring / trinket / hand it
	-- replaces, and in the % (Scoring.Compare with Scoring.CapBase)
	local newHit = ctx.hit and Scoring.HitOf(stats, ctx.hit.kind) or 0
	local newExp = stats.EXPERTISE or 0
	local cap = Scoring.CapBase(ctx.hit, ctx.exp, ctx.equipped, CU.Engine.HitIn, CU.Engine.ExpertiseIn)
	local gain, old, slot = Scoring.Compare(equipLoc, score, ctx.equipped, ctx.canDualWield, uid, offScore, cap, newHit, newExp)
	if not gain then
		if wrongArmor then info.state = "armor"; return info end
		-- a shield, off-hand book or off-hand weapon while you wear a two-hander: say why there's no verdict
		local mh = ctx.equipped[Scoring.SLOTS.MAINHAND]
		local def = Scoring.EQUIP[equipLoc]
		if def and def.kind == "oh" and mh and mh.kind == "2h" then info.state = "needs1h"; return info end
		return nil
	end

	local oldStats, replaced = {}, {}
	for _, s in ipairs(Scoring.ReplacedSlots(equipLoc, slot, ctx.equipped)) do
		local e = ctx.equipped[s]
		if e then
			replaced[#replaced + 1] = e.link
			local st = Engine.ItemStats(e.link) or {}
			oldStats[#oldStats + 1] = (s == Scoring.SLOTS.OFFHAND) and Scoring.AsOffhand(st) or st
		end
	end
	-- in the off hand: compare off-hand DPS with off-hand DPS
	local mainScore = score
	local inOff = slot == Scoring.SLOTS.OFFHAND and offScore ~= nil
	if inOff then score, stats = offScore, Scoring.AsOffhand(stats) end

	local minLevel = select(5, Engine.GetItemInfo(link))
	info.state = gain > 0 and "upgrade" or "worse"
	info.gain, info.old, info.new, info.slot = gain, old, score, slot
	info.pct = old > 0 and (gain / old * 100) or nil
	info.slotName = Scoring.SLOT_NAMES[slot] or "?"
	info.reqLevel = (minLevel and minLevel > ctx.level) and minLevel or nil
	info.size, info.r, info.g, info.b = Scoring.SizeLabel(gain, info.pct or 100, old)
	info.equiv, info.equivStat = Scoring.Equivalent(gain, ctx.weights, ctx.level)
	info.diff = Scoring.Diff(stats, Scoring.SumStats(oldStats), ctx.weights, ctx.level)
	info.replaced = replaced
	-- rings, trinkets, one-handers when dual wielding: the gain against each item you wear
	info.perSlot = Scoring.ComparePerSlot(equipLoc, mainScore, ctx.equipped,
		ctx.canDualWield, uid, offScore, cap, newHit, newExp)
	-- part of the value is the average of a proc or Use: effect (said once under the lines)
	for stat, v in pairs(stats) do
		if Scoring.ProcBase(stat) and v ~= 0 and Scoring.WeightOf(ctx.weights, stat) > 0 then info.proc = true end
	end
	if wrongArmor then info.state = "armor" end
	return info
end

local RED, GREY = "|cffff1010", "|cffaaaaaa"

-- "+22%" colored by size, red when worse, "NEW" for an empty slot.
local function PctText(gain, old)
	if not old or old <= 0 then return gain > 0 and ("|cff00ff00" .. L["NEW"] .. "|r") or (GREY .. "-|r") end
	local pct = gain / old * 100
	if gain <= 0 then return ("%s%+.0f%%|r"):format(RED, pct) end
	local _, r, g, b = Scoring.SizeLabel(gain, pct, old)
	-- an item that hardly counts for you (e.g. armor only) makes any real item a huge %: cap it
	if pct >= 999 then return Hex(r, g, b) .. ">999%|r" end
	return ("%s%+.0f%%|r"):format(Hex(r, g, b), pct)
end
CU.PctText = PctText

-- The value part of a spec's line: "+22%", or "R1 +5%  R2 +18%" for rings, trinkets and dual wielding.
local function ValueText(i)
	local text
	if i.perSlot then
		local parts = {}
		for _, p in ipairs(i.perSlot) do
			parts[#parts + 1] = "|cffb0b0b0" .. (Scoring.SLOT_SHORT[p.slot] or "?") .. "|r " .. PctText(p.gain, p.old)
		end
		text = table.concat(parts, "  ")
	else
		text = PctText(i.gain, i.old)
	end
	if i.reqLevel then text = text .. " " .. RED .. L["lvl %d"]:format(i.reqLevel) .. "|r" end
	return text
end

local function Compared(i)
	return i.state == "upgrade" or i.state == "worse" or (i.state == "armor" and i.gain ~= nil)
end

-- A note instead of a percentage ("Equipped", "Your class can't use this", ...).
local function NoteText(i)
	if i.state == "equipped" then return GREY .. L["Equipped"] .. "|r" end
	if i.state == "unusable" then return RED .. L["Your class can't use this"] .. "|r" end
	if i.state == "noshots" then return RED .. L["Hunters can't use their shots with a thrown weapon"] .. "|r" end
	if i.state == "armor" then return RED .. L["Not your armor type"] .. "|r" end
	if i.state == "untrained" and i.needsLogin then return GREY .. L["Log in on this character once to see weapons for them."] .. "|r" end
	if i.state == "untrained" then return RED .. L["You haven't learned to use this type"] .. "|r" end
	if i.state == "ability" then return RED .. L["You couldn't use %s with this"]:format(i.ability or "?") .. "|r" end
	if i.state == "requirement" then return RED .. L["You don't meet this item's requirements"] .. "|r" end
	if i.state == "typeoff" then return GREY .. L["Turned off under Weapons and armor"] .. "|r" end
	if i.state == "needs1h" then return GREY .. L["Off hand: you wear a two-handed weapon"] .. "|r" end
	if i.state == "weaponpref" then
		return GREY .. (i.weaponPref == "1h" and L["You chose only one-handed weapons for %s"] or L["You chose only two-handed weapons for %s"]):format(i.specName) .. "|r"
	end
end

-- Upgrade info for every spec you follow: list of { ctx, info } (specs where the item means nothing left out).
-- Remembered per link until the next evaluation (CU:Evaluate clears it: gear, level, spec or settings
-- changed), so bag badges and tooltips don't work the same item out again on every bag change.
-- The list is shared: callers only read it.
function CU:WatchedInfo(link)
	self.infoCache = self.infoCache or {}
	local cache = self.infoCache
	local cached = link and cache[link]
	if cached then return cached end
	local list = {}
	for _, ctx in ipairs(self:WatchedContexts()) do
		local info = self:UpgradeInfo(link, ctx)
		if info then list[#list + 1] = { ctx = ctx, info = info } end
	end
	-- only remember a verdict once the item's stats are loaded (else it would stay empty)
	if link and (#list > 0 or Engine.ItemStats(link) or not Scoring.EQUIP[select(4, Engine.GetItemInfoInstant(link)) or ""]) then
		cache[link] = list
	end
	return list
end

-- Adds the compact upgrade block to a tooltip:
--   notes (once each): Equipped / Not your armor type / ...
--   one line per spec with its percentage on the right ("R1 +5%  R2 +18%" for rings, T1/T2, MH/OH).
-- No stat lines: the game's own comparison tooltip already lists the stat changes.
-- infos: from CU:WatchedInfo (default: the window's spec, as in the window's own slot tooltips).
-- show: { notes = false } or { rows = false } leaves those lines out (the tooltip settings); nil = everything.
-- Returns whether a line was added.
function CU:AddUpgradeLines(tooltip, link, infos, show)
	infos = infos or { { info = self:UpgradeInfo(link) } }
	local withNotes, withRows = not (show and show.notes == false), not (show and show.rows == false)
	local notes, seen, rows = {}, {}, {}
	local canTick = false
	for _, e in ipairs(infos) do
		local i = e.info
		if i then
			local note = NoteText(i)
			if withNotes and note and not seen[note] then seen[note] = true; notes[#notes + 1] = note end
			if withNotes and i.canTick then canTick = true end
			if withRows and Compared(i) then rows[#rows + 1] = { i.specName, ValueText(i) } end
		end
	end
	-- under "You couldn't use ...": where you allow it yourself, once however many specs say it
	if canTick then notes[#notes + 1] = GREY .. L["To allow it anyway, tick its type under Weapons and armor"] .. "|r" end
	if #notes == 0 and #rows == 0 then return false end
	local proc = false
	for _, e in ipairs(infos) do if withRows and e.info and e.info.proc and Compared(e.info) then proc = true end end
	for _, n in ipairs(notes) do tooltip:AddLine(n, 1, 1, 1) end
	for _, r in ipairs(rows) do tooltip:AddDoubleLine(r[1], r[2], 1, 1, 1, 1, 1, 1) end
	if proc then tooltip:AddLine(GREY .. L["Includes the average of its proc or Use: effect"] .. "|r", 1, 1, 1) end
	return true
end

-- The "Cheap Upgrades" header takes the color of the biggest upgrade among the specs you follow
-- (green / lime / yellow, as the percentages below it), red when the item is worse for all of them,
-- and white when there is nothing to compare (only a price, or a note such as "Equipped").
function CU.HeaderText(infos)
	local bestPct, worse = nil, false
	local function consider(gain, old)
		if not gain then return end
		if gain <= 0 then worse = true; return end
		local pct = (not old or old <= 0) and math.huge or gain / old * 100
		if not bestPct or pct > bestPct then bestPct = pct end
	end
	for _, e in ipairs(infos or {}) do
		local i = e.info
		if i and Compared(i) then
			if i.perSlot then
				for _, p in ipairs(i.perSlot) do consider(p.gain, p.old) end
			else
				consider(i.gain, i.old)
			end
		end
	end
	local color = "|cffffffff"
	if bestPct then
		local _, r, g, b = Scoring.SizeLabel(1, bestPct, bestPct == math.huge and 0 or 1)
		color = Hex(r, g, b)
	elseif worse then
		color = RED
	end
	return color .. "Cheap Upgrades|r"
end

local function AddLines(tooltip, link)
	if not (CU.db and CU.db.tooltip and link) then return end
	if tooltip.cuLink == link then return end -- some tooltips refresh every frame
	tooltip.cuLink = link
	local stats = History:Stats(link)
	local infos = CU:WatchedInfo(link)
	-- the "CU Alts" tab is open: one more line for the alt chosen there, in their class color
	local view = CU.altMode and CU.view
	if view and view.ctx and view.who then
		local ai = CU:UpgradeInfo(link, view.ctx)
		if ai then
			ai.specName = CU.ClassColored(view.who.name or "?", view.who.class) .. " " .. GREY .. "(" .. (ai.specName or "?") .. ")|r"
			-- only the alt's line while you shop for them (UI check 2026-11-21: your own "Your class can't use this" stood
			-- right above the alt's +23% and read as theirs)
			infos = { { ctx = view.ctx, info = ai } }
		end
	end
	-- the parts you chose under Display (user, 2026-11-22): the price line, the upgrade size, the notes
	local db = CU.db
	local show = { rows = db.tooltipUpgrades ~= false, notes = db.tooltipNotes ~= false }
	if db.tooltipPrice == false then stats = nil end
	-- only a header with something under it: nothing to say for this item with these parts means no block at all
	local any = stats ~= nil
	if not any then
		for _, e in ipairs(infos) do
			local i = e.info
			if i and ((show.rows and Compared(i)) or (show.notes and (NoteText(i) or i.canTick))) then any = true; break end
		end
	end
	if not any then return end
	tooltip:AddLine(" ")
	-- the header's color is the upgrade size: without the sizes it stays white
	tooltip:AddLine(CU.HeaderText(show.rows and infos or {}))
	-- the lowest AH price on its own, clearly named line (an older price says how old it is)
	if stats then
		local age = History.Today() - (stats.day or 0) > 0 and History.DayText(stats.day)
		-- "Auction House" in the game's gold label color, the lowest price on the right
		tooltip:AddDoubleLine(L["Lowest AH price"], CU.Money(stats.current) .. (age and (" |cffb0b0b0(" .. age .. ")|r") or ""),
			1, 0.82, 0, 1, 1, 1)
	end
	if #infos > 0 then CU:AddUpgradeLines(tooltip, link, infos, show) end
	-- a blank line after our block too, so lines other addons add below (ItemID, ...) don't look like ours
	tooltip:AddLine(" ")
	-- Only old clients need Show() to resize. With TooltipDataProcessor (WoW Forever) the game shows and
	-- sizes the tooltip itself after every addon has added its lines; an extra Show() here re-runs every
	-- addon's OnShow hook mid-build (Questie resets its own tooltip state there).
	if tooltip.cuLegacyResize then tooltip:Show() end
end

local function OnItem(tooltip)
	if not tooltip.GetItem then return end
	if tooltip.IsForbidden and tooltip:IsForbidden() then return end
	local _, link = tooltip:GetItem()
	local t0 = CU.WorkStart()
	CU:SafeCall(AddLines, tooltip, link)
	CU.WorkDone("tooltip", t0)
end

local function ClearLink(tooltip) tooltip.cuLink = nil end

-- Modern clients: TooltipDataProcessor. Older: OnTooltipSetItem.
if TooltipDataProcessor and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip)
		if tooltip == GameTooltip or tooltip == ItemRefTooltip then OnItem(tooltip) end
	end)
else
	for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
		if tt and tt.HookScript then
			tt.cuLegacyResize = true
			tt:HookScript("OnTooltipSetItem", OnItem)
		end
	end
end
for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
	if tt and tt.HookScript then tt:HookScript("OnTooltipCleared", ClearLink) end
end
