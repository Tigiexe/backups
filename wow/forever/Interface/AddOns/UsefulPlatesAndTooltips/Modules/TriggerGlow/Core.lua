-- UsefulPlatesAndTooltips module TriggerGlow (experimental): a glow on the action bar button of a spell whose
-- moment has come, the way Blizzard glows a proc. Three kinds of moment (Data.lua):
--   * the target is at or below a share of its health (Execute, Hammer of Wrath)
--   * a friendly target is below a share of its health (Divine Grace)
--   * the game says the spell can be cast now (Overpower, Revenge, Mongoose Bite, Counterattack, Victory Rush)
-- Copyright (c) 2026 Ironship. GPL-3.0-or-later, see LICENSE.
--
-- The glow is a frame of ours hanging on the button. Blizzard's own alert manager is never called: it belongs
-- to secure code (our call would taint it) and its UpdateSpellAlert hides an alert whose spell is not a proc.
--
-- The target's health is hidden from addons (UnitHealth, UnitHealthMax and UnitHealthPercent return secret values,
-- in a fight and out of it). Two ways to use a hidden value without reading it:
--   * UnitHealthPercent(unit, false, curve) hands the percentage to a curve the client evaluates itself, and the
--     result goes straight into SetAlpha, which accepts a secret value: the glow is opaque at or below a share of
--     health and invisible above it (the rules of Data.lua).
--   * A StatusBar fills natively by value / maximum, both of which may be secret. The lethal glow sets a very wide
--     bar to (0, target's health) with the spell's damage as its value, hangs the glow on the end of the fill
--     and clips it to a window the size of the glow: the fill only reaches the window when the damage is at least
--     the health, so the glow only shows then. The same idea as the kill icon on the target frame.

local ADDON_NAME, BIT = ...
local ns = BIT.Module("TriggerGlow")

local DEFAULTS = {
  hp = true,              -- Execute, Hammer of Wrath
  heal = true,            -- Divine Grace
  reactive = true,        -- Overpower, Revenge, Mongoose Bite, Counterattack, Victory Rush
  dispel = true,          -- Dispel Magic, Cure Disease, Cleanse, Remove Curse...: the target has something to remove
  kill = true,            -- any direct-damage spell whose damage would finish the target (needs CastPrediction)
  killBasis = "min",      -- "min": the low end of the damage range (certain) | "avg": its middle
  killSkipTrivial = true, -- no glow while the target is at full health
  lethalOff = {},         -- [spell's English name] = true switches that spell's lethal glow off (Spells.lua)
  lethalOther = {},       -- ["~" .. client name] = true: priced spells found on the bars that Spells.lua does not list
  spells = {},            -- [rule key] = false switches one spell off
  executePct = 20,        -- the share of the enemy's health the window opens at
  healPct = 50,           -- the share of a friend's health a heal is wanted below
  needResources = false,  -- also ask the game whether the spell can be cast (enough rage, mana)
  combatOnly = false,
  style = "blizzard",     -- "blizzard" (the proc animation) | "border" (a pulsing frame)
  hpColor = "native",
  healColor = "green",
  reactiveColor = "yellow",
  dispelColor = "cyan",
  killColor = "amber",
  size = 140,             -- glow size, % of the button (Blizzard's proc glow is 140)
  opacity = 100,
  debug = false,
  log = {},
}
ns.DEFAULTS = DEFAULTS

local settings
local MAX_LOG = 150

local function trace(msg)
  if not settings then return end
  local log = settings.log
  if type(log) ~= "table" then log = {}; settings.log = log end
  log[#log + 1] = string.format("%.1f %s", GetTime and GetTime() or 0, msg)
  if #log > MAX_LOG then table.remove(log, 1) end
  if settings.debug then
    if BIT.SayModule then
      BIT.SayModule("TriggerGlow", "|cff888888" .. tostring(msg) .. "|r", "ffbb33")
    else
      print("|cffffbb33TriggerGlow|r: |cff888888" .. tostring(msg) .. "|r")
    end
  end
end
ns.trace = trace

local isSecret = BIT.IsSecret

-- A yes/no question to the client: true, false, or nil when it errors or the answer is hidden.
local function ask(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, v = pcall(fn, ...)
  if not ok or isSecret(v) or v == nil then return nil end
  return v and true or false
end

local function readNumber(obj, method)
  if type(obj[method]) ~= "function" then return nil end
  local ok, v = pcall(obj[method], obj)
  if ok and not isSecret(v) and type(v) == "number" then return v end
  return nil
end

---------------------------------------------------------------------------------------------
-- Settings in use
---------------------------------------------------------------------------------------------

local function cfg() return settings or DEFAULTS end

-- BIT.Settings hands a table default over as it is; these two belong to the saved settings alone.
local function prepareSettings()
  settings = BIT.Settings("TriggerGlow", DEFAULTS)
  for _, key in ipairs({ "spells", "log", "lethalOff", "lethalOther" }) do
    if settings[key] == DEFAULTS[key] then settings[key] = {} end
  end
  ns.settings = settings
end

local function clampNumber(v, lo, hi, fallback)
  v = tonumber(v)
  if not v or v ~= v then return fallback end
  if v < lo then return lo elseif v > hi then return hi end
  return v
end

local function opacity() return clampNumber(cfg().opacity, 10, 100, 100) / 100 end
local function ruleEnabled(rule)
  local c = cfg()
  if c[rule.group] == false then return false end
  return type(c.spells) ~= "table" or c.spells[rule.key] ~= false
end
local function rulePct(rule)
  local c = cfg()
  if rule.pctKey == "healPct" then return clampNumber(c.healPct, 5, 95, 50) end
  return clampNumber(c.executePct, 5, 60, 20)
end

local function colorOf(groupId)
  local group
  for _, g in ipairs(ns.GROUPS) do if g.id == groupId then group = g end end
  local id = group and cfg()[group.colorKey]
  local rgb = id and id ~= "native" and BIT.Looks and BIT.Looks.Rgb and BIT.Looks.Rgb(id)
  return rgb or nil
end

---------------------------------------------------------------------------------------------
-- Spell on a button
---------------------------------------------------------------------------------------------

local function spellOnSlot(slot)
  if isSecret(slot) or type(slot) ~= "number" or type(GetActionInfo) ~= "function" then return nil end
  local ok, kind, id, sub = pcall(GetActionInfo, slot)
  if not ok or isSecret(kind) or isSecret(id) or isSecret(sub) then return nil end
  if kind == "spell" and type(id) == "number" then return id end
  -- a /cast macro reports ("macro", spellID, "spell")
  if kind == "macro" and sub == "spell" and type(id) == "number" then return id end
  return nil
end

local spellNames = {}
local function nameOf(id)
  local name = spellNames[id]
  if name then return name end
  if type(C_Spell) == "table" and type(C_Spell.GetSpellName) == "function" then
    local ok, v = pcall(C_Spell.GetSpellName, id)
    if ok and not isSecret(v) and type(v) == "string" and v ~= "" then name = v end
  elseif type(GetSpellInfo) == "function" then
    local ok, v = pcall(GetSpellInfo, id)
    if ok and not isSecret(v) and type(v) == "string" and v ~= "" then name = v end
  end
  if name then spellNames[id] = name end
  return name
end

-- The client's name of every rule's spells, for a rank the data does not list.
local nameRules = {}
local nameRulesBuilt = 0
local function buildNameRules()
  local missing = 0
  for _, rule in ipairs(ns.RULES) do
    for _, id in ipairs(rule.ids) do
      local name = nameOf(id)
      if name then nameRules[name] = rule else missing = missing + 1 end
    end
  end
  nameRulesBuilt = (GetTime and GetTime() or 0)
  return missing
end

local function ruleFor(spellID)
  local rule = ns.ById[spellID]
  if rule then return rule end
  if next(nameRules) == nil or (GetTime and GetTime() - nameRulesBuilt > 30) then buildNameRules() end
  local name = nameOf(spellID)
  return name and nameRules[name] or nil
end
ns.RuleFor = ruleFor

---------------------------------------------------------------------------------------------
-- Action buttons (the same bars SpellDamageInfo draws its numbers on, found independently)
---------------------------------------------------------------------------------------------

local BAR_PREFIXES = {
  "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarLeftButton",
  "MultiBarRightButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button", "BonusActionButton",
  "MultiCastActionButton", "OverrideActionBarButton",
}

local buttons, seenButton = {}, {}
local gamepadButtons, euiButtons, labButtons, sourceSlots = {}, {}, {}, {}
local labHooked, labOwner, gamepadHosts = {}, {}, {}
local scheduleRescan

if type(BIT.Plate) == "table" and type(BIT.Plate.OnActionButtonSourcesChanged) == "function" then
  BIT.Plate.OnActionButtonSourcesChanged(function()
    if scheduleRescan then scheduleRescan() end
  end)
end

local function labLibraries()
  local libs = {}
  if type(LibStub) ~= "table" or type(LibStub.IterateLibraries) ~= "function" then return libs end
  local ok, iter, state, key = pcall(LibStub.IterateLibraries, LibStub)
  if not ok or type(iter) ~= "function" then return libs end
  for name, lib in iter, state, key do
    if type(name) == "string" and name:find("^LibActionButton%-1%.0") and type(lib) == "table" then
      libs[#libs + 1] = lib
    end
  end
  return libs
end

local function addButton(b)
  if type(b) == "table" and not seenButton[b] and type(b.GetObjectType) == "function" then
    seenButton[b] = true
    buttons[#buttons + 1] = b
  end
end

local function collectButtons()
  local prefixes, seenPrefix = {}, {}
  local function addPrefix(p)
    if type(p) == "string" and not seenPrefix[p] then
      seenPrefix[p] = true
      prefixes[#prefixes + 1] = p
    end
  end
  if type(ActionButtonUtil) == "table" and type(ActionButtonUtil.ActionBarButtonNames) == "table" then
    for _, p in ipairs(ActionButtonUtil.ActionBarButtonNames) do addPrefix(p) end
  end
  for _, p in ipairs(BAR_PREFIXES) do addPrefix(p) end
  for _, prefix in ipairs(prefixes) do
    for i = 1, 12 do addButton(_G[prefix .. i]) end
  end
  if type(EllesmereUI) == "table" or type(EABButton1) == "table" then
    for i = 1, 180 do
      local b = _G["EABButton" .. i]
      if type(b) == "table" then euiButtons[b] = true; addButton(b) end
    end
  end
  if type(BIT.Plate) == "table" and type(BIT.Plate.CollectActionButtons) == "function" then
    BIT.Plate.CollectActionButtons(function(b, getSlot)
      if type(b) == "table" then
        sourceSlots[b] = type(getSlot) == "function" and getSlot or nil
        addButton(b)
      end
    end)
  end
  for _, lib in ipairs(labLibraries()) do
    local found
    if type(lib.GetAllButtons) == "function" then
      local ok, result, state, key = pcall(lib.GetAllButtons, lib)
      if ok and type(result) == "table" then
        found = result
      elseif ok and type(result) == "function" then
        found = {}
        for b in result, state, key do found[b] = true end
      end
    end
    if not found and type(lib.buttonRegistry) == "table" then found = lib.buttonRegistry end
    if found then
      for b in pairs(found) do
        if type(b) == "table" and not seenButton[b] then labButtons[b] = true; addButton(b) end
      end
    end
    if not labHooked[lib] and type(lib.RegisterCallback) == "function" then
      labHooked[lib] = true
      pcall(lib.RegisterCallback, labOwner, "OnButtonCreated", function() scheduleRescan() end)
      pcall(lib.RegisterCallback, labOwner, "OnButtonContentsChanged", function() scheduleRescan() end)
    end
  end
  -- Forever's native crossbar keeps its buttons in page units, outside ActionButton1..12.
  local host = GamepadMainActionBarFrame
  local page = type(host) == "table" and host.PageUnit
  local bars = type(page) == "table" and page.actionBars
  if type(bars) == "table" then
    for _, bar in pairs(bars) do
      if type(bar) == "table" and type(bar.actionButtons) == "table" then
        for _, b in ipairs(bar.actionButtons) do
          if type(b) == "table" and type(b.CalculateAction) == "function" then
            gamepadButtons[b] = true
            addButton(b)
          end
        end
      end
    end
    if not gamepadHosts[host] then
      gamepadHosts[host] = true
      -- hooksecurefunc keeps our callback out of Blizzard's page-change table; the work waits for the timer.
      if type(hooksecurefunc) == "function" and type(page.OnPageChange) == "function" then
        pcall(hooksecurefunc, page, "OnPageChange", function() scheduleRescan() end)
      end
      if type(host.HookScript) == "function" then pcall(host.HookScript, host, "OnShow", function() scheduleRescan() end) end
    end
  end
end

-- ClassicConsoleGamepadUI hides Blizzard's bars and draws its own slots (children of ClassicConsoleGamepadUIBar), each
-- mirroring one native button in its `source` field. A glow on the native button would be invisible, so the slot
-- hosts the glow as well.
local mirrorKids = nil -- the frames under ClassicConsoleGamepadUIBar, listed once per collect
local function mirrorSlots()
  local list = {}
  local root = _G.ClassicConsoleGamepadUIBar
  if type(root) ~= "table" or type(root.GetChildren) ~= "function" then mirrorKids = nil return list end
  if not mirrorKids then
    local ok, children = pcall(function() return { root:GetChildren() } end)
    mirrorKids = {}
    if ok and type(children) == "table" then
      for _, child in ipairs(children) do
        if type(child) == "table" and type(child.GetObjectType) == "function" then mirrorKids[#mirrorKids + 1] = child end
      end
    end
  end
  for _, child in ipairs(mirrorKids) do
    local source = child.source
    if type(source) == "table" and not isSecret(source) then list[#list + 1] = { slot = child, source = source } end
  end
  return list
end

local function slotOf(button)
  local slot = button.action
  if not isSecret(slot) and type(slot) == "number" and slot > 0 then return slot end
  if type(button.CalculateAction) == "function" then
    local ok, value = pcall(button.CalculateAction, button)
    if ok and not isSecret(value) and type(value) == "number" and value > 0 then return value end
  end
  return nil
end

-- A LibActionButton button holds an action slot, or a spell or macro of its own.
local function labSpell(button)
  if type(button.GetAction) ~= "function" then return nil end
  local ok, kind, action = pcall(button.GetAction, button)
  if not ok or isSecret(kind) or isSecret(action) then return nil end
  if kind == "action" then
    if type(action) == "number" and action > 0 then return spellOnSlot(action) end
  elseif kind == "spell" then
    if type(action) == "number" then return action end
  elseif kind == "macro" then
    if type(action) == "number" and type(GetMacroSpell) == "function" then
      local okm, id = pcall(GetMacroSpell, action)
      if okm and not isSecret(id) and type(id) == "number" then return id end
    end
  end
  return nil
end

local function buttonSpell(button)
  if gamepadButtons[button] then
    local ok, value = pcall(button.CalculateAction, button)
    if ok and not isSecret(value) then return spellOnSlot(value) end
    return nil
  elseif euiButtons[button] then
    if type(button.GetAttribute) ~= "function" then return nil end
    local ok, value = pcall(button.GetAttribute, button, "action")
    if ok and not isSecret(value) and type(value) == "number" and value > 0 then return spellOnSlot(value) end
    return nil
  elseif sourceSlots[button] then
    local ok, value = pcall(sourceSlots[button], button)
    if ok and not isSecret(value) and type(value) == "number" and value > 0 then return spellOnSlot(value) end
    return nil
  elseif labButtons[button] then
    return labSpell(button)
  end
  return spellOnSlot(slotOf(button))
end

---------------------------------------------------------------------------------------------
-- The glow frame
---------------------------------------------------------------------------------------------

local glows = setmetatable({}, { __mode = "k" })       -- [button] = { blizzard = frame, border = frame }
local sampleGlows = setmetatable({}, { __mode = "k" }) -- the same for the frames of the settings sample

local function currentStyle()
  return cfg().style == "border" and "border" or "blizzard"
end

local function buttonSize(button)
  local w, h = readNumber(button, "GetWidth"), readNumber(button, "GetHeight")
  if not w or w < 8 then w = 45 end
  if not h or h < 8 then h = w end
  return w, h
end

-- A glow hangs above the host's own artwork and labels (ClassicConsoleGamepadUI's slots keep theirs a few levels up).
local function raise(frame, host)
  local level = readNumber(host, "GetFrameLevel")
  if level and type(frame.SetFrameLevel) == "function" then pcall(frame.SetFrameLevel, frame, level + 6) end
end

local function createGlow(button, kind)
  local f
  if kind == "blizzard" then
    local ok, frame = pcall(CreateFrame, "Frame", nil, button, "ActionButtonSpellAlertTemplate")
    if ok and type(frame) == "table" and frame.ProcLoop and frame.ProcLoopFlipbook then
      f = frame
      f.glowKind = "blizzard"
      -- Blizzard's template binds OnHide twice and never OnShow: a bar that is hidden and shown again would
      -- leave the loop stopped on its first frame.
      f:SetScript("OnShow", function(self)
        local start = self.ProcStartAnim
        if self.ProcLoop and not self.ProcLoop:IsPlaying() and not (start and start:IsPlaying()) then
          self.ProcLoop:Play()
        end
      end)
    end
  end
  if not f then
    f = CreateFrame("Frame", nil, button)
    f:Hide()
    local t = f:CreateTexture(nil, "OVERLAY")
    t:SetAllPoints()
    t:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    t:SetBlendMode("ADD")
    f.border = t
    local pulse = t:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local a = pulse:CreateAnimation("Alpha")
    a:SetFromAlpha(1)
    a:SetToAlpha(0.35)
    a:SetDuration(0.5)
    f.pulse = pulse
    f.glowKind = "border"
    f:SetScript("OnShow", function(self) if self.pulse then self.pulse:Play() end end)
    f:SetScript("OnHide", function(self) if self.pulse then self.pulse:Stop() end end)
  end
  f.on = false
  raise(f, button)
  return f
end

-- Size and tint, applied when the glow is shown and whenever a setting changed. `place` (the lethal glow's own placing)
-- is called as place(glow, width, height, detector, button).
local function styleGlow(f, button, groupId, place, detector)
  local w, h = buttonSize(button)
  local scale = clampNumber(cfg().size, 100, 250, 140) / 100
  local rgb = groupId and colorOf(groupId)
  local cr, cg, cb = rgb and rgb[1] or -1, rgb and rgb[2] or -1, rgb and rgb[3] or -1
  if f.styleKey and f.sw == w and f.sh == h and f.ss == scale and f.sr == cr and f.sg == cg and f.sb == cb then return end
  f.styleKey = true
  f.sw, f.sh, f.ss, f.sr, f.sg, f.sb = w, h, scale, cr, cg, cb
  local gw, gh = w * scale, h * scale
  if f.glowKind ~= "blizzard" then gw, gh = gw * 1.35, gh * 1.35 end
  if place then
    place(f, gw, gh, detector, button) -- the lethal glow hangs on its detector instead of on the button
  else
    f:ClearAllPoints()
    f:SetPoint("CENTER", button, "CENTER", 0, 0)
  end
  if f.glowKind == "blizzard" then
    f:SetSize(w * scale, h * scale)
    local r, g, b = 1, 1, 1
    if rgb then r, g, b = rgb[1], rgb[2], rgb[3] end
    if f.ProcStartFlipbook then f.ProcStartFlipbook:SetVertexColor(r, g, b) end
    if f.ProcLoopFlipbook then f.ProcLoopFlipbook:SetVertexColor(r, g, b) end
    if f.ProcAltGlow then f.ProcAltGlow:SetVertexColor(r, g, b) end
  else
    f:SetSize(w * scale * 1.35, h * scale * 1.35)
    local r, g, b = 1, 0.85, 0.35
    if rgb then r, g, b = rgb[1], rgb[2], rgb[3] end
    f.border:SetVertexColor(r, g, b)
  end
end

local function showGlow(f, noBurst)
  if f.on then return end
  f.on = true
  f:Show()
  if f.glowKind == "blizzard" then
    -- the burst flipbook is bigger than the glow and would be cut by the detector's window
    if f.ProcStartAnim and not noBurst then f.ProcStartAnim:Play() else f.ProcLoop:Play() end
  elseif f.pulse then
    f.pulse:Play()
  end
end

local function hideGlow(f)
  if not f.on then return end
  f.on = false
  if f.ProcStartAnim then f.ProcStartAnim:Stop() end
  if f.ProcLoop then f.ProcLoop:Stop() end
  if f.pulse then f.pulse:Stop() end
  f:Hide()
end

local function glowFor(button, store)
  store = store or glows
  local set = store[button]
  if not set then set = {}; store[button] = set end
  local kind = currentStyle()
  local f = set[kind]
  if not f then f = createGlow(button, kind); set[kind] = f end
  -- the other style never stays up
  for k, other in pairs(set) do
    if k ~= kind and other.on then hideGlow(other) end
  end
  return f
end

-- The same glow on any frame, for the settings sample: ns.SampleGlow(frame, groupId, on, alpha).
function ns.SampleGlow(frame, groupId, on, alpha)
  local f = glowFor(frame, sampleGlows)
  f.styleKey = nil
  styleGlow(f, frame, groupId)
  if on then
    showGlow(f)
    f:SetAlpha(alpha or opacity())
  else
    hideGlow(f)
  end
end

---------------------------------------------------------------------------------------------
-- What opens a window
---------------------------------------------------------------------------------------------

-- A curve the client evaluates against the target's health share: `level` at or below the share, 0 a hair above
-- it. Linear with a ramp of 0.3 % points, so it does not depend on how a step curve treats its edge.
local curves = {}
local function curveFor(pct, level)
  if type(C_CurveUtil) ~= "table" or type(C_CurveUtil.CreateCurve) ~= "function" then return nil end
  local key = string.format("%.3f/%.3f", pct, level)
  local curve = curves[key]
  if curve then return curve end
  local ok, c = pcall(C_CurveUtil.CreateCurve)
  if not ok or type(c) ~= "table" then return nil end
  if type(c.SetType) == "function" and type(Enum) == "table" and type(Enum.LuaCurveType) == "table" then
    pcall(c.SetType, c, Enum.LuaCurveType.Linear)
  end
  local edge = pct / 100
  pcall(c.AddPoint, c, 0, level)
  pcall(c.AddPoint, c, edge, level)
  pcall(c.AddPoint, c, math.min(1, edge + 0.003), 0)
  if edge + 0.003 < 1 then pcall(c.AddPoint, c, 1, 0) end
  curves[key] = c
  return c
end

local function usableNow(spellID)
  if type(C_Spell) == "table" and type(C_Spell.IsSpellUsable) == "function" then
    local ok, usable, noPower = pcall(C_Spell.IsSpellUsable, spellID)
    if ok and not isSecret(usable) and usable ~= nil then return usable and true or false, noPower and true or false end
    return nil
  end
  if type(IsUsableSpell) == "function" then
    local ok, usable, noPower = pcall(IsUsableSpell, spellID)
    if ok and not isSecret(usable) and usable ~= nil then return usable and true or false, noPower and true or false end
  end
  return nil
end

-- One update pass asks the client about the target, about combat and about the target's health once, however many
-- buttons carry a spell (ClassicConsoleGamepadUI's bars and the mirrored native bars make it a dozen or more).
local pass = nil
local function passState()
  if not pass then pass = { alphaHas = {}, alphaVal = {} } end
  return pass
end

local function targetInfo()
  local t = passState()
  if t.exists == nil then
    t.exists = ask(UnitExists, "target") == true
    if t.exists then
      t.dead = ask(UnitIsDead, "target") == true
      t.canAttack = ask(UnitCanAttack, "player", "target")
      t.canAssist = ask(UnitCanAssist, "player", "target")
      t.isSelf = ask(UnitIsUnit, "target", "player")
    end
  end
  return t
end

local function inCombat()
  local t = passState()
  if not t.combatRead then
    t.combatRead = true
    t.combat = ask(UnitAffectingCombat, "player")
  end
  return t.combat
end

-- Is "target" a unit this rule is about? Unknown answers (a hidden value) do not rule a target out.
local function targetFits(rule)
  local t = targetInfo()
  if not t.exists or t.dead then return false end
  if rule.target == "friend" then
    if t.canAssist == false then return false end
    if rule.notSelf and t.isSelf == true then return false end
  else
    if t.canAttack == false then return false end
  end
  return true
end

-- The glow's opacity for the target's health: true and a number or a secret value, or false when nothing can
-- be said. A secret value is never compared, not even with nil.
local function healthAlphaUncached(pct)
  local level = opacity()
  local curve = curveFor(pct, level)
  if curve and type(UnitHealthPercent) == "function" then
    local ok, a = pcall(UnitHealthPercent, "target", false, curve)
    if ok and (isSecret(a) or type(a) == "number") then return true, a end
  end
  -- Without the client's curve: the plain numbers, when they can be read.
  if type(UnitHealth) == "function" and type(UnitHealthMax) == "function" then
    local ok1, h = pcall(UnitHealth, "target")
    local ok2, m = pcall(UnitHealthMax, "target")
    if ok1 and ok2 and not isSecret(h) and not isSecret(m) and type(h) == "number" and type(m) == "number" and m > 0 then
      return true, (h / m * 100 <= pct) and level or 0
    end
  end
  return false
end

-- The answer for a share is kept for the rest of the update pass: Execute and its mirrors ask for the same one.
local function healthAlpha(pct)
  local t = passState()
  local has = t.alphaHas[pct]
  if has == nil then
    local h, a = healthAlphaUncached(pct)
    t.alphaHas[pct], t.alphaVal[pct] = h, a
    return h, a
  end
  return has, t.alphaVal[pct]
end
ns.HealthAlpha = healthAlpha

local active = {}      -- list of { button, spell, rule (a Data.lua rule or nil), kill (a damage prediction or nil), group, label }
local activeBy = {}    -- [button] = entry
local testUntil = 0
local ENEMY = { target = "enemy" }

-- The key of a spell's lethal switch: its English name when Spells.lua lists it (a rank missing from the ids is found
-- by the client's name of a listed one), "~" and the client's name for a priced spell the list does not know, nil
-- for a spell that is not a cast of damage at all (Spells.lua LETHAL_SKIP).
local lethalNames, lethalNamesAt = nil, 0
local function buildLethalNames()
  lethalNames, lethalNamesAt = {}, (GetTime and GetTime() or 0)
  for _, class in ipairs(ns.LETHAL_CLASSES) do
    for _, rec in ipairs(ns.LETHAL[class]) do
      local name = nameOf(rec.ids[1])
      if name then lethalNames[name] = rec end
    end
  end
  for _, id in ipairs(ns.LETHAL_SKIP.ids) do
    local name = nameOf(id)
    if name and not lethalNames[name] then lethalNames[name] = "skip" end
  end
end

local otherKeys = {} -- client name -> "~name", made once

local function lethalKey(spellID)
  if ns.LethalSkipId[spellID] then return nil end
  local rec = ns.LethalById[spellID]
  if rec then return rec.name end
  local name = nameOf(spellID)
  if not name then return nil end
  if not lethalNames or (GetTime and GetTime() or 0) - lethalNamesAt > 30 then buildLethalNames() end
  local hit = lethalNames[name]
  if hit == "skip" then return nil end
  if hit then return hit.name end
  local key = otherKeys[name]
  if not key then key = "~" .. name; otherKeys[name] = key end
  return key
end
ns.LethalKey = lethalKey
ns.SpellName = nameOf

local function lethalAllowed(key)
  local off = cfg().lethalOff
  return type(off) ~= "table" or off[key] ~= true
end
ns.LethalAllowed = lethalAllowed

-- CastPrediction's price of a spell's direct damage, { min, max, value }, or nil: a heal, a pure DoT, a utility
-- spell, or CastPrediction switched off. The same estimate the kill icon on the target frame compares.
local function predictDirect(spellID)
  local module = BIT.modules and BIT.modules.CastPrediction
  if type(module) ~= "table" or type(module.PredictDirect) ~= "function" then return nil end
  if BIT.IsRunning and not BIT.IsRunning("CastPrediction") then return nil end
  local ok, p = pcall(module.PredictDirect, spellID)
  if not ok or type(p) ~= "table" then return nil end
  local min, max, value = p.min, p.max, p.value
  if isSecret(min) or isSecret(max) or isSecret(value) then return nil end
  if type(min) ~= "number" or type(max) ~= "number" or type(value) ~= "number" or min ~= min or max ~= max
    or value ~= value or max <= 0 then return nil end
  return { min = min, max = max, value = value }
end

-- A spell's price is read from CastPrediction (it parses the spell's description) and kept: 20 seconds for a price,
-- 8 for "no price" (a description the client had not loaded yet). The refresh is spread over scans: one scan
-- spends about PRICE_SLICE_MS on it and asks for another at once when spells are left, so no single frame pays for
-- the whole bar (reading every bar spell in one scan took about 9 ms).
local PRICE_TTL, PRICE_TTL_NONE, PRICE_SLICE_MS = 20, 8, 1.5
local priceCache = {} -- spell -> { pred (a table or false), at }
function ns._pricesExpire() priceCache = {} end -- for a check that changes the prices by hand
local clock = debugprofilestop or function() return (GetTime and GetTime() or 0) * 1000 end

local function priceOf(spell, scan)
  local c = priceCache[spell]
  if c and scan.now - c.at < (c.pred and PRICE_TTL or PRICE_TTL_NONE) then return c.pred end
  if scan.spent >= PRICE_SLICE_MS then
    scan.more = true
    return c and c.pred or false
  end
  local t0 = clock()
  local pred = predictDirect(spell) or false
  scan.spent = scan.spent + (clock() - t0)
  if c then
    c.pred, c.at = pred, scan.now
  else
    priceCache[spell] = { pred = pred, at = scan.now }
  end
  return pred
end

-- Whether the entry's rule opens a window, and with which opacity (a number or a secret value).
local function windowFor(entry)
  local rule, c = entry.rule, cfg()
  if not rule or not ruleEnabled(rule) then return false end
  if c.combatOnly and inCombat() == false then return false end
  if rule.dispel then return false end -- the game's aura container decides (updateDispel)
  if not rule.target then
    if usableNow(entry.spell) == true then return true, opacity() end
    return false
  end
  if not targetFits(rule) then return false end
  if c.needResources and usableNow(entry.spell) == false then return false end
  local has, a = healthAlpha(rulePct(rule))
  if not has then return false end
  return true, a
end

---------------------------------------------------------------------------------------------
-- The lethal glow: a detector per button (see the header)
---------------------------------------------------------------------------------------------

local DETECT_WIDTH = 10000 -- the bar is this wide, so a fill short of full by 0.3% is already out of the window
local WHITE = "Interface\\Buttons\\WHITE8X8"
local detectors = setmetatable({}, { __mode = "k" }) -- [button] = { clip, bar, glows = { blizzard, border }, on }

local function detectorFor(button)
  local d = detectors[button]
  if d then return d end
  local clip = CreateFrame("Frame", nil, button)
  raise(clip, button)
  clip:SetClipsChildren(true)
  clip:Hide()
  local bar = CreateFrame("StatusBar", nil, clip)
  bar:SetStatusBarTexture(WHITE)
  bar:SetStatusBarColor(0, 0, 0, 0)
  bar:SetMinMaxValues(0, 1)
  bar:SetValue(0)
  d = { clip = clip, bar = bar, glows = {}, on = false }
  detectors[button] = d
  return d
end

local function hideDetector(d)
  if not d.on then return end
  d.on = false
  for _, g in pairs(d.glows) do hideGlow(g) end
  d.clip:Hide()
end

-- Does this entry's lethal glow have a reason to be armed? The damage is compared in the client.
local function killWanted(entry)
  local c = cfg()
  if c.kill == false or not entry.kill then return false end
  if c.combatOnly and inCombat() == false then return false end
  if not targetFits(ENEMY) then return false end
  if c.needResources and usableNow(entry.spell) == false then return false end
  return true
end

local function killDamage(entry)
  local pred = entry.kill
  local damage = cfg().killBasis == "avg" and pred.value or pred.min
  if type(damage) ~= "number" or damage ~= damage or damage <= 0 then return nil end
  return damage
end

local lastKill = setmetatable({}, { __mode = "k" })

-- Where the lethal glow hangs: the detector's clip on the button, its bar at the clip's right end, the glow at the end of
-- the fill. A function of its own: it used to be a closure made for every armed button on every update pass.
local function placeKill(f, gw, gh, d, button)
  d.clip:ClearAllPoints()
  d.clip:SetPoint("CENTER", button, "CENTER", 0, 0)
  d.clip:SetSize(gw, gh)
  d.bar:ClearAllPoints()
  d.bar:SetPoint("RIGHT", d.clip, "RIGHT", 0, 0)
  d.bar:SetSize(DETECT_WIDTH, gh)
  f:ClearAllPoints()
  f:SetPoint("RIGHT", d.bar:GetStatusBarTexture(), "RIGHT", 0, 0)
end

local function updateKill(entry, testing)
  local button = entry.button
  local d = detectors[button]
  local damage = entry.kill and killDamage(entry)
  if not testing and not (damage and killWanted(entry)) then
    if d and d.on then hideDetector(d) end
    if lastKill[button] then
      lastKill[button] = nil
      trace(string.format("kill detector off on %s", entry.name))
    end
    return
  end
  if testing and not entry.kill then
    if d and d.on then hideDetector(d) end
    return
  end
  d = d or detectorFor(button)
  local kind = currentStyle()
  local g = d.glows[kind]
  if not g then g = createGlow(d.clip, kind); d.glows[kind] = g end
  for k, other in pairs(d.glows) do
    if k ~= kind and other.on then hideGlow(other) end
  end
  styleGlow(g, button, "kill", placeKill, d)
  local alpha = opacity()
  if testing then
    d.bar:SetMinMaxValues(0, 1)
    d.bar:SetValue(1)
  else
    -- (0, health) with the damage as the value: the fill is the damage's share of the health, full when it kills.
    -- The health may be a secret value; it only goes into the bar.
    local t = passState()
    if t.healthRead == nil then
      t.healthRead = true
      t.healthOk, t.health = pcall(UnitHealth, "target", false)
    end
    local okSet = t.healthOk and pcall(d.bar.SetMinMaxValues, d.bar, 0, t.health)
    if not okSet then
      if d.on then hideDetector(d) end
      return
    end
    d.bar:SetValue(damage)
    -- At full health the share cannot be told from a weak target's (its maximum is hidden too): such a target
    -- is left alone, whatever the damage, when the setting says so.
    if cfg().killSkipTrivial ~= false then
      local has, a = healthAlpha(99.5)
      if has then alpha = a end
    end
  end
  if not d.on then
    d.clip:Show()
    showGlow(g, true)
    d.on = true
  end
  g:SetAlpha(alpha)
  if not testing and not lastKill[button] then
    lastKill[button] = true
    trace(string.format("kill detector armed on %s (damage %d)", entry.name, math.floor(damage + 0.5)))
  end
end

local lastState = setmetatable({}, { __mode = "k" })

---------------------------------------------------------------------------------------------
-- The dispel glow: the game's own aura container says when the target has something to remove
---------------------------------------------------------------------------------------------

-- Addon code cannot read a unit's auras in a fight (GetUnitAuras and the index reads throw on this client), so no
-- Lua line here knows whether the target carries a Magic debuff. A Blizzard AuraContainer (Blizzard_AuraContainer,
-- the same mechanism DoTInfo's native segments use) lists auras by dispel type itself and shows its button only
-- while one matches; the glow is a child of that button, so it appears and disappears with the aura and nothing
-- is ever read. One container per side (a friendly target's harmful effects, an enemy's beneficial ones) per
-- button, shown only while the target is on that side, so Dispel Magic does not glow for an enemy's debuffs.
local dispelBank = setmetatable({}, { __mode = "k" }) -- [host button] = { sig, rule, friend = side, enemy = side, failedAt }
local DISPEL_RETRY = 5
local DISPEL_FILTER = { friend = "HARMFUL", enemy = "HELPFUL" }
local targetStamp = 0

local function dispelMatches(bank, button, rule)
  if not bank or bank.rule ~= rule then return false end
  local w, h = buttonSize(button)
  local scale = clampNumber(cfg().size, 100, 250, 140)
  local op = clampNumber(cfg().opacity, 10, 100, 100)
  local rgb = colorOf("dispel")
  local cr, cg, cb = rgb and rgb[1] or -1, rgb and rgb[2] or -1, rgb and rgb[3] or -1
  return bank.dw == w and bank.dh == h and bank.dScale == scale and bank.dOp == op
    and bank.dr == cr and bank.dg == cg and bank.db == cb
end

local function stampDispel(bank, button)
  local w, h = buttonSize(button)
  local rgb = colorOf("dispel")
  bank.dw, bank.dh = w, h
  bank.dScale = clampNumber(cfg().size, 100, 250, 140)
  bank.dOp = clampNumber(cfg().opacity, 10, 100, 100)
  bank.dr, bank.dg, bank.db = rgb and rgb[1] or -1, rgb and rgb[2] or -1, rgb and rgb[3] or -1
end

local function makeDispelSide(button, rule, side)
  local types = rule.dispel[side]
  if type(types) ~= "table" then return nil end
  local set = {}
  for _, name in ipairs(types) do set[name] = true end
  local w, h = buttonSize(button)
  local scale = clampNumber(cfg().size, 100, 250, 140) / 100 * 1.35
  local r, g, b = 1, 0.82, 0.3
  local rgb = colorOf("dispel")
  if rgb then r, g, b = rgb[1], rgb[2], rgb[3] end
  local alpha = opacity()
  local okStrata, strata = pcall(button.GetFrameStrata, button)
  if not okStrata or isSecret(strata) then strata = nil end
  local level = readNumber(button, "GetFrameLevel")
  local container, ready, failure
  local ok, err = pcall(function()
    if C_AddOns and ask(C_AddOns.IsAddOnLoaded, "Blizzard_AuraContainer") ~= true
      and type(C_AddOns.LoadAddOn) == "function" then
      pcall(C_AddOns.LoadAddOn, "Blizzard_AuraContainer")
    end
    container = CreateFrame("AuraContainer", nil, UIParent, "CustomAuraContainerTemplate")
    container:SetSize(1, 1)
    container:SetPoint("TOPLEFT", UIParent, "TOPLEFT")
    container:SetUnit("target")
    container:AddAuraSlot("dispel" .. rule.key .. side, DISPEL_FILTER[side], {
      candidateFilters = { includeDispelTypes = set },
      initializeFrame = function(aura)
        -- The native factory swallows callback errors, so the outcome is kept here.
        ready, failure = pcall(function()
          -- Keep the AuraButton itself 1x1 off the action button and mouse-disabled: AuraButton is a <Button>
          -- with OnEnter/OnClick handlers, so covering `button` with it would swallow clicks and tooltips.
          aura:SetSize(1, 1)
          aura:SetPoint("TOPLEFT", container, "TOPLEFT")
          pcall(aura.EnableMouse, aura, false)
          pcall(aura.SetMouseClickEnabled, aura, false)
          pcall(aura.SetMouseMotionEnabled, aura, false)
          local glow = CreateFrame("Frame", nil, aura, "DisableUntrustedLayoutScriptsTemplate")
          if type(strata) == "string" then glow:SetFrameStrata(strata) end
          if level then glow:SetFrameLevel(level + 6) end
          glow:SetPoint("CENTER", button, "CENTER", 0, 0)
          glow:SetSize(w * scale, h * scale)
          glow:SetAlpha(alpha)
          local tex = glow:CreateTexture(nil, "OVERLAY")
          tex:SetAllPoints()
          tex:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
          tex:SetBlendMode("ADD")
          tex:SetVertexColor(r, g, b)
          -- the pulse is a nicety: if the restricted frame refuses an animation the border stays steady
          pcall(function()
            local pulse = tex:CreateAnimationGroup()
            pulse:SetLooping("BOUNCE")
            local a = pulse:CreateAnimation("Alpha")
            a:SetFromAlpha(1)
            a:SetToAlpha(0.35)
            a:SetDuration(0.5)
            pulse:Play()
          end)
        end)
      end,
    })
    assert(ready, failure or "the aura frame was not initialized")
    pcall(container.SetEnabled, container, false)
    pcall(container.Hide, container)
  end)
  if not ok then
    if container then pcall(container.SetEnabled, container, false); pcall(container.Hide, container) end
    trace(string.format("DISPEL %s (%s) container failed: %s", rule.key, side,
      type(err) == "string" and not isSecret(err) and err or "restricted"))
    return nil, true
  end
  return { container = container, shown = false }
end

local function retireDispel(bank)
  for _, name in ipairs({ "friend", "enemy" }) do
    local s = bank[name]
    if s and s.container then
      pcall(s.container.SetEnabled, s.container, false)
      pcall(s.container.Hide, s.container)
    end
    bank[name] = nil
  end
end

local function showSide(bank, name, shown)
  local side = bank[name]
  if not side then return end
  local c = side.container
  if side.shown ~= shown then
    local ok = pcall(c.SetEnabled, c, shown)
    ok = pcall(shown and c.Show or c.Hide, c) and ok
    if ok then
      side.shown = shown
      side.targetStamp = shown and targetStamp or nil
      if shown then pcall(c.UpdateAllAuras, c) end
      trace(string.format("DISPEL %s %s side %s", bank.rule.key, name, shown and "watching the target" or "off"))
    end
  elseif shown and side.targetStamp ~= targetStamp then
    -- CustomAuraContainerTemplate only listens to UNIT_AURA, not PLAYER_TARGET_CHANGED, so switching between two
    -- targets on the same side must ask the container to re-read the new target's auras.
    side.targetStamp = targetStamp
    pcall(c.UpdateAllAuras, c)
  end
end

local function updateDispel(entry, testing)
  local rule, button = entry.rule, entry.button
  local bank = dispelBank[button]
  local now = GetTime and GetTime() or 0
  local lockdown = ask(InCombatLockdown) == true
  local enabled = ruleEnabled(rule)
  if enabled and not lockdown then
    if bank and not dispelMatches(bank, button, rule) then
      retireDispel(bank)
      bank = nil
    end
    if not bank then
      bank = { rule = rule }
      stampDispel(bank, button)
      dispelBank[button] = bank
    end
    -- a build that failed is tried again after DISPEL_RETRY seconds, not on every update
    if not bank.built and (not bank.failedAt or now - bank.failedAt >= DISPEL_RETRY) then
      local failed = false
      for _, name in ipairs({ "friend", "enemy" }) do
        local side, didFail = makeDispelSide(button, rule, name)
        if didFail then failed = true end
        bank[name] = side
      end
      if failed then
        retireDispel(bank)
        bank.failedAt = now
      else
        bank.built, bank.failedAt = true, nil
        trace(string.format("DISPEL %s: aura container ready on %s", rule.key, entry.name))
      end
    end
  end
  if not bank then return end
  local wantFriend, wantEnemy = false, false
  if not testing and enabled and bank.rule == rule
    and not (cfg().combatOnly and inCombat() == false)
    and not (cfg().needResources and usableNow(entry.spell) == false)
    and ask(button.IsVisible, button) ~= false then
    local t = targetInfo()
    if t.exists and not t.dead then
      wantFriend = t.canAssist == true
      wantEnemy = t.canAttack == true
    end
  end
  showSide(bank, "friend", wantFriend)
  showSide(bank, "enemy", wantEnemy)
end

-- A button that no longer carries a dispel spell turns its containers off at once (even in combat, since they
-- live on UIParent) and drops them once out of combat.
local function releaseDispel(button)
  local bank = dispelBank[button]
  if not bank then return end
  showSide(bank, "friend", false)
  showSide(bank, "enemy", false)
  if ask(InCombatLockdown) ~= true then
    retireDispel(bank)
    dispelBank[button] = nil
  end
end

local function updateEntry(entry, testing)
  local on, alpha
  if testing then on, alpha = entry.rule and true or false, opacity() else on, alpha = windowFor(entry) end
  local button = entry.button
  local f = glows[button] and glows[button][currentStyle()]
  if on then
    f = glowFor(button)
    styleGlow(f, button, entry.group)
    showGlow(f)
    f:SetAlpha(alpha)
  elseif f and f.on then
    hideGlow(f)
  end
  if entry.rule and entry.rule.dispel then updateDispel(entry, testing) end
  if entry.rule and not entry.rule.dispel and lastState[button] ~= (on and true or false) then
    lastState[button] = on and true or false
    if not testing then
      trace(string.format("%s %s on %s", on and "GLOW" or "off", entry.label, entry.name))
    end
  end
  updateKill(entry, testing)
end

local function updateAll()
  pass = nil
  local testing = testUntil > (GetTime and GetTime() or 0)
  for _, entry in ipairs(active) do updateEntry(entry, testing) end
end
ns.Update = updateAll

-- The bars are listed again when an event says they changed and otherwise every COLLECT_EVERY seconds (the list of
-- LibActionButton libraries and the children of ClassicConsoleGamepadUI's bar do not change by themselves); what
-- each known button holds is read on every scan.
local collectDue, lastCollect = true, -100
local COLLECT_EVERY = 10
local dirtyScan = false -- also set by the events below

local function rescan()
  local now = GetTime and GetTime() or 0
  if collectDue or now - lastCollect >= COLLECT_EVERY then
    collectDue, lastCollect = false, now
    collectButtons()
    mirrorKids = nil
  end
  local list, by = {}, {}
  local scan = { now = now, spent = 0, more = false }
  local wantKill = cfg().kill ~= false
  local function consider(host, spell, source, isSlot)
    if not spell then return end
    local rule = ruleFor(spell)
    local pred
    if wantKill then
      local key = lethalKey(spell)
      if key then
        pred = priceOf(spell, scan)
        if pred and key:sub(1, 1) == "~" and type(settings.lethalOther) == "table" then settings.lethalOther[key] = true end
        if pred and not lethalAllowed(key) then pred = false end
      end
    end
    if rule or pred then
      local name
      if isSlot then
        name = "ClassicConsoleGamepadUI slot of " .. tostring(source:GetName() or "?")
      else
        name = tostring(host:GetName() or "button")
      end
      local entry = { button = host, rule = rule, kill = pred or nil, spell = spell, name = name,
        group = rule and rule.group or "kill", label = rule and rule.key or "kill" }
      list[#list + 1] = entry
      by[host] = entry
    end
  end
  for _, b in ipairs(buttons) do consider(b, buttonSpell(b), b, false) end
  for _, m in ipairs(mirrorSlots()) do
    if not by[m.slot] then consider(m.slot, buttonSpell(m.source), m.source, true) end
  end
  if scan.more then dirtyScan = true end -- spells left to price: the next frame takes the next slice
  -- a button that no longer carries one of the spells loses its glow
  for b, set in pairs(glows) do
    if not by[b] then
      for _, f in pairs(set) do if f.on then hideGlow(f) end end
      lastState[b] = nil
    end
  end
  for b in pairs(dispelBank) do
    if not by[b] or not by[b].rule or not by[b].rule.dispel then releaseDispel(b) end
  end
  for b, d in pairs(detectors) do
    if not by[b] or not by[b].kill then
      hideDetector(d)
      lastKill[b] = nil
    end
  end
  local changed = #list ~= #active
  if not changed then
    for i, e in ipairs(list) do
      local o = active[i]
      if not o or o.button ~= e.button or o.spell ~= e.spell or (o.kill ~= nil) ~= (e.kill ~= nil) then changed = true break end
    end
  end
  active, activeBy = list, by
  if changed then
    local names = {}
    for i, e in ipairs(list) do
      if i > 14 then names[#names + 1] = "..." break end
      names[#names + 1] = e.label .. (e.rule and e.kill and "+kill" or "") .. "=" .. e.name
    end
    trace("buttons with a glow: " .. (#list > 0 and table.concat(names, ", ") or "none"))
  end
  updateAll()
end
ns.Rescan = rescan

---------------------------------------------------------------------------------------------
-- Events and the timer
---------------------------------------------------------------------------------------------

local frame = CreateFrame("Frame")
local dirtyUpdate = false
local sinceUpdate, sinceScan = 0, 0
local UPDATE_EVERY, SCAN_EVERY = 0.1, 30
-- A pass that an event asked for (the target's health, a usable change, a shapeshift, ...) waits until this long after the last
-- pass, capping event-driven passes at 20 a second (as ShieldsInfo's EVENT_GAP does); the glows still follow within a
-- twentieth of a second, and at once when no pass ran in the last 50 ms.
local EVENT_GAP = 0.05

scheduleRescan = function() dirtyScan, collectDue = true, true end

local EVENTS = {
  "PLAYER_ENTERING_WORLD", "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR",
  "UPDATE_SHAPESHIFT_FORM", "UPDATE_OVERRIDE_ACTIONBAR", "SPELLS_CHANGED", "PLAYER_TALENT_UPDATE",
  "ACTIVE_TALENT_GROUP_CHANGED", "UPDATE_BINDINGS",
}
local UPDATE_EVENTS = {
  "PLAYER_TARGET_CHANGED", "ACTIONBAR_UPDATE_USABLE", "SPELL_UPDATE_USABLE", "PLAYER_REGEN_ENABLED",
  "PLAYER_REGEN_DISABLED", "UPDATE_SHAPESHIFT_FORMS",
}

local function register(event)
  return pcall(frame.RegisterEvent, frame, event)
end

local function onUpdate(_, elapsed)
  if not settings then return end
  sinceUpdate = sinceUpdate + elapsed
  sinceScan = sinceScan + elapsed
  if dirtyScan or sinceScan >= SCAN_EVERY then
    -- a rescan ends with a pass of its own, which already shows what the events of this frame brought
    dirtyScan, dirtyUpdate, sinceScan = false, false, 0
    rescan()
    sinceUpdate = 0
    return
  end
  if sinceUpdate >= UPDATE_EVERY or (dirtyUpdate and sinceUpdate >= EVENT_GAP) then
    dirtyUpdate, sinceUpdate = false, 0
    if #active > 0 then updateAll() end
  end
end

frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 ~= ADDON_NAME then return end
    self:UnregisterEvent("ADDON_LOADED")
    if BIT.ShouldRun and not BIT.ShouldRun("TriggerGlow") then
      ns.off = true
      self:UnregisterAllEvents()
      return
    end
    prepareSettings()
    for _, e in ipairs(EVENTS) do register(e) end
    for _, e in ipairs(UPDATE_EVENTS) do register(e) end
    -- the target's health: only the target's, not every unit's
    if not pcall(self.RegisterUnitEvent, self, "UNIT_HEALTH", "target") then register("UNIT_HEALTH") end
    pcall(self.RegisterUnitEvent, self, "UNIT_MAXHEALTH", "target")
    self:SetScript("OnUpdate", onUpdate)
    if BIT.Perf then BIT.Perf.Watch(self, "OnUpdate", "TriggerGlow") end
    dirtyScan = true
    trace(string.format("start: IsSpellUsable %s, UnitHealthPercent %s, curves %s",
      (type(C_Spell) == "table" and type(C_Spell.IsSpellUsable) == "function") and "yes" or "no",
      type(UnitHealthPercent) == "function" and "yes" or "no",
      (type(C_CurveUtil) == "table" and type(C_CurveUtil.CreateCurve) == "function") and "yes" or "no"))
    return
  end
  if not settings then return end
  if event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
    targetStamp = targetStamp + 1
  end
  for _, e in ipairs(EVENTS) do
    if event == e then dirtyScan, collectDue = true, true return end
  end
  dirtyUpdate = true
end)

---------------------------------------------------------------------------------------------
-- Settings shared with the options tab
---------------------------------------------------------------------------------------------

ns._settings = function() return settings end
ns._defaults = function() return DEFAULTS end

-- A setting changed: styles, curves and glows are drawn again.
function ns.Apply()
  curves = {}
  for _, store in ipairs({ glows, sampleGlows }) do
    for _, set in pairs(store) do
      for _, f in pairs(set) do f.styleKey = nil end
    end
  end
  if settings then
    dirtyUpdate = true
    dirtyScan = true -- the lethal switches decide which buttons are priced at all
    updateAll()
  end
  if ns.RefreshSample then ns.RefreshSample() end
end

if BIT.RegisterWaker then
  BIT.RegisterWaker("TriggerGlow", function()
    if not settings and type(BIT.Settings) == "function" then prepareSettings() end
  end)
end

---------------------------------------------------------------------------------------------
-- Test and probe
---------------------------------------------------------------------------------------------

-- Every button that carries one of the spells glows for a few seconds, whatever the target and the game say.
function ns.Test(seconds)
  if not settings then return 0 end
  collectDue = true
  rescan()
  if #active == 0 then
    BIT.Say(BIT.L("TriggerGlow: none of its spells is on your action bars (Execute, Hammer of Wrath, Divine Grace, "
      .. "Overpower, Revenge, Mongoose Bite, Counterattack, Victory Rush, or a spell with priced direct damage)."))
    return 0
  end
  testUntil = (GetTime and GetTime() or 0) + (seconds or 6)
  updateAll()
  if C_Timer and type(C_Timer.After) == "function" then
    C_Timer.After((seconds or 6) + 0.2, function() updateAll() end)
  end
  BIT.Say(string.format(BIT.L("TriggerGlow: test glow on %d button(s) for %d seconds."), #active, seconds or 6))
  return #active
end

local function shown(v)
  if v == nil then return "nil" end
  if isSecret(v) then return "secret" end
  if type(v) == "number" then return string.format("%.3f", v) end
  return tostring(v)
end

function ns.Probe()
  local lines = {}
  local function add(s) lines[#lines + 1] = s end
  if not settings then add("TriggerGlow is switched off (/reload after switching it on).") return lines end
  collectDue = true
  rescan()
  add(string.format("API: C_Spell.IsSpellUsable %s, UnitHealthPercent %s, C_CurveUtil %s, ActionButtonSpellAlertTemplate frame %s",
    (type(C_Spell) == "table" and type(C_Spell.IsSpellUsable) == "function") and "yes" or "no",
    type(UnitHealthPercent) == "function" and "yes" or "no",
    (type(C_CurveUtil) == "table" and type(C_CurveUtil.CreateCurve) == "function") and "yes" or "no",
    (function()
      local ok, f = pcall(CreateFrame, "Frame", nil, UIParent, "ActionButtonSpellAlertTemplate")
      if ok and f then f:Hide(); return f.ProcLoop and "yes" or "frame without ProcLoop" end
      return "no"
    end)()))
  add(string.format("style %s, size %s%%, opacity %s%%; target exists %s, can attack %s",
    currentStyle(), shown(cfg().size), shown(cfg().opacity),
    shown(ask(UnitExists, "target")), shown(ask(UnitCanAttack, "player", "target"))))
  add(string.format("CastPrediction (the damage prices for the lethal glow) %s",
    (BIT.IsRunning and BIT.IsRunning("CastPrediction")) and "running" or "off: no glow from damage"))
  if #active == 0 then add("no button carries a spell with a rule (Execute, Hammer of Wrath, Divine Grace, Overpower, ...) or priced direct damage") end
  for _, e in ipairs(active) do
    local line = string.format("%s: %s (spell %d, %s)", e.name, e.label, e.spell, tostring(nameOf(e.spell)))
    if e.rule then line = line .. " rule enabled " .. tostring(ruleEnabled(e.rule)) end
    local usable, noPower = usableNow(e.spell)
    line = line .. string.format(", usable %s (not enough resource %s)", shown(usable), shown(noPower))
    local pct = e.rule and e.rule.target and rulePct(e.rule) or nil
    if e.kill then
      local d = detectors[e.button]
      local damage = killDamage(e)
      line = line .. string.format(", damage %d-%d (counted %s), kill detector %s", e.kill.min, e.kill.max,
        damage and string.format("%d", math.floor(damage + 0.5)) or "none", d and d.on and "ARMED" or "idle")
      if cfg().killSkipTrivial ~= false then
        local has, a = healthAlpha(99.5)
        line = line .. string.format(", not-full-health gate %s", has and shown(a) or "n/a")
      end
    end
    if pct then
      local curve = curveFor(pct, opacity())
      local ok, a = false, nil
      if curve and type(UnitHealthPercent) == "function" then ok, a = pcall(UnitHealthPercent, "target", false, curve) end
      line = line .. string.format(", target fits %s, curve alpha %s", tostring(targetFits(e.rule and e.rule.target and e.rule or ENEMY)),
        ok and shown(a) or "n/a")
      if curve and type(curve.Evaluate) == "function" then
        local pts = {}
        for _, x in ipairs({ 0.05, pct / 100, pct / 100 + 0.01, 0.9 }) do
          local okc, y = pcall(curve.Evaluate, curve, x)
          pts[#pts + 1] = string.format("%.0f%%=%s", x * 100, okc and shown(y) or "err")
        end
        line = line .. "; curve " .. table.concat(pts, " ")
      end
    end
    if e.rule and e.rule.dispel then
      local bank = dispelBank[e.button]
      local function side(name)
        local one = bank and bank[name]
        return one and (one.shown and "on" or "off") or "-"
      end
      line = line .. string.format(", aura containers %s (friend %s, enemy %s)",
        bank and (bank.built and "built" or (bank.failedAt and "FAILED, retrying" or "not built")) or "not built",
        side("friend"), side("enemy"))
    end
    local set = glows[e.button]
    local f = set and set[currentStyle()]
    line = line .. string.format(", glow %s", f and (f.on and "UP" or "down") or "not built")
    add(line)
  end
  return lines
end

if BIT.RegisterCommand then
  BIT.RegisterCommand("glowprobe", function()
    for _, line in ipairs(ns.Probe()) do print(line) end
  end)
  BIT.RegisterCommand("glowtest", function() ns.Test(6) end)
end
