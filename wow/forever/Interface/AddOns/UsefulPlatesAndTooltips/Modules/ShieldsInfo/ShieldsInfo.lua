-- UsefulPlatesAndTooltips module ShieldsInfo: the remaining absorb of a unit, as the client reports it
-- (UnitGetTotalAbsorbs), shown as an overlay on the unit's own health bar -- the player, the
-- target, the party (classic and compact party/raid frames) and every accessible nameplate.
-- There is no floating HUD: the shield dots beside the character are retired, and the
-- legacy hud/numbers/scale/mirror/preview/locked/x/y keys in saved settings are ignored
-- (never read, never cleaned).
-- Copyright (c) 2026 Ironship. GPL-3.0-or-later, see LICENSE.
--
-- The absorb value the client returns is a secret in combat: it must never be compared,
-- added, formatted into a string of its own, stored in a table key or saved. Presence is
-- all Lua may learn (via type(), which cannot reveal a value); a reading that is present
-- flows raw into the native display calls only: StatusBar:SetMinMaxValues and
-- StatusBar:SetValue. Health and absorbs are never saved anywhere.
--
-- The overlay fill is the shared absorb colour (BIT.Style role "absorb") over a fill
-- texture the settings choose: the native Blizzard WHITE8X8 ("flat") or one of the
-- module's own textures. The settings sample paints the very same look from its own
-- fixed numbers; no game reading ever reaches it. The /upt tab shows that look live on a
-- mock bar (preview on the left, tabbed settings on the right, as in DoTInfo and
-- SpellDamageInfo), so the fill, its opacity and the absorb colour can be picked while the
-- same painter runs on the live overlays.

local _, BIT = ...
local M = BIT.Module("ShieldsInfo")

local WHITE = "Interface\\Buttons\\WHITE8X8" -- the native Blizzard fill (the shared style paints it)
local UPDATE_INTERVAL = 0.2
-- Unit events are registered unfiltered because RegisterUnitEvent takes at most two unit
-- tokens; onEvent checks each event's unit against this set.
local WATCHED_UNITS = {
  player = true, target = true, focus = true,
  party1 = true, party2 = true, party3 = true, party4 = true,
}

local DEFAULTS = {
  player = true,      -- the player frame
  target = true,      -- the target frame
  focus = true,       -- the focus frame
  party = true,       -- party frames
  raid = true,        -- raid frames
  nameplates = true,  -- every accessible nameplate
  overlayAlpha = 0.5, -- Juicy: half-opacity stripes, opposite to DoT damage
  showNumber = true,        -- the remaining absorb as a number on the player, target and focus bars
  numberPosition = "left",  -- where on the bar: "left", "center" or "right"
  numberSize = 10,          -- its font size
  fillTexture = "stripes", -- the fill art the overlay wears (FILL_TEXTURES below)
}
-- Retired keys (hud, numbers, scale, mirror, preview, locked, x, y) are not
-- defaults anymore: BIT.Settings leaves saved values untouched, and this
-- module never reads them, so an old profile loads without a crash or a wipe.

-- The fill art the overlay may wear, in the order the settings offer it. "flat" is the
-- native Blizzard fill the shared style paints; the rest are plain textures (the stripes
-- tile, REPEAT, so their pattern keeps its size on a bar of any width). A saved id that
-- is not on this list reads as "flat": nothing here ever rejects a write with an error.
local TEXTURE_DIR = "Interface\\AddOns\\UsefulPlatesAndTooltips\\Modules\\ShieldsInfo\\Textures\\"
local FILL_TEXTURES = {
  { id = "flat", label = "Flat", hint = "The native Blizzard fill: just the shared absorb colour.",
    path = WHITE },
  { id = "smooth", label = "Health bar", hint = "The game's own health bar texture.",
    path = "Interface\\TargetingFrame\\UI-StatusBar" },
  { id = "raid", label = "Raid bar", hint = "The raid frames' health bar texture.",
    path = "Interface\\RaidFrame\\Raid-Bar-Hp-Fill" },
  { id = "stripes", label = "Stripes", hint = "Backslash stripes, opposite to DoT damage, that keep their size on any bar.",
    path = TEXTURE_DIR .. "Stripes.tga", tiled = true },
  { id = "shield_aura", label = "Shield aura", hint = "The module's own shield aura art.",
    path = TEXTURE_DIR .. "shield_aura.tga" },
  { id = "shield_aura_mirrored", label = "Mirrored aura",
    hint = "The shield aura art, mirrored.",
    path = TEXTURE_DIR .. "shield_aura_mirrored.tga" },
}
-- Groups for the drop-down, and every texture of the shared catalog (Core/Looks.lua) as a fill too. A status bar's fill
-- cannot fade in by gradient, so DoTInfo's gradient entry stays out.
do
  local groups = { flat = "Basic", smooth = "Blizzard", raid = "Blizzard", stripes = "Patterns",
    shield_aura = "Shield art", shield_aura_mirrored = "Shield art" }
  for i = 1, #FILL_TEXTURES do FILL_TEXTURES[i].group = groups[FILL_TEXTURES[i].id] end
  if BIT.Looks then
    FILL_TEXTURES.kind, FILL_TEXTURES.noGradient = "texture", true
    BIT.Looks.Merge(FILL_TEXTURES)
  end
end

-- The style presets under the settings: they write only the fill art and its translucency
-- (plain style numbers), never the frame switches, so a preset cannot turn a frame off.
local PRESETS = {
  { label = "Minimal", values = { fillTexture = "flat", overlayAlpha = 0.35 } },
  { label = "Classic", values = { fillTexture = "smooth", overlayAlpha = 0.6 } },
  { label = "Juicy", values = { fillTexture = "stripes", overlayAlpha = 0.5 } },
}

local settings

-- A secret value is one the client marks with issecretvalue: every comparison or table
-- index on it raises. Asked inside a pcall (as in ResourceDing/Core.lua:179-184), so a
-- client whose own check raises reads as "not secret" here, never as an error out of a
-- handler.
local isSecret = BIT.IsSecret

-- The client's answer, or nil when the API is missing, errors, or has nothing to say.
-- A secret value is a value: it is returned untouched.
local function readAbsorb(unit)
  if type(UnitGetTotalAbsorbs) ~= "function" then return nil end
  local ok, v = pcall(UnitGetTotalAbsorbs, unit)
  if not ok then return nil end
  return v
end

-- The client's answer(s), or nothing when the API is missing, errors, or has nothing to
-- say. The answers after the first are preserved too (Lua keeps the first).
local function ask(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b = pcall(fn, ...)
  if not ok then return nil end
  return a, b
end

---------------------------------------------------------------------------------------------
-- Overlays on the Blizzard unit frames
---------------------------------------------------------------------------------------------

-- healthBar -> { bar = StatusBar, unit = unit, plate = bool, party = bool, current = bool }
local overlays = setmetatable({}, { __mode = "k" })

-- Hide runs from the event handlers too, where the client refuses work on a protected
-- frame in combat: wrapped, so a refusal never takes a handler down (the tick hides the
-- overlay at the next pass anyway). Skip calling Hide (and creating closures) when already hidden.
local function hideOverlay(overlay)
  if not overlay or not overlay.shown then return end
  overlay.shown = false
  pcall(overlay.bar.Hide, overlay.bar)
end

-- The unit's health bar the module may draw on, or nil.
local function usableBar(frame)
  if type(frame) ~= "table" then return nil end
  if type(frame.IsForbidden) == "function" then
    local ok, forbidden = pcall(frame.IsForbidden, frame)
    if not ok or forbidden then return nil end
  end
  return frame
end

---------------------------------------------------------------------------------------------
-- The shared absorb look: the chosen fill texture in the shared absorb
-- colour/opacity. Styling only: the bars' raw values and every saved setting
-- stay untouched, so a style write (even while the settings are closed) never
-- disturbs gameplay data. Secret-safe by construction: Resolve/Apply never
-- read the absorb.
---------------------------------------------------------------------------------------------
-- Paints one overlay bar in the shared absorb look. The shield translucency
-- multiplies on top of the shared style: only the absorb fill turns more
-- transparent, never the underlying unit bar and never any text. Styling only:
-- every value here is a style number, never the absorb.
local ALPHA_MIN, ALPHA_MAX = 0.2, 1.0

local function clampAlpha(v)
  if type(v) ~= "number" or v ~= v then return 1.0 end
  if v < ALPHA_MIN then return ALPHA_MIN end
  if v > ALPHA_MAX then return ALPHA_MAX end
  return v
end

-- The settings the look and the sample read: the live table while the module runs, the
-- saved one otherwise, so the OFF-page sample shows the player's own choices. Reading
-- only: a missing table falls back to the defaults above, nothing is ever written here.
local function currentSettings()
  if settings then return settings end
  if type(BIT.Settings) == "function" then
    local ok, s = pcall(BIT.Settings, "ShieldsInfo", DEFAULTS)
    if ok and type(s) == "table" then return s end
  end
  return DEFAULTS
end

local function overlayAlpha()
  return clampAlpha(currentSettings().overlayAlpha)
end

-- The chosen fill art (FILL_TEXTURES), or "flat" for anything unknown. A saved id the
-- client would refuse to compare (a secret can never be written there, but a comparison
-- that raises must still not escape a paint) reads as "flat" too.
local function chosenFill()
  local id = currentSettings().fillTexture
  if type(id) == "string" and id:sub(1, 4) == "lsm:" and BIT.Looks then
    return BIT.Looks.Texture(id)
  end
  if type(id) == "string" then
    local ok, entry = pcall(function()
      for i = 1, #FILL_TEXTURES do
        if FILL_TEXTURES[i].id == id then return FILL_TEXTURES[i] end
      end
    end)
    if ok and type(entry) == "table" then return entry end
  end
  return FILL_TEXTURES[1]
end

-- Paints one overlay bar in the shared absorb look. The shield translucency
-- multiplies on top of the shared style: only the absorb fill turns more
-- transparent, never the underlying unit bar and never any text. Styling only:
-- every value here is a style number, never the absorb. The live overlays and
-- the settings sample run this same painter, so the sample can only look like
-- the real thing.
local function paintShield(bar, style)
  local entry = chosenFill()
  pcall(function()
    bar:SetStatusBarTexture(entry.path)
    -- The tiling is the texture's own: a status bar's fill is one texture region,
    -- configured here so "stripes" repeats instead of stretching (REPEAT, as in
    -- DoTInfo/Core.lua:1342-1344).
    local tex = ask(bar.GetStatusBarTexture, bar)
    if tex ~= nil and (type(tex) == "table" or type(tex) == "userdata") then
      pcall(function()
        if entry.tiled then
          tex:SetTexture(entry.path, "REPEAT", "REPEAT")
          tex:SetHorizTile(true)
          tex:SetVertTile(true)
        else
          tex:SetHorizTile(false)
          tex:SetVertTile(false)
        end
      end)
    end
  end)
  pcall(function()
    local colors = style.colors
    local c = type(colors) == "table" and (colors.absorb or colors.text) or nil
    if type(c) == "table" then
      local base = type(c[4]) == "number" and c[4] or 1
      local op = type(style.opacity) == "number" and style.opacity or 1
      if chosenFill().raw then
        bar:SetStatusBarColor(1, 1, 1, base * op * overlayAlpha()) -- a texture with colours of its own
      else
        bar:SetStatusBarColor(c[1], c[2], c[3], base * op * overlayAlpha())
      end
    end
  end)
  -- The repaint above may have dropped the bar's shape mask: put it back.
  if BIT.UI and BIT.UI.BarMask then pcall(BIT.UI.BarMask.Refresh, bar) end
end

local function styleOverlay(bar)
  if type(BIT.Style) == "table" then
    local ok, style = pcall(BIT.Style.Resolve, "ShieldsInfo")
    if ok and type(style) == "table" then
      pcall(BIT.Style.ApplyBar, bar, style, "absorb")
      paintShield(bar, style)
      return
    end
  end
  -- Degraded but visible: the chosen fill, never an error.
  pcall(function() bar:SetStatusBarTexture(chosenFill().path) end)
  if BIT.UI and BIT.UI.BarMask then pcall(BIT.UI.BarMask.Refresh, bar) end
end

-- Applies the resolved appearance style (font, outline, text color, opacity) and saved numberSize to an absorb label.
-- Touches styling only, never the text value, so it is safe to run during style callbacks even in combat.
local function styleNumber(text)
  if type(text) ~= "table" then return end
  local s = settings or DEFAULTS
  local size = tonumber(s.numberSize) or DEFAULTS.numberSize
  if size ~= size or size < 8 then size = 8 elseif size > 18 then size = 18 end
  local style
  if type(BIT.Style) == "table" and type(BIT.Style.Resolve) == "function" then
    local okStyle, resolved = pcall(BIT.Style.Resolve, "ShieldsInfo")
    if okStyle and type(resolved) == "table" then style = resolved end
  end
  local font = (style and type(style.font) == "string" and style.font ~= "" and style.font)
    or (type(GameFontHighlightSmall) == "table" and GameFontHighlightSmall:GetFont())
    or "Fonts\\FRIZQT__.TTF"
  local flags = style and style.outline or "OUTLINE"
  if flags == "NONE" then flags = "" end
  local tc = style and type(style.colors) == "table" and style.colors.text or { 1, 1, 1, 1 }
  local op = (style and type(style.opacity) == "number") and style.opacity or 1
  text:SetFont(font, size, flags)
  text:SetTextColor(tc[1], tc[2], tc[3], (tc[4] or 1) * op)
end

-- Style writes restyle the live overlays even while the settings are closed. Fully
-- guarded: the subscriber registry calls back without pcall, so nothing here
-- may error into an unrelated settings write.
local styleRev = 0
local function restyleOverlays()
  styleRev = styleRev + 1
  for _, o in pairs(overlays) do
    if type(o) == "table" and type(o.bar) == "table" then
      styleOverlay(o.bar)
      if type(o.number) == "table" then
        o.numStyleRev = nil
        pcall(styleNumber, o.number)
      end
    end
  end
end

local function onStyleChanged()
  pcall(restyleOverlays)
end

-- The overlay StatusBar on a health bar, created once and reused; nil when the bar is
-- protected or the client would not accept a child. Creation runs from the event handlers
-- as well, where the client may refuse a child of a protected bar in combat: the whole
-- build is wrapped, and a failure caches nothing (the next tick retries after the fight).
local function overlayFor(healthBar)
  if type(healthBar) ~= "table" then return nil end
  if not usableBar(healthBar) then return nil end
  local o = overlays[healthBar]
  if o then return o end
  if ask(InCombatLockdown) == true and ask(healthBar.IsProtected, healthBar) == true then return nil end
  local ok, bar = pcall(function()
    local b = CreateFrame("StatusBar", nil, healthBar)
    b:SetAllPoints(healthBar)
    b:SetFrameLevel((healthBar:GetFrameLevel() or 0) + 1)
    styleOverlay(b)
    -- The frame's own HealthBarMask keeps the fill inside the visible bar.
    if BIT.UI and BIT.UI.BarMask then BIT.UI.BarMask.ApplyToBar(b, healthBar, true) end
    b:Hide()
    return b
  end)
  if not ok or type(bar) ~= "table" then return nil end
  o = { bar = bar, unit = nil, plate = false, party = false, current = false, edge = false, shown = false }
  overlays[healthBar] = o
  return o
end

-- The remaining absorb as a number (idea from Shield Aura Forever, MIT): the value goes straight from the
-- client into the font string, so it also shows in combat, where it is secret. Lua never reads, compares or
-- formats it itself. Only on the big frames: a party, raid or nameplate bar has no room for it.
local NUMBER_UNITS = { player = true, target = true, focus = true }

local function applyNumber(holder, bar, anchor, value)
  local text = holder.number
  if not text then
    text = bar:CreateFontString(nil, "OVERLAY")
    holder.number = text
  end
  local s = settings or DEFAULTS
  local pos, size = s.numberPosition, s.numberSize
  if holder.numStyleRev ~= styleRev or holder.numSize ~= size then
    styleNumber(text)
    holder.numStyleRev, holder.numSize = styleRev, size
  end
  if holder.numAnchor ~= anchor or holder.numPos ~= pos then
    text:ClearAllPoints()
    -- Against the health bar, not the overlay: next to a DoT marker the overlay is only a thin edge.
    if pos == "left" then text:SetPoint("LEFT", anchor, "LEFT", 3, 0)
    elseif pos == "center" then text:SetPoint("CENTER", anchor, "CENTER", 0, 0)
    else text:SetPoint("RIGHT", anchor, "RIGHT", -3, 0) end
    holder.numAnchor, holder.numPos = anchor, pos
  end
  if C_StringUtil and type(C_StringUtil.TruncateWhenZero) == "function" then
    text:SetText(C_StringUtil.TruncateWhenZero(value))
  else
    text:SetFormattedText("%.0f", value)
  end
  if not holder.numShown then
    text:Show()
    holder.numShown = true
  end
end

local function paintNumber(holder, bar, anchor, value, wanted)
  if not wanted then
    if holder.number and holder.numShown ~= false then
      holder.numShown = false
      pcall(holder.number.Hide, holder.number)
    end
    return
  end
  pcall(applyNumber, holder, bar, anchor, value)
end

-- A DoT marker already paints the fill. The shield then keeps a thin edge along the top
-- so both stay readable. With no DoT marker the overlay covers the bar, as before.
local function applyOverlayMode(o, edge)
  edge = edge and true or false
  if o.edge == edge then return end
  local bar = o.bar
  local healthBar = type(bar.GetParent) == "function" and bar:GetParent() or nil
  if type(healthBar) ~= "table" then return end
  bar:ClearAllPoints()
  if edge then
    bar:SetPoint("TOPLEFT", healthBar, "TOPLEFT", 0, 0)
    bar:SetPoint("TOPRIGHT", healthBar, "TOPRIGHT", 0, 0)
    bar:SetHeight(BIT.Plate and BIT.Plate.SHIELD_EDGE or 4)
  else
    bar:SetAllPoints(healthBar)
  end
  -- The thin top edge sits on the frame's border art; only the full overlay takes the mask.
  if BIT.UI and BIT.UI.BarMask then BIT.UI.BarMask.ApplyToBar(bar, healthBar, not edge) end
  o.edge = edge
end

-- One unit's remaining absorb on one health bar. Raw values go to the native setters only;
-- a missing reading hides the overlay, never invents a value, and an overlay is
-- only ever created when there is a value to show. Presence is all Lua may learn:
-- type() cannot reveal a combat-secret value, so a secret absorb (or health pool)
-- flows on without one Lua comparison; only a proven-plain reading may be
-- compared, and a depleted plain shield hides like any missing one.
local function applyBar(o, unit, healthBar, absorb, maxHealth)
  -- EUI can change fill direction on the same bar when its profile changes.
  local orientation = ask(healthBar.GetOrientation, healthBar)
  if isSecret(orientation) or (orientation ~= "VERTICAL" and orientation ~= "HORIZONTAL") then
    orientation = "HORIZONTAL"
  end
  local reverse = ask(healthBar.GetReverseFill, healthBar)
  if isSecret(reverse) or type(reverse) ~= "boolean" then reverse = orientation == "VERTICAL" end
  if o.orientation ~= orientation then o.bar:SetOrientation(orientation); o.orientation = orientation end
  if o.reverse ~= reverse then o.bar:SetReverseFill(reverse); o.reverse = reverse end
  local dotOn = BIT.Plate and type(BIT.Plate.DotOnUnit) == "function" and BIT.Plate.DotOnUnit(unit)
  applyOverlayMode(o, dotOn == true)
  o.bar:SetMinMaxValues(0, maxHealth)
  o.bar:SetValue(absorb)
  if not o.shown then
    o.bar:Show()
    o.shown = true
  end
  paintNumber(o, o.bar, healthBar, absorb, (settings or DEFAULTS).showNumber and NUMBER_UNITS[unit] or false)
end

local function updateBar(unit, healthBar, enabled)
  local o = type(healthBar) == "table" and overlays[healthBar] or nil
  if not o and enabled and type(healthBar) == "table" and not isSecret(unit) and type(unit) == "string"
      and ask(InCombatLockdown) ~= true then
    o = overlayFor(healthBar)
  end
  if type(healthBar) ~= "table" or not enabled or isSecret(unit) or type(unit) ~= "string" then
    hideOverlay(o)
    return
  end
  if (unit == "target" or unit == "focus") and type(UnitExists) == "function" and ask(UnitExists, unit) == false then
    hideOverlay(o)
    return
  end
  local absorb = readAbsorb(unit)
  if type(absorb) == "nil" then hideOverlay(o) return end
  local plain = nil
  if not isSecret(absorb) then plain = absorb end
  if plain ~= nil and (type(plain) ~= "number" or plain <= 0) then hideOverlay(o) return end
  local maxHealth = ask(UnitHealthMax, unit)
  if type(maxHealth) == "nil" then hideOverlay(o) return end
  if not o then
    o = overlayFor(healthBar)
    if not o then return end
  end
  o.current = true
  local ok = pcall(applyBar, o, unit, healthBar, absorb, maxHealth)
  if not ok then
    o.shown = true
    hideOverlay(o)
  end
end

-- The real primary layout (PlayerFrame.Content...HealthBarsContainer.HealthBar; the primary
-- frame XML nests the bar inside HealthBarsContainer, and PlayerFrameContainer is only a
-- sibling layer), then the old direct child, then the classic .HealthBar (Era/beta
-- parentKey="HealthBar"), then the legacy small key, then the global the vanilla
-- client keeps instead of a frame field.
local function playerBar()
  if BIT.Plate and BIT.Plate.UnitFrame then return select(2, BIT.Plate.UnitFrame("player")) end
  local pf = _G.PlayerFrame
  if type(pf) == "table" then
  if type(pf.PlayerFrameContent) == "table"
    and type(pf.PlayerFrameContent.PlayerFrameContentMain) == "table"
    and type(pf.PlayerFrameContent.PlayerFrameContentMain.HealthBarsContainer) == "table"
    and type(pf.PlayerFrameContent.PlayerFrameContentMain.HealthBarsContainer.HealthBar) == "table" then
    return pf.PlayerFrameContent.PlayerFrameContentMain.HealthBarsContainer.HealthBar
  end
  if type(pf.PlayerFrameContent) == "table"
    and type(pf.PlayerFrameContent.PlayerFrameContentMain) == "table"
    and type(pf.PlayerFrameContent.PlayerFrameContentMain.HealthBar) == "table" then
    return pf.PlayerFrameContent.PlayerFrameContentMain.HealthBar
  end
  if type(pf.HealthBar) == "table" then return pf.HealthBar end
  if type(pf.healthbar) == "table" then return pf.healthbar end
  end
  if type(_G.PlayerFrameHealthBar) == "table" then return _G.PlayerFrameHealthBar end
  return nil
end

-- The Forever target layout, then the classic .HealthBar (Era parentKey="HealthBar"),
-- then the legacy small key, then the global the vanilla client (no parentKey) keeps
-- instead of a frame field.
local function targetBar()
  if BIT.Plate and BIT.Plate.UnitFrame then return select(2, BIT.Plate.UnitFrame("target")) end
  local tf = _G.TargetFrame
  if type(tf) == "table" then
  if type(tf.TargetFrameContent) == "table"
    and type(tf.TargetFrameContent.TargetFrameContentMain) == "table"
    and type(tf.TargetFrameContent.TargetFrameContentMain.HealthBarsContainer) == "table"
    and type(tf.TargetFrameContent.TargetFrameContentMain.HealthBarsContainer.HealthBar) == "table" then
    return tf.TargetFrameContent.TargetFrameContentMain.HealthBarsContainer.HealthBar
  end

  if type(tf.HealthBar) == "table" then return tf.HealthBar end
  if type(tf.healthbar) == "table" then return tf.healthbar end
  end
  if type(_G.TargetFrameHealthBar) == "table" then return _G.TargetFrameHealthBar end
  return nil
end

local function focusBar()
  if BIT.Plate and BIT.Plate.UnitFrame then return select(2, BIT.Plate.UnitFrame("focus")) end
  return _G.FocusFrameHealthBar
end

-- Retail nests its party bar inside HealthBarContainer. Older clients expose
-- the bar directly, with several casings: the real
-- classic frames (Classic/PartyFrameTemplates.xml parentKey="HealthBar" on era and
-- beta) and the era pool members carry .HealthBar, the compact frames .healthBar.
local function partyBar(frame)
  if type(frame) ~= "table" then return nil end
  if type(frame.HealthBarContainer) == "table"
    and type(frame.HealthBarContainer.HealthBar) == "table" then
    return frame.HealthBarContainer.HealthBar
  end
  local bar = frame.HealthBar
  if type(bar) ~= "table" then bar = frame.healthBar end
  if type(bar) ~= "table" then bar = frame.healthbar end
  if type(bar) == "table" then return bar end
  return nil
end

-- The members of an era FramePool live in poolFrames below (pairs over the
-- hash activeObjects, frames as keys or values); this EnumerateActive-first
-- ipairs variant is retired.
-- One frame's health bar whichever key the client used: compact frames carry the small
-- .healthBar, classic templates the big parentKey .HealthBar.
local function partyBarOf(f)
  if type(f) ~= "table" then return nil end
  if type(f.HealthBarContainer) == "table"
    and type(f.HealthBarContainer.HealthBar) == "table" then
    return f.HealthBarContainer.HealthBar
  end
  if type(f.healthBar) == "table" then return f.healthBar end
  if type(f.HealthBar) == "table" then return f.HealthBar end
  if type(f.healthbar) == "table" then return f.healthbar end
  return nil
end

-- Compact frames can display a party member's vehicle instead of that member.
-- A present but hidden displayed token cannot safely fall back to a different unit.
local function memberUnit(frame)
  local unit = frame.displayedUnit
  if type(unit) == "nil" then unit = frame.unit end
  if not isSecret(unit) and type(unit) == "string" then return unit end
end

-- One member frame into the bars list when it carries a unit and a health bar.
local function collectMember(f, bars)
  if type(f) == "table" then
    local unit = memberUnit(f)
    local bar = partyBarOf(f)
    if unit and bar then bars[#bars + 1] = { unit = unit, bar = bar } end
  end
end

-- Every frame a pool reports: EnumerateActive when it exists (Era Pools.lua iterates
-- pairs over the hash activeObjects, frame -> dummy), otherwise the activeObjects
-- table itself -- an array of frames in fixtures, a hash of frame -> dummy on the
-- client -- so pairs, never ipairs, and frames may be keys or values.
local function poolFrames(pool, bars)
  if type(pool) ~= "table" then return end
  if type(pool.EnumerateActive) == "function" then
    local ok, iter, state, seed = pcall(function() return pool:EnumerateActive() end)
    if ok and type(iter) == "function" then
      local guard = 0
      for f in iter, state, seed do
        guard = guard + 1
        if guard > 400 then break end
        collectMember(f, bars)
      end
      return
    end
  end
  local objects = type(pool.activeObjects) == "table" and pool.activeObjects or pool
  for k, v in pairs(objects) do
    if type(v) == "table" and type(v.unit) == "string" then
      collectMember(v, bars)
    elseif type(k) == "table" and type(k.unit) == "string" then
      collectMember(k, bars)
    end
  end
end

-- The raid-style party view the classic tick used to miss: CompactPartyFrame's members
-- and CompactRaidFrameContainer's members (memberUnitFrames or EnumerateActive). The
-- compact hooks update the same frames between ticks; this is the plan B when a hook
-- never fired or a frame refreshed past them.
local compactFrames = setmetatable({}, { __mode = "k" })
local function compactGroup(frame)
  if type(frame) ~= "table" or isSecret(frame.unit) or type(frame.unit) ~= "string" then return false end
  if type(frame.IsForbidden) == "function" and frame:IsForbidden() then return false end
  if type(frame.IsVisible) == "function" and not frame:IsVisible() then return false end
  return frame.unit:match("^party%d+$") or frame.unit:match("^raid%d+$") or frame.unit:match("^arena%d+$")
end

local function groupEnabled(unit, kind)
  if type(unit) ~= "string" then return false end
  if kind == "raid" or (kind == nil and unit:match("^raid%d+$")) then return settings and settings.raid end
  return settings and settings.party
end

local function compactBars(bars)
  -- Frames learned from Blizzard's hooks may belong to a nested raid pool or arena UI.
  for frame in pairs(compactFrames) do
    if compactGroup(frame) then collectMember(frame, bars) end
  end
  local cpf = _G.CompactPartyFrame
  if type(cpf) == "table" and type(cpf.memberUnitFrames) == "table" then
    for _, f in pairs(cpf.memberUnitFrames) do
      collectMember(f, bars)
    end
  end
  local crc = _G.CompactRaidFrameContainer
  if type(crc) == "table" then
    if type(crc.memberUnitFrames) == "table" then
      for _, f in pairs(crc.memberUnitFrames) do
        collectMember(f, bars)
      end
    else
      poolFrames(crc, bars)
    end
  end
end

-- The classic party frames, the compact pool of the modern party frame, and the
-- raid-style compact members: the same units, whichever representation the player
-- uses. A lone PartyMemberFrameNHealthBar global (the frame object itself gone)
-- still draws. One bar is listed once no matter how many owners report it.
local function partyBars()
  local bars = {}
  for i = 1, 4 do
    local name = "PartyMemberFrame" .. i
    local bar = partyBar(_G[name])
    if type(bar) ~= "table" then
      local g = _G[name .. "HealthBar"]
      if type(g) == "table" then bar = g end
    end
    if type(bar) == "table" then
      bars[#bars + 1] = { unit = "party" .. i, bar = bar }
    end
  end
  local pf = _G.PartyFrame
  if type(pf) == "table" then
    poolFrames(pf.PartyMemberFramePool, bars)
  end
  compactBars(bars)
  if BIT.Plate and BIT.Plate.CollectGroupFrames then
    BIT.Plate.CollectGroupFrames(bars)
  end
  local seen, out = {}, {}
  for _, b in ipairs(bars) do
    if not seen[b.bar] then
      seen[b.bar] = true
      out[#out + 1] = b
    end
  end
  return out
end

local function nameplateHealthBar(plate)
  if type(BIT.Plate) == "table" and type(BIT.Plate.HealthBar) == "function" then
    return BIT.Plate.HealthBar(plate)
  end
  local uf = plate.UnitFrame
  if type(uf) ~= "table" then return nil end
  local bar = uf.healthBar
  if type(bar) ~= "table" and type(uf.HealthBarsContainer) == "table" then
    bar = uf.HealthBarsContainer.healthBar
  end
  return bar
end

-- Every nameplate the client hands out, with its health bar; protected plates are skipped.
local function nameplateBars()
  local out = {}
  if type(C_NamePlate) ~= "table" or type(C_NamePlate.GetNamePlates) ~= "function" then return out end
  local ok, list = pcall(C_NamePlate.GetNamePlates)
  if not ok or type(list) ~= "table" then return out end
  for _, plate in ipairs(list) do
    if usableBar(plate) then
      local unit = plate.namePlateUnitToken
      if isSecret(unit) or type(unit) ~= "string" then
        local uf = plate.UnitFrame
        unit = type(uf) == "table" and uf.unit or nil
      end
      if not isSecret(unit) and type(unit) == "string" then
        local bar = nameplateHealthBar(plate)
        if type(bar) == "table" then
          out[#out + 1] = { unit = unit, bar = bar, plate = plate }
        end
      end
    end
  end
  return out
end

local partySeenScratch, plateSeenScratch = {}, {}
local function updateAll()
  if not settings then return end
  for _, o in pairs(overlays) do o.current = false end
  local pBar, tBar, fBar = playerBar(), targetBar(), focusBar()
  updateBar("player", pBar, settings.player)
  updateBar("target", tBar, settings.target)
  updateBar("focus", fBar, settings.focus)
  if type(pBar) == "table" then local o = overlays[pBar]; if o then o.party = false end end
  if type(tBar) == "table" then local o = overlays[tBar]; if o then o.party = false end end
  if type(fBar) == "table" then local o = overlays[fBar]; if o then o.party = false end end
  local partySeen = partySeenScratch
  for k in pairs(partySeen) do partySeen[k] = nil end
  if (settings.party or settings.raid) and (type(IsInGroup) ~= "function" or ask(IsInGroup) ~= false or next(compactFrames) ~= nil) then
    for _, pb in ipairs(partyBars()) do
      partySeen[pb.bar] = true
      updateBar(pb.unit, pb.bar, groupEnabled(pb.unit, pb.kind))
      local o = overlays[pb.bar]
      if o then o.party = true; o.plate = false end
    end
  end
  local seen = plateSeenScratch
  for k in pairs(seen) do seen[k] = nil end
  if settings.nameplates then
    for _, np in ipairs(nameplateBars()) do
      seen[np.bar] = true
      updateBar(np.unit, np.bar, settings.nameplates)
      local o = overlays[np.bar]
      if o then o.plate = true; o.party = false end
    end
  end
  -- plates the client has handed back (recycled or gone): their overlays leave at once
  for bar, o in pairs(overlays) do
    if o.plate and not seen[bar] then hideOverlay(o) end
    if o.party and not partySeen[bar] then hideOverlay(o) end
    if not o.current then hideOverlay(o) end
  end
end
M.Update = updateAll

---------------------------------------------------------------------------------------------
-- The compact party/raid frames: Blizzard keeps a pool of them and updates each via the
-- compact unit frame functions. The hooks are attached when those functions exist (usually
-- at PLAYER_LOGIN, sometimes later) and always pcall-guarded; on an unexpected failure the
-- frame's overlay is cleared, never left stale.
---------------------------------------------------------------------------------------------

local hookedUpdateAll, hookedHealPrediction = false, false

local function compactUpdate(frame)
  local ok = pcall(function()
    if type(frame) ~= "table" then return end
    if type(frame.IsForbidden) == "function" and frame:IsForbidden() then return end
    if not compactGroup(frame) then return end
    compactFrames[frame] = true
    local unit = memberUnit(frame)
    local bar = partyBarOf(frame)
    if type(bar) ~= "table" then return end
    updateBar(unit, bar, groupEnabled(unit))
    local o = overlays[bar]
    if o then o.party = true; o.plate = false end
  end)
  if not ok and type(frame) == "table" then
    local bar = partyBarOf(frame)
    if bar then hideOverlay(overlays[bar]) end
  end
end

local function attachCompactHooks()
  if not hookedUpdateAll and type(CompactUnitFrame_UpdateAll) == "function" and settings then
    local ok = pcall(function() hooksecurefunc("CompactUnitFrame_UpdateAll", compactUpdate) end)
    hookedUpdateAll = ok
  end
  if not hookedHealPrediction and type(CompactUnitFrame_UpdateHealPrediction) == "function" and settings then
    local ok = pcall(function() hooksecurefunc("CompactUnitFrame_UpdateHealPrediction", compactUpdate) end)
    hookedHealPrediction = ok
  end
  return hookedUpdateAll, hookedHealPrediction
end

---------------------------------------------------------------------------------------------
-- The heartbeat: events make it responsive, the tick catches everything else (late frames,
-- roster changes, replaced frames, plates the events missed)
---------------------------------------------------------------------------------------------

local driver

-- The unit a unit event is about, safe to look up and drawn on by this module. A secret
-- unit token is neither a key nor a comparison (it would raise), so it is never watched.
local function isUnitWatched(unit)
  if type(unit) ~= "string" or isSecret(unit) then return false end
  return WATCHED_UNITS[unit] == true
end

local UNIT_EVENTS = { UNIT_ABSORB_AMOUNT_CHANGED = true, UNIT_HEALTH = true, UNIT_MAXHEALTH = true }

-- A unit event of a watched unit used to run the whole updateAll at once (every nameplate, every group frame): in a
-- fight the target's and the player's health change several times a second, so the full pass ran dozens of times a
-- second. The event now only marks the bars dirty; the driver's next frame at least EVENT_GAP after the last pass runs
-- it, so the bars still follow within a tenth of a second and the pass is at most ten times a second.
local EVENT_GAP = 0.1
local dirty = false

local function onEvent(_, event, arg1)
  if event == "PLAYER_LOGIN" then
    attachCompactHooks()
  elseif event == "NAME_PLATE_UNIT_REMOVED" then
    -- the client may still answer this unit's plate during the event: never leave a stale
    -- value on it, and do not let this event's own refresh put it back
    local cleared = false
    if type(C_NamePlate) == "table" and type(C_NamePlate.GetNamePlateForUnit) == "function" then
      local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, arg1)
      if ok and type(plate) == "table" then
        local bar = nameplateHealthBar(plate)
        local o = type(bar) == "table" and overlays[bar] or nil
        if o then hideOverlay(o); cleared = true end
      end
    end
    if cleared then return end
  elseif UNIT_EVENTS[event] then
    -- the unit events arrive unfiltered (see start()): one about a unit nobody draws on
    -- never wakes a refresh (arg1 is the event's own unit); one about a watched unit
    -- is coalesced (EVENT_GAP above)
    if isUnitWatched(arg1) then dirty = true end
    return
  end
  updateAll()
end

local function start()
  -- shared-style writes restyle the live overlays even while the settings are
  -- closed; the callback touches styling only, never values or settings
  if type(BIT.Style) == "table" and type(BIT.Style.Subscribe) == "function" then
    pcall(BIT.Style.Subscribe, "ShieldsInfo", onStyleChanged)
  end
  driver = CreateFrame("Frame")
  driver:RegisterEvent("PLAYER_LOGIN")
  driver:RegisterEvent("PLAYER_ENTERING_WORLD")
  driver:RegisterEvent("PLAYER_TARGET_CHANGED")
  driver:RegisterEvent("PLAYER_FOCUS_CHANGED")
  driver:RegisterEvent("GROUP_ROSTER_UPDATE")
  driver:RegisterEvent("NAME_PLATE_UNIT_ADDED")
  driver:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
  -- The unit events are unfiltered because RegisterUnitEvent takes at most two unit tokens.
  driver:RegisterEvent("UNIT_ABSORB_AMOUNT_CHANGED")
  driver:RegisterEvent("UNIT_HEALTH")
  driver:RegisterEvent("UNIT_MAXHEALTH")
  driver:SetScript("OnEvent", onEvent)
  local since = 0
  driver:SetScript("OnUpdate", function(_, elapsed)
    since = since + elapsed
    if since < UPDATE_INTERVAL and not (dirty and since >= EVENT_GAP) then return end
    since = 0
    dirty = false
    attachCompactHooks()
    updateAll()
  end)
  driver:Show()
  if BIT.Perf then BIT.Perf.Watch(driver, "OnEvent", "ShieldsInfo") end
  if BIT.Perf then BIT.Perf.Watch(driver, "OnUpdate", "ShieldsInfo") end
end

local function prepareShieldSettings()
  local root = type(BIT.DB) == "function" and BIT.DB() or UsefulPlatesAndTooltipsDB
  local savedModules = type(root) == "table" and root.modules
  local saved = type(savedModules) == "table" and savedModules.ShieldsInfo
  local previousGroupSwitch = type(saved) == "table" and saved.party
  local hasRaidSwitch = type(saved) == "table" and type(saved.raid) == "boolean"
  settings = BIT.Settings("ShieldsInfo", DEFAULTS)
  M.settings = settings
  if not hasRaidSwitch and type(previousGroupSwitch) == "boolean" then settings.raid = previousGroupSwitch end
  -- Defaults changed in 0.9.128: the absorb number is on, at the left end of the bar. A saved value that is still what the
  -- old defaults gave follows them once.
  if (settings.defaultsRev or 0) < 1 then
    if settings.showNumber == false then settings.showNumber = true end
    if settings.numberPosition == "right" then settings.numberPosition = "left" end
    settings.defaultsRev = 1
  end
  M.settings = settings
end
if BIT.RegisterWaker then BIT.RegisterWaker("ShieldsInfo", prepareShieldSettings) end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, name)
  if name ~= BIT.name then return end
  self:UnregisterAllEvents()
  if not BIT.ShouldRun("ShieldsInfo") then return end
  prepareShieldSettings()
  start()
end)

-- BIT-only settings sample: a mock health bar with the shield overlay over it, fed the
-- module's own fixed numbers (SAMPLE_MAX/SAMPLE_ABSORB), independent of live bars. The
-- numbers are plain sample data and flow only into the native SetMinMaxValues/SetValue,
-- exactly like a live reading; no game API is read here and nothing is formatted into text.
local SAMPLE_MAX, SAMPLE_ABSORB = 10000, 6200

local function buildShieldsPreview(parent)
  local scene = CreateFrame("Frame", nil, parent)
  scene:SetSize(560, 120)
  scene.title = scene:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  scene.title:SetPoint("TOPLEFT", 12, -4)
  scene.title:SetText(BIT.L("Shields sample (fixed data)"))
  -- The mock health bar: a plain full bar the overlay lies on, like the live frames.
  scene.bar = CreateFrame("StatusBar", nil, scene)
  scene.bar:SetSize(180, 20)
  scene.bar:SetPoint("TOPLEFT", 12, -30)
  scene.bar:SetMinMaxValues(0, SAMPLE_MAX)
  scene.bar:SetValue(SAMPLE_MAX)
  -- The overlay, exactly as overlayFor builds it on a live bar: its own StatusBar
  -- covering the health bar, one frame level up so the fill draws over the bar's own,
  -- carrying the sample reading.
  scene.overlay = CreateFrame("StatusBar", nil, scene.bar)
  scene.overlay:SetAllPoints(scene.bar)
  scene.overlay:SetFrameLevel((scene.bar:GetFrameLevel() or 0) + 1)
  scene.overlay:SetMinMaxValues(0, SAMPLE_MAX)
  scene.overlay:SetValue(SAMPLE_ABSORB)
  return scene
end

local function renderShieldsPreview(scene, style)
  if type(scene) ~= "table" then return end
  BIT.Style.ApplyText(scene.title, style, "text")
  BIT.Style.ApplyBar(scene.bar, style, "muted")
  paintShield(scene.overlay, style)
  -- Native-Y min/max reflow: title depth, bar height and scene height all
  -- derive from the shared font size; widths stay fixed because this sample
  -- has no scale capability. The window is never resized.
  local fontSize = style.fontSize or 12
  local barH = math.max(20, fontSize + 6)
  local barDepth = 4 + fontSize + 8
  scene.bar:ClearAllPoints()
  scene.bar:SetPoint("TOPLEFT", 12, -barDepth)
  scene.bar:SetSize(180, barH)
  scene:SetSize(560, barDepth + barH + 12)
end

-- The palette roles the editor shows: "absorb" paints the overlay, "muted" the mock
-- health bar under it and "text" the sample title -- every role the module's look uses
-- (the Range.lua:451 contract).
local CAPABILITIES = { roles = { "absorb", "muted", "text" }, shapes = false,
  geometry = false, border = false, font = true, scale = false, opacity = true }


-- Shared internal table for Modules/ShieldsInfo/Options.lua.
M._core = {
  ALPHA_MAX = ALPHA_MAX, ALPHA_MIN = ALPHA_MIN,
  CAPABILITIES = CAPABILITIES, DEFAULTS = DEFAULTS,
  FILL_TEXTURES = FILL_TEXTURES, PRESETS = PRESETS,
  SAMPLE_ABSORB = SAMPLE_ABSORB, SAMPLE_MAX = SAMPLE_MAX,
  buildShieldsPreview = buildShieldsPreview, clampAlpha = clampAlpha,
  paintNumber = paintNumber, renderShieldsPreview = renderShieldsPreview,
  restyleOverlays = restyleOverlays, styleOverlay = styleOverlay,
}
