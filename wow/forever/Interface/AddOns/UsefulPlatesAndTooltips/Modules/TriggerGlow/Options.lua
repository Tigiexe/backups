-- UsefulPlatesAndTooltips module TriggerGlow: the settings tab (/upt glow) with a live sample of the glow.
-- Copyright (c) 2026 Ironship. GPL-3.0-or-later, see LICENSE.
local _, BIT = ...

local ns = BIT.Module("TriggerGlow")

local WINDOW_WIDTH, WINDOW_HEIGHT = 840, 560
local PREVIEW_WIDTH = 290
local ROW_HEIGHT = 26
local SIDE = 12

local window
local controls = {}
local panel

local function db() return ns._settings() end

local function refreshControls()
  for _, control in ipairs(controls) do
    if control.Refresh then control:Refresh() end
  end
end

local function changed()
  refreshControls()
  if ns.Apply then ns.Apply() end
end

---------------------------------------------------------------------------------------------
-- Row builders (the shared ones from Core/LookRows.lua, as every module's tab uses)
---------------------------------------------------------------------------------------------

local tabKeys
local function note(key)
  if tabKeys and key then tabKeys[#tabKeys + 1] = key end
end

local function place(row, y, height)
  table.insert(controls, row)
  return BIT.UI.PlaceRow(row, y, row.standard and row:GetHeight() or height or ROW_HEIGHT)
end

local function value(key)
  local v = db()[key]
  if v == nil and ns._defaults then v = ns._defaults()[key] end
  return v
end

local function checkRow(parent, labelText, key, tooltip, enabledIf)
  note(key)
  return BIT.Looks.Rows.Check(parent, labelText, function() return value(key) end, function(v)
    db()[key] = v
    changed()
  end, { tooltip = tooltip, settings = db, enabledIf = enabledIf })
end

-- One spell's own switch: settings.spells[key] = false switches it off.
local function spellRow(parent, rule)
  note("spells")
  return BIT.Looks.Rows.Check(parent, rule.label, function()
    local spells = db().spells
    return type(spells) ~= "table" or spells[rule.key] ~= false
  end, function(v)
    if type(db().spells) ~= "table" then db().spells = {} end
    db().spells[rule.key] = v and true or false
    changed()
  end, { tooltip = rule.note, settings = db })
end

local function sliderRow(parent, labelText, key, min, max, step, suffix, tooltip, enabledIf)
  note(key)
  return BIT.Looks.Rows.Slider(parent, labelText, min, max, step, function() return value(key) end, function(v)
    db()[key] = v
    changed()
  end, { tooltip = tooltip, settings = db, suffix = suffix, enabledIf = enabledIf })
end

local function choiceRow(parent, labelText, key, list, tooltip)
  note(key)
  return BIT.Looks.Rows.Choice(parent, labelText, list, function() return value(key) end, function(id)
    db()[key] = id
    changed()
  end, { tooltip = tooltip, settings = db })
end

local function buttonRow(parent, labelText, buttonText, onClick, tooltip)
  return BIT.Looks.Rows.Button(parent, labelText, buttonText, function()
    onClick()
    refreshControls()
  end, { tooltip = tooltip, settings = db })
end

local section = BIT.UI.PlaceSection
local noteRow = BIT.UI.PlaceNote

local function colorList()
  return BIT.Looks.ColorList({ { id = "native", label = "Blizzard gold (no tint)", rgb = { 1, 0.82, 0.3 } } })
end

local STYLES = {
  { id = "blizzard", label = "Blizzard proc glow" },
  { id = "border", label = "Pulsing border" },
}

local BASES = {
  { id = "min", label = "Low end of the damage range" },
  { id = "avg", label = "Middle of the damage range" },
}

---------------------------------------------------------------------------------------------
-- The right column
---------------------------------------------------------------------------------------------

local function buildSettings(parent)
  local y = section(parent, 0, "WHICH SPELLS")
  y = place(checkRow(parent, "Execute-type spells", "hp",
    "Execute and Hammer of Wrath glow while your target is at or below the share of health set below. "
    .. "A hidden health value in a fight is no problem: the client compares it itself."), y)
  y = place(checkRow(parent, "Heal for a low-health friend", "heal",
    "Divine Grace glows while your friendly target (not you) is below the share of health set below."), y)
  y = place(checkRow(parent, "Reactive spells", "reactive",
    "Overpower, Revenge, Mongoose Bite, Counterattack and Victory Rush glow while the game says they can be cast."), y)
  y = place(checkRow(parent, "Dispel and cure spells", "dispel",
    "Dispel Magic, Purge, Cure Disease, Purify, Cleanse, Cure Poison and Remove Curse glow while your target has an "
    .. "effect the spell can remove (a friend's debuff, or an enemy's Magic buff for Dispel Magic and Purge). The "
    .. "game's own aura list does the matching, so it works in a fight, where addons cannot read auras. It is always "
    .. "a pulsing border, whatever the style below says."), y)
  for _, rule in ipairs(ns.RULES) do
    y = place(spellRow(parent, rule), y)
  end

  y = section(parent, y, "LETHAL DAMAGE")
  y = place(checkRow(parent, "Glow when a spell would kill", "kill",
    "Any spell on your bars whose direct damage is priced (the same estimate as the kill icon on the target "
    .. "frame, so CastPrediction must be on) glows while the target's health is at or below that damage. "
    .. "The comparison is made by the client, which hides the health from addons. Shadow Word: Death and every "
    .. "other damage spell get it this way."), y)
  y = place(choiceRow(parent, "Damage counted", "killBasis", BASES,
    "The low end is what the spell is certain to deal, so a glow never lies; the middle glows a little earlier."), y)
  y = place(checkRow(parent, "Only once the target is hurt", "killSkipTrivial",
    "The client hides the target's health and maximum health, so a weak enemy that any spell kills outright "
    .. "cannot be told from the percent alone. With this on, no glow while the target is at full health "
    .. "(on a weak enemy it glows from the first hit); off, a spell that kills glows even on a fresh target."), y)

  y = section(parent, y, "THE WINDOW")
  y = place(sliderRow(parent, "Execute window", "executePct", 5, 60, 1, "%",
    "The glow starts when the enemy target is at or below this share of its health. 20% is what Execute and "
    .. "Hammer of Wrath allow."), y, 40)
  y = place(sliderRow(parent, "Friend heal window", "healPct", 10, 90, 1, "%",
    "Divine Grace glows while a friendly target is below this share of its health (the spell itself needs 50%)."), y, 40)
  y = place(checkRow(parent, "Only when it can be cast", "needResources",
    "Also ask the game whether the spell is castable now, so a glow means enough rage or mana as well. "
    .. "Off, the glow shows as soon as the target is in the window, so you can save the rage for it."), y)
  y = place(checkRow(parent, "Only in combat", "combatOnly",
    "No glow while you are out of combat."), y)

  y = section(parent, y, "THE GLOW")
  y = place(choiceRow(parent, "Style", "style", STYLES,
    "Blizzard proc glow is the animation the game draws for a proc. The pulsing border is a plain frame, "
    .. "for a client or a bar addon where the proc animation does not show."), y)
  y = place(choiceRow(parent, "Execute-type color", "hpColor", colorList(),
    "Tints the glow of Execute and Hammer of Wrath. Blizzard gold is the animation as the game draws it; "
    .. "other colors tint that gold."), y)
  y = place(choiceRow(parent, "Heal color", "healColor", colorList(), "Tints the glow of Divine Grace."), y)
  y = place(choiceRow(parent, "Reactive color", "reactiveColor", colorList(),
    "Tints the glow of Overpower, Revenge, Mongoose Bite, Counterattack and Victory Rush."), y)
  y = place(choiceRow(parent, "Dispel color", "dispelColor", colorList(),
    "Tints the glow of the dispel and cure spells."), y)
  y = place(choiceRow(parent, "Lethal damage color", "killColor", colorList(),
    "Tints the glow of a spell that would kill the target. On a spell that also has its own window "
    .. "(Execute) that spell's color is used."), y)
  y = place(sliderRow(parent, "Glow size", "size", 100, 250, 5, "%",
    "How big the glow is against the button. Blizzard's proc glow is 140%."), y, 40)
  y = place(sliderRow(parent, "Opacity", "opacity", 10, 100, 5, "%", nil), y, 40)

  y = section(parent, y, "TRY IT")
  y = place(buttonRow(parent, "Simulate on my bars", "Glow 6 s", function()
    ns.Test(6)
  end, "Every button that holds one of the spells glows for six seconds, whatever your target is, so the "
    .. "look can be judged without waiting for a low-health enemy."), y)
  y = place(buttonRow(parent, "What the game says", "Print", function()
    for _, line in ipairs(ns.Probe()) do print(line) end
  end, "Prints, for every button that holds one of the spells, what the client answers right now (castable, "
    .. "the health curve, the glow's state), and the same to /upt glowprobe."), y)
  y = place(checkRow(parent, "Debug lines in chat", "debug",
    "Echo when a glow starts and stops, and what the module found on the bars. The last lines are kept in "
    .. "the saved settings either way."), y)
  y = noteRow(parent, y, "Needs no setup: put one of the spells on a bar. Shadow Word: Death has no health "
    .. "condition in this build, so it has no window. An experimental module; /upt glowprobe prints what it sees.")
  return y
end

---------------------------------------------------------------------------------------------
-- The second page: every spell the lethal glow can apply to, by class
---------------------------------------------------------------------------------------------

local function classLabel(class)
  local name = type(LOCALIZED_CLASS_NAMES_MALE) == "table" and LOCALIZED_CLASS_NAMES_MALE[class]
  if type(name) ~= "string" then name = class:sub(1, 1) .. class:sub(2):lower() end
  local color = type(RAID_CLASS_COLORS) == "table" and RAID_CLASS_COLORS[class]
  local hex = color and color.colorStr
  if type(hex) == "string" and #hex == 8 then name = "|c" .. hex .. name .. "|r" end
  return name
end

-- Every switch lives in settings.lethalOff[key] = true (off); a missing key is on.
local function setLethal(keys, on)
  if type(db().lethalOff) ~= "table" then db().lethalOff = {} end
  for _, key in ipairs(keys) do db().lethalOff[key] = (not on) or nil end
  changed()
end

local function anyLethalOff(keys)
  for _, key in ipairs(keys) do
    if not ns.LethalAllowed(key) then return true end
  end
  return false
end

local function lethalRow(parent, key, label, tipFn)
  note("lethalOff")
  return BIT.Looks.Rows.Check(parent, label, function() return ns.LethalAllowed(key) end, function(v)
    setLethal({ key }, v)
  end, { tooltipFor = tipFn, settings = db, localize = function(fontString, text) fontString:SetText(text) end })
end

local function recordRow(parent, rec)
  local shown = ns.SpellName and ns.SpellName(rec.ids[1]) or rec.name
  return lethalRow(parent, rec.name, shown, function()
    local body = string.format(BIT.L("Glows while the target's health is at or below the damage of this spell. "
      .. "%d ranks (spell ids %d to %d) share this switch. English name: %s."), #rec.ids, rec.ids[1], rec.ids[#rec.ids], rec.name)
    return shown, body
  end)
end

local function buildLethal(parent)
  local y = section(parent, 0, "ALL LETHAL SPELLS")
  y = noteRow(parent, y, "Every spell the estimate can price as direct damage, by class. A spell glows on your "
    .. "bars while the target's health is at or below its damage (the low end of the range by default). All are "
    .. "on; switch off the ones you do not want lit. The ranks of a spell share one switch. Weapon attacks, "
    .. "finishers and spells whose text the estimate cannot read have no price, so they are not here.")
  local all = {}
  for _, class in ipairs(ns.LETHAL_CLASSES) do
    for _, rec in ipairs(ns.LETHAL[class]) do all[#all + 1] = rec.name end
  end
  y = place(buttonRow(parent, "All spells on", "Switch on", function() setLethal(all, true) end,
    "Turns the lethal glow on for every spell listed here."), y)
  y = place(buttonRow(parent, "All spells off", "Switch off", function() setLethal(all, false) end,
    "Turns the lethal glow off for every spell listed here."), y)
  for _, class in ipairs(ns.LETHAL_CLASSES) do
    local list = ns.LETHAL[class]
    if #list > 0 then
      local keys = {}
      for _, rec in ipairs(list) do keys[#keys + 1] = rec.name end
      y = section(parent, y, classLabel(class) .. string.format("  (%d)", #list))
      y = place(buttonRow(parent, "This class", "All on / all off", function()
        setLethal(keys, anyLethalOff(keys))
      end, "Switches every spell of the class on, or all of them off when none is off."), y)
      for _, rec in ipairs(list) do y = place(recordRow(parent, rec), y) end
    end
  end
  -- Priced spells the list does not know (a wording the generator did not see), found on the bars at run time.
  local other = {}
  for key in pairs(type(db().lethalOther) == "table" and db().lethalOther or {}) do other[#other + 1] = key end
  table.sort(other)
  if #other > 0 then
    y = section(parent, y, "OTHER SPELLS FOUND ON YOUR BARS")
    y = noteRow(parent, y, "Spells the client's own text lets the estimate price although the list above does not "
      .. "have them. They glow too, and have a switch here the same way.")
    for _, key in ipairs(other) do
      local label = key:sub(2)
      y = place(lethalRow(parent, key, label, function()
        return label, BIT.L("Found on your action bars at run time; its damage is priced from the client's text.")
      end), y)
    end
  end
  return y
end

---------------------------------------------------------------------------------------------
-- The preview pane: one mock button per kind, glowing with its own color
---------------------------------------------------------------------------------------------

local sampleButtons = {}

local SAMPLES = {
  { group = "hp", icon = 5308, fallback = "Interface\\Icons\\INV_Sword_48", label = "Execute-type" },
  { group = "heal", icon = 1277370, fallback = "Interface\\Icons\\Spell_Holy_PowerWordShield", label = "Heal" },
  { group = "reactive", icon = 7384, fallback = "Interface\\Icons\\Ability_MeleeDamage", label = "Reactive" },
  { group = "dispel", icon = 527, fallback = "Interface\\Icons\\Spell_Holy_DispelMagic", label = "Dispel" },
  { group = "kill", icon = 133, fallback = "Interface\\Icons\\Spell_Fire_FlameBolt", label = "Lethal" },
}

local function iconFor(sample)
  if type(C_Spell) == "table" and type(C_Spell.GetSpellTexture) == "function" then
    local ok, tex = pcall(C_Spell.GetSpellTexture, sample.icon)
    if ok and tex and not (type(issecretvalue) == "function" and issecretvalue(tex)) then return tex end
  end
  return sample.fallback
end

local function refreshSample()
  for _, s in ipairs(sampleButtons) do
    ns.SampleGlow(s.frame, s.group, s.on, nil)
  end
end
ns.RefreshSample = refreshSample

local function buildPreview(pane)
  BIT.UI.Backdrop(pane, 0.09)

  local title = BIT.UI.PreviewHeader(pane, "Live preview", SIDE)
  local cardW = PREVIEW_WIDTH - 2 * SIDE
  local scene = BIT.UI.Preview.Scene(pane, cardW, 236)
  scene:SetPoint("TOP", pane, "TOP", 0, -44)

  wipe(sampleButtons)
  local rows = { { 1, 2, 3 }, { 4, 5 } }
  for r, indices in ipairs(rows) do
    local slot = cardW / #indices
    local y = -28 - (r - 1) * 104
    for col, i in ipairs(indices) do
      local sample = SAMPLES[i]
      local f = CreateFrame("Frame", nil, scene, "BackdropTemplate")
      f:SetSize(44, 44)
      f:SetPoint("TOP", scene, "TOPLEFT", slot * (col - 0.5), y)
      f:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
      f:SetBackdropBorderColor(0, 0, 0, 1)
      local icon = f:CreateTexture(nil, "ARTWORK")
      icon:SetPoint("TOPLEFT", 1, -1)
      icon:SetPoint("BOTTOMRIGHT", -1, 1)
      icon:SetTexture(iconFor(sample))
      icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
      local cap = scene:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
      cap:SetPoint("TOP", f, "BOTTOM", 0, -24)
      cap:SetText(BIT.L(sample.label))
      sampleButtons[#sampleButtons + 1] = { frame = f, group = sample.group, on = true }
    end
  end

  -- SIMULATE: test the real action bar glow directly from the preview pane, matching the other modules.
  local sim = CreateFrame("Frame", nil, pane)
  sim:SetPoint("TOPLEFT", scene, "BOTTOMLEFT", 0, -14)
  sim:SetPoint("RIGHT", pane, "RIGHT", -SIDE, 0)
  sim:SetHeight(24)
  local simHead = sim:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  simHead:SetPoint("LEFT", sim, "LEFT", 0, 0)
  simHead:SetText(BIT.L("SIMULATE"))
  local hc = BIT.UI.COLOR.heading
  simHead:SetTextColor(hc[1], hc[2], hc[3])
  local simBtn = BIT.UI.Button(sim, BIT.L("Glow 6 s"), 100, function() ns.Test(6) end)
  simBtn:SetHeight(20)
  simBtn:SetPoint("RIGHT", sim, "RIGHT", 0, 0)
  simBtn:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(BIT.L("Simulate on my bars"), 1, 0.82, 0)
    GameTooltip:AddLine(BIT.L("Every button that holds one of the spells glows for six seconds, whatever your target is, so the "
      .. "look can be judged without waiting for a low-health enemy."), 1, 1, 1, true)
    GameTooltip:Show()
  end)
  simBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)
  local simRule = sim:CreateTexture(nil, "ARTWORK")
  local dc = BIT.UI.COLOR.divider
  simRule:SetColorTexture(dc[1], dc[2], dc[3], dc[4])
  simRule:SetHeight(1)
  simRule:SetPoint("LEFT", simHead, "RIGHT", 8, 0)
  simRule:SetPoint("RIGHT", simBtn, "LEFT", -8, 0)

  local hint = BIT.UI.PreviewHint(pane, "The five buttons show the style, color, size and opacity as set. The glow on your action "
    .. "bars appears only while the spell's condition holds. \"Simulate on my bars\" shows it on the real buttons.", SIDE)

  pane.title = title
  pane.hint = hint
  pane.Refresh = refreshSample
  refreshSample()
end

local function renderPreview(sample, style)
  BIT.Style.ApplyText(sample.title, style, "text")
  BIT.Style.ApplyText(sample.label, style, "text")
end

---------------------------------------------------------------------------------------------
-- The tab
---------------------------------------------------------------------------------------------

if BIT.RegisterTab then
  BIT.RegisterTab("TriggerGlow", {
    title = "Trigger glow",
    summary = "A glow on the action bar button of a spell whose moment has come: Execute and Hammer of Wrath at "
      .. "low target health, Divine Grace for a hurt friend, Overpower, Revenge and the other reactive spells "
      .. "when the game says they can be cast, Dispel Magic and Cure Disease when the target has something to remove (experimental).",
    width = WINDOW_WIDTH, height = WINDOW_HEIGHT,
    build = function(parent)
      if window == parent then return end
      window = parent
      controls = {}
      BIT.UI.TabSummary(parent, BIT.L("Glows the button of a spell while it is the right moment to use it. The target's health "
        .. "may be hidden in a fight; the client's own comparison is used then."))
      local pane = CreateFrame("Frame", nil, parent, "BackdropTemplate")
      pane:SetPoint("TOPLEFT", 10, -(BIT.UI.TAB_TOP or 44))
      pane:SetPoint("BOTTOMLEFT", 10, 10)
      pane:SetWidth(PREVIEW_WIDTH)
      buildPreview(pane)
      panel = pane
      local area = CreateFrame("Frame", nil, parent, "BackdropTemplate")
      area:SetPoint("TOPLEFT", pane, "TOPRIGHT", 10, 0)
      area:SetPoint("BOTTOMRIGHT", -10, 10)
      BIT.UI.Backdrop(area, 0.09)
      local divider = area:CreateTexture(nil, "ARTWORK")
      divider:SetColorTexture(unpack(BIT.UI.COLOR.divider))
      divider:SetHeight(1)
      divider:SetPoint("TOPLEFT", 8, -34)
      divider:SetPoint("TOPRIGHT", -8, -34)
      local column = BIT.UI.ScrollColumn(area)
      column:SetPoint("TOPLEFT", area, "TOPLEFT", 6, -40)
      column:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", -6, 40)
      local lethalColumn = BIT.UI.ScrollColumn(area)
      lethalColumn:SetPoint("TOPLEFT", area, "TOPLEFT", 6, -40)
      lethalColumn:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", -6, 40)
      tabKeys = {}
      column:Fit((buildSettings(column.content) or 0) + 12)
      lethalColumn:Fit((buildLethal(lethalColumn.content) or 0) + 12)
      local keys = tabKeys
      tabKeys = nil
      -- two pages in one tab: the settings, and the lethal spells by class (same native sub-tabs as every other module)
      local pageButtons = {}
      local function showPage(which)
        column:SetShown(which == "settings")
        lethalColumn:SetShown(which == "lethal")
        for page, button in pairs(pageButtons) do
          BIT.UI.TabSelected(button, page == which)
        end
      end
      local nSpells = 0
      for _, class in ipairs(ns.LETHAL_CLASSES) do nSpells = nSpells + #ns.LETHAL[class] end
      local tx = 8
      for i, page in ipairs({ "settings", "lethal" }) do
        local button = CreateFrame("Button", nil, area, "PanelTopTabButtonTemplate")
        button:SetText(i == 1 and BIT.L("Settings") or string.format(BIT.L("Lethal spells (%d)"), nSpells))
        button.text = button:GetFontString()
        button:SetSize(BIT.UI.TabWidth(button.text), 26)
        button.text:SetPoint("CENTER")
        BIT.UI.SkinTabButton(button, button.text)
        button:SetPoint("TOPLEFT", area, "TOPLEFT", tx, -8)
        tx = tx + button:GetWidth() + BIT.UI.TAB_GAP
        button:SetScript("OnClick", function() showPage(page) end)
        pageButtons[page] = button
      end
      showPage("settings")
      local reset = BIT.Looks.ResetButton(area, function()
        for _, key in ipairs(keys) do
          local default = ns._defaults()[key]
          if type(default) == "table" then default = {} end
          db()[key] = default
        end
        changed()
      end)
      reset:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", -10, 10)
      refreshControls()
      refreshSample()
    end,
    buildPreview = function(pane)
      local sample = CreateFrame("Frame", nil, pane)
      sample:SetSize(PREVIEW_WIDTH, 90)
      sample.title = sample:CreateFontString(nil, "OVERLAY", "GameFontNormal")
      sample.title:SetPoint("TOPLEFT", 12, -8)
      sample.title:SetText(BIT.L("TriggerGlow sample"))
      sample.label = sample:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      sample.label:SetPoint("TOPLEFT", 12, -34)
      sample.label:SetText(BIT.L("A glow on an action button"))
      return sample
    end,
    previewRender = renderPreview,
    capabilities = { roles = { "text" }, shapes = false, geometry = false, border = false,
      font = true, scale = false, opacity = true },
  })
  BIT.tabWords.glow, BIT.tabWords.triggerglow = "TriggerGlow", "TriggerGlow"
end

ns.openOptions = function()
  if BIT.OpenSettings then BIT.OpenSettings("TriggerGlow") end
end
