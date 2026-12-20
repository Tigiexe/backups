-- UsefulPlatesAndTooltips: shared UI widgets and column layout helpers (BIT.UI).
-- Copyright (c) 2026 Ironship. GPL-3.0-or-later, see LICENSE.
--
-- Plain frames only (no secure templates, no protected calls), so every settings tab and dialog
-- built from these widgets opens safely in combat and stays taint-free in Gamepad Mode.

local _, BIT = ...
local SCROLL_BAR_WIDTH = 16

---------------------------------------------------------------------------------------------
-- Widgets shared by the modules of the core (StatsInfo, Range)
---------------------------------------------------------------------------------------------

local UI = BIT.UI or {} -- Appearance.lua (loaded before this file) may have added members
BIT.UI = UI

-- Native Blizzard frame/buttons, black inset surfaces, gold headings and white text.
local TEX_DIR = "Interface\\AddOns\\UsefulPlatesAndTooltips\\Core\\Textures\\"
UI.MEDIA = {
  rounded = TEX_DIR .. "Rounded",
  border1 = TEX_DIR .. "RoundedBorder1",
  border2 = TEX_DIR .. "RoundedBorder2",
}
UI.COLOR = {
  edge = { 0.35, 0.35, 0.35, 1 },
  text = { 1, 1, 1, 1 },
  muted = { 0.63, 0.63, 0.63, 1 },
  heading = { 1, 0.82, 0, 1 },
  track = { 0.08, 0.08, 0.08, 1 },
  divider = { 1, 0.82, 0, 0.18 },
}

-- Black inset panels, matching the game's tooltip/settings furniture.
function UI.Backdrop(frame, shade, alpha, thick)
  if type(frame) ~= "table" then return end
  if type(frame.SetBackdrop) == "function" then
    frame:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", tile = true, tileSize = 16,
      edgeSize = thick and 16 or 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    frame:SetBackdropColor(0, 0, 0, alpha or 1)
    frame:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)
  end
end

-- Keep UIPanelButtonTemplate's native art and its own hover/pressed/disabled states.
function UI.SkinButton(button, opts)
  if type(button) ~= "table" then return button end
  button:SetNormalFontObject("GameFontNormal")
  button:SetHighlightFontObject("GameFontHighlight")
  button:SetDisabledFontObject("GameFontDisable")
  return button
end

-- The track and thumb of a slider in the theme. The track is the rounded art stretched (a few
-- pixels tall, so its corners shrink with it; no slicing needed at this size).
function UI.SkinSlider(slider, thickness, vertical)
  if type(slider) ~= "table" then return slider end
  local track = slider.skinTrack
  if type(track) ~= "table" then
    track = slider:CreateTexture(nil, "BACKGROUND")
    track:SetTexture(UI.MEDIA.rounded)
    slider.skinTrack = track
  end
  local size = thickness or 6
  track:ClearAllPoints()
  if vertical then
    track:SetPoint("TOP", 0, 0)
    track:SetPoint("BOTTOM", 0, 0)
    track:SetWidth(size)
  else
    track:SetPoint("LEFT", 0, 0)
    track:SetPoint("RIGHT", 0, 0)
    track:SetHeight(size)
  end
  local c = UI.COLOR.track
  track:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
  local thumb = type(slider.GetThumbTexture) == "function" and slider:GetThumbTexture() or nil
  if type(thumb) == "table" and type(thumb.SetVertexColor) == "function" then
    pcall(thumb.SetVertexColor, thumb, 1, 1, 1, 1)
  end
  return slider
end

-- The same checkbox art as the game's own options.
function UI.SkinCheck(box)
  if type(box) ~= "table" then return box end
  box:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
  box:SetPushedTexture("Interface\\Buttons\\UI-CheckBox-Down")
  box:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight", "ADD")
  box:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
  return box
end

-- A rounded hover wash for custom menu rows and choice buttons.
function UI.RoundHighlight(frame, color)
  if type(frame) ~= "table" then return end
  local c = color or { 1, 1, 1, 0.10 }
  local tex = frame:CreateTexture(nil, "HIGHLIGHT")
  tex:SetTexture(UI.MEDIA.rounded)
  if type(tex.SetTextureSliceMargins) == "function" and type(Enum) == "table" and Enum.UITextureSliceMode then
    pcall(tex.SetTextureSliceMargins, tex, 5, 5, 5, 5)
    pcall(tex.SetTextureSliceMode, tex, Enum.UITextureSliceMode.Stretched)
  end
  tex:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
  tex:SetAllPoints()
  return tex
end

-- A rounded 1px or 2px outline on an existing frame (palette swatches, gamepad focus).
function UI.RoundBorder(frame, color, layer, thick)
  if type(frame) ~= "table" then return end
  local c = color or UI.COLOR.edge
  local tex = frame:CreateTexture(nil, layer or "OVERLAY")
  tex:SetTexture(thick and UI.MEDIA.border2 or UI.MEDIA.border1)
  if type(tex.SetTextureSliceMargins) == "function" and type(Enum) == "table" and Enum.UITextureSliceMode then
    pcall(tex.SetTextureSliceMargins, tex, 5, 5, 5, 5)
    pcall(tex.SetTextureSliceMode, tex, Enum.UITextureSliceMode.Stretched)
  end
  tex:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
  tex:SetAllPoints()
  return tex
end

-- One single-line text input style across every tab: dark tooltip backdrop, small highlight font.
function UI.EditBox(parent, width, height)
  local box = CreateFrame("EditBox", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  box:SetSize(width or 160, height or 22)
  UI.Backdrop(box, 0.13)
  box:SetFontObject("GameFontHighlightSmall")
  box:SetTextInsets(6, 6, 0, 0)
  box:SetAutoFocus(false)
  return box
end

-- Standard two-column module tab geometry shared by every module in the /upt hub.
UI.TAB_WIDTH = 840
UI.TAB_HEIGHT = 560
UI.TAB_TOP = 44
UI.PREVIEW_WIDTH = 290

-- Consistent "Live preview" (or "Settings") title and gold divider rule at y = -34.
function UI.PreviewHeader(pane, text, side)
  local title = pane:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", pane, "TOPLEFT", side or 12, -12)
  title:SetText(BIT.L(text or "Live preview"))
  local rule = pane:CreateTexture(nil, "ARTWORK")
  local d = UI.COLOR.divider
  rule:SetColorTexture(d[1], d[2], d[3], d[4])
  rule:SetHeight(1)
  rule:SetPoint("TOPLEFT", pane, "TOPLEFT", 8, -34)
  rule:SetPoint("TOPRIGHT", pane, "TOPRIGHT", -8, -34)
  return title, rule
end

-- Consistent bottom preview hint pinned to the card floor with a subtle gold divider rule above it.
function UI.PreviewHint(pane, text, side)
  local pad = side or 12
  local hint = pane:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  hint:SetPoint("BOTTOMLEFT", pane, "BOTTOMLEFT", pad, 12)
  hint:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", -pad, 12)
  hint:SetJustifyH("LEFT")
  if text and text ~= "" then hint:SetText(BIT.L(text)) end
  local rule = pane:CreateTexture(nil, "ARTWORK")
  local d = UI.COLOR.divider
  rule:SetColorTexture(d[1], d[2], d[3], d[4])
  rule:SetHeight(1)
  rule:SetPoint("BOTTOMLEFT", hint, "TOPLEFT", 0, 8)
  rule:SetPoint("RIGHT", pane, "RIGHT", -pad, 0)
  return hint, rule
end

-- Consistent top-strip summary text above the two columns of a module tab.
function UI.TabSummary(parent, text, rightAnchor)
  local note = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  note:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, -6)
  if rightAnchor then
    note:SetPoint("RIGHT", rightAnchor, "LEFT", -12, 0)
  else
    note:SetPoint("RIGHT", parent, "RIGHT", -12, 0)
  end
  note:SetJustifyH("LEFT")
  if text and text ~= "" then note:SetText(text) end
  return note
end

-- A drop-down button matching BIT.Looks.Rows.Choice: left-aligned highlight text and right-aligned gold "v".
function UI.DropdownButton(parent, width, onClick)
  local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  button:SetSize(width or 200, 22)
  UI.SkinButton(button)
  local label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  label:SetPoint("LEFT", 8, 0)
  label:SetPoint("RIGHT", -20, 0)
  label:SetJustifyH("LEFT")
  label:SetWordWrap(false)
  local arrow = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  arrow:SetPoint("RIGHT", -8, 0)
  arrow:SetText("v")
  button.label, button.arrow = label, arrow
  function button:SetLabel(text) label:SetText(text or "") end
  if onClick then button:SetScript("OnClick", onClick) end
  return button
end

-- The selected top tab lifts its native label and upper rim out of the content.
function UI.SkinTabButton(button, label, onClick)
  if type(button) ~= "table" or type(label) ~= "table" then return button end
  button.selectedTextY, button.deselectedTextY = -10, -6
  if not button.uptRaisedTab then
    for _, key in ipairs({ "LeftActive", "MiddleActive", "RightActive" }) do
      local texture = button[key]
      if type(texture) == "table" then texture:SetHeight(texture:GetHeight() + 3) end
    end
    button.uptRaisedTab = true
  end
  if type(onClick) == "function" then button:SetScript("OnClick", onClick) end
  local function paint(selected, hover)
    local C = UI.COLOR
    if selected and type(PanelTemplates_SelectTab) == "function" then PanelTemplates_SelectTab(button)
    elseif not selected and type(PanelTemplates_DeselectTab) == "function" then PanelTemplates_DeselectTab(button) end
    if type(label.SetTextColor) == "function" then
      local color = (selected or hover) and C.text or C.heading
      label:SetTextColor(color[1], color[2], color[3])
    end
  end
  button.tabPaint = paint
  button:HookScript("OnEnter", function() paint(button.tabOn, true) end)
  button:HookScript("OnLeave", function() paint(button.tabOn, false) end)
  paint(false, false)
  return button
end

function UI.TabSelected(button, selected)
  if type(button) ~= "table" or type(button.tabPaint) ~= "function" then return end
  button.tabOn = selected and true or false
  pcall(button.tabPaint, button.tabOn, false)
end

function UI.Button(parent, text, width, onClick)
  local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  button:SetSize(width, 22)
  button:SetText(text)
  button:SetScript("OnClick", onClick)
  return UI.SkinButton(button)
end

-- Auto-sized panel button: widens when a translation exceeds minWidth instead of clipping text.
function UI.FitButton(parent, text, minWidth, onClick)
  local button = UI.Button(parent, text, minWidth or 80, onClick)
  local fs = type(button.GetFontString) == "function" and button:GetFontString() or nil
  local w = fs and type(fs.GetStringWidth) == "function" and fs:GetStringWidth() or 0
  if type(w) == "number" then button:SetWidth(math.max(minWidth or 80, math.ceil(w) + 20)) end
  return button
end

-- True while Blizzard's native Gamepad UI is active (C_InputInterfaceStyle, not C_GamePad).
-- Opening Blizzard-managed frames (StaticPopup, ColorPickerFrame) from addon code in Gamepad Mode
-- taints FrameControlsManager / InputBindingManager and later blocks SetPreferredGamepadInteractTarget.
function UI.IsGamepadMode()
  return type(C_InputInterfaceStyle) == "table" and type(Enum) == "table"
    and type(Enum.InputDeviceInterfaceType) == "table"
    and type(C_InputInterfaceStyle.GetCurrentStyle) == "function"
    and C_InputInterfaceStyle.GetCurrentStyle() == Enum.InputDeviceInterfaceType.Gamepad
    or false
end

-- Safe reload notification: C_UI.Reload() (ReloadUI) is a protected function on Forever and Retail 12.x
-- and fires ADDON_ACTION_BLOCKED whenever invoked from insecure addon code. Never call it directly;
-- instead refresh the settings chrome and tell the player to run /reload in chat.
function UI.RequestReload(fallbackMessage)
  if BIT.RefreshSettingsChrome then BIT.RefreshSettingsChrome() end
  if BIT.Say then
    BIT.Say(fallbackMessage or BIT.L("Changes saved. Type /reload to apply."))
  end
  return false
end

-- Escape closes an addon frame without inserting into Blizzard's UISpecialFrames (which taints
-- CloseSpecialWindows() for Blizzard panels closed in the same pass). Out of combat only:
-- SetPropagateKeyboardInput is protected in combat, so keyboard capture turns off while fighting.
function UI.CloseOnEscape(frame, onEscape)
  if type(frame) ~= "table" or type(frame.EnableKeyboard) ~= "function" then return end
  local inCombat = BIT.InCombat
  local function syncKeys()
    if inCombat() then
      pcall(frame.EnableKeyboard, frame, false)
    elseif frame:IsShown() then
      pcall(frame.EnableKeyboard, frame, true)
      if type(frame.SetPropagateKeyboardInput) == "function" then
        pcall(frame.SetPropagateKeyboardInput, frame, true)
      end
    end
  end
  frame:HookScript("OnShow", syncKeys)
  frame:HookScript("OnHide", function()
    if not inCombat() then pcall(frame.EnableKeyboard, frame, false) end
  end)
  frame:HookScript("OnKeyDown", function(self, key)
    if inCombat() then return end
    if key == "ESCAPE" then
      if type(GetCurrentKeyBoardFocus) == "function" and GetCurrentKeyBoardFocus() then
        if type(self.SetPropagateKeyboardInput) == "function" then self:SetPropagateKeyboardInput(true) end
        return
      end
      if type(self.SetPropagateKeyboardInput) == "function" then self:SetPropagateKeyboardInput(false) end
      if type(onEscape) == "function" then onEscape(self) else self:Hide() end
    elseif type(self.SetPropagateKeyboardInput) == "function" then
      self:SetPropagateKeyboardInput(true)
    end
  end)
  local watcher = CreateFrame("Frame", nil, frame)
  pcall(watcher.RegisterEvent, watcher, "PLAYER_REGEN_DISABLED")
  pcall(watcher.RegisterEvent, watcher, "PLAYER_REGEN_ENABLED")
  watcher:SetScript("OnEvent", syncKeys)
  syncKeys()
end

-- Taint-free modal confirmation dialog matching /upt's style: avoids Blizzard's StaticPopup_Show,
-- whose GamepadPopupHandler hooks taint FrameControlsManager and InputBindingManager in Gamepad Mode.
local confirmDialog
function UI.Confirm(title, message, acceptLabel, onAccept)
  if not confirmDialog then
    local catcher = CreateFrame("Button", nil, UIParent)
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("FULLSCREEN_DIALOG")
    catcher:SetFrameLevel(100)
    local shade = catcher:CreateTexture(nil, "BACKGROUND")
    shade:SetAllPoints()
    shade:SetColorTexture(0, 0, 0, 0.45)
    catcher:Hide()

    local box = CreateFrame("Frame", "UsefulPlatesAndTooltipsConfirm", catcher, BackdropTemplateMixin and "BackdropTemplate" or nil)
    box:SetSize(380, 140)
    box:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
    box:SetFrameStrata("FULLSCREEN_DIALOG")
    box:SetFrameLevel(105)
    box:EnableMouse(true)
    box:SetClampedToScreen(true)
    UI.Backdrop(box, 0.06, 0.98, true)

    local heading = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    heading:SetPoint("TOPLEFT", 16, -14)
    heading:SetPoint("RIGHT", -16, 0)
    heading:SetJustifyH("LEFT")
    heading:SetTextColor(UI.COLOR.heading[1], UI.COLOR.heading[2], UI.COLOR.heading[3])

    local rule = box:CreateTexture(nil, "ARTWORK")
    local d = UI.COLOR.divider
    rule:SetColorTexture(d[1], d[2], d[3], d[4])
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", 12, -34)
    rule:SetPoint("TOPRIGHT", -12, -34)

    local body = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    body:SetPoint("TOPLEFT", 16, -44)
    body:SetWidth(348)
    body:SetJustifyH("LEFT")
    body:SetWordWrap(true)

    local function dismiss()
      box.pendingAccept = nil
      box:Hide()
      catcher:Hide()
    end
    catcher:SetScript("OnClick", dismiss)

    local cancelBtn = UI.FitButton(box, CANCEL or BIT.L("Cancel"), 92, dismiss)
    cancelBtn:SetPoint("BOTTOMRIGHT", -14, 14)

    local acceptBtn = UI.FitButton(box, OKAY or BIT.L("Confirm"), 100, function()
      local fn = box.pendingAccept
      dismiss()
      if type(fn) == "function" then fn() end
    end)
    acceptBtn:SetPoint("RIGHT", cancelBtn, "LEFT", -8, 0)

    UI.CloseOnEscape(box, dismiss)
    if BIT.GamePadUI then
      BIT.GamePadUI.Attach(box, function(self, key)
        if key == "PAD2" then dismiss(); return true end
        if key == "PADLSHOULDER" or key == "PADRSHOULDER" then return true end
        return BIT.GamePadUI.Navigate(self, key)
      end)
    end

    confirmDialog = {
      catcher = catcher, box = box, heading = heading, body = body,
      acceptBtn = acceptBtn, cancelBtn = cancelBtn, dismiss = dismiss,
    }
  end
  local dlg = confirmDialog
  dlg.heading:SetText(title or "DoesItDiePlus")
  dlg.body:SetText(message or "")
  local acceptText = acceptLabel or OKAY or BIT.L("Confirm")
  dlg.acceptBtn:SetText(acceptText)
  local fs = type(dlg.acceptBtn.GetFontString) == "function" and dlg.acceptBtn:GetFontString() or nil
  local w = fs and type(fs.GetStringWidth) == "function" and fs:GetStringWidth() or 0
  dlg.acceptBtn:SetWidth(math.max(96, (type(w) == "number" and math.ceil(w) or 0) + 22))
  local bodyH = type(dlg.body.GetStringHeight) == "function" and dlg.body:GetStringHeight() or 36
  dlg.box:SetHeight(math.max(126, 44 + (type(bodyH) == "number" and math.ceil(bodyH) or 36) + 52))
  dlg.box.pendingAccept = onAccept
  dlg.catcher:Show()
  dlg.box:Show()
  return dlg.box
end

-- Native WoW dialog chrome (ButtonFrameTemplate, no portrait/inset) with BackdropTemplate fallback.
function UI.NativeWindow(name, title, width, height)
  local okTpl, frame = pcall(CreateFrame, "Frame", name, UIParent, "ButtonFrameTemplate")
  local nativeChrome = okTpl and type(frame) == "table"
  if not nativeChrome then
    frame = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    UI.Backdrop(frame, 0.06, 0.97)
  else
    if type(ButtonFrameTemplate_HidePortrait) == "function" then ButtonFrameTemplate_HidePortrait(frame) end
    if type(frame.Inset) == "table" then frame.Inset:Hide() end
  end
  frame:Hide()
  frame:SetSize(width, height)
  frame:SetFrameStrata("DIALOG")
  frame:SetToplevel(true)
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  local close = frame.CloseButton
  if nativeChrome and (type(frame.SetTitle) == "function" or type(frame.TitleText) == "table") then
    if type(frame.SetTitle) == "function" then frame:SetTitle(title) else frame.TitleText:SetText(title) end
  else
    local heading = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    heading:SetPoint("TOPLEFT", 16, -16)
    heading:SetText(title)
    heading:SetTextColor(UI.COLOR.heading[1], UI.COLOR.heading[2], UI.COLOR.heading[3])
    frame.titleText = heading
    if type(close) ~= "table" then
      close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
      close:SetPoint("TOPRIGHT", -6, -10)
      frame.CloseButton = close
    end
  end
  -- UIPanelCloseButton's template OnClick goes through HideUIPanel, which does nothing in combat.
  if type(close) == "table" then close:SetScript("OnClick", function() frame:Hide() end) end
  return frame, nativeChrome, close
end

-- Native list rows participate in SettingsPanel's gamepad focus; canvas controls do not.
function UI.RegisterSettingsLauncher(title, tooltip, onClick)
  if type(Settings) ~= "table" or type(Settings.RegisterVerticalLayoutCategory) ~= "function"
      or type(Settings.RegisterInitializer) ~= "function"
      or type(Settings.RegisterAddOnCategory) ~= "function"
      or type(CreateSettingsButtonInitializer) ~= "function" then return false end
  local category = Settings.RegisterVerticalLayoutCategory(title)
  -- addSearchTags false: with true, the Blizzard function writes the row's searchTags while it runs
  -- under this addon's taint, and the settings search (SettingsPanel:FindInitializersMatchingSearchText)
  -- reads them for every category: the rest of that search ran tainted by us, so the Social tab's
  -- C_Discord.IsUserOAuthed() was refused as a forbidden action (issue #72, the Discord button then
  -- read "sign in"). Blizzard's own launcher buttons pass false for the same reason.
  local initializer = CreateSettingsButtonInitializer(title, BIT.L("Open settings"), onClick, tooltip, false)
  Settings.RegisterInitializer(category, initializer)
  Settings.RegisterAddOnCategory(category)
  return true
end

-- A check box with its label to the right. get() and set(value) read and write the setting. The label and the tooltip are
-- English texts (BIT.L translates them); `translated` says the label is shown as it is (it was composed from a template).
function UI.Check(parent, labelText, get, set, tooltip, translated)
  local box = CreateFrame("CheckButton", nil, parent)
  box:SetSize(24, 24)
  UI.SkinCheck(box)
  local shown = translated and labelText or BIT.L(labelText)
  box.label = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  box.label:SetPoint("LEFT", box, "RIGHT", 4, 0)
  box.label:SetText(shown)
  if tooltip then
    box:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(shown, 1, 0.82, 0)
      GameTooltip:AddLine(BIT.L(tooltip), 1, 1, 1, true)
      GameTooltip:Show()
    end)
    box:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  function box:Refresh() self:SetChecked(get() and true or false) end
  box:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
  box:Refresh()
  return box
end

---------------------------------------------------------------------------------------------
-- Column layout helpers shared by the module tabs
---------------------------------------------------------------------------------------------

-- A width for a sub-tab button that keeps the art of its neighbours from overlapping (the
-- art needs about 64 px whatever the label is).
UI.TAB_GAP = 4
function UI.TabWidth(text)
  local w = type(text) == "table" and type(text.GetStringWidth) == "function" and text:GetStringWidth() or 48
  if type(w) ~= "number" then w = 48 end
  return math.max(64, math.ceil(w) + 20)
end

-- Grow a row to fit its wrapped label. The label is centred vertically in the row, so a
-- two-line label no longer runs into the rows above and below it.
function UI.FitRow(row, minHeight)
  local label = type(row) == "table" and row.label or nil
  if type(label) ~= "table" or type(label.GetStringHeight) ~= "function" then return end
  local h = label:GetStringHeight()
  if type(h) ~= "number" then return end
  row:SetHeight(math.max(minHeight or 26, math.ceil(h) + 8))
end

-- A section header: small gold caps and a hairline to the column's right edge. It is a frame,
-- so a column can anchor it on both sides and the rule has a right end.
function UI.Header(parent, text)
  local row = CreateFrame("Frame", nil, parent)
  row:SetHeight(20)
  row.label = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  row.label:SetPoint("LEFT", 0, 0)
  row.label:SetText(BIT.L(text))
  local heading = UI.COLOR.heading
  row.label:SetTextColor(heading[1], heading[2], heading[3])
  local rule = row:CreateTexture(nil, "ARTWORK")
  local c = UI.COLOR.divider
  rule:SetColorTexture(c[1], c[2], c[3], c[4])
  rule:SetHeight(1)
  rule:SetPoint("LEFT", row.label, "RIGHT", 8, 0)
  rule:SetPoint("RIGHT", row, "RIGHT", 0, 0)
  return row
end

-- A wrapped muted paragraph of a fixed width. Its height is measured, so the next row can be
-- placed below it instead of at a guessed offset.
function UI.Note(parent, text, width)
  local row = CreateFrame("Frame", nil, parent)
  row.text = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  row.text:SetPoint("TOPLEFT", 0, 0)
  row.text:SetWidth(width)
  row.text:SetJustifyH("LEFT")
  row.text:SetWordWrap(true)
  row.text:SetText(BIT.L(text))
  local h = row.text:GetStringHeight()
  row:SetSize(width, math.max(14, type(h) == "number" and math.ceil(h) or 14))
  return row
end

-- Place a row in a column of its parent, inset 6 on both sides, and return the next y. A check
-- box keeps its own size (its label runs to its right): stretching it across the column would
-- stretch its art and push the label out of view. Every other row spans the column.
function UI.PlaceRow(row, y, height)
  local parent = row:GetParent()
  row:ClearAllPoints()
  row:SetPoint("TOPLEFT", parent, "TOPLEFT", 6, -y)
  if not (type(row.IsObjectType) == "function" and row:IsObjectType("CheckButton")) then
    row:SetPoint("RIGHT", parent, "RIGHT", -6, 0)
  end
  return y + (height or 26)
end

-- A vertically scrolling column. The holder is what a tab shows and hides; the rows go in
-- holder.content, and holder:Fit(height) sets how tall they are. The slider and the wheel move
-- the same offset, and the slider hides while everything fits.
function UI.ScrollColumn(parent)
  local holder = CreateFrame("Frame", nil, parent)
  local scroll = CreateFrame("ScrollFrame", nil, holder)
  scroll:SetPoint("TOPLEFT", 0, 0)
  scroll:SetPoint("BOTTOMRIGHT", -SCROLL_BAR_WIDTH + 2, 0)
  scroll:EnableMouseWheel(true)
  local content = CreateFrame("Frame", nil, scroll)
  content:SetSize(1, 1)
  scroll:SetScrollChild(content)

  local bar = CreateFrame("Slider", nil, holder)
  bar:SetOrientation("VERTICAL")
  bar:SetWidth(12)
  bar:SetPoint("TOPRIGHT", holder, "TOPRIGHT", 0, 0)
  bar:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", 0, 0)
  bar:SetMinMaxValues(0, 1)
  bar:SetValue(1)
  bar:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Vertical")
  UI.SkinSlider(bar, 6, true)

  local function offset()
    local v = scroll:GetVerticalScroll()
    return type(v) == "number" and v or 0
  end
  local function maxScroll()
    return math.max(0, (content:GetHeight() or 0) - (scroll:GetHeight() or 0))
  end
  local function sync()
    local max = maxScroll()
    bar._sync = true
    bar:SetMinMaxValues(0, math.max(max, 0.001))
    bar:SetShown(max > 0)
    if offset() > max then scroll:SetVerticalScroll(max) end
    bar:SetValue(max - math.min(offset(), max))
    bar._sync = false
  end
  local function fitWidth()
    local w = type(scroll.GetWidth) == "function" and scroll:GetWidth() or 0
    if type(w) == "number" and w > 0 then content:SetWidth(w) end
  end
  scroll:SetScript("OnMouseWheel", function(_, delta)
    scroll:SetVerticalScroll(math.min(math.max(offset() - (delta or 0) * 24, 0), maxScroll()))
    sync()
  end)
  scroll:SetScript("OnSizeChanged", function(_, width)
    if type(width) == "number" and width > 0 then content:SetWidth(width) else fitWidth() end
    sync()
  end)
  holder:SetScript("OnShow", function()
    fitWidth()
    sync()
  end)
  bar:SetScript("OnValueChanged", function(_, value)
    if bar._sync or type(value) ~= "number" then return end
    local max = maxScroll()
    scroll:SetVerticalScroll(math.min(math.max(max - value, 0), max))
  end)
  holder.scroll, holder.content, holder.bar = scroll, content, bar
  scroll.syncScroll = sync
  function holder:Fit(height)
    fitWidth()
    content:SetHeight(math.max(1, height))
    sync()
  end
  return holder
end


-- Place a gold section header with a hairline in a vertical column, returning the next y.
function UI.PlaceSection(parent, y, title)
  if y > 0 then y = y + 8 end
  return UI.PlaceRow(UI.Header(parent, title), y, 28)
end

-- Place a wrapped muted note paragraph in a vertical column, returning the next y.
function UI.PlaceNote(parent, y, text, width)
  local note = UI.Note(parent, text, width or 470)
  return UI.PlaceRow(note, y + 4, note:GetHeight() + 10)
end

-- Shared sub-tab strip + scroll columns inside a module's right-hand settings area.
-- opts: { topInset, bottomInset, tabHeight, perRow, list, onSelect, getResetButton }
-- Returns a host:
--   host:Add(label, tabOpts) -> tab { name, button, column, scroll, content, inner, keys, y, :Header(text), :Gap(n), :Finish() }
--   host:Select(tabOrIndex)
--   host:Active()
function UI.SubTabs(area, opts)
  opts = opts or {}
  local topInset = opts.topInset or 40
  local bottomInset = opts.bottomInset or 40
  local tabHeight = opts.tabHeight or 26
  local perRow = opts.perRow
  local tabs = opts.list or {}
  local host = { tabs = tabs }

  function host:Select(tab)
    if type(tab) == "number" then tab = tabs[tab] end
    if not tab then return end
    self.active = tab
    for _, other in ipairs(tabs) do
      local selected = other == tab
      other.column:SetShown(selected)
      UI.TabSelected(other.button, selected)
      if other.footer then other.footer:SetShown(selected) end
    end
    local resetBtn = opts.getResetButton and opts.getResetButton() or opts.resetButton
    if resetBtn then resetBtn:SetShown(not tab.hasOwnReset) end
    if opts.onSelect then opts.onSelect(tab) end
  end

  function host:Active()
    return self.active
  end

  function host:Add(label, tabOpts)
    tabOpts = tabOpts or {}
    local tab = { name = label, keys = {}, y = 0 }
    local column = UI.ScrollColumn(area)
    column:SetPoint("TOPLEFT", area, "TOPLEFT", 6, -topInset)
    column:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", -6, bottomInset)
    column:Hide()
    tab.column, tab.scroll, tab.content, tab.inner = column, column.scroll, column.content, column.content

    local button = CreateFrame("Button", nil, area, "PanelTopTabButtonTemplate")
    button:SetText(tabOpts.raw and label or BIT.L(label))
    button.text = button:GetFontString()
    button.caption = button.text
    button:SetSize(UI.TabWidth(button.text), tabHeight)
    button.text:SetPoint("CENTER")
    UI.SkinTabButton(button, button.text)
    local previous = tabs[#tabs]
    if previous and (not perRow or (#tabs % perRow ~= 0)) then
      button:SetPoint("LEFT", previous.button, "RIGHT", UI.TAB_GAP, 0)
    else
      local row = perRow and math.floor(#tabs / perRow) or 0
      button:SetPoint("TOPLEFT", area, "TOPLEFT", 8, -8 - row * tabHeight)
    end
    button:SetScript("OnClick", function() host:Select(tab) end)
    tab.button = button

    function tab:Header(text)
      if self.y > 0 then self.y = self.y + 8 end
      local row = UI.Header(self.content, text)
      row:SetPoint("TOPLEFT", self.content, "TOPLEFT", 6, -self.y)
      row:SetPoint("RIGHT", self.content, "RIGHT", -6, 0)
      self.y = self.y + 24
      return row
    end
    function tab:Gap(n) self.y = self.y + (n or 8) end
    function tab:Finish() self.column:Fit(math.max(self.y + 12, 1)) end

    tabs[#tabs + 1] = tab
    return tab
  end

  return host
end
