-- UsefulPlatesAndTooltips: the settings window (/upt). One tab per module, in the order the modules'
-- files load. Each module tab starts with Enable.
-- The module's own settings are built the first time the tab is shown while it runs, and
-- also the moment Enable is ticked while it is still off (a waker fills defaults only;
-- gameplay still starts at the next /reload). Opening a tab that is off does not wake it.
-- Copyright (c) 2026 Ironship. GPL-3.0-or-later, see LICENSE.
--
-- The window is made of plain frames (no secure templates, no protected calls), so it opens in
-- combat too.

local _, BIT = ...

local HEADER_HEIGHT = 40
local TAB_HEIGHT = 26
local SWITCH_HEIGHT = 54
local MARGIN = 10
local SCROLL_BAR_WIDTH = 16
local DEFAULT_TAB = { width = 640, height = 360 }
local MAX_CONTENT_HEIGHT = 560 -- the window stays bounded; taller tabs scroll inside it

local SHORT_LABEL = {
  SpellDamageInfo = "Spells",
  CastPrediction = "Cast",
  DoTInfo = "DoTs",
  StatsInfo = "Stats",
  ResourceDing = "Points",
  Range = "Range",
  ShieldsInfo = "Shields",
  HealPrediction = "Heals",
  HunterRangeFinder = "Hunter",
  TriggerGlow = "Glow",
}

-- The hub's tab order: the prediction modules and the bar overlays first, then the item/number helpers, the tool page last.
-- A module that is not listed (a new one) follows in load order, before the tool pages.
local HUB_ORDER = {
  "SpellDamageInfo", "CastPrediction", "DoTInfo", "HealPrediction", "ShieldsInfo", "TriggerGlow",
  "StatsInfo", "ResourceDing", "Range", "HunterRangeFinder",
}

-- One name per module: the tab label is also the name in "Enable ...", the reset question and the tab tooltip.
local function pageName(name, tab)
  return BIT.L(SHORT_LABEL[name] or (tab and tab.title) or name)
end
BIT.ModuleDisplayName = function(name)
  return pageName(name, BIT.tabs and BIT.tabs[name])
end
BIT.HubModuleOrder = function()
  local list, seen = {}, {}
  for _, name in ipairs(HUB_ORDER) do
    local tab = BIT.tabs[name]
    if tab and not tab.plain then list[#list + 1] = name; seen[name] = true end
  end
  for _, name in ipairs(BIT.order) do
    local tab = BIT.tabs[name]
    if not seen[name] and tab and not tab.plain then list[#list + 1] = name; seen[name] = true end
  end
  return list
end

local function hubOrder()
  local list, seen = {}, {}
  for _, name in ipairs(HUB_ORDER) do
    if BIT.tabs[name] then list[#list + 1] = name; seen[name] = true end
  end
  local tools = {}
  for _, name in ipairs(BIT.order) do
    if not seen[name] then
      if BIT.tabs[name] and BIT.tabs[name].plain then tools[#tools + 1] = name else list[#list + 1] = name end
      seen[name] = true
    end
  end
  for _, name in ipairs(tools) do list[#list + 1] = name end
  return list
end

local window
local tabButtons, pages = {}, {}
local parkedPages = {} -- retain one off page and one prepared page per module
local current
local tabRows = 1

local UI = BIT.UI

---------------------------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------------------------

local function tabSize()
  local w, h = DEFAULT_TAB.width, DEFAULT_TAB.height
  for _, name in ipairs(BIT.order) do
    local tab = BIT.tabs[name]
    if tab then
      w = math.max(w, tab.width or 0)
      h = math.max(h, tab.height or 0)
    end
  end
  h = math.min(h, MAX_CONTENT_HEIGHT)
  return w, h
end

local STATE_TEXT = {
  on = "Running.",
  off = "Switched off.",
}

local function stateText(name)
  local state = BIT.state[name]
  local wanted = BIT.IsSwitchedOn(name)
  if (state == "on") ~= wanted then
    return BIT.L(wanted and "Switched on after a reload of the interface." or "Switched off after a reload of the interface.")
  end
  return STATE_TEXT[state] and BIT.L(STATE_TEXT[state]) or ""
end

local function refreshSwitch(page)
  if not page.switch then return end
  page.switch:Refresh()
  page.stateLine:SetText(stateText(page.name))
  local pending = (BIT.state[page.name] == "on") ~= BIT.IsSwitchedOn(page.name)
  page.reload:SetShown(pending)
  if page.resetModule then
    page.resetModule:ClearAllPoints()
    if pending then
      page.resetModule:SetPoint("RIGHT", page.reload, "LEFT", -8, 0)
    else
      page.resetModule:SetPoint("TOPRIGHT", -10, -7)
    end
  end
end

local function playerClass()
  if type(UnitClass) ~= "function" then return nil end
  return select(2, UnitClass("player"))
end

local function tabTextColor(name, on)
  local irrelevant = name == "HunterRangeFinder" and playerClass() ~= "HUNTER"
  if on then
    if irrelevant then return 0.62, 0.62, 0.48 end
    return 1, 1, 1
  end
  if irrelevant then return 0.42, 0.42, 0.38 end
  return UI.COLOR.heading[1], UI.COLOR.heading[2], UI.COLOR.heading[3]
end

-- A vertical slider on the scroll frame's right. The thumb at the top is the start of the
-- content (WoW's vertical slider keeps its minimum at the bottom, so the value is inverted).
-- Hidden while the content fits. Mouse wheel and the slider move the same offset.
local function attachScroll(page, topOffset)
  local scroll = CreateFrame("ScrollFrame", nil, page)
  scroll:SetPoint("TOPLEFT", 0, -topOffset)
  scroll:SetPoint("BOTTOMRIGHT", -SCROLL_BAR_WIDTH, 0)
  scroll:EnableMouseWheel(true)
  local content = CreateFrame("Frame", nil, scroll)
  local function contentWidth()
    local w = 0
    if type(scroll.GetWidth) == "function" then w = scroll:GetWidth() or 0 end
    if type(w) ~= "number" or w <= 1 then
      w = (window:GetWidth() or 200) - 2 * MARGIN - SCROLL_BAR_WIDTH
    end
    return math.max(1, w)
  end
  content:SetWidth(contentWidth())
  scroll:SetScrollChild(content)

  local bar = CreateFrame("Slider", nil, page)
  bar:SetOrientation("VERTICAL")
  bar:SetWidth(12)
  bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 2, 0)
  bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 2, 0)
  bar:SetMinMaxValues(0, 1)
  bar:SetValue(1)
  if type(bar.SetThumbTexture) == "function" then
    bar:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Vertical")
  end
  UI.SkinSlider(bar, 6, true)

  local function scrollOffset()
    if type(scroll.GetVerticalScroll) ~= "function" then return 0 end
    local v = scroll:GetVerticalScroll()
    if type(v) ~= "number" then return 0 end
    return v
  end
  local function maxScroll()
    return math.max(0, (content:GetHeight() or 0) - (scroll:GetHeight() or 0))
  end
  local function syncBar()
    local max = maxScroll()
    bar._sync = true
    bar:SetMinMaxValues(0, math.max(max, 0.001))
    if max <= 0 then bar:Hide() else bar:Show() end
    if scrollOffset() > max and type(scroll.SetVerticalScroll) == "function" then
      scroll:SetVerticalScroll(max)
    end
    bar:SetValue(max - math.min(scrollOffset(), max))
    bar._sync = false
  end
  local function setScroll(at)
    local max = maxScroll()
    at = math.min(math.max(at or 0, 0), max)
    if type(scroll.SetVerticalScroll) == "function" then scroll:SetVerticalScroll(at) end
    syncBar()
  end
  scroll:SetScript("OnMouseWheel", function(_, delta)
    setScroll(scrollOffset() - (delta or 0) * 24)
  end)
  content:SetScript("OnSizeChanged", function() syncBar() end)
  scroll:SetScript("OnSizeChanged", function(_, width)
    if type(width) == "number" and width > 0 then content:SetWidth(width) end
    syncBar()
  end)
  bar:SetScript("OnValueChanged", function(_, value)
    if bar._sync or type(value) ~= "number" then return end
    local max = maxScroll()
    if type(scroll.SetVerticalScroll) == "function" then
      scroll:SetVerticalScroll(math.min(math.max(max - value, 0), max))
    end
  end)
  page.scroll, page.content, page.scrollBar = scroll, content, bar
  page.syncScroll = syncBar
  scroll.syncScroll = syncBar
  return content
end

local function headerBottom()
  return HEADER_HEIGHT + TAB_HEIGHT * tabRows
end

-- Anchor points a saved window position may name; anything else (or a non-finite offset)
-- must never reach Frame:SetPoint -- a corrupt shared SavedVariables would break /upt.
local WINDOW_POINTS = { TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true,
  RIGHT = true, BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true }

local function savedWindowPoint()
  local getDB = type(BIT.GlobalDB) == "function" and BIT.GlobalDB or BIT.DB
  if type(getDB) ~= "function" then return nil end
  local saved = getDB()
  local p = type(saved) == "table" and saved.window or nil
  if type(p) ~= "table" or type(p.point) ~= "string" or not WINDOW_POINTS[p.point] then return nil end
  if type(p.x) ~= "number" or type(p.y) ~= "number" then return nil end
  if p.x ~= p.x or p.y ~= p.y or p.x == math.huge or p.x == -math.huge
      or p.y == math.huge or p.y == -math.huge then return nil end
  if type(p.relativePoint) == "string" and not WINDOW_POINTS[p.relativePoint] then p.relativePoint = nil end
  return p
end

local function applyWindowPoint()
  window:ClearAllPoints()
  local p = savedWindowPoint()
  if not p then
    window:SetPoint("CENTER")
    return
  end
  window:SetPoint(p.point, UIParent, p.relativePoint or p.point, p.x, p.y)
end

local function rememberWindowPoint()
  if type(window.GetPoint) ~= "function" then return end
  local point, _, relativePoint, x, y = window:GetPoint(1)
  if type(point) ~= "string" or type(x) ~= "number" or type(y) ~= "number" then return end
  local getDB = type(BIT.GlobalDB) == "function" and BIT.GlobalDB or BIT.DB
  if type(getDB) ~= "function" then return end
  getDB().window = {
    point = point,
    relativePoint = type(relativePoint) == "string" and relativePoint or point,
    x = x,
    y = y,
  }
end

local selectTab



local function resetModule(name)
  local tab, module = BIT.tabs[name], BIT.modules[name]
  local defaults = tab and (tab.defaults or (module and (module.DEFAULTS or module.defaults)))
  if type(defaults) ~= "table" then
    BIT.Say(string.format(BIT.L("Cannot reset %s: defaults are unavailable."), name))
    return
  end
  if type(ReloadUI) ~= "function" then
    BIT.Say(BIT.L("Cannot reset settings: reloading the interface is unavailable."))
    return
  end
  local storeName = BIT.PORTED_STORES and BIT.PORTED_STORES[name]
  local store
  if storeName then
    store = (type(BIT.PortedDB) == "function" and BIT.PortedDB(name)) or _G[storeName]
  else
    store = BIT.DB().modules[name]
  end
  if store ~= nil and type(store) ~= "table" then
    BIT.Say(string.format(BIT.L("Cannot reset %s: its settings are invalid."), name))
    return
  end
  if store == nil then
    store = {}
    if storeName then _G[storeName] = store else BIT.DB().modules[name] = store end
  end
  if BIT.Style and BIT.Style.Reset then
    local ok, err = pcall(BIT.Style.Reset, name)
    if not ok then
      BIT.Say(string.format(BIT.L("Cannot reset %s appearance: %s"), name, tostring(err)))
      return
    end
  end
  for key, value in pairs(defaults) do store[key] = BIT.DeepCopy(value) end
  if name == "ResourceDing" then
    store.manaLevels, store.manaPercent = nil, nil
  elseif name == "CastPrediction" then
    store.talentForce, store.auraForce = {}, {}
  elseif name == "HunterRangeFinder" then
    store.plateScheme = 2
  end
  UI.RequestReload(string.format(BIT.L("%s settings reset to defaults. Type /reload to apply."), pageName(name, tab)))
end

local function confirmResetModule(name)
  local tab = BIT.tabs[name]
  local label = pageName(name, tab)
  local text = string.format(
    BIT.L("Reset all settings for %s? The interface will reload. Module enable state, learned data and shared settings are kept."),
    label)
  UI.Confirm(label, text, BIT.L("Reset module"), function() resetModule(name) end)
end

local function buildPage(name)
  local tab = BIT.tabs[name] or {}
  local page = CreateFrame("Frame", nil, window)
  page:SetPoint("TOPLEFT", MARGIN, -headerBottom())
  page:SetPoint("BOTTOMRIGHT", -MARGIN, MARGIN + (window.gamepadPadding or 0))
  page:Hide()
  page.name = name

  -- A plain tab (Debug) is a tool page, not a part: no Enable box, and it is always built.
  if not tab.plain then
  page.switch = UI.Check(page, string.format(BIT.L("Enable %s"), pageName(name, tab)),
    function() return BIT.IsSwitchedOn(name) end,
    function(v)
      BIT.SetSwitchedOn(name, v)
      -- Still running: the page stays, and only the pending-reload line changes.
      -- Ticked on while off: wake defaults and build the real settings.
      -- Ticked off while not running: back to the off note. Gameplay waits for /reload.
      if BIT.IsRunning(name) then
        refreshSwitch(page)
        return
      end
      if v then
        BIT.Wake(name)
      elseif BIT.woke then
        BIT.woke[name] = nil
      end
      page:Hide()
      pages[name], parkedPages[name] = parkedPages[name], page
      selectTab(name)
    end, tab.summary, true)
  page.switch:SetPoint("TOPLEFT", 10, -6)
  page.stateLine = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  page.stateLine:SetPoint("TOPLEFT", 38, -30)
  page.stateLine:SetPoint("TOPRIGHT", -160, -30)
  page.stateLine:SetHeight(16)
  page.stateLine:SetJustifyH("LEFT")
  page.reload = UI.Button(page, BIT.L("Reload UI"), 100, function()
    UI.RequestReload()
  end)
  page.reload:SetWidth(math.max(100, math.ceil(page.reload:GetFontString():GetStringWidth() or 0) + 24))
  page.reload:SetPoint("TOPRIGHT", -10, -7)
  page.resetModule = UI.Button(page, BIT.L("Reset module"), 120, function() confirmResetModule(name) end)
  page.resetModule:SetWidth(math.max(120, math.ceil(page.resetModule:GetFontString():GetStringWidth() or 0) + 24))
  page.resetModule:SetPoint("TOPRIGHT", -10, -7)
  local switchRule = page:CreateTexture(nil, "ARTWORK")
  local sd = UI.COLOR.divider
  switchRule:SetColorTexture(sd[1], sd[2], sd[3], sd[4])
  switchRule:SetHeight(1)
  switchRule:SetPoint("TOPLEFT", 10, -(SWITCH_HEIGHT - 2))
  switchRule:SetPoint("TOPRIGHT", -10, -(SWITCH_HEIGHT - 2))
  end

  local content = attachScroll(page, tab.plain and 0 or SWITCH_HEIGHT)

  local viewport = page.scroll:GetHeight()
  local function layoutContent()
    local needed = math.max(tab.height or DEFAULT_TAB.height, page.offNote and 0 or content:GetHeight())
    if page.appearance then
      needed = math.max(needed, 74 + page.appearance:GetHeight())
    end
    content:SetHeight(math.max(needed, viewport))
    if page.syncScroll then page.syncScroll() end
  end

  local showLive = (tab.plain or BIT.IsRunning(name) or (BIT.woke and BIT.woke[name])) and type(tab.build) == "function"
  if showLive then
    content:SetHeight(tab.height or DEFAULT_TAB.height)
    local ok, err = pcall(tab.build, content)
    if not ok then
      BIT.Say("the " .. name .. " settings could not be built: " .. tostring(err))
    end
  else
    local note = content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    note:SetPoint("TOPLEFT", 8, -8)
    note:SetPoint("RIGHT", -8, 0)
    note:SetJustifyH("LEFT")
    if tab.usesStyle then
      note:SetText((tab.summary and (BIT.L(tab.summary) .. "\n\n") or "")
        .. BIT.L("Its settings are here while it runs; its appearance and a sample preview are below"
        .. " -- they need no module runtime. Tick Enable to open the settings before the next reload."))
      page.offNote = note
      page.appearance = BIT.UI.Appearance(content, name, tab.capabilities, function()
        if page.layoutOffPage then page.layoutOffPage() end
      end, tab.legacy)
      local function layoutOffPage()
        local top = math.max(74, (note:GetStringHeight() or 54) + 20)
        page.appearance:SetPoint("TOPLEFT", 8, -top)
        content:SetHeight(math.max(viewport, top + page.appearance:GetHeight() + 12))
        if page.syncScroll then page.syncScroll() end
      end
      page.appearance.onLayout = layoutOffPage
      page.layoutOffPage = layoutOffPage
      layoutOffPage()
    else
      note:SetText((tab.summary and (BIT.L(tab.summary) .. "\n\n") or "")
        .. BIT.L("This module is switched off. Tick Enable above to open its settings and live preview before the next reload."))
      page.offNote = note
      local function layoutOffPage()
        local top = math.max(74, (note:GetStringHeight() or 54) + 20)
        content:SetHeight(math.max(viewport, top + 12))
        if page.syncScroll then page.syncScroll() end
      end
      page.layoutOffPage = layoutOffPage
      layoutOffPage()
    end
  end

  if page.layoutOffPage then page.layoutOffPage() else layoutContent() end
  refreshSwitch(page)
  return page
end

selectTab = function(name)
  if not pages[name] then pages[name] = buildPage(name) end
  for n, page in pairs(pages) do page:SetShown(n == name) end
  for _, button in ipairs(tabButtons) do
    local on = button.name == name
    local r, g, b = tabTextColor(button.name, on)
    UI.TabSelected(button, on)
    button.text:SetTextColor(r, g, b)
  end
  current = name
  if BIT.GamePadUI then BIT.GamePadUI.Clear() end
  local page = pages[name]
  refreshSwitch(page)
  if type(window.refreshGamePadHints) == "function" then window.refreshGamePadHints() end
end

local function addTabButton(name, label, tipTitle, tipBody, extraTip)
  local button = CreateFrame("Button", nil, window, "PanelTopTabButtonTemplate")
  button.name = name
  button:SetText(label)
  button.text = button:GetFontString()
  local width = UI.TabWidth(button.text)
  button:SetSize(width, TAB_HEIGHT - 2)
  button:SetScript("OnClick", function() selectTab(name) end)
  button:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(tipTitle or label, 1, 0.82, 0)
    if tipBody and tipBody ~= "" then GameTooltip:AddLine(tipBody, 1, 1, 1, true) end
    if extraTip then GameTooltip:AddLine(extraTip, 0.8, 0.8, 0.6, true) end
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", function() GameTooltip:Hide() end)
  UI.SkinTabButton(button, button.text)
  tabButtons[#tabButtons + 1] = button
  return button
end

local function layoutTabs()
  local maxW = (window:GetWidth() or 400) - MARGIN
  local x = MARGIN
  local row = 0
  for _, button in ipairs(tabButtons) do
    local width = button:GetWidth() or 64
    if x > MARGIN and x + width > maxW then
      x = MARGIN
      row = row + 1
    end
    button:ClearAllPoints()
    button:SetPoint("TOPLEFT", x, -(HEADER_HEIGHT + row * TAB_HEIGHT))
    x = x + width + 4
  end
  tabRows = row + 1
end

local function createWindow()
  local w, h = tabSize()
  window = CreateFrame("Frame", "UsefulPlatesAndTooltipsSettings", UIParent, "ButtonFrameTemplate")
  if type(ButtonFrameTemplate_HidePortrait) == "function" then ButtonFrameTemplate_HidePortrait(window) end
  if type(window.Inset) == "table" then window.Inset:Hide() end
  window:Hide()
  window:SetSize(w + 2 * MARGIN, HEADER_HEIGHT + TAB_HEIGHT + SWITCH_HEIGHT + h + MARGIN)
  window:SetFrameStrata("DIALOG")
  window:SetToplevel(true)
  window:SetClampedToScreen(true)
  window:EnableMouse(true)
  window:SetMovable(true)
  window:RegisterForDrag("LeftButton")
  window:SetScript("OnDragStart", window.StartMoving)
  window:SetScript("OnDragStop", function(self)
    if type(self.StopMovingOrSizing) == "function" then self:StopMovingOrSizing() end
    rememberWindowPoint()
  end)
  applyWindowPoint()
  UI.CloseOnEscape(window, function(self)
    if BIT.Looks and type(BIT.Looks.IsPickListShown) == "function" and BIT.Looks.IsPickListShown() then
      BIT.Looks.ClosePickList()
      return
    end
    self:Hide()
  end)

  window:SetTitle("DoesItDiePlus")
  local close = window.CloseButton
  if type(close) ~= "table" then
    close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -6, -6)
  end
  close:SetScript("OnClick", function() window:Hide() end)

  -- ButtonFrameTemplate's NineSlice / TitleContainer can sit hundreds of levels above window on Forever/Retail;
  -- keep all title-bar controls above them so they are never hidden behind the title border.
  local titleBarControls = {}
  local function liftTitleBarControls()
    local lvl = type(window.GetFrameLevel) == "function" and (window:GetFrameLevel() or 1) or 1
    if type(window.NineSlice) == "table" and type(window.NineSlice.GetFrameLevel) == "function" then
      lvl = math.max(lvl, window.NineSlice:GetFrameLevel() or 0)
    end
    if type(window.TitleContainer) == "table" and type(window.TitleContainer.GetFrameLevel) == "function" then
      lvl = math.max(lvl, window.TitleContainer:GetFrameLevel() or 0)
    end
    for _, ctrl in ipairs(titleBarControls) do
      if type(ctrl.SetFrameLevel) == "function" then ctrl:SetFrameLevel(lvl + 10) end
    end
  end
  window:HookScript("OnShow", liftTitleBarControls)

  -- Unified title-bar controls: identical compact DropdownButton chrome (19px tall, centered at y = -3 inside
  -- the 23px title bar channel) so Profile, Style, Language, DoesItDiePlus and Close share one baseline.
  local TITLE_BTN_H = 19
  local TITLE_BTN_Y = -3

  if BIT.Profiles and BIT.tabs.Profiles then
    local function truncateUtf8(str, maxChars)
      local chars, i, n = 0, 1, #str
      while i <= n do
        chars = chars + 1
        if chars > maxChars then return str:sub(1, i - 1) .. "..." end
        local b = str:byte(i)
        if b < 128 then i = i + 1
        elseif b < 224 then i = i + 2
        elseif b < 240 then i = i + 3
        else i = i + 4 end
      end
      return str
    end
    local function profileDisplay(name)
      return name == BIT.Profiles.DEFAULT and BIT.L("Default (shared)") or name
    end
    local function profileButtonText()
      local active = BIT.Profiles.Active()
      local shown = active == BIT.Profiles.DEFAULT and BIT.L("Default") or active
      shown = truncateUtf8(shown, 13)
      local suffix = BIT.Profiles.PendingReload() and " *" or ""
      return string.format(BIT.L("Profile: %s"), shown) .. suffix
    end
    local profileBtn = UI.DropdownButton(window, 158, function(self)
      if not (BIT.Looks and BIT.Looks.PickList) then
        selectTab("Profiles")
        return
      end
      local Profiles = BIT.Profiles
      local charKey = Profiles.CharacterKey()
      local list, seenChar = {}, false
      for _, name in ipairs(Profiles.List()) do
        if name == charKey then seenChar = true end
        list[#list + 1] = { id = name, label = profileDisplay(name), literal = true }
      end
      if charKey and not seenChar then
        table.insert(list, 2, {
          id = charKey,
          label = string.format(BIT.L("%s (new character profile)"), charKey),
          literal = true,
        })
      end
      list[#list + 1] = { id = "__manage__", label = BIT.L("Manage profiles..."), literal = true }
      BIT.Looks.PickList(self, list, Profiles.Selected(), function(chosen)
        if chosen == "__manage__" then
          selectTab("Profiles")
          return
        end
        if chosen == Profiles.Selected() then return end
        if chosen == Profiles.Active() then
          local ok = Profiles.Use(chosen)
          if ok and not Profiles.PendingReload() then
            if BIT.RefreshSettingsChrome then BIT.RefreshSettingsChrome() end
            return
          end
        end
        local isNew = not Profiles.Exists(chosen)
        local prompt = isNew
          and string.format(BIT.L("Create a separate profile for %s (copying current settings) and reload the interface?"), chosen)
          or string.format(BIT.L("Switch this character to profile \"%s\" and reload the interface?"), profileDisplay(chosen))
        UI.Confirm(BIT.L("Profiles"), prompt, BIT.L("Switch & reload"), function()
          local ok, info = Profiles.Use(chosen, { create = true, copyFromCurrent = true })
          if not ok then
            BIT.Say(string.format(BIT.L("Could not switch profile (%s)."), tostring(info)))
            return
          end
          if BIT.RefreshSettingsChrome then BIT.RefreshSettingsChrome() end
          UI.RequestReload(string.format(BIT.L("Selected profile \"%s\". Use /reload to apply."), profileDisplay(chosen)))
        end)
      end)
    end)
    profileBtn:SetHeight(TITLE_BTN_H)
    profileBtn:SetPoint("TOPLEFT", window, "TOPLEFT", 10, TITLE_BTN_Y)
    profileBtn:SetLabel(profileButtonText())
    profileBtn:HookScript("OnEnter", function(self)
      if not GameTooltip then return end
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
      GameTooltip:SetText(BIT.L("Profiles"), 1, 0.82, 0)
      GameTooltip:AddLine(string.format(BIT.L("Active profile: %s"), profileDisplay(BIT.Profiles.Active())), 1, 1, 1, true)
      if BIT.Profiles.Selected() ~= BIT.Profiles.Active() then
        GameTooltip:AddLine(string.format(BIT.L("After reload: %s"), profileDisplay(BIT.Profiles.Selected())), 1, 0.82, 0.2, true)
      elseif BIT.Profiles.PendingReload() then
        GameTooltip:AddLine(BIT.L("Changes take effect after a reload of the interface."), 1, 0.82, 0.2, true)
      end
      GameTooltip:AddLine(BIT.L("Click to switch profile or manage character profiles."), 0.85, 0.85, 0.85, true)
      GameTooltip:Show()
    end)
    profileBtn:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    window.profileButton = profileBtn
    window.refreshProfileButton = function() profileBtn:SetLabel(profileButtonText()) end
    titleBarControls[#titleBarControls + 1] = profileBtn
  end

  -- Global art style selector (Stylized 2D / Pixel Art / Classic): updates HUD and open previews live.
  if BIT.Art and BIT.Looks and BIT.Looks.PickList then
    local function artButtonText()
      return string.format(BIT.L("Style: %s"), BIT.Art.Label())
    end
    local artBtn = UI.DropdownButton(window, 168, function(self)
      BIT.Looks.PickList(self, BIT.Art.List(), BIT.Art.Get(), function(id)
        BIT.Art.Set(id)
        self:SetLabel(artButtonText())
      end)
    end)
    artBtn:SetHeight(TITLE_BTN_H)
    if window.profileButton then
      artBtn:SetPoint("LEFT", window.profileButton, "RIGHT", 6, 0)
    else
      artBtn:SetPoint("TOPLEFT", window, "TOPLEFT", 10, TITLE_BTN_Y)
    end
    artBtn:SetLabel(artButtonText())
    artBtn:HookScript("OnEnter", function(self)
      if not GameTooltip then return end
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
      GameTooltip:SetText(BIT.L("Art style"), 1, 0.82, 0)
      GameTooltip:AddLine(BIT.L("Switches Soul Shards, combo orbs, range marks, upgrade arrows and markers between Stylized 2D, Pixel Art and Classic. Takes effect at once."), 0.9, 0.9, 0.9, true)
      GameTooltip:Show()
    end)
    artBtn:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    window.artButton = artBtn
    window.refreshArtButton = function() artBtn:SetLabel(artButtonText()) end
    titleBarControls[#titleBarControls + 1] = artBtn
    BIT.Art.Subscribe(function()
      if window and window.refreshArtButton then window.refreshArtButton() end
    end)
  end

  -- The language of the settings, tooltips and chat lines. Its own label is not translated on purpose: whoever lands in a
  -- language they cannot read must still find it. The change applies after a reload, offered next to it.
  local language = UI.DropdownButton(window, 154, function(self)
    local Looks = BIT.Looks
    if not (Looks and Looks.PickList) then return end
    Looks.PickList(self, BIT.LanguageList(), BIT.LanguageChoice(), function(id)
      BIT.SetLanguage(id)
      self:SetLabel("Language: " .. BIT.LanguageLabel())
      window.languageReload:Show()
    end)
  end)
  language:SetHeight(TITLE_BTN_H)
  language:SetPoint("TOPRIGHT", window, "TOPRIGHT", -28, TITLE_BTN_Y)
  language:SetLabel("Language: " .. BIT.LanguageLabel())
  language:HookScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText("Language", 1, 1, 1)
    GameTooltip:AddLine(BIT.L("The language of the settings, tooltips and chat lines of this addon. It changes after a "
      .. "reload. Auto follows the game's language."), 0.9, 0.9, 0.9, true)
    GameTooltip:Show()
  end)
  language:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  window.languageButton = language
  local reload = UI.FitButton(window, BIT.L("Reload UI"), 88, function()
    UI.RequestReload()
  end)
  reload:SetNormalFontObject("GameFontNormalSmall")
  reload:SetHighlightFontObject("GameFontHighlightSmall")
  reload:SetHeight(TITLE_BTN_H)
  reload:SetPoint("RIGHT", language, "LEFT", -6, 0)
  reload:Hide()
  window.languageReload = reload
  titleBarControls[#titleBarControls + 1] = language
  titleBarControls[#titleBarControls + 1] = reload
  liftTitleBarControls()

  for _, name in ipairs(hubOrder()) do
    local tab = BIT.tabs[name] or {}
    local extra
    if name == "HunterRangeFinder" and playerClass() ~= "HUNTER" then
      extra = BIT.L("Hunter only. Settings are here for an alt.")
    end
    addTabButton(name, pageName(name, tab), pageName(name, tab), BIT.L(tab.summary), extra)
  end
  layoutTabs()
  local tabRule = window:CreateTexture(nil, "ARTWORK")
  local td = UI.COLOR.divider
  tabRule:SetColorTexture(td[1], td[2], td[3], td[4])
  tabRule:SetHeight(1)
  tabRule:SetPoint("TOPLEFT", MARGIN, -(headerBottom() - 1))
  tabRule:SetPoint("TOPRIGHT", -MARGIN, -(headerBottom() - 1))
  window.baseHeight = HEADER_HEIGHT + TAB_HEIGHT * tabRows + SWITCH_HEIGHT + h + MARGIN
  -- The gamepad hint line below the pages adds to the window instead of taking from the pages,
  -- so a controller does not cut the bottom of every tab.
  window.fit = function(extra)
    window:SetHeight(window.baseHeight + (extra or 0))
    window:SetScale(math.min(1, (UIParent:GetWidth() - 24) / window:GetWidth(),
      (UIParent:GetHeight() - 24) / window:GetHeight()))
  end
  window.fit(0)

  if BIT.GamePadUI then
    local pad = BIT.GamePadUI
    local hint = window:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hint:SetPoint("BOTTOMLEFT", 12, 3)
    hint:SetPoint("BOTTOMRIGHT", -12, 3)
    hint:SetJustifyH("LEFT")
    local function refreshHints()
      local enabled = C_GamePad and C_GamePad.IsEnabled and C_GamePad.IsEnabled()
        or GetCVarBool and GetCVarBool("GamePadEnable")
      hint:SetText(enabled and (pad.Hint() .. " · " .. string.format(BIT.L("%s/%s: tabs"),
        pad.Key("PADLSHOULDER"), pad.Key("PADRSHOULDER"))) or "")
      hint:SetWordWrap(true)
      local padding = enabled and math.max(32, hint:GetStringHeight() + 8) or 0
      window.gamepadPadding = padding
      window.fit(padding)
      for _, page in pairs(pages) do page:SetPoint("BOTTOMRIGHT", -MARGIN, MARGIN + padding) end
    end
    window.refreshGamePadHints = refreshHints
    local events = CreateFrame("Frame", nil, window)
    for _, event in ipairs({ "UPDATE_BINDINGS", "CVAR_UPDATE", "GAME_PAD_ACTIVE_CHANGED", "GAME_PAD_CONFIGS_CHANGED" }) do
      pcall(events.RegisterEvent, events, event)
    end
    events:SetScript("OnEvent", refreshHints)
    window:HookScript("OnShow", refreshHints)
    pad.Attach(window, function(self, key)
      if key == "PAD2" then
        if BIT.Looks and type(BIT.Looks.IsPickListShown) == "function" and BIT.Looks.IsPickListShown() then
          BIT.Looks.ClosePickList()
        else
          self:Hide()
        end
        return true
      end
      if key == "PADLSHOULDER" or key == "PADRSHOULDER" then
        local index, order = 1, hubOrder()
        for i, name in ipairs(order) do if name == current then index = i end end
        selectTab(order[(index - 1 + (key == "PADLSHOULDER" and -1 or 1)) % #order + 1])
        return true
      end
      return pad.Navigate(self, key)
    end)
  end

  window:HookScript("OnShow", function()
    if current and pages[current] then
      refreshSwitch(pages[current])
    end
    if type(window.refreshProfileButton) == "function" then window.refreshProfileButton() end
    if type(window.refreshArtButton) == "function" then window.refreshArtButton() end
  end)
end

-- Keeps the header profile badge and every already-built module tab's Enable switch in sync
-- after changes made on the Profiles tab.
function BIT.RefreshSettingsChrome()
  if not window then return end
  if type(window.refreshProfileButton) == "function" then window.refreshProfileButton() end
  for _, page in pairs(pages) do refreshSwitch(page) end
end

-- Opens the window, on a module's tab when name is given; a second call without a name closes it.
-- A second call with the SAME tab name closes it too (the README's "type it again to hide").
function BIT.OpenSettings(name)
  if not window then createWindow() end
  if name and BIT.tabs[name] then
    if window:IsShown() and current == name then
      window:Hide()
      return
    end
    selectTab(name)
    window:Show()
    return
  end
  if window:IsShown() then
    window:Hide()
    return
  end
  selectTab(current or hubOrder()[1])
  window:Show()
end

---------------------------------------------------------------------------------------------
-- /upt, and a page in Options > AddOns
---------------------------------------------------------------------------------------------

BIT.commands = {} -- word -> function(rest), from the modules (/upt probe)

function BIT.RegisterCommand(word, fn) BIT.commands[word] = fn end

BINDING_HEADER_USEFULPLATESANDTOOLTIPS = "DoesItDiePlus"
BINDING_NAME_USEFULPLATESANDTOOLTIPS_SETTINGS = "Open settings"
function UsefulPlatesAndTooltips_ToggleSettings() BIT.OpenSettings() end

BIT.RegisterCommand("art", function(rest)
  if not BIT.Art then return end
  local choice = type(rest) == "string" and rest:match("^%s*(%S+)") or nil
  choice = choice and choice:lower() or nil
  if choice == "2d" or choice == "3d" or choice == "pixel" or choice == "classic" then
    BIT.Art.Set(choice)
    BIT.Say(string.format(BIT.L("Art style: %s."), BIT.Art.Label()))
    return
  end
  BIT.Say(string.format(BIT.L("Art style: %s. /upt art 2d | pixel | classic"), BIT.Art.Label()))
end)

-- Short names for the tabs: /upt sdi, /upt did, /upt stats, /upt ding, /upt range
BIT.tabWords = {}

local function slash(msg)
  msg = type(msg) == "string" and msg or ""
  local word, rest = msg:match("^%s*(%S*)%s*(.-)%s*$")
  word = (word or ""):lower()
  if word == "" then BIT.OpenSettings() return end
  if BIT.commands[word] then BIT.commands[word](rest) return end
  for _, name in ipairs(BIT.order) do
    if word == name:lower() or BIT.tabWords[word] == name then BIT.OpenSettings(name) return end
  end
  BIT.Say(string.format(BIT.L("/upt opens the settings; /upt <part> opens a part's tab (%s); /upt probe records what StatsInfo can read; /upt lang sets the language."),
    table.concat(BIT.order, ", ")))
end

SLASH_USEFULPLATESANDTOOLTIPS1 = "/upt"
SLASH_USEFULPLATESANDTOOLTIPS2 = "/usefulplates"
if type(SlashCmdList) == "table" then SlashCmdList.USEFULPLATESANDTOOLTIPS = slash end

local function registerOptionsPage()
  local function openSettings()
    -- Keep Blizzard's panel open so its native gamepad binding teardown stays native, and defer
    -- opening our window to the next frame so frame creation never runs inside SettingsPanel's click.
    local function show()
      if not (window and window:IsShown()) then BIT.OpenSettings() end
    end
    if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
      C_Timer.After(0, show)
    else
      show()
    end
  end
  if UI.RegisterSettingsLauncher("DoesItDiePlus",
      BIT.L("Open the settings window. You can also type /upt."), openSettings) then return end
  local panel = CreateFrame("Frame")
  local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText("DoesItDiePlus")
  local text = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  text:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
  text:SetText(BIT.L("The settings have their own window. You can also type /upt."))
  local open = UI.Button(panel, BIT.L("Open settings"), 180, openSettings)
  open:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -14)
  if type(Settings) == "table" and type(Settings.RegisterCanvasLayoutCategory) == "function"
    and type(Settings.RegisterAddOnCategory) == "function" then
    Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(panel, "DoesItDiePlus"))
  elseif type(InterfaceOptions_AddCategory) == "function" then
    panel.name = "DoesItDiePlus"
    InterfaceOptions_AddCategory(panel)
  end
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(self)
  BINDING_NAME_USEFULPLATESANDTOOLTIPS_SETTINGS = BIT.L("Open settings") -- the saved language is known only from ADDON_LOADED on
  local ok, err = pcall(registerOptionsPage)
  if not ok then BIT.Say("Options > AddOns page not added (" .. tostring(err) .. "); /upt still opens the settings.") end
  self:UnregisterAllEvents()
end)
