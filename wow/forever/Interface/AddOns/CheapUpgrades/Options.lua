-- Options.lua: the settings panel, the minimap icon and the entry in the addon menu.
--   Settings: Esc > Options > AddOns > Cheap Upgrades, left-click the minimap icon, /cu options,
--             or the Options button under the window.
--   Minimap icon: left-click opens the settings, right-click opens the window, drag to move it.
local _, CU = ...
local L = CU.L

local Options = {}
CU.Options = Options

local LOGO = "Interface\\AddOns\\CheapUpgrades\\Media\\logo"
-- the logo's arrows on a round ground: the minimap draws the gold ring itself (the logo's square corners and own
-- ring showed inside it)
local MINIMAP_ICON = "Interface\\AddOns\\CheapUpgrades\\Media\\minimap"
local GOLD, GREY = "|cffffd100", "|cffb0b0b0"

---------------------------------------------------------------------------
-- Settings panel
---------------------------------------------------------------------------
-- Seven pages: the main one (Esc > Options > AddOns > Cheap Upgrades) and six under it in the list on the left (in
-- Blizzard's settings window, and in our own window: Options:Open). Each row is a section header ({ head }), a checkbox
-- ({ key, label, help, refresh }) or a special row (specs, prices, pawn button, scan source). The help text shows when
-- you hover a setting.
local PAGES = {
	{ key = "general", intro = L["The basics. The other pages are in the list on the left."], rows = {
		{ head = L["Your specs"], sub = L["drops, quest rewards, bags and tooltips are checked for each one"] },
		{ specs = true },
		{ head = L["Suggestions"] },
		{ key = "strictArmor", label = L["Only suggest the best armor type for my class"], refresh = "evaluate",
			help = L["For example only plate for a level 40+ warrior. Casters and healers see every item."] },
		{ key = "richMode", label = L["Rich mode: the biggest upgrade within my max price"], refresh = "evaluate",
			help = L["Off: the most upgrade per gold. Your max price is only a ceiling either way."] },
		{ weapons = true },
		{ head = L["Price and size"], sub = L["for every suggestion, also in Rich mode"] },
		{ prices = true },
		{ key = "vendorBack", label = L["Count what a vendor pays back"], refresh = "evaluate",
			help = L["Gear sells to a vendor later, often for half or more of its auction house price (levels 11-40). On: \"most upgrade per gold\" uses the price minus what a vendor pays for it, and an item may cost at most \"Max above vendor price\" more than a vendor pays. Your max price per item still applies on its own. The price shown is still what you pay."] },
		{ vendorMargin = true },
		{ head = L["Vendors"] },
		{ key = "autoJunk", label = L["Sell grey items automatically"], help = L["Grey (poor quality) items only, when you open a vendor. You can also type /cu junk at a vendor."] },
	} },
	{ key = "types", name = L["Weapons and armor"], intro = L["What Cheap Upgrades may suggest. Changes nothing in the game."], rows = {
		{ types = true },
	} },
	{ key = "weights", name = L["Stat weights"], intro = L["How much each stat is worth for your spec."], rows = {
		{ key = "talentWeights", label = L["Adjust the built-in stat weights to my talents"], refresh = "evaluate",
			help = L["For example: Intellect counts less for a Retribution paladin without Champion of the Light."] },
		{ key = "procValue", label = L["Count the average value of procs and Use: effects"], refresh = "procs",
			help = L["For example a weapon's \"Chance on hit\" damage. Only effects whose rate the game data states."] },
		{ key = "usePawn", label = L["Use Pawn's stat weights when Pawn is installed"], refresh = "evaluate",
			help = L["Pawn itself says what each item is worth, with the Pawn scale you choose for the spec under Stat weights (Pawn's own one, or one you show in Pawn). A profile of your own comes first."] },
		-- beside Pawn's box, on its row (the page has no room for another row: tests "no page is too long"); the long
		-- label is its tooltip's title
		{ key = "useFLB", beside = true, label = L["or Forever Leveling BiS's"], title = L["Use Forever Leveling BiS's stat weights when it is installed"],
			refresh = "evaluate", help = L["Its own weights for your spec and level (they change every few levels), read from that addon. Its weapon speed and item effect values are not used: Cheap Upgrades counts weapon DPS, procs and Use: effects itself. A profile of your own comes first; Pawn's weights or these, one or the other."] },
		{ profiles = true },
		{ weightsBox = true },
	} },
	{ key = "reasons", name = L["Why these weights"], intro = L["Why each stat is worth what it is. Pick a spec, or All to compare them."], rows = {
		{ reasons = true },
	} },
	{ key = "ah", name = L["Auction house"], intro = L["Where the auction house data comes from."], rows = {
		{ key = "useOtherScans", label = L["Use scans made by other addons"], help = L["For example Auctionator's scan when you open the auction house."] },
		{ source = true },
		{ key = "upgradesTab", label = L["Upgrades tab"], refresh = "upgrades", note = L["Turning it on or off needs a /reload."],
			help = L["The Upgrades tab in the auction house. Off: only the tab is gone; the scan, tooltips, bag slots and /cu (in a window of its own) still work. The tab appears or goes away after a /reload."] },
		{ key = "altsTab", label = L["Alts tab"], refresh = "alts", note = L["Turning it on or off needs a /reload."],
			help = L["A tab in the auction house with upgrades for your other characters. Off: no tab, and your characters are no longer saved for it (what is saved stays). The tab appears or goes away after a /reload."] },
	} },
	{ key = "display", name = L["Display"], intro = L["Where Cheap Upgrades shows upgrades."], rows = {
		{ key = "tooltip", label = L["Item tooltips"], help = L["The lowest auction house price and how big an upgrade the item is."] },
		{ key = "tooltipPrice", under = "tooltip", label = L["Lowest auction house price"], help = L["The \"Lowest AH price\" line."] },
		{ key = "tooltipUpgrades", under = "tooltip", label = L["Upgrade size per spec"],
			help = L["How big an upgrade the item is for each spec you follow (in the Alts tab: for the alt)."] },
		{ key = "tooltipNotes", under = "tooltip", label = L["Why an item isn't suggested"],
			help = L["Notes such as \"Equipped\", \"Your class can't use this\" or \"Turned off under Weapons and armor\"."] },
		-- how it is chosen, readable on the page (user 2026-11-27: "tilføj hvordan der vurderes det bedste item der
		-- balancere upgrade og pris ... at man kan slå den funktion fra og på")
		{ key = "standouts", label = L["Top pick"], refresh = "ui", noteLines = 3,
			note = L["The one item with the best balance between how big the upgrade is and what it costs: the upgrade divided by the square root of its price (plus a small base cost for your level). The biggest upgrade alone ignores the price, and the most upgrade per gold alone favours small, cheap upgrades."],
			help = L["Marks one of the items the Upgrades and Alts tabs suggest: it gets a green color, its name stands above the slots, and its tooltip says so. Nothing else changes."] },
		{ key = "showVendorNet", label = L["Price after selling it to a vendor"],
			help = L["Shows \"After selling it to a vendor\" in the tooltips of the Cheap Upgrades tab (on by default), also when \"Count what a vendor pays back\" is off. Only shows it: suggestions and prices don't change."] },
		{ key = "questRewards", label = L["Quest rewards"], help = L["How big an upgrade each reward is, and a star on the best one."] },
		{ key = "bagBadges", label = L["Bag slots (+%)"], refresh = "bags", help = L["The upgrade size on gear in your bags."] },
		{ key = "bagAlerts", label = L["Chat alert for new gear"], refresh = "bags", help = L["When a dungeon drop, quest reward or mail is an upgrade."] },
		-- dual spec: which spec the bag slots and alerts show in each talent group (player request 2026-12-05)
		{ bagSpec = true },
		{ key = "minimapIcon", label = L["Minimap icon"], refresh = "minimap", help = L["Left-click opens the settings, right-click the window. Drag it to move it."] },
		-- the look of our own settings window (user 2026-12-10: "Ville have man kunne skifte mellem det mere moderne look
		-- og en menu der ligner mere wow forevers"); shown while that window is open (Options:LoadLook)
		{ look = true },
	} },
	-- what /cu status says, in a box that can be copied (user 2026-11-23: "så brugerne nemt kan sende det til mig")
	{ key = "perf", noSettings = true, name = L["Performance report"], intro = L["If the game lags: copy this report and send it to the author with your comment."], rows = {
		{ perf = true },
	} },
}
local ROW = 30 -- height of a row
local WEIGHT_ROWS, WEIGHT_COLS = 10, 3 -- the "weights in use" list on the Stat weights page
local SOURCE_LINES = 3 -- room for the line above it (where the weights come from) in the page's length
-- weights the list leaves out: internal helpers, and the proc and school entries derived from the others
local function ShownWeight(stat)
	return not CU.Scoring.HIDDEN[stat] and not stat:find("^W?PROC_") and not stat:find("_DAMAGE_DONE$")
end

local function Refresh(what)
	if what == "evaluate" then CU:Evaluate(); Options:LoadWeights()
	elseif what == "procs" then CU.Engine.ClearStatCache(); CU.Engine.RefreshProcStats(CU.candidates); CU:Evaluate(); Options:LoadWeights()
	elseif what == "bags" then CU.Bags:Refresh()
	elseif what == "alts" then
		-- off while you look at it: back to Upgrades (or to the auction house's Buy view when there is no Upgrades tab)
		if not CU:AltsOn() and CU.altMode and not CU:SelectAHTab("upgrades") and CU.ahTabs then CU:LeaveAHTabs() end
		CU:Evaluate()
		-- the tabs are made when the auction house first opens: a change after that shows after a /reload
		if CU.ahTabs and (CU.ahTabs.withAlts and true or false) ~= (CU:AltsOn() and true or false) then
			CU:Print(L["The Alts tab appears or goes away after a /reload."])
		end
	elseif what == "upgrades" then
		-- like the Alts tab: the tabs are made when the auction house first opens
		if CU.ahTabs and (CU.ahTabs.withUpgrades and true or false) ~= (CU:UpgradesTabOn() and true or false) then
			CU:Print(L["The Upgrades tab appears or goes away after a /reload."])
		end
	elseif what == "ui" then CU:RefreshUI() -- only how the window shows things
	elseif what == "minimap" then Options:UpdateMinimap() end
end

local function NumberBox(parent, width)
	local b = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
	b:SetSize(width, 20)
	b:SetAutoFocus(false)
	b:SetNumeric(true)
	b:SetMaxLetters(5)
	b:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	return b
end

local function ShowHelp(owner, title, text)
	if not text then return end
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:AddLine(title)
	GameTooltip:AddLine(text, 1, 1, 1, true)
	GameTooltip:Show()
end

-- The help shows over a setting's text too, not only its box (UI check 2026-11-21): a checkbox's hover and click
-- area reaches over its label; a plain label gets its own hover area.
local function CoverLabel(button, label)
	local w = label and label.GetStringWidth and label:GetStringWidth()
	if type(w) == "number" and w > 0 and button.SetHitRectInsets then button:SetHitRectInsets(0, -(w + 6), 0, 0) end
end
local function LabelHelp(parent, label, title, text)
	if not (CreateFrame and label) then return end
	local h = CreateFrame("Frame", nil, parent)
	h:SetAllPoints(label)
	if h.EnableMouse then h:EnableMouse(true) end
	h:SetScript("OnEnter", function(self) ShowHelp(self, title, text) end)
	h:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return h
end

---------------------------------------------------------------------------
-- Weight profiles (see Profiles.lua): choose, copy, edit, reset, delete, share
---------------------------------------------------------------------------
local P = function() return CU.Profiles end

-- A dialog with an edit box (StaticPopup); without one (tests, odd clients) onDone runs with `fallback`.
local function AskText(key, title, initial, onDone, fallback, readOnly)
	if not (StaticPopupDialogs and StaticPopup_Show) then
		if fallback ~= nil then onDone(fallback) end
		return
	end
	StaticPopupDialogs[key] = StaticPopupDialogs[key] or {
		button1 = OKAY or "OK", button2 = CANCEL or "Cancel",
		hasEditBox = true, editBoxWidth = 350, maxLetters = 0,
		timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
	}
	local d = StaticPopupDialogs[key]
	d.text = title
	d.button2 = not readOnly and (CANCEL or "Cancel") or nil
	local function Box(self) return self.editBox or (self.GetEditBox and self:GetEditBox()) end
	d.OnShow = function(self)
		local b = Box(self)
		if b then b:SetText(initial or ""); b:HighlightText(); b:SetFocus() end
	end
	d.OnAccept = function(self) local b = Box(self) if b and not readOnly then onDone(b:GetText()) end end
	d.EditBoxOnEnterPressed = function(self) if not readOnly then onDone(self:GetText()) end self:GetParent():Hide() end
	d.EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end
	Options.lastDialog = d
	StaticPopup_Show(key)
end

local function Confirm(key, title, onYes)
	if not (StaticPopupDialogs and StaticPopup_Show) then return onYes() end
	StaticPopupDialogs[key] = {
		text = title, button1 = YES or "Yes", button2 = NO or "No", OnAccept = onYes,
		timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
	}
	Options.lastDialog = StaticPopupDialogs[key]
	StaticPopup_Show(key)
end

local function Changed()
	CU:Evaluate()
	Options:Load()
end

-- The built-in weights of a spec as you would get them now (adjusted to your talents).
local function BuiltIn(spec)
	local w = CU.Talents and CU.Talents:Weights(spec)
	return w or CU.Scoring.WeightsAtLevel(spec, CU:GetClass(), CU.PlayerLevel()) -- at your level, as CU:GetWeights (X4)
end

-- Current, Old, Pure Sim, then your profiles for the spec; dir = 1 / -1 steps through them.
local BUILT_IN = { "current", "old", "puresim", "questing" } -- Questing: only the tanks (Scoring.QuestingSpec)
-- What the profile menu offers for a spec: { text, isSel(), pick() } each. The built-in weights (Current, Old,
-- Pure Sim) - or, with Pawn chosen and installed, the Pawn scales you can use for the spec instead (PawnLink.Candidates:
-- Pawn's own one for the spec and the ones you show in Pawn) - then your own profiles.
function Options:Choices(spec)
	local out = {}
	local pawn = CU.db.usePawn == true and CU.PawnLink and CU.PawnLink.Ready()
		and CU.PawnLink.Candidates(select(3, UnitClass("player")), (function()
			for i, s in ipairs(CU.Scoring.SPECS[CU:GetClass()] or {}) do if s.key == spec.key then return i end end end)()) or {}
	-- Pawn chosen but no scale picked for this spec yet (and no default): the built-in weights are in use, so offer them too
	local pawnNow = #pawn > 0 and (CU.PawnLink.Weights(CU:GetClass(), spec.key, select(3, UnitClass("player")), CU:PawnScaleChoice(spec.key)))
	-- Forever Leveling BiS chosen and installed (no Pawn scale in front of it): its weights instead of the built-ins
	local flbLabel = not pawnNow and select(2, CU:FLBWeights(spec, CU:GetClass(), CU.PlayerLevel(), true))
	if flbLabel then
		out[#out + 1] = { text = flbLabel, isSel = function() return P():Active(spec) == nil end,
			pick = function() P():SetActive(spec.key, nil) Changed() end }
	elseif #pawn == 0 or not pawnNow then
		for _, m in ipairs(BUILT_IN) do
			if m ~= "questing" or CU.Scoring.QuestingSpec(CU:GetClass(), spec) then
			out[#out + 1] = { text = m == "old" and L["Old"] or m == "puresim" and L["Pure Sim"] or m == "questing" and L["Questing"] or L["Current"],
				isSel = function() return P():Active(spec) == nil and CU:WeightModel(spec) == m end,
				pick = function() CU:SetWeightModel(spec.key, m) Changed() end }
			end
		end
	end
	if #pawn > 0 then
		local function inUse()
			if P():Active(spec) then return nil end
			local _, _, scale = CU.PawnLink.Weights(CU:GetClass(), spec.key, select(3, UnitClass("player")), CU:PawnScaleChoice(spec.key))
			return scale
		end
		for _, name in ipairs(pawn) do
			out[#out + 1] = { text = L["Pawn: %s"]:format(CU.PawnLink.Label(name)), isSel = function() return inUse() == name end,
				pick = function() CU:SetPawnScale(spec.key, name) Changed() end }
		end
	end
	for _, p in ipairs(P():List(nil, spec.key)) do
		local name = p.name
		out[#out + 1] = { text = name, isSel = function() local a = P():Active(spec) return a ~= nil and a.name == name end,
			pick = function() P():SetActive(spec.key, name) Changed() end }
	end
	return out
end

function Options:CycleProfile(dir)
	local list = self:Choices(CU:SettingsSpec())
	local idx = 0
	for i, c in ipairs(list) do if c.isSel() then idx = i - 1 end end
	list[(idx + dir) % #list + 1].pick()
end

-- A copy of the weights in use as a new profile, used right away.
function Options:NewProfile()
	local spec = CU:SettingsSpec()
	local w = CU:GetWeights(CU:SettingsSpec())
	AskText("CHEAPUPGRADES_NEWPROFILE", L["Name of the new profile for %s:\n(it starts as a copy of the weights in use)"]:format(spec.name),
		L["My %s"]:format(spec.name), function(name)
			local p = P():Create(spec.key, name, w, nil, w.PAWN_MODEL and "pawn" or w.FLB_MODEL and "flb" or nil) -- a copy of Pawn's (FLB's) weights stays Pawn (FLB)
			P():SetActive(spec.key, p.name)
			CU:Print(L['Profile "%s" saved for %s. Edit its values under Stat weights.']:format(p.name, spec.name))
			Changed()
		end, L["My %s"]:format(spec.name))
end

function Options:DeleteProfile()
	local spec = CU:SettingsSpec()
	local p = P():Active(spec)
	if not p then return CU:Print(L["The built-in weights can't be deleted. Choose one of your profiles first."]) end
	Confirm("CHEAPUPGRADES_DELPROFILE", L['Delete the profile "%s"?\nOther characters using it go back to the built-in weights.']:format(p.name), function()
		P():Delete(spec.key, p.name)
		CU:Print(L['Profile "%s" deleted.']:format(p.name))
		Changed()
	end)
end

-- Values back to the built-in ones (the profile stays, with its name).
function Options:ResetProfile()
	local spec = CU:SettingsSpec()
	local p = P():Active(spec)
	if not p then return CU:Print(L["You are using the built-in weights already."]) end
	Confirm("CHEAPUPGRADES_RESETPROFILE", L['Set every value in "%s" back to the built-in weights?']:format(p.name), function()
		p.weights = {}
		p.model = nil -- the built-in weights follow Cheap Upgrades' rules
		for stat, v in pairs(BuiltIn(spec)) do P():SetWeight(p, stat, v) end
		-- the school weights just copied go with this spell power (Profiles.SchoolFactor): an imported string's spell
		-- power 2 halved them after a Reset (bug review 2026-12-05)
		p.schoolBase = type(p.weights.SPELL_POWER) == "number" and p.weights.SPELL_POWER or nil
		CU:Print(L['"%s" is back to the built-in weights.']:format(p.name))
		Changed()
	end)
end

function Options:ExportProfile()
	local spec = CU:SettingsSpec()
	local w = CU:GetWeights(spec)
	local p = P():Active(spec) or { name = L["Built-in %s"]:format(spec.name), spec = spec.key, weights = w,
		model = w.PAWN_MODEL and "pawn" or w.FLB_MODEL and "flb" or nil, schoolBase = w.SPELL_POWER } -- Pawn's scale (FLB's weights) in use: shared as such
	local text = P():Export({ name = p.name, spec = p.spec, model = p.model, schoolBase = p.schoolBase, weights = (function()
		local out = {} for k, v in pairs(p.weights) do if not CU.Scoring.HIDDEN[k] then out[k] = v end end return out end)() })
	self.lastExport = text
	if StaticPopupDialogs and StaticPopup_Show then
		-- Cmd+C on a Mac (UI check 2026-11-21)
		local mac = IsMacClient and IsMacClient()
		AskText("CHEAPUPGRADES_EXPORT", mac and L["Press Cmd+C to copy the string, then share it.\nOthers paste it with Import."]
			or L["Press Ctrl+C to copy the string, then share it.\nOthers paste it with Import."], text, function() end, nil, true)
	else
		CU:Print(text)
	end
end

-- Paste a string, then name the profile (the name in the string is filled in).
function Options:ImportProfile()
	AskText("CHEAPUPGRADES_IMPORT", L["Paste a Cheap Upgrades profile string, or Pawn's Export text:"], "", function(text)
		local data, err = P():Parse(text)
		if not data then return P():Import(text) end -- says what is wrong
		local function AskName()
			AskText("CHEAPUPGRADES_IMPORTNAME", L["Name of the imported profile:"], data.name, function(name) P():Import(text, name) end, data.name)
		end
		if C_Timer and C_Timer.After then CU.After(0, AskName) else AskName() end -- after the first box has closed
	end)
end

-- Typing a value: changes your profile; on the built-in weights it first makes a copy you can edit.
function Options:EditWeight(stat, text)
	if not tonumber(text) then return self:Load() end
	self:DropPending(stat)
	self:ApplyWeights({ [stat] = text })
	Changed()
end

-- Values (stat -> typed text) into the profile in use; on the built-in weights a profile of your own is made first.
-- Returns the profile and how many values were saved.
function Options:ApplyWeights(values)
	local spec = CU:SettingsSpec()
	local p = P():Active(spec)
	local n = 0
	for stat, text in pairs(values) do
		local v = tonumber(text)
		if v then
			if not p then
				local w = CU:GetWeights(spec)
				p = P():Create(spec.key, L["My %s"]:format(spec.name), w, nil, w.PAWN_MODEL and "pawn" or w.FLB_MODEL and "flb" or nil) -- Pawn's (FLB's) weights stay so
				P():SetActive(spec.key, p.name)
				CU:Print(L['Your changes are saved in a new profile, "%s". Choose Current under Stat weights to go back.']:format(p.name))
			end
			P():SetWeight(p, stat, v)
			n = n + 1
		end
	end
	return p, n
end

-- Values typed but not saved yet (Enter saves one, Save saves all; user, 2026-11-21: a player's typed values looked
-- unsaved - a value left without Enter was lost). They belong to one spec and profile; another one drops them.
local function PendingOwner()
	local spec = CU:SettingsSpec()
	local p = spec and P():Active(spec)
	return (spec and spec.key or "?") .. ":" .. (p and p.name or CU:WeightModel(spec))
end
function Options:NotePending(stat, text)
	local owner = PendingOwner()
	if not self.pending or self.pending.owner ~= owner then self.pending = { owner = owner, values = {} } end
	self.pending.values[stat] = text
	if self.saveNote then self.saveNote:SetText("") end
end
function Options:DropPending(stat)
	if self.pending then self.pending.values[stat] = nil end
end
function Options:PendingValues()
	if not self.pending or self.pending.owner ~= PendingOwner() then self.pending = nil return {} end
	return self.pending.values
end

-- The Save button: every typed value into your profile (one is made on the built-in weights), and a visible "Saved".
function Options:SaveProfile()
	-- a value still being typed counts too
	for _, cell in ipairs(self.weightCells or {}) do
		if cell.stat and cell.value.HasFocus and cell.value:HasFocus() then
			self:NotePending(cell.stat, cell.value:GetText())
			cell.value:ClearFocus()
		end
	end
	local values = self:PendingValues()
	local bad = {}
	for stat, text in pairs(values) do if not tonumber(text) then bad[#bad + 1] = CU.Scoring.StatLabel(stat) end end
	local spec = CU:SettingsSpec()
	local p, n = self:ApplyWeights(values)
	self.pending = nil
	p = p or P():Active(spec)
	local msg
	if p then
		msg = L['Saved "%s" for %s.']:format(p.name, spec.name)
	else
		msg = L["Nothing to save: these are the built-in weights. Type a value to make a profile of your own."]
	end
	if #bad > 0 then msg = msg .. " " .. L["Not a number, not saved: %s."]:format(table.concat(bad, ", ")) end
	self.lastSaveNote = msg
	CU:Print(msg)
	if n > 0 then Changed() else self:Load() end
	if self.saveNote then
		self.saveNote:SetText((p and "|cff00ff00" or GREY) .. msg .. "|r")
		self.saveNoteOwner = PendingOwner() -- the note belongs to this spec and profile (LoadWeights clears it for another)
	end
	return p, n
end

-- The profile bar: [<] name [>], then the buttons.
function Options:CreateProfileBar(f, y)
	local label = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	label:SetPoint("TOPLEFT", 24, y - 4)
	label:SetText(L["Weights:"])
	local function Btn(text, width, onClick, help)
		local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		b:SetSize(width, 22)
		b:SetText(text)
		-- longer texts in other languages: widen the button rather than cut the text
		local fs = b.GetFontString and b:GetFontString()
		local tw = fs and fs.GetStringWidth and fs:GetStringWidth()
		if type(tw) == "number" and tw + 20 > width then b:SetWidth(tw + 20) end
		b:SetScript("OnClick", onClick)
		if help then
			b:SetScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:AddLine(text)
				GameTooltip:AddLine(help, 1, 1, 1, true)
				GameTooltip:Show()
			end)
			b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		end
		return b
	end
	-- a dropdown: Blizzard's menu, as Auctionator uses on WoW Forever; with a controller (or a client without it) our own
	local dd = CU.NewDropdown(f) -- nil with a controller: CU.OwnDropdown below
	local help = L["Current: the built-in weights with WoW Forever's rules (default). Old: the built-in weights as in 0.17.8. Pure Sim: the newest simulations to try out (30-second fights, melee in front of the mob, spell penetration). Or one of your own profiles for this spec. With Pawn's stat weights chosen: the Pawn scale to use (Pawn's own one for the spec, or one you show in Pawn)."]
	if dd then
		dd:SetPoint("TOPLEFT", 100, y + 2)
		dd:SetWidth(260)
		self.profileMenuSetup = function(_, root)
			-- the built-in weights (Current, Old, Pure Sim) or, with Pawn chosen, the Pawn scales; then your own profiles
			for _, c in ipairs(Options:Choices(CU:SettingsSpec())) do root:CreateRadio(c.text, c.isSel, c.pick) end
		end
		dd:SetupMenu(self.profileMenuSetup)
		dd:SetScript("OnEnter", function(b) ShowHelp(b, L["Profile"], help) end)
		dd:SetScript("OnLeave", function() GameTooltip:Hide() end)
		self.profileDropdown = dd
	else
		local own = CU.OwnDropdown(f, 260, function() return Options:Choices(CU:SettingsSpec()) end)
		own:SetPoint("TOPLEFT", 100, y + 1)
		own:SetScript("OnEnter", function(b) ShowHelp(b, L["Profile"], help) end)
		own:SetScript("OnLeave", function() GameTooltip:Hide() end)
		self.profileOwn = own
	end
	local x, row = 24, y - 30
	self.profileButtons = {}
	for _, d in ipairs({
		{ "save", L["Save"], 64, function() Options:SaveProfile() end, L["Save the values you typed to your profile (Enter saves one value right away). On the built-in weights this makes a profile of your own."] },
		{ "new", L["New copy"], 96, function() Options:NewProfile() end, L["Save the weights in use as a new profile you can edit."] },
		{ "delete", L["Delete"], 70, function() Options:DeleteProfile() end, L["Delete this profile."] },
		{ "reset", L["Reset values"], 100, function() Options:ResetProfile() end, L["Set this profile's values back to the built-in weights."] },
		{ "export", L["Export"], 70, function() Options:ExportProfile() end, L["A string with these weights, to share. Others paste it with Import."] },
		{ "import", L["Import"], 70, function() Options:ImportProfile() end, L["Paste a Cheap Upgrades profile string or Pawn's Export text. It is saved as a profile and used right away."] },
	}) do
		local b = Btn(d[2], d[3], d[4], d[5])
		b:SetPoint("TOPLEFT", x, row)
		b.action = d[1]
		self.profileButtons[d[1]] = b
		local bw = b.GetWidth and b:GetWidth()
		x = x + (type(bw) == "number" and bw > 0 and bw or d[3]) + 6
	end
	-- "Saved ..." after the Save button is pressed, under the buttons
	local note = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	note:SetPoint("TOPLEFT", 24, row - 26)
	note:SetJustifyH("LEFT")
	self.saveNote = note
end


-- Dual spec: for talent group 1 and 2, which ticked spec the bag slot badges and new-gear alerts show (CU:BagSpecKey).
-- "Every ticked spec" (the default) is how it was before. Tooltips keep showing every ticked spec.
local function BagSpecChoices(group)
	local out = { { text = L["Every ticked spec"], isSel = function() return CU:BagSpecKey(group) == nil end,
		pick = function() CU:SetBagSpec(group, nil) Options:Load() end } }
	for _, spec in ipairs(CU:GetWatchedSpecs()) do
		local key = spec.key
		out[#out + 1] = { text = spec.name, isSel = function() return CU:BagSpecKey(group) == key end,
			pick = function() CU:SetBagSpec(group, key) Options:Load() end }
	end
	return out
end

Options.BagSpecChoices = BagSpecChoices -- for tests

function Options:CreateBagSpecRows(f, y)
	self.bagSpecRows = {}
	local help = L["With two talent groups (dual spec): the spec whose upgrades the bag slots (+%) and the chat alert for new gear show while that group is active. Every ticked spec: the biggest upgrade among them, as before. Item tooltips still show every ticked spec."]
	for group = 1, 2 do
		local title = L["Bag slots in talent group %d:"]:format(group)
		local label = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		label:SetPoint("TOPLEFT", 46, y - 4)
		label:SetText(title)
		local lw = label.GetStringWidth and label:GetStringWidth()
		local x = 46 + math.max(type(lw) == "number" and lw or 0, 170) + 10
		local row = { group = group }
		local dd = CU.NewDropdown(f)
		if dd then
			dd:SetPoint("TOPLEFT", x, y + 2)
			dd:SetWidth(200)
			dd:SetupMenu(function(_, root)
				for _, c in ipairs(BagSpecChoices(group)) do root:CreateRadio(c.text, c.isSel, c.pick) end
			end)
			row.dropdown = dd
		else
			-- no dropdown in this client, or a controller (CU.NewDropdown): a button that goes to the next choice
			dd = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
			dd:SetSize(200, 22)
			dd:SetPoint("TOPLEFT", x, y)
			dd:SetScript("OnClick", function()
				local list, at = BagSpecChoices(group), 1
				for i, c in ipairs(list) do if c.isSel() then at = i end end
				list[at % #list + 1].pick()
			end)
			row.button = dd
		end
		dd:SetScript("OnEnter", function(b) ShowHelp(b, title, help) end)
		dd:SetScript("OnLeave", function() GameTooltip:Hide() end)
		self.bagSpecRows[group] = row
		y = y - ROW
	end
	return y
end

function Options:LoadBagSpec()
	for _, row in ipairs(self.bagSpecRows or {}) do
		if row.dropdown then
			row.dropdown:GenerateMenu() -- shows the chosen one
		elseif row.button then
			local key, name = CU:BagSpecKey(row.group), L["Every ticked spec"]
			for _, spec in ipairs(CU:GetWatchedSpecs()) do if spec.key == key then name = spec.name end end
			row.button:SetText(name)
		end
	end
end

-- One page: header (logo, name, page name), a short intro, a dark backing so it reads over the game, rows.
function Options:BuildPage(page, def)
	local f = page
	local logo = f:CreateTexture(nil, "ARTWORK")
	logo:SetSize(32, 32)
	logo:SetPoint("TOPLEFT", 16, -16)
	logo:SetTexture(LOGO)
	local title = f:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
	title:SetText("Cheap Upgrades" .. (def.name and (GREY .. "  ›  |r" .. def.name) or ""))
	if not def.name then
		local version = (C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata)
		local v = version and version("CheapUpgrades", "Version")
		local sub = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		sub:SetPoint("LEFT", title, "RIGHT", 8, 0)
		sub:SetText(GREY .. (v and ("v" .. v) or "") .. "|r")
	end
	local intro = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	intro:SetPoint("TOPLEFT", 18, -56)
	intro:SetText(def.intro .. (def.noSettings and "" or (GREY .. "  " .. L["Hover a setting to see what it does."] .. "|r")))
	local back = f:CreateTexture(nil, "BACKGROUND")
	back:SetColorTexture(0, 0, 0, 0.55)
	back:SetPoint("TOPLEFT", 10, -72)
	back:SetPoint("BOTTOMRIGHT", -10, 10)

	local y = -84
	for _, c in ipairs(def.rows) do
		if c.head then
			y = y - 4
			local h = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
			h:SetPoint("TOPLEFT", 20, y)
			h:SetText(c.head)
			h.isSection = true
			if c.sub then
				local s2 = f:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
				s2:SetPoint("LEFT", h, "RIGHT", 8, 0)
				s2:SetText(c.sub)
			end
			local line = f:CreateTexture(nil, "ARTWORK")
			line:SetColorTexture(1, 0.82, 0, 0.25)
			line:SetHeight(1)
			line:SetPoint("TOPLEFT", 20, y - 16)
			line:SetPoint("RIGHT", f, "RIGHT", -20, 0)
			y = y - 24
		elseif c.key then
			local cb = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
			cb:SetSize(26, 26)
			-- beside: on the row of the box above, after its label (no row of its own)
			local left = c.beside and self.checks[#self.checks]
			if left and left.labelText then
				cb:SetPoint("LEFT", left.labelText, "RIGHT", 20, -1)
			else
				left = nil
				cb:SetPoint("TOPLEFT", c.under and 46 or 22, y) -- a part of the setting above: indented under it
			end
			local label = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
			label:SetPoint("LEFT", cb, "RIGHT", 4, 1)
			label:SetText(c.label)
			cb.labelText = label
			CoverLabel(cb, label)
			cb.key, cb.refresh, cb.help, cb.page, cb.under = c.key, c.refresh, c.help, def.key, c.under
			cb:SetScript("OnClick", function(self)
				CU.db[self.key] = self:GetChecked() and true or false
				if self.key == "usePawn" and CU.db.usePawn then CU:SafeCall(CU.Engine.NotePawnLinks) end -- Pawn can value what is read already
				-- Pawn's weights or Forever Leveling BiS's, one or the other: ticking one unticks the other
				local other = (self.key == "usePawn" and "useFLB") or (self.key == "useFLB" and "usePawn") or nil
				if other and CU.db[self.key] then CU.db[other] = false end
				Refresh(self.refresh)
				if self.key == "vendorBack" or self.key == "tooltip" or other then Options:Load() end -- greys out what depends on it
			end)
			cb:SetScript("OnEnter", function(self) ShowHelp(self, c.title or c.label, c.help) end)
			cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
			self.checks[#self.checks + 1] = cb
			if not left then y = y - ROW end
			-- a line under the box that must be seen without hovering (user, 2026-11-23: the Alts tab needs a /reload)
			if c.note then
				local note = f:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
				note:SetPoint("TOPLEFT", (c.under and 46 or 22) + 30, y + 6)
				note:SetPoint("RIGHT", f, "RIGHT", -20, 0)
				note:SetJustifyH("LEFT")
				note:SetText(c.note)
				cb.noteText = note
				y = y - 14 * (c.noteLines or 1) -- a longer note wraps: its rows reserve room for it
			end
		elseif c.specs then
			self.specButtons = {}
			local x = 22
			for _, spec in ipairs(CU.Scoring.SPECS[CU:GetClass()] or {}) do
				local rb = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
				rb:SetSize(26, 26)
				rb:SetPoint("TOPLEFT", x, y)
				local label = rb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
				label:SetPoint("LEFT", rb, "RIGHT", 2, 1)
				label:SetText(spec.name)
				rb.specKey = spec.key
				rb:SetScript("OnClick", function(self)
					CU:SetWatched(self.specKey, self:GetChecked() and true or false) -- the last tick can't be removed
					Options:Load()
				end)
				rb:SetScript("OnEnter", function(self) ShowHelp(self, spec.name, L["Drops, quest rewards, bags and tooltips are checked for every ticked spec. The auction house tab has its own spec buttons, so you can shop for any spec."]) end)
				rb:SetScript("OnLeave", function() GameTooltip:Hide() end)
				self.specButtons[#self.specButtons + 1] = rb
				-- spaced by each name's own width, so short and long names sit evenly
				local lw = label.GetStringWidth and label:GetStringWidth()
				x = x + ((type(lw) == "number" and lw > 0) and (lw + 48) or 140)
			end
			y = y - ROW - 4
		elseif c.weapons then
			-- which weapons to suggest, for your ticked spec (CU:SettingsSpec): both / only two-handed / only one-handed
			local wl = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
			wl:SetPoint("TOPLEFT", 26, y - 4)
			self.weaponLabel = wl
			self.weaponButtons = {}
			local wx = 0
			local wlw = wl.GetStringWidth and wl:GetStringWidth()
			for _, opt in ipairs({ { "both", L["Both"] }, { "2h", L["Only two-handed"] }, { "1h", L["Only one-handed (and off hand)"] } }) do
				local rb = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
				rb:SetSize(26, 26)
				rb:SetPoint("TOPLEFT", 26 + math.max(type(wlw) == "number" and wlw or 0, 150) + 10 + wx, y)
				local label = rb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
				label:SetPoint("LEFT", rb, "RIGHT", 2, 1)
				label:SetText(opt[2])
				rb.weaponPref = opt[1]
				rb:SetScript("OnClick", function(b) CU:SetWeaponPref(b.weaponPref, CU:SettingsSpec()) Options:Load() end)
				rb:SetScript("OnEnter", function(b) ShowHelp(b, L["Weapons"], L["Which weapons to suggest for this spec. Only one-handed: one-handers, off-hand weapons, shields and off-hand items; a two-hander you wear counts as on its way out, so both hands get suggestions. Only two-handed: no one-handers or off-hand items."]) end)
				rb:SetScript("OnLeave", function() GameTooltip:Hide() end)
				self.weaponButtons[#self.weaponButtons + 1] = rb
				local lw = label.GetStringWidth and label:GetStringWidth()
				wx = wx + ((type(lw) == "number" and lw > 0) and (lw + 44) or 150)
			end
			y = y - ROW
		elseif c.look then
			-- Settings look: Modern / WoW Forever (Options:ApplyLook)
			local ll = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
			ll:SetPoint("TOPLEFT", 26, y - 4)
			ll:SetText(L["Settings look:"])
			local help = L["How this settings window looks: Modern (dark and flat) or WoW Forever (the frame and list of the game's own Options window)."]
			local lh = LabelHelp(f, ll, L["Settings look:"], help)
			self.lookLabel, self.lookHelp = ll, lh
			self.lookButtons = {}
			local lx = 0
			for _, opt in ipairs({ { "modern", L["Modern"] }, { "forever", L["WoW Forever"] } }) do
				local rb = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
				rb:SetSize(26, 26)
				rb:SetPoint("LEFT", ll, "RIGHT", 8 + lx, 0)
				local label = rb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
				label:SetPoint("LEFT", rb, "RIGHT", 2, 1)
				label:SetText(opt[2])
				rb.lookKey, rb.labelText, rb.page = opt[1], label, def.key
				CoverLabel(rb, label)
				rb:SetScript("OnClick", function(b)
					CU.db.settingsLook = b.lookKey
					Options:ApplyLook()
					Options:LoadLook()
				end)
				rb:SetScript("OnEnter", function(b) ShowHelp(b, L["Settings look:"], help) end)
				rb:SetScript("OnLeave", function() GameTooltip:Hide() end)
				self.lookButtons[#self.lookButtons + 1] = rb
				local lw = label.GetStringWidth and label:GetStringWidth()
				lx = lx + ((type(lw) == "number" and lw > 0) and (lw + 44) or 150)
			end
			y = y - ROW
		elseif c.bagSpec then
			y = self:CreateBagSpecRows(f, y)
		elseif c.types then
			y = self:CreateTypes(f, y)
		elseif c.vendorMargin then
			-- with "count what a vendor pays back" on: how much above the vendor price you pay at most (its own limit,
			-- separate from the max price per item)
			local vl = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
			vl:SetPoint("TOPLEFT", 52, y - 4)
			vl:SetText(L["Max above vendor price:"])
			self.vendorLabel = vl
			LabelHelp(f, vl, L["Max above vendor price"], L["How much more than a vendor pays for an item you pay at most, for example 20 silver. 0: never more than the vendor price. Only used with \"Count what a vendor pays back\" on."])
			-- gold / silver / copper as in the auction house: Blizzard's own money input, our three boxes if the client
			-- has none. 0 is allowed (never more than the vendor price).
			local help = L["How much more than a vendor pays for an item you pay at most, for example 20 silver. 0: never more than the vendor price. Only used with \"Count what a vendor pays back\" on."]
			local function Apply(c)
				c = math.max(0, math.floor(c or 0))
				if c ~= (CU.db.vendorMargin or 0) then CU.db.vendorMargin = c; CU:Evaluate() end
			end
			local ok, mf = pcall(CreateFrame, "Frame", nil, f, "LargeMoneyInputFrameTemplate")
			if ok and mf and type(mf.GoldBox) == "table" and mf.GetAmount and mf.SetAmount then
				self.vendorMoney = mf
				mf:SetSize(200, 30)
				mf:SetPoint("LEFT", vl, "RIGHT", 8, 0)
				local token = 0
				mf:SetOnValueChangedCallback(function()
					if mf.settingAmount then return end -- our own SetAmount, not typing
					token = token + 1
					local t = token
					CU.After(0.35, function() if t == token then Apply(mf:GetAmount()) end end)
				end)
				self.vendorBoxes = { mf.GoldBox, mf.SilverBox, mf.CopperBox }
				for _, box in ipairs(self.vendorBoxes) do
					box:HookScript("OnEnterPressed", function(b) token = token + 1; Apply(mf:GetAmount()) b:ClearFocus() end)
					box:HookScript("OnEnter", function(b) ShowHelp(b, L["Max above vendor price"], help) end)
					box:HookScript("OnLeave", function() GameTooltip:Hide() end)
				end
			else
				local boxes = {}
				local function Read()
					local function n(b) return tonumber(b:GetText() or "") or 0 end
					return n(boxes[1]) * 10000 + math.min(99, n(boxes[2])) * 100 + math.min(99, n(boxes[3]))
				end
				local anchor, gap = vl, 10
				for i, spec in ipairs({ { 36, 5, CU.GOLD_ICON }, { 22, 2, CU.SILVER_ICON }, { 22, 2, CU.COPPER_ICON } }) do
					local box = NumberBox(f, spec[1])
					box:SetMaxLetters(spec[2])
					box:SetPoint("LEFT", anchor, "RIGHT", gap, 0)
					box:SetScript("OnEnterPressed", function(b) Apply(Read()) b:ClearFocus() Options:Load() end)
					box:SetScript("OnTabPressed", function(b) Apply(Read()) boxes[i % 3 + 1]:SetFocus() end)
					box:SetScript("OnEditFocusLost", function() Apply(Read()) end)
					box:SetScript("OnEnter", function(b) ShowHelp(b, L["Max above vendor price"], help) end)
					box:SetScript("OnLeave", function() GameTooltip:Hide() end)
					local coin = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
					coin:SetPoint("LEFT", box, "RIGHT", 2, 0)
					coin:SetText(spec[3])
					boxes[i], anchor, gap = box, coin, 8
				end
				self.vendorBoxes = boxes
			end
			y = y - ROW
		elseif c.prices then
			local ml = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
			ml:SetPoint("TOPLEFT", 26, y - 4)
			ml:SetText(L["Max price per item:"])
			self.maxBox = NumberBox(f, 90)
			self.maxBox:SetNumeric(false)
			self.maxBox:SetMaxLetters(14)
			self.maxBox:SetPoint("LEFT", ml, "RIGHT", 10, 0)
			self.maxBox:SetScript("OnEnterPressed", function(b)
				local cp = CU.ParseGold(b:GetText())
				if cp and cp > 0 then CU:SetBudget(cp) end
				b:ClearFocus()
				Options:Load()
			end)
			self.maxBox:SetScript("OnEnter", function(b) ShowHelp(b, L["Max price per item"], L["For example 25 or 25g, 5s, 1g 50s. Press Enter to save."]) end)
			LabelHelp(f, ml, L["Max price per item"], L["For example 25 or 25g, 5s, 1g 50s. Press Enter to save."])
			self.maxBox:SetScript("OnLeave", function() GameTooltip:Hide() end)
			local gl = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
			gl:SetPoint("TOPLEFT", 26, y - 4 - ROW)
			gl:SetText(L["Smallest upgrade to show (%):"])
			LabelHelp(f, gl, L["Smallest upgrade to show"], L["Upgrades smaller than this (in percent) are not shown. Press Enter to save."])
			self.minBox = NumberBox(f, 40)
			self.minBox:SetPoint("LEFT", gl, "RIGHT", 10, 0)
			self.minBox:SetScript("OnEnterPressed", function(b)
				local n = tonumber(b:GetText())
				if n then CU.db.minGainPct = n; CU:Evaluate() end
				b:ClearFocus()
			end)
			self.minBox:SetScript("OnEnter", function(b) ShowHelp(b, L["Smallest upgrade to show"], L["Upgrades smaller than this (in percent) are not shown. Press Enter to save."]) end)
			self.minBox:SetScript("OnLeave", function() GameTooltip:Hide() end)
			y = y - 2 * ROW
		elseif c.profiles then
			self:CreateProfileBar(f, y)
			y = y - 2 * ROW - 12 -- room for the "Saved ..." line under the buttons
		elseif c.perf then
			local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
			b:SetSize(110, 22)
			b:SetPoint("TOPLEFT", 20, y)
			b:SetText(L["Update"])
			b:SetScript("OnClick", function() Options:LoadPerf() end)
			y = y - 30
			-- on its own line: in some languages it is too long to sit next to the button
			local hint = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
			hint:SetPoint("TOPLEFT", 22, y)
			hint:SetWidth(556)
			hint:SetJustifyH("LEFT")
			hint:SetText(L["Click in the box to select all of it, then press Ctrl+C (Cmd+C on a Mac) to copy it."])
			y = y - 24
			-- an edit box: the only kind of text the game lets you copy. Typing in it changes nothing (read only).
			local sf = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
			sf:SetPoint("TOPLEFT", 20, y)
			sf:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -36, 12)
			local box = CreateFrame("EditBox", nil, sf)
			box:SetMultiLine(true)
			box:SetAutoFocus(false)
			box:SetFontObject(ChatFontNormal or GameFontHighlightSmall)
			box:SetWidth(556)
			box:SetScript("OnEscapePressed", function(e) e:ClearFocus() end)
			box:SetScript("OnEditFocusGained", function(e) e:HighlightText() end)
			box:SetScript("OnTextChanged", function(e, byUser)
				if byUser then e:SetText(Options.perfText or ""); e:HighlightText() end
			end)
			sf:SetScrollChild(box)
			self.perfBox = box
			y = y - ROW
		elseif c.reasons then
			-- a button per spec of your class, and All (every spec side by side, per stat); the text below follows
			-- the spec you pick (and your ticked spec until you pick one here)
			self.reasonButtons = {}
			local x = 20
			local specs = CU.Scoring.SPECS[CU:GetClass()] or {}
			local keys = {}
			for _, sp in ipairs(specs) do keys[#keys + 1] = { sp.key, sp.name } end
			keys[#keys + 1] = { "ALL", L["All"] }
			for _, k in ipairs(keys) do
				local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
				b:SetSize(k[1] == "ALL" and 60 or 110, 22)
				b:SetPoint("TOPLEFT", x, y)
				b:SetText(k[2])
				b.reasonKey = k[1]
				b:SetScript("OnClick", function(btn) Options.reasonsPick = btn.reasonKey; Options:LoadReasons() end)
				self.reasonButtons[#self.reasonButtons + 1] = b
				x = x + (k[1] == "ALL" and 64 or 114)
			end
			y = y - 30
			-- the text reaches the bottom of the page (UI check 2026-11-21: a fixed 360 px left empty space below it), and
			-- the mouse wheel scrolls it
			local sf = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
			sf:SetPoint("TOPLEFT", 20, y)
			sf:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -36, 12)
			local child = CreateFrame("Frame", nil, sf)
			child:SetSize(560, 10)
			sf:SetScrollChild(child)
			local text = child:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
			text:SetPoint("TOPLEFT", 0, 0)
			text:SetWidth(556)
			sf:SetScript("OnSizeChanged", function(_, w)
				if type(w) == "number" and w > 40 then child:SetWidth(w); text:SetWidth(w - 4); Options:LoadReasons() end
			end)
			if sf.EnableMouseWheel then sf:EnableMouseWheel(true) end
			sf:SetScript("OnMouseWheel", function(self, delta)
				local max = self.GetVerticalScrollRange and self:GetVerticalScrollRange() or 0
				local v = math.max(0, math.min(max, (self:GetVerticalScroll() or 0) - delta * 40))
				self:SetVerticalScroll(v)
			end)
			text:SetJustifyH("LEFT")
			text:SetSpacing(2)
			self.reasonsText, self.reasonsChild, self.reasonsScroll = text, child, sf
			y = y - 364
		elseif c.weightsBox then
			-- the weights in use right now, for your ticked spec (CU:SettingsSpec), and where they come from
			y = y - 6
			local h = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
			h:SetPoint("TOPLEFT", 20, y)
			self.weightsTitle = h
			local line = f:CreateTexture(nil, "ARTWORK")
			line:SetColorTexture(1, 0.82, 0, 0.25)
			line:SetHeight(1)
			line:SetPoint("TOPLEFT", 20, y - 16)
			line:SetPoint("RIGHT", f, "RIGHT", -20, 0)
			local src = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
			src:SetPoint("TOPLEFT", 22, y - 22)
			src:SetPoint("RIGHT", f, "RIGHT", -20, 0)
			src:SetJustifyH("LEFT")
			self.weightsSource = src
			-- the rows hang under the source line, so a line that wraps (Forever Leveling BiS's, Pawn's, other languages)
			-- pushes them down instead of lying on the first row (test4's in-game check, 2026-12-11); room is kept for
			-- SOURCE_LINES lines in the page's length
			self.weightCells = {}
			for i = 1, WEIGHT_ROWS * WEIGHT_COLS do
				local col, row = math.floor((i - 1) / WEIGHT_ROWS), (i - 1) % WEIGHT_ROWS
				local name = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
				name:SetPoint("TOPLEFT", src, "BOTTOMLEFT", 2 + col * 200, -8 - row * 20)
				name:SetJustifyH("LEFT")
				name:SetWidth(124) -- long stat names in other languages are cut ("...") instead of running under the box
				name:SetWordWrap(false)
				local value = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
				value:SetSize(54, 18)
				value:SetPoint("TOPLEFT", src, "BOTTOMLEFT", 2 + col * 200 + 128, -5 - row * 20)
				value:SetAutoFocus(false)
				value:SetMaxLetters(8)
				local cell = { name = name, value = value }
				value:SetScript("OnEnterPressed", function(b) b:ClearFocus() if cell.stat then Options:EditWeight(cell.stat, b:GetText()) end end)
				value:SetScript("OnEscapePressed", function(b) b:ClearFocus() if cell.stat then Options:DropPending(cell.stat) end Options:Load() end)
				-- typed but not saved: kept until Save (or Enter), shown in yellow
				value:SetScript("OnTextChanged", function(b, userInput)
					if userInput and cell.stat then Options:NotePending(cell.stat, b:GetText()); b:SetTextColor(1, 0.82, 0) end
				end)
				value:SetScript("OnEnter", function(b)
					if not cell.stat then return end
					GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
					GameTooltip:AddLine(CU.Scoring.StatLabel(cell.stat))
					GameTooltip:AddLine(L["Type a value, then press Save (Enter saves this one right away). 0 removes the stat. On the built-in weights this makes a profile of your own."], 1, 1, 1, true)
					GameTooltip:Show()
				end)
				value:SetScript("OnLeave", function() GameTooltip:Hide() end)
				self.weightCells[i] = cell
			end
			y = y - 38 - WEIGHT_ROWS * 20 - (SOURCE_LINES - 1) * 12
		elseif c.source then
			local sl = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
			sl:SetPoint("TOPLEFT", 52, y - 4)
			sl:SetText(L["Full scans are run by:"])
			local sourceHelp = L["Which addon runs a full auction house scan when you press Scan AH: Cheap Upgrades itself, or another scanner you have installed. Either way Cheap Upgrades reads the result."]
			LabelHelp(f, sl, L["Full scans are run by:"], sourceHelp)
			self.sourceButtons = {}
			local sx = 0
			for _, src in ipairs(CU.Scanner.SOURCES) do
				if src.installed() then
					local sb = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
					sb:SetSize(26, 26)
					sb:SetPoint("LEFT", sl, "RIGHT", 8 + sx, 0)
					local label = sb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
					label:SetPoint("LEFT", sb, "RIGHT", 2, 1)
					label:SetText(src.name)
					sb.sourceKey = src.key
					CoverLabel(sb, label)
					sb:SetScript("OnEnter", function(self) ShowHelp(self, src.name, sourceHelp) end)
					sb:SetScript("OnLeave", function() GameTooltip:Hide() end)
					sb:SetScript("OnClick", function(self)
						CU.db.scanSource = self.sourceKey
						Options:Load()
					end)
					self.sourceButtons[#self.sourceButtons + 1] = sb
					sx = sx + 140
				end
			end
			y = y - ROW
		end
	end
	page.bottom = y
end

-- The Weapons and armor page: a box per type your class can use, per spec (WeaponRules.lua decides what a box
-- means). Only Cheap Upgrades' own suggestions follow it.
local TYPE_COLS, TYPE_WIDTH, TYPE_ROW = 3, 192, 25
function Options:TypeSpec()
	local spec = CU:SettingsSpec()
	-- follows your ticked spec until you pick one here
	if self.typeFollow ~= (spec and spec.key) then self.typeFollow, self.typePick = spec and spec.key, nil end
	return (self.typePick and CU.Scoring.GetSpec(CU:GetClass(), self.typePick)) or spec
end

function Options:CreateTypes(f, y)
	self.typeSpecButtons, self.typeButtons = {}, {}
	local x = 20
	for _, spec in ipairs(CU.Scoring.SPECS[CU:GetClass()] or {}) do
		local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		b:SetSize(136, 22)
		b:SetPoint("TOPLEFT", x, y)
		b:SetText(spec.name)
		b.specKey = spec.key
		b:SetScript("OnClick", function(btn) Options.typePick = btn.specKey; Options:LoadTypes() end)
		self.typeSpecButtons[#self.typeSpecButtons + 1] = b
		x = x + 142
	end
	y = y - 32
	local rules = CU.WeaponRules
	local function section(title, keys)
		local h = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		h:SetPoint("TOPLEFT", 20, y)
		h:SetText(title)
		y = y - 20
		for i, key in ipairs(keys) do
			local col, row = (i - 1) % TYPE_COLS, math.floor((i - 1) / TYPE_COLS)
			local cb = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
			cb:SetSize(24, 24)
			cb:SetPoint("TOPLEFT", 22 + col * TYPE_WIDTH, y - row * TYPE_ROW)
			local label = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
			label:SetPoint("LEFT", cb, "RIGHT", 2, 1)
			label:SetWidth(TYPE_WIDTH - 30)
			if label.SetJustifyH then label:SetJustifyH("LEFT") end
			cb.typeKey, cb.typeLabel = key, label
			cb:SetScript("OnClick", function(b)
				CU:ClickType(b.typeKey, Options:TypeSpec())
				Options:LoadTypes() -- the box shows what is suggested, not just the click
			end)
			cb:SetScript("OnEnter", function(b) ShowHelp(b, rules.TypeName(b.typeKey), b.help) end)
			cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
			-- a greyed box still says why
			if cb.SetMotionScriptsWhileDisabled then cb:SetMotionScriptsWhileDisabled(true) end
			self.typeButtons[#self.typeButtons + 1] = cb
		end
		y = y - math.ceil(#keys / TYPE_COLS) * TYPE_ROW - 8
	end
	local weapons, armor = rules.ClassTypes(CU:GetClass())
	-- the game's category names (Korean has another word for armor as a stat)
	section(_G.AUCTION_CATEGORY_WEAPONS or L["Weapons"], weapons)
	section(_G.AUCTION_CATEGORY_ARMOR or L["Armor"], armor)
	local reset = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	reset:SetSize(136, 22)
	reset:SetPoint("TOPLEFT", 20, y)
	reset:SetText(L["Automatic"])
	reset:SetScript("OnClick", function() CU:ResetTypePrefs(Options:TypeSpec()); Options:LoadTypes() end)
	reset:SetScript("OnEnter", function(b) ShowHelp(b, L["Automatic"], L["Back to what Cheap Upgrades decides from your class, level, training and abilities."]) end)
	reset:SetScript("OnLeave", function() GameTooltip:Hide() end)
	self.typeReset = reset
	return y - ROW
end

-- Can the page be seen? Blizzard's settings leave a page "shown" when their window closes, so IsShown alone kept
-- working the page out at every evaluation. A page that can't say counts as seen.
function Options:TypesVisible()
	local page = self.pages and self.pages.types
	if not page then return false end
	local visible = page.IsVisible and page:IsVisible()
	return visible ~= false
end

function Options:LoadTypes()
	if not self.typeButtons then return end
	local spec = self:TypeSpec()
	if not spec then return end
	local rules, engine = CU.WeaponRules, CU.Engine
	local ctx = engine:Context(spec)
	for _, b in ipairs(self.typeSpecButtons or {}) do
		if b.specKey == spec.key then b:LockHighlight() else b:UnlockHighlight() end
	end
	for _, cb in ipairs(self.typeButtons) do
		local key = cb.typeKey
		local locked = rules.TypeLocked(ctx, key)
		local state = engine.TypeState(ctx, key)
		local text = rules.TypeName(key)
		local help = L["Ticked: may be suggested. Unticked: never suggested - in no list, tooltip, bag mark or chat alert. What you wear is still the item to beat."]
		if locked == "level" then
			local lvl = L["lvl %d"]:format(key == "w6" and 20 or 40)
			text, help = text .. " " .. GREY .. lvl .. "|r", lvl
		elseif locked == "untrained" then
			help = L["You haven't learned to use this type"]
		elseif locked == "pref" then
			help = L["Left out by your two-handed / one-handed weapon setting."]
		elseif state == "off16" or state == "off17" then
			text = text .. " " .. GREY .. "(" .. (state == "off16" and L["Main Hand"] or L["Off Hand"]) .. ")|r"
			help = L["One hand only: your abilities need something else in the other hand. Click to allow both hands."]
		end
		cb.help, cb.locked = help, locked
		cb.typeLabel:SetText(text)
		cb:SetChecked(state ~= "off")
		if cb.SetEnabled then cb:SetEnabled(not locked) end
		if cb.typeLabel.SetTextColor then
			if locked then cb.typeLabel:SetTextColor(0.5, 0.5, 0.5) else cb.typeLabel:SetTextColor(1, 1, 1) end
		end
	end
end

function Options:CreatePanel()
	if self.panel then return self.panel end
	self.checks, self.pages = {}, {}
	local p
	for _, def in ipairs(PAGES) do
		local f = CreateFrame("Frame", def.name and nil or "CheapUpgradesOptions", UIParent)
		f.name = def.name or "Cheap Upgrades"
		f.parent = def.name and "Cheap Upgrades" or nil
		f.pageKey = def.key
		f:Hide()
		f:SetScript("OnShow", function() Options:Load() end)
		self:BuildPage(f, def)
		self.pages[def.key] = f
		p = p or f
	end
	self.panel = p

	-- Blizzard's settings window (Esc > Options > AddOns): the main page, the others under it
	if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
		local cat = Settings.RegisterCanvasLayoutCategory(p, "Cheap Upgrades")
		if Settings.RegisterCanvasLayoutSubcategory then
			for _, def in ipairs(PAGES) do
				if def.name then Settings.RegisterCanvasLayoutSubcategory(cat, self.pages[def.key], def.name) end
			end
		end
		Settings.RegisterAddOnCategory(cat)
		self.category = cat
	elseif InterfaceOptions_AddCategory then
		for _, def in ipairs(PAGES) do InterfaceOptions_AddCategory(self.pages[def.key]) end
		self.legacy = true
	end
	return p
end

-- The "Why these weights" page: the spec picked there (default: your ticked spec, CU:SettingsSpec), or All.
function Options:LoadReasons()
	if not self.reasonsText then return end
	local spec = CU:SettingsSpec()
	-- follows your ticked spec until you pick one here; another ticked spec wins again
	if self.reasonsFollow ~= (spec and spec.key) then self.reasonsFollow = spec and spec.key; self.reasonsPick = nil end
	local pick = self.reasonsPick or (spec and spec.key)
	self.reasonsShown = pick
	local text = CU.Reasons:Text(pick ~= "ALL" and { [pick or "?"] = true } or nil)
	self.reasonsText:SetText(text)
	local h = self.reasonsText.GetStringHeight and self.reasonsText:GetStringHeight()
	if self.reasonsChild and type(h) == "number" then self.reasonsChild:SetHeight(h + 10) end
	for _, b in ipairs(self.reasonButtons or {}) do
		if b.reasonKey == pick then b:LockHighlight() else b:UnlockHighlight() end
	end
end

-- The Performance report page: the /cu status lines, worked out when the page is shown or Update is clicked.
function Options:LoadPerf()
	if not (self.perfBox and CU.PerfLines) then return end
	self.perfText = "Cheap Upgrades " .. table.concat(CU:PerfLines(), "\n")
	self.perfBox:SetText(self.perfText)
end

-- The Settings look row on Display: only while our own window is open (in the game's Options the pages sit in the
-- game's own frame, and the look doesn't apply); ticked: the look in use.
function Options:LoadLook()
	local shown = self.window ~= nil and self.window:IsShown()
	if self.lookLabel then self.lookLabel:SetShown(shown) end
	if self.lookHelp then self.lookHelp:SetShown(shown) end
	local look = CU.db.settingsLook == "forever" and "forever" or "modern"
	for _, rb in ipairs(self.lookButtons or {}) do
		rb:SetShown(shown)
		rb:SetChecked(rb.lookKey == look)
	end
end

function Options:Load()
	if not self.panel then return end
	self:LoadLook()
	if self.pages.perf and self.pages.perf:IsShown() then self:LoadPerf() end
	self:LoadReasons()
	if self:TypesVisible() then self:LoadTypes() end
	for _, cb in ipairs(self.checks) do
		cb:SetChecked(CU.db[cb.key] and true or false)
		if cb.under and cb.SetEnabled then cb:SetEnabled(CU.db[cb.under] and true or false) end -- a part: only with its setting on
	end
	for _, rb in ipairs(self.specButtons or {}) do rb:SetChecked(CU:IsWatched(rb.specKey)) end
	self:LoadBagSpec()
	local spec = CU:SettingsSpec()
	local pref = CU:WeaponPref(spec)
	if self.weaponLabel then self.weaponLabel:SetText(L["Weapons for %s:"]:format(spec and spec.name or "?")) end
	for _, rb in ipairs(self.weaponButtons or {}) do rb:SetChecked(rb.weaponPref == pref) end
	local src = CU.Scanner:ResolveSource()
	for _, sb in ipairs(self.sourceButtons or {}) do sb:SetChecked(src ~= nil and sb.sourceKey == src.key) end
	self.maxBox:SetText(CU.MoneyPlain(CU:GetBudget()))
	self.minBox:SetText(tostring(CU.db.minGainPct or 0))
	if self.vendorBoxes then
		local m, on = CU.db.vendorMargin or 0, CU.db.vendorBack and true or false
		local mf, b = self.vendorMoney, self.vendorBoxes
		local typing = b[1]:HasFocus() or b[2]:HasFocus() or b[3]:HasFocus()
		if mf and not typing and mf:GetAmount() ~= m then
			mf.settingAmount = true
			mf:SetAmount(m)
			mf.settingAmount = false
		elseif not mf and not typing then
			b[1]:SetText(tostring(math.floor(m / 10000)))
			b[2]:SetText(tostring(math.floor(m % 10000 / 100)))
			b[3]:SetText(tostring(m % 100))
		end
		for _, box in ipairs(b) do if box.SetEnabled then box:SetEnabled(on) end end
		if self.vendorLabel.SetTextColor then
			if on then self.vendorLabel:SetTextColor(1, 1, 1) else self.vendorLabel:SetTextColor(0.5, 0.5, 0.5) end
		end
	end
	self:LoadWeights()
end

-- The "weights in use" list, in a fixed order, with where they come from.
local SOURCE_TEXT = {
	["built-in weights"] = L["Built-in weights (simulated for WoW Forever). Type a value to make a profile of your own."],
	["built-in weights, adjusted to your talents"] = L["Built-in weights, adjusted to your talents (* = changed by a talent). Type a value to make a profile of your own."],
	["built-in weights (Old)"] = L["Old built-in weights: the rules of 0.17.8 (Agility and Intellect give level 60's crit at every level, no expertise cap). Choose Current for WoW Forever's rules."],
	["built-in weights (Old), adjusted to your talents"] = L["Old built-in weights, adjusted to your talents: the rules of 0.17.8. Choose Current for WoW Forever's rules."],
	["built-in weights (Pure Sim)"] = L["Pure Sim built-in weights, to try out: the newest simulations (30-second fights, melee in front of the mob, spell penetration and school spell damage simulated; stamina, armor and the levelling value of Intellect, Spirit and MP5 as in Current). Choose Current to go back."],
	["built-in weights (Pure Sim), adjusted to your talents"] = L["Pure Sim built-in weights, adjusted to your talents (* = changed by a talent). Choose Current to go back."],
	["built-in weights (Questing)"] = L["Questing: for tanking less and questing more - damage first. The damage half of the same tank simulations, with a little Stamina and Armor for levelling, as the damage specs. Choose Current for the tank weights."],
	["built-in weights (Questing), adjusted to your talents"] = L["Questing built-in weights (damage first), adjusted to your talents (* = changed by a talent). Choose Current for the tank weights."],
	["built-in weights (Pure Sim: Current table)"] = L["Pure Sim: this spec has no simulation (healers: the simulator can't simulate healing), so these are its Current weights."],
}
-- stats always offered in the editor, so you can give a weight to one the table leaves out
local EDIT_BASE = { "STRENGTH", "AGILITY", "STAMINA", "INTELLECT", "SPIRIT", "ATTACK_POWER", "SPELL_POWER", "HEALING",
	"HIT", "CRIT", "HASTE", "EXPERTISE", "MP5", "ARMOR", "DPS" }
-- one fixed order, so a stat sits in the same place whichever weights are in use
local ORDER = { "STRENGTH", "AGILITY", "STAMINA", "INTELLECT", "SPIRIT",
	"ATTACK_POWER", "MELEE_ATTACK_POWER", "FERAL_ATTACK_POWER", "RANGED_ATTACK_POWER", "SPELL_POWER", "HEALING",
	"HIT", "CRIT", "HASTE", "MELEE_HASTE", "EXPERTISE", "MP5", "HP5", "SPELL_PENETRATION",
	"ARMOR", "DEFENSE", "DODGE", "PARRY", "BLOCK", "BLOCK_VALUE", "HEALTH",
	"DPS", "OFFHAND_DPS", "RANGED_DPS" }
local RANK = {}
for i, stat in ipairs(ORDER) do RANK[stat] = i end
function Options:LoadWeights()
	if not self.weightCells then return end
	local spec = CU:SettingsSpec()
	local w, source, changes = CU:GetWeights(CU:SettingsSpec())
	self.weightsTitle:SetText(L["Weights in use for %s"]:format(spec and spec.name or "?") .. GREY .. "  " .. L["(ticked under Your specs)"] .. "|r")
	local profile = CU.Profiles:Active(spec)
	local model = CU:WeightModel(spec)
	local pawnScale = not profile and source:match('^Pawn scale "(.*)"$')
	local flbName = not profile and source:match('^Forever Leveling BiS "(.*)"$')
	self.profileShown = profile and profile.name or (pawnScale and L["Pawn: %s"]:format(pawnScale)) or flbName
		or (model == "old" and L["Old"] or model == "puresim" and L["Pure Sim"] or model == "questing" and L["Questing"] or L["Current"])
	if self.profileDropdown then
		self.profileDropdown:GenerateMenu() -- shows the chosen one
	elseif self.profileOwn then
		self.profileOwn:Refresh()
	end
	if self.profileButtons then
		for _, k in ipairs({ "delete", "reset" }) do
			local b = self.profileButtons[k]
			if profile then b:Enable() else b:Disable() end
		end
	end
	if profile then
		self.weightsSource:SetText("|cff00ff00" .. L['Your profile "%s"']:format(profile.name) .. "|r"
			.. (profile.model == "pawn" and (" " .. L["(from Pawn: counted the way Pawn counts)"])
				or profile.model == "flb" and (" " .. L["(from Forever Leveling BiS: its values as they are, for the level they were copied at)"]) or "") .. ". "
			.. L["Type values, then press Save (Enter saves one value right away)."])
	else
		self.weightsSource:SetText(SOURCE_TEXT[source] or (pawnScale and L["Pawn's scale \"%s\": Pawn itself says what each item is worth with it (the values below are the scale's). Choose another Pawn scale in the menu above."]:format(pawnScale))
			or (flbName and L["%s: its weights for your level, read from that addon (they change every few levels). Type a value to make a profile of your own."]:format(flbName)) or source)
	end
	local changed = {}
	for _, c in ipairs(changes or {}) do changed[c.stat] = true end
	local list, seen = {}, {}
	for stat, v in pairs(w) do
		if type(v) == "number" and (v ~= 0 or profile) and ShownWeight(stat) then list[#list + 1] = { stat = stat, v = v }; seen[stat] = true end
	end
	-- the rest, to give them a value: what is used without one (0, or worked out from the other stats, X2)
	for _, stat in ipairs(EDIT_BASE) do
		if not seen[stat] then list[#list + 1] = { stat = stat, v = CU.Scoring.WeightOf(w, stat) }; seen[stat] = true end
	end
	if profile and spec then -- the spec's own stats too: a 0 saved before 0.18.6 is a missing key, and must be editable
		for stat in pairs(spec.weights) do
			if not seen[stat] and ShownWeight(stat) then list[#list + 1] = { stat = stat, v = CU.Scoring.WeightOf(w, stat) }; seen[stat] = true end
		end
	end
	-- the fixed order; stats it doesn't name go last, alphabetically
	table.sort(list, function(a, b)
		local ra, rb = RANK[a.stat] or 999, RANK[b.stat] or 999
		if ra ~= rb then return ra < rb end
		return a.stat < b.stat
	end)
	self.weightsShown = list
	local n = WEIGHT_ROWS * WEIGHT_COLS
	local pending = self:PendingValues()
	-- "Saved ..." belongs to the spec and profile it was saved for: another one shown, it goes (it said "Nothing to save:
	-- these are the built-in weights" over a Shadow profile after a Save on Holy's built-in weights; user, 2026-11-21)
	if self.saveNote and self.saveNoteOwner ~= PendingOwner() then self.saveNote:SetText(""); self.saveNoteOwner = nil end
	for i, cell in ipairs(self.weightCells) do
		local e = list[i]
		cell.stat = e and e.stat or nil
		if e then
			cell.name:SetText(CU.Scoring.StatLabel(e.stat) .. (changed[e.stat] and " *" or ""))
			if not cell.value:HasFocus() then
				-- a typed value not saved yet stays, in yellow, until Save (or Enter / Escape)
				local p = pending[e.stat]
				cell.value:SetText(p or ("%.4g"):format(e.v))
				if p then cell.value:SetTextColor(1, 0.82, 0) else cell.value:SetTextColor(1, 1, 1) end
			end
			cell.value:Show()
		else
			cell.name:SetText("")
			cell.value:SetText("")
			cell.value:Hide()
		end
	end
end

-- Without Blizzard's settings window: one window, the pages listed on the left as in Blizzard's (self.tabs: one entry
-- per page). In game 2026-12-07 a row of 7 tab buttons ran under the close button, and Stat weights and Display were
-- cut at the bottom. The list is wide enough for the longest translated page name on one or two lines ("Отчёт о
-- производительности", "Pourquoi ces pondérations").
local SIDE_W, PAGE_W, PAGE_H = 210, 700, 600
local PICKED, NOT_PICKED = { 1, 0.82, 0 }, { 0.85, 0.85, 0.85 }
local WHITE = { 1, 1, 1 }
function Options:ShowPage(key)
	self.shownPage = key
	for k, f in pairs(self.pages) do f:SetShown(k == key) end
	local forever = self.window ~= nil and self.window.look == "forever"
	for _, t in ipairs(self.tabs or {}) do
		local on = t.pageKey == key
		if t.sel then t.sel:SetShown(on and not forever); t.bar:SetShown(on and not forever) end
		if t.hover then t.hover:SetShown(not forever) end
		-- the WoW Forever look: the game's list highlights, its colours (the main entry gold, the pages under it white)
		if t.active then t.active:SetShown(on and forever) end
		if t.hoverAtlas then t.hoverAtlas:SetShown(forever and not on) end
		if t.label and t.label.SetTextColor then
			local c
			if forever then c = (on or t.pageKey ~= "general") and WHITE or PICKED else c = on and PICKED or NOT_PICKED end
			t.label:SetTextColor(unpack(c))
		end
	end
end

-- The look of our own settings window (Display > Settings look): "modern" - dark and flat, a darker strip for the list
-- with a gold line - or "forever": the frame of the game's own settings window (Blizzard's SettingsFrameTemplate: its
-- flat panel background, metal frame with a title and close button place, as Forever's Options window) and its list
-- highlights (Options_List_Active / Options_List_Hover). The frame's title bar and edges take LOOK_TOP / LOOK_EDGE
-- around the same list and pages. Without that template (another client): Modern.
local LOOK_TOP, LOOK_EDGE = 24, 6
function Options:ApplyLook()
	local w = self.window
	if not w then return end
	local forever = CU.db.settingsLook == "forever" and w.art ~= nil
	w.look = forever and "forever" or "modern"
	-- the frame under the list and the pages: its background frame (Bg, FlatPanelBackgroundTemplate) came out at frame
	-- level 10000 in game (test4's in-game check, 2026-12-11), over everything in the window (dim, see-through)
	local lvl = w.GetFrameLevel and w:GetFrameLevel()
	if forever and type(lvl) == "number" then
		w.art:SetFrameLevel(lvl)
		local bg = w.art.Bg
		if type(bg) == "table" and bg.SetFrameLevel then bg:SetFrameLevel(lvl) end
	end
	for _, t in ipairs(w.modernArt) do t:SetShown(not forever) end
	if w.art then w.art:SetShown(forever) end
	w:SetSize(SIDE_W + PAGE_W + (forever and LOOK_EDGE or 0), PAGE_H + (forever and (LOOK_TOP + LOOK_EDGE) or 0))
	w.close:ClearAllPoints()
	if forever then w.close:SetPoint("TOPRIGHT", 0, 3) else w.close:SetPoint("TOPRIGHT", -2, -2) end -- as the game's / ours
	for i, t in ipairs(self.tabs) do
		t:ClearAllPoints()
		t:SetPoint("TOPLEFT", forever and 14 or 8, (forever and -(LOOK_TOP + 14) or -20) - (i - 1) * 30)
	end
	self:PlacePages()
	self:ShowPage(self.shownPage or "general")
end

-- The pages into our own window, right of the list (every time: Blizzard's settings window takes them back when it
-- shows them; with a controller setting on both are used: ours from the minimap icon / /cu options, Blizzard's from
-- Esc > Options > AddOns).
function Options:PlacePages()
	local w = self.window
	local forever = w.look == "forever"
	for _, def in ipairs(PAGES) do
		local f = self.pages[def.key]
		if f:GetParent() ~= w then f:SetParent(w) end
		f:ClearAllPoints()
		f:SetPoint("TOPLEFT", SIDE_W, forever and -LOOK_TOP or 0)
		f:SetPoint("BOTTOMRIGHT", forever and -LOOK_EDGE or 0, forever and LOOK_EDGE or 0)
	end
end

-- The game's Gamepad UI is on (a controller). Blizzard's gamepad focus manager breaks when an addon shows or hides one of
-- Blizzard's panels (player reports 2026-11-27: "[ADDON_ACTION_FORBIDDEN] ... SetPreferredGamepadInteractTarget()" via
-- UIParentPanelManager, and the controller stopped working until /reload; Stanzilla/WoWUIBugs #896). With it on, Cheap
-- Upgrades opens its own settings window and never opens or closes a Blizzard panel itself.
function CU.GamepadOn()
	if C_GamePad and C_GamePad.IsEnabled then
		local ok, on = pcall(C_GamePad.IsEnabled)
		if ok and on then return true end
	end
	if GetCVarBool then
		local ok, on = pcall(GetCVarBool, "GamePadEnable")
		if ok and on then return true end
	end
	return false
end

-- The game's interface is in its gamepad style right now (C_InputInterfaceStyle, as Blizzard's
-- InputUtil.IsGamepadUIEnabled; the style can switch while you play, so it is asked at the moment). Then Blizzard's
-- smart navigation drives the UI: it only reaches Blizzard's own panels and turns the gamepad's mouse cursor off, so a
-- window of ours can't be used with the controller (2026-12-08: the welcome box came back at every login and couldn't
-- be answered or closed with a controller). CU.GamepadOn is the wider rule for what we never touch; this one is only
-- for our own windows. Without the API: false.
function CU.GamepadUI()
	local S = _G.C_InputInterfaceStyle
	local E = _G.Enum and _G.Enum.InputDeviceInterfaceType
	if not (S and S.GetCurrentStyle and E and E.Gamepad ~= nil) then return false end
	local ok, style = pcall(S.GetCurrentStyle)
	return ok and style == E.Gamepad or false
end

-- Where Cheap Upgrades' settings are in Blizzard's settings window, in the client's own words (Game Menu > Options >
-- AddOns > Cheap Upgrades): the one place a controller reaches them.
function CU.SettingsPath()
	return table.concat({ _G.MAINMENU_BUTTON or "Game Menu", _G.GAMEMENU_OPTIONS or "Options",
		_G.SETTINGS_TAB_ADDONS or "AddOns", "Cheap Upgrades" }, " > ")
end

-- Blizzard's dropdown (DropdownButton, WowStyle1DropdownTemplate), or nil: the caller makes its own buttons instead.
-- Never with a controller (player report 2026-12-05, "[ADDON_ACTION_FORBIDDEN] ... SetPreferredGamepadInteractTarget()"
-- after a gamepad click): picking a choice runs our function and the menu closes in the same call, and the Gamepad UI
-- treats that close as a frame hidden (MenuProxy.OnClose -> FrameControlsManager:FrameHidden) from our code, which
-- ends in the protected call. Decided when the frame is made: a controller turned on later needs a /reload.
function CU.NewDropdown(parent)
	if CU.GamepadOn() then return nil end
	local ok, dd = pcall(CreateFrame, "DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
	if ok and dd and dd.SetupMenu then return dd end
	return nil
end

-- Cheap Upgrades' own dropdown, for when Blizzard's can't be used (CU.NewDropdown gives nil: a controller). Plain frames
-- only: Blizzard's menu system is what broke the Gamepad UI; our own frames shown and hidden from our code don't (the
-- settings window itself is one). User 2026-12-07, Gamepad UI on: "Det skal være en drop down menu med weights" (it
-- was < name > arrows). choices() returns { { text, isSel(), pick() }, ... }, as Options:Choices.
local OWN_ROWS, OWN_ROW_H = 14, 20 -- more choices than that: the mouse wheel scrolls the list
local function Border(f, r, g, b, a)
	for _, s in ipairs({ { "TOPLEFT", "TOPRIGHT", "H" }, { "BOTTOMLEFT", "BOTTOMRIGHT", "H" },
		{ "TOPLEFT", "BOTTOMLEFT", "V" }, { "TOPRIGHT", "BOTTOMRIGHT", "V" } }) do
		local t = f:CreateTexture(nil, "BORDER")
		t:SetPoint(s[1])
		t:SetPoint(s[2])
		if s[3] == "H" then t:SetHeight(1) else t:SetWidth(1) end
		t:SetColorTexture(r, g, b, a)
	end
end
function CU.OwnDropdown(parent, width, choices)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(width, 24)
	local bg = b:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0, 0, 0, 0.6)
	Border(b, 1, 0.82, 0, 0.35)
	local hover = b:CreateTexture(nil, "HIGHLIGHT")
	hover:SetAllPoints()
	hover:SetColorTexture(1, 1, 1, 0.06)
	local text = b:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	text:SetPoint("LEFT", 8, 0)
	text:SetPoint("RIGHT", -24, 0)
	text:SetJustifyH("LEFT")
	text:SetWordWrap(false)
	local arrow = b:CreateTexture(nil, "ARTWORK")
	arrow:SetSize(20, 20)
	arrow:SetPoint("RIGHT", -2, 0)
	arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
	b.text = text

	local list = CreateFrame("Frame", nil, b)
	list:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 0, -2)
	list:SetWidth(width)
	list:SetFrameStrata("FULLSCREEN_DIALOG") -- over the settings window and Blizzard's
	list:EnableMouse(true) -- a click between the rows doesn't reach what is under it
	local lbg = list:CreateTexture(nil, "BACKGROUND")
	lbg:SetAllPoints()
	lbg:SetColorTexture(0.06, 0.06, 0.06, 0.97)
	Border(list, 1, 0.82, 0, 0.35)
	list.rows, list.offset = {}, 0
	list:Hide()
	b.list = list
	local function Fill()
		local all = choices()
		local n = math.min(#all, OWN_ROWS)
		list.offset = math.max(0, math.min(list.offset, #all - n))
		for i = 1, n do
			local row = list.rows[i]
			if not row then
				row = CreateFrame("Button", nil, list)
				row:SetSize(width - 8, OWN_ROW_H)
				row:SetPoint("TOPLEFT", 4, -4 - (i - 1) * OWN_ROW_H)
				local hl = row:CreateTexture(nil, "HIGHLIGHT")
				hl:SetAllPoints()
				hl:SetColorTexture(1, 0.82, 0, 0.15)
				row.check = row:CreateTexture(nil, "ARTWORK")
				row.check:SetSize(16, 16)
				row.check:SetPoint("LEFT", 2, 0)
				row.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
				row.text = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
				row.text:SetPoint("LEFT", 22, 0)
				row.text:SetPoint("RIGHT", -4, 0)
				row.text:SetJustifyH("LEFT")
				row.text:SetWordWrap(false)
				row:SetScript("OnClick", function(self)
					local c = self.choice
					list:Hide()
					if c then c.pick() end
				end)
				list.rows[i] = row
			end
			local c = all[i + list.offset]
			row.choice = c
			row.text:SetText(c.text)
			row.check:SetShown(c.isSel() and true or false)
			row:Show()
		end
		for i = n + 1, #list.rows do list.rows[i]:Hide(); list.rows[i].choice = nil end
		list:SetHeight(n * OWN_ROW_H + 8)
	end
	if list.EnableMouseWheel then list:EnableMouseWheel(true) end
	list:SetScript("OnMouseWheel", function(self, delta) self.offset = self.offset - delta; Fill() end)
	-- a click anywhere else closes it (GLOBAL_MOUSE_DOWN; pcall: a client without the event keeps it open until a pick)
	list:SetScript("OnShow", function(self) pcall(self.RegisterEvent, self, "GLOBAL_MOUSE_DOWN") end)
	list:SetScript("OnHide", function(self) pcall(self.UnregisterEvent, self, "GLOBAL_MOUSE_DOWN") end)
	list:SetScript("OnEvent", function(self)
		if not (self:IsMouseOver() or b:IsMouseOver()) then self:Hide() end
	end)
	b:SetScript("OnClick", function()
		if list:IsShown() then list:Hide() else list.offset = 0; Fill(); list:Show() end
	end)
	b:SetScript("OnHide", function() list:Hide() end) -- the page or window closes: the list too
	-- the choice in use on the button (and in the list, if it is open)
	function b:Refresh()
		local shown = "?"
		for _, c in ipairs(choices()) do if c.isSel() then shown = c.text end end
		text:SetText(shown)
		if list:IsShown() then Fill() end
	end
	return b
end

-- Closing the settings opened from Cheap Upgrades (minimap icon, /cu options) must not leave the game menu open when it
-- wasn't before (UI check 2026-11-21: after the minimap icon, closing the settings showed the Game Menu).
local function GuardGameMenu()
	local menu, panel = _G.GameMenuFrame, _G.SettingsPanel
	if not (menu and panel and panel.HookScript) then return end
	Options.menuWasShown = menu:IsShown()
	if Options.menuGuard then return end
	Options.menuGuard = true
	panel:HookScript("OnHide", function()
		if Options.openedByUs and not Options.menuWasShown then
			Options.openedByUs = nil
			CU.After(0, function()
				-- never with a controller: HideUIPanel from addon code is what broke the Gamepad UI
				if CU.GamepadOn() then return end
				if _G.GameMenuFrame and _G.GameMenuFrame:IsShown() and not (InCombatLockdown and InCombatLockdown()) then
					if HideUIPanel then HideUIPanel(_G.GameMenuFrame) else _G.GameMenuFrame:Hide() end
				end
			end)
		end
	end)
end

function Options:Open()
	local p = self:CreatePanel()
	-- the Gamepad UI right now: our own window can't be used with the controller and Blizzard's isn't opened from addon
	-- code (below), so say where the settings are (2026-12-08). Mouse and keyboard: as before.
	if CU.GamepadUI() then
		CU:Print(L["With a controller, Cheap Upgrades' settings are under %s."]:format(CU.SettingsPath()))
		return
	end
	-- a controller on (CU.GamepadOn) in the mouse and keyboard style: Blizzard's settings window is left alone, our own
	-- window below instead (Esc > Options > AddOns > Cheap Upgrades still has the same settings)
	if not CU.GamepadOn() then
		self.openedByUs = true
		pcall(GuardGameMenu)
		if self.category and Settings and Settings.OpenToCategory then
			local id = self.category.GetID and self.category:GetID() or self.category.ID
			if pcall(Settings.OpenToCategory, id) then return end
		elseif self.legacy and InterfaceOptionsFrame_OpenToCategory then
			InterfaceOptionsFrame_OpenToCategory(p)
			InterfaceOptionsFrame_OpenToCategory(p) -- the first call only opens the window
			return
		end
	end
	if not self.window then
		local w = CreateFrame("Frame", "CheapUpgradesOptionsWindow", UIParent)
		w:SetSize(SIDE_W + PAGE_W, PAGE_H)
		w.sideWidth, w.pageWidth, w.pageHeight = SIDE_W, PAGE_W, PAGE_H
		w:SetPoint("CENTER")
		w:SetFrameStrata("DIALOG")
		w:EnableMouse(true)
		w:SetMovable(true)
		w:RegisterForDrag("LeftButton")
		w:SetScript("OnDragStart", w.StartMoving)
		w:SetScript("OnDragStop", w.StopMovingOrSizing)
		local bg = w:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(0.05, 0.05, 0.05, 0.95)
		-- the WoW Forever look (Options:ApplyLook): the game's settings frame; its own close button is hidden (ours
		-- closes the window, moved to the game's place)
		local ok, art = pcall(CreateFrame, "Frame", nil, w, "SettingsFrameTemplate")
		if ok and art then
			art:SetAllPoints()
			local lvl = w:GetFrameLevel()
			if type(lvl) == "number" then art:SetFrameLevel(lvl) end -- under the list and pages (they sit one above)
			art:Hide()
			if type(art.ClosePanelButton) == "table" then art.ClosePanelButton:Hide() end
			local title = type(art.NineSlice) == "table" and art.NineSlice.Text
			if type(title) == "table" and title.SetText then title:SetText("Cheap Upgrades") end
			w.art = art
		end
		local close = CreateFrame("Button", nil, w, "UIPanelCloseButton")
		w.close = close
		close:SetPoint("TOPRIGHT", -2, -2)
		local level = w:GetFrameLevel()
		if type(level) == "number" then close:SetFrameLevel(level + 10) end -- above the pages, which reach the top right corner
		tinsert(UISpecialFrames, "CheapUpgradesOptionsWindow")
		-- the list: a darker strip with a line along its edge; the page shown is marked (gold bar and text)
		local side = w:CreateTexture(nil, "BACKGROUND", nil, 1)
		side:SetPoint("TOPLEFT")
		side:SetPoint("BOTTOMLEFT")
		side:SetWidth(SIDE_W)
		side:SetColorTexture(0, 0, 0, 0.45)
		local edge = w:CreateTexture(nil, "ARTWORK")
		edge:SetPoint("TOPLEFT", SIDE_W - 1, -10)
		edge:SetPoint("BOTTOMLEFT", SIDE_W - 1, 10)
		edge:SetWidth(1)
		edge:SetColorTexture(1, 0.82, 0, 0.25)
		w.modernArt = { bg, side, edge }
		self.tabs = {}
		local y = -20
		for _, def in ipairs(PAGES) do
			local t = CreateFrame("Button", nil, w)
			t:SetSize(SIDE_W - 16, 28)
			t:SetPoint("TOPLEFT", 8, y)
			local sel = t:CreateTexture(nil, "BACKGROUND")
			sel:SetAllPoints()
			sel:SetColorTexture(1, 0.82, 0, 0.12)
			sel:Hide()
			local bar = t:CreateTexture(nil, "ARTWORK")
			bar:SetPoint("TOPLEFT")
			bar:SetPoint("BOTTOMLEFT")
			bar:SetWidth(3)
			bar:SetColorTexture(1, 0.82, 0, 0.9)
			bar:Hide()
			local hover = t:CreateTexture(nil, "HIGHLIGHT")
			hover:SetAllPoints()
			hover:SetColorTexture(1, 1, 1, 0.07)
			-- the WoW Forever look: the game's list highlights (picked, and under the mouse)
			local active = t:CreateTexture(nil, "BACKGROUND")
			active:SetAllPoints()
			active:SetAtlas("Options_List_Active")
			active:Hide()
			local hoverAtlas = t:CreateTexture(nil, "HIGHLIGHT")
			hoverAtlas:SetAllPoints()
			hoverAtlas:SetAtlas("Options_List_Hover")
			hoverAtlas:Hide()
			local label = t:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
			label:SetPoint("LEFT", 12, 0)
			label:SetPoint("RIGHT", -4, 0)
			label:SetJustifyH("LEFT")
			label:SetWordWrap(true) -- a long name takes two lines
			label:SetText(def.name or _G.GENERAL or "General") -- the main page: the game's own word, in your language
			t.label, t.sel, t.bar, t.hover, t.active, t.hoverAtlas, t.pageKey = label, sel, bar, hover, active, hoverAtlas, def.key
			t:SetScript("OnClick", function() Options:ShowPage(def.key) end)
			self.tabs[#self.tabs + 1] = t
			y = y - 30
		end
		self.window = w
	end
	self.shownPage = "general"
	self:ApplyLook() -- the look, the pages into this window and the main page marked
	self.window:Show()
	self:ShowPage("general")
	self:LoadLook()
end

---------------------------------------------------------------------------
-- First time on a character: which spec do you play?
---------------------------------------------------------------------------
-- keys: one spec key or a list of them. The first (in the class's order) becomes the spec in use;
-- all of them are followed (drops, quest rewards, bags and tooltips are checked for each).
function Options:ChooseSpec(keys)
	if type(keys) == "string" then keys = { keys } end
	local want, chosen = {}, {}
	for _, k in ipairs(keys or {}) do want[k] = true end
	for _, spec in ipairs(CU.Scoring.SPECS[CU:GetClass()] or {}) do
		if want[spec.key] then chosen[#chosen + 1] = spec end
	end
	if #chosen == 0 then return false end
	CU.chardb.spec = chosen[1].key
	CU.chardb.watchSpecs = {}
	local names = {}
	for _, spec in ipairs(chosen) do CU.chardb.watchSpecs[spec.key] = true; names[#names + 1] = spec.name end
	CU.chardb.specAsked = true
	if self.specAsk then self.specAsk:Hide() end
	CU:Print(L["Looking for upgrades for %s. You can always change this in Settings > Cheap Upgrades (left-click the minimap icon)."]:format(table.concat(names, L[" and "])))
	CU:Evaluate()
	self:Load()
	return true
end

function Options:AskSpec()
	local specs = CU.Scoring.SPECS[CU:GetClass()] or {}
	if #specs == 0 then return end
	if not self.specAsk then
		local W = 560
		local f = CreateFrame("Frame", "CheapUpgradesSpecAsk", UIParent)
		f:SetSize(W, 200)
		f:SetPoint("CENTER", 0, 120)
		f:SetFrameStrata("DIALOG")
		f:EnableMouse(true)
		f.isSpecAsk = true
		local bg = f:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(0.05, 0.05, 0.05, 0.95)
		local edge = f:CreateTexture(nil, "BORDER")
		edge:SetColorTexture(1, 0.82, 0, 0.5)
		edge:SetHeight(2)
		edge:SetPoint("TOPLEFT")
		edge:SetPoint("TOPRIGHT")
		local logo = f:CreateTexture(nil, "ARTWORK")
		logo:SetSize(28, 28)
		logo:SetPoint("TOPLEFT", 14, -12)
		logo:SetTexture(LOGO)
		local title = f:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
		title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
		title:SetText(L["Welcome to Cheap Upgrades"])
		local q = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		q:SetPoint("TOPLEFT", 16, -52)
		q:SetPoint("RIGHT", f, "RIGHT", -16, 0)
		q:SetJustifyH("LEFT")
		q:SetText(L["Which spec do you play on this character? Tick one, or more if you are not sure yet."])
		self.specAskButtons = {}
		local done
		local function Ticked()
			local keys = {}
			for _, cb in ipairs(self.specAskButtons) do if cb:GetChecked() then keys[#keys + 1] = cb.specKey end end
			return keys
		end
		local function UpdateDone() if #Ticked() > 0 then done:Enable() else done:Disable() end end
		-- spaced by the names' width (longer in some languages), then centred; the box grows if needed
		local x, placed = 0, {}
		for _, spec in ipairs(specs) do
			local cb = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
			cb:SetSize(26, 26)
			local label = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
			label:SetPoint("LEFT", cb, "RIGHT", 2, 1)
			label:SetText(spec.name)
			cb.specKey = spec.key
			cb:SetScript("OnClick", UpdateDone)
			self.specAskButtons[#self.specAskButtons + 1] = cb
			placed[#placed + 1] = { cb = cb, x = x }
			-- spaced by each name's own width (a fixed 128 left a wide gap after short names like Survival)
			local lw = label.GetStringWidth and label:GetStringWidth()
			x = x + ((type(lw) == "number" and lw > 0) and (lw + 48) or 128)
		end
		W = math.max(W, x + 24)
		f:SetWidth(W)
		for _, p in ipairs(placed) do p.cb:SetPoint("TOPLEFT", (W - x + 8) / 2 + p.x, -86) end
		done = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		done:SetSize(90, 22)
		done:SetPoint("BOTTOMRIGHT", -108, 10)
		done:SetText(L["Done"])
		done:SetScript("OnClick", function()
			-- with Pawn installed: whose stat weights (the setting is for all your characters)
			if self.weightsRow:IsShown() then
				CU.db.usePawn = self.weightsPawn:GetChecked() and true or false
				if CU.db.usePawn then CU:SafeCall(CU.Engine.NotePawnLinks) end
				CU:Print(CU.db.usePawn and L["Using Pawn's stat weights (Settings > Cheap Upgrades > Stat weights to change it)."]
					or L["Using Cheap Upgrades' own stat weights, which follow your talents (Settings > Cheap Upgrades > Stat weights to change it)."])
			end
			Options:ChooseSpec(Ticked())
		end)
		self.specAskDone, self.specAskUpdate = done, UpdateDone
		-- Pawn installed: choose Cheap Upgrades' own weights or Pawn's (one or the other)
		local row = CreateFrame("Frame", nil, f)
		row:SetPoint("TOPLEFT", 0, -118)
		row:SetSize(W, 30)
		local wl = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		wl:SetPoint("TOPLEFT", 16, -6)
		wl:SetText(L["Stat weights:"])
		local function Radio(text, x)
			local cb = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
			cb:SetSize(26, 26)
			cb:SetPoint("TOPLEFT", x, 0)
			local label = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
			label:SetPoint("LEFT", cb, "RIGHT", 2, 1)
			label:SetText(text)
			return cb, label
		end
		local wlw = wl.GetStringWidth and wl:GetStringWidth()
		local ox = math.max(110, (type(wlw) == "number" and wlw or 0) + 30)
		local own, ownLabel = Radio(L["Cheap Upgrades' own (follow your talents)"], ox)
		local olw = ownLabel.GetStringWidth and ownLabel:GetStringWidth()
		local pawn = Radio(L["Pawn's"], ox + math.max(300, (type(olw) == "number" and olw or 0) + 60))
		own:SetScript("OnClick", function() own:SetChecked(true) pawn:SetChecked(false) end)
		pawn:SetScript("OnClick", function() pawn:SetChecked(true) own:SetChecked(false) end)
		own.isWeightsOwn, pawn.isWeightsPawn = true, true
		self.weightsRow, self.weightsOwn, self.weightsPawn = row, own, pawn
		local note = f:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
		note:SetPoint("BOTTOMLEFT", 16, 40)
		note:SetPoint("RIGHT", f, "RIGHT", -16, 0)
		note:SetJustifyH("LEFT")
		note:SetText(L["You can always change this in Settings > Cheap Upgrades (left-click the minimap icon), and the auction house tab has its own spec buttons."])
		f.note = note
		local later = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		later:SetSize(90, 22)
		later:SetPoint("BOTTOMRIGHT", -12, 10)
		later:SetText(L["Not now"])
		later:SetScript("OnClick", function() f:Hide() end) -- asked again next time you log in
		self.specAskLater = later
		tinsert(UISpecialFrames, "CheapUpgradesSpecAsk")
		self.specAsk = f
	end
	-- ticked: the specs you follow now (none the very first time)
	for _, cb in ipairs(self.specAskButtons) do
		cb:SetChecked(CU.chardb.specAsked and CU:IsWatched(cb.specKey) or false)
	end
	self.specAskUpdate()
	-- the weights choice only when Pawn is installed; it shows the current setting
	local hasPawn = (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Pawn")) or (CU.PawnLink and CU.PawnLink.Ready())
	self.weightsRow:SetShown(hasPawn and true or false)
	self.weightsPawn:SetChecked(CU.db.usePawn and true or false)
	self.weightsOwn:SetChecked(not CU.db.usePawn)
	self.specAsk:SetHeight(hasPawn and 236 or 200)
	self.specAsk:Show()
end

-- At login: ask once per character. A character that already chose a spec is not asked.
function Options:MaybeAskSpec()
	if CU.chardb.specAsked then return end
	if CU.chardb.spec then CU.chardb.specAsked = true return end
	-- the Gamepad UI right now: the box can't be answered or closed with the controller and came back at every login
	-- (2026-12-08). One chat line instead, once per character: the spec in use and where to change it. /cu welcome still
	-- shows the box.
	if CU.GamepadUI() then
		if #(CU.Scoring.SPECS[CU:GetClass()] or {}) == 0 then return end
		local names = {}
		for _, spec in ipairs(CU:GetWatchedSpecs()) do names[#names + 1] = spec.name end
		CU.chardb.specAsked = true
		CU:Print(L["Welcome to Cheap Upgrades! It looks for upgrades for %s. To pick other specs with a controller: %s."]
			:format(table.concat(names, L[" and "]), CU.SettingsPath()))
		return
	end
	self:AskSpec()
end

---------------------------------------------------------------------------
-- Minimap icon
---------------------------------------------------------------------------
local function Tooltip(owner)
	GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
	GameTooltip:AddLine("Cheap Upgrades")
	GameTooltip:AddLine(L["|cffffd100Left-click|r for settings"], 1, 1, 1)
	GameTooltip:AddLine(L["|cffffd100Right-click|r to open the window"], 1, 1, 1)
	if owner.isMinimap then GameTooltip:AddLine(L["|cffffd100Drag|r to move this icon"], 1, 1, 1) end
	GameTooltip:Show()
end

local function OnClick(button)
	if button == "RightButton" then CU:ToggleUI() else Options:Open() end
end

local function PlaceIcon(b)
	local angle = math.rad(CU.db.minimapAngle or 215)
	local r = (Minimap:GetWidth() / 2) + 5
	b:ClearAllPoints()
	b:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

function Options:CreateMinimapIcon()
	if self.icon or not Minimap then return self.icon end
	local b = CreateFrame("Button", "CheapUpgradesMinimapButton", Minimap)
	b:SetSize(31, 31)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(8)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	local icon = b:CreateTexture(nil, "BACKGROUND")
	-- the middle of MiniMap-TrackingBorder's ring at 53 px from the top left, which isn't the button's middle; a
	-- little larger than its hole (about 22 px), so its edge lies under the ring
	icon:SetSize(24, 24)
	icon:SetPoint("CENTER", b, "TOPLEFT", 16.8, -16.3)
	icon:SetTexture(MINIMAP_ICON)
	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	b.isMinimap = true
	b:SetScript("OnClick", function(_, button) OnClick(button) end)
	b:SetScript("OnEnter", Tooltip)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b:SetScript("OnDragStart", function(self)
		self:SetScript("OnUpdate", function()
			local mx, my = Minimap:GetCenter()
			local scale = Minimap:GetEffectiveScale()
			local cx, cy = GetCursorPosition()
			CU.db.minimapAngle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
			PlaceIcon(self)
		end)
	end)
	b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	self.icon = b
	PlaceIcon(b)
	return b
end

function Options:UpdateMinimap()
	if CU.db.minimapIcon then
		local b = self:CreateMinimapIcon()
		if b then PlaceIcon(b); b:Show() end
	elseif self.icon then
		self.icon:Hide()
	end
end

-- The addon menu next to the minimap (the TOC's AddonCompartmentFunc points here).
function CheapUpgrades_OnAddonCompartmentClick(_, button) OnClick(button) end
function CheapUpgrades_OnAddonCompartmentEnter(_, frame) Tooltip(frame) end
function CheapUpgrades_OnAddonCompartmentLeave() GameTooltip:Hide() end

---------------------------------------------------------------------------
-- Selling grey items at vendors
---------------------------------------------------------------------------
local GetLink = (C_Container and C_Container.GetContainerItemLink) or GetContainerItemLink
local NumSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
local UseItem = (C_Container and C_Container.UseContainerItem) or UseContainerItem

local function Count(bag, slot)
	if C_Container and C_Container.GetContainerItemInfo then
		local info = C_Container.GetContainerItemInfo(bag, slot)
		return info and info.stackCount or 1, info and info.isLocked
	end
	local _, count, locked = GetContainerItemInfo(bag, slot)
	return count or 1, locked
end

-- Sells every grey item in your bags. Returns how many and for how much.
function Options:SellJunk()
	if not self.merchantOpen then CU:Print(L["Open a vendor first."]) return 0, 0 end
	local n, total = 0, 0
	for bag = 0, 4 do
		for slot = 1, (NumSlots and NumSlots(bag)) or 0 do
			local link = GetLink(bag, slot)
			if link then
				local _, _, quality, _, _, _, _, _, _, _, price = CU.Engine.GetItemInfo(link)
				local count, locked = Count(bag, slot)
				if quality == 0 and price and price > 0 and not locked then
					UseItem(bag, slot)
					n, total = n + 1, total + price * count
				end
			end
		end
	end
	if n > 0 then CU:Print((n == 1 and L["Sold %d grey item for %s."] or L["Sold %d grey items for %s."]):format(n, CU.Money(total))) end
	return n, total
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("MERCHANT_SHOW")
ev:RegisterEvent("MERCHANT_CLOSED")
ev:SetScript("OnEvent", function(cuFrame, event)
	CU.CountEvent(event, cuFrame)
	if event == "PLAYER_LOGIN" then
		CU:SafeCall(Options.CreatePanel, Options)
		CU:SafeCall(Options.UpdateMinimap, Options)
	elseif event == "MERCHANT_SHOW" then
		Options.merchantOpen = true
		if CU.db.autoJunk then CU.After(0.2, function() CU:SafeCall(Options.SellJunk, Options) end) end
	elseif event == "MERCHANT_CLOSED" then
		Options.merchantOpen = false
	end
end)
