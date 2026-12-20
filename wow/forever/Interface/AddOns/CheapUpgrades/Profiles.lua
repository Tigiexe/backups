-- Profiles.lua: your own stat weights, saved as named profiles.
--   A profile belongs to a class and a spec and is saved for the whole account, so your other characters
--   of that class can use it too. Each character remembers which profile it uses per spec (none = the
--   built-in weights). Profiles are shared as a string:
--     ( CheapUpgrades: v1: "Name": class=WARRIOR, spec=FURY, STRENGTH=1, CRIT=14.2 )
--   and Pawn strings ( Pawn: v1: "Name": Strength=1, ... ) import as a profile for the current spec.
--   A profile from Pawn (an imported Pawn string, or a copy of Pawn's scale) keeps model = "pawn": it is counted
--   the way Pawn counts (Scoring.PawnRules), also when it is shared, as "model=pawn" in the string. Your own
--   Cheap Upgrades profiles follow Cheap Upgrades' rules (user, 2026-11-21). A copy of Forever Leveling BiS's weights
--   (FLBLink.lua) keeps model = "flb" the same way ("model=flb"): its values are for one level, so no level rules.
local _, CU = ...
local L = CU.L

local Profiles = {}
CU.Profiles = Profiles

local Scoring = CU.Scoring
local MAX_NAME = 40

-- weights that are never stored: flags and values Cheap Upgrades derives itself
local function Stored(stat) return not CU.Scoring.HIDDEN[stat] end

-- Every stat a profile may hold: what any built-in table or a Pawn string can name.
local KNOWN
local function Known()
	if KNOWN then return KNOWN end
	KNOWN = {}
	for _, stat in pairs(Scoring.PAWN_TO_STAT) do KNOWN[stat] = true end
	for stat in pairs(Scoring.PCT_STATS) do KNOWN[stat] = true end -- incl. attack speed only (MELEE_HASTE)
	for _, list in pairs(Scoring.SPECS) do
		for _, spec in ipairs(list) do
			for stat in pairs(spec.weights) do if Stored(stat) then KNOWN[stat] = true end end
		end
	end
	return KNOWN
end
Profiles.Known = Known

local function DB(class)
	CU.db.profiles = CU.db.profiles or {}
	CU.db.profiles[class] = CU.db.profiles[class] or {}
	return CU.db.profiles[class]
end

-- The profiles of a class and spec, sorted by name.
function Profiles:List(class, specKey)
	local out = {}
	for _, p in ipairs(DB(class or CU:GetClass())) do
		if p.spec == specKey then out[#out + 1] = p end
	end
	table.sort(out, function(a, b) return a.name:lower() < b.name:lower() end)
	return out
end

function Profiles:Get(class, specKey, name)
	for _, p in ipairs(DB(class or CU:GetClass())) do
		if p.spec == specKey and p.name == name then return p end
	end
end

-- The profile this character uses for a spec, or nil (built-in weights).
function Profiles:Active(spec)
	spec = spec or CU:GetSpec()
	local chosen = spec and CU.chardb.profile and CU.chardb.profile[spec.key]
	return chosen and self:Get(nil, spec.key, chosen) or nil
end

function Profiles:SetActive(specKey, name)
	CU.chardb.profile = CU.chardb.profile or {}
	CU.chardb.profile[specKey] = name
end

-- The first max bytes, never ending inside a letter of more than one byte (O6).
local function Cut(text, max)
	if #text <= max then return text end
	local n = max
	while n > 0 do
		local b = text:byte(n + 1)
		if b < 128 or b > 191 then break end -- the next byte starts a letter: cutting here is fine
		n = n - 1
	end
	return text:sub(1, n)
end
local function Clean(name)
	name = tostring(name or ""):gsub("[\"%c]", ""):gsub("^%s+", ""):gsub("%s+$", "")
	return Cut(name, MAX_NAME)
end

-- A free name: "My Fury", "My Fury 2", ...
function Profiles:UniqueName(class, specKey, want)
	want = Clean(want)
	if want == "" then want = L["My profile"] end
	if not self:Get(class, specKey, want) then return want end
	for i = 2, 999 do
		local n = Cut(want, MAX_NAME - 4) .. " " .. i
		if not self:Get(class, specKey, n) then return n end
	end
end

local function CopyWeights(w)
	local out = {}
	for stat, v in pairs(w or {}) do
		if Stored(stat) and type(v) == "number" and v == v then out[stat] = v end
	end
	return out
end

-- School spell damage ("+X Frost Spell Damage") is a share of spell power, and the weights list doesn't show it
-- (player report 2026-12-03: spell power at 0, spell damage items still suggested). A profile's school weights go
-- with the spell power weight it had when it was made (schoolBase; older profiles: the built-in table's), and follow
-- its spell power from there: the factor to multiply them by, or nil (unchanged; Pawn profiles: never).
function Profiles.SchoolFactor(p, class)
	if type(p) ~= "table" or p.model == "pawn" or type(p.weights) ~= "table" then return nil end
	local sp, base = p.weights.SPELL_POWER, p.schoolBase
	if base == nil and p.spec then
		for _, s in ipairs(Scoring.SPECS[class or CU:GetClass()] or {}) do
			if s.key == p.spec then base = s.weights.SPELL_POWER end
		end
	end
	if type(base) ~= "number" or base <= 0 or type(sp) ~= "number" or sp == base then return nil end
	return sp / base
end

-- Saves a new profile (class defaults to yours) and returns it.
-- model: "pawn" for a profile counted the Pawn way, "flb" for a copy of Forever Leveling BiS's weights (its rules),
-- else nil (Cheap Upgrades' rules).
local MODELS = { pawn = true, flb = true }
function Profiles:Create(specKey, name, weights, class, model)
	if type(class) ~= "string" or not Scoring.SPECS[class] then class = CU:GetClass() end
	local p = { name = self:UniqueName(class, specKey, name), spec = specKey, weights = CopyWeights(weights),
		model = MODELS[model] and model or nil }
	-- the spell power its school weights go with (Profiles.SchoolFactor)
	if p.model ~= "pawn" and type(p.weights.SPELL_POWER) == "number" then p.schoolBase = p.weights.SPELL_POWER end
	table.insert(DB(class), p)
	return p
end

function Profiles:Delete(specKey, name)
	local list = DB(CU:GetClass())
	for i, p in ipairs(list) do
		if p.spec == specKey and p.name == name then table.remove(list, i) break end
	end
	if CU.chardb.profile and CU.chardb.profile[specKey] == name then CU.chardb.profile[specKey] = nil end
end

-- 0 is saved: without the key Scoring would work a value out from the other stats (X2). nil removes the key.
function Profiles:SetWeight(profile, stat, value)
	if not Known()[stat] then return false end
	value = tonumber(value)
	if value and (value ~= value or value < -1000 or value > 1000) then return false end
	profile.weights[stat] = value
	return true
end

-- The string to share a profile with.
function Profiles:Export(profile, class)
	local keys = {}
	for stat in pairs(profile.weights) do keys[#keys + 1] = stat end
	table.sort(keys)
	local parts = { "class=" .. (class or CU:GetClass()), "spec=" .. profile.spec }
	if MODELS[profile.model] then parts[#parts + 1] = "model=" .. profile.model end
	-- school weights as they count now (Profiles.SchoolFactor), so the string's spell power is their base on import
	local f = Profiles.SchoolFactor(profile, class)
	for _, stat in ipairs(keys) do
		local v = profile.weights[stat]
		if f and stat:find("_DAMAGE_DONE$") then v = v * f end
		parts[#parts + 1] = ("%s=%s"):format(stat, ("%.4g"):format(v))
	end
	return ('( CheapUpgrades: v1: "%s": %s )'):format(profile.name, table.concat(parts, ", "))
end

-- A Cheap Upgrades or Pawn string -> { name, class, spec, weights, unknown, pawn, model } or nil, error.
function Profiles:Parse(text)
	if type(text) ~= "string" then return nil, L["nothing pasted"] end
	text = text:gsub("^%s+", ""):gsub("%s+$", "")
	local name, body = text:match('^%(%s*CheapUpgrades:%s*v1:%s*"([^"]*)"%s*:%s*(.-)%s*%)$')
	if name then
		local out = { name = Clean(name), weights = {}, unknown = {} }
		for part in body:gmatch("[^,]+") do
			local k, v = part:match("^%s*([%w_]+)%s*=%s*(%S+)%s*$")
			if k == "class" then out.class = v:upper()
			elseif k == "spec" then out.spec = v:upper()
			elseif k == "model" then out.model = MODELS[v:lower()] and v:lower() or nil
			elseif k and tonumber(v) and Known()[k] then
				local n = tonumber(v)
				if n == n and n >= -1000 and n <= 1000 then out.weights[k] = n end
			elseif k then out.unknown[#out.unknown + 1] = k end
		end
		if not out.class or not out.spec then return nil, L["the string has no class or spec"] end
		local any = false
		for _, n in pairs(out.weights) do if n ~= 0 then any = true end end
		if not any then return nil, L["the string has no stat weights"] end
		return out
	end
	if text:find("Pawn:%s*v1:") then
		local w, n, unknown = Scoring.ParsePawn(text)
		if not w then return nil, n end
		local pawnName = text:match('Pawn:%s*v1:%s*"([^"]*)"')
		return { name = Clean(pawnName and pawnName ~= "" and pawnName or L["Pawn string"]), weights = w, unknown = unknown, pawn = true, model = "pawn" }
	end
	return nil, L["not a Cheap Upgrades or Pawn string"]
end

-- Imports a string as a new profile, named `name` (or the name in the string). A Pawn string goes to the
-- spec the Stat weights page shows (CU:SettingsSpec); a Cheap Upgrades string to its own class and spec. Used right away when it is for your
-- class. Returns the profile, or nil.
function Profiles:Import(text, name)
	local data, err = self:Parse(text)
	if data and name and Clean(name) ~= "" then data.name = Clean(name) end
	if not data then
		CU:Print(L["Import failed: %s. Paste the whole string: ( CheapUpgrades: v1: ... ) or Pawn's Export text ( Pawn: v1: ... )."]:format(tostring(err)))
		return nil
	end
	local myClass, current = CU:GetClass(), CU:SettingsSpec() -- a Pawn string goes to your ticked spec (Stat weights shows it)
	local class = data.class or myClass
	local specKey = data.spec or (current and current.key)
	local list = Scoring.SPECS[class]
	local specDef
	for _, s in ipairs(list or {}) do if s.key == specKey then specDef = s end end
	if not specDef then
		CU:Print(L["Import failed: unknown class or spec in the string (%s)."]:format(tostring(class) .. " " .. tostring(specKey)))
		return nil
	end
	local p = self:Create(specKey, data.name, data.weights, class, data.model)
	if class ~= myClass then
		local className = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]) or class:lower()
		CU:Print(L["Saved \"%s\" for %s %s. Log in a %s to use it."]:format(p.name, specDef.name, className, className))
	else
		self:SetActive(specKey, p.name)
		CU:Print(L["Imported \"%s\" for %s, and using it now. Settings > Cheap Upgrades > Stat weights to edit or switch back."]:format(p.name, specDef.name))
	end
	if #(data.unknown or {}) > 0 then CU:Print(L["Skipped: %s"]:format(table.concat(data.unknown, ", "))) end
	CU:Evaluate()
	if CU.Options then CU.Options:Load() end
	return p
end

-- Before profiles a Pawn string was saved per character and spec: it becomes a profile.
function Profiles:Migrate()
	local old = CU.chardb.custom
	if type(old) ~= "table" then return end
	for specKey, w in pairs(old) do
		if type(w) == "table" and next(w) then
			local p = self:Create(specKey, L["Imported Pawn string"], w, nil, "pawn")
			self:SetActive(specKey, p.name)
		end
	end
	CU.chardb.custom = nil
end
