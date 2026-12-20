-- UsefulPlatesAndTooltips module ShieldsInfo: settings tab and live preview.
-- Copyright (c) 2026 Ironship. GPL-3.0-or-later, see LICENSE.

local _, BIT = ...
local M = BIT.Module("ShieldsInfo")
local core = M._core
local ALPHA_MAX, ALPHA_MIN = core.ALPHA_MAX, core.ALPHA_MIN
local CAPABILITIES, DEFAULTS = core.CAPABILITIES, core.DEFAULTS
local FILL_TEXTURES, PRESETS = core.FILL_TEXTURES, core.PRESETS
local SAMPLE_ABSORB, SAMPLE_MAX = core.SAMPLE_ABSORB, core.SAMPLE_MAX
local buildShieldsPreview, clampAlpha = core.buildShieldsPreview, core.clampAlpha
local paintNumber, renderShieldsPreview = core.paintNumber, core.renderShieldsPreview
local restyleOverlays, styleOverlay = core.restyleOverlays, core.styleOverlay

---------------------------------------------------------------------------------------------
-- The /upt settings tab: a live preview on the left, tabbed settings on the right (the
-- DoTInfo/Options.lua layout). The preview's mock bars are painted by the very painter the
-- live overlays wear (styleOverlay -> paintShield) and fed only the module's own sample
-- numbers above -- no game reading reaches the preview, so it can never touch a combat
-- secret. The style presets sit in the tab's top strip, as in DoTInfo.
---------------------------------------------------------------------------------------------

local PREVIEW_WIDTH = 290
local ROW_HEIGHT = 26
local SETTINGS_LAYOUT = BIT.Looks.LAYOUT -- one geometry for every module's rows (Core/LookRows.lua)
local PREVIEW_LAYOUT = BIT.Looks.PREVIEW_LAYOUT
local DISABLED_ALPHA = 0.35
-- 470 is Core/Settings.lua's MAX_CONTENT_HEIGHT: the tallest content the window shows without
-- its own page scroll, the same as Range's tab. Shorter (the 460 a review once settled on)
-- leaves the page a stub shorter than the window and the Effects tab still cannot fit its
-- editor -- that one scrolls inside its tab instead (addTab below).
local WINDOW_WIDTH, WINDOW_HEIGHT = 840, 560

-- The preview's own numbers (plain sample data, in % of SAMPLE_MAX) and the mock the frame
-- switch shows. The sample starts at SAMPLE_ABSORB; the sliders move health and absorb only,
-- and nothing here ever asks the game for a reading.
local preview = { frame = "target", health = 100, absorb = SAMPLE_ABSORB * 100 / SAMPLE_MAX }

-- The four mocks the frame switch offers, named and sized as the real frames read. x centres
-- the bar in the preview card; the cluster (name above, caption below) is seated on the card's
-- floor by buildLivePreview, so the mock reads like a unit frame standing in the world.
local FRAME_MOCKS = {
  { id = "player", label = "Player", caption = "Your player frame", name = "You",
    nameColor = { 1, 1, 1 }, barColor = { 0.12, 0.85, 0.12 }, width = 224, height = 18, x = 21 },
  { id = "target", label = "Target", caption = "Your target frame", name = "Murloc Raider",
    nameColor = { 1, 0.2, 0.15 }, barColor = { 0.12, 0.85, 0.12 }, width = 224, height = 18, x = 21 },
  { id = "party", label = "Party", caption = "A party frame", name = "Kaya",
    nameColor = { 0.65, 0.8, 1 }, barColor = { 0.12, 0.85, 0.12 }, width = 192, height = 15, x = 37 },
  { id = "nameplate", label = "Nameplate", caption = "An enemy nameplate", name = "Murloc Raider",
    nameColor = { 1, 0.13, 0.13 }, barColor = { 0.85, 0.1, 0.1 }, width = 214, height = 12, x = 26 },
}

local function findMock(id)
  for i = 1, #FRAME_MOCKS do
    if FRAME_MOCKS[i].id == id then return FRAME_MOCKS[i] end
  end
  return FRAME_MOCKS[1]
end

local controls = {} -- every settings/preview row, refreshed after each change
local tabs, activeTab = {}, nil
local menu -- the shared dropdown list
local scene -- the live preview's mock frame
local refreshPreview -- built with the preview; repaints it from the settings and the style

local function setBackdrop(frame, shade, alpha)
  BIT.UI.Backdrop(frame, shade, alpha)
end

local function refreshControls()
  for i = 1, #controls do
    local row = controls[i]
    if row.Refresh then row:Refresh() end
  end
end

local function changed()
  refreshControls()
  -- Sliders and color drags must not re-enumerate every frame each step: the
  -- overlays restyle in place and the 0.2s poll refreshes the numbers.
  pcall(restyleOverlays)
  if refreshPreview then refreshPreview() end
end

-- A look change: the live overlays and the preview repaint at once.
local function styleChanged()
  pcall(restyleOverlays)
  changed()
end

local function percentText(v) return math.floor((tonumber(v) or 0) + 0.5) .. "%" end

-- The preview's percentages stay inside the bar whatever the sliders hold.
local function clampPercent(v)
  if type(v) ~= "number" or v ~= v then return 0 end
  if v < 0 then return 0 end
  if v > 100 then return 100 end
  return v
end

---------------------------------------------------------------------------------------------
-- Controls: the DoTInfo/Options.lua rows (label left, control right, tooltips, graying)
---------------------------------------------------------------------------------------------

local function rowOpts(opts)
  opts = opts or {}
  return { tooltip = opts.tooltip, enabledIf = opts.enabledIf, layout = opts.layout, suffix = opts.suffix,
    display = opts.display, settings = function() return M.settings or DEFAULTS end,
    register = function(row) controls[#controls + 1] = row end }
end

-- The check box, slider and drop-down are the shared rows (Core/LookRows.lua): every module's options look the same.
local function checkbox(parent, key, labelText, opts)
  return BIT.Looks.Rows.Check(parent, labelText, function() return M.settings[key] end, function(value)
    M.settings[key] = value
    changed()
  end, rowOpts(opts))
end

-- get/set work on any value (settings or the preview's own numbers).
local function sliderRow(parent, labelText, min, max, step, get, set, opts)
  local o = rowOpts(opts)
  if not o.display and not o.suffix then o.display = percentText end
  local row = BIT.Looks.Rows.Slider(parent, labelText, min, max, step, get, set, o)
  row.bar = row.widget
  return row
end

local function pushButton(parent, text, width, onClick)
  return BIT.UI.Button(parent, text, width, onClick)
end

-- The width the text needs in the panel button's own font (GameFontNormal), measured on a hidden
-- string, so a label such as "Nameplate" is never cut off by its button.
local function labelWidth(parent, text)
  local probe = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  probe:SetText(text)
  local width = probe:GetStringWidth() or 0
  probe:Hide()
  return width
end

local function closeMenu()
  if BIT.Looks then BIT.Looks.ClosePickList() end
end

-- The shared drop-down (Core/Looks.lua): scrolls, shows a swatch or a texture preview, groups entries.
local function openMenu(owner, list, current, pick)
  BIT.Looks.PickList(owner, list, current, pick)
end

local function resolvedStyle()
  if type(BIT.Style) == "table" and type(BIT.Style.Resolve) == "function" then
    local ok, s = pcall(BIT.Style.Resolve, "ShieldsInfo")
    if ok and type(s) == "table" then return s end
  end
  return nil
end

local function absorbColor()
  local s = resolvedStyle()
  local c = s and type(s.colors) == "table" and s.colors.absorb or nil
  if type(c) == "table" then return c end
  return { 0.45, 0.75, 1, 1 }
end

local function commitAbsorbColor(r, g, b, a)
  if type(BIT.Style) == "table" and type(BIT.Style.Set) == "function" then
    pcall(BIT.Style.Set, "ShieldsInfo", "colors", { absorb = { r, g, b, a or 1 } })
  end
  changed()
end

-- The Fill tab's colour row: the shared colour drop-down (the whole palette and a custom colour). The colour is still the
-- shared appearance's "absorb" role.
local function absorbColorRow(parent, labelText)
  local looks = BIT.Looks
  local function currentId()
    local c = absorbColor()
    for _, entry in ipairs(looks.Palette) do
      if math.abs(entry.rgb[1] - c[1]) < 0.02 and math.abs(entry.rgb[2] - c[2]) < 0.02 and math.abs(entry.rgb[3] - c[3]) < 0.02 then
        return entry.id
      end
    end
    return looks.Hex(c[1], c[2], c[3])
  end
  local row = looks.Rows.Choice(parent, labelText, looks.ColorList(), currentId, function(id)
    local rgb = looks.Rgb(id)
    if rgb then commitAbsorbColor(rgb[1], rgb[2], rgb[3], absorbColor()[4]) end
  end, { tooltip = "The color of the shield fill: the shared appearance's absorb color.", register = function(r) controls[#controls + 1] = r end,
    settings = function() return M.settings or DEFAULTS end })
  return row
end

---------------------------------------------------------------------------------------------
-- Presets and tabs
---------------------------------------------------------------------------------------------

-- The presets write only the fill art and its translucency (plain style numbers), never the
-- frame switches, so a preset cannot turn a frame off.
local function applyPreset(preset)
  for k, v in pairs(preset.values) do M.settings[k] = v end
  styleChanged()
end

local resetButton, subTabs
local function selectTab(tab)
  if subTabs then subTabs:Select(tab) end
end

-- A tab whose methods add rows top to bottom and remember the setting keys, for "Reset this
-- tab". A tab may add resetExtra for the style keys its rows write.
local function addTab(name, area)
  if not subTabs then
    subTabs = BIT.UI.SubTabs(area, {
      list = tabs,
      getResetButton = function() return resetButton end,
      onSelect = function(tab) closeMenu(); activeTab = tab end,
    })
  end
  local tab = subTabs:Add(name, { raw = true })
  local inner = tab.inner
  local function place(row, height, key)
    row:SetPoint("TOPLEFT", inner, "TOPLEFT", 0, -tab.y)
    tab.y = tab.y + math.max(height or ROW_HEIGHT, type(row.GetHeight) == "function" and row:GetHeight() or 0)
    if key then tab.keys[#tab.keys + 1] = key end
    return row
  end
  function tab:add(row, height, key) return place(row, height, key) end
  function tab:header(text) return self:Header(text) end
  function tab:gap(n) self:Gap(n) end
  function tab:finish() self:Finish() end
  return tab
end

-- "Reset this tab": the tab's own saved keys back to the defaults, plus the style keys its
-- rows write (resetExtra). The frame switches are only in the Frames tab, so resetting a
-- look can never turn a frame off.
local function resetTab(tab)
  if not tab then return end
  for i = 1, #tab.keys do
    local key = tab.keys[i]
    M.settings[key] = DEFAULTS[key]
  end
  if tab.resetExtra then pcall(tab.resetExtra) end
  styleChanged()
end

---------------------------------------------------------------------------------------------
-- The left column: the live preview (the DoTInfo preview pane). One mock health bar with the
-- shield overlay over it, repainted from the current settings and style; the numbers under
-- the sliders are this preview's own sample data and flow only into the native setters.
---------------------------------------------------------------------------------------------

local function buildLivePreview(pane)
  local SIDE = 12
  local CARD_WIDTH = PREVIEW_WIDTH - 2 * SIDE
  local RULE = BIT.UI.COLOR.divider
  local SCENE_HEIGHT = 170
  local BAR_SEAT = 40 -- the bar's bottom edge, above the caption it hangs over the floor

  BIT.UI.PreviewHeader(pane, "Live preview", SIDE)

  -- The scene and the four mock frames come from the shared preview kit: the real player and
  -- target frames and the enemy nameplate rebuilt from the client's own atlases, plus a
  -- compact party bar. The shield overlay lies on whichever mock the switch selects.
  scene = BIT.UI.Preview.Scene(pane, CARD_WIDTH, SCENE_HEIGHT)
  scene:SetPoint("TOP", pane, "TOP", 0, -44)
  scene.caption = scene:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  scene.kits = {
    player = BIT.UI.Preview.PlayerFrame(scene, { name = "You" }),
    target = BIT.UI.Preview.TargetFrame(scene, { name = "Murloc Raider" }),
    party = BIT.UI.Preview.PartyBar(scene, { name = "Kaya" }),
    nameplate = BIT.UI.Preview.Nameplate(scene, { name = "Murloc Raider" }),
  }
  for id, kit in pairs(scene.kits) do
    local m = findMock(id)
    kit.frame:SetPoint("BOTTOMLEFT", scene, "BOTTOMLEFT", m.x, BAR_SEAT)
    kit.frame:Hide()
  end
  scene.bar = scene.kits.target.bar -- refreshPreview points it at the selected mock
  -- The overlay, exactly as overlayFor builds it on a live bar: its own StatusBar covering
  -- the health bar, one frame level up so the fill draws over the bar's own.
  scene.overlay = CreateFrame("StatusBar", nil, scene)
  scene.overlay:SetMinMaxValues(0, 100)
  scene.overlay:SetValue(clampPercent(preview.absorb))

  -- The frame switch: which of the module's frames the mock stands for.
  local which = BIT.Looks.TryItHeader(pane, scene, 0, -12, "FRAME")
  local switch = CreateFrame("Frame", nil, pane)
  switch:SetSize(CARD_WIDTH, 22)
  switch:SetPoint("TOPLEFT", which, "BOTTOMLEFT", 0, -4)
  local switchButtons = {}
  local switchRow = {}
  -- Each button is as wide as its own name needs, with 9 px either side of the text; the four and
  -- their 3 px gaps stay within the card.
  local left = 0
  for i = 1, #FRAME_MOCKS do
    local m = FRAME_MOCKS[i]
    local label = BIT.L(m.label)
    local b = pushButton(switch, label, 56, function()
      preview.frame = m.id
      changed()
    end)
    local width = math.max(56, math.ceil(labelWidth(switch, label)) + 18)
    b:SetSize(width, 20)
    b:SetPoint("TOPLEFT", switch, "TOPLEFT", left, 0)
    left = left + width + 3
    switchButtons[m.id] = b
  end
  M._frameButtons = switchButtons
  function switchRow:Refresh()
    for id, b in pairs(switchButtons) do
      b:SetAlpha(id == preview.frame and 1 or 0.55)
    end
  end
  controls[#controls + 1] = switchRow

  -- TRY IT: the preview's own numbers, in % of the sample bar. Plain sample percentages --
  -- the live overlays read the real absorb in combat, and no reading is taken here.
  local tryIt = BIT.Looks.TryItHeader(pane, switch, 0, -12)
  local health = sliderRow(pane, "Bar health", 0, 100, 1,
    function() return preview.health end,
    function(value)
      preview.health = value
      refreshPreview()
    end,
    { layout = PREVIEW_LAYOUT,
      tooltip = "How full the mock health bar is, in % of its sample maximum." })
  health:SetPoint("TOPLEFT", tryIt, "BOTTOMLEFT", -6, -6)

  local absorb = sliderRow(pane, "Shield absorb", 0, 100, 1,
    function() return preview.absorb end,
    function(value)
      preview.absorb = value
      refreshPreview()
    end,
    { layout = PREVIEW_LAYOUT,
      tooltip = "How much of the bar the sample shield covers, in % of its sample maximum. "
        .. "The preview runs on this fixed sample number only." })
  absorb:SetPoint("TOPLEFT", health, "BOTTOMLEFT", 0, 0)
  M._previewRows = { health = health, absorb = absorb }

  -- SIMULATE: hits land on the shield, which takes them first, then the health; the shield breaks.
  local saved
  local simulate = BIT.Looks.Simulate(pane, absorb, {
    x = 6, y = -8, length = 8,
    text = "Three hits land: the shield takes them first, then the health, and the shield breaks.",
    start = function() saved = { health = preview.health, absorb = preview.absorb } end,
    frame = function(t)
      local hits = (t >= 1 and 1 or 0) + (t >= 2.5 and 1 or 0) + (t >= 4 and 1 or 0)
      local damage = hits * 15
      preview.absorb = math.max(0, 40 - damage)
      preview.health = math.max(0, 70 - math.max(0, damage - 40))
      refreshControls()
      if refreshPreview then refreshPreview() end
    end,
    finish = function()
      if saved then preview.health, preview.absorb = saved.health, saved.absorb end
      refreshControls()
      if refreshPreview then refreshPreview() end
    end,
  })
  M._simulate = simulate

  BIT.UI.PreviewHint(pane, "The preview paints a fixed sample with the same painter as the live overlays; "
    .. "no live absorb is read here.", SIDE)

  -- One painter for the mock (styleOverlay, the live overlays' own) and the sample numbers:
  -- a settings change, a preset or a style write all land here at once.
  refreshPreview = function()
    if type(scene) ~= "table" then return end
    pcall(function()
      local m = findMock(preview.frame)
      local kit = scene.kits[m.id] or scene.kits.target
      for id, other in pairs(scene.kits) do other.frame:SetShown(id == m.id) end
      scene.bar = kit.bar
      kit.bar:SetMinMaxValues(0, 100)
      kit.bar:SetValue(clampPercent(preview.health))
      scene.caption:SetText(BIT.L(m.caption))
      scene.caption:ClearAllPoints()
      scene.caption:SetPoint("TOPLEFT", kit.frame, "BOTTOMLEFT", 0, -6)
      scene.overlay:SetParent(kit.bar)
      scene.overlay:SetAllPoints(kit.bar)
      scene.overlay:SetFrameLevel((kit.bar:GetFrameLevel() or 0) + 1)
      -- The mock frame's own mask (player and target), as on the real frames.
      BIT.UI.BarMask.ApplyToBar(scene.overlay, kit.bar, true)
      scene.overlay:SetMinMaxValues(0, 100)
      scene.overlay:SetValue(clampPercent(preview.absorb))
      styleOverlay(scene.overlay)
      local s = M.settings or DEFAULTS
      local enabled = s[m.id == "nameplate" and "nameplates" or m.id] ~= false
      scene.overlay:SetShown(enabled)
      -- The sample number, on the frames that get one in the game (the sample bar holds 1000).
      paintNumber(scene, scene.overlay, kit.bar, math.floor(clampPercent(preview.absorb) * 10 + 0.5),
        enabled and s.showNumber and (m.id == "player" or m.id == "target") or false)
    end)
  end
end

---------------------------------------------------------------------------------------------
-- The right column: Show on, Fill and Appearance, with "Reset this tab" under them.
---------------------------------------------------------------------------------------------

local function buildTabs(area)
  local checks = {}
  M._checks = checks

  -- Frames: the saved switches, exactly the four the runtime reads.
  local frames = addTab(BIT.L("Show on"), area)
  frames:header("SHOW ON")
  local function toggle(key, labelText, tooltip)
    local row = checkbox(frames.inner, key, labelText, { tooltip = tooltip })
    frames:add(row, ROW_HEIGHT, key)
    local box = row.widget
    if box then
      function box:Refresh() self:SetChecked(M.settings[key] and true or false) end
      checks[key] = box
    end
    return row
  end
  toggle("player", "Show on player frame",
    "The shield over your own health bar.")
  toggle("target", "Show on target frame",
    "The shield over your target's health bar.")
  toggle("focus", "Show on focus frame",
    "The shield over your focus's health bar.")
  toggle("party", "Show on party frames",
    "The shields over classic and compact party member frames.")
  toggle("raid", "Show on raid frames",
    "The shields over compact raid member frames.")
  toggle("nameplates", "Show on nameplates",
    "The shields over every accessible nameplate.")
  frames:header("ABSORB NUMBER")
  local numberOn = function(s) return s.showNumber end
  frames:add(checkbox(frames.inner, "showNumber", "Show the absorb number",
    { enabledIf = function(s) return s.player ~= false or s.target ~= false or s.focus ~= false end,
      tooltip = "How much absorb is left, as a number on the player, target and focus health bars. "
      .. "It also shows in combat. Party, raid and nameplate bars are too small for it." }), ROW_HEIGHT, "showNumber")
  frames:add(BIT.Looks.Rows.Choice(frames.inner, "Number position", {
    { id = "left", label = "Left end of the bar" },
    { id = "center", label = "Middle of the bar" },
    { id = "right", label = "Right end of the bar" },
  }, function() return M.settings.numberPosition end, function(id)
    M.settings.numberPosition = id
    changed()
  end, { enabledIf = numberOn, settings = function() return M.settings or DEFAULTS end,
    register = function(r) controls[#controls + 1] = r end }), ROW_HEIGHT, "numberPosition")
  frames:add(sliderRow(frames.inner, "Number size", 8, 18, 1,
    function() return tonumber(M.settings.numberSize) or DEFAULTS.numberSize end,
    function(v)
      M.settings.numberSize = v
      changed()
    end, { enabledIf = numberOn, suffix = " px" }), ROW_HEIGHT, "numberSize")

  -- Fill: the art, its translucency and the absorb colour.
  local fill = addTab(BIT.L("Fill"), area)
  local fillRow = BIT.Looks.Rows.Choice(fill.inner, "Fill style", FILL_TEXTURES, function() return M.settings.fillTexture end, function(id)
    M.settings.fillTexture = id
    styleChanged()
  end, { tooltip = "The fill art of the shield overlay: patterns, glass and bevel shadings, Blizzard's bar textures, the shield art "
      .. "and every LibSharedMedia texture; the absorb color tints them.",
    settings = function() return M.settings or DEFAULTS end, register = function(r) controls[#controls + 1] = r end })
  M._fillButtons = {}
  fill:add(fillRow, ROW_HEIGHT, "fillTexture")

  -- The shield translucency: clamped to the range the overlay painter accepts.
  local alpha = sliderRow(fill.inner, "Fill opacity", ALPHA_MIN, ALPHA_MAX, 0.05,
    function() return clampAlpha(M.settings.overlayAlpha) end,
    function(v)
      M.settings.overlayAlpha = clampAlpha(v)
      styleChanged()
    end,
    { display = function(v) return math.floor(v * 100 + 0.5) .. "%" end,
      tooltip = "How solid the shield fill is. 100% is solid; lower lets the health bar under it show through." })
  fill:add(alpha, ROW_HEIGHT, "overlayAlpha")
  M._alpha = alpha

  local color = absorbColorRow(fill.inner, "Absorb color")
  fill:add(color, ROW_HEIGHT)
  M._colorButton = color.widget
  -- The colour is a style write, so the tab's reset puts it back to no override.
  fill.resetExtra = function()
    if type(BIT.Style) == "table" and type(BIT.Style.RemoveColor) == "function" then
      pcall(BIT.Style.RemoveColor, "ShieldsInfo", "absorb")
    end
  end

  -- Effects: room for the future (glow, flash), with the shared appearance editor today.
  -- The editor is taller than the tab area: it lives in the tab's scroll child and the tab
  -- scrolls to it (addTab), so "Reset this tab" and the window's bottom stay in view.
  local effects = addTab(BIT.L("Appearance"), area)
  effects.hasOwnReset = true -- BIT.UI.Appearance owns its own scope-aware reset button
  local note = effects.inner:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  note:SetPoint("TOPLEFT", effects.inner, "TOPLEFT", 0, 0)
  note:SetWidth(460)
  note:SetJustifyH("LEFT")
  note:SetText(BIT.L("Extra shield effects land here later. The shared appearance editor below "
    .. "paints the overlay's colour, opacity and text."))
  effects.y = effects.y + 34
  if type(BIT.UI) == "table" and type(BIT.UI.Appearance) == "function" then
    local caps = { roles = CAPABILITIES.roles, shapes = false, geometry = false, border = false,
      font = true, scale = false, opacity = true, width = 470, hideSample = true }
    local ok, editor = pcall(BIT.UI.Appearance, effects.inner, "ShieldsInfo", caps, changed)
    if ok and type(editor) == "table" then
      editor:SetPoint("TOPLEFT", effects.inner, "TOPLEFT", 0, -effects.y)
      effects.editor = editor
      local editorTop = effects.y
      editor.onLayout = function()
        effects.y = editorTop + (editor:GetHeight() or 0) + 8
        effects:finish()
      end
      effects.y = editorTop + (editor:GetHeight() or 0) + 8
    end
  end
  effects.resetExtra = function()
    if type(BIT.Style) == "table" and type(BIT.Style.Reset) == "function" then
      pcall(BIT.Style.Reset, "ShieldsInfo")
    end
  end

  for _, tab in ipairs(tabs) do tab:finish() end
end

-- The tab's content: presets in the top strip (DoTInfo's title-bar row), the preview pane on
-- the left and the settings area on the right.
local function buildContent(parent)
  local anchor = CreateFrame("Frame", nil, parent)
  anchor:SetSize(1, 22)
  anchor:SetPoint("TOPRIGHT", -10, -8)
  local presetLabel = parent:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  local presetButton = BIT.Looks.PresetButton(parent, PRESETS, applyPreset)
  presetButton:SetPoint("RIGHT", anchor, "LEFT", -8, 0)
  presetButton:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(BIT.L("Look presets"), 1, 0.82, 0)
    GameTooltip:AddLine(BIT.L("Only the fill style and its opacity change; your frame switches stay."), nil, nil, nil, true)
    GameTooltip:Show()
  end)
  presetButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
  presetLabel:SetPoint("RIGHT", presetButton, "LEFT", -8, 0)
  presetLabel:SetText(BIT.L("Shields"))
  BIT.UI.TabSummary(parent, BIT.L("The remaining absorb of a shield on your frames and nameplates."), presetLabel)

  local pane = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  pane:SetPoint("TOPLEFT", 10, -(BIT.UI.TAB_TOP or 44))
  pane:SetPoint("BOTTOMLEFT", 10, 10)
  pane:SetWidth(PREVIEW_WIDTH)
  setBackdrop(pane, 0.09)

  local area = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  area:SetPoint("TOPLEFT", pane, "TOPRIGHT", 10, 0)
  area:SetPoint("BOTTOMRIGHT", -10, 10)
  setBackdrop(area, 0.09)

  local divider = area:CreateTexture(nil, "ARTWORK")
  divider:SetColorTexture(unpack(BIT.UI.COLOR.divider))
  divider:SetHeight(1)
  divider:SetPoint("TOPLEFT", 8, -34)
  divider:SetPoint("TOPRIGHT", -8, -34)

  buildLivePreview(pane)
  buildTabs(area)

  resetButton = BIT.Looks.ResetButton(area, function() resetTab(activeTab) end)
  resetButton:SetPoint("BOTTOMRIGHT", -10, 10)

  -- Style writes made elsewhere (the OFF-page editor, the shared scope) repaint the preview too.
  if type(BIT.Style) == "table" and type(BIT.Style.Subscribe) == "function" then
    pcall(BIT.Style.Subscribe, "ShieldsInfo", function() pcall(changed) end)
  end

  selectTab(tabs[1])
  changed()
end

BIT.RegisterTab("ShieldsInfo", {
  defaults = DEFAULTS,
  buildPreview = buildShieldsPreview,
  previewRender = renderShieldsPreview,
  usesStyle = true,
  capabilities = CAPABILITIES,
  title = "Shields",
  summary = "The remaining absorb of a shield on your frames and nameplates.",
  width = WINDOW_WIDTH, height = WINDOW_HEIGHT,
  build = function(parent)
    buildContent(parent)
  end,
})
BIT.tabWords.shields = "ShieldsInfo"
