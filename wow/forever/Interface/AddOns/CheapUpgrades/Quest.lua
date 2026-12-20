-- Quest.lua: picks the best quest reward. When a quest offers a choice of items, each reward
-- button gets the same "+23%" badge as the bags, the best upgrade for each spec you follow (ticked in
-- the settings) gets a star, and a chat line names it. If no reward is an upgrade, it names the one a
-- vendor pays most for.
local _, CU = ...
local L = CU.L

local Quest = {}
CU.Quest = Quest

local overlays = {} -- [button] = fontstring
Quest.loading = {}  -- [itemID] = true while waiting for item data

-- The reward button for choice i in the default quest frame (names differ between clients).
-- Only buttons the game has already made are used: QuestInfo_GetRewardButton would create missing ones
-- from addon code, which can taint the quest frame that Questie and other quest addons also use.
local function RewardButton(i)
	local rf = _G.QuestInfoRewardsFrame
	if rf and rf.RewardButtons and rf.RewardButtons[i] then return rf.RewardButtons[i] end
	return _G["QuestInfoRewardsFrameQuestInfoItem" .. i] or _G["QuestInfoItem" .. i]
end

local function Overlay(button)
	local fs = overlays[button]
	if not fs then
		fs = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
		fs:SetPoint("TOPLEFT", 2, -2)
		overlays[button] = fs
	end
	return fs
end

-- Every item choice with its upgrade info (per spec you follow) and vendor value.
-- Returns list, bests, bestValue: bests = { { k = list index, info } } with the best upgrade for each
-- spec (specs with no upgrade left out); bestValue = list index of the best vendor price or nil.
-- Each choice's info is its biggest upgrade among those specs (for the badge).
function Quest:Choices()
	local list, bestValue = {}, nil
	local specs = CU:WatchedContexts()
	local bySpec = {}
	local n = (GetNumQuestChoices and GetNumQuestChoices()) or 0
	for i = 1, n do
		local link = GetQuestItemLink and GetQuestItemLink("choice", i)
		if link then
			local count = select(3, GetQuestItemInfo("choice", i)) or 1
			local sell = select(11, CU.Engine.GetItemInfo(link)) or 0
			local c = { index = i, link = link, value = sell * math.max(1, count) }
			list[#list + 1] = c
			for s, ctx in ipairs(specs) do
				local info = CU:UpgradeInfo(link, ctx)
				if info then
					if not c.info or (info.state == "upgrade" and (c.info.state ~= "upgrade"
						or (info.pct or math.huge) > (c.info.pct or math.huge))) then
						c.info = info
					end
					if info.state == "upgrade" and not info.reqLevel
						and (not bySpec[s] or info.gain > bySpec[s].info.gain) then
						bySpec[s] = { k = #list, info = info }
					end
				end
			end
			if c.value > 0 and (not bestValue or c.value > list[bestValue].value) then bestValue = #list end
		end
	end
	local bests = {}
	for s = 1, #specs do if bySpec[s] then bests[#bests + 1] = bySpec[s] end end
	return list, bests, bestValue
end

function Quest:Update(announce)
	for _, fs in pairs(overlays) do fs:SetText("") end
	if not (CU.ctx and CU.db.questRewards) then return false end
	local list, bests, bestValue = self:Choices()
	local starred = {}
	for _, b in ipairs(bests) do starred[b.k] = true end
	for k, c in ipairs(list) do
		local button = RewardButton(c.index)
		if button and button.CreateFontString then
			local text = ""
			if c.info and c.info.state == "upgrade" then text = CU.Bags.BadgeText(c.info) end
			if starred[k] then text = "|cffffd100*|r" .. text
			elseif #bests == 0 and k == bestValue then text = "|cffffd100$|r" end
			Overlay(button):SetText(text)
		end
	end
	if not announce or #list < 2 then return false end
	-- the chat line follows "Chat alert for new gear" (player report 2026-11-29: off, and the quest window still wrote
	-- "Best quest reward for ..." in chat; the setting's help names quest rewards). The star and +% above stay.
	if CU.db.bagAlerts == false then return true end
	-- wait until every gear reward could be judged (item data can arrive a bit later)
	local missing = false
	for _, c in ipairs(list) do
		local itemID, _, _, equipLoc = CU.Engine.GetItemInfoInstant(c.link)
		-- no verdict is not "not loaded": a fishing pole never has one, and waiting for it asked again every frame
		if not c.info and CU.Scoring.EQUIP[equipLoc or ""] and not CU.Engine.ItemStats(c.link) then
			missing = true
			if itemID and not self.loading[itemID] then
				self.loading[itemID] = true
				CU.Engine.LoadItem(itemID, function() self.loading[itemID] = nil; self:Run() end)
			end
		end
	end
	if missing then return false end
	for _, b in ipairs(bests) do
		local i = b.info
		local size = i.pct and ("%s +%.0f%%"):format(i.size, i.pct) or i.size
		CU:Print(L["Best quest reward for %s: %s  %s vs %s"]:format(i.specName, list[b.k].link, "|cff00ff00" .. size .. "|r", i.slotName))
	end
	if #bests == 0 and bestValue then
		local names = {}
		for _, spec in ipairs(CU:GetWatchedSpecs()) do names[#names + 1] = spec.name end
		CU:Print(L["No quest reward is an upgrade for %s. %s sells for the most (%s)."]:format(
			#names > 0 and table.concat(names, L[" or "]) or L["your spec"], list[bestValue].link, CU.Money(list[bestValue].value)))
	end
	return true
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("QUEST_DETAIL")
ev:RegisterEvent("QUEST_COMPLETE")
ev:RegisterEvent("QUEST_ITEM_UPDATE")
Quest.waiting = false -- the reward window is open and the chat line hasn't been printed yet
function Quest:Run()
	local ok, printed = pcall(self.Update, self, self.waiting)
	if not ok then CU:Print("|cffff4040" .. L["Error:"] .. "|r " .. tostring(printed)) end
	if ok and printed then self.waiting = false end
end
ev:SetScript("OnEvent", function(cuFrame, event)
	CU.CountEvent(event, cuFrame)
	if event == "QUEST_DETAIL" then Quest.waiting = false end
	if event == "QUEST_COMPLETE" then Quest.waiting = true end
	-- Blizzard fills the reward buttons in the same event, so wait a moment
	CU.After(0.1, function() Quest:Run() end)
end)
