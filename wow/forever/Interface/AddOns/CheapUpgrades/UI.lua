-- UI.lua: a compact character sheet. Every slot shows the best-value upgrade as icon, name and price;
-- the corner badge shows how big the upgrade is (+%, NEW = empty slot); the tooltip breaks it down per stat.
-- Clicking a slot lists its options on the right (the best one first) and searches for it in the auction house's
-- own Buy view. Shown as a "Cheap Upgrades" tab inside the auction house, or as a window (/cu).
local _, CU = ...
local L = CU.L

local Scoring = CU.Scoring
local GROUPS = Scoring.GROUPS

-- Same size as the auction house's content area, so one layout works in both places.
local W, H = 800, 540
local ICON = 36
local GRID_TOP = -96
local CELL_H = 46
local ALT_MAX = 40 -- options shown per slot (the list scrolls)
local ALT_H = 32   -- height of one option row

local GREY = "|cffb0b0b0"

local frame, statusText, budgetBox, silverBox, copperBox, richCheck, pickText, autoCheck, autoText, footerText, altTitle
local standText -- the grid header's "Biggest upgrade: ...  Best value: ..."
local cells, altCells, specButtons = {}, {}, {}
local altScroll, altChild -- the scrolling options list
local altNotice, clickHint -- what is missing for the alt (above the click hint)
local moneyInput -- Blizzard's gold / silver / copper input for the max price (nil: our own boxes)
local levelText, levelMinus, levelPlus -- "- Level: 24 (+2) +": gear for a coming level in this list (CU:SetLevelAhead)
local priceToggle, priceNote -- "Max price:" / "Above vendor:" (which limit the price field edits) and the note below it
local scanButton
local selectedGroup
local panels, currentTab = {}, "upgrades"
local host, ahHost, ahTabs, Mount -- where the panels are shown (see Mount below)

local function Money(c) return CU.Money(c) end

-- What the window shows: the character you play, or in the "CU Alts" tab the chosen alt (CU.view, see Core.lua).
local function V() return (CU.altMode and CU.view) or CU end
local specLabelRef
-- the text on a dropdown (Blizzard's) or on the fallback button
local function DDText(dd, t)
	dd.shownText = t
	if dd.SetupMenu then
		if dd.OverrideText then pcall(dd.OverrideText, dd, t) end
	else
		dd:SetText(t)
	end
end
local altCharDD, altSpecDD, altInfo -- the alts tab's character and spec choice (in place of the spec buttons)
local weightsLine -- "Weights: Pawn: Feral" under the spec buttons: which weights the list uses (CU:WeightsName)

-- Clicking an upgrade searches for it in the auction house's own Buy view - you buy it there
-- (WoW Forever doesn't let addons buy or sell). The name goes in quotes, the AH's exact-name search (tested in
-- game 2026-11-19): without them "Robe of X" also finds "Pattern: Robe of X", and a player bought the pattern.
-- The quotes are not an exact search on Forever (tested: "Fishing pole" also finds Strong Fishing Pole).
-- Cheap Upgrades never sets the auction house's display mode itself (player report 2026-12-03: "AddOn CheapUpgrades
-- attempted to call a forbidden function" on a right-click in the bags). Addon code that writes it (SetDisplayMode,
-- displayMode, SelectBrowseResult) taints it until /reload, and Blizzard's bag right-click reads it
-- (AuctionHouseFrame:IsListingAuctions), so using a potion or a hearthstone with the auction house open was blocked.
-- So: in the Buy view the search starts now; in another view (Sell, Auctions, an item's own listings) the name is put
-- in the search box and searched when you click Buy (the SetDisplayMode hook in CU:AttachAHButton). The item's row is
-- no longer opened for you: SelectBrowseResult sets the display mode too.
local pendingSearch -- the name to search for on your next click on Buy
local function InBuyView()
	local M = AuctionHouseFrameDisplayMode
	if not (M and AuctionHouseFrame.GetDisplayMode) then return true end
	return AuctionHouseFrame:GetDisplayMode() == M.Buy
end
local function StartSearch()
	pcall(function() AuctionHouseFrame.SearchBar:StartSearch() end)
end
CU.AHSearchPending = function() return pendingSearch end -- for tests

local function SearchAH(name, link)
	if not (name and AuctionHouseFrame and AuctionHouseFrame:IsShown()) then return end
	local id = CU.Scanner.KeyFromLink(link)
	-- opened from the CU Alts tab: a purchase of this item is for that alt (CU:NoteAltBuy)
	local who = CU.altMode and CU.view and CU.view.who
	CU.altBuy = (who and id) and { name = who.name, id = id, link = link, itemName = name, untilT = GetTime() + 600 } or nil
	-- Auctionator's tab row (LibAHTab) has already set the display mode itself, hiding Blizzard's views: only
	-- Blizzard's Buy view brings them back (that taint is LibAHTab's, as on Auctionator's own tabs)
	local lib = ahTabs and ahTabs.lib and ahHost and ahHost:IsShown()
	if ahHost and ahHost:IsShown() then CU:LeaveAHTabs() end -- with LibAHTab: back to Buy
	pcall(function() AuctionHouseFrame.SearchBar.SearchBox:SetText('"' .. name .. '"') end)
	pendingSearch = nil
	if lib or InBuyView() then return StartSearch() end
	pendingSearch = name
	CU:Print(L["Click Buy in the auction house to search for %s."]:format(name))
end

-- "+63%" (or "NEW" for an empty slot) in the corner of the icon, colored by how big it is.
local function BadgeText(r)
	local _, cr, cg, cb = Scoring.SizeLabel(r.gain, r.pct, r.old)
	local hex = ("|cff%02x%02x%02x"):format(cr * 255, cg * 255, cb * 255)
	if not r.old or r.old <= 0 then return hex .. L["NEW"] .. "|r" end
	if r.pct >= 999 then return hex .. ">999%|r" end
	return hex .. ("+%.0f%%"):format(r.pct) .. "|r"
end

local function CreateBadge(parent, anchor, font)
	local bg = parent:CreateTexture(nil, "OVERLAY")
	bg:SetColorTexture(0, 0, 0, 0.9)
	local fs = parent:CreateFontString(nil, "OVERLAY", font or "NumberFontNormalSmall")
	fs:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", -1, 2)
	bg:SetPoint("TOPLEFT", fs, "TOPLEFT", -2, 1)
	bg:SetPoint("BOTTOMRIGHT", fs, "BOTTOMRIGHT", 1, -1)
	local w = anchor.GetWidth and anchor:GetWidth()
	return { text = fs, bg = bg, maxW = (type(w) == "number" and w > 0) and (w - 2) or nil }
end

-- The badge stays inside its icon (UI check 2026-11-21: "+326%" ran past the small icons of the options list):
-- without the % sign, then smaller, when it is too wide.
local function FitBadge(badge)
	local fs, maxW = badge.text, badge.maxW
	if fs.SetTextScale then pcall(fs.SetTextScale, fs, 1) end
	local w = maxW and fs.GetStringWidth and fs:GetStringWidth()
	if not (type(w) == "number" and w > maxW) then return end
	local t = fs:GetText() or ""
	local short = t:gsub("%%|r$", "|r")
	if short ~= t then fs:SetText(short); w = fs:GetStringWidth() end
	if type(w) == "number" and w > maxW and fs.SetTextScale then pcall(fs.SetTextScale, fs, maxW / w) end
end

local function SetBadge(badge, r)
	if r then
		badge.text:SetText(BadgeText(r))
		FitBadge(badge)
		badge.text:Show(); badge.bg:Show()
	else
		badge.text:SetText("")
		badge.text:Hide(); badge.bg:Hide()
	end
end

-- an item above the level of the character the list is for (a coming level chosen with the Level button): "lvl 24"
local function PriceText(r)
	local ctx = V().ctx
	local real = ctx and ctx.level
	if r.reqLevel and real and r.reqLevel > real then
		return Money(r.price) .. " |cffff1010" .. L["lvl %d"]:format(r.reqLevel) .. "|r"
	end
	return Money(r.price)
end


local function QualityColor(q)
	if C_Item and C_Item.GetItemQualityColor then
		local ok, r, g, b = pcall(C_Item.GetItemQualityColor, q or 1)
		if ok and r then return r, g, b end
	end
	local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
	if c then return c.r, c.g, c.b end
	return 0.6, 0.6, 0.6
end
local function NameText(r)
	local qr, qg, qb = QualityColor(r.quality)
	return ("|cff%02x%02x%02x%s|r"):format(qr * 255, qg * 255, qb * 255, r.name or "")
end

local function GroupOf(key)
	for _, g in ipairs(GROUPS) do if g.key == key then return g end end
end

-- The item you wear in a group (for rings/trinkets: the one being replaced, otherwise the weakest).
local function CurrentFor(group, pick)
	local eq = V().equipped or {}
	if pick then return eq[pick.slot] end
	local best
	for _, s in ipairs(group.slots) do
		local e = eq[s]
		if not e then return nil end
		if not best or e.score < best.score then best = e end
	end
	return best
end

-- Short reason shown in a slot with no upgrade, colored: yellow = a higher max price finds one,
-- red = needs a higher level, grey = nothing to do.
local function ReasonShort(key)
	local d = V().diag and V().diag[key]
	if not d or #CU.candidates == 0 then return "" end
	if d.cheapest then return "|cffffd100" .. L["from %s"]:format(Money(d.cheapest)) .. "|r" end
	if d.overVendor then return "|cffffd100" .. L["vendor +%s"]:format(Money(d.overVendor)) .. "|r" end
	if d.nextLevel then return "|cffff1010" .. L["lvl %d"]:format(d.nextLevel) .. "|r" end
	if d.inBags then return GREY .. L["in bags"] .. "|r" end
	if d.twoHand then return GREY .. L["2H worn"] .. "|r" end
	if d.onAH == 0 and (d.untrained or d.typeoff or d.ability) then return GREY .. L["left out"] .. "|r" end
	if d.onAH == 0 then return GREY .. L["none on AH"] .. "|r" end
	return GREY .. L["no upgrade"] .. "|r"
end

local function ReasonLines(key)
	local d = V().diag and V().diag[key]
	local lines = {}
	if #CU.candidates == 0 then
		lines[1] = (CU.Engine.preparing and L["Loading saved scan..."]) or L["No scan yet. Open the auction house and press Scan AH."]
		return lines
	end
	if not d then return lines end
	lines[#lines + 1] = L["No upgrade within your max price (%s)."]:format(Money(CU:ListBudget()))
	if d.cheapest then lines[#lines + 1] = L["Cheapest upgrade on the AH: %s"]:format(Money(d.cheapest)) end
	if d.overVendor then
		lines[#lines + 1] = L["Cheapest upgrade under your max price costs %s more than a vendor pays (your limit: %s)."]:format(
			Money(d.overVendor), Money(CU.db.vendorMargin or 0))
	end
	if d.nextLevel then lines[#lines + 1] = L["Next upgrade needs level %d"]:format(d.nextLevel) end
	if d.inBags then lines[#lines + 1] = L["You have a better one in your bags: %s"]:format(d.inBags) end
	if d.twoHand then lines[#lines + 1] = L["You wear a two-handed weapon: off-hand items need a one-hander in the main hand."] end
	if not d.cheapest and not d.overVendor and not d.nextLevel and not d.inBags and not d.twoHand then
		lines[#lines + 1] = d.onAH == 0 and L["Nothing for this slot is on the AH that you can use."]
			or L["%d items for this slot on the AH, none better than yours."]:format(d.onAH)
	end
	if d.untrained then
		local who = CU.altMode and CU.view and CU.view.who
		lines[#lines + 1] = (who and who.trained == nil) and L["Log in on this character once to see weapons for them."]
			or L["Left out, not learned yet: %d"]:format(d.untrained)
	end
	if d.ability then lines[#lines + 1] = L["Left out, they would stop some of your abilities: %d"]:format(d.ability) end
	if d.typeoff then lines[#lines + 1] = L["Left out, turned off under Weapons and armor: %d"]:format(d.typeoff) end
	return lines
end

---------------------------------------------------------------------------
-- Weapons (Engine.BestPairs): the Main Hand slot shows the best two-hander and the Off Hand slot the best main
-- hand + off hand set, both against the weapons you have now, so the two ways are side by side; BEST marks the
-- better buy. A class that can't use two-handers (or no two-hander and no set) keeps one slot per hand.
---------------------------------------------------------------------------
local function ItemBits(e)
	if e.c then return e.c.name, e.c.icon, e.c.quality end
	local name, _, quality = CU.Engine.GetItemInfo(e.link)
	return name or "?", select(5, CU.Engine.GetItemInfoInstant(e.link)), quality
end

-- A pair as a row the slot cells and option rows can draw: the off hand's icon, both names.
local function PairRow(p)
	local mName, _, mQ = ItemBits(p.main)
	local oName, oIcon, oQ = ItemBits(p.off)
	local function tag(e, n)
		if e.worn then return n .. " " .. GREY .. L["(worn)"] .. "|r" end
		return e.owned and (n .. " " .. GREY .. L["(bags)"] .. "|r") or n
	end
	return { pairData = p, icon = oIcon, quality = math.max(mQ or 1, oQ or 1), price = p.price, gain = p.gain, pct = p.pct,
		old = p.old, name = oName, mainName = mName, offName = oName,
		label = tag(p.main, mName) .. " + " .. tag(p.off, oName) }
end

-- The two-hander options among the Main Hand results.
local function TwoHanders()
	local out = {}
	for _, r in ipairs((V().groups and V().groups[16]) or {}) do
		local def = Scoring.EQUIP[r.equipLoc]
		if def and def.kind == "2h" then out[#out + 1] = r end
	end
	return out
end

-- Weapon mode: there are sets, and a two-hander is in play (one on the AH or the one you wear).
local function PairsShown()
	if not (V().weaponPairs and #V().weaponPairs > 0) then return false end
	local owned = V().ctx and V().ctx.owned
	return (owned and owned[16] and owned[16].kind == "2h") or #TwoHanders() > 0
end

-- Pair or single (Main Hand, usually a better two-hander): which is the better buy, by the window's own rule
-- (most upgrade per gold; the biggest in Rich mode). Returns "pair", "single" or nil (only one of them exists).
local function BetterWeaponChoice()
	if not PairsShown() then return nil end
	local single = TwoHanders()[1]
	if not single then return "pair" end
	local p = V().weaponPairs[1]
	if CU.db.richMode then return p.gain > single.gain and "pair" or "single" end
	local base = Scoring.BaseCost(V().ctx and V().ctx.level or CU.PlayerLevel())
	return Scoring.Value(p.gain, p.price, base) > Scoring.Value(single.gain, single.price, base) and "pair" or "single"
end

-- One line for the other option, so each tooltip says which of the two is the better buy.
local function ChoiceLine(forPair)
	local which = BetterWeaponChoice()
	if not which then return nil end
	local single = TwoHanders()[1]
	if forPair then
		if not single then return nil end
		local other = ("%+.0f%%"):format(single.pct) .. " " .. L["for"] .. " " .. Money(single.price)
		return which == "pair" and L["Better buy than the best two-hander (%s)."]:format(other)
			or L["The best two-hander (Main Hand) is the better buy (%s)."]:format(other)
	end
	local p = V().weaponPairs[1]
	local other = ("%+.0f%%"):format(p.pct) .. " " .. L["for"] .. " " .. Money(p.price)
	return which == "single" and L["Better buy than the best main hand + off hand set (%s)."]:format(other)
		or L["The best main hand + off hand set (Off Hand) is the better buy (%s)."]:format(other)
end

-- Our own tooltips with prices in their text: wide enough that a line doesn't break inside a price. The game breaks a
-- line next to a coin icon (UI check 2026-11-21: "(1" / "50s)", a no-break space didn't help), so the lines with a
-- price get room instead; the width goes back to normal when the tooltip closes.
local TIP_MIN_W = 400
local function WideTooltip()
	if not GameTooltip.SetMinimumWidth then return end
	GameTooltip:SetMinimumWidth(TIP_MIN_W)
	if not GameTooltip.cuWideHooked and GameTooltip.HookScript then
		GameTooltip.cuWideHooked = true
		GameTooltip:HookScript("OnHide", function(t) if t.cuWide then t.cuWide = nil; t:SetMinimumWidth(0) end end)
	end
	GameTooltip.cuWide = true
end
CU.WideTooltip = WideTooltip -- for tests

---------------------------------------------------------------------------
-- The best balance among the picks the slots show (user 2026-11-27: one item that balances how big the upgrade is and
-- what it costs, "en balance mellem de to", on both the Upgrades and the Alts tab). Ranked by the upgrade divided by the
-- square root of the price plus the base cost BEST uses: the geometric mean of the upgrade (points) and the upgrade per
-- gold. The biggest upgrade alone (exponent 0) ignores the price; per gold alone (exponent 1, BEST in a slot) favours
-- small cheap upgrades; the square root sits between them. Gain is in the points every slot is scored in, so a big %
-- on a weak slot doesn't win by itself.
---------------------------------------------------------------------------
local BALANCE_COLOR = "|cff4fe05a"
local BALANCE_RGB = { 0.31, 0.88, 0.35 }
local standout = {}

function CU.Balance(gain, price, baseCost)
	return gain / math.sqrt(math.max((price + (baseCost or 0)) / 10000, 0.01))
end

-- picks: the slots' picks (rows with gain, price, cost); returns the one with the best balance (nil without any
-- upgrade). Ties: the cheaper one.
function CU.StandOut(picks, baseCost)
	local best, bestB
	for _, r in ipairs(picks) do
		if r and (r.gain or 0) > 0 then
			local price = r.cost or r.price or 0
			local b = CU.Balance(r.gain, price, baseCost)
			if not best or b > bestB or (b == bestB and price < (best.cost or best.price or 0)) then best, bestB = r, b end
		end
	end
	return best
end

CU.Standouts = function() return standout.best, standText and standText:GetText() end -- for tests

-- the line its tooltip gets (nil for any other row)
local function StandLine(r)
	if r and r == standout.best then return BALANCE_COLOR .. L["Top pick of all the gear shown: a big upgrade for a fair price."] .. "|r" end
	return nil
end

local function ShowPairTooltip(owner, r)
	local p = r.pairData
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	WideTooltip()
	GameTooltip:AddLine(L["Main hand + off hand"])
	GameTooltip:AddLine(L["Instead of your weapons now: %s for %s"]:format(("%+.0f%%"):format(p.pct), Money(p.price)), 1, 1, 1, true)
	GameTooltip:AddLine(" ")
	for _, e in ipairs({ p.main, p.off }) do
		local name = ItemBits(e)
		GameTooltip:AddDoubleLine((e == p.main and L["Main Hand"] or L["Off Hand"]) .. ": " .. name,
			e.worn and L["worn, kept"] or (e.owned and L["in your bags"]) or Money(e.price), 1, 0.82, 0, 1, 1, 1)
	end
	if p == V().weaponPairs[1] then
		local line = ChoiceLine(true)
		if line then GameTooltip:AddLine(" "); GameTooltip:AddLine(line, 1, 0.82, 0, true) end
	end
	local stand = StandLine(r)
	if stand then GameTooltip:AddLine(" "); GameTooltip:AddLine(stand, 1, 1, 1, true) end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(L["Right-click: open the main hand in Buy.  Ctrl+right-click: the off hand."], 0.7, 0.7, 0.7, true)
	GameTooltip:Show()
end

-- Right-click on a pair: the main hand in Buy (or the off hand with Ctrl, or when you own the main hand)
local function SearchPair(r)
	local p = r.pairData
	local off = (IsControlKeyDown and IsControlKeyDown()) or p.main.owned
	if off and not p.off.owned then SearchAH(r.offName, p.off.link) elseif not p.main.owned then SearchAH(r.mainName, p.main.link) end
end

---------------------------------------------------------------------------
-- Building blocks that match the auction house window: framed insets with the AH's own
-- background, Blizzard's column headers, and list rows with the AH's highlight.
---------------------------------------------------------------------------

local function Atlas(tex, atlas, r, g, b, a)
	local ok, res = pcall(tex.SetAtlas, tex, atlas)
	if not ok or res == false then tex:SetColorTexture(r, g, b, a) end
end

local function Inset(parent, dark)
	local ok, f = pcall(CreateFrame, "Frame", nil, parent, "InsetFrameTemplate")
	if not ok or not f then f = CreateFrame("Frame", nil, parent) end
	local bg = type(f.Bg) == "table" and f.Bg or nil
	if not bg then
		bg = f:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		f.Bg = bg
	end
	Atlas(bg, dark and "auctionhouse-background-sell-right" or "auctionhouse-background-index", 0, 0, 0, 0.45)
	return f
end

local function Header(parent, text)
	local ok, b = pcall(CreateFrame, "Button", nil, parent, "ColumnDisplayButtonShortTemplate")
	if not ok or not b then
		b = CreateFrame("Button", nil, parent)
		local bg = b:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(0.12, 0.12, 0.12, 0.95)
		local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		fs:SetPoint("LEFT", 8, 0)
		b:SetFontString(fs)
	end
	b:SetHeight(19)
	b:SetText(text)
	return b
end

---------------------------------------------------------------------------
-- Tooltips
---------------------------------------------------------------------------
local function ShowItemTooltip(owner, r, extra)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetHyperlink(r.link) -- the CU tooltip lines add price history + upgrade size
	GameTooltip:AddLine(" ")
	-- the price of the auction this list suggests (the tooltip's "Lowest AH price" is the item's lowest seen today)
	GameTooltip:AddDoubleLine(L["Price in this list"], Money(r.price), 1, 0.82, 0, 1, 1, 1)
	-- what it costs after selling it to a vendor later: with the vendor setting on, or "always show" on
	local net = r.sell and r.sell > 0 and r.price and math.max(0, r.price - r.sell)
	if CU.db and (CU.db.vendorBack or CU.db.showVendorNet) and net and net < r.price then
		GameTooltip:AddDoubleLine(L["After selling it to a vendor"], Money(net), 1, 0.82, 0, 1, 1, 1)
	end
	local stand = StandLine(r)
	if stand then GameTooltip:AddLine(stand, 1, 1, 1, true) end
	if extra then GameTooltip:AddLine(extra, 0.7, 0.7, 0.7, true) end
	GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Slot cells
---------------------------------------------------------------------------
local function UpdateCell(cell)
	local group = cell.group
	local list = V().groups and V().groups[group.key]
	local r = list and list[1]
	if PairsShown() then
		if group.key == 16 then r = TwoHanders()[1] end -- Main Hand: the best two-hander
		if group.key == 17 then r = PairRow(V().weaponPairs[1]) end -- Off Hand: the best main hand + off hand set
	end
	cell.pick = r
	cell.sel:SetShown(selectedGroup == group.key)
	if r then
		cell.icon:SetTexture(r.icon)
		cell.icon:SetDesaturated(false)
		cell.icon:SetAlpha(1)
		cell.border:SetColorTexture(QualityColor(r.quality))
		-- the better of the best two-hander (Main Hand) and the best pair (Off Hand) is marked BEST
		local which = (group.key == 16 or group.key == 17) and BetterWeaponChoice()
		local best = (which == "pair" and r.pairData) or (which == "single" and group.key == 16)
		local tag = best and ("|cffffd100" .. L["BEST"] .. "|r " .. GREY .. "· |r") or ""
		if r.pairData then
			cell.label:SetText(r.label)
			cell.price:SetText(tag .. GREY .. L["Main + Off Hand"] .. " · |r" .. PriceText(r))
		else
			cell.label:SetText(NameText(r))
			local where = (group.key == 16 and PairsShown()) and L["Two-hander"] or group.name
			cell.price:SetText(tag .. GREY .. where .. " · |r" .. PriceText(r))
		end
		-- the other of the two is an alternative: left out of the total below
		cell.notInTotal = (which == "pair" and group.key == 16) or (which == "single" and r.pairData) or nil
		SetBadge(cell.badge, r)
	else
		cell.notInTotal = nil
		cell.label:SetText(GREY .. group.name .. "|r")
		SetBadge(cell.badge, nil)
		local cur = CurrentFor(group, nil)
		local tex = cur and select(5, CU.Engine.GetItemInfoInstant(cur.link))
		cell.icon:SetTexture(tex or "Interface\\PaperDoll\\UI-Backpack-EmptySlot")
		cell.icon:SetDesaturated(true)
		cell.icon:SetAlpha(0.55)
		cell.border:SetColorTexture(0.3, 0.3, 0.3)
		cell.price:SetText(ReasonShort(group.key))
	end
end

local function CreateCell(parent, group, x, y, width)
	local cell = CreateFrame("Button", nil, parent)
	cell.group = group
	cell:SetSize(width, CELL_H - 4)
	cell:SetPoint("TOPLEFT", x, y)
	cell:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")

	cell.sel = cell:CreateTexture(nil, "BACKGROUND")
	cell.sel:SetAllPoints()
	cell.sel:SetColorTexture(1, 0.82, 0, 0.3)
	-- the best balance (UpdateStandouts): a faint tint and a stripe on the left in its color
	cell.standTint = cell:CreateTexture(nil, "BACKGROUND", nil, -1)
	cell.standTint:SetAllPoints()
	cell.standTint:Hide()
	cell.standBar = cell:CreateTexture(nil, "BORDER")
	cell.standBar:SetPoint("TOPLEFT")
	cell.standBar:SetPoint("BOTTOMLEFT")
	cell.standBar:SetWidth(3)
	cell.standBar:Hide()

	cell.border = cell:CreateTexture(nil, "BORDER")
	cell.border:SetSize(ICON + 2, ICON + 2)
	cell.border:SetPoint("LEFT", 2, 0)
	cell.icon = cell:CreateTexture(nil, "ARTWORK")
	cell.icon:SetSize(ICON, ICON)
	cell.icon:SetPoint("CENTER", cell.border, "CENTER")
	cell.badge = CreateBadge(cell, cell.icon)

	-- top: the item's name in its quality color (or the slot name when empty); bottom: "Chest · 4g 25s"
	cell.label = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	cell.label:SetPoint("TOPLEFT", cell.border, "TOPRIGHT", 8, -2)
	cell.label:SetPoint("RIGHT", cell, "RIGHT", -2, 0)
	cell.label:SetJustifyH("LEFT")
	cell.label:SetWordWrap(false)
	cell.label:SetText(GREY .. group.name .. "|r")
	cell.price = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	cell.price:SetPoint("BOTTOMLEFT", cell.border, "BOTTOMRIGHT", 8, 2)
	cell.price:SetPoint("RIGHT", cell, "RIGHT", -2, 0)
	cell.price:SetJustifyH("LEFT")
	cell.price:SetWordWrap(false)

	cell:SetScript("OnEnter", function(self)
		local list = V().groups and V().groups[group.key]
		if self.pick and self.pick.pairData then
			ShowPairTooltip(self, self.pick)
		elseif self.pick then
			local more = list and #list > 1 and (L["%d more option(s)."]:format(#list - 1) .. " ") or ""
			local choice = group.key == 16 and ChoiceLine(false)
			ShowItemTooltip(self, self.pick, (choice and (choice .. "\n") or "") .. more .. L["Left-click: see the options.  Right-click: open it in Buy to buy it.  Shift-click: link in chat."])
		else
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			WideTooltip()
			GameTooltip:AddLine(group.name)
			for _, l in ipairs(ReasonLines(group.key)) do GameTooltip:AddLine(l, 0.8, 0.8, 0.8, true) end
			local cur = CurrentFor(group, nil)
			if cur then GameTooltip:AddLine(L["Equipped: %s"]:format(cur.link), 0.8, 0.8, 0.8) end
			GameTooltip:Show()
		end
	end)
	cell:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- left-click: show the slot's options; right-click: find the best pick in the auction house's Buy view
	cell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	cell:SetScript("OnClick", function(self, button)
		if self.pick and self.pick.link and IsModifiedClick("CHATLINK") then return ChatEdit_InsertLink(self.pick.link) end
		selectedGroup = group.key
		CU:RefreshUI()
		if button == "RightButton" and self.pick then
			if self.pick.pairData then SearchPair(self.pick) else SearchAH(self.pick.name, self.pick.link) end
		end
	end)
	return cell
end

---------------------------------------------------------------------------
-- Other options strip
---------------------------------------------------------------------------
local function UpdateAlternatives()
	local group = selectedGroup and GroupOf(selectedGroup)
	local list = (group and V().groups and V().groups[group.key]) or {}
	local weaponMode = group and (group.key == 16 or group.key == 17) and PairsShown()
	if weaponMode and group.key == 17 then
		list = {}
		for i, p in ipairs(V().weaponPairs) do list[i] = PairRow(p) end
	elseif weaponMode then
		list = TwoHanders()
	end
	-- the best pick first (marked BEST), then the other options, so you can compare price and size
	if weaponMode and group.key == 17 then
		altTitle:SetText(L["Main hand + off hand sets"] .. " " .. GREY .. "(" .. #list .. ")|r")
	elseif weaponMode then
		altTitle:SetText(L["Two-handers"] .. " " .. GREY .. "(" .. #list .. ")|r")
	elseif group and #list > ALT_MAX then
		altTitle:SetText(L["%s options"]:format(group.name) .. " " .. GREY .. L["(%d, best %d shown)"]:format(#list, ALT_MAX) .. "|r")
	elseif group and #list > 0 then
		altTitle:SetText(L["%s options"]:format(group.name) .. " " .. GREY .. "(" .. #list .. ")|r")
	elseif group then
		altTitle:SetText(group.name .. GREY .. ": " .. L["no upgrades"] .. "|r")
	else
		altTitle:SetText(GREY .. L["Click a slot to see its options"] .. "|r")
	end
	-- a new slot starts at the top of its list
	if altScroll and altScroll.shownGroup ~= selectedGroup then
		altScroll.shownGroup = selectedGroup
		altScroll:SetVerticalScroll(0)
	end
	if altChild then altChild:SetHeight(math.max(1, math.min(#list, ALT_MAX) * ALT_H)) end
	-- the scroll bar only when the list is longer than the space (UI check 2026-11-21: it showed on an empty list)
	local bar = altScroll and altScroll.ScrollBar
	if type(bar) == "table" and bar.SetShown and altScroll.GetHeight then
		local h = altScroll:GetHeight()
		bar:SetShown(not (type(h) == "number" and h > 0) or math.min(#list, ALT_MAX) * ALT_H > h)
	end
	for i = 1, ALT_MAX do
		local cell, r = altCells[i], list[i]
		cell.data = r
		if r then
			cell.icon:SetTexture(r.icon)
			cell.border:SetColorTexture(QualityColor(r.quality))
			-- BEST: the first of this slot's options
			cell.price:SetText((i == 1 and "|cffffd100" .. L["BEST"] .. "|r " .. GREY .. "·|r " or "") .. PriceText(r))
			cell.sel:SetShown(i == 1)
			cell.name:SetText(r.pairData and r.label or NameText(r))
			SetBadge(cell.badge, r)
			cell:Show()
		else
			cell:Hide()
		end
	end
end

local function CreateAltCell(parent, i)
	local cell = CreateFrame("Button", nil, parent)
	cell.isAlt = true
	cell:SetHeight(ALT_H - 2)
	cell:SetPoint("TOPLEFT", 4, -(i - 1) * ALT_H)
	cell:SetPoint("RIGHT", parent, "RIGHT", -2, 0)
	local hl = cell:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.14)
	cell.sel = cell:CreateTexture(nil, "BACKGROUND")
	cell.sel:SetAllPoints()
	cell.sel:SetColorTexture(1, 0.82, 0, 0.3)
	cell.sel:Hide()
	cell.border = cell:CreateTexture(nil, "BORDER")
	cell.border:SetSize(28, 28)
	cell.border:SetPoint("LEFT", 2, 0)
	cell.icon = cell:CreateTexture(nil, "ARTWORK")
	cell.icon:SetSize(26, 26)
	cell.icon:SetPoint("CENTER", cell.border, "CENTER")
	cell.badge = CreateBadge(cell, cell.icon)
	cell.name = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	cell.name:SetPoint("TOPLEFT", cell.border, "TOPRIGHT", 8, -2)
	cell.name:SetPoint("RIGHT", cell, "RIGHT", -4, 0)
	cell.name:SetJustifyH("LEFT")
	cell.name:SetWordWrap(false)
	cell.price = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	cell.price:SetPoint("BOTTOMLEFT", cell.border, "BOTTOMRIGHT", 8, 2)
	cell.price:SetJustifyH("LEFT")
	cell.price:SetWordWrap(false)
	cell:SetScript("OnEnter", function(self)
		if self.data and self.data.pairData then ShowPairTooltip(self, self.data)
		elseif self.data then ShowItemTooltip(self, self.data, L["Right-click: open it in Buy to buy it.  Shift-click: link in chat."]) end
	end)
	cell:SetScript("OnLeave", function() GameTooltip:Hide() end)
	cell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	cell:SetScript("OnClick", function(self, button)
		if not self.data then return end
		if self.data.pairData then
			if button == "RightButton" then SearchPair(self.data) end
		elseif IsModifiedClick("CHATLINK") then ChatEdit_InsertLink(self.data.link)
		elseif button == "RightButton" then SearchAH(self.data.name, self.data.link) end
	end)
	return cell
end

---------------------------------------------------------------------------
-- Header / footer
---------------------------------------------------------------------------
local function UpdateHeader()
	local lvl = CU.PlayerLevel()
	local b = CU:PriceFieldAmount()
	if priceToggle then
		priceToggle:SetText(CU.db.vendorBack and L["Above vendor:"] or L["Max price:"])
		priceNote:SetText(CU.db.vendorBack and (GREY .. L["max price %s still applies"]:format(Money(CU:ListBudget())) .. "|r") or "")
	end
	if moneyInput then
		local m = moneyInput
		if not (m.GoldBox:HasFocus() or m.SilverBox:HasFocus() or m.CopperBox:HasFocus()) and m:GetAmount() ~= b then
			m.settingAmount = true
			m:SetAmount(b)
			m.settingAmount = false
		end
	else
		if not budgetBox:HasFocus() then budgetBox:SetText(tostring(math.floor(b / 10000))) end
		if not silverBox:HasFocus() then silverBox:SetText(tostring(math.floor(b % 10000 / 100))) end
		if not copperBox:HasFocus() then copperBox:SetText(tostring(b % 100)) end
	end
	richCheck:SetChecked(CU.db.richMode and true or false)
	pickText:SetText(GREY .. (CU.db.richMode and L["BEST = biggest upgrade (Rich mode)"] or L["BEST = most upgrade per gold"]) .. "|r")
	local spec = CU:GetSpec()
	local alt = CU.altMode
	for _, b in ipairs(specButtons) do
		b:SetShown(not alt)
		if spec and b.specKey == spec.key then b:LockHighlight() else b:UnlockHighlight() end
	end
	if altCharDD then
		specLabelRef:SetText(alt and L["Character:"] or L["Spec:"])
		altCharDD:SetShown(alt)
		altSpecDD:SetShown(alt and CU.view and CU.view.who ~= nil)
		altInfo:SetShown(alt)
		if alt then
			local who = CU.view and CU.view.who
			if who then
				local s2 = CU:AltSpec(who)
				DDText(altCharDD, CU.ClassColored(who.name or "?", who.class))
				DDText(altSpecDD, s2 and s2.name or "?")
				altInfo:SetText(GREY .. L["%s %d, gear saved %s"]:format(CU.ClassColored(LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[who.class] or who.class, who.class) .. GREY,
					who.level or 0, CU.AgeText(time() - (who.time or time()))) .. "|r")
			else
				DDText(altCharDD, L["No other characters yet"])
				altInfo:SetText(GREY .. L["Log in once on your other characters (on this realm) to see them here."] .. "|r")
			end
			if altCharDD.GenerateMenu then pcall(altCharDD.GenerateMenu, altCharDD) end
			if altSpecDD.GenerateMenu then pcall(altSpecDD.GenerateMenu, altSpecDD) end
		end
	end
	if weightsLine then
		local who = alt and CU.view and CU.view.who
		local wspec = (who and CU:AltSpec(who)) or (not alt and spec) or nil
		local name = wspec and CU:WeightsName(wspec, who or nil)
		weightsLine:ClearAllPoints()
		if alt then
			weightsLine:SetPoint("LEFT", altInfo, "RIGHT", 14, 0)
		else
			weightsLine:SetPoint("TOPLEFT", 14, -82)
		end
		weightsLine.text:SetText(name and (GREY .. L["Weights:"] .. "|r " .. name) or "")
		local tw = weightsLine.text.GetStringWidth and weightsLine.text:GetStringWidth()
		local maxW = weightsLine.maxWidth or 360
		if alt then -- after the alt's info on the same line
			local aw = altInfo.GetStringWidth and altInfo:GetStringWidth()
			maxW = math.max(60, maxW - 14 - (type(aw) == "number" and aw or 0))
		end
		tw = math.min(type(tw) == "number" and tw > 0 and tw or 120, maxW)
		weightsLine.text:SetWidth(tw)
		weightsLine:SetWidth(tw)
		weightsLine:SetShown(name ~= nil)
	end
	if levelText then
		local ahead = CU.levelAhead or 0
		local who = alt and CU.view and CU.view.who
		local real = (who and who.level) or CU.PlayerLevel() or 1
		-- "Level: 22": the level the list is for; yellow when it is above the character's own level
		local shown = math.min(60, real + ahead)
		levelText:SetText(ahead > 0 and ("|cffffd100" .. L["Level: %d"]:format(shown) .. "|r") or L["Level: %d"]:format(shown))
		if levelMinus.SetEnabled then levelMinus:SetEnabled(ahead > 0) end
		if levelPlus.SetEnabled then levelPlus:SetEnabled(ahead < CU:MaxLevelAhead()) end
	end
	CU:UpdateScanButton()
end

-- "Scan AH (4:12)" in grey while Blizzard's 15 minute limit runs (a click then reads the last scan).
function CU:UpdateScanButton()
	if not scanButton then return end
	local left = CU.Scanner:CooldownLeft()
	if left > 0 then
		scanButton:SetText("|cff9d9d9d" .. L["Scan AH"] .. (" (%d:%02d)|r"):format(math.floor(left / 60), left % 60))
	else
		scanButton:SetText(L["Scan AH"])
	end
end

-- marks the best balance among the slots' picks (the Alts tab: the alt's picks, at the alt's level), and names it in
-- the grid's header
local function UpdateStandouts()
	local picks = {}
	for _, cell in ipairs(cells) do if cell.pick then picks[#picks + 1] = cell.pick end end
	local base = Scoring.BaseCost(V().ctx and V().ctx.level or CU.PlayerLevel())
	standout.best = nil
	-- turned off under Settings > Display: no color, no name, no tooltip line
	if not (CU.db and CU.db.standouts == false) then standout.best = CU.StandOut(picks, base) end
	for _, cell in ipairs(cells) do
		local r = cell.pick
		local rgb = r and r == standout.best and BALANCE_RGB
		if cell.standTint then
			if rgb then
				cell.standTint:SetColorTexture(rgb[1], rgb[2], rgb[3], 0.14)
				cell.standBar:SetColorTexture(rgb[1], rgb[2], rgb[3], 0.9)
			end
			cell.standTint:SetShown(rgb and true or false)
			cell.standBar:SetShown(rgb and true or false)
		end
		cell.standout = rgb and true or nil
	end
	if not standText then return end
	local best = standout.best
	if not best then
		standText:SetText("")
	else
		standText:SetText(GREY .. L["Top pick:"] .. "|r " .. BALANCE_COLOR .. (best.pairData and L["Main + Off Hand"] or best.name or "?") .. "|r")
	end
end

local function UpdateFooter()
	local total, n = 0, 0
	for _, cell in ipairs(cells) do
		if cell.pick and not cell.notInTotal then total = total + cell.pick.price; n = n + (cell.pick.pairData and 2 or 1) end
	end
	footerText:SetText(n > 0 and L["Best upgrade in every slot: %d items for %s"]:format(n, Money(total)) or "")
end

-- The Alts tab: what is missing for this alt and how to fix it, in the options panel right above the click hint.
-- The options list ends above it.
local function UpdateNotice()
	if not altNotice then return end
	local view = CU.altMode and CU.view
	local m = view and view.who and view.missing
	if m then
		local lines = { "|cffff8040" .. L["Incomplete info for %s"]:format(view.who.name or "?") .. "|r" }
		for _, text in ipairs(m.reasons) do lines[#lines + 1] = "- " .. text end
		for _, text in ipairs(m.fixes) do lines[#lines + 1] = "|cffffd100" .. text .. "|r" end
		altNotice:SetText(table.concat(lines, "\n"))
	else
		altNotice:SetText("")
	end
	altNotice:SetShown(m and true or false)
	altScroll:SetPoint("BOTTOM", m and altNotice or clickHint, "TOP", 0, 6)
end

local function UpdateAll()
	if not frame then return end
	UpdateHeader()
	UpdateNotice()
	for _, cell in ipairs(cells) do UpdateCell(cell) end
	UpdateStandouts()
	UpdateAlternatives()
	UpdateFooter()
end

local function MakeButton(parent, text, width, onClick, small, maxWidth)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width, 22)
	-- the template sets its own font on every state change; set the small font through the button's state fonts
	-- (a font set on the font string alone was replaced, so long names ran past the button's edges)
	if small then
		if b.SetNormalFontObject then b:SetNormalFontObject("GameFontNormalSmall") end
		if b.SetHighlightFontObject then b:SetHighlightFontObject("GameFontHighlightSmall") end
		if b.SetDisabledFontObject then b:SetDisabledFontObject("GameFontDisableSmall") end
	end
	b:SetText(text)
	local fs = b.GetFontString and b:GetFontString()
	-- longer texts in other languages: widen the button a little (up to maxWidth) rather than cut the text
	local w = fs and fs.GetStringWidth and fs:GetStringWidth()
	if type(w) == "number" and w + 20 > width then b:SetWidth(math.min(w + 20, maxWidth or width + 24)) end
	b:SetScript("OnClick", onClick)
	return b
end

-- A spec button: the full name if it fits (up to maxWidth), else the game's own short name for it where the game has one
-- (Locales.lua CU.SPEC_ABBR; user 2026-11-21: "full words if there is room, else the abbreviations"). Hover shows the full name.
function CU.FitSpecButton(b, full, width, maxWidth)
	local short = CU.SPEC_ABBR and CU.SPEC_ABBR[full]
	local fs = b.GetFontString and b:GetFontString()
	local w = fs and fs.GetStringWidth and fs:GetStringWidth()
	if not (short and type(w) == "number" and w + 20 > maxWidth) then return false end
	b:SetText(short)
	local w2 = fs:GetStringWidth()
	b:SetWidth(math.min(math.max(width, (type(w2) == "number" and w2 or 0) + 20), maxWidth))
	return true
end

local function BudgetStep(copper)
	if copper < 1000 then return 100           -- under 10s: 1s steps
	elseif copper < 10000 then return 1000     -- under 1g: 10s
	elseif copper < 100000 then return 10000   -- under 10g: 1g
	elseif copper < 1000000 then return 50000  -- under 100g: 5g
	else return 250000 end
end

function CU:CreateUI()
	if frame then return frame end
	frame = CreateFrame("Frame", "CheapUpgradesFrame", UIParent, "BasicFrameTemplateWithInset")
	frame:SetSize(W, H)
	frame:SetPoint("CENTER")
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
	frame:SetFrameStrata("HIGH")
	frame:Hide()
	tinsert(UISpecialFrames, "CheapUpgradesFrame")

	local title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	title:SetPoint("TOP", 0, -5)
	title:SetText("Cheap Upgrades")
	local logo = frame:CreateTexture(nil, "OVERLAY")
	logo:SetSize(18, 18)
	logo:SetPoint("RIGHT", title, "LEFT", -5, 0)
	logo:SetTexture("Interface\\AddOns\\CheapUpgrades\\Media\\logo")

	-- the Upgrades tab: everything below lives on its own panel
	local up = CreateFrame("Frame", nil, frame)
	up:SetAllPoints()
	panels.upgrades = up

	-- scan + status
	local scan = MakeButton(up, L["Scan AH"], 112, function() CU.Scanner:Start(IsShiftKeyDown()) end, false, 150)
	scan:SetPoint("TOPLEFT", 72, -32) -- right of the auction house's NPC portrait in the top-left corner
	scanButton = scan
	local tick = 0
	up:SetScript("OnUpdate", function(_, elapsed)
		tick = tick + elapsed
		if tick >= 1 then tick = 0; CU:UpdateScanButton() end
	end)
	statusText = up:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	-- gear for a coming level (user 2026-11-30): + = one level more (up to +10), - = one less (user: "et plus og minus");
	-- the Upgrades and the Alts list alike. Only the list: tooltips, bags and chat alerts stay at the real level.
	-- "Level: 22 [-] [+]" (user 2026-11-30, screenshot: the text first, then - and +)
	levelPlus = MakeButton(up, "+", 22, function() CU:SetLevelAhead((CU.levelAhead or 0) + 1) UpdateHeader() end)
	levelPlus.isLevelPlus = true
	levelPlus:SetPoint("TOPRIGHT", -12, -32)
	levelMinus = MakeButton(up, "-", 22, function() CU:SetLevelAhead((CU.levelAhead or 0) - 1) UpdateHeader() end)
	levelMinus.isLevelMinus = true
	levelMinus:SetPoint("RIGHT", levelPlus, "LEFT", -3, 0)
	-- a fixed width, right-aligned against the buttons, so nothing moves when the number changes
	levelText = up:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	levelText:SetWidth(80)
	levelText:SetJustifyH("RIGHT")
	levelText:SetPoint("RIGHT", levelMinus, "LEFT", -6, 0)
	levelText:SetText(L["Level: %d"]:format(CU.PlayerLevel() or 1))
	local function LevelTip(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine(L["Gear for a coming level"])
		GameTooltip:AddLine(L["+: show gear up to one level higher, to buy ahead (at most 10 levels). -: one level back."], 1, 1, 1, true)
		GameTooltip:AddLine(L["Items you can't wear yet show the level they need in red. Only this list changes: tooltips, bags and chat alerts stay at your level. Armor and weapons you learn later are not suggested before you can use them."], 1, 1, 1, true)
		GameTooltip:AddLine(L["Gear above your max price shows the price it starts at."], 1, 1, 1, true)
		GameTooltip:AddLine(L["Back to your level when the auction house closes or you level up."], 1, 1, 1, true)
		GameTooltip:Show()
	end
	for _, b in ipairs({ levelMinus, levelPlus }) do
		b:SetScript("OnEnter", LevelTip)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	end
	statusText:SetPoint("LEFT", scan, "RIGHT", 8, 0)
	statusText:SetPoint("RIGHT", levelText, "LEFT", -8, 0)
	statusText:SetJustifyH("LEFT")
	statusText:SetText(CU.status or L["Open the auction house and press Scan AH."])

	-- spec
	local specLabel = up:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	specLabel:SetPoint("TOPLEFT", 12, -66)
	specLabel:SetText(L["Spec:"])
	specLabelRef = specLabel
	local prev = specLabel
	-- the alts tab: a character and a spec dropdown in place of the spec buttons (Blizzard's menu; buttons that
	-- go to the next one if the client has none)
	local function Dropdown(width, setup, cycle)
		local dd = CU.NewDropdown(up) -- nil with a controller (Blizzard's menu breaks the Gamepad UI from addon code)
		if dd then
			dd:SetWidth(width)
			dd:SetupMenu(setup)
			return dd
		end
		local b = MakeButton(up, "?", width, cycle, true, width + 40)
		return b
	end
	altCharDD = Dropdown(150, function(_, root)
		for _, name in ipairs(CU:AltList()) do
			local snap = CU:AltSnapshot(name)
			root:CreateRadio(CU.ClassColored(("%s (%d)"):format(name, snap and snap.level or 0), snap and snap.class),
				function() local w = CU.view and CU.view.who; return w ~= nil and w.name == name end,
				function() CU:SetAlt(name) end)
		end
		-- a character you deleted, renamed or moved: take them off the list (they come back when you log in on them)
		local who = CU.view and CU.view.who
		if who and root.CreateButton then
			if root.CreateDivider then root:CreateDivider() end
			root:CreateButton(L["Remove %s from this list"]:format(who.name), function() CU:ForgetAlt(who.name) end)
		end
	end, function()
		local list, cur = CU:AltList(), CU.view and CU.view.who and CU.view.who.name
		if #list == 0 then return end
		local nexti = 1
		for i, n in ipairs(list) do if n == cur then nexti = i % #list + 1 end end
		CU:SetAlt(list[nexti])
	end)
	altCharDD.isAltChar = true
	altCharDD:SetPoint("LEFT", specLabel, "RIGHT", 8, 0)
	altSpecDD = Dropdown(130, function(_, root)
		local who = CU.view and CU.view.who
		for _, sp in ipairs(who and Scoring.SPECS[who.class] or {}) do
			local key = sp.key
			root:CreateRadio(sp.name, function() local w = CU.view and CU.view.who; local c = w and CU:AltSpec(w); return c ~= nil and c.key == key end,
				function() CU:SetAltSpec(key) end)
		end
	end, function()
		local who = CU.view and CU.view.who
		local list = who and Scoring.SPECS[who.class] or {}
		if #list == 0 then return end
		local cur, nexti = CU:AltSpec(who), 1
		for i, sp in ipairs(list) do if cur and sp.key == cur.key then nexti = i % #list + 1 end end
		CU:SetAltSpec(list[nexti].key)
	end)
	altSpecDD.isAltSpec = true
	altSpecDD:SetPoint("LEFT", altCharDD, "RIGHT", 6, 0)
	altInfo = up:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	altInfo:SetPoint("TOPLEFT", 14, -82)
	altCharDD:Hide(); altSpecDD:Hide(); altInfo:Hide()
	-- which weights the list uses (player report 2026-12-02: with Pawn or a profile chosen it looked like the scan
	-- ignored them). A button so it has a tooltip; it opens no menu.
	weightsLine = CreateFrame("Button", nil, up)
	weightsLine.isWeightsLine = true
	weightsLine:SetHeight(14)
	weightsLine.text = weightsLine:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	weightsLine.text:SetPoint("LEFT", 0, 0)
	weightsLine.text:SetJustifyH("LEFT")
	if weightsLine.text.SetWordWrap then weightsLine.text:SetWordWrap(false) end
	weightsLine:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:AddLine(L["Stat weights"])
		GameTooltip:AddLine(L["The list is picked with these weights. The scan always reads the whole auction house; the weights decide what is shown. Choose your own profile or Pawn's under Settings > Stat weights."], 1, 1, 1, true)
		GameTooltip:Show()
	end)
	weightsLine:SetScript("OnLeave", function() GameTooltip:Hide() end)
	local specs = Scoring.SPECS[CU:GetClass()] or {}
	-- four specs (hunters: Survival and Survival (Melee)) get narrower buttons and short names, so the row
	-- still leaves room for the max price and Rich mode in the 800 px window
	-- each button as wide as its name (small font) with a little padding: "Beast Mastery" and "Marksmanship" need it
	local bw, bmax = (#specs >= 4) and 64 or 96, 120
	local rowEnd = 12 + ((specLabel.GetStringWidth and specLabel:GetStringWidth()) or 30) + 8
	for i, spec in ipairs(specs) do
		local text = (#specs >= 4 and Scoring.SPEC_SHORT[CU:GetClass() .. "." .. spec.key]) or spec.name
		local b = MakeButton(up, text, bw, function() CU:SetSpec(spec.key) end, true, bmax)
		CU.FitSpecButton(b, text, bw, bmax)
		b:SetPoint("LEFT", prev, "RIGHT", prev == specLabel and 8 or 3, 0)
		b.specKey = spec.key
		b.specName = spec.name
		-- on hover: the full name (short names on four-spec rows), and that the choice is for this visit only: the ticks
		-- under Your specs decide everything else (user, 2026-11-21; CU:FollowTicks)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:AddLine(spec.name)
			GameTooltip:AddLine(L["Shop for this spec while the auction house is open. Tooltips, bags and settings follow the specs you tick under Settings > Your specs."], 1, 1, 1, true)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		specButtons[#specButtons + 1] = b
		prev = b
		local w = b.GetWidth and b:GetWidth()
		rowEnd = rowEnd + (type(w) == "number" and w > 0 and w or bw) + (i > 1 and 3 or 0)
	end
	local priceX = math.max(400, math.floor(rowEnd + 14))
	weightsLine.maxWidth = priceX - 14 - 8 -- stops before the max price note below the price field

	-- max price (live)
	-- a toggle: the field edits the max price, or (vendor setting on) the max above the vendor price
	local label = MakeButton(up, L["Above vendor:"], 60, function() CU:SetVendorBack(not CU.db.vendorBack) end, true, 110)
	label.isPriceToggle = true
	label:SetPoint("TOPLEFT", priceX, -60)
	label:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(L["Max price or above vendor"])
		GameTooltip:AddLine(L["Click to switch. Max price: what you pay at most. Above vendor: turns on \"Count what a vendor pays back\" - how much more than a vendor pays for an item you pay at most. Your max price still applies then too."], 1, 1, 1, true)
		GameTooltip:Show()
	end)
	label:SetScript("OnLeave", function() GameTooltip:Hide() end)
	priceToggle = label
	priceNote = up:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	priceNote:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 4, -1)
	-- Blizzard's own gold / silver / copper input (as in the auction house's Sell tab); our three boxes
	-- with - and + if the client has none
	local rightOf
	local ok, mf = pcall(CreateFrame, "Frame", nil, up, "LargeMoneyInputFrameTemplate")
	if ok and mf and type(mf.GoldBox) == "table" and mf.GetAmount and mf.SetAmount then
		moneyInput = mf
		mf:SetSize(200, 30)
		mf:SetPoint("LEFT", label, "RIGHT", 8, 0)
		local token = 0
		local function Apply()
			token = token + 1
			CU:SetPriceFieldAmount(mf:GetAmount() or 0)
		end
		mf:SetOnValueChangedCallback(function()
			if moneyInput.settingAmount then return end -- our own SetAmount, not typing
			token = token + 1
			local t = token
			CU.After(0.35, function() if t == token then Apply() end end)
		end)
		for _, box in ipairs({ mf.GoldBox, mf.SilverBox, mf.CopperBox }) do
			box:HookScript("OnEnterPressed", function(b) Apply() b:ClearFocus() UpdateHeader() end)
			box:HookScript("OnEscapePressed", function(b) token = token + 1 b:ClearFocus() UpdateHeader() end)
		end
		rightOf = mf
	else
		local minus = MakeButton(up, "-", 22, function()
			local c = CU:PriceFieldAmount()
			CU:SetPriceFieldAmount(math.max(CU.db.vendorBack and 0 or 100, c - BudgetStep(math.max(1, c - 1))))
		end)
		minus:SetPoint("LEFT", label, "RIGHT", 8, 0)
		-- one field per coin; typing in any of them sets gold x 10000 + silver x 100 + copper
		local typeToken = 0
		local function ApplyBoxes()
			typeToken = typeToken + 1 -- a pending typing timer has nothing left to do
			local function n(b) return tonumber(b:GetText() or "") or 0 end
			CU:SetPriceFieldAmount(n(budgetBox) * 10000 + math.min(99, n(silverBox)) * 100 + math.min(99, n(copperBox)))
		end
		local function MoneyBox(width, letters, anchor, gap, icon)
			local box = CreateFrame("EditBox", nil, up, "InputBoxTemplate")
			box:SetSize(width, 20)
			box:SetPoint("LEFT", anchor, "RIGHT", gap, 0)
			box:SetAutoFocus(false)
			box:SetNumeric(true)
			box:SetMaxLetters(letters)
			box:SetScript("OnTextChanged", function(_, userInput)
				if not userInput then return end
				typeToken = typeToken + 1
				local token = typeToken
				CU.After(0.35, function()
					if token == typeToken then ApplyBoxes() end
				end)
			end)
			box:SetScript("OnEnterPressed", function(self) ApplyBoxes() self:ClearFocus() UpdateHeader() end)
			box:SetScript("OnEscapePressed", function(self) typeToken = typeToken + 1 self:ClearFocus() UpdateHeader() end)
			box:SetScript("OnTabPressed", function() ApplyBoxes() local order = { budgetBox, silverBox, copperBox }
				for i, b in ipairs(order) do if b:HasFocus() then order[i % 3 + 1]:SetFocus() break end end end)
			local coin = up:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			coin:SetPoint("LEFT", box, "RIGHT", 2, 0)
			coin:SetText(icon)
			return box, coin
		end
		local gl, sl, cl
		budgetBox, gl = MoneyBox(36, 5, minus, 8, CU.GOLD_ICON)
		budgetBox.isBudgetBox = true
		silverBox, sl = MoneyBox(22, 2, gl, 8, CU.SILVER_ICON)
		silverBox.isBudgetSilver = true
		copperBox, cl = MoneyBox(22, 2, sl, 8, CU.COPPER_ICON)
		copperBox.isBudgetCopper = true
		local plus = MakeButton(up, "+", 22, function()
			local c = CU:PriceFieldAmount()
			CU:SetPriceFieldAmount(c + BudgetStep(c))
		end)
		plus:SetPoint("LEFT", cl, "RIGHT", 6, 0)
		rightOf = plus
	end

	-- Rich mode: the biggest upgrade within the max price instead of the most upgrade per gold
	richCheck = CreateFrame("CheckButton", nil, up, "UICheckButtonTemplate")
	richCheck.isRichCheck = true
	richCheck:SetSize(22, 22)
	richCheck:SetPoint("LEFT", rightOf, "RIGHT", 10, 0)
	local richLabel = up:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	richLabel:SetPoint("LEFT", richCheck, "RIGHT", 1, 0)
	richLabel:SetText(L["Rich mode"])
	-- the price row must end inside the 800 px window: the "Above vendor:" toggle is wider than the old label, so
	-- move the row left (never into the spec buttons) until Rich mode fits in full
	do
		local function WidthOf(f, fallback) local w = f and f.GetWidth and f:GetWidth(); return (type(w) == "number" and w > 0) and w or fallback end
		local rw = richLabel.GetStringWidth and richLabel:GetStringWidth()
		local need = WidthOf(label, 90) + 8 + WidthOf(rightOf, 200) + 10 + 22 + 1 + ((type(rw) == "number" and rw > 0) and rw or 60)
		local x = math.max(math.floor(rowEnd + 14), math.min(priceX, math.floor(W - 30 - need)))
		if x ~= priceX then
			label:ClearAllPoints()
			label:SetPoint("TOPLEFT", x, -60)
		end
	end
	richCheck:SetScript("OnClick", function(self) CU:SetRichMode(self:GetChecked()) end)
	richCheck:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(L["Rich mode"])
		GameTooltip:AddLine(L["On: the biggest upgrade within your max price, whatever it costs."], 1, 1, 1, true)
		GameTooltip:AddLine(L["Off: the most upgrade per gold. Your max price is only a ceiling either way."], 1, 1, 1, true)
		GameTooltip:Show()
	end)
	richCheck:SetScript("OnLeave", function() GameTooltip:Hide() end)

	-- character sheet (left): 6 + 6 armor slots in two columns, weapons below
	local SHEET_W = 540
	local sheetHead = Header(up, L["Best upgrade per slot"])
	sheetHead:SetPoint("TOPLEFT", 8, GRID_TOP)
	sheetHead:SetWidth(SHEET_W)
	-- the best balance of upgrade and price of all the slots' picks (UpdateStandouts), right in the header
	standText = sheetHead:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	standText:SetPoint("RIGHT", sheetHead, "RIGHT", -8, 0)
	standText:SetWidth(SHEET_W - 150)
	standText:SetJustifyH("RIGHT")
	standText:SetWordWrap(false)
	local sheet = Inset(up)
	sheet:SetPoint("TOPLEFT", 8, GRID_TOP - 21)
	sheet:SetPoint("BOTTOMLEFT", 8, 30)
	sheet:SetWidth(SHEET_W)
	local colW = (SHEET_W - 24) / 2
	for i, g in ipairs(GROUPS) do
		local x, y, width
		if i <= 6 then
			x, y, width = 8, -8 - (i - 1) * CELL_H, colW
		elseif i <= 12 then
			x, y, width = 16 + colW, -8 - (i - 7) * CELL_H, colW
		else
			local wW = (SHEET_W - 30) / 3
			x, y, width = 8 + (i - 13) * (wW + 7), -8 - 6 * CELL_H - 6, wW
		end
		cells[i] = CreateCell(sheet, g, x, y, width)
	end

	-- other options for the picked slot (right)
	local altHead = Header(up, L["Other options"])
	altHead:SetPoint("TOPLEFT", sheetHead, "TOPRIGHT", 4, 0)
	altHead:SetPoint("RIGHT", up, "RIGHT", -8, 0)
	local alt = Inset(up, true)
	alt:SetPoint("TOPLEFT", sheet, "TOPRIGHT", 4, 0)
	alt:SetPoint("BOTTOMRIGHT", -8, 30)
	altTitle = alt:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	altTitle:SetPoint("TOPLEFT", 8, -8)
	altTitle:SetPoint("RIGHT", alt, "RIGHT", -8, 0)
	altTitle:SetJustifyH("LEFT")
	local hint = alt:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	hint.isClickHint = true
	hint:SetPoint("BOTTOMLEFT", 8, 8)
	hint:SetPoint("RIGHT", alt, "RIGHT", -8, 0)
	hint:SetJustifyH("LEFT")
	hint:SetText(L["|cffffd100Left-click|r a slot to see its options.\n|cffffd100Right-click|r an item to open it in Buy, where you buy it."])
	-- the options scroll (mouse wheel or the bar) between the title and the click hint below: it ends above the hint,
	-- however many lines the hint takes in your language (UI check 2026-11-21: the last row ran under it)
	altScroll = CreateFrame("ScrollFrame", nil, alt, "UIPanelScrollFrameTemplate")
	altScroll:SetPoint("TOPLEFT", 2, -24)
	altScroll:SetPoint("RIGHT", alt, "RIGHT", -24, 0)
	altScroll:SetPoint("BOTTOM", hint, "TOP", 0, 6)
	clickHint = hint
	altNotice = alt:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	altNotice.isAltNotice = true
	altNotice:SetPoint("BOTTOMLEFT", hint, "TOPLEFT", 0, 8)
	altNotice:SetWidth(216) -- the panel's inside: a set width makes the height follow the wrapped text
	altNotice:SetJustifyH("LEFT")
	altNotice:Hide()
	altChild = CreateFrame("Frame", nil, altScroll)
	altChild:SetSize(200, 1)
	altScroll:SetScrollChild(altChild)
	altScroll:SetScript("OnSizeChanged", function(_, w) altChild:SetWidth(w) end)
	for i = 1, ALT_MAX do altCells[i] = CreateAltCell(altChild, i) end

	footerText = up:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	footerText:SetPoint("BOTTOMLEFT", 12, 10)
	-- how BEST is chosen, so a cheaper pick above a bigger upgrade makes sense
	pickText = up:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	pickText:SetPoint("BOTTOMRIGHT", -12, 10)

	CU:ShowTab("upgrades")

	frame:SetScript("OnShow", function()
		if ahHost and ahHost:IsShown() then CU:LeaveAHTabs() end
		currentTab = "upgrades" -- the stand-alone window has no alts tab
		Mount(frame, true)
		CU:LoadSaved()
		CU:Evaluate()
	end)
	host = frame
	return frame
end

-- opening: the caller evaluates right after, so nothing is worked out here (X7: it was all done twice after loot).
function CU:ShowTab(key, opening)
	currentTab = key
	-- the alts tab shows the same panel, for the alt chosen in it
	if key == "alts" and not CU:AltsOn() then key = "upgrades" end -- turned off under Auction house
	local shown = panels[key] and key or "upgrades"
	for k, panel in pairs(panels) do panel:SetShown(k == shown) end
	CU:SetAltMode(key == "alts", opening)
	if opening then return end
	-- gear looted while the window was closed: the list is worked out now (CU:EvaluateLight)
	if CU.listDirty and CU:UIVisible() then return CU:Evaluate() end
	if CU.view or not CU.altMode then CU:RefreshUI() end
end

-- small building blocks (also handy for other files)
CU.UIKit = { MakeButton = MakeButton, QualityColor = QualityColor, Inset = Inset, Header = Header }

-- The panels live either in the stand-alone window or inside the auction house window.
Mount = function(target, opening)
	if host == target then return CU:ShowTab(currentTab, opening) end
	host = target
	for _, panel in pairs(panels) do
		panel:SetParent(target)
		panel:ClearAllPoints()
		panel:SetAllPoints(target)
	end
	CU:ShowTab(currentTab, opening)
end

local function InAH()
	return ahHost and AuctionHouseFrame and AuctionHouseFrame:IsShown() and CU.ahOpen
end

function CU:ToggleUI()
	if InAH() then
		if ahHost:IsShown() then return CU:LeaveAHTabs() end
		if CU:SelectAHTab("upgrades") then return end -- no Upgrades tab (turned off): the window of its own instead
	end
	local f = self:CreateUI()
	f:SetShown(not f:IsShown())
end

function CU:ShowUI()
	if InAH() and CU:SelectAHTab(currentTab or "upgrades") then return end
	self:CreateUI():Show()
end

function CU:UIVisible()
	return host ~= nil and host:IsShown() and (host ~= ahHost or AuctionHouseFrame:IsShown())
end

function CU:SetStatus(text)
	self.status = text
	if statusText then statusText:SetText(text) end
end

function CU:RefreshUI()
	if frame and self:UIVisible() then UpdateAll() end
end

---------------------------------------------------------------------------
-- Tabs in the auction house's own tab row (after Buy / Sell / Auctions and other addons' tabs).
-- The content is shown inside the auction house window instead of in a separate window.
-- With Auctionator installed its LibAHTab is used, so both addons' tabs line up; otherwise our own
-- small version lays our view over Blizzard's, whose display mode it never sets (see SearchAH).
---------------------------------------------------------------------------
-- the "CU Alts" tab (on from 0.18.3, CU.ALTS_TAB in Core.lua): shop for your other characters, e.g. from a bank character
-- short names, so the auction house's tab row (with Auctionator's tabs too) fits the window (UI check 2026-11-21: the
-- Auctionator tab was cut off); the tabs' tooltip still says Cheap Upgrades
local AH_TABS = { { key = "upgrades", name = "Upgrades" } }
local TAB_PREFIX = "CheapUpgrades_"

-- the auction house's title bar (its name, close button, portrait): our background starts below it
local TITLE_H = 22

-- same area the auction house's own tabs use: the whole window above the money/tab strip
local function FitHost()
	ahHost:ClearAllPoints()
	ahHost:SetPoint("TOPLEFT", AuctionHouseFrame, "TOPLEFT", 4, 0)
	ahHost:SetPoint("BOTTOMRIGHT", AuctionHouseFrame, "BOTTOMRIGHT", -4, 27)
	-- clicks on the title bar go to the auction house window itself, so addons that let you drag windows (EllesmereUI
	-- and others) can still move it from our tabs (user 2026-11-27: it couldn't be moved on the Upgrades / Alts tab)
	if ahHost.SetHitRectInsets then ahHost:SetHitRectInsets(0, 0, TITLE_H, 0) end
end

-- A click on our auction house background is still a click on the auction house window, as on Auctionator's tabs
-- (whose panels don't take the mouse): addons that drag windows by their body, like EllesmereUI's Shift / Ctrl-drag (a
-- hook on AuctionHouseFrame's OnMouseDown / OnMouseUp, read in EllesmereUIQoL_Shifter.lua), work on our tabs too
-- (user 2026-11-27). Buttons and lists in our panels take their own clicks and never get here.
-- Not with a controller: Blizzard's smart navigation takes any frame with an OnMouseDown / OnMouseUp script for a
-- button (SmartNavigation_CanFocusFrame), so the whole background was one big button the cursor could land on, where
-- A did nothing (2026-12-08). Decided when the frame is made, like CU.NewDropdown: a controller turned on later needs a
-- /reload. Returns whether the clicks are passed on.
function CU.PassAHClicks(host)
	if CU.GamepadOn() then return false end
	for _, script in ipairs({ "OnMouseDown", "OnMouseUp" }) do
		host:SetScript(script, function(_, button)
			local fn = AuctionHouseFrame.GetScript and AuctionHouseFrame:GetScript(script)
			if fn then pcall(fn, AuctionHouseFrame, button) end
		end)
	end
	return true
end

local function CreateAHHost()
	ahHost = CreateFrame("Frame", "CheapUpgradesAHFrame", AuctionHouseFrame)
	ahHost:SetFrameLevel((AuctionHouseFrame:GetFrameLevel() or 1) + 10)
	ahHost:EnableMouse(true) -- clicks don't fall through to Blizzard's frames underneath
	CU.PassAHClicks(ahHost) -- ...but go on to the auction house window (not with a controller)
	local bg = ahHost:CreateTexture(nil, "BACKGROUND", nil, -8)
	bg:SetPoint("TOPLEFT", 0, -TITLE_H)
	bg:SetPoint("BOTTOMRIGHT", 0, 0)
	bg:SetColorTexture(0.05, 0.05, 0.05, 1)
	ahHost:Hide()
	ahHost:SetScript("OnShow", function(self)
		FitHost()
		if frame:IsShown() then frame:Hide() end
		Mount(self, true)
		CU:LoadSaved()
		CU:Evaluate()
	end)
end

local holders, ownTabs, ownRoot = {}, {}, nil

local function AnyHolderShown()
	for _, h in pairs(holders) do if h:IsShown() then return true end end
	return false
end

local function SafeTabCall(fn, ...)
	if type(fn) == "function" then pcall(fn, ...) end
end

-- Blizzard's tab for the view it shows (it never changed under ours) looks selected again, and its title is back.
-- Only the tabs' look and the title text: nothing Blizzard reads.
local function RestoreBlizzTabs()
	local blizz = type(AuctionHouseFrame.Tabs) == "table" and AuctionHouseFrame.Tabs or {}
	local sel = _G.PanelTemplates_GetSelectedTab and _G.PanelTemplates_GetSelectedTab(AuctionHouseFrame) or 1
	for i, t in ipairs(blizz) do SafeTabCall(i == sel and _G.PanelTemplates_SelectTab or _G.PanelTemplates_DeselectTab, t) end
	SafeTabCall(AuctionHouseFrame.UpdateTitle, AuctionHouseFrame)
end

-- our own tab row (used when LibAHTab isn't loaded)
local function OwnSelect(key)
	-- our view lies over Blizzard's, which stays as it is: its display mode is never set from here (see SearchAH)
	local blizz = type(AuctionHouseFrame.Tabs) == "table" and AuctionHouseFrame.Tabs or {}
	for _, t in ipairs(blizz) do SafeTabCall(_G.PanelTemplates_DeselectTab, t) end
	for k, t in pairs(ownTabs) do
		SafeTabCall(_G.PanelTemplates_DeselectTab, t)
		if k ~= key then holders[k]:Hide() end
	end
	SafeTabCall(_G.PanelTemplates_SelectTab, ownTabs[key])
	SafeTabCall(AuctionHouseFrame.SetTitle, AuctionHouseFrame, "Cheap Upgrades")
	holders[key]:Show()
end

-- Gap between AH tabs: modern tab art (retail and WoW Forever) sits side by side with a small gap,
-- older clients' tab art overlaps its neighbour. (Forever is WOW_PROJECT_CAMELOT, which uses the
-- modern art: treating it as old made our tab slide over the Auctions tab.)
function CU.TabOffset()
	local id = WOW_PROJECT_ID
	if id == nil or id == WOW_PROJECT_MAINLINE or (WOW_PROJECT_CAMELOT and id == WOW_PROJECT_CAMELOT) then return 3 end
	return -14
end

local function OwnTabs()
	local blizz = type(AuctionHouseFrame.Tabs) == "table" and AuctionHouseFrame.Tabs or {}
	ownRoot = CreateFrame("Frame", nil, AuctionHouseFrame)
	ownRoot:SetSize(10, 10)
	local last = blizz[#blizz] or _G.AuctionHouseFrameAuctionsTab
	if last then ownRoot:SetPoint("TOPLEFT", last, "TOPRIGHT") else ownRoot:SetPoint("TOPLEFT", AuctionHouseFrame, "BOTTOMLEFT", 300, 2) end
	local offset = CU.TabOffset()
	local prev
	for _, t in ipairs(AH_TABS) do
		local ok, tab = pcall(CreateFrame, "Button", "CheapUpgradesAHTab_" .. t.key, ownRoot, "AuctionHouseFrameDisplayModeTabTemplate")
		if not ok or not tab then tab = CreateFrame("Button", nil, ownRoot, "UIPanelButtonTemplate"); tab:SetSize(90, 24) end
		tab:SetText(t.name)
		SafeTabCall(_G.PanelTemplates_TabResize, tab, 20, nil, 70)
		SafeTabCall(_G.PanelTemplates_DeselectTab, tab)
		if prev then tab:SetPoint("TOPLEFT", prev, "TOPRIGHT", offset, 0) else tab:SetPoint("TOPLEFT", ownRoot, "TOPLEFT", offset, 0) end
		if tab.SetHitRectInsets then tab:SetHitRectInsets((math.abs(offset) - 3) / 2, (math.abs(offset) - 3) / 2, 0, 0) end
		tab:SetScript("OnClick", function() OwnSelect(t.key) end)
		ownTabs[t.key] = tab
		prev = tab
	end
	-- Blizzard's own tabs (and anything else that sets a real display mode) put our view away
	-- (a click on the Buy tab while Buy is already the view below ours changes nothing in Blizzard's code, but still
	-- comes here)
	hooksecurefunc(AuctionHouseFrame, "SetDisplayMode", function(_, mode)
		if type(mode) == "table" and #mode > 0 then
			local ours = AnyHolderShown()
			for k, h in pairs(holders) do
				h:Hide()
				SafeTabCall(_G.PanelTemplates_DeselectTab, ownTabs[k])
			end
			if ours then RestoreBlizzTabs() end
		end
	end)
end

-- true when the tab exists this session (the Upgrades and Alts tabs can be turned off under Auction house)
function CU:SelectAHTab(key)
	if not ahTabs or not holders[key] then return false end
	if ahTabs.lib then ahTabs.lib:SetSelected(TAB_PREFIX .. key) else OwnSelect(key) end
	return true
end

-- back to Blizzard's Buy view
-- Our own tab row: Blizzard's view was never changed under ours, it is just uncovered (see SearchAH: never set
-- its display mode from here). Auctionator's tab row (LibAHTab) hid Blizzard's views itself: Buy brings them back.
function CU:LeaveAHTabs()
	if ahTabs and ahTabs.lib then
		if AuctionHouseFrameDisplayMode and AuctionHouseFrameDisplayMode.Buy then
			pcall(AuctionHouseFrame.SetDisplayMode, AuctionHouseFrame, AuctionHouseFrameDisplayMode.Buy)
		end
	else
		RestoreBlizzTabs()
	end
	for _, h in pairs(holders) do h:Hide() end
	for _, t in pairs(ownTabs) do SafeTabCall(_G.PanelTemplates_DeselectTab, t) end
	ahHost:Hide()
end

function CU:AttachAHButton()
	if ahTabs or not AuctionHouseFrame then return end
	self:CreateUI()
	CreateAHHost()
	local lib = LibStub and LibStub("LibAHTab-1-0", true)
	ahTabs = { lib = lib }
	if CU:AltsOn() and not AH_TABS[2] then AH_TABS[2] = { key = "alts", name = "Alts" } end
	-- turned off under Auction house (user 2026-11-25): no Upgrades tab this session
	if not CU:UpgradesTabOn() and AH_TABS[1] and AH_TABS[1].key == "upgrades" then table.remove(AH_TABS, 1) end
	local made = {}
	for _, t in ipairs(AH_TABS) do made[t.key] = true end
	-- whether each tab exists this session (the settings can change it after a /reload)
	ahTabs.withAlts, ahTabs.withUpgrades = made.alts or false, made.upgrades or false
	for _, t in ipairs(AH_TABS) do
		local h = CreateFrame("Frame", nil, AuctionHouseFrame)
		h:Hide()
		holders[t.key] = h
		h:SetScript("OnShow", function()
			-- always switch the panel: the view may come back from Blizzard's or Auctionator's tabs
			-- still showing the tab that was open before
			currentTab = t.key
			if not ahHost:IsShown() then ahHost:Show() end
			CU:ShowTab(t.key)
		end)
		h:SetScript("OnHide", function()
			if t.key == "alts" then CU:SetAltMode(false) end
			-- switching between our own tabs hides one and shows the next: only close when none is left
			CU.After(0, function() if not AnyHolderShown() then ahHost:Hide() end end)
		end)
		if lib then lib:CreateTab(TAB_PREFIX .. t.key, h, t.name, "Cheap Upgrades") end
	end
	if not lib and #AH_TABS > 0 then OwnTabs() end -- both tabs turned off: no tab row of our own
	-- a search asked for outside the Buy view (SearchAH) starts when you go to Buy; closing the auction house drops it
	hooksecurefunc(AuctionHouseFrame, "SetDisplayMode", function()
		if pendingSearch and InBuyView() then
			pendingSearch = nil
			StartSearch()
		end
	end)
	if AuctionHouseFrame.HookScript then AuctionHouseFrame:HookScript("OnHide", function() pendingSearch = nil end) end
	ahTabs.own, ahTabs.holders, ahTabs.host = ownTabs, holders, ahHost
	self.ahTabs = ahTabs
end
