-- Core.lua: settings, live evaluation, events and slash commands.
local ADDON, CU = ...
CheapUpgrades = CU
local L = CU.L
local function OnOff(v) return v and L["on"] or L["off"] end

local Scoring = CU.Scoring
local Engine = CU.Engine

local DEFAULTS = {
	maxPrice = 50 * 10000,  -- only used when autoBudget is off
	autoBudget = false,     -- old "follow level" setting (removed); turned into a fixed max price at login
	minGainPct = 2,
	richMode = false,
	vendorBack = false,     -- per-gold ranking uses price minus vendor price, and vendorMargin limits it (Engine.WithinLimits)
	showVendorNet = true,   -- tooltip in the AH tab: always show the price after selling it to a vendor (on by default, user 2026-11-19)
	vendorMargin = 0,       -- copper: with vendorBack on, pay at most this much above the vendor price (separate from maxPrice)
	talentWeights = true,
	procValue = true,       -- count the average of weapon procs and Use: effects (ProcData)
	strictArmor = true,
	useOtherScans = true,   -- read scans made by other addons automatically
	scanSource = "auto",    -- auto | auctionator | self
	tooltip = true,         -- price history + upgrade info on item tooltips
	tooltipPrice = true,    -- its parts (user, 2026-11-22): the lowest AH price line,
	tooltipUpgrades = true, -- the upgrade size per spec,
	tooltipNotes = true,    -- and the notes on why an item isn't suggested (Equipped, can't use, ...)
	upgradesTab = true,     -- the Upgrades tab in the auction house (user 2026-11-25: can be turned off like the Alts tab)
	standouts = true,       -- mark the best balance of upgrade and price among the slots' picks (user 2026-11-27)
	altsTab = true,         -- the Alts tab (user 2026-11-23: can be turned off; off = no tab, nothing saved for it)
	bagBadges = true,       -- "+23%" on bag slots holding an upgrade
	bagAlerts = true,       -- chat line when new gear in your bags is an upgrade
	questRewards = true,    -- badges + chat line for the best quest reward
	autoJunk = false,       -- sell grey items automatically at vendors
	usePawn = false,        -- use Pawn's scale for the spec when Pawn is installed (off: the built-in weights)
	useFLB = false,         -- use Forever Leveling BiS's weights when it is installed (FLBLink.lua; Pawn's or these)
	minimapIcon = true,
	minimapAngle = 215,
	settingsLook = "modern", -- our own settings window: "modern" (dark and flat) or "forever" (the game's settings frame)
	lastScan = 0,
}

function CU:Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cff00ccffCheap Upgrades:|r " .. tostring(msg))
end

-- Compact price without depending on Blizzard's money functions: "12g 50s", "75s", "40c"
-- Money with the game's coin icons, like its own tooltips: "4 [gold] 25 [silver]".
-- Built by hand: GetCoinTextureString failed silently on Forever. Gold amounts leave out copper.
local GOLD = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
local SILVER = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t"
local COPPER = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t"
CU.GOLD_ICON = GOLD
CU.SILVER_ICON = SILVER
CU.COPPER_ICON = COPPER
-- A no-break space between gold and silver, so a price never wraps in the middle (UI check 2026-11-21: "(1" / "50s)")
local NBSP = "\194\160"
function CU.Money(c)
	c = math.floor(c or 0)
	local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
	if g > 0 then return s > 0 and (g .. GOLD .. NBSP .. s .. SILVER) or (g .. GOLD) end
	if s > 0 then return k > 0 and (s .. SILVER .. NBSP .. k .. COPPER) or (s .. SILVER) end
	return k .. COPPER
end

-- Runs fn and prints any error in chat instead of failing silently.
-- Runs fn and reports an error in chat - each different error only once per session, so an error in
-- something that runs often (a tooltip, a bag update) can't flood the chat.
local reported = {}
function CU:SafeCall(fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then
		local msg = tostring(err)
		if CU.Count then CU.Count("errors") end
		CU.lastError = msg -- /cu status
		if not reported[msg] then
			reported[msg] = true
			self:Print("|cffff4040" .. L["Error:"] .. "|r " .. msg)
		end
	end
	return ok
end

function CU.AgeText(seconds)
	seconds = math.max(0, seconds or 0)
	if seconds < 90 then return L["just now"] end
	if seconds < 3600 then return L["%d min ago"]:format(math.floor(seconds / 60)) end
	if seconds < 86400 then return L["%d h ago"]:format(math.floor(seconds / 3600)) end
	return L["%d days ago"]:format(math.floor(seconds / 86400))
end

---------------------------------------------------------------------------
-- Spec and weights (per character)
---------------------------------------------------------------------------
function CU:GetClass()
	local _, class = UnitClass("player")
	return class
end

-- The level the addon works with. TEST ONLY: /cu testlevel <n> acts as another level until /reload (to try
-- the suggestions of a higher level on a new character). Remove the command before a release.
function CU.PlayerLevel()
	return CU.testLevel or UnitLevel("player")
end

-- Whether you can dual wield. TEST ONLY: with /cu testlevel on, warriors, rogues and hunters count as able to
-- (a new character can't yet, so weapon pairs of two one-handers can be tried). Remove with the command.
local DUAL_WIELD_CLASS = { WARRIOR = true, ROGUE = true, HUNTER = true }
function CU.CanDualWield()
	if CU.testLevel and DUAL_WIELD_CLASS[CU:GetClass()] then return true end
	return (CanDualWield and CanDualWield()) or false
end

-- Which weapons to suggest for a spec: "both" (default), "2h" (only two-handed) or "1h" (only one-handed, with
-- off-hand items). Per character and spec (a warrior can want two-handers as Arms and one-handers as Fury).
function CU:WeaponPref(spec)
	spec = spec or self:GetSpec()
	local t = self.chardb and self.chardb.weaponPref
	return (spec and t and t[spec.key]) or "both"
end

function CU:SetWeaponPref(value, spec)
	spec = spec or self:GetSpec()
	if not spec then return end
	if value ~= "1h" and value ~= "2h" then value = nil end -- "both" is the default, not stored
	self.chardb.weaponPref = self.chardb.weaponPref or {}
	self.chardb.weaponPref[spec.key] = value
	self:Evaluate()
end

function CU:GetSpec()
	return Scoring.GetSpec(self:GetClass(), self.chardb.spec)
end

-- Your own weights: the profile this character uses for the spec (see Profiles.lua), or nil.
function CU:GetCustomWeights(spec)
	spec = spec or self:GetSpec()
	if self.chardb.custom then self.Profiles:Migrate() end
	local p = spec and self.Profiles:Active(spec)
	return p and p.weights, p
end

-- Weights for the chosen spec, and where they come from: an imported Pawn string, the live Pawn
-- scale (when Pawn is installed and allowed), otherwise the built-in weights.
-- Pawn and imported weights know nothing of forms: a Cat or Bear spec still counts no weapon procs.
-- A profile's or Pawn's weights as the scoring needs them: the form flag, and the level rules' hidden keys
-- (Scoring.AddLevelKeys), on a copy. class: the weights' class (default yours).
-- schools: Profiles.SchoolFactor of the profile (nil: school weights as stored).
local function WithSpecFlags(spec, w, class, schools)
	if type(w) ~= "table" then return w end
	local copy = {}
	for k, v in pairs(w) do copy[k] = v end
	if spec and spec.noWeaponProcs then copy.NO_WEAPON_PROCS = 1 end
	-- a spec whose own table lives on Strength or Agility keeps the melee rules (hit cap, IsCasterSpec) whatever
	-- Strength the profile gives (bug review 2026-12-05)
	if spec and spec.weights and spec.weights.MELEE_MAIN then copy.MELEE_MAIN = 1 end
	-- the spec's own table decided what it is (Scoring.IsCasterSpec, HitCap), whatever size the profile's weights are
	if spec and spec.weights and spec.weights.FROM_SPEC then copy.FROM_SPEC = 1 end
	-- (player report 2026-12-03: spell power at 0 on an Arcane mage profile, spell damage items still suggested)
	-- School spell damage ("+X Frost Spell Damage") is a share of spell power. A profile copies the school weights,
	-- which the weights list doesn't show, so they follow the profile's spell power (Profiles.SchoolFactor): spell
	-- power at 0 = no school damage; unchanged spell power = unchanged.
	if schools then
		for k, v in pairs(copy) do
			if type(v) == "number" and k:find("_DAMAGE_DONE$") then copy[k] = v * schools end
		end
	end
	-- a spec that casts stays a caster whatever its spell power weight (spell hit, crit and haste, the spell hit
	-- cap, Intellect's crit): Scoring Caster / IsCasterSpec
	if spec and spec.weights and Scoring.IsCasterSpec(spec.weights) then copy.CASTER = 1 end
	return Scoring.AddLevelKeys(copy, class or CU:GetClass(), spec and spec.key)
end

-- Pawn's scale or a profile from Pawn: counted the way Pawn counts (Scoring.PawnRules), no Cheap Upgrades rules on top.
-- scale: the Pawn scale whose values Pawn itself gives each item (PawnLink.ItemValue); nil for an imported Pawn string.
local function PawnWeights(w, scale)
	local out = Scoring.PawnRules(w)
	if scale then Scoring.PawnScaleOf[out] = scale end
	return out
end

-- Forever Leveling BiS's weights (FLBLink.lua) or a profile copied from them: the spec's flags (WithSpecFlags) and its
-- own rules (FLB_MODEL: no level rules, its hit caps at 60). memo: FLB's own weights (FLBLink keeps the same table
-- until FLB changes them), so the same table comes back; never for a profile, whose values you edit.
local flbMade = setmetatable({}, { __mode = "k" })
local function FLBWeights(spec, w, class, schools, memo)
	if type(w) ~= "table" then return w end
	if memo and flbMade[w] then return flbMade[w] end
	local out = WithSpecFlags(spec, w, class, schools)
	out.FLB_MODEL = 1
	if memo then flbMade[w] = out end
	return out
end
-- Forever Leveling BiS chosen and installed, for a spec of yours (mine) or an alt's: its weights, their name, the
-- source text; nil when FLB isn't there or has none for the spec.
function CU:FLBWeights(spec, class, level, mine)
	if not (spec and self.db and self.db.useFLB == true and CU.FLBLink) then return nil end
	local ok, w, label, info = pcall(CU.FLBLink.Weights, class, spec.key, level, mine)
	if not (ok and w) then return nil end
	return FLBWeights(spec, w, class, nil, true), label, info
end

-- The Pawn scale you chose for a spec under Stat weights (nil: the default, PawnLink.ChooseScale).
function CU:PawnScaleChoice(specKey)
	return self.chardb and self.chardb.pawnScale and self.chardb.pawnScale[specKey]
end
function CU:SetPawnScale(specKey, name)
	self.chardb.pawnScale = self.chardb.pawnScale or {}
	self.chardb.pawnScale[specKey] = name
	if self.Profiles then self.Profiles:SetActive(specKey, nil) end
end
-- Pawn chosen and installed: true when Pawn's scale is what the spec uses (no profile of your own in front of it)
function CU:PawnInUse(spec)
	spec = spec or self:GetSpec()
	if not (spec and self.db.usePawn == true and CU.PawnLink and CU.PawnLink.Ready()) then return false end
	if self.Profiles and self.Profiles:Active(spec) then return false end
	return CU.PawnLink.Weights(self:GetClass(), spec.key, select(3, UnitClass("player")), self:PawnScaleChoice(spec.key)) ~= nil
end

function CU:GetWeights(spec)
	if self.chardb.weights then -- old format (before specs): move to the chosen spec
		local spec = self:GetSpec()
		if spec then
			self.chardb.custom = self.chardb.custom or {}
			self.chardb.custom[spec.key] = self.chardb.weights
		end
		self.chardb.weights = nil
	end
	spec = spec or self:GetSpec()
	local custom, profile = self:GetCustomWeights(spec)
	if custom then
		if profile.model == "pawn" then return PawnWeights(custom), ('your profile "%s"'):format(profile.name) end
		if profile.model == "flb" then
			return FLBWeights(spec, custom, nil, self.Profiles.SchoolFactor(profile)), ('your profile "%s"'):format(profile.name)
		end
		return WithSpecFlags(spec, custom, nil, self.Profiles.SchoolFactor(profile)), ('your profile "%s"'):format(profile.name)
	end
	-- Pawn chosen and installed: Pawn's own scale for this spec, counted the Pawn way
	if spec and self.db.usePawn == true and CU.PawnLink then
		local w, label, scale = CU.PawnLink.Weights(self:GetClass(), spec.key, select(3, UnitClass("player")), self:PawnScaleChoice(spec.key))
		if w then return PawnWeights(w, scale), "Pawn scale \"" .. label .. "\"" end
	end
	-- Forever Leveling BiS chosen and installed: its weights for this spec at your level, counted its way
	local fw, flabel = self:FLBWeights(spec, self:GetClass(), CU.PlayerLevel(), true)
	if fw then return fw, "Forever Leveling BiS \"" .. flabel .. "\"" end
	-- built-in weights of a simulated spec follow your talents (see Talents.lua)
	local model = self:WeightModel(spec)
	local old = model == "old"
	-- Pure Sim: its table in the spec's place (Scoring.PureSimSpec); a spec without one (healers) keeps its Current table
	local pureSpec = model == "puresim" and spec and Scoring.PureSimSpec(self:GetClass(), spec)
	-- Questing (tanks only, QuestingData.lua): its table in the spec's place, the same way
	local questSpec = model == "questing" and spec and Scoring.QuestingSpec(self:GetClass(), spec)
	local useSpec = pureSpec or questSpec or spec
	local tag = pureSpec and " (Pure Sim)" or questSpec and " (Questing)" or ""
	local adjusted, changes
	if CU.Talents then adjusted, changes = CU.Talents:Weights(useSpec) end
	if adjusted and changes and #changes > 0 then
		if old then return Scoring.OldRules(adjusted), "built-in weights (Old), adjusted to your talents", changes end
		return adjusted, "built-in weights" .. tag .. ", adjusted to your talents", changes
	end
	-- the table at your level (the levelling model's Intellect, Spirit and MP5 below 60)
	local w = (useSpec and Scoring.WeightsAtLevel(useSpec, self:GetClass(), CU.PlayerLevel())) or {}
	if old then return Scoring.OldRules(w), "built-in weights (Old)" end
	if model == "puresim" and not pureSpec then return w, "built-in weights (Pure Sim: Current table)" end
	return w, "built-in weights" .. tag
end

-- The built-in weights come in three versions per spec (user, 2026-11-21): "Current" (default) with the review's
-- Forever rules (Agility's and Intellect's crit at your level, the expertise cap), "Old", the rules of 0.17.8
-- (Scoring.OldRules), and "Pure Sim", the weight review's new simulations with Current's rules (PureSimData.lua,
-- Scoring.PureSimSpec), to try out beside Current. Per character and spec; one of your own profiles overrides them.
local MODELS = { old = true, puresim = true, questing = true }
function CU:WeightModel(spec)
	spec = spec or self:GetSpec()
	local t = self.chardb and self.chardb.weightModel
	local m = spec and t and t[spec.key]
	return MODELS[m] and m or "current"
end

function CU:SetWeightModel(specKey, model)
	self.chardb.weightModel = self.chardb.weightModel or {}
	self.chardb.weightModel[specKey] = MODELS[model] and model or nil
	if self.Profiles then self.Profiles:SetActive(specKey, nil) end
end

-- Weights for a spec of another character (the alts tab), from their saved snapshot: their profile for the spec,
-- else Pawn's scale (when allowed), else the built-in weights with their talents at their level.
-- who = nil: the character you play (CU:GetWeights).
function CU:WeightsFor(spec, who)
	if not who then return (self:GetWeights(spec)) end
	if not spec then return {} end
	local pname = who.profile and who.profile[spec.key]
	local p = pname and self.Profiles and self.Profiles:Get(who.class, spec.key, pname)
	if p and p.weights then
		if p.model == "pawn" then return PawnWeights(p.weights) end
		if p.model == "flb" then return FLBWeights(spec, p.weights, who.class, self.Profiles.SchoolFactor(p, who.class)) end
		return WithSpecFlags(spec, p.weights, who.class, self.Profiles.SchoolFactor(p, who.class))
	end
	if self.db.usePawn == true and CU.PawnLink and who.classID then
		-- the Pawn scale the alt chose for the spec (their snapshot), else the default
		local chosen = who.pawnScale and who.pawnScale[spec.key]
		local ok, w, _, scale = pcall(CU.PawnLink.Weights, who.class, spec.key, who.classID, chosen)
		if ok and w then return PawnWeights(w, scale) end
	end
	-- Forever Leveling BiS chosen and installed: its weights for the alt's class, spec and level
	local fw = self:FLBWeights(spec, who.class, who.level)
	if fw then return fw end
	-- the built-in weights the alt chose for the spec (Current, Old or Pure Sim; their snapshot), with their talents
	local model = who.weightModel and who.weightModel[spec.key]
	local useSpec = (model == "puresim" and Scoring.PureSimSpec(who.class, spec))
		or (model == "questing" and Scoring.QuestingSpec(who.class, spec)) or spec
	local w = CU.Talents and CU.Talents:WeightsFor(useSpec, who.class, who.ranks, who.level, who.mainTree)
	w = w or Scoring.WeightsAtLevel(useSpec, who.class, who.level) or {}
	if model == "old" then w = Scoring.OldRules(w) end
	return w
end

-- The name of the weights a spec uses, as Settings > Stat weights shows it: your profile's name, "Pawn: <scale>", or
-- the built-in ones (Current, Old, Pure Sim, Questing). For the auction house window (player report 2026-12-02: with
-- a profile or Pawn chosen, the window did not say the list uses them). who: an alt (the alts tab), nil: you.
function CU:WeightsName(spec, who)
	if not spec then return nil end
	local profile, pawnScale, model, flb
	if who then
		local pname = who.profile and who.profile[spec.key]
		profile = pname and self.Profiles and self.Profiles:Get(who.class, spec.key, pname)
		if not profile and self.db.usePawn == true and CU.PawnLink and who.classID then
			local ok, w, label = pcall(CU.PawnLink.Weights, who.class, spec.key, who.classID, who.pawnScale and who.pawnScale[spec.key])
			if ok and w then pawnScale = label end
		end
		if not (profile or pawnScale) then flb = select(2, self:FLBWeights(spec, who.class, who.level)) end
		model = who.weightModel and who.weightModel[spec.key]
	else
		local _
		_, profile = self:GetCustomWeights(spec)
		if not profile and self:PawnInUse(spec) then
			local _, label = CU.PawnLink.Weights(self:GetClass(), spec.key, select(3, UnitClass("player")), self:PawnScaleChoice(spec.key))
			pawnScale = label
		end
		if not (profile or pawnScale) then flb = select(2, self:FLBWeights(spec, self:GetClass(), CU.PlayerLevel(), true)) end
		model = self:WeightModel(spec)
	end
	if profile and profile.name then return profile.name end
	if pawnScale then return L["Pawn: %s"]:format(pawnScale) end
	if flb then return flb end
	return model == "old" and L["Old"] or model == "puresim" and L["Pure Sim"] or model == "questing" and L["Questing"] or L["Current"]
end

function CU:SetSpec(key)
	local spec = Scoring.GetSpec(self:GetClass(), key)
	if not spec then return end
	self.chardb.spec = spec.key
	self:Evaluate()
end

-- The specs whose upgrades you want to see in drops, quest rewards, bags and item tooltips
-- (ticked in the settings). The auction house tab always uses the spec chosen in its window.
-- Nothing ticked yet: the window's spec.
function CU:GetWatchedSpecs()
	local list, watch = {}, self.chardb.watchSpecs
	if watch then
		for _, spec in ipairs(Scoring.SPECS[self:GetClass()] or {}) do
			if watch[spec.key] then list[#list + 1] = spec end
		end
	end
	if #list == 0 then list[1] = self:GetSpec() end
	return list
end

function CU:IsWatched(key)
	for _, spec in ipairs(self:GetWatchedSpecs()) do if spec.key == key then return true end end
	return false
end

-- Tick or untick a spec. The last ticked spec can't be unticked (something has to be checked).
function CU:SetWatched(key, on)
	local watch = {}
	for _, spec in ipairs(self:GetWatchedSpecs()) do watch[spec.key] = true end
	watch[key] = on or nil
	if not next(watch) then return false end
	self.chardb.watchSpecs = watch
	self:FollowTicks()
	self:Evaluate()
	return true
end

-- The ticks decide (user, 2026-11-21: with only Shadow ticked the Stat weights page still showed Holy until /cu spec
-- shadow). The AH window's spec (CU:GetSpec: the AH list) is one of the ticked specs except while the AH is open after
-- you clicked another one there: unticking it, closing the AH, or logging in with such a save moves it to the first
-- ticked spec. Returns true when it moved.
function CU:FollowTicks()
	if not self.chardb then return false end
	local cur, ticked = self:GetSpec(), self:GetWatchedSpecs()
	for _, s in ipairs(ticked) do if cur and s.key == cur.key then return false end end
	if not ticked[1] then return false end
	self.chardb.spec = ticked[1].key
	return true
end

-- Upgrade context for one spec: its weights, and your worn gear scored with them.
-- Built when first needed and kept until the next evaluation (gear, level or settings changed).
function CU:SpecContext(spec)
	if not spec then return nil end
	local main = self:GetSpec()
	if self.ctx and main and spec.key == main.key then return self.ctx end
	self.specCtx = self.specCtx or {}
	local ctx = self.specCtx[spec.key]
	if not ctx then
		ctx = Engine:Context(spec)
		self.specCtx[spec.key] = ctx
	end
	return ctx
end

function CU:WatchedContexts()
	local list = {}
	if not self.ctx then return list end
	for _, spec in ipairs(self:GetWatchedSpecs()) do list[#list + 1] = self:SpecContext(spec) end
	return list
end

-- Dual spec: WoW Forever's active talent group, 1 or 2 (1 when the game can't tell).
function CU:ActiveTalentGroup()
	local SI = C_SpecializationInfo
	local f = (SI and SI.GetActiveSpecGroup) or _G.GetActiveTalentGroup
	if type(f) ~= "function" then return 1 end
	local ok, g = pcall(f)
	return (ok and g == 2) and 2 or 1
end

-- The spec bag slot badges and new-gear alerts follow (player request 2026-12-05: with two specs ticked the badge
-- showed the other spec's ">999%" or a loss): the one chosen under Display for the active talent group, while it is
-- ticked. nil = every ticked spec, the default and how it was before. Tooltips keep showing every ticked spec.
-- group: 1 or 2 (the settings page); default the active one.
function CU:BagSpecKey(group)
	local map = self.chardb and self.chardb.bagSpec
	local key = map and map[group or self:ActiveTalentGroup()]
	if key and self:IsWatched(key) then return key end
	return nil
end

-- CU:WatchedInfo for the bags: only the bag spec's entry when one is chosen (the verdicts come from the same cache).
function CU:BagInfo(link)
	local list, key = self:WatchedInfo(link), self:BagSpecKey()
	if not key then return list end
	local out = {}
	for _, e in ipairs(list) do
		if e.ctx and e.ctx.spec and e.ctx.spec.key == key then out[#out + 1] = e end
	end
	return out
end

-- Choose the bag spec for talent group 1 or 2 (nil = every ticked spec).
function CU:SetBagSpec(group, key)
	if not self.chardb then return end
	self.chardb.bagSpec = self.chardb.bagSpec or {}
	self.chardb.bagSpec[group] = key
	if self.Bags then self.Bags:Refresh() end
end

-- The spec the settings pages show (Stat weights, Why these weights, "Weapons for"): the ticks decide (user,
-- 2026-11-21: "the tick decides; people think they turn the other spec on when they click it in the AH"). The AH
-- window's spec when it is ticked (with several ticked, the one you looked at last), else the first ticked spec: a spec
-- clicked in the AH that you don't tick is for the AH list only, and only while the AH is open (CU:FollowTicks).
function CU:SettingsSpec()
	local cur, ticked = self:GetSpec(), self:GetWatchedSpecs()
	for _, s in ipairs(ticked) do if cur and s.key == cur.key then return cur end end
	return ticked[1] or cur
end

---------------------------------------------------------------------------
-- Budget
---------------------------------------------------------------------------
-- level: the character the suggestions are for (an alt in the CU Alts tab); default the one you play
function CU:GetBudget(level)
	if self.db.autoBudget then return Scoring.AutoBudget(level or UnitLevel("player")) end
	return self.db.maxPrice
end

-- copper = number sets a fixed max price, nil = scale with level. Re-evaluates live.
function CU:SetBudget(copper)
	if copper then
		self.db.autoBudget = false
		self.db.maxPrice = copper
	else
		self.db.autoBudget = true
	end
	self:Evaluate()
end

-- Rich mode: the best pick per slot is the biggest upgrade within the max price (off: most upgrade per gold).
function CU:SetRichMode(on)
	self.db.richMode = on and true or false
	self:Evaluate()
end

-- The price field in the auction house tab edits one of two separate limits (player feedback 2026-11-19: change
-- the vendor limit without closing the auction house): the max price, or with "count what a vendor pays back" on,
-- the max above the vendor price. Both are always saved and both always apply; the toggle picks which one the
-- field shows, and switches the vendor setting on or off.
function CU:PriceFieldAmount()
	if self.db.vendorBack then return self.db.vendorMargin or 0 end
	return self:ListBudget()
end

-- The max price the list in the AH window uses: the one you typed, or the automatic one for the level the list is for
-- (the character's, an alt's in the Alts tab, plus a coming level chosen with Level + / -; Engine.ListLevel).
function CU:ListBudget()
	if not self.db.autoBudget then return self.db.maxPrice end
	local who = self.altMode and self.view and self.view.who
	return Scoring.AutoBudget(Engine.ListLevel((who and who.level) or UnitLevel("player")))
end

function CU:SetPriceFieldAmount(c)
	if self.db.vendorBack then
		c = math.max(0, math.floor(c or 0))
		if c ~= (self.db.vendorMargin or 0) then self.db.vendorMargin = c; self:Evaluate() end
	elseif c and c > 0 and c ~= self:PriceFieldAmount() then
		self:SetBudget(c)
	end
end

function CU:SetVendorBack(on)
	self.db.vendorBack = on and true or false
	self:Evaluate()
	if CU.Options and CU.Options.vendorBoxes then pcall(CU.Options.Load, CU.Options) end
end


---------------------------------------------------------------------------
-- Scan data -> candidates -> results
---------------------------------------------------------------------------

-- Reading thousands of items (stats and tooltips) leaves a lot of temporary tables behind. Clean them up
-- once when a scan is ready, instead of letting the memory sit there until Lua gets round to it.
function CU:FreeMemory()
	if collectgarbage then collectgarbage("collect") end
end

-- Memory used by the addon in KB, after asking the game to update the numbers.
function CU:MemoryKB()
	if not (UpdateAddOnMemoryUsage and GetAddOnMemoryUsage) then return nil end
	UpdateAddOnMemoryUsage()
	return GetAddOnMemoryUsage("CheapUpgrades")
end

-- The saved scan keeps one short text per item: "item:...#price" (the item string without the name and
-- colors of the full link, and its cheapest buyout). Before 0.18.0 each item was a table with the full
-- link: about three times the saved data, for every character.
function CU.CompactScan(list)
	local out = {}
	for i, c in ipairs(list) do
		local s = type(c.l) == "string" and (c.l:match("|H(item:[^|]+)|h") or c.l)
		if s and c.p then out[#out + 1] = s .. "#" .. math.floor(c.p) end
	end
	return out
end
-- Saved items (both forms) -> { l = item string or link, p = price } for Engine:Prepare.
function CU.ExpandScan(items)
	local out = {}
	for _, e in ipairs(items or {}) do
		if type(e) == "string" then
			local s, p = e:match("^(.-)#(%d+)$")
			if s then out[#out + 1] = { l = s, p = tonumber(p) } end
		elseif type(e) == "table" and e.l and e.p then
			out[#out + 1] = e
		end
	end
	return out
end

-- The saved scan: one per auction house (realm and faction), shared by all your characters there and
-- replaced by every new scan, so it only grows when the auction house has more gear. It holds all gear
-- (every class, every level, any price); each character picks what it can use when it loads it.
-- Before 0.18.1 every character kept its own copy (CheapUpgradesCharDB.scan): moved here at login.
function CU:SavedScan()
	self.db.scans = self.db.scans or {}
	local key = CU.History.RealmKey()
	local own = self.chardb and self.chardb.scan
	if own then
		local shared = self.db.scans[key]
		if type(own) == "table" and own.items and (not shared or (own.time or 0) > (shared.time or 0)) then
			self.db.scans[key] = { time = own.time, source = own.source, total = own.total,
				items = (type(own.items[1]) == "table") and CU.CompactScan(own.items) or own.items }
		end
		self.chardb.scan = nil
	end
	return self.db.scans[key]
end

-- Gear this character's class - or the class of one of your saved characters on this realm and faction (the CU Alts
-- tab; a bank character shops for them) - can wear or wield at some level (the saved scan has every class's gear).
-- Your own suggestions still check your own class (Engine:EvaluateAll).
function CU:KeepClasses()
	local out = { [self:GetClass()] = true }
	if self:AltsOn() then
		for _, snap in pairs(((self.db and self.db.chars) or {})[CU.History.RealmKey()] or {}) do
			if type(snap) == "table" and snap.class and Scoring.SPECS[snap.class] then out[snap.class] = true end
		end
	end
	return out
end
function CU:Wearable(c, classes)
	for class in pairs(classes or self:KeepClasses()) do
		if Scoring.CanUse(class, 60, c.classID, c.subclassID, c.equipLoc, c.itemID) then return true end
	end
	return false
end
local function KeepOwn(classID, subclassID, equipLoc, itemID)
	return CU:Wearable({ classID = classID, subclassID = subclassID, equipLoc = equipLoc, itemID = itemID })
end
local function OwnClass(prepared)
	local out, classes = {}, CU:KeepClasses()
	for _, c in ipairs(prepared) do if CU:Wearable(c, classes) then out[#out + 1] = c end end
	return out
end

-- A scan finished: save it (cheapest price per variant) and prepare it for live evaluation.
function CU:IngestScan(list, meta)
	self:SavedScan() -- an old per-character scan is moved out first
	self.db.scans[CU.History.RealmKey()] = { time = meta.time, source = meta.source, total = meta.total, items = CU.CompactScan(list) }
	self.loadedSaved = true -- this scan is the newest: the saved one needs no preparing any more
	self:SetStatus(L["Preparing %d items..."]:format(#list))
	Engine:Prepare(list, function(prepared)
		prepared = OwnClass(prepared)
		self.candidates = prepared
		self:Evaluate()
		self:FreeMemory()
		self:Print(L["Scan ready: %d usable items, %d upgrades within %s."]:format(#prepared, #(self.results or {}), CU.Money(self:GetBudget())))
	end, KeepOwn)
end

-- Load the saved scan (e.g. after login), so the window works away from the AH.
function CU:LoadSaved()
	local saved = self:SavedScan()
	if not saved or not saved.items or self.loadedSaved then return end
	-- a scan is being prepared already (one just read in the auction house): it fills the list; starting another would
	-- cancel it (one preparation at a time) - possible now that the saved scan waits for the window (audit #2)
	if Engine.preparing then return end
	self.loadedSaved = true
	self:SetStatus(L["Loading saved scan..."])
	Engine:Prepare(CU.ExpandScan(saved.items), function(prepared)
		if #self.candidates == 0 then self.candidates = OwnClass(prepared) end
		self:Evaluate()
		self:FreeMemory()
	end, KeepOwn)
end

-- Gear for a coming level in the Upgrades and Alts lists (Engine.ListLevel): 0 = the character's level, up to +10 (never
-- past 60). For this visit only: not saved, back to 0 when the auction house closes or you level up.
CU.levelAhead = 0
function CU:MaxLevelAhead()
	local who = self.altMode and self.view and self.view.who
	local level = (who and who.level) or self.PlayerLevel() or 1
	return math.max(0, math.min(Engine.MAX_AHEAD or 10, 60 - level))
end
function CU:SetLevelAhead(n)
	n = math.max(0, math.min(self:MaxLevelAhead(), math.floor(tonumber(n) or 0)))
	if n == (self.levelAhead or 0) then return false end
	self.levelAhead = n
	self:Evaluate()
	return true
end
-- back to the character's level without working anything out (the caller does)
function CU:ResetLevelAhead()
	if (self.levelAhead or 0) == 0 then return false end
	self.levelAhead = 0
	return true
end

-- Re-evaluate everything right now (spec, price, gear or level changed).
function CU:Evaluate()
	if not self.db then return end
	self.listDirty = nil
	self.lastFullEval = GetTime and GetTime() or 0
	Engine.ClearSkillCache() -- professions are read again (you may have learned one)
	if CU.WeaponRules then CU.WeaponRules.ClearRequirements(); CU.WeaponRules.ForgetSpells() end -- ranks, reputations, spells
	local ok, results, groups, ctx, diag = pcall(Engine.EvaluateAll, Engine)
	if not ok then return self:Print("|cffff4040" .. L["Error:"] .. "|r " .. tostring(results)) end
	self.results, self.groups, self.equipped, self.ctx, self.diag = results, groups, ctx.equipped, ctx, diag
	self.weaponPairs = ctx.pairs or {}
	self.specCtx = nil -- other specs' contexts are rebuilt when next needed
	self:SafeCall(self.SaveCharSnapshot, self) -- this character's gear for the alts tab on your other characters
	self:EvaluateAltView()
	self.infoCache = nil -- upgrade verdicts per item (bags, tooltips) are worked out again
	if self.db.scans and self.db.scans[CU.History.RealmKey()] then self:UpdateStatusFromScan() end
	self:SafeCall(self.RefreshUI, self)
	-- the Stat weights page, when open, follows a new spec, talents or Pawn string
	local O = self.Options
	if O and O.pages and O.pages.weights and O.pages.weights:IsShown() then self:SafeCall(O.LoadWeights, O) end
	if O and O.pages and O.pages.types and O.pages.types:IsShown() and O:TypesVisible() then self:SafeCall(O.LoadTypes, O) end
	if self.Bags then
		self:SafeCall(self.Bags.CheckNew, self.Bags) -- first run: remembers what is in your bags
		self.Bags:Refresh()
	end
end

---------------------------------------------------------------------------
-- Your other characters: the "CU Alts" tab in the auction house shows upgrades for one of them, from the gear,
-- level, talents and settings they had when you last played them (saved here, shared by your characters on the
-- realm and faction, like the scan). Tooltips and bag badges keep following the character you play.
---------------------------------------------------------------------------
local function CopyTable(t)
	if type(t) ~= "table" then return nil end
	local c = {}
	for k, v in pairs(t) do c[k] = type(v) == "table" and CopyTable(v) or v end
	return c
end

-- A character's name (or any text) in their class color, as in the game's own lists.
function CU.ClassColored(text, class)
	local colors = _G.CUSTOM_CLASS_COLORS or _G.RAID_CLASS_COLORS
	local c = colors and class and colors[class]
	if not c then return text end
	local hex = c.colorStr or ("ff%02x%02x%02x"):format((c.r or 1) * 255, (c.g or 1) * 255, (c.b or 1) * 255)
	return "|c" .. hex .. text .. "|r"
end

CU.ALTS_TAB = true -- the "CU Alts" tab: shop for your other characters (released in 0.18.3, user 2026-11-21)
-- The Alts tab in use: built in, and not turned off under Auction house (user 2026-11-23). Off: no tab (from the next
-- /reload once the auction house was opened), no character saved for it, the scan keeps only your class's gear. What
-- was saved stays, for when it is turned on again.
function CU:AltsOn() return CU.ALTS_TAB and not (self.db and self.db.altsTab == false) end
-- The Upgrades tab in the auction house (user 2026-11-25: "så man også kan fjerne selve Upgrade knappen ligesom med
-- alts"). Off: only the tab is gone (from the next /reload once the auction house was opened); the scan, tooltips,
-- bag slots and /cu (its own window) work as before.
function CU:UpgradesTabOn() return not (self.db and self.db.upgradesTab == false) end

-- Your character's name. WoW Forever has surnames: UnitName("player") gives the first name and the surname as two
-- values ("Papa", "Johnson"; in game 2026-11-23 - the second value is the server on other clients, and empty for
-- yourself there). CU Alts saves the full name: with only the first one, "Kat Lo" and "Kat Astrofen" overwrote each
-- other (user report 2026-11-23).
function CU.PlayerName()
	if not UnitName then return nil end
	local first, last = UnitName("player")
	if type(first) ~= "string" or first == "" then return first end
	if type(last) == "string" and last ~= "" and last ~= (GetRealmName and GetRealmName())
		and last ~= (GetNormalizedRealmName and GetNormalizedRealmName()) then
		return first .. " " .. last
	end
	return first
end

-- Saved before 0.18.9 under the first name only: that entry becomes this character's if it is of your class (the
-- other "Kat" keeps it otherwise, until they log in). Their spec choice, purchases and the tab's choice move along.
local function MoveFirstNameEntry(db, realm, first, full, class)
	local chars = db.chars and db.chars[realm]
	local old = chars and chars[first]
	if not (old and first ~= full and chars[full] == nil and type(old) == "table" and old.class == class) then return end
	chars[full], chars[first] = old, nil
	old.name = full
	local spec = db.altSpec and db.altSpec[realm .. "/" .. first]
	if spec ~= nil then db.altSpec[realm .. "/" .. full], db.altSpec[realm .. "/" .. first] = spec, nil end
	local bought = db.altBought and db.altBought[realm]
	if bought and bought[first] ~= nil then bought[full], bought[first] = bought[first], nil end
	if db.altChoice and db.altChoice[realm] == first then db.altChoice[realm] = full end
end

function CU:SaveCharSnapshot()
	if not self.loginDone then return end -- not before the login step has merged the realm keys (O4)
	if not self:AltsOn() then return end
	if not (self.db and self.chardb and CU.History and UnitName) then return end
	local first = UnitName("player")
	local name = CU.PlayerName()
	if type(name) ~= "string" or name == "" or first == "Unknown" or first == _G.UNKNOWNOBJECT then return end
	local realm = CU.History.RealmKey()
	self.db.chars = self.db.chars or {}
	self.db.chars[realm] = self.db.chars[realm] or {}
	local _, class, classID = UnitClass("player")
	if not class then return end
	MoveFirstNameEntry(self.db, realm, first, name, class)
	local eq, n = {}, 0
	for slot = 1, 18 do
		eq[slot] = GetInventoryItemLink("player", slot)
		if eq[slot] then n = n + 1 end
	end
	-- no gear at all: the game hasn't loaded (or has already unloaded, at logout) the inventory - keep the last
	-- snapshot rather than save a naked character (tested in game: a save at logout emptied every alt)
	local prev = self.db.chars[realm][name]
	if n == 0 and prev and prev.equipped and next(prev.equipped) then return end
	local rules = CU.WeaponRules
	local trained = rules.Trained(eq)
	local abilities = rules.Abilities(class)
	-- the spellbook isn't loaded (login, logout): keep what the last snapshot knew
	if trained == false and prev and type(prev.trained) == "table" then trained, abilities = prev.trained, prev.abilities or abilities end
	-- the same for talents and professions: what can't be read right now doesn't wipe what was saved
	local ranks, mainTree = CU.Talents and CU.Talents:Ranks(), nil
	local skills = CU.ProfessionRanks()
	local keep = prev and prev.class == class and prev
	if ranks then mainTree = CU.Talents:MainTree() or false
	elseif keep then ranks, mainTree = keep.ranks, keep.mainTree end
	if not skills and keep then skills = keep.skills end
	self.db.chars[realm][name] = {
		mainTree = mainTree, -- the talents below only adjust a spec of this tree (X6)
		trained = trained, abilities = CopyTable(abilities), typePref = CopyTable(self.chardb.typePref),
		lastWeapons = CopyTable(self.chardb.lastWeapons), -- WeaponRules: the alts tab follows the alt's own rules
		name = name, class = class, classID = classID, level = UnitLevel("player") or 1, time = time(),
		equipped = eq, bags = Engine.BagGearLinks(),
		ranks = CopyTable(ranks),
		spec = self.chardb.spec, weaponPref = CopyTable(self.chardb.weaponPref), profile = CopyTable(self.chardb.profile),
		dualWield = CU.CanDualWield() and true or false,
		skills = skills, -- for gear that needs a profession (Engine.SkillOKFor)
		-- per spec: Current / Old / Pure Sim and the chosen Pawn scale, so CU Alts uses the alt's own choices
		weightModel = CopyTable(self.chardb.weightModel), pawnScale = CopyTable(self.chardb.pawnScale),
	}
	return true
end

-- /cu save: this character's snapshot now (user, 2026-11-21: a manual save on top of the automatic one). The game
-- writes addon data to disk only at logout, /reload or when it closes; "/cu save reload" also does that right away.
function CU:SaveCommand(rest)
	if not self:AltsOn() then
		self:Print(L["The Alts tab is off (Settings > Cheap Upgrades > Auction house)."])
		return false
	end
	local ok = self:SaveCharSnapshot()
	local name = CU.PlayerName() or "?"
	if not ok then
		self:Print(L["Couldn't save %s now (gear not loaded yet). Try again in a moment."]:format(name))
		return false
	end
	if rest == "reload" then
		self:Print(L["%s saved. Reloading to write it to disk..."]:format(name))
		-- straight from your command: the game blocks ReloadUI from a timer ("Interface action failed", in game 2026-11-21)
		if ReloadUI then ReloadUI() end
	else
		self:Print(L["%s saved (gear, bags, level, talents, professions). The game writes it to disk at logout or /reload; /cu save reload does it now."]:format(name))
	end
	return true
end

-- Your professions: { [skill line] = rank }, e.g. { [202] = 150 } for Engineering 150. nil when the game can't say.
function CU.ProfessionRanks()
	if type(GetProfessions) ~= "function" or type(GetProfessionInfo) ~= "function" then return nil end
	local ok, a, b, c, d, e = pcall(GetProfessions)
	if not ok then return nil end
	local out = {}
	for _, i in ipairs({ a or false, b or false, c or false, d or false, e or false }) do
		if i then
			local ok2, _, _, rank, _, _, _, line = pcall(GetProfessionInfo, i)
			if ok2 and line and rank then out[line] = rank end
		end
	end
	return out
end

-- Gear you bought for an alt in the CU Alts tab (user, 2026-11-21: otherwise the same item is suggested again until the
-- alt logs in): it counts as theirs - as if in their bags - until their own snapshot has it (worn or in the bags), or
-- for 30 days. db.altBought[realm][name] = { { link, id, time }, ... }. A purchase is matched by ITEM_PURCHASED's item
-- ID with the item last opened from the tab (CU.altBuy, UI.lua), within 10 minutes.
-- Which signal WoW Forever sends is not known (in game 2026-11-21: ITEM_PURCHASED did not note a purchase), so three
-- are used and the first one counts; each note says which one it was (via):
--   "bid"   your Buy Now went through: C_AuctionHouse.PlaceBid (hooked) for an auction, then AUCTION_HOUSE_PURCHASE_COMPLETED
--   "chat"  the game's "You won an auction for <item>" (ERR_AUCTION_WON_S, in your language) names the item
--   "item"  ITEM_PURCHASED with the item's ID
local BOUGHT_DAYS = 30
local function Pending()
	local b = CU.altBuy
	if b and GetTime() <= b.untilT then return b end
	CU.altBuy = nil
end
function CU:AltBidPlaced(auctionID)
	local b = Pending()
	if b and auctionID then b.auctionID = auctionID end
end
function CU:AltPurchaseCompleted(auctionID)
	local b = Pending()
	if b and auctionID and b.auctionID == auctionID then return self:NoteAltBuy(b.id, "bid") end
	return false
end
local wonPattern
function CU:AltWonMessage(msg)
	local b = Pending()
	if not (b and type(msg) == "string" and type(ERR_AUCTION_WON_S) == "string") then return false end
	if not wonPattern then
		wonPattern = "^" .. ERR_AUCTION_WON_S:gsub("%%%d?%$?s", "\001"):gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"):gsub("\001", "(.+)") .. "$"
	end
	local what = msg:match(wonPattern)
	if what and b.itemName and (what == b.itemName or what:find(b.itemName, 1, true)) then return self:NoteAltBuy(b.id, "chat") end
	return false
end
function CU:NoteAltBuy(itemID, via)
	local b = Pending()
	if not (b and itemID and b.id == itemID) then return false end
	self.altBuy = nil
	local realm = CU.History.RealmKey()
	self.db.altBought = self.db.altBought or {}
	self.db.altBought[realm] = self.db.altBought[realm] or {}
	local list = self.db.altBought[realm][b.name] or {}
	self.db.altBought[realm][b.name] = list
	list[#list + 1] = { link = b.link, id = itemID, time = time(), via = via or "item" }
	self:Evaluate()
	return true
end
-- The links an alt has bought and not yet received, dropping the ones they have now or that are too old.
function CU:AltBoughtLinks(who)
	local all = self.db.altBought and self.db.altBought[CU.History.RealmKey()]
	local list = all and who and all[who.name]
	if not list then return {} end
	local have = {}
	for _, l in pairs(who.equipped or {}) do local id = Engine.GetItemInfoInstant(l) if id then have[id] = true end end
	for _, l in ipairs(who.bags or {}) do local id = Engine.GetItemInfoInstant(l) if id then have[id] = true end end
	local keep, links = {}, {}
	for _, e in ipairs(list) do
		if not have[e.id] and (time() - (e.time or 0)) < BOUGHT_DAYS * 86400 then keep[#keep + 1] = e; links[#links + 1] = e.link end
	end
	all[who.name] = #keep > 0 and keep or nil
	return links
end

-- Data saved under an older key for the same auction house moves to today's key, once (History.RealmKey; 2026-11-21:
-- WoW Forever went to regional realm names, GetRealmName became "", and new data went to "-Alliance" while the old
-- stayed under "<realm>-Alliance" - the scan, prices and alts were split in two). Moved: the "-<faction>" data (no
-- realm name: always this auction house), and the data of an old realm name of your faction when there is only one
-- (with several, which ruleset each had is unknown, so they stay). The newest copy wins: each character's snapshot,
-- the scan, each item's latest price. Returns the keys moved.
local REALM_TABLES = { "chars", "scans", "history", "altChoice", "altBought" }
local function LastDay(v)
	local d = type(v) == "string" and v:match("(%d+):%d+$")
	return tonumber(d) or 0
end
function CU:MergeRealmKeys()
	local db = self.db
	local target = CU.History.RealmKey()
	local faction = target:match("%-([^%-]+)$")
	if not faction or faction == "?" or target:sub(1, 1) == "?" then return {} end
	local named, from = {}, { ["-" .. faction] = true }
	-- another ruleset's key is another auction house, never an old realm name (bug O1, 2026-11-22: playing PvE after
	-- PvP moved the PvP characters, scan and prices into PvE)
	local rulesets, otherRuleset = CU.History.RULESETS, false
	local onRuleset = rulesets[target:sub(1, -#faction - 2)] == true
	local function look(key)
		if key ~= target and key:sub(-#faction - 1) == "-" .. faction and key ~= "-" .. faction then
			if rulesets[key:sub(1, -#faction - 2)] then otherRuleset = true else named[key] = true end
		end
	end
	for _, t in ipairs(REALM_TABLES) do for key in pairs(db[t] or {}) do look(key) end end
	for key in pairs(db.altSpec or {}) do look((key:match("^(.*)/[^/]*$")) or "") end
	local n = 0
	for key in pairs(named) do n = n + 1 end
	if otherRuleset then return {} end -- data of two rulesets: whose the old keys' data is can't be known, so it stays
	-- an old realm name only moves to a ruleset: two realms with names are two auction houses
	if n == 1 and onRuleset then for key in pairs(named) do from[key] = true end end
	local moved = {}
	for key in pairs(from) do
		if key ~= target then
			local any = false
			-- characters: the newest snapshot per name
			local src = db.chars and db.chars[key]
			if src then
				db.chars[target] = db.chars[target] or {}
				for name, snap in pairs(src) do
					local cur = db.chars[target][name]
					if not cur or (snap.time or 0) > (cur.time or 0) then db.chars[target][name] = snap end
				end
				db.chars[key] = nil; any = true
			end
			-- the saved scan: the newest
			src = db.scans and db.scans[key]
			if src then
				local cur = db.scans[target]
				if not cur or (src.time or 0) > (cur.time or 0) then db.scans[target] = src end
				db.scans[key] = nil; any = true
			end
			-- prices: the latest day per item
			src = db.history and db.history[key]
			if src then
				db.history[target] = db.history[target] or {}
				local h = db.history[target]
				for item, v in pairs(src) do if not h[item] or LastDay(v) > LastDay(h[item]) then h[item] = v end end
				db.history[key] = nil; any = true
			end
			-- the alt chosen in the tab, purchases for alts, spec per alt
			if db.altChoice and db.altChoice[key] then
				db.altChoice[target] = db.altChoice[target] or db.altChoice[key]
				db.altChoice[key] = nil; any = true
			end
			src = db.altBought and db.altBought[key]
			if src then
				db.altBought[target] = db.altBought[target] or {}
				for name, list in pairs(src) do
					local into = db.altBought[target][name] or {}
					for _, e in ipairs(list) do into[#into + 1] = e end
					db.altBought[target][name] = into
				end
				db.altBought[key] = nil; any = true
			end
			local specs = {}
			for k, v in pairs(db.altSpec or {}) do
				local realm, name = k:match("^(.*)/([^/]*)$")
				if realm == key then specs[#specs + 1] = { k = k, name = name, v = v } end
			end
			for _, e in ipairs(specs) do
				local nk = target .. "/" .. e.name
				if db.altSpec[nk] == nil then db.altSpec[nk] = e.v end
				db.altSpec[e.k] = nil; any = true
			end
			if any then moved[#moved + 1] = key end
		end
	end
	return moved
end

-- Takes a character off the CU Alts list (deleted, renamed or moved): their saved gear, spec choice and purchases
-- are removed. Logging in on them saves them again. Returns true when there was one.
function CU:ForgetAlt(name)
	local realm = CU.History.RealmKey()
	local chars = self.db.chars and self.db.chars[realm]
	local key
	for n in pairs(chars or {}) do if name and n:lower() == name:lower() then key = n end end
	if not key or key == CU.PlayerName() then
		self:Print(L["No saved character called %s on this realm."]:format(tostring(name)))
		return false
	end
	chars[key] = nil
	if self.db.altSpec then self.db.altSpec[realm .. "/" .. key] = nil end
	if self.db.altBought and self.db.altBought[realm] then self.db.altBought[realm][key] = nil end
	if self.db.altChoice and self.db.altChoice[realm] == key then self.db.altChoice[realm] = nil end
	self:Print(L["%s is off the CU Alts list. Log in on them to add them again."]:format(key))
	self:Evaluate()
	return true
end

-- Your other characters on this realm and faction with a saved snapshot, by name.
function CU:AltList()
	local me, first = CU.PlayerName(), UnitName and UnitName("player")
	local myClass
	if UnitClass then myClass = select(2, UnitClass("player")) end -- ("x and f()" would keep only the first value)
	local out = {}
	for name, snap in pairs(((self.db and self.db.chars) or {})[CU.History.RealmKey()] or {}) do
		-- not yourself, also not your own entry from before 0.18.9 (first name only, your class) while it isn't moved yet
		local mine = name == me or (name == first and first ~= me and type(snap) == "table" and snap.class == myClass)
		if not mine and type(snap) == "table" and snap.class and Scoring.SPECS[snap.class] then out[#out + 1] = name end
	end
	table.sort(out)
	return out
end

function CU:AltSnapshot(name)
	local snap = name and ((self.db.chars or {})[CU.History.RealmKey()] or {})[name]
	if snap then snap.name = snap.name or name end
	return snap
end

-- The alt chosen in the tab (or the first one), nil when you have none saved yet.
function CU:CurrentAlt()
	local list = self:AltList()
	if #list == 0 then return nil end
	local chosen = (self.db.altChoice or {})[CU.History.RealmKey()]
	for _, n in ipairs(list) do if n == chosen then return self:AltSnapshot(n) end end
	return self:AltSnapshot(list[1])
end

function CU:SetAlt(name)
	self.db.altChoice = self.db.altChoice or {}
	self.db.altChoice[CU.History.RealmKey()] = name
	self:Evaluate()
end

-- The spec shown for an alt: chosen in the tab, else the one they chose themselves, else their class's first.
function CU:AltSpec(who)
	local list = Scoring.SPECS[who.class] or {}
	local key = (self.db.altSpec or {})[CU.History.RealmKey() .. "/" .. (who.name or "?")] or who.spec
	for _, s in ipairs(list) do if s.key == key then return s end end
	return list[1]
end

function CU:SetAltSpec(key)
	local who = self:CurrentAlt()
	if not who then return end
	self.db.altSpec = self.db.altSpec or {}
	self.db.altSpec[CU.History.RealmKey() .. "/" .. (who.name or "?")] = key
	self:Evaluate()
end

-- The tab is open: evaluate for the chosen alt as well (CU.view), the window shows that instead.
-- later: the caller evaluates (X7).
function CU:SetAltMode(on, later)
	on = (on and self:AltsOn()) and true or false -- turned off: the tab can't be entered
	if (self.altMode and true or false) == on then return end
	self.altMode = on
	if on then self.altAsked = nil end -- opening the tab again asks for items that didn't load again
	if not later then self:Evaluate() end
end

-- An alt's items the game hasn't loaded: each asked for once per opening of the tab, the list follows once they
-- stop coming in.
function CU:LoadAltItems(unread)
	local asked = self.altAsked or {}
	self.altAsked = asked
	for id in pairs(unread or {}) do
		if not asked[id] then
			asked[id] = true
			Engine.LoadItem(id, function()
				if CU.altLoadPending then return end
				CU.altLoadPending = true
				CU.After(0.5, function()
					CU.altLoadPending = nil
					if CU.altMode then CU:SafeCall(CU.Refresh, CU) end
				end)
			end)
		end
	end
end

-- What is missing for an alt and how to fix it (user, 2026-11-22): { reasons = { text ... }, fixes = { text ... } },
-- or nil when nothing is. ctx: their evaluation (items still loading). Only what an evaluation really lacks: a list
-- with no ticks or no profile is a choice, not missing.
function CU:AltMissing(who, ctx)
	if not who then return nil end
	local reasons, fixes = {}, {}
	local name, level = who.name or "?", who.level or 60
	local login = false
	local function why(text, byLogin)
		reasons[#reasons + 1] = text
		login = login or byLogin
	end
	if who.trained == nil then
		why(L["Weapon training and abilities aren't saved, so no weapons or shields are suggested."], true)
	elseif who.trained == false then
		why(L["The game didn't report their weapon training, so check that they can use a weapon before you buy it."], true)
	end
	if CU.Talents and level >= CU.Talents.FIRST_LEVEL
		and (who.ranks == nil or (who.mainTree == nil and self.db.talentWeights ~= false)) then
		why(L["Talents aren't fully saved, so their upgrades may not follow their talents."], true)
	end
	if who.skills == nil then why(L["Professions aren't saved, so gear that needs one isn't suggested."], true) end
	if not (who.equipped and next(who.equipped)) then why(L["No worn gear is saved, so every slot counts as empty."], true) end
	if not who.bags then why(L["Their bags aren't saved, so you may be offered something they already have."], true) end
	if login then fixes[#fixes + 1] = L["To fix: log in on %s. If this stays, type /cu save there."]:format(name) end

	local spec = self:AltSpec(who)
	local picked = (self.db.altSpec or {})[CU.History.RealmKey() .. "/" .. name] or who.spec
	if spec and spec.key ~= picked then
		why(L["No spec was chosen for them, so %s is used."]:format(spec.name))
		fixes[#fixes + 1] = L["To fix: choose their spec above."]
	end
	local profile = spec and who.profile and who.profile[spec.key]
	if profile and self.Profiles and not self.Profiles:Get(who.class, spec.key, profile) then
		why(L["Their profile \"%s\" no longer exists, so other weights are used."]:format(profile))
		fixes[#fixes + 1] = L["To fix: on %s, choose a profile or Current under Stat weights."]:format(name)
	end
	local loading = 0
	for _ in pairs(ctx and ctx.unread or {}) do loading = loading + 1 end
	if loading > 0 then
		why(L["%d of their items haven't loaded yet, so their upgrades may be wrong."]:format(loading))
		fixes[#fixes + 1] = L["To fix: wait a moment, or open the tab again."]
	end
	if #reasons == 0 then return nil end
	return { reasons = reasons, fixes = fixes }
end

function CU:EvaluateAltView()
	if not self.altMode then self.view = nil; return end
	local who = self:CurrentAlt()
	if not who then
		self.view = { results = {}, groups = {}, diag = {}, weaponPairs = {}, equipped = {}, noAlts = true }
		return
	end
	local ok, results, groups, ctx, diag = pcall(Engine.EvaluateAll, Engine, who)
	if not ok then
		self.view = { results = {}, groups = {}, diag = {}, weaponPairs = {}, equipped = {}, who = who }
		return self:Print("|cffff4040" .. L["Error:"] .. "|r " .. tostring(results))
	end
	self.view = { results = results, groups = groups, ctx = ctx, equipped = ctx.equipped, diag = diag,
		weaponPairs = ctx.pairs or {}, who = who, missing = self:AltMissing(who, ctx) }
	self:LoadAltItems(ctx.unread)
end

-- Prices seen live (a search, an item's page) replace the scan's price of the same item variant in the suggestions,
-- so the window and the tooltip agree (bug review 2026-11-21, #2: the tooltip showed 24s 95c, the window the scan's
-- 27s 98c). prices: { [history key] = lowest price }. Returns true when a suggestion's price changed.
function CU:ApplyLivePrices(prices)
	local t0 = CU.WorkStart()
	local changed = false
	for _, c in ipairs(self.candidates or {}) do
		local p = c.hkey and prices[c.hkey]
		if p and p > 0 and p ~= c.price then c.price = p; changed = true end
	end
	CU.WorkDone("live prices", t0)
	return changed
end

function CU:UpdateStatusFromScan()
	local saved = self:SavedScan()
	if not saved then return end
	local age = time() - (saved.time or 0)
	-- the scanner's name when known; a scan read back without one has none to show (UI check 2026-11-21: it read
	-- "by last scan")
	local src = saved.source
	if src == L["last scan"] or src == "last scan" or src == L["earlier scan"] or src == "earlier scan" or src == "" then src = nil end
	local text = src and L["Last scan %s by %s  ·  %d gear items  ·  %d upgrades"]:format(CU.AgeText(age), src,
		saved.items and #saved.items or 0, #(self.results or {}))
		or L["Last scan %s  ·  %d gear items  ·  %d upgrades"]:format(CU.AgeText(age), saved.items and #saved.items or 0, #(self.results or {}))
	if age > 6 * 3600 then text = text .. "  |cffff8040" .. L["(old - prices may have changed)"] .. "|r" end
	self:SetStatus(text)
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
-- "25", "25g", "1g50" (= 1g 50s), "5s", "1g 5s 20c", "75c" -> copper; nil when it can't be read
local function ParseGold(s)
	s = (s or ""):lower():gsub("%s", "")
	if s == "" then return nil end
	local g = tonumber(s:match("^([%d%.]+)$"))
	if g then return math.floor(g * 10000) end
	local gg, ss = s:match("^(%d+)g(%d+)$")
	if gg then return tonumber(gg) * 10000 + tonumber(ss) * 100 end
	local total = 0
	local rest = s:gsub("([%d%.]+)([gsc])", function(n, unit)
		total = total + (tonumber(n) or 0) * (unit == "g" and 10000 or unit == "s" and 100 or 1)
		return ""
	end)
	if rest ~= "" or total <= 0 then return nil end
	return math.floor(total)
end
CU.ParseGold = ParseGold
-- "1g 50s", "5s 20c": a price as plain text that ParseGold reads back
function CU.MoneyPlain(c)
	c = math.floor(c or 0)
	local g, sv, cp = math.floor(c / 10000), math.floor(c % 10000 / 100), c % 100
	local t = {}
	if g > 0 then t[#t + 1] = g .. "g" end
	if sv > 0 then t[#t + 1] = sv .. "s" end
	if cp > 0 or #t == 0 then t[#t + 1] = cp .. "c" end
	return table.concat(t, " ")
end

local function ShowWeights()
	local w, source, changes = CU:GetWeights()
	local list = {}
	for k, v in pairs(w) do
		if not CU.Scoring.HIDDEN[k] then list[#list + 1] = ("%s=%g"):format(k, v) end
	end
	table.sort(list)
	local spec = CU:GetSpec()
	CU:Print((spec and spec.name or "?") .. " (" .. L[source] .. "): " .. table.concat(list, ", "))
	for _, c in ipairs(changes or {}) do
		CU:Print(("  %s %g -> %g (talents: %s)"):format(c.stat, c.from, c.to, c.talents))
	end
end

local function ExplainItem(link)
	local stats = Engine.ItemStats(link)
	if not stats then return CU:Print("No stats yet (item not loaded) - try again in a moment.") end
	local level = CU.PlayerLevel()
	local score, parts = Scoring.Score(stats, CU:GetWeights(), level, true)
	CU:Print(link .. (" score %.1f"):format(score))
	local raw = Engine.GetItemStats(link) or {}
	for key, value in pairs(raw) do
		CU:Print(("  raw %s = %s"):format(key, tostring(value)))
	end
	for _, p in ipairs(parts) do
		if p.weight ~= 0 then
			local w = p.weight -- already the weight at your level
			CU:Print(("  %s %s x %.2f = %.1f"):format(p.stat, Scoring.FormatAmount(p.stat, p.value), w, p.value * w))
		end
	end
	local equipLoc = select(4, Engine.GetItemInfoInstant(link))
	local cid, subclass = select(6, Engine.GetItemInfoInstant(link))
	-- what may not be suggested isn't compared here either (WeaponRules: poles, untrained, abilities, ticks), and a
	-- one-hander that may only go in one hand is compared in that hand
	local ctx = Engine:Context()
	local resolved = CU.WeaponRules.Resolve(ctx, cid, subclass, equipLoc)
	if not resolved then return end
	if resolved ~= equipLoc then
		stats = CU.WeaponRules.StatsFor(stats, equipLoc, resolved)
		score = Scoring.Score(stats, CU:GetWeights(), level)
		equipLoc = resolved
	end
	local equipped = Engine:SnapshotEquipped(CU:GetWeights(), level)
	local dw = CU.CanDualWield()
	local offScore = (equipLoc == "INVTYPE_WEAPON" and dw) and (Scoring.Score(Scoring.AsOffhand(stats), CU:GetWeights(), level)) or nil
	-- hit and expertise only up to their caps, as the tooltip and the list count them (player report 2026-12-02)
	local cap = Scoring.CapBase(ctx.hit, ctx.exp, equipped, Engine.HitIn, Engine.ExpertiseIn)
	local gain, old, slot = Scoring.Compare(equipLoc, score, equipped, dw,
		Engine.UniqueID((Engine.GetItemInfoInstant(link))), offScore, cap,
		ctx.hit and Scoring.HitOf(stats, ctx.hit.kind) or 0, stats.EXPERTISE or 0)
	if gain then
		CU:Print(("  vs %s (score %.1f): %+.1f"):format(Scoring.SLOT_NAMES[slot] or "?", old, gain))
	end
end

-- /cu check: tests the upgrade verdicts against the real game data. Checks every equipped item:
-- are its stats loaded, and were percent stats (crit, hit, dodge...) read from the tooltip?
local function RunCheck()
	local level = CU.PlayerLevel()
	local weights = CU:GetWeights()
	local spec = CU:GetSpec()
	CU:Print(L["Check for %s, level %d:"]:format(spec and spec.name or "?", level))

	local problems = 0
	for slot = 1, 18 do
		local link = GetInventoryItemLink("player", slot)
		if link then
			local stats = Engine.ItemStats(link)
			local raw = Engine.GetItemStats(link) or {}
			if not stats then
				problems = problems + 1
				CU:Print(("  |cffff1010" .. L["%s %s: stats not loaded yet - run /cu check again in a moment"] .. "|r"):format(Scoring.SLOT_NAMES[slot] or slot, link))
			else
				local hasPctRaw = false
				for k in pairs(raw) do if Scoring.PCT_STATS[Scoring.NormaliseStat(k)] then hasPctRaw = true end end
				if hasPctRaw and not (Engine.EnglishClient() and Engine.PercentStatsFromTooltip(link) or Engine.PercentStatsAnyLanguage(link, raw)) then
					problems = problems + 1
					CU:Print(("  |cffffcc00" .. L["%s: crit/hit/dodge could not be read from the tooltip, guessed from rating"] .. "|r"):format(link))
				end
				if raw.ITEM_MOD_SPELL_DAMAGE_DONE_SHORT and raw.ITEM_MOD_SPELL_HEALING_DONE_SHORT then
					CU:Print(("  |cffaaaaaa" .. L["%s counts both spell damage and healing (as the game reports it)"] .. "|r"):format(link))
				end
			end
		end
	end
	CU:Print(problems == 0 and ("  |cff00ff00" .. L["Your gear: all stats read correctly."] .. "|r") or ("  " .. L["%d problem(s) with your gear's stats."]:format(problems)))

	local results = CU.results or {}
	if #results > 0 then
		CU:Print("  " .. L["%d upgrades from the last scan. Hover any item to see how big an upgrade it is."]:format(#results))
	end
end

local HELP = {
	L["/cu - show/hide the window"],
	L["/cu scan - full AH scan (once per 15 min); /cu scan force ignores the wait"],
	L["/cu source auto|auctionator|self - which addon does the scan"],
	L["/cu max 25g - max price per item (also 5s, 1g 50s)"],
	L["/cu min 5 - minimum improvement in percent"],
	L["/cu spec <name> - choose your spec: ticks it alone under Your specs (e.g. /cu spec fury)"],
	L["/cu tooltip on|off - price history and upgrade info on item tooltips"],
	L["/cu price <shift-click item> - an item's latest auction house price"],
	L["/cu others on|off - read scans made by other addons automatically"],
	L["/cu rich on|off - biggest upgrade within your max price (off: most upgrade per gold)"],
	L["/cu armor on|off - only the best armor type for your class"],
	L["/cu weapons both|1h|2h - which weapons to suggest for your spec: both, only one-handed (with off hand) or only two-handed"],
	L["/cu pawn <paste a string> - import a weights profile (Cheap Upgrades or Pawn string) for the current spec"],
	L["/cu pawn on|off - let Pawn value the items, with the Pawn scale chosen under Stat weights (when Pawn is installed)"],
	L["/cu weights - show weights;  /cu reset - back to default weights"],
	L["/cu stats <shift-click item> - show an item's stats and score"],
	L["/cu bags on|off - show upgrades in your bags (badge + chat alert for new gear)"],
	L["/cu quest on|off - mark the best quest reward for your spec"],
	L["/cu mem - memory used and how many items it holds"],
	L["/cu status - what Cheap Upgrades worked out lately and why, if the game lags (also under Settings > Performance report)"],
	L["/cu options - open the settings (also: left-click the minimap icon)"],
	L["/cu welcome - choose your spec again (the question shown the first time)"],
	L["/cu minimap on|off - show or hide the minimap icon"],
	L["/cu junk - sell your grey items (with a vendor open)"],
	L["/cu check - check that your gear's stats are read correctly"],
	L["/cu save - save this character for CU Alts now (/cu save reload also writes it to disk)"],
	L["/cu forget <name> - take a character off the CU Alts list (deleted, renamed or moved)"],
}

-- A Cheap Upgrades or Pawn string becomes a profile and is used right away (see Profiles.lua).
-- Returns true when it was imported.
function CU:ImportPawn(text)
	return self.Profiles:Import(text) ~= nil
end

function CU:HasImportedWeights()
	return self.Profiles:Active() ~= nil
end

-- Back to the built-in weights for the current spec (your profiles stay saved).
function CU:ResetWeights()
	self.chardb.weights = nil
	local spec = self:GetSpec()
	local p = self.Profiles:Active(spec)
	self.Profiles:SetActive(spec.key, nil)
	if self.chardb.weightModel then self.chardb.weightModel[spec.key] = nil end -- back to Current
	self:Print(L["Using the built-in weights for %s again."]:format(spec.name) .. (p and (" " .. L["Your profile \"%s\" is kept in the settings."]:format(p.name)) or ""))
	self:Evaluate()
	if self.Options then self.Options:Load() end
end

SLASH_CHEAPUPGRADES1 = "/cu"
SLASH_CHEAPUPGRADES2 = "/cheapupgrades"
SlashCmdList.CHEAPUPGRADES = function(input)
	local cmd, rest = (input or ""):match("^%s*(%S*)%s*(.-)%s*$")
	cmd = cmd:lower()
	if cmd == "" then
		CU:ToggleUI()
	elseif cmd == "scan" then
		CU:ShowUI()
		CU.Scanner:Start(rest == "force")
	elseif cmd == "source" then
		local want = rest:lower()
		if want == "auto" or CU.Scanner:GetSource(want) then
			CU.db.scanSource = want
			CU:RefreshUI()
		end
		local names = {}
		for _, src in ipairs(CU.Scanner.SOURCES) do
			names[#names + 1] = src.key .. (src.installed() and "" or (" " .. L["(not installed)"]))
		end
		CU:Print(L["Scanning with: %s (setting: %s).  Options: %s"]:format(CU.Scanner:ResolveSource().name, CU.db.scanSource, "auto, " .. table.concat(names, ", ")))
	elseif cmd == "max" then
		local c = ParseGold(rest)
		if not c then return CU:Print(L["Use e.g.: %s"]:format("/cu max 25g")) end
		CU:SetBudget(c)
		CU:Print(L["Max price set to %s."]:format(CU.Money(c)))
	elseif cmd == "min" then
		local n = tonumber(rest)
		if not n then return CU:Print(L["Use e.g.: %s"]:format("/cu min 5")) end
		CU.db.minGainPct = n
		CU:Print(L["Minimum improvement: %g%%"]:format(n))
		CU:Evaluate()
	elseif cmd == "tooltip" then
		CU.db.tooltip = (rest ~= "off")
		CU:Print(L["Tooltip info:"] .. " " .. OnOff(CU.db.tooltip))
	elseif cmd == "price" then
		if rest == "" then return CU:Print(L["Use: %s"]:format("/cu price <shift-click>")) end
		local h = CU.History:Stats(rest)
		if not h then return CU:Print(L["%s: no price history yet."]:format(rest)) end
		CU:Print(L["%s: lowest %s (%s)"]:format(rest, CU.Money(h.current), CU.History.DayText(h.day)))
	elseif cmd == "bags" then
		CU.db.bagBadges = (rest ~= "off")
		CU.db.bagAlerts = (rest ~= "off")
		CU:Print(L["Upgrade badges and alerts for your bags:"] .. " " .. OnOff(CU.db.bagBadges))
		CU.Bags:Refresh()
	elseif cmd == "options" or cmd == "config" or cmd == "settings" then
		CU.Options:Open()
	elseif cmd == "junk" then
		CU.Options:SellJunk()
	elseif cmd == "minimap" then
		CU.db.minimapIcon = (rest ~= "off")
		CU.Options:UpdateMinimap()
		CU:Print(L["Minimap icon:"] .. " " .. OnOff(CU.db.minimapIcon))
	elseif cmd == "quest" then
		CU.db.questRewards = (rest ~= "off")
		CU:Print(L["Best quest reward:"] .. " " .. OnOff(CU.db.questRewards))
	elseif cmd == "others" then
		CU.db.useOtherScans = (rest ~= "off")
		CU:Print(L["Read other addons' scans:"] .. " " .. OnOff(CU.db.useOtherScans))
	elseif cmd == "rich" then
		CU:SetRichMode(rest ~= "off")
		CU:Print(L["Rich mode (biggest upgrade within your max price):"] .. " " .. OnOff(CU.db.richMode))
	elseif cmd == "armor" then
		CU.db.strictArmor = (rest ~= "off")
		CU:Print(L["Only best armor type:"] .. " " .. OnOff(CU.db.strictArmor))
		CU:Evaluate()
	elseif cmd == "spec" then
		local list = Scoring.SPECS[CU:GetClass()] or {}
		local want = rest:lower()
		for _, spec in ipairs(list) do
			if want ~= "" and (spec.key:lower() == want or spec.name:lower():find(want, 1, true) == 1) then
				-- the ticks decide (CU:FollowTicks): choosing a spec ticks it alone under Your specs, so tooltips, bags,
				-- the settings and the AH list all follow it (it only moved the AH list before; user, 2026-11-21)
				CU.chardb.watchSpecs = { [spec.key] = true }
				CU:SetSpec(spec.key)
				if CU.Options then CU:SafeCall(CU.Options.Load, CU.Options) end
				return CU:Print(L["Spec:"] .. " " .. spec.name .. " |cffaaaaaa" .. L["(ticked under Settings > Your specs)"] .. "|r")
			end
		end
		local names, ticked = {}, {}
		for _, spec in ipairs(list) do names[#names + 1] = spec.name end
		for _, spec in ipairs(CU:GetWatchedSpecs()) do ticked[#ticked + 1] = spec.name end
		CU:Print(L["Current spec: %s.  Choose with /cu spec <name>: %s"]:format(table.concat(ticked, L[" and "]), table.concat(names, ", ")))
	elseif cmd == "pawn" and (rest == "on" or rest == "off") then
		CU.db.usePawn = rest == "on"
		if CU.db.usePawn then CU:SafeCall(Engine.NotePawnLinks) end
		CU:Print(rest == "on" and L["Pawn now values the items, with the Pawn scale chosen for the spec under Stat weights (Pawn's own one, or one you show in Pawn)."] or L["Not using Pawn's scales; built-in weights."])
		ShowWeights()
		CU:Evaluate()
	elseif cmd == "pawn" then
		if rest == "" then
			CU:Print(L["Import a weights profile: type /cu pawn and paste a Cheap Upgrades string or Pawn's Export text (or use Import in Settings > Cheap Upgrades > Stat weights). /cu reset goes back to the built-in weights."])
			return
		end
		CU:ImportPawn(rest)
	elseif cmd == "status" or cmd == "perf" then -- "perf": the first name, kept so it still works
		CU:PerfReport()
	elseif cmd == "mem" then
		local before = CU:MemoryKB()
		CU:FreeMemory()
		local after = CU:MemoryKB()
		local scan = CU:SavedScan()
		local hist, saved = 0, scan and scan.items and #scan.items or 0
		for _ in pairs(CU.History:DB()) do hist = hist + 1 end
		if before then CU:Print(("Memory: %.1f MB, %.1f MB after cleaning up."):format(before / 1024, after / 1024)) end
		CU:Print(("Items: %d from the scan in use, %d saved, %d with read stats, %d with price history."):format(
			#CU.candidates, saved, Engine.StatCacheSize(), hist))
	elseif cmd == "testlevel" then -- TEST ONLY, not in the help; remove before a release
		local n = tonumber(rest)
		CU.testLevel = (n and n >= 1 and n <= 60) and math.floor(n) or nil
		CU:Print(CU.testLevel and ("|cffff8040TEST:|r acting as level " .. CU.testLevel .. (DUAL_WIELD_CLASS[CU:GetClass()] and ", able to dual wield," or "") .. " until /reload (/cu testlevel off)")
			or "|cffff8040TEST:|r back to your own level")
		if CU.Talents and CU.Talents.Invalidate then CU.Talents:Invalidate() end
		CU:Evaluate()
	elseif cmd == "weapons" then
		local want = ({ both = "both", ["1h"] = "1h", ["2h"] = "2h", one = "1h", two = "2h" })[rest:lower()]
		if want then CU:SetWeaponPref(want) end
		local cur = CU:WeaponPref()
		CU:Print(L["Weapons for %s: %s.  Choose with /cu weapons both|1h|2h"]:format(CU:GetSpec() and CU:GetSpec().name or "?",
			cur == "1h" and L["only one-handed (and off hand)"] or cur == "2h" and L["only two-handed"] or L["both"]))
		if CU.Options and CU.Options.panel and CU.Options.Load then CU:SafeCall(CU.Options.Load, CU.Options) end
	elseif cmd == "save" then
		CU:SaveCommand(rest)
	elseif cmd == "forget" then
		if rest == "" then return CU:Print(L["Use: %s"]:format("/cu forget <name>")) end
		CU:ForgetAlt(rest)
	elseif cmd == "weights" then
		ShowWeights()
	elseif cmd == "reset" then
		CU:ResetWeights()
	elseif cmd == "welcome" then
		CU.Options:AskSpec() -- the first-time spec question, shown again
	elseif cmd == "check" then
		RunCheck()
	elseif cmd == "stats" then
		if rest == "" then return CU:Print(L["Use: %s"]:format("/cu stats <shift-click>")) end
		ExplainItem(rest)
	else
		for _, line in ipairs(HELP) do CU:Print(line) end
	end
end

---------------------------------------------------------------------------
-- Safeguards (user 2026-11-23: "Kan vi lave nogen sikkerhedsforanstaltninger der gør at CU ikke kører unødvendigt i
-- baggrunden når det ikke bliver brugt?"). What Cheap Upgrades works out by itself - gear and talent events, spells,
-- items the game loads, Pawn, live auction house prices - goes through CU:AutoRun. What you do yourself (a click,
-- typing a price, a spec button, opening the window) calls CU:Evaluate directly and is never held back.
-- 1. One run a frame: requests in a frame that already ran one become one run in the next frame, and a request that a
--    later run already covered is dropped.
-- 2. Loop brake: more than AUTO_LIMIT runs by itself in AUTO_WINDOW seconds is something repeating itself (a bug;
--    normal play stays far below: live prices are one every 2 s at most). Then the next runs wait, one every
--    BRAKE_GAP seconds at most, until nothing has asked for AUTO_WINDOW seconds. Still asking after AUTO_WINDOW
--    seconds of that: chat says so, once per session.
-- 3. /cu status (first called /cu perf): what was worked out lately and why, for a bug report (CPU report 2026-11-23 asked for a log).
---------------------------------------------------------------------------
local AUTO_LIMIT, AUTO_WINDOW, BRAKE_GAP = 20, 10, 3
local Perf = { full = 0, light = 0, auto = 0, ms = 0, slowest = 0, brakes = 0, held = 0, merged = 0, dropped = 0,
	why = {}, recent = {} }
CU.Perf = Perf
local autoTimes = {} -- when the runs by themselves of the last AUTO_WINDOW seconds started
local startSeq, fullSeq, anySeq, reqSeq = 0, 0, 0, 0 -- run counters: has a run started since the last request?
local want = { refresh = false, soon = false }
local queued, braked, told, brakeSince = false, false, false, nil
local lastRunFrame, lastAutoAt, lastRequestAt, currentWhy = nil, -math.huge, -math.huge, nil

local function Now() return GetTime and GetTime() or 0 end -- the same all through a frame
-- tests only: the brake and its chat line as at login (the test run itself asks hundreds of times within seconds)
function Perf.ResetForTest() autoTimes, braked, told, queued, brakeSince, lastAutoAt, lastRequestAt = {}, false, false, false, nil, -math.huge, -math.huge end
local function Clock() if debugprofilestop then return debugprofilestop() end return Now() * 1000 end

-- Run what was asked for (the same choice as CU:Refresh made before: everything with the window or an auction house
-- tab open, else only what tooltips, bag badges and alerts need).
local function Fire(fromBrake)
	local visible = CU.UIVisible and CU:UIVisible()
	local refresh, soon = want.refresh, want.soon
	if not visible then
		if soon then CU.listDirty = true end
		if not refresh or anySeq > reqSeq then want.refresh, want.soon = false, false; Perf.dropped = Perf.dropped + 1; return end
	elseif fullSeq > reqSeq then
		want.refresh, want.soon = false, false; Perf.dropped = Perf.dropped + 1; return -- a full run after the request saw it
	end
	-- held back by the brake: never in combat (the lag rules), look again a little later
	if fromBrake and InCombatLockdown and InCombatLockdown() then
		queued = true
		CU.After(BRAKE_GAP, function() queued = false; Fire(true) end)
		return
	end
	want.refresh, want.soon = false, false
	local now = Now()
	autoTimes[#autoTimes + 1], lastAutoAt = now, now
	Perf.auto = Perf.auto + 1
	currentWhy = CU.autoWhy or "other"
	if visible then CU:Evaluate() else CU:EvaluateLight() end
	currentWhy = nil
end

-- intent: "refresh" (gear, talents, spells, items, Pawn) or "soon" (live prices, only with a tab open).
-- why: a short word for /cu status.
function CU:AutoRun(intent, why)
	if not self.db then return end
	why = why or "other"
	Perf.why[why] = (Perf.why[why] or 0) + 1
	local now = Now()
	want[intent] = true
	reqSeq = startSeq
	self.autoWhy = why
	if braked and now - lastRequestAt > AUTO_WINDOW then braked = false end -- quiet for a while: the brake is off
	lastRequestAt = now
	while autoTimes[1] and autoTimes[1] <= now - AUTO_WINDOW do table.remove(autoTimes, 1) end
	if not braked and #autoTimes >= AUTO_LIMIT then
		braked, brakeSince = true, now
		Perf.brakes = Perf.brakes + 1
	end
	-- chat only when it goes on: a short burst (login loading your gear) slows down quietly, a loop keeps asking
	if braked and not told and now - brakeSince >= AUTO_WINDOW then
		told = true
		self:Print(L["Cheap Upgrades kept working out the same thing again and again, so it slowed itself down. Copy the report under Settings > Cheap Upgrades > Performance report (or type /cu status) and send it to the author."])
	end
	if queued then Perf.merged = Perf.merged + 1; return end -- one run is waiting already: it takes this one along
	local wait = braked and (lastAutoAt + BRAKE_GAP - now) or 0
	if wait <= 0 and lastRunFrame ~= now then return Fire(braked) end
	queued = true
	if braked then Perf.held = Perf.held + 1 else Perf.merged = Perf.merged + 1 end
	local fromBrake = braked
	CU.After(math.max(wait, 0), function() queued = false; Fire(fromBrake) end)
end

-- Whatever changed, while the window and the auction house tabs are closed only the light update runs (tooltips, bag
-- badges and alerts); with them open, everything (lag audit 2026-11-22, lag-audit-2026-11-22.md).
-- Through CU:AutoRun since 0.18.8 (one run a frame, loop brake). why: for /cu status.
function CU:Refresh(why)
	return self:AutoRun("refresh", why)
end

-- New prices seen in the auction house (Buy, Auctionator ...): with our tabs closed the list is only marked out of date;
-- with a tab open it is worked out at most once every 2 seconds (a long search used to evaluate every 0.5 s, audit #1).
local EVAL_GAP = 2
function CU:EvaluateSoon()
	if not (self.UIVisible and self:UIVisible()) then self.listDirty = true return end
	local wait = (self.lastFullEval or 0) + EVAL_GAP - GetTime()
	if wait <= 0 then return self:AutoRun("soon", "prices") end
	if self.evalScheduled then return end
	self.evalScheduled = true
	CU.After(wait, function()
		CU.evalScheduled = nil
		if CU:UIVisible() then CU:AutoRun("soon", "prices") else CU.listDirty = true end
	end)
end

-- Loot and gear changes while the window is closed (user, 2026-11-22: "loot in the open world and from quests only
-- needs comparing with the gear you wear, not with all the gear on the AH"): what tooltips, bag badges and new-gear
-- alerts use - your gear, bags, weights, hit and expertise - is worked out again, but not the auction house list (all
-- the scan's items: about 0.1-0.3 s with a big scan, a stutter on every piece of gear you looted). The list is marked
-- out of date and worked out when you open the window or the auction house tabs (CU:ShowTab).
function CU:EvaluateLight()
	if not self.db then return end
	Engine.ClearSkillCache()
	local ok, ctx = pcall(Engine.AHContext, Engine)
	if not ok then return self:Evaluate() end
	self.ctx, self.equipped = ctx, ctx.equipped
	self.specCtx = nil
	self.listDirty = true
	self:SafeCall(self.SaveCharSnapshot, self)
	self.infoCache = nil
	if self.Bags then
		self:SafeCall(self.Bags.CheckNew, self.Bags)
		self.Bags:Refresh()
	end
end

-- Every run is counted and timed for /cu status, and marks its frame for the one-run-a-frame rule (CU:AutoRun).
-- The light run can fall back to a full one: its time is counted once.
local RECENT = 200
local depth = 0
local function Timed(name, kind)
	local inner = CU[name]
	CU[name] = function(self, ...)
		depth = depth + 1
		startSeq = startSeq + 1
		anySeq = startSeq
		if kind == "full" then fullSeq = startSeq end
		lastRunFrame = Now()
		local t0 = Clock()
		local ok, r = pcall(inner, self, ...)
		depth = depth - 1
		Perf[kind] = Perf[kind] + 1
		if depth == 0 then
			local ms = Clock() - t0
			Perf.ms = Perf.ms + ms
			if ms > Perf.slowest then Perf.slowest = ms end
			local list = Perf.recent
			list[#list + 1] = { t = lastRunFrame, kind = kind, ms = ms, why = currentWhy or "you" }
			if #list > RECENT then table.remove(list, 1) end
		end
		if not ok then error(r, 0) end -- the same error as before, after the counters are right again
		return r
	end
end
Timed("Evaluate", "full")
Timed("EvaluateLight", "light")

-- /cu status: plain lines a player can paste in a comment (English on purpose, like /cu mem: they are for the author).
-- The same lines fill the box under Settings > Performance report, where they can be copied (Options:LoadPerf).
function CU:PerfLines()
	local out = {}
	local now = Now()
	local P = Perf
	local function Count(since)
		local full, light, ms, by = 0, 0, 0, {}
		for _, r in ipairs(P.recent) do
			if r.t >= now - since then
				if r.kind == "full" then full = full + 1 else light = light + 1 end
				ms = ms + r.ms
				by[r.why] = (by[r.why] or 0) + 1
			end
		end
		local parts = {}
		for k, v in pairs(by) do parts[#parts + 1] = k .. " " .. v end
		table.sort(parts)
		return full, light, ms, #parts > 0 and table.concat(parts, ", ") or "-"
	end
	local version = (C_AddOns and C_AddOns.GetAddOnMetadata or _G.GetAddOnMetadata or function() end)(ADDON, "Version")
	out[#out + 1] = (("perf %s, %d min since login"):format(tostring(version or "?"), math.floor(now / 60 - (self.perfStart or 0) / 60)))
	out[#out + 1] = (("since login: %d full, %d light (%d by itself), %.0f ms in all, slowest %.0f ms"):format(P.full, P.light, P.auto, P.ms, P.slowest))
	for _, s in ipairs({ 60, 600 }) do
		local f, l, ms, by = Count(s)
		out[#out + 1] = (("last %d s: %d full, %d light, %.0f ms; asked by: %s"):format(s, f, l, ms, by))
	end
	local asks = {}
	for k, v in pairs(P.why) do asks[#asks + 1] = k .. " " .. v end
	table.sort(asks)
	out[#out + 1] = (("requests by itself: %s; merged %d, dropped %d, brake %d (held %d)%s"):format(
		#asks > 0 and table.concat(asks, ", ") or "-", P.merged, P.dropped, P.brakes, P.held, braked and ", BRAKE ON" or ""))
	-- work outside the full runs (tooltips, bag badges, scans, price history), the most time first
	local mins = math.max(1, (now - (self.perfStart or 0)) / 60)
	local work = {}
	for name, w in pairs(CU.WorkStats or {}) do work[#work + 1] = { name, w } end
	table.sort(work, function(a, b) return a[2].ms > b[2].ms end)
	for i, e in ipairs(work) do work[i] = ("%s %d (%.0f ms, max %.1f)"):format(e[1], e[2].n, e[2].ms, e[2].max) end
	out[#out + 1] = "other work since login: " .. (#work > 0 and table.concat(work, ", ") or "-")
	-- the game events our frames got, the most first: a storm (another addon, a bug) shows here
	local evs = {}
	for name, n in pairs(CU.EventStats or {}) do evs[#evs + 1] = { name, n } end
	table.sort(evs, function(a, b) return a[2] > b[2] end)
	for i = #evs, 9, -1 do evs[i] = nil end
	for i, e in ipairs(evs) do evs[i] = ("%s %d (%.1f/min)"):format(e[1], e[2], e[2] / mins) end
	out[#out + 1] = "events since login: " .. (#evs > 0 and table.concat(evs, ", ") or "-")
	-- the last 60 s of the same: whether a storm is still going on now (user 2026-11-27)
	local function Last60(store, withMs)
		local list = {}
		for name, e in pairs(CU.RecentSum(store, 60)) do list[#list + 1] = { name, e[1], e[2] } end
		table.sort(list, function(a, b) if withMs then return a[3] > b[3] end return a[2] > b[2] end)
		for i = #list, 9, -1 do list[i] = nil end
		for i, e in ipairs(list) do list[i] = withMs and ("%s %d (%.0f ms)"):format(e[1], e[2], e[3]) or ("%s %d"):format(e[1], e[2]) end
		return #list > 0 and table.concat(list, ", ") or "-"
	end
	out[#out + 1] = "last 60 s: other work " .. Last60(CU.RecentWork, true) .. "; events " .. Last60(CU.RecentEvents)
	-- counters: timers, item loads, the auction house, scan reads, errors
	local C = CU.Counts or {}
	local timers60 = (CU.RecentSum(CU.RecentCounts, 60).timers or { 0 })[1]
	local openNow = self.ahOpen and self.ahOpenedAt and (GetTime() - self.ahOpenedAt) or 0
	out[#out + 1] = (("counts: timers %d (last 60 s %d), item loads asked %d / answered %d, AH opened %d (open %.1f min, now %.1f min), full scan reads %d / done %d (%d rows), quick scans %d, errors %d%s"):format(
		C.timers or 0, timers60, C.loadsAsked or 0, C.loadsAnswered or 0, C.ahOpens or 0, ((C.ahOpenSec or 0) + openNow) / 60,
		openNow / 60, C.readsStarted or 0, C.readsDone or 0, C.rowsRead or 0, C.quickScans or 0, C.errors or 0,
		self.lastError and (" (last: " .. tostring(self.lastError):sub(1, 120) .. ")") or ""))
	-- settings that change how much is worked out
	local specs = 0
	for _ in pairs(self.chardb and self.chardb.watchSpecs or {}) do specs = specs + 1 end
	local budget = self.GetBudget and self:GetBudget() or 0
	out[#out + 1] = (("settings: scan source %s, other addons' scans %s, rich mode %s, specs ticked %d, max price %dg"):format(
		tostring(self.db and self.db.scanSource or "?"), self.db and self.db.useOtherScans and "on" or "off",
		self.db and self.db.richMode and "on" or "off", specs, math.floor((budget or 0) / 10000)))
	local pawnQueue = CU.PawnLink and CU.PawnLink.QueueSize and CU.PawnLink.QueueSize() or 0
	out[#out + 1] = (("scan %d items, Pawn %s (queue %d), FLB weights %s, items loading %d, window %s, AH %s, bags %s, alts %s, upgrades tab %s"):format(
		#(self.candidates or {}), self.db and self.db.usePawn and "on" or "off", pawnQueue,
		self.db and self.db.useFLB and (CU.FLBLink and CU.FLBLink.Ready() and "on" or "on, not installed") or "off",
		Engine.PendingLoads and Engine.PendingLoads() or 0,
		self.UIVisible and self:UIVisible() and "open" or "closed", self.ahOpen and "open" or "closed",
		self.db and self.db.bagBadges == false and "off" or "on", self:AltsOn() and "on" or "off",
		self:UpgradesTabOn() and "on" or "off"))
	-- Pawn's own values against our stand-in (PawnLink.CompareLine), when Pawn has valued items
	out[#out + 1] = CU.PawnLink and CU.PawnLink.CompareLine and CU.PawnLink.CompareLine() or "Pawn vs own estimate: -"
	-- the setup: the game, other addons that touch the same things, and how much is saved
	local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or _G.IsAddOnLoaded
	local others = {}
	for _, name in ipairs({ "Bagnon", "BagBrother", "Baganator", "AdiBags", "ArkInventory", "EllesmereUI", "ElvUI",
		"Auctionator", "TradeSkillMaster", "Pawn", "ForeverLevelingBiS" }) do
		if loaded and loaded(name) then others[#others + 1] = name end
	end
	local build = GetBuildInfo and select(2, GetBuildInfo()) or "?"
	local kb = self:MemoryKB()
	local saved = self:SavedScan()
	local hist, alts = 0, 0
	for _ in pairs(CU.History and CU.History:DB() or {}) do hist = hist + 1 end
	for _ in pairs(self.db and self.db.chars and self.db.chars[CU.History.RealmKey()] or {}) do alts = alts + 1 end
	out[#out + 1] = ("setup: build %s, FPS %.0f, memory (Cheap Upgrades) %s, addons: %s; saved scan %d, price history %d, saved characters %d"):format(
		tostring(build), GetFramerate and GetFramerate() or 0, kb and ("%.1f MB"):format(kb / 1024) or "?",
		#others > 0 and table.concat(others, ", ") or "-", saved and saved.items and #saved.items or 0, hist, alts)
	return out
end

function CU:PerfReport()
	for _, line in ipairs(self:PerfLines()) do self:Print(line) end
	-- where to copy it from (user 2026-11-23: chat lines can't be copied in the game)
	self:Print(L["To send this to the author: Settings > Cheap Upgrades > Performance report has these lines ready to copy."])
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local gearToken, lastGear, waitForCombat = 0, nil, false
-- force: equipment or level changed for sure. Otherwise (UNIT_INVENTORY_CHANGED) only when the gear you
-- wear or carry really changed. Never in combat: evaluating thousands of items there made the game stutter.
local function GearChanged(force)
	-- debounce: equipping fires several events, and the new item's link can lag a moment
	gearToken = gearToken + 1
	local token = gearToken
	CU.After(0.3, function()
		-- before the login step: it evaluates by itself, and remembers this gear (O4)
		if token ~= gearToken or not CU.loginDone then return end
		local sig = Engine.GearSignature()
		if not force and sig == lastGear then return end
		if InCombatLockdown and InCombatLockdown() then waitForCombat = true return end
		lastGear = sig
		-- the window or an auction house tab open: everything now; otherwise only what loot needs (CU:EvaluateLight)
		CU:AutoRun("refresh", "gear") -- the same choice, through the safeguards (one run a frame, loop brake)
	end)
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("AUCTION_HOUSE_SHOW")
f:RegisterEvent("AUCTION_HOUSE_CLOSED")
f:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
f:RegisterEvent("UNIT_INVENTORY_CHANGED")
f:RegisterEvent("PLAYER_LEVEL_UP")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
pcall(f.RegisterEvent, f, "ITEM_PURCHASED") -- an auction house purchase (item ID): for an alt when bought from CU Alts
pcall(f.RegisterEvent, f, "AUCTION_HOUSE_PURCHASE_COMPLETED") -- (auction ID) after your Buy Now: also for CU Alts
pcall(f.RegisterEvent, f, "CHAT_MSG_SYSTEM") -- "You won an auction for ...": also for CU Alts
f:SetScript("OnEvent", function(cuFrame, event, arg1)
	CU.CountEvent(event, cuFrame)
	if event == "ADDON_LOADED" and arg1 == ADDON then
		CheapUpgradesDB = CheapUpgradesDB or {}
		CheapUpgradesCharDB = CheapUpgradesCharDB or {}
		-- 0.15.0: Pawn's scales are no longer used by default. Turned off once for saves from older versions
		-- (where it was on by default); turning it on again afterwards is kept.
		if not CheapUpgradesDB.pawnDefaultOff then
			CheapUpgradesDB.usePawn = false
			CheapUpgradesDB.pawnDefaultOff = true
		end
		-- 0.18.23-test1 / test2 only: a settings window pick, taken out again (user 2026-12-10)
		CheapUpgradesDB.ownSettingsWindow, CheapUpgradesDB.settingsWindow = nil, nil
		for k, v in pairs(DEFAULTS) do
			if CheapUpgradesDB[k] == nil then CheapUpgradesDB[k] = v end
		end
		CU.db, CU.chardb = CheapUpgradesDB, CheapUpgradesCharDB
	elseif event == "PLAYER_LOGIN" then
		CU.perfStart = GetTime and GetTime() or 0 -- for /cu status
		-- your Buy Now in the auction house: the auction ID, for a purchase from CU Alts (CU:AltBidPlaced)
		if hooksecurefunc and C_AuctionHouse and C_AuctionHouse.PlaceBid and not CU.bidHooked then
			CU.bidHooked = true
			hooksecurefunc(C_AuctionHouse, "PlaceBid", function(auctionID) if CU.altBuy then CU:SafeCall(CU.AltBidPlaced, CU, auctionID) end end)
		end
		-- read Auctionator's quick scan too (its default scan), not only full scans
		CU:SafeCall(CU.Scanner.HookAuctionator, CU.Scanner)
		-- the "follow level" max price is gone: keep today's value as a fixed max price
		if CU.db.autoBudget then
			CU.db.maxPrice = Scoring.AutoBudget(UnitLevel("player"))
			CU.db.autoBudget = false
		end
		-- evaluate right away (bag upgrades work without any scan), then load the saved scan
		-- Each step on its own: an error in one (shown in chat by SafeCall) must not stop the others. The
		-- welcome box goes first, so nothing before it can keep a new character from being asked.
		CU.After(3, function()
			-- data saved under an older realm key moves to today's (before anything reads or saves it)
			CU:SafeCall(CU.MergeRealmKeys, CU)
			if CU.Options then CU:SafeCall(CU.Options.MaybeAskSpec, CU.Options) end -- first time: which spec?
			CU:SafeCall(CU.FollowTicks, CU) -- a save from 0.18.1 or older can have a window spec you don't tick
			CU:SafeCall(function() lastGear = Engine.GearSignature() end)
			-- what tooltips and bags need now; the saved scan is prepared when the window or an auction house tab opens
			-- (it isn't needed before; preparing 25,000 items at every login was work for nothing, audit #2)
			CU.loginDone = true -- WeaponRules: spell events may evaluate from here on
			if CU.WeaponRules then CU.WeaponRules.ForgetSpells() end -- the spellbook is loaded by now
			CU:SafeCall(CU.Refresh, CU, "login")
			if CU.db.usePawn == true then CU:SafeCall(Engine.NotePawnLinks) end
		end)
		-- old prices out, old 14-day entries cut to their last day (in batches, after login has settled)
		CU.After(10, function() CU:SafeCall(CU.History.Prune, CU.History) end)
	elseif event == "AUCTION_HOUSE_SHOW" then
		if not CU.ahOpen then CU.Count("ahOpens"); CU.ahOpenedAt = GetTime() end
		CU.ahOpen = true
		CU:AttachAHButton()
		-- the client already has scan data (e.g. from Auctionator): use it right away
		CU.After(1, function()
			local S = CU.Scanner
			if CU.ahOpen and CU.db.useOtherScans and not S:Busy() and S.state ~= "done" and S:HasData() and not S:AlreadyRead() then
				S:ReadExisting(L["Found data from an earlier AH scan - reading it..."], L["earlier scan"])
			end
		end)
	elseif event == "AUCTION_HOUSE_CLOSED" then
		if CU.ahOpen and CU.ahOpenedAt then CU.Counts.ahOpenSec = CU.Counts.ahOpenSec + (GetTime() - CU.ahOpenedAt) end
		CU.ahOpenedAt = nil
		CU.ahOpen = false
		-- a spec clicked in the AH that you don't tick was for this visit only (CU:FollowTicks); so is a coming level
		local reset = CU:ResetLevelAhead()
		if CU.db and (CU:FollowTicks() or reset) then CU:SafeCall(CU.Evaluate, CU) end
		CU.Scanner:Abort(L["The auction house was closed - scan cancelled."])
	elseif event == "ITEM_PURCHASED" then
		if CU.db and CU.altBuy then CU:SafeCall(CU.NoteAltBuy, CU, arg1, "item") end
	elseif event == "AUCTION_HOUSE_PURCHASE_COMPLETED" then
		if CU.db and CU.altBuy then CU:SafeCall(CU.AltPurchaseCompleted, CU, arg1) end
	elseif event == "CHAT_MSG_SYSTEM" then
		if CU.db and CU.altBuy then CU:SafeCall(CU.AltWonMessage, CU, arg1) end
	elseif event == "PLAYER_EQUIPMENT_CHANGED" or event == "PLAYER_LEVEL_UP" then
		if event == "PLAYER_EQUIPMENT_CHANGED" then Engine.ForgetGearRequests() end -- new gear: worth asking the game again
		if event == "PLAYER_LEVEL_UP" then CU:ResetLevelAhead() end -- a coming level was for the level you had (GearChanged works it out)
		GearChanged(true)
	elseif event == "UNIT_INVENTORY_CHANGED" and arg1 == "player" then
		GearChanged(false)
	elseif event == "PLAYER_REGEN_ENABLED" and waitForCombat then
		waitForCombat = false
		GearChanged(true)
	end
end)
