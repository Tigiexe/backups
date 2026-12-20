-- Bags.lua: upgrades in your bags. Gear you loot (dungeon drops, quest rewards, mail) gets a
-- "+23%" badge on its bag slot, and a chat line tells you when a new piece is an upgrade.
-- The tooltip shows the full per-stat breakdown (Tooltip.lua) like everywhere else.
local _, CU = ...
local L = CU.L

local Bags = {}
CU.Bags = Bags

local GetLink = (C_Container and C_Container.GetContainerItemLink) or GetContainerItemLink
local NumSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
local NUM_BAGS = 4

local known        -- [link] = true for gear already in your bags (nil until the first look)
local overlays = {} -- [button] = fontstring

---------------------------------------------------------------------------
-- Which bag items are upgrades
---------------------------------------------------------------------------

-- Is upgrade a bigger than upgrade b? An empty slot (no %) beats any %.
local function Bigger(a, b)
	if not b then return true end
	if not a.pct then return b.pct ~= nil end
	return b.pct ~= nil and a.pct > b.pct
end

-- Returns a list of { link, bag, slot, info } for every upgrade in your bags: one entry per item
-- and spec you follow (ticked in the settings, or the bag spec of your active talent group: CU:BagInfo) that it is an upgrade for.
function Bags:FindUpgrades()
	local list = {}
	if not (GetLink and NumSlots) then return list end
	for bag = 0, NUM_BAGS do
		for slot = 1, NumSlots(bag) or 0 do
			local link = GetLink(bag, slot)
			if link then
				for _, e in ipairs(CU:BagInfo(link)) do
					if e.info.state == "upgrade" then
						list[#list + 1] = { link = link, bag = bag, slot = slot, info = e.info, ctx = e.ctx }
					end
				end
			end
		end
	end
	return list
end

local function BadgeText(info)
	local hex = info.reqLevel and "|cffff9933" or ("|cff%02x%02x%02x"):format(info.r * 255, info.g * 255, info.b * 255)
	if not info.pct then return hex .. L["NEW"] .. "|r" end
	return hex .. (info.pct >= 999 and ">999%" or ("+%.0f%%"):format(info.pct)) .. "|r"
end

Bags.BadgeText = BadgeText

-- Chat line for gear that just arrived in your bags.
local function Announce(u)
	local i = u.info
	-- a huge percent (an item that hardly counts for you is worn) is capped as on the badges, the tooltip and the list
	local size = i.pct and (i.pct >= 999 and ("%s >999%%"):format(i.size) or ("%s +%.0f%%"):format(i.size, i.pct)) or i.size
	local worth = i.equiv and i.equiv >= 0.05 and (" - " .. L["worth about +%.1f %s"]:format(i.equiv, CU.Scoring.StatLabel(i.equivStat))) or ""
	local req = i.reqLevel and (" |cffff9933(" .. L["at level %d"]:format(i.reqLevel) .. ")|r") or ""
	local text = #CU:GetWatchedSpecs() > 1 and L["New upgrade in your bags for %s: %s  %s vs %s"]:format(i.specName, u.link, "|cff00ff00" .. size .. "|r", i.slotName)
		or L["New upgrade in your bags: %s  %s vs %s"]:format(u.link, "|cff00ff00" .. size .. "|r", i.slotName)
	CU:Print(text .. worth .. req)
end

Bags.Announce = Announce

-- Called when bags change: announces gear that wasn't there before. Only new gear is looked at: looting
-- herbs, a stack that grows or selling something costs one look at each slot and nothing more.
local GetInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
function Bags:CheckNew()
	-- not before the login step: the bags load after login, and what was in them is not new (O4)
	if not CU.ctx or not CU.loginDone then return end
	local now, newGear = {}, {}
	for bag = 0, NUM_BAGS do
		for slot = 1, (NumSlots and NumSlots(bag)) or 0 do
			local link = GetLink(bag, slot)
			if link then
				now[link] = true
				if known and not known[link] and not newGear[link] then
					local _, _, _, equipLoc = GetInstant(link)
					if CU.Scoring.EQUIP[equipLoc] then newGear[link] = true; newGear[#newGear + 1] = link end
				end
			end
		end
	end
	if known and CU.db.bagAlerts then
		for _, link in ipairs(newGear) do
			for _, e in ipairs(CU:BagInfo(link)) do
				if e.info.state == "upgrade" then Announce({ link = link, info = e.info, ctx = e.ctx }) end
			end
		end
	end
	known = now
end

---------------------------------------------------------------------------
-- Badges on the default bag buttons
---------------------------------------------------------------------------
-- The default bag frames: one per bag, and the "Combined Backpack" (one window for all bags).
local function BagFrames()
	local list = {}
	for i = 1, 13 do
		local f = _G["ContainerFrame" .. i]
		if f then list[#list + 1] = f end
	end
	if _G.ContainerFrameCombinedBags then list[#list + 1] = _G.ContainerFrameCombinedBags end
	return list
end

local function ButtonsOf(frame)
	local list = {}
	-- modern bag frames hand out their buttons through EnumerateValidItems
	local iter, state, start
	if frame.EnumerateValidItems then iter, state, start = frame:EnumerateValidItems() end
	if type(iter) == "function" then
		for _, b in iter, state, start do list[#list + 1] = b end
	elseif frame.Items then
		for _, b in ipairs(frame.Items) do list[#list + 1] = b end
	elseif frame.GetName and frame:GetName() then
		local name = frame:GetName()
		for j = 1, 40 do
			local b = _G[name .. "Item" .. j]
			if not b then break end
			list[#list + 1] = b
		end
	end
	return list
end

local function BagAndSlot(button)
	local bag = button.GetBagID and button:GetBagID()
	if not bag then local p = button:GetParent(); bag = p and p.GetID and p:GetID() end
	return bag, button.GetID and button:GetID()
end

-- The upgrade size bottom left on a bag slot (the stack count is bottom right; item level addons use the top).

-- host: the frame to draw on (a bag addon may give us a layer above the icon); defaults to the button
local function Overlay(button, host)
	local fs = overlays[button]
	if not fs then
		fs = (host or button):CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
		fs:SetPoint("BOTTOMLEFT", 2, 2)
		overlays[button] = fs
	end
	return fs
end

-- The badge text on a bag slot button ("" when none), for tests and other addons.
function Bags.BadgeOn(button) return overlays[button] and overlays[button]:GetText() or "" end

-- Draws the upgrade size on one bag slot button (ours or another bag addon's).
local function Paint(button, link, host)
	local text = ""
	if CU.db and CU.db.bagBadges and link and CU.ctx then
		-- the biggest upgrade among the specs you follow (only the active talent group's spec when one is chosen: CU:BagSpecKey)
		local best
		for _, e in ipairs(CU:BagInfo(link)) do
			local info = e.info
			if info.state == "upgrade" then
				if Bigger(info, best) then best = info end
			end
		end
		if best then text = BadgeText(best) end
	end
	if text ~= "" or overlays[button] then Overlay(button, host):SetText(text) end
end
Bags.Paint = Paint

-- Buttons of other bag addons we have drawn on: [button] = { link, host }, so a new evaluation
-- (other spec, new gear) can redraw them without waiting for the bag addon.
local external = setmetatable({}, { __mode = "k" })

local function PaintExternal(button, link, host)
	external[button] = { link = link, host = host }
	local t0 = CU.WorkStart()
	CU:SafeCall(Paint, button, link, host)
	CU.WorkDone("bag addon slot", t0)
end

function Bags:UpdateButtons()
	if not CU.ctx then return end
	for _, frame in ipairs(BagFrames()) do
		if frame.IsShown and frame:IsShown() then
			for _, button in ipairs(ButtonsOf(frame)) do
				local link
				if button:IsShown() then
					local bag, slot = BagAndSlot(button)
					link = bag and slot and GetLink(bag, slot)
				end
				Paint(button, link)
			end
		end
	end
end

-- after UpdateButtons' own loop: redraw other bag addons' buttons too, only those you can see. Their slot buttons stay
-- "shown" while their bag window is closed, so every loot worked out every slot (lag check 2026-11-23). Opening the
-- bags redraws them: Bagnon lays out every slot again, EllesmereUI repaints with its overlay call, and the bag
-- toggles below ask for a redraw too.
local function RepaintExternal()
	for button, e in pairs(external) do
		if button:IsShown() and (not button.IsVisible or button:IsVisible() ~= false) then CU:SafeCall(Paint, button, e.link, e.host) end
	end
end

local pending = false
function Bags:Refresh()
	if pending then return end
	pending = true
	CU.After(0.2, function()
		pending = false
		local t0 = CU.WorkStart()
		CU:SafeCall(Bags.UpdateButtons, Bags)
		RepaintExternal()
		CU.WorkDone("bag badges", t0)
	end)
end

-- Hook the bag frames so badges follow when bags are opened or sorted.
local hooked = {}
function Bags:Hook()
	for _, frame in ipairs(BagFrames()) do
		if not hooked[frame] then
			hooked[frame] = true
			if frame.HookScript then frame:HookScript("OnShow", function() Bags:Refresh() end) end
			if frame.UpdateItems and hooksecurefunc then hooksecurefunc(frame, "UpdateItems", function() Bags:Refresh() end) end
		end
	end
	if _G.ContainerFrame_Update and hooksecurefunc and not hooked.global then
		hooked.global = true
		hooksecurefunc("ContainerFrame_Update", function() Bags:Refresh() end)
	end
	-- the bags opened (any bag addon): what changed while they were closed is drawn now
	if hooksecurefunc and not hooked.toggles then
		hooked.toggles = true
		for _, name in ipairs({ "ToggleAllBags", "OpenAllBags", "ToggleBackpack", "OpenBackpack" }) do
			if type(_G[name]) == "function" then hooksecurefunc(name, function() Bags:Refresh() end) end
		end
	end
end

---------------------------------------------------------------------------
-- Other bag addons
---------------------------------------------------------------------------

-- Bagnon: every item button is an Item of its shared code; its Update runs whenever the slot is drawn (container
-- items call it through their own Update). Bags of other characters are skipped. Today's Bagnon (12.x) loads that
-- code under its own name, so the table is _G.Bagnon; older ones had it on _G.BagBrother (in game 2026-11-22:
-- BagBrother was nil and no badge showed). Each Item class is hooked once.
function Bags:HookBagnon()
	if not hooksecurefunc then return end
	for _, name in ipairs({ "Bagnon", "BagBrother" }) do
		local addon = _G[name]
		local Item = type(addon) == "table" and addon.Item
		if type(Item) == "table" and type(Item.Update) == "function" and not hooked[Item] then
			hooked[Item] = true
			hooksecurefunc(Item, "Update", function(button)
				local cached = button.IsCached and button:IsCached()
				PaintExternal(button, not cached and button.info and button.info.hyperlink or nil)
			end)
			Bags:Refresh()
		end
	end
end

-- EllesmereUI Bags: its overlay API calls us for every slot it draws (grid, list and bank).
-- We draw on the layer it gives us (btn._textOverlay) and keep our state in our own tables.
function Bags:HookEllesmere()
	local E = _G.EUI_Bags
	if hooked.ellesmere or type(E) ~= "table" or type(E.RegisterItemOverlayIcon) ~= "function" then return end
	hooked.ellesmere = true
	E.RegisterItemOverlayIcon("CheapUpgrades", function(button, data)
		PaintExternal(button, data and data.itemLink, button._textOverlay)
	end)
end

local function HookOthers()
	CU:SafeCall(Bags.HookBagnon, Bags)
	CU:SafeCall(Bags.HookEllesmere, Bags)
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:SetScript("OnEvent", function(cuFrame, event)
	CU.CountEvent(event, cuFrame)
	if event == "ADDON_LOADED" then HookOthers() return end
	if event == "PLAYER_LOGIN" then CU:SafeCall(Bags.Hook, Bags); HookOthers() end
	CU:SafeCall(Bags.CheckNew, Bags)
	Bags:Refresh()
end)
