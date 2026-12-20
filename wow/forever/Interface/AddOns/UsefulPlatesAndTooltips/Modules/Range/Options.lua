-- UsefulPlatesAndTooltips module Range: settings tab and live preview.
-- Copyright (c) 2026 Ironship. GPL-3.0-or-later, see LICENSE.

local _, BIT = ...
local M = BIT.Module("Range")
local core = M._core
local DEFAULTS, POSITIONS = core.DEFAULTS, core.POSITIONS
local anchorOnPlate, buildRangePreview = core.anchorOnPlate, core.buildRangePreview
local place, rangeIcon, renderRangePreview, update = core.place, core.rangeIcon, core.renderRangePreview, core.update

---------------------------------------------------------------------------------------------
-- The settings tab: a live preview on the left, the settings in tabs on the right
---------------------------------------------------------------------------------------------

local WHITE = "Interface\\Buttons\\WHITE8X8"
local WINDOW_WIDTH, WINDOW_HEIGHT = 840, 560
local PREVIEW_TOP = 44 -- the top summary/presets strip above the two columns
local PREVIEW_WIDTH = 290
local ROW_HEIGHT = 26
local SETTINGS_LAYOUT = BIT.Looks.LAYOUT -- one geometry for every module's rows (Core/LookRows.lua)
local PREVIEW_LAYOUT = { label = 180, control = 40 }
local DISABLED_ALPHA = 0.35

-- One click each: the two marks and the dimming. The size, the height and the measuring spell
-- are the player's own and stay as they are.
local PRESETS = {
  { id = "minimal", label = "Minimal", values = { showIn = false, showOut = true, dimIcons = false } },
  { id = "classic", label = "Classic", values = { showIn = true, showOut = true, dimIcons = true } },
  { id = "bare", label = "Bare", values = { showIn = false, showOut = false, dimIcons = false } },
}

local window -- the tab's content frame: the preview and the settings are built into it
local controls = {} -- every settings and preview row, refreshed after each change
local tabs, activeTab = {}, nil
local preview = { out = false, noPlate = false } -- preview state, never a setting

local function setBackdrop(frame, shade, alpha)
  BIT.UI.Backdrop(frame, shade, alpha)
end

local function refreshControls()
  for _, control in ipairs(controls) do control:Refresh() end
end

-- The preview draws the mark on the mock plate or beside the mock target frame, and the
-- action bar button grey and dim while the simulated target is out of range.
local function updatePreview()
  if not window or not window.previewIcon then return end
  local state = preview.out and "out" or "in"
  local on = (state == "in" and M.settings.showIn) or (state == "out" and M.settings.showOut)
  local mark = window.previewIcon
  mark:ClearAllPoints()
  local beside = M.settings.frameFirst or (preview.noPlate and M.settings.besideFrame)
  window.previewPlate.frame:SetShown(not beside and not preview.noPlate)
  window.previewTarget.frame:SetShown(beside or preview.noPlate)
  if beside or preview.noPlate then
    window.previewTarget.frame:ClearAllPoints()
    window.previewTarget.frame:SetPoint("CENTER", window.previewScene, "CENTER", -M.settings.size / 2, 0)
  else
    window.previewPlate.frame:ClearAllPoints()
    local pos = M.settings.position or "right"
    local plateY = pos == "above" and -140 or (pos == "below" and -70 or -106)
    local plateX = pos == "right" and -14 or (pos == "left" and 14 or 0)
    window.previewPlate.frame:SetPoint("TOP", window.previewScene, "TOP", plateX, plateY)
  end
  if beside then
    mark:SetPoint("LEFT", window.previewTarget.frame, "RIGHT", 2, 8)
  else
    anchorOnPlate(mark, window.previewPlate.frame, window.previewBar)
  end
  mark:SetSize(M.settings.size, M.settings.size)
  mark.texture:SetTexture(rangeIcon(state))
  mark:SetShown(on and (not preview.noPlate or beside) and true or false)
  local stateText = state == "in" and BIT.L("In range - the green checkmark") or BIT.L("Out of range - the red X")
  if preview.noPlate and not beside then
    stateText = BIT.L("No nameplate - marker hidden")
  elseif not on then
    stateText = string.format(BIT.L("%s (off on your target)"), stateText)
  end
  window.previewState:SetText(stateText)
  local dim = M.settings.dimIcons and state == "out"
  window.previewButtonIcon:SetDesaturated(dim)
  local tone = dim and 0.6 or 1
  window.previewButtonIcon:SetVertexColor(tone, tone, tone)
  window.previewButtonNote:SetText(dim and BIT.L("Grey and dim out of range")
    or (state == "out" and BIT.L("Left alone - the dimming is off") or BIT.L("Its own colours in range")))
end

local function changed()
  -- The rows follow the settings again after a preset or a reset (a stale ticked box over a
  -- hidden mark reads as a broken preview).
  refreshControls()
  updatePreview()
  -- Slider drags must not re-probe the spell list each step: the poll (0.1s)
  -- re-runs update() and the dimming follows the next range indicator call.
  M.RefreshDimming()
  if window and window.spellsLine then
    local names = table.concat(M.Spells(), ", ")
    window.spellsLine:SetText(string.format(BIT.L("Measured by: %s"),
      names ~= "" and names or BIT.L("no spell of this class")))
  end
end

local function set(key) return function(v) M.settings[key] = v; changed() end end
local function get(key) return function() return M.settings[key] end end

---------------------------------------------------------------------------------------------
-- Controls
---------------------------------------------------------------------------------------------

local function rowOpts(opts)
  opts = opts or {}
  return { tooltip = opts.tooltip, enabledIf = opts.enabledIf, layout = opts.layout, suffix = opts.suffix,
    display = opts.display, format = opts.format, settings = function() return M.settings end, register = function(row) table.insert(controls, row) end }
end

-- The check box, slider and the bare row are the shared ones (Core/LookRows.lua): every module's options look the same.
local function makeRow(parent, labelText, opts)
  return BIT.Looks.Rows.Row(parent, labelText, rowOpts(opts))
end

-- get/set work on the settings or on the preview's own state.
local function checkboxRow(parent, labelText, get, set, opts)
  return BIT.Looks.Rows.Check(parent, labelText, get, set, rowOpts(opts))
end

local function checkbox(parent, key, labelText, opts)
  return checkboxRow(parent, labelText, get(key), set(key), opts)
end

local function sliderRow(parent, labelText, min, max, step, get, set, opts)
  return BIT.Looks.Rows.Slider(parent, labelText, min, max, step, get, set, rowOpts(opts))
end

local function slider(parent, key, labelText, min, max, step, opts)
  return sliderRow(parent, labelText, min, max, step, get(key), set(key), opts)
end

local function choice(parent, key, labelText, list, opts)
  return BIT.Looks.Rows.Choice(parent, labelText, list, get(key), set(key), rowOpts(opts))
end

-- A one-line text setting: a spell name or id.
local function editRow(parent, key, labelText, opts)
  opts = opts or {}
  local row = makeRow(parent, labelText, opts)
  local getText, setText = get(key), set(key)
  local box = BIT.UI.EditBox(row, row.layout.control, 22)
  box:SetPoint("LEFT", row, "LEFT", row.layout.label, 0)
  box:SetScript("OnEnterPressed", function(self) setText(self:GetText() or ""); self:ClearFocus() end)
  box:SetScript("OnEditFocusLost", function(self) setText(self:GetText() or "") end)
  box:SetScript("OnEscapePressed", function(self) self:SetText(getText() or ""); self:ClearFocus() end)
  function row:Refresh()
    box:SetText(getText() or "")
    self:ApplyEnabled(box)
  end
  return row
end

---------------------------------------------------------------------------------------------
-- Tabs
---------------------------------------------------------------------------------------------

local subTabs
local function selectTab(tab)
  if subTabs then subTabs:Select(tab) end
end

-- A tab whose methods add rows top to bottom and remember the setting keys, for "Reset this tab".
local function addTab(name)
  if not subTabs then
    subTabs = BIT.UI.SubTabs(window.settingsArea, {
      list = tabs,
      onSelect = function(tab) activeTab = tab end,
    })
  end
  local tab = subTabs:Add(name)
  local function place(row, key)
    row:SetPoint("TOPLEFT", tab.content, "TOPLEFT", 0, -tab.y)
    tab.y = tab.y + (row.standard and row:GetHeight() or ROW_HEIGHT)
    if key then table.insert(tab.keys, key) end
    return row
  end
  function tab:checkbox(key, ...) return place(checkbox(self.content, key, ...), key) end
  function tab:slider(key, ...) return place(slider(self.content, key, ...), key) end
  function tab:choice(key, ...) return place(choice(self.content, key, ...), key) end
  function tab:edit(key, ...) return place(editRow(self.content, key, ...), key) end
  function tab:gap() self:Gap(8) end
  function tab:finish() self:Finish() end
  return tab
end

local function resetTab(tab)
  for _, key in ipairs(tab.keys) do M.settings[key] = DEFAULTS[key] end
  changed()
end

local function applyPreset(preset)
  for key, value in pairs(preset.values) do M.settings[key] = value end
  changed()
  BIT.Say(string.format(BIT.L("%s preset applied."), BIT.L(preset.label)))
end

---------------------------------------------------------------------------------------------
-- The live preview: a mock nameplate and a mock action bar button
---------------------------------------------------------------------------------------------

local function buildLivePreview(pane)
  local SIDE = 12
  local CARD_WIDTH = PREVIEW_WIDTH - 2 * SIDE -- 266

  BIT.UI.PreviewHeader(pane, "Live preview", SIDE)

  -- A mock nameplate of an enemy: the mark goes above its health bar, where the real one goes.
  -- The shared preview kit draws the plate from the client's own atlases, so this reads like
  -- the DoT preview and the game's HUD alike.
  local scene = BIT.UI.Preview.Scene(pane, CARD_WIDTH, 184)
  scene:SetPoint("TOP", pane, "TOP", 0, -44)
  local plate = BIT.UI.Preview.Nameplate(scene, { width = 190, health = 72 })
  plate.frame:SetPoint("TOP", scene, "TOP", 0, -140)
  local bar = plate.bar
  local target = BIT.UI.Preview.TargetFrame(scene, { name = "Murloc Raider", level = "12", health = 72 })
  target.frame:SetScale(0.7)
  target.frame:Hide()

  -- The mark, painted above the mock nameplate as the real one is above the real one.
  local mark = CreateFrame("Frame", nil, scene)
  mark:SetFrameLevel(plate.frame:GetFrameLevel() + 10)
  mark.texture = mark:CreateTexture(nil, "OVERLAY")
  mark.texture:SetAllPoints()
  mark.texture:SetTexture(rangeIcon("in"))
  window.previewBar, window.previewIcon = bar, mark
  window.previewScene, window.previewPlate, window.previewTarget = scene, plate, target

  window.previewState = pane:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  window.previewState:SetPoint("TOPLEFT", scene, "BOTTOMLEFT", 0, -6)
  window.previewState:SetPoint("TOPRIGHT", scene, "BOTTOMRIGHT", 0, -6)
  window.previewState:SetJustifyH("LEFT")

  -- Try it: the preview's own state, not a setting.
  local tryIt = BIT.Looks.TryItHeader(pane, window.previewState, 0, -12)
  local toggle = checkboxRow(pane, "Try: out of range",
    function() return preview.out end,
    function(v) preview.out = v; changed() end,
    { layout = PREVIEW_LAYOUT,
      tooltip = "The preview only: the red X while it is checked, the green checkmark while it is not." })
  toggle:SetPoint("TOPLEFT", tryIt, "BOTTOMLEFT", -6, -4)
  local noPlate = checkboxRow(pane, "Try: no nameplate",
    function() return preview.noPlate end,
    function(v) preview.noPlate = v; changed() end,
    { layout = PREVIEW_LAYOUT,
      tooltip = "Preview the target without a visible nameplate." })
  noPlate:SetPoint("TOPLEFT", toggle, "BOTTOMLEFT", 0, 0)

  -- SIMULATE: the target steps in and out of range, then loses its nameplate.
  local saved
  local simulate = BIT.Looks.Simulate(pane, noPlate, {
    x = 6, y = -6, length = 7,
    text = "The target steps in and out of range, then loses its nameplate.",
    start = function() saved = { out = preview.out, noPlate = preview.noPlate } end,
    frame = function(t)
      preview.noPlate = t >= 5
      preview.out = t < 5 and math.floor(t / 1.25) % 2 == 1 or false
      changed()
    end,
    finish = function()
      if saved then preview.out, preview.noPlate = saved.out, saved.noPlate end
      changed()
    end,
  })

  -- The action bar button the module dims.
  local barCard = CreateFrame("Frame", nil, pane, "BackdropTemplate")
  barCard:SetSize(CARD_WIDTH, 56)
  barCard:SetPoint("TOPLEFT", simulate, "BOTTOMLEFT", 0, -8)
  setBackdrop(barCard, 0.07)
  local button = CreateFrame("Frame", nil, barCard, "BackdropTemplate")
  button:SetSize(36, 36)
  button:SetPoint("LEFT", barCard, "LEFT", 12, 0)
  button:SetBackdrop({ edgeFile = WHITE, edgeSize = 1 })
  button:SetBackdropBorderColor(0, 0, 0, 1)
  local buttonIcon = button:CreateTexture(nil, "BACKGROUND")
  buttonIcon:SetPoint("TOPLEFT", 1, -1)
  buttonIcon:SetPoint("BOTTOMRIGHT", -1, 1)
  buttonIcon:SetTexture("Interface\\Icons\\Spell_Fire_Immolation")
  buttonIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  local hotkey = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmallGray")
  hotkey:SetPoint("TOPRIGHT", button, "TOPRIGHT", -2, -2)
  hotkey:SetText("1")
  window.previewButtonIcon = buttonIcon
  window.previewButtonNote = barCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  window.previewButtonNote:SetPoint("LEFT", button, "RIGHT", 10, 0)
  window.previewButtonNote:SetPoint("RIGHT", barCard, "RIGHT", -8, 0)
  window.previewButtonNote:SetJustifyH("LEFT")

  BIT.UI.PreviewHint(pane, "A sample only: the mark and the dimming happen on your own target and bars.", SIDE)
end

local function buildTabs()
  local iconTab = addTab("Icon")
  iconTab:checkbox("showIn", "Checkmark in range",
    { tooltip = "The green checkmark over your target while one of the measuring spells reaches it." })
  iconTab:checkbox("showOut", "Red X out of range",
    { tooltip = "The red X over your target while none of the measuring spells reaches it." })
  iconTab:checkbox("frameFirst", "Beside the target frame, even with a nameplate",
    { tooltip = "The mark sits beside the target frame instead of above the target's nameplate. "
      .. "Without a target frame on screen it stays above the nameplate." })
  iconTab:checkbox("besideFrame", "Beside the target frame without a nameplate",
    { tooltip = "Without a nameplate (nameplates off, the target off screen) the mark sits beside "
      .. "the target frame instead." })
  iconTab:gap()
  local shown = function(s) return s.showIn or s.showOut end
  iconTab:slider("size", "Mark size", 12, 64, 2,
    { enabledIf = shown, tooltip = "The mark's size in pixels." })
  iconTab:choice("position", "Nameplate position", POSITIONS,
    { enabledIf = shown, tooltip = "Where the range mark sits around the target's nameplate health bar." })
  iconTab:slider("offsetX", "Horizontal offset", -180, 180, 1,
    { enabledIf = shown, tooltip = "Pixels right (+) or left (-) of the chosen nameplate position." })
  iconTab:slider("offset", "Vertical offset", -120, 140, 1,
    { enabledIf = shown, tooltip = "Pixels up (+) or down (-) from the chosen nameplate position." })

  local barTab = addTab("Action bar")
  barTab:checkbox("dimIcons", "Grey out action bar icons",
    { tooltip = "While the target is out of an action's range its icon goes grey and dim, on top "
      .. "of the game's red key binding." })

  local spellTab = addTab("Spell")
  spellTab:edit("spell", "Measure by this spell",
    { tooltip = "A spell name or id of your own to measure the range by; empty: your class's "
      .. "main attacks." })
  spellTab:gap()
  window.spellsLine = spellTab.content:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  window.spellsLine:SetPoint("TOPLEFT", spellTab.content, "TOPLEFT", 6, -spellTab.y)
  window.spellsLine:SetWidth(464)
  window.spellsLine:SetJustifyH("LEFT")
  spellTab.y = spellTab.y + 24
  for _, tab in ipairs(tabs) do tab:finish() end
end

-- The presets, the preview and the settings in the tab's content frame: the presets
-- right-aligned above the two columns, the live preview on the left, the tabs on the right.
local function buildContent(top, anchor)
  tabs, activeTab = {}, nil
  local presetLabel = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  local presetButton = BIT.Looks.PresetButton(window, PRESETS, applyPreset)
  presetButton:SetPoint("RIGHT", anchor, "LEFT", -8, 0)
  presetLabel:SetPoint("RIGHT", presetButton, "LEFT", -8, 0)
  presetLabel:SetText(BIT.L("Range"))
  BIT.UI.TabSummary(window, BIT.L("A red X over your target while it is out of range, a green checkmark while it is in range."), presetLabel)

  local pane = CreateFrame("Frame", nil, window, "BackdropTemplate")
  pane:SetPoint("TOPLEFT", 10, -top)
  pane:SetPoint("BOTTOMLEFT", 10, 10)
  pane:SetWidth(PREVIEW_WIDTH)
  setBackdrop(pane, 0.09)
  buildLivePreview(pane)

  local area = CreateFrame("Frame", nil, window, "BackdropTemplate")
  area:SetPoint("TOPLEFT", pane, "TOPRIGHT", 10, 0)
  area:SetPoint("BOTTOMRIGHT", -10, 10)
  setBackdrop(area, 0.09)
  window.settingsArea = area

  local divider = area:CreateTexture(nil, "ARTWORK")
  divider:SetColorTexture(unpack(BIT.UI.COLOR.divider))
  divider:SetHeight(1)
  divider:SetPoint("TOPLEFT", 8, -34)
  divider:SetPoint("TOPRIGHT", -8, -34)

  buildTabs()
  local reset = BIT.Looks.ResetButton(area, function() resetTab(activeTab) end)
  reset:SetPoint("BOTTOMRIGHT", -10, 10)

  window:SetScript("OnShow", function()
    refreshControls()
    updatePreview()
  end)
  selectTab(tabs[1])
  changed()
end

if BIT.Art and type(BIT.Art.Subscribe) == "function" then
  BIT.Art.Subscribe(function()
    update()
    updatePreview()
  end)
end

BIT.RegisterTab("Range", {
  defaults = DEFAULTS,
  buildPreview = buildRangePreview,
  previewRender = renderRangePreview,
  capabilities = { roles = { "good", "bad", "muted", "text" }, shapes = false,
    geometry = false, border = false, font = true, scale = true, opacity = true },
  title = "Range",
  summary = "A red X over your target while it is out of range, a green checkmark while it is in range.",
  width = WINDOW_WIDTH, height = WINDOW_HEIGHT,
  build = function(parent)
    window = parent
    local anchor = CreateFrame("Frame", nil, parent)
    anchor:SetSize(1, 22)
    anchor:SetPoint("TOPRIGHT", -10, -8)
    buildContent(PREVIEW_TOP, anchor)
  end,
})
BIT.tabWords.range = "Range"
