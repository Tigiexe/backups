-- UsefulPlatesAndTooltips module Range: a red X over the target while it is out of range, a green
-- checkmark while it is in range.
-- Copyright (c) 2026 Ironship. GPL-3.0-or-later, see LICENSE.
--
-- In range means: one of the spells the range is measured by reaches the target. By default
-- those are the class's main attacks (below); the settings take a spell of the player's own
-- instead. C_Spell.IsSpellInRange answers true, false, or nil when it cannot say (a spell not
-- known, a friendly target for a harmful spell); it is not one of the calls the client keeps
-- secret in combat. Where it is anyway, or every spell answers nil, nothing is shown.
--
-- The icon sits above the target's nameplate, parented to it so it moves and scales with it
-- (the DoTInfo module parents its nameplate widgets the same way on this client). Without a nameplate (nameplates off, the target off
-- screen), it sits beside the target frame, or nowhere if the settings say so.
--
-- The action bar already turns a button's key binding red while the target is out of that
-- action's range; with dimIcons on (the default) the button's icon also goes grey and dim.

local _, BIT = ...
local M = BIT.Module("Range")

local TEX_DIR = "Interface\\AddOns\\UsefulPlatesAndTooltips\\Modules\\Range\\Textures\\"
local ICON = {
  ["in"] = TEX_DIR .. "RangeIn",
  out = TEX_DIR .. "RangeOut",
}
local function rangeIcon(state)
  if BIT and BIT.Art and type(BIT.Art.Texture) == "function" then
    local p = BIT.Art.Texture(state == "in" and "rangeIn" or "rangeOut")
    if p then return p end
  end
  return ICON[state]
end
local UPDATE_INTERVAL = 0.1

local DEFAULTS = {
  showIn = true,      -- the green checkmark
  showOut = true,     -- the red X
  besideFrame = true, -- without a nameplate: beside the target frame
  frameFirst = false, -- beside the target frame even where there is a nameplate
  size = 22,
  -- Inline right row on the nameplate (y=0, aligned with kill/execute icons; auto-clears level badge & docks beside Execute).
  position = "right",
  offsetX = 0,
  offset = 0,
  spell = "",         -- a spell name or id to measure by; empty: the class's main attacks
  dimIcons = true,    -- action bar icons grey and dim while the target is out of their range
}
local POSITIONS = {
  { id = "right", label = "Right of the bar" },
  { id = "left",  label = "Left of the bar" },
  { id = "above", label = "Above the bar" },
  { id = "below", label = "Below the bar" },
}

-- The class's main attacks, by first-rank spell id (every one of them is in Forever's spellbook
-- of that class). Asked by name, so the client answers for the rank the player knows.
-- None of them may be an ability that only changes the next swing (Heroic Strike, Cleave, Raptor
-- Strike, Maul all carry that flag): a warrior 30 yards from the target was told Heroic Strike was in
-- range, while Rend, as close a reach, answered no. The other three were not tried in game; the flag
-- keeps them out.
local CLASS_SPELLS = {
  WARRIOR = { 772, 1715, 7386, 355, 100 }, -- Rend, Hamstring, Sunder Armor, Taunt; Charge while it can be used
  PALADIN = { 679, 20271 },       -- Holy Strike, Judgement
  HUNTER = { 75, 3044, 2974, 1495 }, -- Auto Shot, Arcane Shot; Wing Clip, Mongoose Bite inside Auto Shot's minimum range
  ROGUE = { 1752 },               -- Sinister Strike
  PRIEST = { 585, 589 },          -- Smite, Shadow Word: Pain
  SHAMAN = { 403, 8042 },         -- Lightning Bolt, Earth Shock
  MAGE = { 133, 116 },            -- Fireball, Frostbolt
  WARLOCK = { 686, 172 },         -- Shadow Bolt, Corruption
  DRUID = { 5176, 8921 },         -- Wrath, Moonfire
}
-- A druid in Cat Form (1) measures by Claw, in Bear or Dire Bear Form (5, 8) by Growl and Bash.
local DRUID_FORM_SPELLS = { [1] = { 1082 }, [5] = { 6795, 5211 }, [8] = { 6795, 5211 } }
-- Spells that count only while they can be used: Charge, out of combat in Battle Stance.
local WHEN_USABLE = { [100] = true }

local settings, running

local isSecret = BIT.IsSecret

-- A plain answer of a function, or nil: an error or a secret is "cannot say".
local ask = BIT.SafeCall

local function spellName(id)
  local name = ask(C_Spell and C_Spell.GetSpellName, id)
  if type(name) == "string" then return name end
  local info = ask(C_Spell and C_Spell.GetSpellInfo, id)
  if type(info) == "table" and type(info.name) == "string" then return info.name end
  return nil
end

-- The class's spell ids for now (a druid's by form).
local function classSpellIds()
  local _, class = UnitClass("player")
  local ids = CLASS_SPELLS[class or ""] or {}
  if class == "DRUID" then
    local form = ask(GetShapeshiftFormID)
    ids = DRUID_FORM_SPELLS[form or 0] or ids
  end
  return ids
end

-- The spells the range is measured by now: { name, id, whenUsable }.
local function measures()
  local custom = settings and settings.spell or ""
  if type(custom) ~= "string" then custom = "" end
  custom = custom:match("^%s*(.-)%s*$") or ""
  if custom ~= "" then
    local id = tonumber(custom)
    return { { name = id and (spellName(id) or custom) or custom, id = id } }
  end
  local list = {}
  for _, id in ipairs(classSpellIds()) do
    local name = spellName(id)
    if name then list[#list + 1] = { name = name, id = id, whenUsable = WHEN_USABLE[id] } end
  end
  return list
end

-- Their names.
function M.Spells()
  local names = {}
  for _, spell in ipairs(measures()) do names[#names + 1] = spell.name end
  return names
end

-- Can the spell be used now? Only a plain yes is a yes.
-- Charge also needs the player out of combat and the spell off cooldown: the game's own text says
-- "Cannot be used in combat", and what IsSpellUsable answers in combat or on cooldown was never read.
-- A cooldown of a second and a half or less is the global one and does not count.
local function usable(spell)
  if ask(UnitAffectingCombat, "player") == true then return false end
  if spell.id then
    local cd = ask(C_Spell and C_Spell.GetSpellCooldown, spell.id)
    local start, duration
    if type(cd) == "table" then start, duration = cd.startTime, cd.duration
    elseif type(GetSpellCooldown) == "function" then
      local ok, legacyStart, legacyDuration = pcall(GetSpellCooldown, spell.id)
      if ok then start, duration = legacyStart, legacyDuration end
    end
    if type(duration) == "number" and not isSecret(duration) and type(start) == "number" and not isSecret(start)
      and start > 0 and duration > 1.5 then
      return false
    end
  end
  local v = ask(C_Spell and C_Spell.IsSpellUsable, spell.id or spell.name)
  if v == nil and type(IsUsableSpell) == "function" then v = ask(IsUsableSpell, spell.name) end
  return v == true or v == 1
end

-- What the client says of one spell and the target: true, false or nil.
local function spellInRange(name)
  local inRange = ask(C_Spell and C_Spell.IsSpellInRange, name, "target")
  if inRange == nil and type(IsSpellInRange) == "function" then
    local v = ask(IsSpellInRange, name, "target") -- 1, 0 or nil on older clients
    if v == 1 or v == true then inRange = true elseif v == 0 or v == false then inRange = false end
  end
  return inRange
end

-- "in", "out" or nil (no target to measure, or no spell could say).
function M.Check()
  if not ask(UnitExists, "target") then return nil end
  if ask(UnitIsDeadOrGhost, "target") == true then return nil end
  -- a friendly target: the harmful spells cannot measure it; a secret answer is taken as hostile
  if ask(UnitCanAttack, "player", "target") == false then return nil end
  local sawOut = false
  for _, spell in ipairs(measures()) do
    if not spell.whenUsable or usable(spell) then
      local inRange = spellInRange(spell.name)
      if inRange == true then return "in" end
      if inRange == false then sawOut = true end
    end
  end
  return sawOut and "out" or nil
end

-- /upt rangecheck: what the client answers for each spell the class could be measured by, so a
-- wrong mark can be traced to the spell that gave it. Also asked: the next-swing abilities left
-- out, the other druid forms' spells, and Attack (6603), which every class has from level 1 and
-- which would measure melee for all of them if the game answered it honestly.
local CHECKED_TOO = { WARRIOR = { 78, 845 }, HUNTER = { 2973 }, DRUID = { 1082, 6795, 5211, 6807 } }
local CHECKED_FOR_ALL = { 6603 }
function M.Report()
  local say = BIT.Say
  local _, class = UnitClass("player")
  local ids, seen = {}, {}
  for _, list in ipairs({ classSpellIds(), CLASS_SPELLS[class or ""] or {}, CHECKED_TOO[class or ""] or {}, CHECKED_FOR_ALL }) do
    for _, id in ipairs(list) do
      if not seen[id] then seen[id] = true; ids[#ids + 1] = id end
    end
  end
  local measured = {}
  for _, spell in ipairs(measures()) do if spell.id then measured[spell.id] = true end end
  say(("range check, %s, target %s: the mark says %s"):format(tostring(class),
    tostring(ask(UnitName, "target")), tostring(M.Check())))
  for _, id in ipairs(ids) do
    local name = spellName(id)
    local info = ask(C_Spell and C_Spell.GetSpellInfo, id)
    local minR = type(info) == "table" and info.minRange or nil
    local maxR = type(info) == "table" and info.maxRange or nil
    local known = ask(IsPlayerSpell, id)
    if known == nil then known = ask(IsSpellKnown, id) end
    say(("  %d %s: known %s, range %s-%s, in range by name %s, by id %s, old call %s, usable %s%s"):format(
      id, tostring(name), tostring(known), tostring(minR), tostring(maxR),
      tostring(name and ask(C_Spell and C_Spell.IsSpellInRange, name, "target")),
      tostring(ask(C_Spell and C_Spell.IsSpellInRange, id, "target")),
      tostring(name and type(IsSpellInRange) == "function" and ask(IsSpellInRange, name, "target")),
      tostring(usable({ id = id, name = name or "" })), measured[id] and " (measured)" or ""))
  end
end
BIT.RegisterCommand("rangecheck", function() M.Report() end)

---------------------------------------------------------------------------------------------
-- The icon
---------------------------------------------------------------------------------------------

local icon, driver
local refreshEuiDimming, syncRange

-- The target's nameplate, if there is one the addon may use.
local function targetPlate()
  local plate = ask(C_NamePlate and C_NamePlate.GetNamePlateForUnit, "target")
  if type(plate) ~= "table" then return nil end
  if type(plate.IsForbidden) == "function" and plate:IsForbidden() then return nil end
  return plate
end

-- The target frame, when it is on screen to sit beside.
local function shownTargetFrame()
  local frame = BIT.Plate.UnitFrame("target")
  if type(frame) ~= "table" or type(frame.IsShown) ~= "function" or not frame:IsShown() then return nil end
  return frame
end

-- The icon takes the strata of what it is anchored to and a level well above it (the unit frame's children and a
-- plate's decorations stay under it). It used to be HIGH: over the world map and every other window that covers the
-- target frame. Read on every placement, as the client re-levels frames while they live (a clicked target frame is
-- raised). Where the layer cannot be read (Forever can answer secret values for some frames) the icon takes LOW, the
-- strata of the game's unit frames, and a level above the game's target frame (500 and what hangs under it).
local LAYER = { over = 50, fallbackLevel = 600, fallbackStrata = "LOW", maxLevel = 10000 }

local function sitOver(anchor)
  local strata = ask(anchor.GetFrameStrata, anchor)
  local level = ask(anchor.GetFrameLevel, anchor)
  icon:SetFrameStrata(type(strata) == "string" and strata or LAYER.fallbackStrata)
  icon:SetFrameLevel(type(level) == "number" and math.min(level + LAYER.over, LAYER.maxLevel) or LAYER.fallbackLevel)
end

local function anchorOnPlate(mark, plate, bar)
  local pos = settings.position or "right"
  local ox = tonumber(settings.offsetX) or 0
  local oy = tonumber(settings.offset) or 0
  local host = bar or plate
  if pos == "above" then
    if plate and BIT.Plate and type(BIT.Plate.HunterOwnsNameplate) == "function"
      and BIT.Plate.HunterOwnsNameplate(plate) then
      local hunterOffset = type(BIT.Plate.ReadOffsets) == "function" and select(1, BIT.Plate.ReadOffsets()) or -52
      local barH = (bar and ask(bar.GetHeight, bar)) or 13
      local minAbove = math.max(0, -(tonumber(hunterOffset) or -52) - barH) + 6
      if oy < minAbove then oy = minAbove end
    end
    mark:SetPoint("BOTTOM", host, "TOP", ox, oy)
  elseif pos == "below" then
    mark:SetPoint("TOP", host, "BOTTOM", ox, -4 + oy)
  elseif pos == "left" then
    mark:SetPoint("RIGHT", host, "LEFT", -4 + ox, oy)
  else
    local pad = (BIT.Plate and type(BIT.Plate.RightEdgeOffset) == "function")
      and BIT.Plate.RightEdgeOffset(plate, bar) or 4
    if plate and BIT.Plate and type(BIT.Plate.ExecuteShownOnPlate) == "function" then
      local execShown, execSize = BIT.Plate.ExecuteShownOnPlate(plate)
      if execShown then pad = pad + execSize + 4 end
    end
    mark:SetPoint("LEFT", host, "RIGHT", pad + ox, oy)
  end
end

local function place(plate)
  icon:ClearAllPoints()
  local beside = settings.frameFirst and shownTargetFrame()
  local anchor
  if beside then
    icon:SetParent(UIParent)
    icon:SetPoint("LEFT", beside, "RIGHT", 2, 8)
    anchor = beside
  elseif plate then
    local bar = BIT.Plate.HealthBar(plate)
    if not bar then return false end
    icon:SetParent(plate)
    anchorOnPlate(icon, plate, bar)
    anchor = bar
  else
    local frame = BIT.Plate.UnitFrame("target")
    if not (settings.besideFrame and type(frame) == "table") then return false end
    icon:SetParent(UIParent)
    icon:SetPoint("LEFT", frame, "RIGHT", 2, 8)
    anchor = frame
  end
  sitOver(anchor)
  return true
end

local function update()
  if not icon then return end
  local state = M.Check()
  local want = (state == "in" and settings.showIn) or (state == "out" and settings.showOut)
  if not want then icon:Hide() return end
  local plate = targetPlate()
  if not place(plate) then icon:Hide() return end
  icon:SetSize(settings.size, settings.size)
  icon.texture:SetTexture(rangeIcon(state))
  icon:Show()
  M.shown = state
end
M.Update = update

local function start()
  icon = CreateFrame("Frame", nil, UIParent)
  icon:Hide()
  icon.texture = icon:CreateTexture(nil, "OVERLAY")
  icon.texture:SetAllPoints()

  driver = CreateFrame("Frame")
  local since = 0
  driver:SetScript("OnUpdate", function(_, elapsed)
    since = since + elapsed
    if since < UPDATE_INTERVAL then return end
    since = 0
    update()
    refreshEuiDimming()
    syncRange(false)
  end)
  driver:RegisterEvent("PLAYER_TARGET_CHANGED")
  driver:RegisterEvent("NAME_PLATE_UNIT_ADDED")
  driver:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
  driver:SetScript("OnEvent", function(_, event, unit)
    refreshEuiDimming()
    syncRange(true)
    -- the plate the icon sits on is being handed to another unit: never leave the icon on it. Other
    -- plates come and go without concern.
    if event == "NAME_PLATE_UNIT_REMOVED" and icon:GetParent() ~= UIParent
      and ask(C_NamePlate and C_NamePlate.GetNamePlateForUnit, unit) == icon:GetParent() then
      icon:Hide()
      icon:SetParent(UIParent)
      return -- update() would put it back while the client still gives the target this plate
    end
    -- the OnUpdate runs only while there is a target
    driver:SetShown(ask(UnitExists, "target") == true)
    update()
  end)
  driver:SetShown(ask(UnitExists, "target") == true)
  if BIT.Perf then BIT.Perf.Watch(driver, "OnEvent", "Range") end
  if BIT.Perf then BIT.Perf.Watch(driver, "OnUpdate", "Range") end
end

---------------------------------------------------------------------------------------------
-- Action bar icons out of range
---------------------------------------------------------------------------------------------

-- Blizzard's action bar tells each button, in ActionButton_UpdateRangeIndicator (the pet bar
-- shares it), whether the target is in its action's range, and turns the key binding red when it
-- is not. The icon is coloured by the button's UpdateUsable: white, blue without the mana, grey when
-- it cannot be used. Out of range the icon is shown grey and at DIM of that colour; back in range
-- the colour comes back. UpdateUsable is hooked on each button too, as it resets the colour while
-- the target may still be out of range.
local DIM = 0.6
local seen = {}   -- every action button the range update has reached
-- button -> true while Blizzard says it is out of range. Kept here, not as a field on the button: a field written
-- onto a secure action button from addon code is tainted state on it.
local outOfRange = setmetatable({}, { __mode = "k" })
local dimmed = {} -- the ones dimmed now

-- EUI owns its range subscriptions and icon colors. Poll with the existing target
-- clock; keep cosmetic state off its secure buttons and remember every EUI repaint.
local euiDimmed = {}
local function paintEui(state)
  state.writing = true
  pcall(function()
    local scale = state.active and DIM or 1
    state.icon:SetVertexColor(state.r * scale, state.g * scale, state.b * scale, state.a)
    state.icon:SetDesaturated(state.active or state.desaturated)
  end)
  state.writing = false
end

local function plainColor(r, g, b, a)
  return not isSecret(r) and not isSecret(g) and not isSecret(b) and not isSecret(a)
    and type(r) == "number" and type(g) == "number" and type(b) == "number"
    and (a == nil or type(a) == "number")
end

local function euiState(texture)
  if type(texture.GetVertexColor) ~= "function" then return nil end
  local ok, r, g, b, a = pcall(texture.GetVertexColor, texture)
  local desaturated = ask(texture.IsDesaturated, texture)
  if not ok or not plainColor(r, g, b, a) or type(desaturated) ~= "boolean" then return nil end
  local state = { icon = texture, r = r, g = g, b = b, a = a or 1, desaturated = desaturated }
  hooksecurefunc(texture, "SetVertexColor", function(_, red, green, blue, alpha)
    if state.writing or not plainColor(red, green, blue, alpha) then return end
    state.r, state.g, state.b, state.a = red, green, blue, alpha or 1
    if state.active then paintEui(state) end
  end)
  hooksecurefunc(texture, "SetDesaturated", function(_, value)
    if state.writing or isSecret(value) or type(value) ~= "boolean" then return end
    state.desaturated = value
    if state.active then paintEui(state) end
  end)
  return state
end

refreshEuiDimming = function()
  if not running or type(EllesmereUI) ~= "table" then return end
  for _, state in pairs(euiDimmed) do state.current = false end
  local hasTarget = settings.dimIcons and ask(UnitExists, "target") == true
    and ask(UnitIsDeadOrGhost, "target") ~= true
  local rangeQuery = C_ActionBar and C_ActionBar.IsActionInRange or IsActionInRange
  for i = 1, 180 do
    local button = _G["EABButton" .. i]
    if type(button) == "table" then
      local texture = button.icon or button.Icon
      local state = euiDimmed[button]
      if state and state.icon ~= texture then
        state.active = false
        paintEui(state)
        euiDimmed[button], state = nil, nil
      end
      local out = false
      if hasTarget and ask(button.IsVisible, button) == true then
        local slot = ask(button.GetAttribute, button, "action")
        if type(slot) == "number" and slot > 0 then
          local inRange = ask(rangeQuery, slot)
          out = inRange == false or inRange == 0
        end
      end
      if not state and out and type(texture) == "table" then
        state = euiState(texture)
        euiDimmed[button] = state
      end
      if state then
        state.current = true
        if state.active ~= out then state.active = out; paintEui(state) end
      end
    end
  end
  for button, state in pairs(euiDimmed) do
    if not state.current then
      state.active = false
      paintEui(state)
      euiDimmed[button] = nil
    end
  end
end

local function dimIcon(button)
  local icon = button.icon
  if type(icon) ~= "table" or type(button.action) ~= "number" then return end
  -- Usability colors: C_ActionBar.IsUsableAction on newer clients, the classic
  -- global IsUsableAction where it does not exist (Forever). Without either,
  -- fall back to plain white: range dimming below still applies.
  local usable, noMana
  if C_ActionBar and type(C_ActionBar.IsUsableAction) == "function" then
    local ok, u, m = pcall(C_ActionBar.IsUsableAction, button.action)
    if ok and not isSecret(u) and not isSecret(m) then usable, noMana = u, m end
  elseif type(IsUsableAction) == "function" then
    local ok, u, m = pcall(IsUsableAction, button.action)
    if ok and not isSecret(u) and not isSecret(m) then usable, noMana = u, m end
  end
  local r, g, b = 1, 1, 1
  if usable == false then
    if noMana then r, g, b = 0.5, 0.5, 1 else r, g, b = 0.4, 0.4, 0.4 end
  end
  if settings.dimIcons and outOfRange[button] then
    icon:SetDesaturated(true)
    icon:SetVertexColor(r * DIM, g * DIM, b * DIM)
    dimmed[button] = true
  elseif dimmed[button] then
    dimmed[button] = nil
    -- An action locked by a level link stays grey, as Blizzard shows it.
    local locked = C_LevelLink and C_LevelLink.IsActionLocked and ask(C_LevelLink.IsActionLocked, button.action)
    icon:SetDesaturated(locked == true)
    icon:SetVertexColor(r, g, b)
  end
end

local function startDimming()
  -- The range indicator hook needs Blizzard's per-button call; usability colors
  -- resolve per API inside dimIcon (C_ActionBar where present, classic global
  -- IsUsableAction otherwise), so a missing usability API never blocks dimming.
  if type(ActionButton_UpdateRangeIndicator) ~= "function" then
    return
  end
  hooksecurefunc("ActionButton_UpdateRangeIndicator", function(button, checksRange, inRange)
    if type(button) ~= "table" or isSecret(checksRange) or isSecret(inRange) then return end
    local name = ask(button.GetName, button)
    if type(name) == "string" and name:match("^EABButton%d+$") and _G[name] == button then return end
    -- Normalize: Blizzard passes booleans, but 1/0 must read the same (0 is truthy in Lua).
    checksRange = (checksRange == true or checksRange == 1)
    inRange = (inRange == true or inRange == 1)
    outOfRange[button] = (checksRange and not inRange) and true or nil
    if not seen[button] then
      seen[button] = true
      if type(button.UpdateUsable) == "function" then hooksecurefunc(button, "UpdateUsable", dimIcon) end
    end
    dimIcon(button)
  end)
end

-- The client sends ACTION_RANGE_CHECK_UPDATE only when an action's answer changes, and a button keeps whatever the last
-- event said: after the target died, a new one was clicked, or the button was given another action (a bar page, a drag)
-- it could stay grey for a target that is in range. So the answer is asked again, for the buttons the events reached:
-- on every target change at once, and otherwise twice a second. No target or a dead one is "not out of range"; an answer that cannot be said
-- (nil or secret) leaves the state as it was; only a plain false is out, a plain true is in.
local SYNC_INTERVAL = 0.5
local syncedAt = 0
syncRange = function(force)
  if not running or not settings.dimIcons or next(seen) == nil then return end
  local now = GetTime()
  if not force and now - syncedAt < SYNC_INTERVAL then return end
  syncedAt = now
  local query = C_ActionBar and C_ActionBar.IsActionInRange or IsActionInRange
  if type(query) ~= "function" then return end
  local hasTarget = ask(UnitExists, "target") == true and ask(UnitIsDeadOrGhost, "target") ~= true
  for button in pairs(seen) do
    local action = button.action
    if type(action) == "number" then -- hidden ones too: a nameplate-style bar addon may hide the game's own buttons
      local out
      if not hasTarget then
        out = false
      else
        local ok, answer = pcall(query, action)
        -- a secret answer, an error or nil (the client cannot say, which it may do for an addon's call) says nothing: the
        -- last event stays. Only a plain yes or no changes the state.
        if ok and not isSecret(answer) and answer ~= nil then out = (answer == false or answer == 0) end
      end
      if out ~= nil and (outOfRange[button] == true) ~= out then
        outOfRange[button] = out or nil
        dimIcon(button)
      end
    end
  end
end

-- /upt rangedim: what the dimming knows about each action button the range events reached, to compare with what is
-- on screen (a button that is grey although its target is in range shows `event-out=true` or `desaturated=true` here).
BIT.RegisterCommand("rangedim", function()
  local say = BIT.Say
  local query = C_ActionBar and C_ActionBar.IsActionInRange or IsActionInRange
  local count, shown = 0, 0
  for button in pairs(seen) do
    count = count + 1
    local icon = button.icon
    local desaturated = type(icon) == "table" and ask(icon.IsDesaturated, icon)
    local answer = "-"
    if type(query) == "function" and type(button.action) == "number" then
      local ok, value = pcall(query, button.action)
      answer = (not ok and "error") or (isSecret(value) and "secret") or tostring(value)
    end
    local dot = button.RangeIndicator
    local dotShown = type(dot) == "table" and ask(dot.IsShown, dot)
    local interesting = outOfRange[button] or dimmed[button] or desaturated == true or answer == "false"
    if interesting and shown < 24 then
      shown = shown + 1
      say(string.format("%s action=%s event-out=%s dimmed=%s desaturated=%s IsActionInRange=%s visible=%s dot=%s",
        tostring(ask(button.GetName, button)), tostring(button.action), tostring(outOfRange[button] == true),
        tostring(dimmed[button] == true), tostring(desaturated), answer, tostring(ask(button.IsVisible, button)), tostring(dotShown)))
    end
  end
  say(string.format("rangedim: %d button(s) reached by range events, %d listed (event-out, dimmed, grey or out of range), target %s, dimIcons %s",
    count, shown, tostring(ask(UnitExists, "target")), tostring(settings and settings.dimIcons)))
end)

-- After the setting changes: dim or restore every button now.
function M.RefreshDimming()
  for button in pairs(seen) do dimIcon(button) end
  refreshEuiDimming()
end

---------------------------------------------------------------------------------------------
-- Start, and the settings tab
---------------------------------------------------------------------------------------------

-- Settings only: preserve existing saved profiles' legacy "above" layout without overwriting them;
-- new profiles (and Reset profile / Reset this tab) get the aligned inline-row DEFAULTS.
local function prepareRangeSettings()
  local saved = BIT.DB().modules.Range
  local legacyAbove = type(saved) == "table" and saved.position == nil and saved.offset ~= nil
  settings = BIT.Settings("Range", DEFAULTS)
  M.settings = settings
  if legacyAbove then
    settings.position = "above"
    settings.offsetX = 0
  end
  settings.version = 3
  M.settings = settings
end
if BIT.RegisterWaker then BIT.RegisterWaker("Range", prepareRangeSettings) end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, name)
  if name ~= BIT.name then return end
  self:UnregisterAllEvents()
  if not BIT.ShouldRun("Range") then return end
  prepareRangeSettings()
  running = true
  start()
  startDimming()
  M.RefreshDimming()
end)

-- A settings-only sample. These are fictitious frames, not live nameplates or
-- TargetFrame, and no measurement/runtime is started (also available while OFF).
local function buildRangePreview(parent)
  local scene = CreateFrame("Frame", nil, parent)
  scene:SetSize(560, 180)
  scene.title = scene:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  scene.title:SetPoint("TOPLEFT", 12, -4)
  scene.title:SetText(BIT.L("Range sample (not your target)"))
  scene.cases = {}
  for i, kind in ipairs({ "nameplate", "targetFrame" }) do
    local sample = { kind = kind }
    local y = i == 1 and -50 or -120
    sample.frame = CreateFrame("Frame", nil, scene)
    sample.frame:SetSize(180, 20)
    sample.frame:SetPoint("TOPLEFT", 12, y)
    sample.health = CreateFrame("StatusBar", nil, sample.frame)
    sample.health:SetAllPoints(sample.frame)
    sample.health:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    sample.health:SetStatusBarColor(0.15, 0.25, 0.35, 1)
    sample.health:SetMinMaxValues(0, 100)
    sample.health:SetValue(i == 1 and 72 or 46)
    sample.icon = scene:CreateTexture(nil, "OVERLAY")
    sample.icon:SetTexture(rangeIcon(i == 1 and "in" or "out"))
    sample.icon:SetSize(26, 26)
    if i == 1 then
      sample.icon:SetPoint("BOTTOM", sample.frame, "TOP", 0, 4)
    else
      sample.icon:SetPoint("LEFT", sample.frame, "RIGHT", 2, 8)
    end
    sample.label = scene:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    sample.label:SetPoint("TOPLEFT", 240, y)
    sample.label:SetText(i == 1 and BIT.L("In range - above nameplate") or BIT.L("Out of range - beside target frame"))
    scene.cases[i] = sample
  end
  return scene
end

local function renderRangePreview(scene, style)
  -- Allocate the painted marker bounds, not just the mock frame. Native WoW Y
  -- is positive upwards; large nameplate markers need headroom above the bar.
  local size = 26 * style.scale
  local titleHeight, labelHeight = style.fontSize * 3 + 8, style.fontSize * 4 + 8
  scene.title:ClearAllPoints()
  scene.title:SetPoint("TOPLEFT", scene, "TOPLEFT", 12, -4)
  scene.title:SetPoint("TOPRIGHT", scene, "TOPRIGHT", -12, -4)
  scene.title:SetHeight(titleHeight)
  scene.title:SetJustifyH("LEFT")
  BIT.Style.ApplyText(scene.title, style, "text")
  local cursor = 4 + titleHeight + 12
  for i, sample in ipairs(scene.cases) do
    local clusterHeight = i == 1 and size + 24 or math.max(size, 20)
    local barOffset = i == 1 and size + 4 or (clusterHeight - 20) / 2
    sample.frame:ClearAllPoints()
    sample.frame:SetPoint("TOPLEFT", scene, "TOPLEFT", 12, -(cursor + barOffset))
    sample.icon:ClearAllPoints()
    if i == 1 then
      -- The in-range icon is centered above a fixed 180px mock bar. Once the
      -- icon outgrows the bar (size > 180 at large scale), a centered anchor
      -- would paint left of the scene (native frames do not clip), so shift
      -- it right exactly enough to keep its left edge on the mock bar.
      sample.icon:SetPoint("BOTTOM", sample.frame, "TOP", math.max(0, (size - 180) / 2), 4)
    else
      sample.icon:SetPoint("LEFT", sample.frame, "RIGHT", 2, 0)
    end
    sample.icon:SetSize(size, size)
    sample.icon:SetTexture(rangeIcon(i == 1 and "in" or "out"))
    sample.icon:SetAlpha(style.opacity)
    local labelY = -(cursor + clusterHeight + 8)
    sample.label:ClearAllPoints()
    sample.label:SetPoint("TOPLEFT", scene, "TOPLEFT", 12, labelY)
    sample.label:SetPoint("TOPRIGHT", scene, "TOPRIGHT", -12, labelY)
    sample.label:SetHeight(labelHeight)
    sample.label:SetJustifyH("LEFT")
    BIT.Style.ApplyText(sample.label, style, i == 1 and "good" or "bad")
    BIT.Style.ApplyBar(sample.health, style, "muted")
    cursor = cursor + clusterHeight + 8 + labelHeight + 16
  end
  scene:SetHeight(cursor + 4)
end


-- Shared internal table for Modules/Range/Options.lua.
M._core = {
  DEFAULTS = DEFAULTS, POSITIONS = POSITIONS,
  anchorOnPlate = anchorOnPlate, buildRangePreview = buildRangePreview,
  place = place, rangeIcon = rangeIcon, renderRangePreview = renderRangePreview, update = update,
}
