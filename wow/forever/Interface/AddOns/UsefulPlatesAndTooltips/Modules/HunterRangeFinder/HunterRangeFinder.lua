-- UsefulPlatesAndTooltips module HunterRangeFinder: the hunter's approximate range in native markers.
-- Copyright (c) 2026 Ironship. GPL-3.0-or-later, see LICENSE.
--
-- The hunter's range ladder in seven stacked chevrons, fully inside UsefulPlatesAndTooltips:
--   * the settings live in one BIT.Settings("HunterRangeFinder") store, built into the module's
--     tab (/upt hunter), instead of a standalone store with a window and slash commands of its own;
--   * the module starts a HUD only for a Hunter with the module switched on; any other class (or
--     a switched-off module) creates no frames, events or polling, and the tab explains that.
-- /upt hunterprobe prints what the client answers, for diagnostics.
-- Range ladder and melee/dead-zone checks adapted from the supplied Bands.lua.
--
-- R1 (BIT Minimal): the display is a compact native segment rail or bar plus a readable
-- approximate zone label, drawn through the shared BIT.Style primitives. The retired
-- supplied artwork files stay in place untouched for packaging reconciliation and are
-- never loaded, not even optionally.
--
-- The probes are approximate, never exact yards: item probes mark the 10/15/20/25/30/35
-- yd boundaries, and the seventh slot needs the 35 yd probe to come back false while Auto
-- Shot (75) is in range. When the 35 yd probe cannot say, the rail stays at six lit slots.
-- Wing Clip (2974) measures melee (never Raptor Strike), and Auto Shot's minimum range marks
-- the dead zone (5-8 yd) between melee and the first slot.

local _, BIT = ...

local M = BIT.Module("HunterRangeFinder")

local DEFAULTS = {
    x = 0.19970703125, y = -229.9999389648438, scale = 1, opacity = 1,
    -- Retired display dimensions, kept so saved values survive: only nondefault
    -- values still map onto the shared style (the legacy fallback below).
    chevronHeight = 1, chevronWidth = 1,
    locked = true,
    attachToPlate = true, plateOffset = -52,
    longRange = false,
    -- Retired display flags, kept so saved values survive: they never restore
    -- the old artwork. A stored animation flag maps onto reducedMotion = false.
    animateDeadzone = false, animateMelee = false,
    showDeadzoneIcon = true, showMeleeIcon = true,
    -- The range label ("25-30 yd", "MELEE", "DEAD ZONE"): off keeps only the rail and the icons.
    showRangeText = true,
    smallBottomChevron = true,
}

-- R1 Hunter requested visuals (verified native Blizzard assets, no custom TGA):
--   Dead Zone skull: Interface\TargetingFrame\UI-RaidTargetingIcon_8 (Classic
--     ChatFrameConstants.lua ICON_LIST[8]/ICON_TAG_LIST skull, Gethe 8165d4).
--   Melee mark: Interface\Icons\INV_Sword_04 (public Blizzard bag/inventory
--     sword icon, used as a static melee glyph; never a RaidTarget assignment).
local DEAD_ZONE_SKULL = "Interface\\AddOns\\UsefulPlatesAndTooltips\\Modules\\DoTInfo\\Textures\\KillSkull2D"
local MELEE_ICON = "Interface\\AddOns\\UsefulPlatesAndTooltips\\Modules\\HunterRangeFinder\\Textures\\MeleeSword"
local function deadZoneTexture()
    if BIT and BIT.Art and type(BIT.Art.Texture) == "function" then
        return BIT.Art.Texture("deadZoneSkull") or DEAD_ZONE_SKULL
    end
    return DEAD_ZONE_SKULL
end
local function meleeTexture()
    if BIT and BIT.Art and type(BIT.Art.Texture) == "function" then
        return BIT.Art.Texture("meleeSword") or MELEE_ICON
    end
    return MELEE_ICON
end
-- One-time narrow shape migration version (own module key only).
local R1_SHAPE_MIGRATION_VERSION = 1

-- Requested module defaults via the frozen Core registry: round dots,
-- border0/thickness17/gap21/length12/scale0.9, inverted near-RED / far-GREEN
-- distance gradient (mid stays product yellow). Explicit global/per-module
-- RGB writes keep winning; legacy fallback holds no shape/colors so it
-- cannot override these.
if BIT.Style and BIT.Style.RegisterDefaults then
    BIT.Style.RegisterDefaults("HunterRangeFinder", {
        shape = "dots", thickness = 17, border = 0, gap = 21, length = 12, scale = 0.9,
        colors = {
            distanceNear = { 1, 0.25, 0.25, 1 },
            distanceFar = { 0.3, 1, 0.3, 1 },
        },
    })
end

-- One-time migration: a saved appearance shape "segments" from before the round dots becomes
-- "dots", every other value kept. The first load records hunterR1ShapeMigrated = 1 in the
-- module's own store whether or not there was anything to change: recording it only on a
-- change left the check armed, so the first "segments" a player chose later (the Classic
-- preset) was turned back into dots at the next reload. Only SavedVariables tables are touched.
local function migrateHunterShape()
    local own = BIT.Settings("HunterRangeFinder") -- a fresh install has nothing to change and is recorded too
    if own.hunterR1ShapeMigrated == R1_SHAPE_MIGRATION_VERSION then return end
    local saved = type(BIT.DB) == "function" and BIT.DB() or UsefulPlatesAndTooltipsDB
    local a = type(saved) == "table" and saved.appearance
    local mmods = type(a) == "table" and a.modules
    local h = type(mmods) == "table" and mmods["HunterRangeFinder"]
    if type(h) == "table" and h.shape == "segments" then h.shape = "dots" end
    own.hunterR1ShapeMigrated = R1_SHAPE_MIGRATION_VERSION
end

-- From nearest to farthest. The item ids name Bands.lua's rungs; the first field is the band.
local ladder = {
    {"Y10", 17626, 10699, 17689},
    {"Y15", 4559},
    {"Y20", 10645, 1191, 4388},
    {"Y25", 13289},
    {"Y30", 7734, 17202, 835, 2091},
    {"Y35", 18904},
}

local meleeSpell = 2974

local settings

local isSecret = BIT.IsSecret

-- Finite numbers only: NaN passes every </> comparison, so clamps alone cannot
-- catch a corrupted saved value before it reaches SetPoint/SetSize.
local function finiteNum(v, default)
    if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then return default end
    return v
end

local spellNames = {}
local function spellName(id)
    if not id then return nil end
    if spellNames[id] then return spellNames[id] end
    local name
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, id)
        if ok and not isSecret(info) and type(info) == "table" and type(info.name) == "string" then name = info.name end
        if ok and type(info) == "string" then name = info end
    end
    if not name and GetSpellInfo then
        local ok, info = pcall(GetSpellInfo, id)
        if ok then name = info end
    end
    -- A secret name is never cached, compared or printed.
    if type(name) == "string" and not isSecret(name) then spellNames[id] = name; return name end
    return nil
end

-- 0/1/false/true answered by the client; anything else (an error, a secret) is "cannot say".
local function normalize(value)
    if value == true or value == 1 then return true end
    if value == false or value == 0 then return false end
    return nil
end

----------------------------------------------------------------------------------------------
-- The range probes. Every call is guarded: errors and secret values mean "cannot say", never a
-- guess. Spells are asked by name first (the client answers for the ranked spell), then by id.
----------------------------------------------------------------------------------------------

local function safeNormalize(value)
    if isSecret(value) then return nil end
    local ok, result = pcall(normalize, value) -- instance secrets cannot be compared
    if ok then return result end
    return nil
end

local function spellInRange(id)
    if not id then return nil end
    local name = spellName(id)
    if name and IsSpellInRange then
        local ok, value = pcall(IsSpellInRange, name, "target")
        if ok then
            local result = safeNormalize(value)
            if result ~= nil then return result end
        end
    end
    if C_Spell and C_Spell.IsSpellInRange then
        local ok, value = pcall(C_Spell.IsSpellInRange, id, "target")
        if ok then return safeNormalize(value) end
    end
    return nil
end

local function itemInRange(id)
    if C_Item and C_Item.IsItemInRange then
        local ok, value = pcall(C_Item.IsItemInRange, id, "target")
        if ok then return safeNormalize(value) end
    elseif IsItemInRange then
        local ok, value = pcall(IsItemInRange, id, "target")
        if ok then return safeNormalize(value) end
    end
    return nil
end

-- One rung: true when any item reaches, false only when an item answers false, nil when none can.
local function anyInRange(rung)
    local sawFalse = false
    for i = 2, #rung do
        local value = itemInRange(rung[i])
        if value == true then return true end
        if value == false then sawFalse = true end
    end
    if sawFalse then return false end
    return nil
end

-- Hawk Eye (or any +range effect) moves Auto Shot past 35 yd and only then the
-- seventh slot exists: without it the rail is six dots, with it seven. Proven from
-- data, never guessed: Auto Shot's own maxRange via GetSpellInfo(75). The manual
-- switch covers clients where the spellbook does not answer; detection, when it
-- answers past 35, wins and also ticks the switch so the tab shows the truth.
local detectedLongRange = false
local detectedAutoMax = nil
local function detectLongRange()
    detectedLongRange, detectedAutoMax = false, nil
    if type(GetSpellInfo) ~= "function" then return end
    local ok, name, rank, icon, castTime, minRange, maxRange = pcall(GetSpellInfo, 75)
    if not ok or isSecret(maxRange) then return end
    if type(maxRange) == "number" and maxRange > 0 then
        detectedAutoMax = maxRange
        -- A conclusive answer syncs the switch both ways (taking Hawk Eye
        -- respecs it back down); silence keeps a manual tick. The tab getter
        -- shows the detected truth either way.
        local long = maxRange > 35
        detectedLongRange = long
        if settings then settings.longRange = long end
    end
end

local function effectiveSlots()
    if settings == nil then return 6 end
    if settings.longRange == true or detectedLongRange then return 7 end
    return 6
end
local function validTarget()
    local ok, valid = pcall(function()
        return UnitExists("target") and not UnitIsDeadOrGhost("target")
            and UnitCanAttack("player", "target") and true or false
    end)
    return ok and safeNormalize(valid) == true
end

-- Cheap guarded target check for driver visibility (no dead/attack probing).
local function hasTarget()
    if type(UnitExists) ~= "function" then return false end
    local ok, exists = pcall(UnitExists, "target")
    return ok and not isSecret(exists) and exists == true
end

-- "Y10".."Y35", "MAX" (the seventh slot), "MELEE", "DEAD" (the 5-8 yd dead zone),
-- "OOR" or nil (no valid target).
local function currentBand()
    if not validTarget() then return nil end
    local melee = spellInRange(meleeSpell)
    local auto
    if melee == nil then
        melee = itemInRange(16114)
    elseif melee == true then
        auto = spellInRange(75)
        if auto ~= nil then melee = auto == false end
    end
    if melee == true then return "MELEE" end
    if auto == nil then auto = spellInRange(75) end
    local thirtyFive
    local shorterFalse = true
    for i = 1, #ladder do
        local result = anyInRange(ladder[i])
        if i == #ladder then thirtyFive = result
        elseif result ~= false then shorterFalse = false end
        if result == true then
            if auto == false and i <= 3 then return "DEAD" end
            return ladder[i][1]
        end
    end
    -- Past 35 yd: the 35 yd probe answering false proves it outright, unless Auto Shot
    -- is proven out of range. When the 35 yd probe cannot say (nil) but every shorter
    -- rung answers false, the target is past 30 yd: light the seventh slot whenever Auto
    -- Shot is not proven out of range either. On clients where the Auto Shot probe itself
    -- cannot say (nil), this is the only way the top band ever lights; a proven
    -- out-of-auto target still hides as OOR below, so a truly unreachable target is
    -- never shown all-green.
    local longMode = effectiveSlots() == 7
    if longMode then
        if thirtyFive == false and auto ~= false then return "MAX" end
        if thirtyFive ~= true and auto ~= false and shorterFalse then return "MAX" end
    end
    if auto == true then return "Y35" end
    return "OOR"
end

----------------------------------------------------------------------------------------------
-- BIT Minimal R1: the native rail. Seven slots, nearest first, one per band rung;
-- the count semantics below are unchanged (Y10 lights one slot, MAX all seven).
-- Slot 3 is the 15-20 yd band in this ordering (the old top-to-bottom fifth
-- position); only it can read the 'bad' role for an extended Scatter Shot. The zone
-- label always names the approximate band; exact yards are never claimed.
----------------------------------------------------------------------------------------------

-- The live HUD is the scene frame itself (buildScene under UIParent); the driver is
-- the polling frame. Both stay nil while the module is off or the class is not Hunter.
local hud, driver
function M.OwnsNameplate(plate)
    return hud ~= nil and hud:IsShown() and hud:GetParent() == plate
end

local band = nil
-- Last rendered state: the poll skips a full relayout when nothing changed.
-- Style edits re-render directly through Subscribe/refreshAll, never the poll.
local lastRenderedBand, lastRenderedScatter, lastRenderedScatterRange = nil, nil, nil
local targetSelectionChanged = true
local acquiringTarget, acquisitionTime, acquisitionBand, acquisitionSamples = false, 0, nil, 0
local preview = false
local elapsed = 0
local scatterRed, scatterExtendedObserved = false, false

local SLOT_COUNT = 7
local SAMPLE_BAND = "Y30" -- the settings sample: five of seven


local SCATTER_SLOT = 3 -- 15-20 yd in the new nearest-first ordering

-- Forward: the Scatter Shot probe below; renderScene only calls it, never reads a unit.
local scatterShotRange

local BAND_LABEL = {
    Y10 = "8-10 yd", Y15 = "10-15 yd", Y20 = "15-20 yd",
    Y25 = "20-25 yd", Y30 = "25-30 yd", Y35 = "30-35 yd",
    MAX = "35+ yd", PREVIEW = "Preview",
    MELEE = "MELEE", DEAD = "DEAD ZONE",
}

local SLOT_ROLE = {
    "distanceNear", "distanceNear", "distanceMid", "distanceMid",
    "distanceMid", "distanceFar", "distanceFar",
}

local countByBand = {
    MELEE = 0, DEAD = 0, Y10 = 1, Y15 = 2,
    Y20 = 3, Y25 = 4, Y30 = 5,
    Y35 = 6, MAX = 7, PREVIEW = 7,
}

local function slotRole(i, scatter)
    if scatter and i == SCATTER_SLOT then return "bad" end
    return SLOT_ROLE[i]
end

local function zoneRole(band)
    if band == "Y10" or band == "Y15" then return "distanceNear" end
    if band == "Y20" or band == "Y25" or band == "Y30" then return "distanceMid" end
    if band == "Y35" or band == "MAX" or band == "PREVIEW" then return "distanceFar" end
    if band == "MELEE" then return "good" end
    if band == "DEAD" then return "bad" end
    return "text"
end

-- One retained scene: a frame owning a seven-slot rail (seven one-marker
-- containers, so every slot keeps its own semantic role), a two-marker bar for
-- the bar shape, the approximate zone label, and two native status icons
-- (Dead Zone skull + melee sword, both shown only for MELEE/DEAD, never a
-- RaidTarget assignment). Only native primitives are used.
-- Pure construction: no gameplay reads, no events, no timers, no sounds.
-- Hoisted gradient stops: no per-slot tables on the render path.

-- Nameplate anchor (ResourceDing pattern): the rail rides above the target's
-- own plate, where the eyes already are, instead of a fixed screen spot.
-- Forbidden plates are never touched; without a plate the saved screen
-- position is used only when the attachment option is off.
local function hunterTargetPlate()
    if type(UnitExists) ~= "function" then return nil end
    local ok, exists = pcall(UnitExists, "target")
    if not ok or exists ~= true then return nil end
    if type(C_NamePlate) ~= "table" or type(C_NamePlate.GetNamePlateForUnit) ~= "function" then return nil end
    local okPlate, plate = pcall(C_NamePlate.GetNamePlateForUnit, "target")
    if not okPlate or type(plate) ~= "table" then return nil end
    -- The forbidden check itself can throw on a forbidden frame: probe everything.
    local okF, forbidden = pcall(function() return plate.IsForbidden and plate:IsForbidden() end)
    if not okF or forbidden or isSecret(forbidden) then return nil end
    return plate
end

local function hunterHealthBarOf(plate)
    local bar = BIT.Plate.HealthBar(plate)
    return type(bar) == "table" and bar or nil
end

-- Last anchor seat: SetParent/SetPoint only move on change, never every poll.
local reanchorKey, reanchorOffset, reanchorExtra = nil, nil, nil

local function reanchorHunterHud()
    if not hud or not settings then return end
    local function screenFallback()
        if reanchorKey ~= "screen" then
            if hud:GetParent() ~= UIParent then hud:SetParent(UIParent) end
            hud:ClearAllPoints()
            hud:SetPoint("CENTER", UIParent, "CENTER", finiteNum(settings.x, DEFAULTS.x), finiteNum(settings.y, DEFAULTS.y))
            reanchorKey, reanchorOffset, reanchorExtra = "screen", nil, nil
        end
        return true
    end
    local function noPlate()
        if reanchorKey ~= "unseated" then
            if hud:GetParent() ~= UIParent then hud:SetParent(UIParent) end
            hud:ClearAllPoints()
            reanchorKey, reanchorOffset, reanchorExtra = "unseated", nil, nil
        end
        return false
    end
    if preview or settings.attachToPlate ~= true then
        return screenFallback()
    end
    local plate = hunterTargetPlate()
    if not plate then return noPlate() end
    local offset = finiteNum(tonumber(settings.plateOffset), DEFAULTS.plateOffset)
    if offset < -140 then offset = -140 elseif offset > 80 then offset = 80 end
    local bar = hunterHealthBarOf(plate)
    if not bar then return noPlate() end
    local extraTop = hud.labelAboveHeight or 0
    if reanchorKey ~= bar or reanchorOffset ~= offset or reanchorExtra ~= extraTop then
        if hud:GetParent() ~= plate then hud:SetParent(plate) end
        hud:ClearAllPoints()
        hud:SetPoint("TOP", bar, "BOTTOM", 0, -offset + extraTop)
        reanchorKey, reanchorOffset, reanchorExtra = bar, offset, extraTop
    end
    return true
end

local function hideUnseatedHud()
    hud:Hide()
    lastRenderedBand, lastRenderedScatter, lastRenderedScatterRange = nil, nil, nil
end

local function buildScene(parent)
    local frame = CreateFrame("Frame", nil, parent)
    local rail = CreateFrame("Frame", nil, frame)
    rail:SetPoint("TOP", frame, "TOP", 0, 0)
    frame.rail = rail
    local slots = {}
    for i = 1, SLOT_COUNT do
        slots[i] = BIT.Style.CreateMarkers(rail, 1)
    end
    frame.slots = slots
    local bar = BIT.Style.CreateMarkers(frame, 2)
    bar:SetPoint("TOP", frame, "TOP", 0, 0)
    frame.bar = bar
    local zone = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    zone:SetPoint("TOP", rail, "BOTTOM", 0, -4)
    zone:SetJustifyH("CENTER")
    frame.zone = zone
    -- Status icons: style-aware textures (2D / Pixel Art / Classic), no unit/spell/game probes.
    local deadIcon = frame:CreateTexture(nil, "OVERLAY")
    deadIcon:SetTexture(deadZoneTexture())
    deadIcon:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    deadIcon:SetSize(24, 24)
    if deadIcon.SetVertexColor then deadIcon:SetVertexColor(1, 1, 1, 1) end
    deadIcon:Hide()
    frame.deadIcon = deadIcon
    local meleeIcon = frame:CreateTexture(nil, "OVERLAY")
    meleeIcon:SetTexture(meleeTexture())
    meleeIcon:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    meleeIcon:SetSize(24, 24)
    if meleeIcon.SetVertexColor then meleeIcon:SetVertexColor(1, 1, 1, 1) end
    meleeIcon:Hide()
    frame.meleeIcon = meleeIcon
    frame:SetSize(238, 64)
    return frame
end

-- Guarded icon alpha: opacity 0 must make icons transparent too. Prefers
-- SetAlpha, falls back to white vertex alpha; missing API never errors.
local function setIconAlpha(icon, alpha)
    if not icon then return end
    if type(icon.SetAlpha) == "function" then
        pcall(icon.SetAlpha, icon, alpha)
    end
    if type(icon.SetVertexColor) == "function" then
        pcall(icon.SetVertexColor, icon, 1, 1, 1, alpha)
    end
end

-- Pure render of a retained scene from a resolved style, a measured band and the
-- Scatter Shot flag. No unit, range, gear, class or GUID reads here, except the
-- narrow Y25 Scatter re-check callers already pass through updateScatterFlag;
-- callers pass plain values only. Frames are never rebuilt: the same slots are
-- re-anchored and re-painted, the bar re-filled, the label re-set, icons
-- shown/hidden. Static by design: no shake, no pulse, no animation state;
-- reducedMotion changes nothing.
local function renderScene(frame, style, bandName, scatter)
    if type(frame) ~= "table" then return end
    local show = bandName ~= nil and bandName ~= "OOR"
    if not show then
        frame:Hide()
        if frame.deadIcon then frame.deadIcon:Hide() end
        if frame.meleeIcon then frame.meleeIcon:Hide() end
        return
    end
    frame:Show()
    local active = countByBand[bandName] or 0
    if bandName == "Y25" and scatter and scatterShotRange() == true then
        -- Within the 20-25 yd item rung, keep the marked slot on top until Scatter
        -- Shot itself falls out of range (approximately 21 yd).
        active = SCATTER_SLOT
    end
    local close = bandName == "MELEE" or bandName == "DEAD"
    -- Icon visibility: ONLY MELEE/DEAD, honouring the saved toggles. Band
    -- transitions hide the stale icon; Y/MAX/PREVIEW hide both.
    local showDead = bandName == "DEAD" and settings ~= nil and settings.showDeadzoneIcon ~= false
        or (bandName == "DEAD" and settings == nil)
    local showMelee = bandName == "MELEE" and settings ~= nil and settings.showMeleeIcon ~= false
        or (bandName == "MELEE" and settings == nil)
    -- OFF/pure sample has no settings table yet: show the icon for the band.
    if settings == nil then
        showDead = bandName == "DEAD"
        showMelee = bandName == "MELEE"
    end
    local iconSize = math.max(16, 24 * (style.scale or 1))
    if frame.deadIcon then
        if showDead then
            frame.deadIcon:SetTexture(deadZoneTexture())
            frame.deadIcon:Show()
            frame.deadIcon:SetSize(iconSize, iconSize)
            frame.deadIcon:ClearAllPoints()
            frame.deadIcon:SetPoint("LEFT", frame, "LEFT", 0, 0)
        else
            frame.deadIcon:Hide()
        end
        setIconAlpha(frame.deadIcon, style.opacity or 1)
    end
    if frame.meleeIcon then
        if showMelee then
            frame.meleeIcon:SetTexture(meleeTexture())
            frame.meleeIcon:Show()
            frame.meleeIcon:SetSize(iconSize, iconSize)
            frame.meleeIcon:ClearAllPoints()
            frame.meleeIcon:SetPoint("LEFT", frame, "LEFT", 0, 0)
        else
            frame.meleeIcon:Hide()
        end
        setIconAlpha(frame.meleeIcon, style.opacity or 1)
    end
    if style.shape == "bar" and not close then
        frame.rail:SetShown(false)
        for i = 1, SLOT_COUNT do frame.slots[i]:SetShown(false) end
        frame.bar:SetShown(true)
        BIT.Style.RenderMarkers(frame.bar, style, active, effectiveSlots(), zoneRole(bandName))
    else
        frame.bar:SetShown(false)
        if close then
            -- MELEE and the dead zone read as role-colored text + native icon;
            -- the rail parks dimmed, so the hidden slots never keep a stale
            -- lit state across transitions.
            for i = 1, SLOT_COUNT do
                local slot = frame.slots[i]
                slot:ClearAllPoints()
                slot:SetPoint("TOPLEFT", frame.rail, "TOPLEFT", 0, 0)
                BIT.Style.RenderMarkers(slot, style, 0, 1, slotRole(i, scatter))
            end
            frame.rail:SetShown(false)
        elseif style.shape == "dots" then
            -- Round dots: layout from REAL painted extents (holder outer =
            -- thick + 2*border, step = outer + gap), matching Core.RenderMarkers
            -- painted bounds, so thickness12/border8/gap7 cannot overlap.
            frame.rail:SetShown(true)
            local thick = math.max(1, style.thickness * style.scale)
            local gap = math.max(0, style.gap * style.scale)
            local borderPx = math.max(0, (style.border or 0) * style.scale)
            local outer = thick + 2 * borderPx
            local step = outer + gap
            local dotTotal = effectiveSlots()
            for i = 1, SLOT_COUNT do
                local slot = frame.slots[i]
                if i <= dotTotal then
                    slot:SetShown(true)
                    slot:ClearAllPoints()
                    slot:SetPoint("TOPLEFT", frame.rail, "TOPLEFT", (i - 1) * step, 0)
                    BIT.Style.RenderMarkers(slot, style, i <= active and 1 or 0, 1, slotRole(i, scatter))
                else
                    slot:SetShown(false)
                end
            end
            frame.rail:SetSize(dotTotal * step - gap, outer)
        else
            frame.rail:SetShown(true)
            local thick = math.max(1, style.thickness * style.scale)
            local gap = math.max(0, style.gap * style.scale)
            local len = math.max(1, style.length * style.scale)
            local step = len + gap
            local segTotal = effectiveSlots()
            for i = 1, SLOT_COUNT do
                local slot = frame.slots[i]
                if i <= segTotal then
                    slot:SetShown(true)
                    slot:ClearAllPoints()
                    slot:SetPoint("TOPLEFT", frame.rail, "TOPLEFT", (i - 1) * step, 0)
                    BIT.Style.RenderMarkers(slot, style, i <= active and 1 or 0, 1, slotRole(i, scatter))
                else
                    slot:SetShown(false)
                end
            end
            frame.rail:SetSize(segTotal * step - gap, thick)
        end
    end
    -- Range text off: the rail (and the MELEE/DEAD icons) stay, the label is empty and takes no room.
    local showText = settings == nil or settings.showRangeText ~= false
    frame.zone:SetText(showText and BIT.L(BAND_LABEL[bandName]) or "")
    -- Role-colored label for the close bands (MELEE good, DEAD bad), plain
    -- text for distance bands so the rail gradient stays the signal.
    local labelRole = "text"
    if bandName == "MELEE" then labelRole = "good"
    elseif bandName == "DEAD" then labelRole = "bad" end
    BIT.Style.ApplyText(frame.zone, style, labelRole)
    -- Size the frame to its paint so icon/text and rail/text share the same centre.
    local labelW, labelH = 0, 0
    if showText then labelW, labelH = frame.zone:GetStringWidth(), frame.zone:GetStringHeight() end
    frame.zone:ClearAllPoints()
    if close then
        frame.labelAboveHeight = 0
        if showDead or showMelee then
            frame.zone:SetPoint("LEFT", (showDead and frame.deadIcon or frame.meleeIcon), "RIGHT", 6, 0)
            if showText then
                frame:SetSize(iconSize + 6 + labelW, math.max(iconSize, labelH))
            else
                frame:SetSize(iconSize, iconSize)
            end
        else
            frame.zone:SetPoint("TOP", frame, "TOP", 0, 0)
            frame:SetSize(math.max(1, labelW), math.max(1, labelH))
        end
    else
        local markers = style.shape == "bar" and frame.bar or frame.rail
        local markersW, markersH = markers:GetWidth(), markers:GetHeight()
        markers:ClearAllPoints()
        markers:SetPoint("BOTTOM", frame, "BOTTOM", 0, 0)
        if showText then
            local gapY = 3
            frame.labelAboveHeight = labelH + gapY
            frame.zone:SetPoint("BOTTOM", markers, "TOP", 0, gapY)
            frame:SetSize(math.max(markersW, labelW), markersH + gapY + labelH)
        else
            frame.labelAboveHeight = 0
            frame.zone:SetPoint("BOTTOM", markers, "TOP", 0, 0)
            frame:SetSize(markersW, markersH)
        end
    end
end

----------------------------------------------------------------------------------------------
-- The shared contract: capabilities and the read-only legacy fallback. Registered
-- below, before any runtime gate, so the settings own an editor and a static sample
-- for every class while the module is off.
----------------------------------------------------------------------------------------------

local CAPABILITIES = {
    roles = { "distanceNear", "distanceMid", "distanceFar", "good", "bad", "unknown", "muted", "text" },
    shapes = { "segments", "bar", "dots" },
    font = true, geometry = true, border = true, scale = true, opacity = true,
    width = 470, -- fits inside the right ScrollColumn without clipping under the scrollbar
}

-- Old visual values that still mean something, mapped onto the shared style and
-- only when they differ from the old defaults. Read-only: the module store is
-- never created or written here (no BIT.Settings), anchors and gameplay keys are
-- never style, and the retired display flags map to nothing visual.
local function hunterLegacy()
    local legacy = {}
    local saved = type(BIT.DB) == "function" and BIT.DB() or UsefulPlatesAndTooltipsDB
    local mods = type(saved) == "table" and saved.modules
    local s = type(mods) == "table" and mods[M.moduleName]
    if type(s) ~= "table" then return legacy end
    if type(s.scale) == "number" and s.scale ~= 1 then legacy.scale = s.scale end
    if type(s.opacity) == "number" and s.opacity ~= 1 then legacy.opacity = s.opacity end
    if type(s.chevronWidth) == "number" and s.chevronWidth ~= 1 then
        legacy.length = 14 * s.chevronWidth
    end
    if type(s.chevronHeight) == "number" and s.chevronHeight ~= 1 then
        legacy.thickness = 4 * s.chevronHeight
    end
    if s.animateDeadzone == true or s.animateMelee == true then
        legacy.reducedMotion = false
    end
    return legacy
end

-- Scatter Shot (19503): a learned spell with a base maximum of 15 yd leaves the 15-20 yd chevron
-- yellow. When its range reaches beyond 15 yd (talents, roughly 21 yd), the chevron turns red:
-- either the client says its maximum exceeds 15, or it is observed in range past the 15 yd rung.
local SCATTER_SHOT = 19503
local function scatterShotKnown()
    local known = false
    if IsPlayerSpell then
        local ok, value = pcall(IsPlayerSpell, SCATTER_SHOT)
        known = ok and safeNormalize(value) == true
    end
    if not known and IsSpellKnown then
        local ok, value = pcall(IsSpellKnown, SCATTER_SHOT)
        known = ok and safeNormalize(value) == true
    end
    return known
end

scatterShotRange = function()
    if not scatterShotKnown() then return nil end
    return spellInRange(SCATTER_SHOT)
end

local scatterMaxRange = nil
local function scatterShotMaximum()
    if scatterMaxRange then return scatterMaxRange end
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, SCATTER_SHOT)
        if ok and not isSecret(info) and type(info) == "table" and not isSecret(info.maxRange) and type(info.maxRange) == "number"
            and info.maxRange > 0 then
            scatterMaxRange = info.maxRange
            return scatterMaxRange
        end
    end
    if GetSpellInfo then
        local ok, maximum = pcall(function()
            return select(6, GetSpellInfo(SCATTER_SHOT))
        end)
        if ok and not isSecret(maximum) and type(maximum) == "number" and maximum > 0 then
            scatterMaxRange = maximum
            return scatterMaxRange
        end
    end
    return nil
end

-- Measurement only: recompute whether the 15-20 yd slot reads the 'bad' role.
-- Live reach past the 15 yd item rung takes precedence over a base maxRange that
-- a talent may not update on this client. No frames are touched here.
local function updateScatterFlag(cur)
    if not scatterShotKnown() then
        scatterExtendedObserved, scatterRed = false, false
        return false
    end
    if (cur == "Y20" or cur == "Y25") and anyInRange(ladder[2]) == false
        and scatterShotRange() == true then
        scatterExtendedObserved = true
    end
    local maximum = scatterShotMaximum()
    scatterRed = scatterExtendedObserved or (maximum ~= nil and maximum > 15)
    return scatterRed and true or false
end

-- The poll: measure the band, confirm a fresh target, render the retained scene.
-- Static by design: repeated polls with unchanged answers render identically.
-- PLAYER_TARGET_CHANGED already identifies a new target; GUID values may be secret
-- inside instances and cannot be compared by addons (none is read here).
local function updateDisplay(_, dt)
    if not hud then return end
    if acquiringTarget then acquisitionTime = acquisitionTime + dt end
    elapsed = elapsed + dt
    if elapsed < 0.1 then return end
    elapsed = 0
    local targetChanged = targetSelectionChanged
    targetSelectionChanged = false
    if targetChanged and not preview then
        acquiringTarget, acquisitionTime = true, 0
        acquisitionBand, acquisitionSamples = nil, 0
        band = nil
        -- Hiding clears the drawn-band cache, so the next reading of the same band shows again.
        lastRenderedBand, lastRenderedScatter = nil, nil
        hud:Hide()
    end
    local measuredBand = preview and "PREVIEW" or currentBand()
    if acquiringTarget and not preview then
        -- Newly selected targets can briefly return stale spell/item ranges. Confirm the
        -- first reading on the next poll (about 0.1 seconds), so a previous target's stale
        -- answer can never show for the new one.
        if measuredBand == acquisitionBand and measuredBand ~= "OOR" then
            acquisitionSamples = acquisitionSamples + 1
        else
            acquisitionBand, acquisitionSamples = measuredBand, 1
        end
        if not measuredBand or measuredBand == "OOR"
            or acquisitionTime < 0.08 or acquisitionSamples < 2 then
            lastRenderedBand, lastRenderedScatter = nil, nil
            hud:Hide()
            return
        end
        acquiringTarget = false
    end
    band = measuredBand
    if band == nil or band == "OOR" then
        lastRenderedBand, lastRenderedScatter = nil, nil
        hud:Hide()
        return
    end
    local scatter = updateScatterFlag(band)
    if not reanchorHunterHud() then
        hideUnseatedHud()
        return
    end
    local scatterRange = band == "Y25" and scatter and scatterShotRange() == true
    if band == lastRenderedBand and scatter == lastRenderedScatter
        and scatterRange == lastRenderedScatterRange then return end
    lastRenderedBand, lastRenderedScatter, lastRenderedScatterRange = band, scatter, scatterRange
    local prevExtra = hud.labelAboveHeight or 0
    renderScene(hud, BIT.Style.Resolve(M.moduleName, hunterLegacy), band, scatter)
    if (hud.labelAboveHeight or 0) ~= prevExtra then reanchorHunterHud() end
end

-- The anchor: the ordinary saved offset from the screen centre. Frame scale and
-- alpha are owned by the resolved style now (geometry, marker and label alpha),
-- so the saved scale/opacity values survive as data and as the legacy fallback
-- without being applied twice.
local function position()
    if not hud then return end
    hud:ClearAllPoints()
    hud:SetPoint("CENTER", UIParent, "CENTER", settings.x, settings.y)
end

-- Exact saved-position reset: restores the requested centre offset
-- (x=0.19970703125, y=-229.9999389648438) and re-anchors the live HUD.
-- Only the two coordinates change; scale/lock/appearance stay.
local function resetPosition()
    if not settings then return end
    settings.x, settings.y = DEFAULTS.x, DEFAULTS.y
    -- Forget the current anchor so an attached rail is re-seated by the attach setting, not left on the screen spot.
    reanchorKey, reanchorOffset, reanchorExtra = nil, nil, nil
    if hud then
        position()
        if not reanchorHunterHud() then hideUnseatedHud() end
    end
end
M.ResetPosition = resetPosition

local function setPreview(value)
    preview = value and true or false
    if not hud then return end
    hud:EnableMouse(preview)
    -- Poll only while a target exists or the preview is being dragged.
    driver:SetShown(preview or hasTarget())
    if preview then
        renderScene(hud, BIT.Style.Resolve(M.moduleName, hunterLegacy), "PREVIEW", false)
        reanchorHunterHud()
        hud:Show()
    else
        band = nil
        lastRenderedBand, lastRenderedScatter, lastRenderedScatterRange = nil, nil, nil
        hud:Hide()
    end
end

local tabRefresh

local function setLocked(locked)
    settings.locked = locked and true or false
    setPreview(not settings.locked)
    if tabRefresh then tabRefresh() end
end

local function start()
    hud = buildScene(UIParent)
    hud:SetFrameStrata("MEDIUM")
    hud:SetClampedToScreen(true)
    hud:EnableMouse(false)
    hud:SetMovable(true)
    hud:RegisterForDrag("LeftButton")
    hud:Hide()
    hud:SetScript("OnDragStart", function(self)
        if preview then self:StartMoving() end
    end)
    hud:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        -- The client's answers are guarded: without real numbers nothing is saved, and the
        -- ordinary offset (not a scaled-in screen position) is what the next position() uses.
        -- Both axes are saved: at unequal effective scales x and y scale independently.
        -- The whole geometry read is probed, never assumed: a client without these
        -- methods (or without numbers) keeps its anchor instead of erroring.
        local ok, x, y, ux, uy, effective, parentScale = pcall(function()
            local cx, cy = self:GetCenter()
            local px, py = UIParent:GetCenter()
            return cx, cy, px, py, self:GetEffectiveScale(), UIParent:GetEffectiveScale()
        end)
        if ok and type(x) == "number" and type(y) == "number" and type(ux) == "number"
            and type(uy) == "number" and type(effective) == "number"
            and type(parentScale) == "number" and parentScale > 0 then
            local scale = effective / parentScale
            settings.x, settings.y = (x * scale) - ux, (y * scale) - uy
        end
        position()
    end)

    driver = CreateFrame("Frame")
    driver:Hide()
    driver:SetScript("OnUpdate", updateDisplay)
    driver:RegisterEvent("PLAYER_TARGET_CHANGED")
    driver:RegisterEvent("NAME_PLATE_UNIT_ADDED")
    driver:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
    driver:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_TARGET_CHANGED" then
            -- Hide the previous target immediately, before the next range poll. The drawn-band
            -- cache clears here, not only in the non-preview branch of updateDisplay: in the
            -- settings preview the band is the constant "PREVIEW", and without this the rail
            -- would stay hidden after a target change (the same clear the unlock path does).
            hud:Hide()
            lastRenderedBand, lastRenderedScatter, lastRenderedScatterRange = nil, nil, nil
            targetSelectionChanged = true
            acquiringTarget, acquisitionTime = true, 0
            acquisitionBand, acquisitionSamples = nil, 0
            band = nil
            elapsed = 0.1
            driver:SetShown(preview or hasTarget())
        elseif band and band ~= "OOR" and not preview then
            -- Plates recycle between units: re-seat the rail on the new plate.
            if not reanchorHunterHud() then hideUnseatedHud() end
        end
    end)

    position()
    settings.locked = true
    setPreview(false)
    -- Live style subscription: appearance edits re-render the real HUD even
    -- while the settings tab is closed. Pure re-render of the retained scene
    -- from the cached band (no new unit/target reads beyond the Y25
    -- Scatter re-check the poll already performs).
    if BIT.Style and BIT.Style.Subscribe then
        pcall(BIT.Style.Subscribe, M.moduleName, function()
            if hud and band and band ~= "OOR" and reanchorHunterHud() then
                local prevExtra = hud.labelAboveHeight or 0
                local ok = pcall(renderScene, hud,
                    BIT.Style.Resolve(M.moduleName, hunterLegacy), band, scatterRed)
                if ok and (hud.labelAboveHeight or 0) ~= prevExtra then reanchorHunterHud() end
            elseif hud and preview then
                pcall(renderScene, hud,
                    BIT.Style.Resolve(M.moduleName, hunterLegacy), "PREVIEW", false)
            end
        end)
    end
    if BIT.Art and type(BIT.Art.Subscribe) == "function" then
        BIT.Art.Subscribe(function()
            if hud and band and band ~= "OOR" and reanchorHunterHud() then
                local prevExtra = hud.labelAboveHeight or 0
                local ok = pcall(renderScene, hud, BIT.Style.Resolve(M.moduleName, hunterLegacy), band, scatterRed)
                if ok and (hud.labelAboveHeight or 0) ~= prevExtra then reanchorHunterHud() end
            elseif hud and preview then
                pcall(renderScene, hud, BIT.Style.Resolve(M.moduleName, hunterLegacy), "PREVIEW", false)
            end
        end)
    end
    if C_Item and C_Item.RequestLoadItemDataByID then
        pcall(C_Item.RequestLoadItemDataByID, 16114)
        for _, rung in ipairs(ladder) do
            for j = 2, #rung do pcall(C_Item.RequestLoadItemDataByID, rung[j]) end
        end
    end
end

-- Start: the module's own switch (the tab's Enable box), the class, and the settings
----------------------------------------------------------------------------------------------

local function clamp(value, default, lo, hi)
    if type(value) ~= "number" then return default end
    return math.max(lo, math.min(hi, value))
end

local function prepareHunterSettings()
  local saved = type(BIT.DB) == "function" and BIT.DB() or UsefulPlatesAndTooltipsDB
  local rawMods = type(saved) == "table" and saved.modules
  local rawHunter = type(rawMods) == "table" and rawMods["HunterRangeFinder"]
  local hadOldOffset = type(rawHunter) == "table" and type(rawHunter.plateOffset) == "number"
    and finiteNum(rawHunter.plateOffset, nil) ~= nil
    and rawHunter.plateScheme ~= 2
  settings = BIT.Settings("HunterRangeFinder", DEFAULTS)
    M.settings = settings
  M.settings = settings
  if hadOldOffset then settings.plateOffset = -(tonumber(settings.plateOffset) or 0) end
  settings.plateScheme = 2
  settings.plateOffset = finiteNum(tonumber(settings.plateOffset), DEFAULTS.plateOffset)
  if settings.plateOffset < -140 then settings.plateOffset = -140
  elseif settings.plateOffset > 80 then settings.plateOffset = 80 end
  settings.scale = clamp(settings.scale, DEFAULTS.scale, 0.5, 3)
  settings.opacity = clamp(settings.opacity, DEFAULTS.opacity, 0.1, 1)
  settings.chevronHeight = clamp(settings.chevronHeight, DEFAULTS.chevronHeight, 0.5, 1.5)
  settings.chevronWidth = clamp(settings.chevronWidth, DEFAULTS.chevronWidth, 0.5, 1.5)
  settings.x = finiteNum(settings.x, DEFAULTS.x)
  settings.y = finiteNum(settings.y, DEFAULTS.y)
end
if BIT.RegisterWaker then BIT.RegisterWaker("HunterRangeFinder", prepareHunterSettings) end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("SPELLS_CHANGED")
loader:SetScript("OnEvent", function(self, event, name)
    if event == "SPELLS_CHANGED" then
        wipe(spellNames)
        scatterMaxRange, scatterExtendedObserved, scatterRed = nil, false, false
        detectLongRange()
        lastRenderedBand, lastRenderedScatter, lastRenderedScatterRange = nil, nil, nil
        return
    end
    if name ~= BIT.name then return end
    self:UnregisterEvent("ADDON_LOADED")
    -- Narrow one-time appearance migration runs before any gate, OFF-safe:
    -- no frames, units, timers or sounds here.
    pcall(migrateHunterShape)
    if not BIT.ShouldRun("HunterRangeFinder") then
        -- Switched off in /upt: no frames, no events, nothing polled.
        self:UnregisterEvent("SPELLS_CHANGED")
        return
    end
    prepareHunterSettings()
    detectLongRange()
    local _, class = UnitClass("player")
    if class == "HUNTER" then
        start()
    else
        -- The rail is a hunter's; any other class gets no display and no events.
        self:UnregisterEvent("SPELLS_CHANGED")
    end
end)

----------------------------------------------------------------------------------------------
-- The probe: what the client answers, in one line. Secrets are named, never stringified.
-- The raw answers are read here (not the normalized ones), so the readout shows exactly what
-- the client returned: nil, true/false, an ordinary number, or "secret".
----------------------------------------------------------------------------------------------

local function rawSpellInRange(id)
    if not id then return nil end
    local name = spellName(id)
    if name and IsSpellInRange then
        local ok, value = pcall(IsSpellInRange, name, "target")
        if ok and value ~= nil and not isSecret(value) then return value end
    end
    if C_Spell and C_Spell.IsSpellInRange then
        local ok, value = pcall(C_Spell.IsSpellInRange, id, "target")
        if ok then return value end
    end
    return nil
end

local function rawItemInRange(id)
    if C_Item and C_Item.IsItemInRange then
        local ok, value = pcall(C_Item.IsItemInRange, id, "target")
        if ok then return value end
    elseif IsItemInRange then
        local ok, value = pcall(IsItemInRange, id, "target")
        if ok then return value end
    end
    return nil
end

local function probeValue(value)
    if isSecret(value) then return "secret" end
    if value == nil then return "nil" end
    if type(value) == "boolean" or type(value) == "number" then return tostring(value) end
    return "unknown"
end

function M.Probe()
    local message = "35 yd item 18904=" .. probeValue(rawItemInRange(18904))
        .. ", Auto Shot=" .. probeValue(rawSpellInRange(75))
        .. ", AutoMax=" .. tostring(detectedAutoMax or "unknown")
        .. ", Scatter Shot=" .. probeValue(rawSpellInRange(SCATTER_SHOT))
        .. ", band=" .. tostring(currentBand() or "none")
    BIT.Say(message)
    return message
end
BIT.RegisterCommand("hunterprobe", function() M.Probe() end)

-- Shared internal table for Modules/HunterRangeFinder/Options.lua.
M._core = {
    CAPABILITIES = CAPABILITIES, DEFAULTS = DEFAULTS, SAMPLE_BAND = SAMPLE_BAND,
    buildScene = buildScene, finiteNum = finiteNum,
    hunterLegacy = hunterLegacy, renderScene = renderScene, resetPosition = resetPosition,
    setLocked = setLocked,
    getDetectedAutoMax = function() return detectedAutoMax end,
    getDetectedLongRange = function() return detectedLongRange end,
    setTabRefresh = function(fn) tabRefresh = fn end,
    redrawHud = function()
        if not hud then return end
        local style = BIT.Style.Resolve(M.moduleName, hunterLegacy)
        local b = preview and "PREVIEW" or band
        if b and b ~= "OOR" then
            if reanchorHunterHud() then
                local prevExtra = hud.labelAboveHeight or 0
                renderScene(hud, style, b, scatterRed)
                if (hud.labelAboveHeight or 0) ~= prevExtra then reanchorHunterHud() end
            else
                hideUnseatedHud()
            end
        end
    end,
}
