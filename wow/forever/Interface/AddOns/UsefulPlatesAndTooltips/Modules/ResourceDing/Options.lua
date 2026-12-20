-- UsefulPlatesAndTooltips module ResourceDing: adapted from ResourceDing/Settings.lua at 540b462.
-- Maintained directly in this module.
local _, BIT = ...
local Addon = BIT.Module("ResourceDing")

local PANE_WIDTH = 290
local ROW_HEIGHT = 26
local SETTINGS_LAYOUT = BIT.Looks.LAYOUT -- one geometry for every module's rows (Core/LookRows.lua)
local PREVIEW_LAYOUT = BIT.Looks.PREVIEW_LAYOUT
local DISABLED_ALPHA = 0.35
local MAX_POINTS = 5

local controls = {}
local tabs, activeTab = {}, nil
local settingsArea
local previewState = { points = 5 }
local previewScene
local applySetting, updateLivePreview, refreshControls

local function clampNumber(value, low, high, fallback)
  value = tonumber(value)
  if value == nil or value ~= value then value = fallback end
  if value < low then value = low elseif value > high then value = high end
  return value
end

local function setBackdrop(frame, shade, alpha)
  BIT.UI.Backdrop(frame, shade, alpha)
end

local function previewIsShards()
  return activeTab and activeTab.name == "Shards"
end

local function previewOffsetKey()
  return previewIsShards() and "shardOffset" or "dotOffset"
end

local function soundEntries()
  local entries = {}
  for _, key in ipairs(Addon.SOUND_ORDER) do
    entries[#entries + 1] = { key = key, name = Addon.SOUNDS[key].name }
  end
  return entries
end

local function rowOpts(opts)
  opts = opts or {}
  return { tooltip = opts.tooltip, enabledIf = opts.enabledIf, layout = opts.layout, suffix = opts.suffix,
    display = opts.display, format = opts.format, settings = function() return Addon.db end,
    register = function(row) table.insert(controls, row) end }
end

-- The check box, slider, button and the bare row are the shared ones (Core/LookRows.lua): every module's options look the same.
local function makeRow(parent, labelText, opts)
  return BIT.Looks.Rows.Row(parent, labelText, rowOpts(opts))
end

local function checkboxRow(parent, labelText, get, set, opts)
  local row = BIT.Looks.Rows.Check(parent, labelText, get, set, rowOpts(opts))
  row.widget.Refresh = function() row:Refresh() end
  return row, row.widget
end

local function sliderRow(parent, labelText, min, max, step, get, set, opts)
  local row = BIT.Looks.Rows.Slider(parent, labelText, min, max, step, get, set, rowOpts(opts))
  row.widget.Refresh = function() row:Refresh() end
  return row, row.widget
end

local function checkbox(parent, key, labelText, opts)
  return checkboxRow(parent, labelText,
    function() return Addon.db[key] end,
    function(value) applySetting(key, value) end, opts)
end

-- opts.up: the saved value counts down (negative = above the bar), the slider shows it the other way round
-- (positive = up, like every other offset in the addon). Nothing saved changes.
local function slider(parent, key, labelText, min, max, step, opts)
  if opts and opts.up then
    return sliderRow(parent, labelText, 0 - max, 0 - min, step,
      function() return 0 - (Addon.db[key] or 0) end,
      function(value) applySetting(key, 0 - value) end, opts)
  end
  return sliderRow(parent, labelText, min, max, step,
    function() return Addon.db[key] end,
    function(value) applySetting(key, value) end, opts)
end

local function actionRow(parent, labelText, buttonText, onClick, opts)
  local row = BIT.Looks.Rows.Button(parent, labelText, buttonText, onClick, rowOpts(opts))
  return row, row.widget
end

-- A choice of sound for a setting (a key of Addon.SOUNDS); picking one plays it. The same drop-down as every other choice.
local function soundRow(parent, labelText, setting, frameName, opts)
  local list = {}
  for _, key in ipairs(Addon.SOUND_ORDER) do list[#list + 1] = { id = key, label = Addon.SOUNDS[key].name } end
  local row = BIT.Looks.Rows.Choice(parent, labelText, list, function() return Addon.db[setting] end, function(key)
    Addon.db[setting] = key
    Addon.PlaySoundKey(key)
  end, rowOpts(opts))
  return row, row.widget
end

local function noteRow(parent, text, height)
  local row = CreateFrame("Frame", nil, parent)
  row:SetSize(SETTINGS_LAYOUT.label + SETTINGS_LAYOUT.control + 50, height or 40)
  row.text = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  row.text:SetPoint("TOPLEFT", 6, 0)
  row.text:SetPoint("TOPRIGHT", -6, 0)
  row.text:SetJustifyH("LEFT")
  row.text:SetWordWrap(true)
  row.text:SetText(text)
  function row:Refresh() end
  table.insert(controls, row)
  return row
end

-- One change path for every control and for "Reset this tab": the same side effects the
-- flat panel had (dots and diamonds follow at once), then the preview and the twin
-- controls (a setting appears both in its tab and in the preview's TRY IT block).
function applySetting(key, value, quiet)
  local db = Addon.db
  if not db then return end
  if key == "enabled" then
    db.enabled = value
    Addon.ResetPowerState()
    Addon.RefreshMarks()
  elseif key == "combatOnly" then
    db.combatOnly = value
    Addon.ResetPowerState()
  elseif key == "fullSound" then
    db.fullSound = value
    Addon.ResetPowerState()
  elseif key == "sound" or key == "manaSound" then
    db[key] = value
    if not quiet then Addon.PlaySoundKey(value) end
  elseif key == "dots" then
    db.dots = value
    if Addon.RefreshDots then Addon.RefreshDots() end
  elseif key == "shards" then
    db.shards = value
  elseif key == "shardDiamonds" then
    db.shardDiamonds = value
    Addon.RefreshMarks()
  elseif key == "mana" then
    db.mana = value
    if Addon.ResetMana then Addon.ResetMana() end
  elseif key == "dotSize" then
    db.dotSize = clampNumber(value, 8, 24, 14)
    if Addon.RefreshDots then Addon.RefreshDots() end
    if Addon.RefreshShards then Addon.RefreshShards() end -- the diamonds size from dotSize too
  elseif key == "dotOffset" then
    db.dotOffset = clampNumber(value, -140, 80, -52)
    if Addon.RefreshDots then Addon.RefreshDots() end
  elseif key == "shardOffset" then
    db.shardOffset = clampNumber(value, -140, 80, -52)
    if Addon.RefreshShards then Addon.RefreshShards() end
  elseif key == "manaPercent" then
    db.manaPercent = value
    db.manaLevels[Addon.manaClass] = value -- this class's level only
    if Addon.ResetMana then Addon.ResetMana() end
  end
  if not quiet then
    refreshControls()
    updateLivePreview()
  end
end

local function defaultFor(key)
  if key == "manaPercent" then
    return Addon.DefaultManaPercent and Addon.DefaultManaPercent() or 100
  end
  return Addon.defaults and Addon.defaults[key]
end

---------------------------------------------------------------------------
-- Live preview: a mock enemy health bar with the dots and diamonds the live
-- HUD draws (Dots.lua / Shards.lua layout, sizes and clamps), over fixed data.
---------------------------------------------------------------------------

local plateClashRow

function updateLivePreview()
  local scene = previewScene
  if not scene or not Addon.db then return end
  scene.updates = (scene.updates or 0) + 1
  local db = Addon.db
  local size = clampNumber(db.dotSize, 8, 24, 14)
  local dotOffset = clampNumber(db.dotOffset, -140, 80, -52)
  local shardOffset = clampNumber(db.shardOffset, -140, 80, -52)
  if plateClashRow and plateClashRow.text and BIT.Plate and type(BIT.Plate.ClashText) == "function" then
    plateClashRow.text:SetText(BIT.Plate.ClashText())
  end
  local points = math.floor(tonumber(previewState.points) or MAX_POINTS)
  if points < 0 then points = 0 elseif points > MAX_POINTS then points = MAX_POINTS end

  local style
  if BIT.Style and type(BIT.Style.Resolve) == "function" then
    local ok, resolved = pcall(BIT.Style.Resolve, "ResourceDing")
    if ok and type(resolved) == "table" then style = resolved end
  end

  local shards = previewIsShards()
  local showDots = db.enabled and db.dots and not shards
  local showDiamonds = db.enabled and db.shardDiamonds and points > 0 and shards
  -- Center the ensemble (the plate with the dots and diamonds hanging off its bar, whose
  -- offsets are the user's own sliders) in the scene. The rows seat their top 30 below the
  -- plate top (the bar bottom) plus the offset; 36 is the plate's height.
  if scene.plate then
    local above, below = 0, 0
    if showDots then
      above = math.max(above, math.max(0, -(30 + dotOffset)))
      below = math.max(below, math.max(0, dotOffset + size - 6))
    end
    if showDiamonds then
      above = math.max(above, math.max(0, -(30 + shardOffset)))
      below = math.max(below, math.max(0, shardOffset + size - 6))
    end
    local sceneH = select(2, pcall(scene.GetHeight, scene))
    sceneH = type(sceneH) == "number" and sceneH or 180
    scene.plate.frame:SetPoint("TOP", scene, "TOP", 0, -(sceneH / 2 - 18 + (above - below) / 2))
  end
  scene.dotsRow:SetShown(showDots)
  scene.dotsRow:ClearAllPoints()
  scene.dotsRow:SetPoint("TOP", scene.healthBar, "BOTTOM", 0, -dotOffset)
  local gap = math.max(2, math.floor(size / 4))
  scene.dotsRow:SetSize(MAX_POINTS * size + (MAX_POINTS - 1) * gap, size)
  for i = 1, MAX_POINTS do
    local dot = scene.dots[i]
    if not dot then
      dot = Addon.MakeCircleDot(scene.dotsRow, size)
      scene.dots[i] = dot
    end
    dot:SetShown(showDots)
    if dot.overlay then dot.overlay:SetShown(showDots) end
    if showDots then
      dot:SetSize(size, size)
      dot:ClearAllPoints()
      dot:SetPoint("LEFT", scene.dotsRow, "LEFT", (i - 1) * (size + gap), 0)
      Addon.LayoutCircleChrome(dot)
      dot:SetMinMaxValues(i - 1, i)
      dot:SetValue(points)
      if dot.overlay then
        dot.overlay:SetMinMaxValues(MAX_POINTS - 1, MAX_POINTS)
        dot.overlay:SetValue(points)
      end
      if dot.glow and dot.glow.SetShown then dot.glow:SetShown(i == points) end
      Addon.PaintCircleDot(dot, style, i, MAX_POINTS, points >= MAX_POINTS)
    end
  end

  local shardStep = Addon.ShardStep and Addon.ShardStep(size) or size
  local shardSpan = points > 0 and ((points - 1) * shardStep + size) or size
  scene.shardsRow:SetShown(showDiamonds)
  scene.shardsRow:ClearAllPoints()
  scene.shardsRow:SetPoint("TOP", scene.healthBar, "BOTTOM", 0, -shardOffset)
  scene.shardsRow:SetSize(math.max(2, shardSpan), size)
  for i = 1, MAX_POINTS do
    local diamond = scene.diamonds[i]
    if showDiamonds and i <= points then
      if not diamond then
        diamond = Addon.CreateShard(scene.shardsRow)
        scene.diamonds[i] = diamond
      end
      Addon.LayoutShard(diamond, size)
      Addon.PaintShard(diamond, style, i == points)
      diamond:ClearAllPoints()
      diamond:SetPoint("LEFT", scene.shardsRow, "LEFT", (i - 1) * shardStep, 0)
      diamond:Show()
    elseif diamond then
      diamond:Hide()
    end
  end

  local caption
  if shards then
    caption = points >= MAX_POINTS and BIT.L("Sample: %d of %d soul shards (full)") or BIT.L("Sample: %d of %d soul shards")
  else
    caption = points >= MAX_POINTS and BIT.L("Sample: %d of %d combo points (full)") or BIT.L("Sample: %d of %d combo points")
  end
  scene.caption:SetText(string.format(caption, points, MAX_POINTS))
  if scene.pointsControl then scene.pointsControl.label:SetText(shards and BIT.L("Soul shards") or BIT.L("Combo points")) end
  if scene.diamondsControl then scene.diamondsControl:SetShown(shards) end
end

local function buildLivePreview(pane)
  BIT.UI.PreviewHeader(pane, "Live preview", 12)

  -- The scene and the mock enemy nameplate come from the shared preview kit (built from the
  -- client's own atlases), so the dots sit under a plate that reads like the game's own HUD.
  local scene = BIT.UI.Preview.Scene(pane, PANE_WIDTH - 24, 180)
  scene:SetPoint("TOP", pane, "TOP", 0, -44)
  local plate = BIT.UI.Preview.Nameplate(scene, { width = 190, health = 62 })
  plate.frame:SetPoint("TOP", scene, "TOP", 0, -57)
  scene.plate = plate
  scene.healthBar = plate.bar
  scene.dotsRow = CreateFrame("Frame", nil, scene)
  scene.shardsRow = CreateFrame("Frame", nil, scene)
  scene.dots, scene.diamonds = {}, {}
  scene.caption = scene:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  scene.caption:SetPoint("BOTTOM", scene, "BOTTOM", 0, 6)
  scene.caption:SetWidth(PANE_WIDTH - 40)
  scene.caption:SetJustifyH("CENTER")
  previewScene = scene

  local tryIt = BIT.Looks.TryItHeader(pane, scene, 0, -14)

  local points = sliderRow(pane, "Combo points", 0, MAX_POINTS, 1,
    function() return previewState.points end,
    function(value) previewState.points = value; updateLivePreview() end,
    { layout = PREVIEW_LAYOUT, tooltip = "How many combo points or soul shards the sample shows." })
  scene.pointsControl = points
  points:SetPoint("TOPLEFT", tryIt, "BOTTOMLEFT", -6, -6)
  local size = sliderRow(pane, "Dot size (saved)", 8, 24, 1,
    function() return Addon.db.dotSize end,
    function(value) applySetting("dotSize", value) end,
    { layout = PREVIEW_LAYOUT, tooltip = "Size of the combo points and soul shards. This changes the saved setting, the same one as on the Combo tab." })
  size:SetPoint("TOPLEFT", points, "BOTTOMLEFT", 0, 0)
  local offset = sliderRow(pane, "Height (saved)", -80, 140, 1,
    function() return 0 - (Addon.db[previewOffsetKey()] or 0) end,
    function(value) applySetting(previewOffsetKey(), 0 - value) end,
    { layout = PREVIEW_LAYOUT, tooltip = "Height of the resource in the selected tab. Positive is up, negative is under the bar. This changes the saved setting, the same one as on the Combo / Shards tab." })
  offset:SetPoint("TOPLEFT", size, "BOTTOMLEFT", 0, 0)
  local diamonds = checkboxRow(pane, "Shard diamonds",
    function() return Addon.db.shardDiamonds end,
    function(value) applySetting("shardDiamonds", value) end,
    { layout = PREVIEW_LAYOUT, tooltip = "Purple diamonds under the target, the same setting as the Shards tab." })
  diamonds:SetPoint("TOPLEFT", offset, "BOTTOMLEFT", 0, 0)
  scene.diamondsControl = diamonds

  -- SIMULATE: the points come in one by one, then the finisher spends them.
  local savedPoints
  local simulate = BIT.Looks.Simulate(pane, diamonds, {
    x = 6, y = -8, length = 8,
    text = "The points come in one by one, then the finisher spends them.",
    start = function() savedPoints = previewState.points end,
    frame = function(t)
      local step = math.floor(t / 1)
      previewState.points = step > MAX_POINTS and 0 or math.min(MAX_POINTS, step)
      updateLivePreview()
    end,
    finish = function()
      previewState.points = savedPoints
      refreshControls()
      updateLivePreview()
    end,
  })

  BIT.UI.PreviewHint(pane, "Hear a single cue when your class finisher resource reaches maximum. "
    .. "The preview is a silent sample drawn with the live dots and diamonds, not your target.", 12)
  updateLivePreview()
end

---------------------------------------------------------------------------
-- Tabs
---------------------------------------------------------------------------

local subTabs
local function selectTab(tab)
  if subTabs then subTabs:Select(tab) end
end

-- A tab whose methods add rows top to bottom and remember the setting keys, for "Reset this tab".
local function addTab(name)
  if not subTabs then
    subTabs = BIT.UI.SubTabs(settingsArea, {
      list = tabs,
      getResetButton = function() return Addon.settingsPanel and Addon.settingsPanel.resetButton end,
      onSelect = function(tab)
        activeTab = tab
        refreshControls()
        updateLivePreview()
      end,
    })
  end
  local tab = subTabs:Add(name)
  tab.widgets = {}

  local function place(row, key)
    row:SetPoint("TOPLEFT", tab.inner, "TOPLEFT", 0, -tab.y)
    tab.y = tab.y + (type(row.GetHeight) == "function" and row:GetHeight() or ROW_HEIGHT)
    if type(key) == "string" then
      table.insert(tab.keys, key)
      if row.widget then tab.widgets[key] = row.widget end
    end
    return row
  end

  function tab:checkbox(key, labelText, opts)
    return place(checkbox(self.inner, key, labelText, opts), key)
  end
  function tab:slider(key, labelText, min, max, step, opts)
    return place(slider(self.inner, key, labelText, min, max, step, opts), key)
  end
  function tab:sound(key, labelText, frameName, opts)
    return place(soundRow(self.inner, labelText, key, frameName, opts), key)
  end
  function tab:action(labelText, buttonText, onClick, opts)
    return place((actionRow(self.inner, labelText, buttonText, onClick, opts)))
  end
  function tab:note(text)
    return place(noteRow(self.inner, text))
  end
  function tab:gap() self:Gap(8) end
  return tab
end

local function resetTab(tab)
  if not tab then return end
  if tab.reset then tab.reset() end
  for _, key in ipairs(tab.keys) do
    applySetting(key, defaultFor(key), true)
  end
  refreshControls()
  updateLivePreview()
end

---------------------------------------------------------------------------
-- The tab's content
---------------------------------------------------------------------------

local function buildTabs()
  local widgets = {}

  local dots = addTab("Combo")
  dots:checkbox("dots", "Show the points as dots under the target's nameplate",
    { tooltip = "Your class resource as circles below the target's health bar. Warlocks use these when shard diamonds are off." })
  dots:slider("dotSize", "Dot / diamond size", 8, 24, 1,
    { enabledIf = function(db) return db.dots or db.shardDiamonds end, tooltip = "How big the circles and the shard diamonds are." })
  dots:slider("dotOffset", "Dot height above the bar", -140, 80, 1,
    { up = true, enabledIf = function(db) return db.dots end, tooltip = "How high the dots sit above the health bar. Positive is up, negative is under the bar. The same seat as the hunter rail." })
  plateClashRow = dots:note(BIT.L("Nameplate lanes"))
  if plateClashRow and plateClashRow.text and BIT.Plate and type(BIT.Plate.ClashText) == "function" then
    plateClashRow.text:SetText(BIT.Plate.ClashText())
  end
  dots:gap()

  local shards = addTab("Shards")
  shards:checkbox("shards", "Sound when a shard comes in",
    { tooltip = "One cue for a new whole Soul Shard: player power on Retail, bag items on Classic. This also announces the last shard when the bar fills." })
  shards:checkbox("shardDiamonds", "Purple diamonds under the target",
    { tooltip = "Each Soul Shard as a purple diamond below the target's health bar." })
  shards:slider("shardOffset", "Shard height above the bar", -140, 80, 1,
    { up = true, enabledIf = function(db) return db.shardDiamonds end, tooltip = "How high the diamonds sit above the health bar. Positive is up, negative is under the bar; they move independently of the dots." })
  shards:gap()

  local mana = addTab("Mana")
  mana:checkbox("mana", "Sound when mana reaches the level",
    { tooltip = "One cue when your mana climbs back to the level." })
  mana:slider("manaPercent", "Mana level, %", 50, 100, 5, { suffix = "%", enabledIf = function(db) return db.mana end })
  mana:sound("manaSound", "Sound at the level", "UsefulPlatesAndTooltips_ResourceDingManaSoundDropdown",
    { enabledIf = function(db) return db.mana end })
  mana:gap()

  local sound = addTab("Sound")
  sound:checkbox("enabled", "Sounds, dots and diamonds",
    { tooltip = "The whole module: the finisher sound and the marks under the target." })
  sound:checkbox("fullSound", "Sound when the bar fills",
    { tooltip = "The cue at full combo points. Unchecked keeps the dots and diamonds and only mutes this sound.",
      enabledIf = function(db) return db.enabled end })
  sound:checkbox("combatOnly", "Only play while in combat",
    { tooltip = "A full bar out of combat stays quiet; it dings the moment combat starts.",
      enabledIf = function(db) return db.enabled end })
  sound:sound("sound", "Sound", "UsefulPlatesAndTooltips_ResourceDingSoundDropdown")
  sound:action("Hear it", "Test sound", Addon.PlaySelectedSound)

  local names, seen = {}, {}
  for _, resource in pairs(Addon.RESOURCES) do
    if not seen[resource.name] then
      seen[resource.name] = true
      names[#names + 1] = BIT.L(resource.name)
    end
  end
  table.sort(names)
  sound:note(string.format(BIT.L("Supported: %s. Classes without one of these get no finisher sound."),
    table.concat(names, ", ")))
  sound:gap()

  local appearance = addTab("Appearance")
  appearance.hasOwnReset = true -- BIT.UI.Appearance owns its own scope-aware reset button
  local editor = BIT.UI.Appearance(appearance.inner, "ResourceDing", {
    roles = Addon.DotStyleRoles, font = true, opacity = true, width = 470, hideSample = true,
  }, updateLivePreview)
  editor:SetPoint("TOPLEFT", 0, 0)
  editor.onLayout = function() appearance.column:Fit(editor:GetHeight() + 12) end
  appearance.y = editor:GetHeight() + 12
  appearance.reset = function() BIT.Style.Reset("ResourceDing") end

  for _, tab in ipairs(tabs) do
    tab.column:Fit(math.max(1, tab.y + 12))
    for key, widget in pairs(tab.widgets) do widgets[key] = widget end
  end
  return widgets
end

function refreshControls()
  for _, row in ipairs(controls) do row:Refresh() end
end

-- Built into its tab of the UsefulPlatesAndTooltips window: the live preview on the left,
-- the settings as tabs on the right, each with "Reset this tab".
function Addon.CreateSettingsPanel(parent)
  if Addon.settingsPanel then
    if parent then Addon.settingsPanel:SetParent(parent) end
    Addon.settingsPanel:SetAllPoints()
    Addon.settingsPanel:Show()
    return Addon.settingsPanel
  end
  local panel = CreateFrame("Frame", nil, parent)
  panel:SetAllPoints()
  panel.name = "ResourceDing"
  Addon.settingsPanel = panel

  local resourceText = BIT.UI.TabSummary(panel, "")
  panel.resourceText = resourceText

  local pane = CreateFrame("Frame", nil, panel, "BackdropTemplate")
  pane:SetPoint("TOPLEFT", 10, -(BIT.UI.TAB_TOP or 44))
  pane:SetPoint("BOTTOMLEFT", 10, 10)
  pane:SetWidth(PANE_WIDTH)
  setBackdrop(pane, 0.09)

  local area = CreateFrame("Frame", nil, panel, "BackdropTemplate")
  area:SetPoint("TOPLEFT", pane, "TOPRIGHT", 10, 0)
  area:SetPoint("BOTTOMRIGHT", -10, 10)
  setBackdrop(area, 0.09)
  panel.settingsArea = area

  local divider = area:CreateTexture(nil, "ARTWORK")
  divider:SetColorTexture(unpack(BIT.UI.COLOR.divider))
  divider:SetHeight(1)
  divider:SetPoint("TOPLEFT", 8, -34)
  divider:SetPoint("TOPRIGHT", -8, -34)

  buildLivePreview(pane)
  settingsArea = area
  local widgets = buildTabs()
  panel.enabled = widgets.enabled
  panel.combatOnly = widgets.combatOnly
  panel.dropdown = widgets.sound
  panel.dots = widgets.dots
  panel.dotSize = widgets.dotSize
  panel.dotOffset = widgets.dotOffset
  panel.shards = widgets.shards
  panel.shardDiamonds = widgets.shardDiamonds
  panel.shardOffset = widgets.shardOffset
  panel.mana = widgets.mana
  panel.manaPercent = widgets.manaPercent
  panel.manaDropdown = widgets.manaSound
  panel.tabs = tabs

  panel.resetButton = BIT.Looks.ResetButton(area, function() resetTab(activeTab) end)
  panel.resetButton:SetPoint("BOTTOMRIGHT", -10, 10)

  panel.refresh = function()
    if not Addon.db then return end
    local resource, current, maximum = Addon.GetResourceState()
    if resource and maximum > 0 and current == nil then
      -- The game is keeping the count to itself just now: Forever, in combat.
      resourceText:SetText(string.format(BIT.L("Detected: %s (count hidden by the game)"), BIT.L(resource.name)))
    elseif resource and maximum > 0 then
      resourceText:SetText(string.format(BIT.L("Detected: %s (%d / %d)"), BIT.L(resource.name), current, maximum))
    elseif resource then
      resourceText:SetText(string.format(BIT.L("Detected: %s (inactive for this spec/form)"), BIT.L(resource.name)))
    else
      resourceText:SetText(BIT.L("No finisher resource for this class"))
    end
    refreshControls()
    updateLivePreview()
  end

  -- The settings framework drives a canvas panel through these; without OnRefresh
  -- the panel keeps whatever it showed when it was built, so the detected resource
  -- and the checkboxes go stale as soon as the player changes spec.
  panel.OnRefresh = panel.refresh
  panel.OnCommit = function() end
  panel.OnDefault = function()
    if Addon.RestoreDefaults then Addon.RestoreDefaults() end
    panel.refresh()
  end
  panel:SetScript("OnShow", panel.refresh)
  if BIT.Style and BIT.Style.Subscribe then
    BIT.Style.Subscribe("ResourceDing", updateLivePreview)
  end

  selectTab(tabs[1])
  panel.refresh()
  return panel
end

function Addon.OpenSettings() BIT.OpenSettings("ResourceDing") end

-- BIT-only settings sample: fixed dots, silent, independent of target, gear and
-- sound. This file is port-generated, but the port is fail-closed on the secret-
-- GUID latch (rd_replay_secret_guid_fix refuses upstream without it), so the seam
-- is edited directly here; a future port unblock must carry it into the recipe.
local PREVIEW_DOT_SIZE = 14
local PREVIEW_GAP = 4
local PREVIEW_X = 118
local PREVIEW_WIDTH = 560
local PREVIEW_TITLE_X = 12
local PREVIEW_TITLE_TOP = -4
local PREVIEW_LABEL_X = 12
local PREVIEW_ROW_GAP = 10
local PREVIEW_BOTTOM = 8
-- Fixed data only: a partial row and a full row. Plain numbers by construction, so the
-- shared DotColor path paints them with no game reads and no audio.
local PREVIEW_ROWS = {
  { label = "3 of 5", count = 3, total = 5 },
  { label = "5 of 5 (full)", count = 5, total = 5 },
}

-- Measured caption height: the native wrapped height when the client offers it,
-- else one honest line at the applied font size. Pure: no game reads.
local function previewTextHeight(fs, style)
  if fs ~= nil and type(fs.GetStringHeight) == "function" then
    local ok, h = pcall(fs.GetStringHeight, fs)
    if ok and type(h) == "number" and h > 0 then return h end
  end
  if style ~= nil and type(style.fontSize) == "number" then return style.fontSize end
  return 12
end

local function previewFixWidth(fs, width)
  if fs == nil then return end
  if type(fs.SetWidth) == "function" then fs:SetWidth(width) end
  if type(fs.SetWordWrap) == "function" then fs:SetWordWrap(true) end
  if type(fs.SetJustifyH) == "function" then fs:SetJustifyH("LEFT") end
end

-- Honest bounds: the title reserves its actual wrapped height, each row's label
-- reserves its own, the circles paint below their caption (never under it), and the
-- scene/scroll height grows while the settings window stays put. Dots keep their
-- fixed 14px size and 1px chrome edges inside the scene at every font size.
local function layoutResourceDingPreview(scene, style)
  if scene == nil or scene.title == nil or scene.rows == nil then return end
  local y = PREVIEW_TITLE_TOP
  local size = clampNumber(Addon.db and Addon.db.dotSize, 8, 24, PREVIEW_DOT_SIZE)
  local gap = math.max(2, math.floor(size / 4))
  scene.title:ClearAllPoints()
  scene.title:SetPoint("TOPLEFT", PREVIEW_TITLE_X, y)
  y = y - previewTextHeight(scene.title, style) - 8
  for r, row in ipairs(scene.rows) do
    row.label:ClearAllPoints()
    row.label:SetPoint("TOPLEFT", PREVIEW_LABEL_X, y)
    local dotsTop = y - previewTextHeight(row.label, style) - 4
    for i, dot in ipairs(row.dots) do
      dot:SetSize(size, size)
      Addon.LayoutCircleChrome(dot)
      dot:ClearAllPoints()
      dot:SetPoint("TOPLEFT", scene, "TOPLEFT",
        PREVIEW_X + (i - 1) * (size + gap), dotsTop)
    end
    y = dotsTop - size - 2 - PREVIEW_ROW_GAP
  end
  local needed = -y + PREVIEW_BOTTOM
  if needed < 1 then needed = 1 end
  scene:SetSize(scene.previewWidth or PREVIEW_WIDTH, needed)
end

local function buildResourceDingPreview(parent)
  local scene = CreateFrame("Frame", nil, parent)
  local parentWidth = parent:GetWidth()
  scene.previewWidth = math.min(PREVIEW_WIDTH, math.max(1, parentWidth - 24))
  scene:SetSize(scene.previewWidth, 96)
  scene.title = scene:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  previewFixWidth(scene.title, scene.previewWidth - 24)
  scene.title:SetPoint("TOPLEFT", PREVIEW_TITLE_X, PREVIEW_TITLE_TOP)
  scene.title:SetText(BIT.L("ResourceDing sample (silent, not your target)"))
  scene.rows = {}
  for r, spec in ipairs(PREVIEW_ROWS) do
    local label = scene:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    previewFixWidth(label, scene.previewWidth - 24)
    label:SetPoint("TOPLEFT", PREVIEW_LABEL_X, -30 - (r - 1) * 30)
    label:SetText(BIT.L(spec.label))
    local row = { label = label, dots = {} }
    for i = 1, spec.total do
      -- The same native circles as the live HUD (Dots.lua), fixed values, never the target.
      local dot = Addon.MakeCircleDot(scene, PREVIEW_DOT_SIZE)
      dot:SetPoint("TOPLEFT", scene, "TOPLEFT", PREVIEW_X + (i - 1) * (PREVIEW_DOT_SIZE + PREVIEW_GAP), -32 - (r - 1) * 30)
      dot:SetMinMaxValues(i - 1, i)
      dot:SetValue(spec.count)
      if dot.overlay then
        dot.overlay:SetMinMaxValues(spec.total - 1, spec.total)
        dot.overlay:SetValue(spec.count)
      end
      row.dots[i] = dot
    end
    scene.rows[r] = row
  end
  return scene
end

local function renderResourceDingPreview(scene, style)
  -- Shared palette only; silent, no game reads, no saved writes. Geometry reflows
  -- honestly with the font (captions measured, scene grown); colours never move it.
  BIT.Style.ApplyText(scene.title, style, "text")
  for r, row in ipairs(scene.rows) do
    local spec = PREVIEW_ROWS[r]
    BIT.Style.ApplyText(row.label, style, "text")
    local full = spec.count >= spec.total
    for i, dot in ipairs(row.dots) do
      dot:SetMinMaxValues(i - 1, i)
      dot:SetValue(spec.count)
      if dot.overlay then
        dot.overlay:SetMinMaxValues(spec.total - 1, spec.total)
        dot.overlay:SetValue(spec.count)
      end
      if dot.glow and dot.glow.SetShown then dot.glow:SetShown(i == spec.count) end
      Addon.PaintCircleDot(dot, style, i, spec.total, full)
    end
  end
  layoutResourceDingPreview(scene, style)
end

BIT.RegisterTab("ResourceDing", {
  buildPreview = buildResourceDingPreview,
  previewRender = renderResourceDingPreview,
  usesStyle = true,
  capabilities = { roles = Addon.DotStyleRoles or { "text" }, shapes = false,
    geometry = false, border = false, font = true, scale = false, opacity = true },
  title = "ResourceDing",
  summary = "A sound when your combo points are full, and the points as dots under the target; for "
    .. "casters a sound when mana climbs to a level, and for warlocks one on each Soul Shard.",
  width = 840, height = 560,
  build = function(parent) Addon.CreateSettingsPanel(parent) end,
})
if BIT.Art and type(BIT.Art.Subscribe) == "function" then
  BIT.Art.Subscribe(function() updateLivePreview() end)
end
BIT.tabWords.ding = "ResourceDing"
