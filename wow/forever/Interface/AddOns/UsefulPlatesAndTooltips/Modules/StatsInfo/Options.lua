-- UsefulPlatesAndTooltips module StatsInfo: settings tab and static tooltip preview.
-- Copyright (c) 2026 Ironship. GPL-3.0-or-later, see LICENSE.

local _, BIT = ...
local M = BIT.Module("StatsInfo")
local core = M._core
local DEFAULTS, DIVIDER, ICONS = core.DEFAULTS, core.DIVIDER, core.ICONS
local MAX_PERCENT, UP = core.MAX_PERCENT, core.UP
local WORTH_SHORT, WORTH_WORDS = core.WORTH_SHORT, core.WORTH_WORDS
local ask, charClass, gearLine, icon = core.ask, core.charClass, core.gearLine, core.icon
local percent, ratingTemplate, tooltipWantsFull = core.percent, core.ratingTemplate, core.tooltipWantsFull
local worthValue, worthWord = core.worthValue, core.worthWord

-- A settings-only sample: an explicit mock item tooltip with this module's own lines on it,
-- not the live GameTooltip and not the character's gear. The preview is static on purpose
-- (the policy DoTInfo's buildDoTPreview follows): every number below is hardcoded, no live
-- API is ever read for it, and it measures nothing and hooks nothing.

-- The sample item and its numbers, fixed: an item against an empty slot, so the worth line
-- carries the whole story ("Against an empty slot: +30 health +45 mana"). The words are the
-- English keys of the locale files, translated when the lines are built; the worth and rating
-- words come from the same helpers the real lines use, so the sample cannot drift from them.
local SAMPLE = {
  title = "Embossed Leather Vest (sample)",
  itemLines = {
    { "Item Level 28", 0.5, 0.5, 0.5 },
    { "120 Armor", 1, 1, 1 },
    { "+3 Stamina", 1, 1, 1 },
    { "+3 Intellect", 1, 1, 1 },
  },
  against = "an empty slot",
  stats = {
    { stat = "+3 Stamina", value = 30, kind = "health" },
    { stat = "+3 Intellect", value = 45, kind = "mana" },
  },
  specs = {
    { icon = "Interface\\Icons\\Spell_Shadow_DeathCoil", name = "Affliction", number = ">300" },
    { icon = "Interface\\Icons\\Spell_Shadow_RainOfFire", name = "Destruction", number = "25" },
  },
}

-- The mock tooltip's lines under the current settings: TooltipLines' own shapes, on the
-- hardcoded numbers above. { text, r, g, b }; the divider and the icon escapes are the ones
-- the real lines carry.
local function sampleLines(iconSize)
  local s = M.settings or DEFAULTS
  local out = {}
  local function add(text, r, g, b) out[#out + 1] = { text = text, r = r, g = g, b = b } end
  add(BIT.L(SAMPLE.title), 1, 1, 1)
  for _, l in ipairs(SAMPLE.itemLines) do add(BIT.L(l[1]), l[2], l[3], l[4]) end
  if not tooltipWantsFull() then
    if s.compare or s.specs then
      local best = SAMPLE.specs[1]
      add(gearLine({ percent = MAX_PERCENT, capped = true, noBaseline = true, kind = "damage" },
        best, { against = {} }), 1, 1, 1)
    end
    return out
  end
  if s.compare then
    add(DIVIDER, 1, 1, 1)
    local against = BIT.L(SAMPLE.against)
    if s.icons then
      add(string.format(BIT.L("Against %s"), against), 0.4, 0.73, 1)
      if s.worth then
        local row = {}
        for _, d in ipairs(SAMPLE.stats) do
          row[#row + 1] = icon(ICONS[d.kind], iconSize) .. " " .. UP .. worthValue(d.kind, d.value)
            .. " " .. BIT.L(WORTH_SHORT[d.kind]) .. "|r"
        end
        add(table.concat(row, "   "), 0.7, 0.7, 0.7)
      end
    else
      add(string.format(BIT.L("Against %s:"), against), 0.4, 0.73, 1)
      for _, d in ipairs(SAMPLE.stats) do
        if s.worth then
          add("  " .. UP .. BIT.L(d.stat) .. "|r: " .. UP .. worthWord(d.kind, d.value) .. "|r", 0.7, 0.7, 0.7)
        end
      end
    end
  end
  if s.specs then
    add(DIVIDER, 1, 1, 1)
    for _, r in ipairs(SAMPLE.specs) do
      local rating = string.format(ratingTemplate("damage", true), r.number)
      if s.icons then
        add(icon(r.icon, iconSize) .. " " .. BIT.L(r.name) .. ": " .. rating, 1, 1, 1)
      else
        add("  " .. BIT.L(r.name) .. ": " .. rating, 0.8, 0.8, 0.8)
      end
    end
  end
  return out
end

-- The mock tooltip inside scene: a dark tooltip card, a bag button mock, and sample quest
-- reward buttons. The arrows are the game's own small
-- stream arrow -- Interface\Buttons\UI-MicroStream-Green, the same file BagMarkers paints in
-- a real bag button's corner -- not the old WHITE8X8 pieces (commit 221cdee moved the bag
-- and quest badges to the Blizzard arrows; the mock follows). The tooltip, bag badge and
-- sample quest markers are re-laid-out by renderMockTooltip on every change.
local TIP_LINES = 20 -- the sample never needs more; the pool is padded with blanks
local BAG_SLOT = 36 -- a mock bag slot, the size the arrows' geometry is made for
local function buildMockTooltip(scene)
  local tip = CreateFrame("Frame", nil, scene, "BackdropTemplate")
  BIT.UI.Backdrop(tip, 0.09, 0.98)
  scene.tip = tip
  scene.tipLines = {}
  for i = 1, TIP_LINES do
    local line = tip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    line:SetJustifyH("LEFT")
    scene.tipLines[i] = line
  end
  -- Three bag slots, painted by BagMarkers' own painter (M.PaintVerdictMarker, M.SeatMarker): an upgrade with
  -- its spec icon, a plain upgrade and a downgrade. They follow the Arrows tab at once: the corner, the nudge,
  -- the size and the spec icon. The coin on the first slot stands for another addon's junk mark, so a clash
  -- with the arrows shows here before it shows in the bags.
  scene.bagSlots = {}
  local faces = { "Interface\\Icons\\INV_Chest_Leather_01", "Interface\\Icons\\INV_Boots_05",
    "Interface\\Icons\\INV_Gauntlets_04" }
  for i = 1, 3 do
    local slot = CreateFrame("Frame", nil, scene)
    slot:SetSize(BAG_SLOT, BAG_SLOT)
    local face = slot:CreateTexture(nil, "BACKGROUND")
    face:SetAllPoints()
    face:SetTexture(faces[i])
    face:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local badge = CreateFrame("Frame", nil, slot)
    badge:EnableMouse(false)
    badge:SetSize(24, 24)
    badge:SetPoint("TOPRIGHT", slot, "TOPRIGHT", -2, -2)
    slot.badge = badge
    scene.bagSlots[i] = slot
  end
  scene.bag = scene.bagSlots[1]
  local coin = scene.bag:CreateTexture(nil, "ARTWORK")
  coin:SetSize(14, 14)
  coin:SetPoint("TOPLEFT", scene.bag, "TOPLEFT", 1, -1)
  coin:SetTexture("Interface\\MoneyFrame\\UI-GoldIcon")
  scene.junkCoin = coin
  scene.caption = scene:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  scene.caption:SetJustifyH("LEFT")
  scene.caption:SetText(BIT.L("Static sample. The coin stands for another addon's junk mark; the arrows "
    .. "follow the Arrows tab. Live upgrades are rated against your gear."))
  local rewards = CreateFrame("Frame", nil, scene)
  rewards:SetSize(184, 48)
  scene.questRewardRow = rewards
  local rewardLabel = rewards:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  rewardLabel:SetJustifyH("LEFT")
  rewardLabel:SetText(BIT.L("Quest rewards (sample)"))
  scene.questRewardLabel = rewardLabel
  scene.questRewardIcons, scene.questRewardArrows, scene.questBestArrows = {}, {}, {}
  local rewardTextures = {
    "Interface\\Icons\\INV_Weapon_Shortblade_01",
    "Interface\\Icons\\INV_Staff_13",
    "Interface\\Icons\\INV_Misc_QuestionMark",
  }
  for i, texture in ipairs(rewardTextures) do
    local item = CreateFrame("Frame", nil, rewards)
    item:SetSize(32, 32)
    local itemIcon = item:CreateTexture(nil, "BACKGROUND")
    itemIcon:SetAllPoints()
    itemIcon:SetTexture(texture)
    scene.questRewardIcons[i] = item
    if i < 3 then
      local upTex = BIT and BIT.Art and BIT.Art.Texture("arrowUp")
        or "Interface\\AddOns\\UsefulPlatesAndTooltips\\Modules\\StatsInfo\\Textures\\ArrowUp"
      local flipUp = BIT and BIT.Art and BIT.Art.ArrowFlipUp and BIT.Art.ArrowFlipUp() or false
      local arrow = item:CreateTexture(nil, "OVERLAY")
      arrow:SetTexture(upTex)
      if flipUp then arrow:SetTexCoord(0, 1, 1, 0) else arrow:SetTexCoord(0, 1, 0, 1) end
      arrow:SetVertexColor(1, 1, 1, 1)
      scene.questRewardArrows[i] = arrow
      if i == 2 then
        local bestArrow = item:CreateTexture(nil, "OVERLAY")
        bestArrow:SetTexture(upTex)
        if flipUp then bestArrow:SetTexCoord(0, 1, 1, 0) else bestArrow:SetTexCoord(0, 1, 0, 1) end
        bestArrow:SetVertexColor(1, 1, 1, 1)
        scene.questBestArrows[i] = bestArrow
      end
    end
  end
end

-- The mock tooltip redrawn at a style: font size, scale and opacity all show here, whether
-- they come from the shared appearance editor (UI.Appearance) or from the TRY IT sliders.
-- Pure layout over the hardcoded sample: no live API, no settings writes.
--   font size  every font in the mock, and the heights the rows and the title are measured at
--   scale      the card's width, the rows' line boxes, the bag button mock and its badge
--   opacity    the rows, the caption, the title and the whole bag button mock
--
-- The sample grows with wrapped text; the outer settings scroll owns overflow.
local SCENE_HEIGHT = 280
local MIN_FONT, MAX_FONT = 6, 24
local MIN_SCALE, MAX_SCALE = 0.5, 2
-- The bag button mock's corner badge, the geometry BagMarkers paints in a real button's
-- corner: a MARKER x MARKER box at the button's TOPRIGHT holding the arrow, with the
-- ICON x ICON beneficiary icon inside the corner and the +N cue under it. All of it is
-- scaled with the button mock, so the Scale slider zooms the badge as it zooms the button.
-- The sample verdicts the three mock bag slots are painted with (BagMarkers' own verdict shape).
local function sampleBagVerdicts()
  local first, second = SAMPLE.specs[1], SAMPLE.specs[2] or SAMPLE.specs[1]
  return {
    { verdict = "up", beneficiaries = { { spec = { icon = first.icon } }, { spec = { icon = second.icon } } } },
    { verdict = "up", beneficiaries = {} },
    { verdict = "down" },
  }
end

local function clamp(v, lo, hi)
  if type(v) ~= "number" then return lo end
  if v < lo then return lo elseif v > hi then return hi end
  return v
end

local function renderMockTooltip(scene, style)
  style = type(style) == "table" and style or {}
  local fs = clamp(tonumber(style.fontSize) or 12, MIN_FONT, MAX_FONT)
  local scale = clamp(tonumber(style.scale) or 1, MIN_SCALE, MAX_SCALE)
  local opacity = clamp(tonumber(style.opacity) or 1, 0, 1)
  local font = type(style.font) == "string" and style.font or "Fonts\\FRIZQT__.TTF"
  local outline = (style.outline == "NONE" or type(style.outline) ~= "string") and "" or style.outline
  local width = tonumber(ask(scene.GetWidth, scene)) or 336
  scene:SetHeight(SCENE_HEIGHT)
  -- One row's own wrapped height (the client measures the text at its constrained width),
  -- or the font's line height where the client cannot say.
  local function measure(slot, fallback)
    local h = tonumber(ask(slot.GetStringHeight, slot))
    if h and h > 0 then return h end
    return fallback
  end
  -- Every font in the mock is drawn at the clamped font size; every painted part of it is
  -- drawn at the clamped opacity, so the three TRY IT fields are all visible here:
  -- font size moves the text and the heights measured for it, scale moves the card's width,
  -- the rows' line boxes, the button mock and its badge, opacity fades the whole scene.
  if scene.title then
    if BIT.Style and BIT.Style.ApplyText then
      pcall(BIT.Style.ApplyText, scene.title, style, "text")
    end
    scene.title:SetFont(font, fs, outline) -- the clamped size, not the raw style's
    scene.title:ClearAllPoints()
    scene.title:SetPoint("TOPLEFT", 12, -4)
    scene.title:SetPoint("RIGHT", scene, "RIGHT", -12, 0) -- wrapped into the card
    scene.title:SetText(BIT.L("Preview: sample item"))
    scene.title:SetHeight(0)
  end
  local titleDepth = scene.title and (measure(scene.title, fs + 8) + 8) or (fs + 16)
  -- Measure the footer before placing it below the complete tooltip.
  local bagSize = clamp(math.floor(BAG_SLOT * scale + 0.5), 18, 54)
  local k = bagSize / BAG_SLOT -- the slots' zoom: the arrows are painted at their real size and zoom with them
  local captionFont = clamp(fs - 2, 9, 14)
  local caption = scene.caption
  caption:ClearAllPoints()
  caption:SetPoint("BOTTOMLEFT", scene, "BOTTOMLEFT", 12, 6)
  caption:SetPoint("BOTTOMRIGHT", scene, "BOTTOMRIGHT", -12, 6)
  caption:SetFont(font, captionFont, outline)
  caption:SetTextColor(0.7, 0.7, 0.7, opacity)
  if not scene.captionRule and BIT.UI and BIT.UI.COLOR then
    local rule = scene:CreateTexture(nil, "ARTWORK")
    local d = BIT.UI.COLOR.divider
    rule:SetColorTexture(d[1], d[2], d[3], d[4])
    rule:SetHeight(1)
    rule:SetPoint("BOTTOMLEFT", caption, "TOPLEFT", 0, 6)
    rule:SetPoint("RIGHT", scene, "RIGHT", -12, 0)
    scene.captionRule = rule
  end
  local captionH = measure(caption, captionFont + 2) + 8
  local bagTop
  local rewardSize = math.max(18, math.floor(30 * scale + 0.5))
  local markerSize = math.max(14, math.floor(22 * scale + 0.5))
  local showQuestArrows = (M.settings or DEFAULTS).questMarkers ~= false
  local iconSize = clamp(math.floor(12 * scale + 0.5), 8, 24)
  local lines = sampleLines(iconSize)
  local tip = scene.tip
  tip:ClearAllPoints()
  tip:SetPoint("TOPLEFT", 12, -titleDepth)
  -- The card's width follows the scale (a narrower card at 0.5x wraps the rows into more
  -- lines, a wider one at 2x spreads them out again).
  local cardW = clamp(math.floor(300 * scale + 0.5), 120, math.max(120, width - 24))
  tip:SetWidth(cardW)
  -- The line box a row is laid out in: the row's own wrapped height, never shorter than the
  -- scaled one, so the rows spread apart when the scale grows.
  local rowBox = (fs + 4) * scale
  -- Keep every sample row; place the bag and reward preview after the measured tooltip.
  local y = 6
  for i, slot in ipairs(scene.tipLines) do
    local entry = lines[i]
    slot:ClearAllPoints()
    if entry then
      slot:SetText(entry.text)
      slot:SetFont(font, fs, outline)
      slot:SetTextColor(entry.r, entry.g, entry.b, opacity)
      slot:SetPoint("TOPLEFT", tip, "TOPLEFT", 8, -y)
      slot:SetPoint("RIGHT", tip, "RIGHT", -8, 0)
      local h = math.max(measure(slot, fs + 4), rowBox)
      slot:Show()
      y = y + h
    else
      slot:SetText("")
      slot:Hide()
    end
  end
  tip:SetHeight(y + 2)
  bagTop = titleDepth + y + 16
  local showBagArrows = (M.settings or DEFAULTS).bagMarkers ~= false
  local verdicts = sampleBagVerdicts()
  for i, slot in ipairs(scene.bagSlots) do
    slot:SetScale(k)
    slot:SetAlpha(opacity) -- the slots fade with the lines above them
    slot:ClearAllPoints()
    slot:SetPoint("TOPLEFT", scene, "TOPLEFT", (12 + (i - 1) * (bagSize + 8)) / k, -bagTop / k)
    if type(M.SeatMarker) == "function" then pcall(M.SeatMarker, slot.badge, slot) end
    if type(M.PaintVerdictMarker) == "function" then
      pcall(M.PaintVerdictMarker, slot.badge, showBagArrows and verdicts[i] or nil)
    end
  end
  local rewardTop = bagTop + bagSize + 12
  local rewardRow = scene.questRewardRow
  rewardRow:ClearAllPoints()
  rewardRow:SetPoint("TOPLEFT", scene, "TOPLEFT", 12, -rewardTop)
  rewardRow:SetSize(math.max(184, 3 * rewardSize + 16), captionFont + rewardSize + 8)
  rewardRow:SetAlpha(opacity)
  scene.questRewardLabel:ClearAllPoints()
  scene.questRewardLabel:SetPoint("TOPLEFT", rewardRow, "TOPLEFT", 0, 0)
  scene.questRewardLabel:SetFont(font, captionFont, outline)
  scene.questRewardLabel:SetTextColor(0.7, 0.7, 0.7, opacity)
  local upTex = BIT and BIT.Art and BIT.Art.Texture("arrowUp")
    or "Interface\\AddOns\\UsefulPlatesAndTooltips\\Modules\\StatsInfo\\Textures\\ArrowUp"
  local flipUp = BIT and BIT.Art and BIT.Art.ArrowFlipUp and BIT.Art.ArrowFlipUp() or false
  for i, item in ipairs(scene.questRewardIcons) do
    item:ClearAllPoints()
    item:SetPoint("TOPLEFT", rewardRow, "TOPLEFT", (i - 1) * (rewardSize + 8), -captionFont - 4)
    item:SetSize(rewardSize, rewardSize)
    local arrow = scene.questRewardArrows[i]
    if arrow then
      arrow:SetTexture(upTex)
      if flipUp then arrow:SetTexCoord(0, 1, 1, 0) else arrow:SetTexCoord(0, 1, 0, 1) end
      arrow:SetSize(markerSize, markerSize)
      arrow:ClearAllPoints()
      arrow:SetPoint("TOPRIGHT", item, "TOPRIGHT", -1, -1)
      arrow:SetShown(showQuestArrows)
    end
    local bestArrow = scene.questBestArrows[i]
    if bestArrow then
      bestArrow:SetTexture(upTex)
      if flipUp then bestArrow:SetTexCoord(0, 1, 1, 0) else bestArrow:SetTexCoord(0, 1, 0, 1) end
      bestArrow:SetSize(math.floor(markerSize * 0.75), math.floor(markerSize * 0.75))
      bestArrow:ClearAllPoints()
      bestArrow:SetPoint("TOPRIGHT", item, "TOPRIGHT", -8, -8)
      bestArrow:SetShown(showQuestArrows)
    end
  end
  scene:SetHeight(rewardTop + captionFont + rewardSize + 8 + captionH + 14)
  if scene.onLayout then scene.onLayout() end
end

local function buildStatsPreview(parent)
  local scene = CreateFrame("Frame", nil, parent)
  scene:SetSize(560, SCENE_HEIGHT)
  scene.title = scene:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  scene.title:SetText(BIT.L("StatsInfo sample (not your gear)"))
  buildMockTooltip(scene)
  return scene
end

local function renderStatsPreview(scene, style)
  renderMockTooltip(scene, style)
end

-- The style the preview draws in: the shared appearance editor's (UI.Appearance) own
-- fields, so changing font size, scale or opacity there -- or in the TRY IT sliders below
-- the preview -- moves the preview.
local function resolvedStyle()
  if BIT.Style and BIT.Style.Resolve then
    local ok, s = pcall(BIT.Style.Resolve, "StatsInfo")
    if ok and type(s) == "table" then return s end
  end
  return {}
end

local previewScene -- the built mock tooltip; redrawn on every settings or style change
local tryItSliders = {} -- the TRY IT slider rows, re-seated on the stored style after a render
local function renderPreview()
  if not previewScene then return end
  renderMockTooltip(previewScene, resolvedStyle())
  -- The thumbs and their value labels always show what the style holds -- including a write
  -- this file never made (the shared appearance editor, a preset, a reset), so a slider can
  -- never look as if it were still on the value it was built at.
  for _, holder in ipairs(tryItSliders) do
    if type(holder.Refresh) == "function" then pcall(holder.Refresh, holder) end
  end
end

local function styleGet(key, fallback)
  return function()
    local v = tonumber(resolvedStyle()[key])
    return v or fallback
  end
end

local function styleSet(key)
  return function(v)
    if BIT.Style and BIT.Style.Set then pcall(BIT.Style.Set, "StatsInfo", key, v) end
    renderPreview()
  end
end

-- Every style write re-renders the preview, whoever made it: these sliders above, or the
-- shared appearance editor, a preset or a reset elsewhere. The same contract the other
-- modules' previews follow (HunterRangeFinder, ShieldsInfo and ResourceDing subscribe too).
if BIT.Style and BIT.Style.Subscribe then
  pcall(BIT.Style.Subscribe, "StatsInfo", function() renderPreview() end)
end

BIT.RegisterTab("StatsInfo", {
  defaults = DEFAULTS,
  buildPreview = buildStatsPreview,
  previewRender = renderStatsPreview,
  capabilities = { roles = { "text" }, shapes = false,
    geometry = false, border = false, font = true, scale = true, opacity = true },
  title = "StatsInfo",
  summary = "In an item's tooltip: what its stats change against the item you wear in that slot.",
  -- the preview card at the left, the settings in tabs at its right
  width = 840, height = 560,
  build = function(parent)
    local UI, Rows = BIT.UI, BIT.Looks.Rows
    local TOP = UI.TAB_TOP or 44
    local PANE_WIDTH = 274 -- 274 + 16 = 290 px card width, matching every other tab's preview pane
    local LAYOUT = BIT.Looks.LAYOUT -- matches every other module's row geometry inside the 840 px hub

    UI.TabSummary(parent, BIT.L("In an item's tooltip: what its stats change against the item you wear in that slot."))

    -- Left: the live preview card, like every other module's. A static sample item (the preview never reads
    -- the live API): the tooltip lines, three bag slots and the quest rewards. It follows the settings at the
    -- right and the TRY IT sliders under it.
    local card = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    card:SetPoint("TOPLEFT", 10, -TOP)
    card:SetWidth(PANE_WIDTH + 16)
    UI.Backdrop(card, 0.09)
    UI.PreviewHeader(card, "Live preview", 12)

    local pane = CreateFrame("Frame", nil, card)
    pane:SetPoint("TOPLEFT", 8, -40)
    pane:SetWidth(PANE_WIDTH)
    pane.title = pane:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    previewScene = pane
    pane:RegisterEvent("MODIFIER_STATE_CHANGED")
    pane:SetScript("OnEvent", function(_, _, key)
      if pane:IsVisible() and (key == "LSHIFT" or key == "RSHIFT") then renderPreview() end
    end)
    buildMockTooltip(pane)

    -- TRY IT: preview-only display sliders for inspecting the sample tooltip at different text sizes and scales.
    local tryIt = BIT.Looks.TryItHeader(card, pane, 4, -10)
    local tryLayout = BIT.Looks.PREVIEW_LAYOUT
    local fontSlider = Rows.Slider(card, "Font size", 6, 48, 1,
      styleGet("fontSize", 12), styleSet("fontSize"),
      { layout = tryLayout, suffix = " px",
        tooltip = "Preview only: changes the font size of the sample card without touching the live game tooltip." })
    local scaleSlider = Rows.Slider(card, "Scale", 0.5, 3, 0.05,
      styleGet("scale", 1), styleSet("scale"),
      { layout = tryLayout, display = function(v) return string.format("%.2fx", v) end,
        tooltip = "Preview only: zooms the sample tooltip and bag slots without touching the live game UI." })
    local opacitySlider = Rows.Slider(card, "Opacity", 0, 1, 0.05,
      styleGet("opacity", 1), styleSet("opacity"),
      { layout = tryLayout, display = function(v) return math.floor(v * 100 + 0.5) .. "%" end,
        tooltip = "Preview only: adjusts the sample card's opacity without touching the live game UI." })
    tryItSliders = { fontSlider, scaleSlider, opacitySlider }
    fontSlider:SetPoint("TOPLEFT", tryIt, "BOTTOMLEFT", -6, -4)
    scaleSlider:SetPoint("TOPLEFT", fontSlider, "BOTTOMLEFT", 0, 0)
    opacitySlider:SetPoint("TOPLEFT", scaleSlider, "BOTTOMLEFT", 0, 0)
    -- The card matches the standard 506 px column height at normal scale and grows smoothly when zoomed.
    local AREA_HEIGHT = (UI.TAB_HEIGHT or 560) - TOP - 10
    pane.onLayout = function()
      local slidersH = (fontSlider:GetHeight() or 26) + (scaleSlider:GetHeight() or 26) + (opacitySlider:GetHeight() or 26)
      local height = math.max(AREA_HEIGHT, 40 + (pane:GetHeight() or 0) + 10 + 20 + slidersH + 14)
      card:SetHeight(height)
      parent:SetHeight(TOP + height + 10)
    end

    -- Right: the settings, in tabs, with "Reset this tab" under them.
    local area = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    area:SetPoint("TOPLEFT", card, "TOPRIGHT", 10, 0)
    area:SetPoint("RIGHT", parent, "RIGHT", -10, 0)
    area:SetHeight(AREA_HEIGHT)
    UI.Backdrop(area, 0.09)
    local divider = area:CreateTexture(nil, "ARTWORK")
    divider:SetColorTexture(unpack(UI.COLOR.divider))
    divider:SetHeight(1)
    divider:SetPoint("TOPLEFT", 8, -34)
    divider:SetPoint("TOPRIGHT", -8, -34)

    local controls = {} -- every settings row, refreshed after each change
    local function refreshControls()
      for _, row in ipairs(controls) do
        if type(row.Refresh) == "function" then pcall(row.Refresh, row) end
      end
    end
    -- One change path for every control and for "Reset this tab": the switch itself, what it turns on or off
    -- in the game, the bags (and Baganator's corner marks) repainted, then the rows and the preview.
    local function apply(key, value, quiet)
      M.settings[key] = value
      if key == "bagMarkers" then
        if value then M.EnableBagMarkers() else M.DisableBagMarkers() end
      elseif key == "questMarkers" then
        if value then M.EnableQuestMarkers() else M.DisableQuestMarkers() end
      elseif key == "worldMarkers" then
        if value and M.EnableWorldMarkers then M.EnableWorldMarkers()
        elseif not value and M.DisableWorldMarkers then M.DisableWorldMarkers() end
      end
      if quiet then return end
      if type(M.RefreshBags) == "function" then M.RefreshBags(true) end
      refreshControls()
      renderPreview()
    end
    local function rowOpts(opts)
      opts = opts or {}
      return { tooltip = opts.tooltip, enabledIf = opts.enabledIf, suffix = opts.suffix, display = opts.display,
        layout = LAYOUT, settings = function() return M.settings or DEFAULTS end,
        register = function(row) controls[#controls + 1] = row end }
    end

    local tabs, active = {}, nil
    local resetButton
    local subTabs = UI.SubTabs(area, {
      list = tabs,
      onSelect = function(tab)
        if BIT.Looks and BIT.Looks.ClosePickList then BIT.Looks.ClosePickList() end
        active = tab
        if resetButton then resetButton:SetShown(#tab.keys > 0) end
      end,
    })
    local function selectTab(tab) subTabs:Select(tab) end
    local function addTab(name)
      local tab = subTabs:Add(name)
      tab.button.text = nil -- keep .caption only: settings search reads a frame's .text

      function tab:place(row, height)
        self.y = UI.PlaceRow(row, self.y, row.standard and row:GetHeight() or height or 26)
        return row
      end
      function tab:header(text)
        if self.y > 0 then self.y = self.y + 8 end
        return self:place(UI.Header(self.content, text), 26)
      end
      function tab:check(key, label, opts)
        self.keys[#self.keys + 1] = key
        return self:place(Rows.Check(self.content, label,
          function() return (M.settings or DEFAULTS)[key] end,
          function(v) apply(key, v) end, rowOpts(opts)))
      end
      function tab:slider(key, label, min, max, step, opts)
        self.keys[#self.keys + 1] = key
        return self:place(Rows.Slider(self.content, label, min, max, step,
          function() return tonumber((M.settings or DEFAULTS)[key]) or DEFAULTS[key] end,
          function(v) apply(key, v) end, rowOpts(opts)))
      end
      function tab:choice(key, label, list, opts)
        self.keys[#self.keys + 1] = key
        return self:place(Rows.Choice(self.content, label, list,
          function() return (M.settings or DEFAULTS)[key] end,
          function(id) apply(key, id) end, rowOpts(opts)))
      end
      -- A wrapped paragraph (already translated); muted is the grey of a footnote.
      function tab:text(text, muted)
        local row = CreateFrame("Frame", nil, self.content)
        row.text = row:CreateFontString(nil, "OVERLAY", muted and "GameFontDisableSmall" or "GameFontHighlightSmall")
        row.text:SetPoint("TOPLEFT", 0, 0)
        row.text:SetWidth(LAYOUT.label + LAYOUT.control + 40)
        row.text:SetJustifyH("LEFT")
        row.text:SetWordWrap(true)
        row.text:SetText(text)
        local h = row.text:GetStringHeight()
        h = math.max(14, type(h) == "number" and math.ceil(h) or 14)
        row:SetHeight(h)
        return self:place(row, h + 8)
      end
      function tab:finish() self:Finish() end
      return tab
    end

    -- Tooltip: what the item tooltip shows.
    local tooltipTab = addTab("Tooltip")
    tooltipTab:header("IN THE ITEM'S TOOLTIP")
    tooltipTab:check("compare", "Show what the item changes against the equipped one",
      { tooltip = "The differences against the item you wear in that slot, in the item's tooltip." })
    tooltipTab:check("worth", "Under each stat, what it gives you",
      { tooltip = "Health, mana, armor, attack power, crit, hit and the rest, under each difference. "
        .. "The Help tab has the icons." })
    tooltipTab:check("specs", "How each spec of your class rates the item",
      { tooltip = "The Help tab explains the numbers." })
    tooltipTab:check("icons", "Icons instead of words",
      { tooltip = "Icons and one line each, instead of words." })
    tooltipTab:check("caps", "Count hit and expertise only up to their caps",
      { tooltip = "Spell hit counts up to 17%, melee and ranged hit up to 8% (a dual wielder's melee hit is not "
        .. "capped here), expertise up to 6.5%: above that a point is worth nothing, so an item whose hit you "
        .. "no longer need is not rated for it. Uses your current hit and expertise as the character sheet "
        .. "shows them. Off: every point counts in full." })
    tooltipTab:check("effects", "Count effects and set bonuses in the ratings",
      { tooltip = "A trinket is mostly its use effect, a set piece its set's bonus: the ratings, the arrows and the "
        .. "quest reward marks count them (an effect that is up part of the time counts for that part). Damage, "
        .. "healing and stacking effects are not stats; such an item says it has one that is not rated." })
    tooltipTab:check("consumables", "Rate elixirs, flasks, food, potions and scrolls",
      { tooltip = "Under a consumable that gives stats, what its buff is worth to each spec, as a share of what "
        .. "your gear is worth." })
    tooltipTab:check("tankCaps", "Tank lines: uncrittable and avoidance",
      { tooltip = "Under a tank's gear: how far the defense skill is from uncrittable (a boss three levels above "
        .. "you) and where avoidance stands against its cap. Off: both lines are left out and the tank ratings "
        .. "stay. They show only while a tank spec is rated (Specs to rate)." })
    tooltipTab:header("SPECS TO RATE")
    tooltipTab:choice("specFilter", "Specs to rate", {
      { id = "all", label = "All specs of the class" },
      { id = "auto", label = "Automatic: my talent spec" },
      { id = "manual", label = "Manual: pick the roles" },
    }, { tooltip = "Which specs the tooltip rates, the arrows on bags, loot and quest rewards count, and the "
        .. "spec icon names. Automatic follows the talent tree you have your points in (all specs if the game "
        .. "does not say). Manual uses the boxes below." })
    local manualSpecs = function(s) return s.specFilter == "manual" end
    tooltipTab:check("specDamage", "Damage specs",
      { enabledIf = manualSpecs, tooltip = "Rate the damage specs of your class. Needs Manual." })
    tooltipTab:check("specTank", "Tank specs",
      { enabledIf = manualSpecs, tooltip = "Rate the tank specs, and show the tank caps lines (uncrittable, "
        .. "avoidance). Needs Manual." })
    tooltipTab:check("specHealing", "Healer specs",
      { enabledIf = manualSpecs, tooltip = "Rate the healer specs (an approximate score). Needs Manual." })
    -- One box per spec of the player's class: the roles above cannot tell a hunter's three damage specs apart.
    local pickClass = charClass()
    local pickSpecs = pickClass and M.SPECS and M.SPECS[pickClass]
    if pickSpecs and #pickSpecs > 1 then
      tooltipTab:text(BIT.L("Or pick single specs of your class (a spec you turn off here is not rated, "
        .. "whatever its role says). Needs Manual."), true)
      for _, spec in ipairs(pickSpecs) do
        local key = "spec:" .. tostring(spec.name)
        tooltipTab.keys[#tooltipTab.keys + 1] = key
        tooltipTab:place(Rows.Check(tooltipTab.content, spec.name,
          function() return (M.settings or DEFAULTS)[key] ~= false end,
          function(v) apply(key, v) end,
          rowOpts({ enabledIf = manualSpecs,
            tooltip = "Rate this spec. Off: its lines, arrows and quest marks are left out. Needs Manual." })))
      end
    end
    tooltipTab:header("HOW MUCH OF IT")
    tooltipTab.keys[#tooltipTab.keys + 1] = "detail"
    tooltipTab:place(Rows.Check(tooltipTab.content, "Always show the full tooltip",
      function() return (M.settings or DEFAULTS).detail == "full" end,
      function(v) apply("detail", v and "full" or "compact") end,
      rowOpts({ tooltip = "Off: one line, the best spec and its arrow. Hold Shift for the full breakdown." })))
    tooltipTab:text(BIT.L("Hold Shift for the full breakdown."), true)

    -- Arrows: where the upgrade arrows show, and where on the item they sit.
    local arrowsOn = function(s) return s.bagMarkers or s.worldMarkers end
    local arrows = addTab("Arrows")
    arrows:header("WHERE THE ARROWS SHOW")
    arrows:check("bagMarkers", "Arrows on bag items",
      { tooltip = "Green up for an upgrade, red down only when every path is worse. The Help tab explains them." })
    arrows:check("bagSpecIcons", "The beneficiary spec icon on an up arrow",
      { enabledIf = function(s) return s.bagMarkers end,
        tooltip = "+N for the rest of the specs it is an upgrade for, ~ for the approximate healer score. "
          .. "Needs the arrows on." })
    arrows:check("questMarkers", "Quest reward arrows",
      { tooltip = "A green up arrow on every usable upgrade. The reward with the highest positive "
        .. "'% better' rating shown in its tooltip gets a second arrow. If nothing is an "
        .. "upgrade, a coin marks the choice with the highest vendor price." })
    arrows:check("worldMarkers", "Arrows on loot, rolls and merchants",
      { tooltip = "The same bag verdict on loot slots, need/greed rolls and merchant buttons." })
    arrows:header("WHERE ON THE ITEM")
    arrows:choice("bagArrowCorner", "Corner", {
      { id = "topright", label = "Top right" },
      { id = "topleft", label = "Top left" },
      { id = "bottomright", label = "Bottom right" },
      { id = "bottomleft", label = "Bottom left" },
    }, { enabledIf = arrowsOn,
      tooltip = "The corner of the item the arrow and the spec icon sit in, for when another addon's mark "
        .. "(a junk coin, an item level) already uses one. Baganator places its corner marks itself: pick the "
        .. "same corner in its Icon Corners settings. Quest reward arrows keep their own place." })
    arrows:slider("bagArrowX", "Horizontal nudge", -20, 20, 1,
      { enabledIf = arrowsOn, suffix = " px", tooltip = "Pixels right (+) or left (-) of the corner." })
    arrows:slider("bagArrowY", "Vertical nudge", -20, 20, 1,
      { enabledIf = arrowsOn, suffix = " px", tooltip = "Pixels up (+) or down (-) from the corner." })
    arrows:slider("bagArrowScale", "Arrow size", 50, 150, 5,
      { enabledIf = arrowsOn, suffix = "%", tooltip = "The size of the arrow, the spec icon and the +N cue." })
    arrows:check("bagNativeUp", "Use the game's own upgrade arrow in Blizzard's bags",
      { enabledIf = function(s) return s.bagMarkers end,
        tooltip = "Blizzard's bag buttons have an upgrade arrow of their own, in a place the game chose. "
          .. "Checked: an upgrade lights that one. Unchecked: this addon's arrow is drawn instead, in the "
          .. "corner chosen above. Other bag addons always get this addon's arrow." })

    -- Help: the legend, how the ratings come about, when an arrow shows, and the probe.
    local help = addTab("Help")
    help:header("WHAT THE ICONS STAND FOR")
    local words = {}
    for _, kind in ipairs({ "armor", "ap", "crit", "hit", "haste", "expertise", "dodge", "parry", "block", "blockvalue", "defense",
      "health", "mana", "spellcrit", "regen", "hpregen", "healing", "spellpower" }) do
      words[#words + 1] = icon(ICONS[kind], 12) .. " " .. BIT.L(WORTH_WORDS[kind])
    end
    help:text(table.concat(words, "    "))
    help:text(BIT.L("Under each difference: what the stats give this character -- the game's own numbers, "
      .. "worked out as its character sheet works them out. Green is up, red is down."))
    help:text(BIT.L("Armor is 2 per Agility and mana regeneration a quarter of Spirit, as measured on Forever. "
      .. "Health regeneration from Spirit is the character sheet's own number (standing, out of combat), taken "
      .. "per point of Spirit: it assumes the two are proportional. "
      .. "In combat the game may hide these numbers; then the line is left out."))
    help:header("HIT AND EXPERTISE CAPS")
    help:text(BIT.L("Hit and expertise stop mattering at a cap: spell hit at 17%, melee and ranged hit at 8%, expertise "
      .. "at 6.5% (the simulator's own caps for each spec). The ratings count them only up to the cap, from the hit and "
      .. "expertise your character has now, so an item whose hit you no longer need is not rated for it, and one "
      .. "that takes you across the cap is rated for the part below it."))
    help:header("EFFECTS, SETS AND CONSUMABLES")
    help:text(BIT.L("Beside its stats, an item can have an effect (a trinket's use, a weapon's proc) and a set bonus. "
      .. "Those that give stats are counted at the share of the time they are up: 280 attack power for 20 s every "
      .. "120 s counts as 17% of it. A proc by chance per hit is an estimate (one eligible hit every two seconds)."))
    help:text(BIT.L("Damage, healing and absorb effects and stacking effects are not stats and are not rated: the "
      .. "tooltip says so. Under an elixir, flask, food, potion or scroll with stats the lines are what its buff is "
      .. "worth, as a share of what your gear is worth."), true)
    help:header("HOW EACH SPEC RATES THE ITEM")
    help:text(BIT.L("Each spec of your class rates the item against what you wear: \"25% better dmg spec\" "
      .. "means its stats are worth a quarter more to that spec."))
    help:text(BIT.L("Specs to rate (Tooltip tab) narrows this to the specs you play: Automatic follows your talent "
      .. "tree, Manual lets you tick damage, tank and healer, or single specs. It also decides the arrows and the spec icon."))
    help:text(BIT.L("A tank has two numbers: for survival (less damage taken) and for threat gen. (holding aggro)."))
    help:text(BIT.L("With nothing worth comparing, or a change past the cap: \">300% ...\", at most triple."))
    help:text(BIT.L("Each healer spec (druid Restoration, priest Holy, paladin Holy, shaman Restoration) is "
      .. "rated by one shared healer model, and its line is marked \"(approx.)\": "
      .. "an approximate item score, not a measured healing gain."))
    help:text(BIT.L("Its weights are the simulator repo's EP presets for a Holy priest, the mean of raid and "
      .. "single-target healing (tools/data/healer_weights.json): 1 x +Healing, 1 x Spell Power, 0.325 x Intellect, "
      .. "0.275 x Spirit, 0.6 x MP5, 0.265 x Crit and 0.49 x Haste. Every other stat counts for nothing to it."))
    help:text(BIT.L("The other ratings use ForeverSim's stat weights, measured on a level 60 build of each spec "
      .. "with its own talents, gear and buffs: below 60 they are an estimate."), true)
    help:text(BIT.L("A weapon's damage per second counts as the simulator weighs it for the spec: main hand, "
      .. "off hand and ranged slot apart."), true)
    help:text(BIT.L("Not counted: what a hunter's pet gets from your stats, weapon skill, and Spirit for the "
      .. "specs the simulator does not weigh it for."), true)
    help:header("ARROWS ON BAG ITEMS")
    help:text(BIT.L("On the game's own bags and the Baganator bag grid: green up when at least one spec's score "
      .. "is outright better and none of it worse."))
    help:text(BIT.L("Red down only when every replacement path is strictly worse for every spec. "
      .. "Mixed, equal or unknown: no arrow."))
    help:text(BIT.L("Always against what you wear in that slot, never a BiS verdict."))
    help:text(BIT.L("Stats the simulator does not model are compared conservatively by the raw differences, "
      .. "with no spec icon; the healer's approximate score gets a ~ icon."))
    help:text(BIT.L("While the client hides stats (in combat) or the item's data has not arrived, no arrow is shown."))
    -- The probe row: what /upt probe records.
    help:header("DIAGNOSTICS")
    local probeRow = CreateFrame("Frame", nil, help.content)
    probeRow:SetHeight(24)
    local count -- declared before the button so its OnClick sees the local
    local function showCount()
      local global = type(BIT.GlobalDB) == "function" and BIT.GlobalDB() or BIT.DB()
      local probes = global.probes
      count:SetText(string.format(BIT.L("%d recorded so far"), type(probes) == "table" and #probes or 0))
    end
    local probeButton = UI.Button(probeRow, BIT.L("Record the probe"), 170, function()
      M.Probe()
      showCount() -- the counter refreshes on the click, not only when the tab is shown
    end)
    probeButton:SetPoint("LEFT", 0, 0)
    count = probeRow:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    count:SetPoint("LEFT", probeButton, "RIGHT", 10, 0)
    help:place(probeRow, 30)

    for _, tab in ipairs(tabs) do tab:finish() end

    -- "Reset this tab": the open tab's own settings back to their defaults; the appearance is not touched.
    resetButton = BIT.Looks.ResetButton(area, function()
      if not active then return end
      for _, key in ipairs(active.keys) do apply(key, DEFAULTS[key], true) end
      if type(M.RefreshBags) == "function" then M.RefreshBags(true) end
      refreshControls()
      renderPreview()
    end)
    resetButton:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", -10, 10)

    selectTab(tabs[1])
    parent:SetScript("OnShow", function()
      -- re-asserted here too: whatever re-showed a content in between, one tab at a time
      selectTab(active or tabs[1])
      showCount()
      refreshControls()
      renderPreview()
    end)
    -- drawn once here too: the preview is already there the moment the tab is built
    showCount()
    refreshControls()
    renderPreview()
    if BIT.Art and type(BIT.Art.Subscribe) == "function" then
      BIT.Art.Subscribe(function()
        if parent:IsShown() then renderPreview() end
      end)
    end
  end,
})
BIT.tabWords.stats = "StatsInfo"
