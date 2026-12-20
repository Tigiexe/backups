-- UsefulPlatesAndTooltips module HunterRangeFinder: settings tab and live preview.
-- Copyright (c) 2026 Ironship. GPL-3.0-or-later, see LICENSE.

local _, BIT = ...
local M = BIT.Module("HunterRangeFinder")
local core = M._core
local CAPABILITIES, DEFAULTS, SAMPLE_BAND = core.CAPABILITIES, core.DEFAULTS, core.SAMPLE_BAND
local buildScene, finiteNum = core.buildScene, core.finiteNum
local hunterLegacy, renderScene, resetPosition, setLocked = core.hunterLegacy, core.renderScene, core.resetPosition, core.setLocked

----------------------------------------------------------------------------------------------
-- The settings tab: a live preview on the left, tabbed settings on the right and the rail's
-- style presets in the strip above both, laid out like Modules/DoTInfo/Options.lua. The
-- preview draws the rail through the very same buildScene/renderScene as the live HUD, on a
-- mock enemy nameplate with its health bar underneath, and the TRY IT switch walks the mock
-- target through every band on demand. Retired chevron/animation keys stay in the store for
-- data preservation; only the two native icon flags have controls of their own.
----------------------------------------------------------------------------------------------

local WINDOW_WIDTH, WINDOW_HEIGHT = 840, 560
local PREVIEW_WIDTH = 290
local ROW_HEIGHT = 26
local SETTINGS_LAYOUT = BIT.Looks.LAYOUT -- one geometry for every module's rows (Core/LookRows.lua)
local PREVIEW_LAYOUT = { label = 86, control = 146 }
local DISABLED_ALPHA = 0.35

-- The TRY IT switch: every band the rail can show, nearest first (the order the dots light).
local BAND_ORDER = { "Y10", "Y15", "Y20", "Y25", "Y30", "Y35", "MAX", "MELEE", "DEAD" }
local BAND_SWITCH_TEXT = {
    Y10 = "8-10 yd", Y15 = "10-15 yd", Y20 = "15-20 yd",
    Y25 = "20-25 yd", Y30 = "25-30 yd", Y35 = "30-35 yd",
    MAX = "35+ yd", MELEE = "MELEE", DEAD = "DEAD",
}
local previewBand = SAMPLE_BAND
local previewBar -- the mock health bar the preview rail is seated on

-- Rail style presets: shape, thickness, border, gap and length, written to this module's
-- appearance through the shared style store, so the Appearance tab and the live HUD follow at
-- once. Every gameplay setting is left alone.
local PRESETS = {
    { id = "minimal", label = "Minimal",
        values = { shape = "dots", thickness = 10, border = 0, gap = 6, length = 10 } },
    { id = "classic", label = "Classic",
        values = { shape = "segments", thickness = 8, border = 1, gap = 3, length = 14 } },
    { id = "juicy", label = "Juicy",
        values = { shape = "dots", thickness = 18, border = 3, gap = 2, length = 12 } },
}

local area -- the right-hand settings area the tabs live in
local sample -- the retained live-preview scene, built inside build()
local rows = {}
local tabs, activeTab = {}, nil

local function db() return M.settings end

local function refreshControls()
    for _, r in ipairs(rows) do if r.Refresh then r:Refresh() end end
end

-- Seat the preview rail on the mock health bar with the saved plate offset: the same "-offset"
-- sign the live anchor uses, so a negative value (above) lifts the rail off the bar.
local function seatPreviewRail()
    if not sample or not previewBar then return end
    local offset = finiteNum(tonumber(M.settings and M.settings.plateOffset), DEFAULTS.plateOffset)
    if offset < -140 then offset = -140 elseif offset > 80 then offset = 80 end
    local extraTop = sample.labelAboveHeight or 0
    sample:ClearAllPoints()
    sample:SetPoint("TOP", previewBar, "BOTTOM", 0, -offset + extraTop)
    -- Center the ensemble (the plate with the rail seated off its bar) in the scene: the paint
    -- starts at the sample's top (30 below the plate top, the bar bottom) plus the offset;
    -- 36 is the plate's height. Heights come from the render just done, never a previous.
    local scene = sample:GetParent()
    local plate = scene and scene.hunterPlate or nil
    if plate and type(plate.frame) == "table" then
        local contentH = sample:GetHeight()
        local sceneH = select(2, pcall(scene.GetHeight, scene))
        sceneH = type(sceneH) == "number" and sceneH or 228
        local above = math.max(0, -(30 + offset - extraTop))
        local below = math.max(0, 30 + offset - extraTop + contentH - 36)
        plate.frame:ClearAllPoints()
        plate.frame:SetPoint("TOP", scene, "TOP", 0, -(sceneH / 2 - 18 + (above - below) / 2))
    end
end

-- The retained preview, re-rendered from the resolved style and the TRY IT band. Pure:
-- fictitious data only, never a live probe.
local function renderPreview()
    if not sample then return end
    renderScene(sample, BIT.Style.Resolve(M.moduleName, hunterLegacy), previewBand, false)
    seatPreviewRail()
end

-- Style edits, preset clicks and settings changes all land here: the preview first, then the
-- live HUD from its cached band, then every row's own refresh.
local function refreshAll()
    renderPreview()
    core.redrawHud()
    refreshControls()
end

local plateClashLine

local function refreshPlateClash()
    if plateClashLine and BIT.Plate and type(BIT.Plate.ClashText) == "function" then
        plateClashLine:SetText(BIT.Plate.ClashText())
    end
end

local function changed()
    if hud then reanchorHunterHud() end
    refreshAll()
    refreshPlateClash()
end

local function bandIndex(name)
    for i = 1, #BAND_ORDER do
        if BAND_ORDER[i] == name then return i end
    end
end

local function bandText(name) return BIT.L(BAND_SWITCH_TEXT[name]) or name end

local function setPreviewBand(name)
    if not bandIndex(name) then return end
    previewBand = name
    renderPreview()
    refreshControls()
end

----------------------------------------------------------------------------------------------
-- Widgets (Modules/DoTInfo/Options.lua): one labelled row per setting, with a tooltip and
-- greyed-out dependents; every row refreshes itself after any change.
----------------------------------------------------------------------------------------------

local function setBackdrop(frame, shade, alpha)
    BIT.UI.Backdrop(frame, shade, alpha)
end

local function pushButton(parent, text, width, onClick)
    return BIT.UI.Button(parent, text, width, onClick)
end

local function rowOpts(opts)
    opts = opts or {}
    return { tooltip = opts.tooltip, enabledIf = opts.enabledIf, layout = opts.layout, suffix = opts.suffix,
        display = opts.display, format = opts.format, settings = db, register = function(row) rows[#rows + 1] = row end }
end

-- The check box, slider and the bare row are the shared ones (Core/LookRows.lua): every module's options look the same.
local function makeRow(parent, labelText, opts)
    return BIT.Looks.Rows.Row(parent, labelText, rowOpts(opts))
end

local function checkbox(parent, key, labelText, opts)
    return BIT.Looks.Rows.Check(parent, labelText, function()
        local v = db()[key]
        if key == "longRange" then v = v or core.getDetectedLongRange() end
        return v
    end, function(value)
        db()[key] = value
        changed()
    end, rowOpts(opts))
end

-- get/set work on any value: a saved setting or the preview's own band index.
local function sliderRow(parent, labelText, min, max, step, get, set, opts)
    return BIT.Looks.Rows.Slider(parent, labelText, min, max, step, get, set, rowOpts(opts))
end

-- opts.up: the saved value counts down (negative = above the bar); the slider shows it the other way round
-- (positive = up, like every other offset in the addon). Nothing saved changes.
local function slider(parent, key, labelText, min, max, step, opts)
    opts = opts or {}
    if opts.up then
        return sliderRow(parent, labelText, 0 - max, 0 - min, step,
            function() return 0 - (tonumber(db()[key]) or 0) end,
            function(value)
                db()[key] = 0 - value
                changed()
            end, opts)
    end
    return sliderRow(parent, labelText, min, max, step,
        function() return db()[key] end,
        function(value)
            db()[key] = value
            changed()
        end, opts)
end

local function actionRow(parent, labelText, buttonText, onClick, opts)
    opts = opts or {}
    local row = makeRow(parent, labelText, opts)
    local button = pushButton(row, type(buttonText) == "function" and buttonText() or buttonText, row.layout.control, onClick)
    button:SetPoint("LEFT", row, "LEFT", row.layout.label, 0)
    function row:Refresh()
        if type(buttonText) == "function" then button:SetText(buttonText()) end
        self:ApplyEnabled(button)
    end
    row.widget = button
    return row
end

-- A read-only row whose value text refreshes with the rest (what the client answered).
local function infoRow(parent, labelText, getValue, opts)
    opts = opts or {}
    local row = makeRow(parent, labelText, opts)
    local text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("LEFT", row, "LEFT", row.layout.label, 0)
    text:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    text:SetJustifyH("LEFT")
    function row:Refresh()
        text:SetText(getValue())
        self:ApplyEnabled(self)
    end
    return row
end

----------------------------------------------------------------------------------------------
-- Tabs (Modules/DoTInfo/Options.lua): one content area per tab, each remembering its setting
-- keys so "Reset this tab" can put them back. Every tab scrolls: the shared appearance editor
-- is taller than the area, and a scroll each keeps the left preview still.
----------------------------------------------------------------------------------------------

local resetButton, subTabs
local function selectTab(tab)
    if subTabs then subTabs:Select(tab) end
end

local function addTab(name)
    if not subTabs then
        subTabs = BIT.UI.SubTabs(area, {
            list = tabs,
            getResetButton = function() return resetButton end,
            onSelect = function(tab) activeTab = tab end,
        })
    end
    local tab = subTabs:Add(name, { raw = true })
    local inner = tab.inner
    local function place(row, key, height)
        row:SetPoint("TOPLEFT", inner, "TOPLEFT", 0, -tab.y)
        tab.y = tab.y + math.max(height or ROW_HEIGHT, type(row.GetHeight) == "function" and row:GetHeight() or 0)
        if key then tab.keys[#tab.keys + 1] = key end
        return row
    end
    function tab:checkbox(key, ...) return place(checkbox(self.inner, key, ...), key) end
    function tab:slider(key, ...) return place(slider(self.inner, key, ...), key) end
    function tab:action(...) return place(actionRow(self.inner, ...)) end
    function tab:info(...) return place(infoRow(self.inner, ...)) end
    function tab:custom(row, key, height) return place(row, key, height) end
    function tab:header(text) return self:Header(text) end
    function tab:note(text)
        local line = self.inner:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        line:SetPoint("TOPLEFT", self.inner, "TOPLEFT", 0, -self.y)
        line:SetPoint("RIGHT", self.inner, "RIGHT", -4, 0)
        line:SetJustifyH("LEFT")
        line:SetText(text)
        place(line, nil, 46)
        return line
    end
    function tab:gap(height) self:Gap(height) end
    function tab:finish() self:Finish() end
    return tab
end

local function resetTab(tab)
    if not tab then return end
    if tab.reset then
        tab.reset()
    else
        for _, key in ipairs(tab.keys) do db()[key] = DEFAULTS[key] end
    end
    changed()
end

local function applyPreset(preset)
    for key, value in pairs(preset.values) do
        if BIT.Style and BIT.Style.Set then
            BIT.Style.Set(M.moduleName, key, value)
        end
    end
    changed()
end

local function buildTabs(parent, isHunter)
    local hunterOnly = function() return isHunter end

    local display = addTab(BIT.L("Display"))
    display:header("POSITION")
    parent.lockButton = display:action("Position",
        function() return M.settings.locked and BIT.L("Unlock and move") or BIT.L("Lock position") end,
        function() setLocked(not M.settings.locked) end,
        { enabledIf = hunterOnly,
            tooltip = "Unlock and drag the rail to a screen spot of your own. It locks when you leave this page." })
    parent.resetPosition = display:action("Dragged position", BIT.L("Reset position"), function()
        resetPosition()
        refreshAll()
    end, { enabledIf = hunterOnly, tooltip = "Back to the requested centre offset." })
    parent.attach = display:checkbox("attachToPlate", "Attach to target nameplate",
        { enabledIf = hunterOnly,
            tooltip = "The rail rides above the target's nameplate, like the ResourceDing dots. "
                .. "It is hidden when that plate is not visible. Unchecked keeps the draggable screen position." })
    parent.plateOffset = display:slider("plateOffset", "Height above the bar", -140, 80, 1,
        { up = true, enabledIf = function(s) return isHunter and s.attachToPlate ~= false end,
            tooltip = "How high the rail sits above the plate's health bar. Positive is up, negative is under the bar. The same seat as the combo dots." })
    plateClashLine = display:note(BIT.L("Nameplate lanes"))
    refreshPlateClash()
    display:header("INDICATORS")
    parent.rangeText = display:checkbox("showRangeText", "Show range text",
        { tooltip = "The label above the rail (25-30 yd, MELEE, DEAD ZONE). Unchecked keeps only the coloured "
            .. "rail and the MELEE / Dead Zone icons." })
    parent.deadIcon = display:checkbox("showDeadzoneIcon", "Show Dead Zone skull (native)",
        { tooltip = "Native Blizzard raid skull for the 5-8 yd dead zone. Unchecked hides it." })
    parent.meleeIcon = display:checkbox("showMeleeIcon", "Show Melee mark (native sword)",
        { tooltip = "Native Blizzard sword glyph for melee reach. Unchecked hides it." })
    display:header("RANGE")
    parent.longRange = display:checkbox("longRange", "Extended range past 35 yd (Hawk Eye)",
        -- Once the spellbook has answered, the box shows that answer and a click could not change it.
        { enabledIf = function() return isHunter and core.getDetectedAutoMax() == nil end,
            tooltip = "Seven dots instead of six. Auto-detected from Auto Shot's reach when the spellbook "
                .. "answers; tick manually otherwise." })
    display:info("Auto Shot's reach reads", function()
        return core.getDetectedAutoMax() and string.format(BIT.L("%s yd"), tostring(core.getDetectedAutoMax()))
            or BIT.L("not answered by this client")
    end, { enabledIf = hunterOnly,
        tooltip = "Auto Shot's own maximum range, read from the spellbook. Past 35 yd the seventh dot exists." })
    display:gap()
    display:note(BIT.L("The bands are approximate item probes, never exact yards: 8-10, 10-15, 15-20, 20-25, "
        .. "25-30 and 30-35 yd. MELEE is Wing Clip's reach; the 5-8 yd dead zone sits between melee and the "
        .. "first dot. /upt hunterprobe prints what the client answers for the probes."))

    display.reset = function()
        for _, key in ipairs(display.keys) do db()[key] = DEFAULTS[key] end
        setLocked(DEFAULTS.locked)
    end

    local appearance = addTab(BIT.L("Appearance"))
    appearance.hasOwnReset = true -- BIT.UI.Appearance owns its own scope-aware reset button
    local tabCaps = { hideSample = true }
    for k, v in pairs(CAPABILITIES) do tabCaps[k] = v end
    local editor = BIT.UI.Appearance(appearance.inner, M.moduleName, tabCaps, refreshAll, hunterLegacy)
    editor:SetPoint("TOPLEFT", appearance.inner, "TOPLEFT", 0, 0)
    editor.onLayout = function()
        appearance.y = (editor:GetHeight() or 0) + 8
        appearance:finish()
    end
    appearance.y = (editor:GetHeight() or 0) + 8
    appearance.editor = editor
    appearance.reset = function()
        if BIT.Style and BIT.Style.Reset then BIT.Style.Reset(M.moduleName) end
    end
    parent.hunterEditor = editor

    for _, tab in ipairs(tabs) do tab:finish() end
end

----------------------------------------------------------------------------------------------
-- The live preview: a mock enemy nameplate under the real rail, plus the TRY IT band switch.
----------------------------------------------------------------------------------------------

local function buildLivePreview(pane)
    local SIDE = 12
    local CARD_WIDTH = PREVIEW_WIDTH - 2 * SIDE

    BIT.UI.PreviewHeader(pane, "Live preview", SIDE)

    -- The scene: a patch of dusky world behind the mock plate, so the rail reads in place.
    local scene = BIT.UI.Preview.Scene(pane, CARD_WIDTH, 228)
    scene:SetPoint("TOP", pane, "TOP", 0, -44)

    -- Mock enemy nameplate from the shared preview kit (the client's own atlases): the rail
    -- is seated above it and re-seated whenever the saved offset changes.
    local plate = BIT.UI.Preview.Nameplate(scene, { width = CARD_WIDTH - 24, health = 72 })
    plate.frame:SetPoint("BOTTOM", scene, "BOTTOM", 0, 14)
    scene.hunterPlate = plate
    previewBar = plate.bar

    -- The rail itself: the retained scene the HUD draws, re-rendered from the resolved style
    -- and the TRY IT band, seated above the mock bar exactly like the live anchor.
    sample = buildScene(scene)
    renderPreview()
    pane.hunterRail = sample

    -- TRY IT: the mock target's own band, never a saved setting.
    local tryIt = BIT.Looks.TryItHeader(pane, scene, 0, -14)
    local bandRow = sliderRow(pane, "Target band", 1, #BAND_ORDER, 1,
        function() return bandIndex(previewBand) or 1 end,
        function(value) setPreviewBand(BAND_ORDER[value]) end,
        { layout = PREVIEW_LAYOUT,
            format = function(v) return bandText(BAND_ORDER[v] or "") end,
            tooltip = "Walks the mock target through every band the rail shows: Y10 to Y35, the 35+ yd "
                .. "seventh dot, MELEE and the dead zone." })
    bandRow:SetPoint("TOPLEFT", tryIt, "BOTTOMLEFT", -6, -6)
    pane.hunterBandRow = bandRow

    -- SIMULATE: the target runs in from the far band to melee and into the dead zone.
    local savedBand
    local simulate = BIT.Looks.Simulate(pane, bandRow, {
        x = 6, y = -8, length = 9,
        text = "The target runs in through every band, from 35+ yd to melee and the dead zone.",
        start = function() savedBand = previewBand end,
        frame = function(t)
            local index = math.min(#BAND_ORDER, math.floor(t) + 1)
            -- far to near: MAX first, then Y35 down to Y10, then the dead zone and melee reach
            local walk = { "MAX", "Y35", "Y30", "Y25", "Y20", "Y15", "Y10", "DEAD", "MELEE" }
            setPreviewBand(walk[index])
        end,
        finish = function() setPreviewBand(savedBand or SAMPLE_BAND) end,
    })
    pane.hunterSimulate = simulate

    BIT.UI.PreviewHint(pane, "Drawn by the same code as the live HUD, on a mock enemy nameplate. Six dots by "
        .. "default; a seventh past 35 yd only with Hawk Eye.", SIDE)
end

local function build(parent)
    rows, tabs, activeTab = {}, {}, nil
    local _, class = UnitClass("player")
    local isHunter = class == "HUNTER"
    settings = M.settings or BIT.Settings(M.moduleName, DEFAULTS)
    parent:HookScript("OnHide", function()
        if preview then setLocked(true) end
    end)

    -- Top strip: the rail's style presets on the right, the class note on the left.
    local anchor = CreateFrame("Frame", nil, parent)
    anchor:SetSize(1, 22)
    anchor:SetPoint("TOPRIGHT", -10, -8)
    local presetLabel = parent:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    local presetButton = BIT.Looks.PresetButton(parent, PRESETS, applyPreset)
    presetButton:SetPoint("RIGHT", anchor, "LEFT", -8, 0)
    parent.hunterPresets = { presetButton }
    presetLabel:SetPoint("RIGHT", presetButton, "LEFT", -8, 0)
    presetLabel:SetText(BIT.L("Rail"))

    local note = BIT.UI.TabSummary(parent, isHunter
        and BIT.L("The rail rides above the target's nameplate while a living hostile target is selected; "
            .. "unlock to drag it to a screen spot of your own.")
        or BIT.L("The native range rail appears only on a Hunter. On another class these settings wait for the "
            .. "hunter alt; the preview and the appearance editor need no hunter and no target."), presetLabel)
    parent.hunterNote = note

    local pane = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    pane:SetPoint("TOPLEFT", 10, -(BIT.UI.TAB_TOP or 44))
    pane:SetPoint("BOTTOMLEFT", 10, 10)
    pane:SetWidth(PREVIEW_WIDTH)
    setBackdrop(pane, 0.09)
    parent.hunterPane = pane

    area = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    area:SetPoint("TOPLEFT", pane, "TOPRIGHT", 10, 0)
    area:SetPoint("BOTTOMRIGHT", -10, 10)
    setBackdrop(area, 0.09)
    parent.hunterArea = area

    local divider = area:CreateTexture(nil, "ARTWORK")
    divider:SetColorTexture(unpack(BIT.UI.COLOR.divider))
    divider:SetHeight(1)
    divider:SetPoint("TOPLEFT", 8, -34)
    divider:SetPoint("TOPRIGHT", -8, -34)

    buildLivePreview(pane)
    parent.hunterSample = sample
    buildTabs(parent, isHunter)

    resetButton = BIT.Looks.ResetButton(area, function() resetTab(activeTab) end)
    resetButton:SetPoint("BOTTOMRIGHT", -10, 10)
    parent.hunterResetTab = resetButton
    parent.hunterTabs = tabs

    core.setTabRefresh(refreshControls)
    selectTab(tabs[1])
    refreshAll()
    parent:HookScript("OnShow", refreshAll)
    if BIT.Art and type(BIT.Art.Subscribe) == "function" then
        BIT.Art.Subscribe(refreshAll)
    end
end

----------------------------------------------------------------------------------------------
-- The pure OFF-page seam: a static fictitious scene plus its pure renderer.
-- Registered above the runtime gate, so OFF settings own an editor and a sample
-- for every class with no frames, events or polling from the module itself.
----------------------------------------------------------------------------------------------

local function buildPreview(parent)
    return buildScene(parent)
end

local function previewRender(scene, style)
    if type(scene) ~= "table" then return end
    renderScene(scene, style, SAMPLE_BAND, false)
end

----------------------------------------------------------------------------------------------
BIT.RegisterTab("HunterRangeFinder", {
    defaults = DEFAULTS,
    title = "Hunter range",
    summary = "Six native dots tell a hunter the approximate range, 8-10 yd to 30-35 yd; a seventh past 35 yd with Hawk Eye.",
    width = WINDOW_WIDTH, height = WINDOW_HEIGHT,
    usesStyle = true,
    capabilities = CAPABILITIES,
    legacy = hunterLegacy,
    buildPreview = buildPreview,
    previewRender = previewRender,
    build = function(parent) build(parent) end,
})
BIT.tabWords.hunter = "HunterRangeFinder"
