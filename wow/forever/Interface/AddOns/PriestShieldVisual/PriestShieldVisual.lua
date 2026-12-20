local _, playerClass = UnitClass("player")
if playerClass ~= "PRIEST" then return end

local ADDON_NAME = ...
local DB_NAME = ADDON_NAME .. "DB"
local db
local PWS_BASE_ABSORB = {
    [17] = 48, [592] = 92, [600] = 162, [3747] = 233,
    [6065] = 303, [6066] = 381, [10898] = 499, [10899] = 608,
    [10900] = 769, [10901] = 950,
}
local SEGMENT_COUNT = 20
local PWS_DURATION = 30
local WEAKENED_SOUL_SPELL_ID = 6788
local WEAKENED_SOUL_DURATION = 15
local castTimers = {}
local CURVE_LINE_STEPS = 192
local CURVE_TIP_FADE_SECTIONS = 1 -- A narrow antialiased edge, rather than a soft trailing tip.
local WEAKENED_SOUL_COLOR = { 190 / 255, 89 / 255, 68 / 255 } -- Fixed #be5944.
local BASE_WIDTH = 28
local BASE_HEIGHT = 11.25
local SEGMENT_SPACING = 9
local BASE_RADIUS = 8
local STACK_HEIGHT = 190
local SEGMENT_TILT_STRENGTH = 0.75
local MAX_SEGMENT_TILT = math.pi / 9 -- 20 degrees
local WEAKENED_SOUL_OFFSET = BASE_WIDTH / 2 + 6
local WEAKENED_SOUL_THICKNESS = 4
local WEAKENED_SOUL_FEATHER = 1
local INTRO_DURATION = 0.35
local OUTRO_DURATION = 0.35
local SEGMENT_FADE = 0.14
local DAMAGE_FADE_FRACTION = 0.2
local state = { active = false, max = 1, expires = 0, visibleSegments = SEGMENT_COUNT }
local animationSerial = 0
local UpdateAbsorb

local defaults = {
    point = "CENTER",
    relativePoint = "CENTER",
    x = 0,
    y = -140,
    scale = 1.0,
    style = "vertical",
    transparency = 0,
    curvature = 1,
    meterColor = { 1.0, 0.91, 0.43 },
    weakenedSoulVisual = false,
    shieldDurationVisual = true,
    textColor = { 1.0, 0.91, 0.43 },
    segmentStyle = "rounded",
    locked = false,
    hideText = false,
    textFont = "default",
    textOutline = "none",
    textX = 0,
    textY = 0,
}

local segmentStyleOptions = {
    {
        key = "rounded", label = "Rectangles", bodyHeight = 24 / 32,
        file = "Segment.tga", horizontalFile = "Textures\\SegmentHorizontal.tga",
        smallFile = "Textures\\Scaled\\SegmentRounded%d.tga", smallHorizontalFile = "Textures\\Scaled\\SegmentRoundedHorizontal%d.tga",
    },
    {
        key = "chevron", label = "Soft Chevrons", bodyHeight = 26 / 32,
        file = "Textures\\SegmentChevron.tga", horizontalFile = "Textures\\SegmentChevronHorizontal.tga",
        smallFile = "Textures\\Scaled\\SegmentChevron%d.tga", smallHorizontalFile = "Textures\\Scaled\\SegmentChevronHorizontal%d.tga",
    },
    {
        key = "curved", label = "Curved Rectangles", bodyHeight = 25 / 32,
        file = "Textures\\SegmentCurved.tga", horizontalFile = "Textures\\SegmentCurvedHorizontal.tga",
        smallFile = "Textures\\Scaled\\SegmentCurved%d.tga", smallHorizontalFile = "Textures\\Scaled\\SegmentCurvedHorizontal%d.tga",
    },
}
local segmentStyles = {}
for _, option in ipairs(segmentStyleOptions) do
    segmentStyles[option.key] = option
end
local segmentTexturePrefix = "Interface\\AddOns\\" .. ADDON_NAME .. "\\"

local function IsSecret(value)
    return type(issecretvalue) == "function" and issecretvalue(value)
end

local function CopyDefaults()
    db = _G[DB_NAME] or {}
    _G[DB_NAME] = db
    -- Preserve the current text appearance when upgrading from the shared color.
    if db.textColor == nil and type(db.meterColor) == "table" then
        db.textColor = { db.meterColor[1], db.meterColor[2], db.meterColor[3] }
    end
    for key, value in pairs(defaults) do
        if db[key] == nil then db[key] = value end
    end
end

local LayoutSegments

local root = CreateFrame("Frame", "PriestShieldVisualFrame", UIParent, "BackdropTemplate")
root:SetSize(160, 280)
root:SetPoint("CENTER", UIParent, "CENTER", 0, -140)
root:SetClampedToScreen(true)
root:SetMovable(true)
root:EnableMouse(true)
root:RegisterForDrag("LeftButton")
root:SetScript("OnDragStart", function(self)
    if db and not db.locked then self:StartMoving() end
end)
local function SaveRootPosition()
    root:StopMovingOrSizing()
    local point, _, relativePoint, x, y = root:GetPoint(1)
    db.point, db.relativePoint = point, relativePoint
    db.x, db.y = x, y
end
root:SetScript("OnDragStop", SaveRootPosition)

-- Share the meter's curve with the continuous Weakened Soul line. An offset
-- puts the line beside the segments; horizontal mode rotates both together.
local function GetCurvePoint(t, settings, offset)
    local x = math.sin(math.pi * t) * BASE_RADIUS * 2 * settings.curvature + (offset or 0)
    local y = -STACK_HEIGHT / 2 + SEGMENT_SPACING / 2 + t * (SEGMENT_COUNT - 1) * SEGMENT_SPACING
    if settings.style == "horizontal" then return y, -x end
    return x, y
end

-- Keep the countdown independent of shield content, which disappears when
-- absorbs end. Readable aura timers shorten the stroke itself; they must not
-- depend on the geometry of an invisible native status-bar fill texture.
local weakenedSoulGate = CreateFrame("StatusBar", "PriestShieldVisualWeakenedSoul", root)
weakenedSoulGate:SetMinMaxValues(0, WEAKENED_SOUL_DURATION)
weakenedSoulGate:SetValue(0)
weakenedSoulGate:SetReverseFill(false)
weakenedSoulGate:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
local weakenedSoulFill = weakenedSoulGate:GetStatusBarTexture()
weakenedSoulFill:SetAlpha(0)
weakenedSoulGate:Hide()

local weakenedSoulStroke = CreateFrame("Frame", "PriestShieldVisualWeakenedSoulStroke", weakenedSoulGate)
weakenedSoulStroke:SetAllPoints(root)
weakenedSoulStroke:SetFrameLevel(root:GetFrameLevel() + 4)
local weakenedSoulTextures = {}
local weakenedSoulFraction, weakenedSoulVisibleLines = 0, 0
local weakenedSoulActive, weakenedSoulAuraInstanceID, weakenedSoulExpires
for i = 1, CURVE_LINE_STEPS do
    local texture = weakenedSoulStroke:CreateTexture(nil, "OVERLAY")
    texture:SetTexture(segmentTexturePrefix .. "Textures\\WeakenedSoulLine.tga", "CLAMP", "CLAMP", "LINEAR")
    texture:SetVertexColor(WEAKENED_SOUL_COLOR[1], WEAKENED_SOUL_COLOR[2], WEAKENED_SOUL_COLOR[3], 1)
    texture:SetBlendMode("BLEND")
    texture:SetSnapToPixelGrid(false)
    texture:SetTexelSnappingBias(0)
    texture:Hide()
    weakenedSoulTextures[i] = texture
end

-- Tessellate one continuous ribbon with touching edges. The texture's alpha
-- fades across its width to antialias the outer edges, but stays constant along
-- its length so adjacent quads meet without seams or overlapping bright spots.
local function SetCurveTexture(textures, offset, index, endT)
    local settings = db or defaults
    local x1, y1 = GetCurvePoint((index - 1) / CURVE_LINE_STEPS, settings, offset)
    local x2, y2 = GetCurvePoint(endT, settings, offset)
    local texture = textures[index]
    local width = WEAKENED_SOUL_THICKNESS + 2 * WEAKENED_SOUL_FEATHER
    local half = width / 2
    texture:ClearAllPoints()
    if settings.style == "horizontal" then
        local low, high = math.min(y1, y2), math.max(y1, y2)
        texture:SetSize(x2 - x1, high - low + width)
        -- Rotate UVs so the same alpha profile feathers vertically in this mode.
        texture:SetTexCoord(0, 0, 1, 0, 0, 1, 1, 1)
        texture:SetPoint("BOTTOMLEFT", root, "CENTER", x1, low - half)
        texture:SetVertexOffset(1, 0, y1 - high) -- upper left
        texture:SetVertexOffset(2, 0, y1 - low)  -- lower left
        texture:SetVertexOffset(3, 0, y2 - high) -- upper right
        texture:SetVertexOffset(4, 0, y2 - low)  -- lower right
    else
        local low, high = math.min(x1, x2), math.max(x1, x2)
        texture:SetSize(high - low + width, y2 - y1)
        texture:SetTexCoord(0, 1, 0, 1)
        texture:SetPoint("BOTTOMLEFT", root, "CENTER", low - half, y1)
        texture:SetVertexOffset(1, x2 - low, 0)  -- upper left
        texture:SetVertexOffset(2, x1 - low, 0)  -- lower left
        texture:SetVertexOffset(3, x2 - high, 0) -- upper right
        texture:SetVertexOffset(4, x1 - high, 0) -- lower right
    end
end

local curveGradientStart, curveGradientEnd
local function SetCurveGradient(texture, color, startAlpha, endAlpha)
    if not curveGradientStart then
        curveGradientStart = CreateColor(1, 1, 1, 1)
        curveGradientEnd = CreateColor(1, 1, 1, 1)
    end
    curveGradientStart:SetRGBA(color[1], color[2], color[3], startAlpha)
    curveGradientEnd:SetRGBA(color[1], color[2], color[3], endAlpha)
    local horizontal = (db or defaults).style == "horizontal"
    texture:SetAlpha(1)
    texture:SetGradient(horizontal and "HORIZONTAL" or "VERTICAL", curveGradientStart, curveGradientEnd)
end

local function DrawCurveTextures(textures, offset, fraction, previousCount, color)
    fraction = math.max(0, math.min(1, fraction))
    local count = math.ceil(fraction * CURVE_LINE_STEPS)
    -- Restore the old fade before drawing the new one, including on refresh.
    for i = math.max(1, previousCount - CURVE_TIP_FADE_SECTIONS), math.min(previousCount, count) do
        SetCurveGradient(textures[i], color, 1, 1)
    end
    for i = previousCount + 1, count do
        SetCurveTexture(textures, offset, i, i / CURVE_LINE_STEPS)
        SetCurveGradient(textures[i], color, 1, 1)
        textures[i]:Show()
    end
    for i = count + 1, previousCount do textures[i]:Hide() end
    -- Keep every quad at its full size. Resizing a subpixel tip can snap on
    -- screen; moving one shared opacity ramp instead keeps neighboring edges
    -- continuous and lets a section reach zero opacity before it is hidden.
    local position = fraction * CURVE_LINE_STEPS
    for i = math.max(1, count - CURVE_TIP_FADE_SECTIONS), count do
        local startAlpha = math.max(0, math.min(1, (position - (i - 1)) / CURVE_TIP_FADE_SECTIONS))
        local endAlpha = math.max(0, math.min(1, (position - i) / CURVE_TIP_FADE_SECTIONS))
        SetCurveGradient(textures[i], color, startAlpha, endAlpha)
    end
    return fraction, count
end

local function DrawWeakenedSoul(fraction)
    local count
    fraction, count = DrawCurveTextures(weakenedSoulTextures, -WEAKENED_SOUL_OFFSET, fraction, weakenedSoulVisibleLines, WEAKENED_SOUL_COLOR)
    weakenedSoulFraction, weakenedSoulVisibleLines = fraction, count
end

local function LayoutCurveTextures(bar, textures, offset)
    local settings = db or defaults
    local horizontal = settings.style == "horizontal"
    local length = (SEGMENT_COUNT - 1) * SEGMENT_SPACING
    local center = -STACK_HEIGHT / 2 + SEGMENT_SPACING / 2 + length / 2
    bar:ClearAllPoints()
    bar:SetSize(horizontal and length or 120, horizontal and 120 or length)
    bar:SetPoint("CENTER", root, "CENTER", horizontal and center or 0, horizontal and 0 or center)
    bar:SetOrientation(horizontal and "HORIZONTAL" or "VERTICAL")
    for i = 1, CURVE_LINE_STEPS do SetCurveTexture(textures, offset, i, i / CURVE_LINE_STEPS) end
end

local function LayoutWeakenedSoul()
    LayoutCurveTextures(weakenedSoulGate, weakenedSoulTextures, -WEAKENED_SOUL_OFFSET)
    DrawWeakenedSoul(weakenedSoulFraction)
end

local function ClearWeakenedSoul()
    weakenedSoulActive, weakenedSoulAuraInstanceID, weakenedSoulExpires = nil, nil, nil
    weakenedSoulGate:Hide()
    weakenedSoulGate:SetScript("OnUpdate", nil)
    weakenedSoulGate:SetValue(0)
    DrawWeakenedSoul(0)
end

local function StartWeakenedSoul(expires, duration)
    weakenedSoulActive, weakenedSoulExpires = true, expires
    weakenedSoulGate:SetMinMaxValues(0, duration)
    weakenedSoulStroke:SetParent(weakenedSoulGate)
    local function update()
        local remaining = expires - GetTime()
        if remaining <= 0 then
            ClearWeakenedSoul()
        else
            weakenedSoulGate:SetValue(math.min(duration, remaining))
            DrawWeakenedSoul(remaining / duration)
        end
    end
    weakenedSoulGate:SetScript("OnUpdate", update)
    weakenedSoulGate:Show()
    update()
end

local function RefreshWeakenedSoul(updateInfo)
    if not db or not db.weakenedSoulVisual then
        ClearWeakenedSoul()
        return
    end
    local aura, removedID, addedSoul
    if not IsSecret(updateInfo) and type(updateInfo) == "table" then
        local removed = updateInfo.removedAuraInstanceIDs
        if not IsSecret(removed) and type(removed) == "table" and weakenedSoulAuraInstanceID then
            for _, id in ipairs(removed) do
                if not IsSecret(id) and id == weakenedSoulAuraInstanceID then
                    removedID = id
                    castTimers.soulExpires = nil
                    ClearWeakenedSoul()
                    break
                end
            end
        end
        local added = updateInfo.addedAuras
        if not IsSecret(added) and type(added) == "table" then
            for _, candidate in ipairs(added) do
                if not IsSecret(candidate) and type(candidate) == "table"
                    and not IsSecret(candidate.spellId) and candidate.spellId == WEAKENED_SOUL_SPELL_ID then
                    aura, addedSoul = candidate, true
                    break
                end
            end
        end
    end
    if not aura and C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
        local ok, result = pcall(C_UnitAuras.GetPlayerAuraBySpellID, WEAKENED_SOUL_SPELL_ID)
        if ok and not IsSecret(result) and type(result) == "table" then aura = result end
    end
    if aura then
        local id = aura.auraInstanceID
        if not IsSecret(id) and type(id) == "number" then
            if id == removedID then return end
            if weakenedSoulAuraInstanceID and weakenedSoulAuraInstanceID ~= id then
                castTimers.soulExpires = nil
                ClearWeakenedSoul()
            end
            weakenedSoulAuraInstanceID = id
        end
    end
    -- A cast starts the fixed 15-second timer even when aura identity/times are
    -- hidden. Later aura updates attach an ID without restarting that timer.
    if castTimers.soulExpires and castTimers.soulExpires > GetTime() then
        StartWeakenedSoul(castTimers.soulExpires, WEAKENED_SOUL_DURATION)
        return
    end
    if castTimers.soulExpires then
        if addedSoul then castTimers.soulExpires = nil else return end
    end
    if not aura then return end
    if weakenedSoulActive and weakenedSoulExpires then return end
    local expires = aura.expirationTime
    local duration = WEAKENED_SOUL_DURATION
    if not IsSecret(expires) and type(expires) == "number" then
        local auraDuration = aura.duration
        if not IsSecret(auraDuration) and type(auraDuration) == "number" and auraDuration > 0 then
            -- Recover the application time, then use the fixed 15-second total,
            -- including when restoring a countdown after a UI reload.
            expires = expires - auraDuration + duration
        else
            -- Without a readable total, do not start above the visible range.
            expires = math.min(expires, GetTime() + duration)
        end
        StartWeakenedSoul(expires, duration)
    elseif addedSoul then
        StartWeakenedSoul(GetTime() + duration, duration)
    end
end

-- The shield timer uses the same smooth ribbon on the opposite side. Its
-- visibility follows the player's shield aura, independently of Weakened Soul.
-- Let the client clip the shield line at zero absorbs, including secret values.
-- This gate is independent of the segment meter's animations and Weakened Soul.
local shieldPresenceGate = CreateFrame("StatusBar", "PriestShieldVisualDurationPresence", root)
shieldPresenceGate:SetSize(280, 280)
shieldPresenceGate:SetPoint("CENTER", root, "CENTER")
shieldPresenceGate:SetMinMaxValues(0, 1)
shieldPresenceGate:SetValue(1)
shieldPresenceGate:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
shieldPresenceGate:GetStatusBarTexture():SetAlpha(0)
local shieldPresenceClip = CreateFrame("Frame", nil, shieldPresenceGate)
shieldPresenceClip:SetAllPoints(shieldPresenceGate:GetStatusBarTexture())
shieldPresenceClip:SetClipsChildren(true)
local shieldDurationGate = CreateFrame("StatusBar", "PriestShieldVisualDuration", shieldPresenceClip)
shieldDurationGate:SetMinMaxValues(0, PWS_DURATION)
shieldDurationGate:SetValue(0)
shieldDurationGate:SetReverseFill(false)
shieldDurationGate:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
local shieldDurationFill = shieldDurationGate:GetStatusBarTexture()
shieldDurationFill:SetAlpha(0)
shieldDurationGate:Hide()
local shieldDurationStroke = CreateFrame("Frame", "PriestShieldVisualDurationStroke", shieldDurationGate)
shieldDurationStroke:SetAllPoints(root)
shieldDurationStroke:SetFrameLevel(root:GetFrameLevel() + 4)
local shieldDurationTextures = {}
local shieldDurationFraction, shieldDurationVisibleLines = 0, 0
local shieldDurationState = {}
for i = 1, CURVE_LINE_STEPS do
    local texture = shieldDurationStroke:CreateTexture(nil, "OVERLAY")
    texture:SetTexture(segmentTexturePrefix .. "Textures\\WeakenedSoulLine.tga", "CLAMP", "CLAMP", "LINEAR")
    texture:SetBlendMode("BLEND")
    texture:SetSnapToPixelGrid(false)
    texture:SetTexelSnappingBias(0)
    texture:Hide()
    shieldDurationTextures[i] = texture
end

local function DrawShieldDuration(fraction)
    shieldDurationFraction, shieldDurationVisibleLines = DrawCurveTextures(
        shieldDurationTextures, WEAKENED_SOUL_OFFSET, fraction, shieldDurationVisibleLines,
        (db or defaults).meterColor)
end

local function LayoutShieldDuration()
    LayoutCurveTextures(shieldDurationGate, shieldDurationTextures, WEAKENED_SOUL_OFFSET)
    DrawShieldDuration(shieldDurationFraction)
end

local function ClearShieldDuration()
    shieldDurationState = {}
    shieldDurationGate:Hide()
    shieldDurationGate:SetScript("OnUpdate", nil)
    shieldDurationGate:SetValue(0)
    DrawShieldDuration(0)
end

local function StartShieldDuration(expires, duration)
    shieldDurationState.active, shieldDurationState.expires = true, expires
    shieldDurationGate:SetMinMaxValues(0, duration)
    shieldDurationStroke:SetParent(shieldDurationGate)
    local function update()
        local remaining = expires - GetTime()
        if remaining <= 0 then
            ClearShieldDuration()
        else
            shieldDurationGate:SetValue(math.min(duration, remaining))
            DrawShieldDuration(remaining / duration)
        end
    end
    shieldDurationGate:SetScript("OnUpdate", update)
    shieldDurationGate:Show()
    update()
end

local function FindShieldDurationAura()
    if C_Secrets and C_Secrets.ShouldAurasBeSecret then
        local ok, restricted = pcall(C_Secrets.ShouldAurasBeSecret)
        if not ok or IsSecret(restricted) or restricted then return end
    end
    if not C_UnitAuras or not C_UnitAuras.GetAuraDataByIndex then return end
    local complete = true
    for index = 1, 255 do
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", index, "HELPFUL")
        if not ok or IsSecret(aura) then return end
        if aura == nil then return nil, nil, complete end
        if type(aura) ~= "table" then return end
        local id, spellID = aura.auraInstanceID, aura.spellId
        local readableID = not IsSecret(id) and type(id) == "number"
        if readableID and id == shieldDurationState.auraInstanceID then
            return aura, shieldDurationState.spellID
        end
        if not IsSecret(spellID) and type(spellID) == "number" then
            if PWS_BASE_ABSORB[spellID] then return aura, spellID end
        elseif not shieldDurationState.auraInstanceID or not readableID then
            complete = false
        end
    end
end

local function RefreshShieldDuration(updateInfo)
    if not db or not db.shieldDurationVisual then
        ClearShieldDuration()
        return
    end
    local aura, spellID, removedID, addedShield
    if not IsSecret(updateInfo) and type(updateInfo) == "table" then
        local removed = updateInfo.removedAuraInstanceIDs
        if not IsSecret(removed) and type(removed) == "table" and shieldDurationState.auraInstanceID then
            for _, id in ipairs(removed) do
                if not IsSecret(id) and id == shieldDurationState.auraInstanceID then
                    removedID = id
                    castTimers.shieldExpires = nil
                    ClearShieldDuration()
                    break
                end
            end
        end
        local added = updateInfo.addedAuras
        if not IsSecret(added) and type(added) == "table" then
            for _, candidate in ipairs(added) do
                if not IsSecret(candidate) and type(candidate) == "table" then
                    local id = candidate.spellId
                    if not IsSecret(id) and type(id) == "number" and PWS_BASE_ABSORB[id] then
                        aura, spellID, addedShield = candidate, id, true
                        break
                    end
                end
            end
        end
    end
    if not aura and C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
        local function read(id)
            local ok, result = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
            if ok and not IsSecret(result) and type(result) == "table" then return result end
        end
        local preferred = shieldDurationState.spellID or state.spellID
        if preferred and PWS_BASE_ABSORB[preferred] then aura, spellID = read(preferred), preferred end
        if not aura then
            for id in pairs(PWS_BASE_ABSORB) do
                if id ~= preferred then
                    local result = read(id)
                    if result then aura, spellID = result, id; break end
                end
            end
        end
    end
    if not aura then
        -- A spell lookup can fail during combat. A complete buff list can
        -- still confirm removal by the cached aura ID, even if other absorbs remain.
        local absent
        aura, spellID, absent = FindShieldDurationAura()
        if not aura then
            if absent and (shieldDurationState.auraInstanceID or not castTimers.startedAt
                or GetTime() - castTimers.startedAt >= 0.5) then
                castTimers.shieldExpires = nil
                ClearShieldDuration()
            elseif not shieldDurationState.active and castTimers.shieldExpires
                and castTimers.shieldExpires > GetTime() then
                StartShieldDuration(castTimers.shieldExpires, PWS_DURATION)
            end
            return
        end
    end
    local auraInstanceID = aura.auraInstanceID
    if not IsSecret(auraInstanceID) and type(auraInstanceID) == "number" then
        if auraInstanceID == removedID then return end
        if shieldDurationState.auraInstanceID and shieldDurationState.auraInstanceID ~= auraInstanceID then
            castTimers.shieldExpires = nil
            ClearShieldDuration()
        end
        shieldDurationState.auraInstanceID = auraInstanceID
    end
    shieldDurationState.spellID = spellID
    local expires = aura.expirationTime
    local readableExpiry = not IsSecret(expires) and type(expires) == "number"
    -- Recasting can extend an existing aura rather than add a new instance.
    -- Absorb/damage updates alone must not restart the duration countdown.
    if addedShield or (readableExpiry and shieldDurationState.observedExpires
        and expires > shieldDurationState.observedExpires + 0.05) then
        castTimers.shieldExpires = GetTime() + PWS_DURATION
    end
    if readableExpiry then shieldDurationState.observedExpires = expires end
    if castTimers.shieldExpires and castTimers.shieldExpires > GetTime() then
        StartShieldDuration(castTimers.shieldExpires, PWS_DURATION)
        return
    end
    if castTimers.shieldExpires then
        if addedShield then castTimers.shieldExpires = nil else return end
    end
    if shieldDurationState.active and shieldDurationState.expires then return end
    -- Readable timing only recovers a shield already present at login/reload.
    -- New casts always use the fixed 30-second duration above.
    if readableExpiry then
        StartShieldDuration(expires, PWS_DURATION)
    elseif addedShield then
        StartShieldDuration(GetTime() + PWS_DURATION, PWS_DURATION)
    end
end

local function UpdateShieldPresence()
    if not UnitGetTotalAbsorbs then return end
    local ok, amount = pcall(UnitGetTotalAbsorbs, "player")
    if not ok then return end
    if not IsSecret(amount) and amount == nil then amount = 0 end
    pcall(shieldPresenceGate.SetValue, shieldPresenceGate, amount)
    if not IsSecret(amount) and type(amount) == "number" then
        if amount > 0 then
            castTimers.sawAbsorb = true
        elseif castTimers.sawAbsorb or not castTimers.startedAt or GetTime() - castTimers.startedAt >= 0.5 then
            castTimers.shieldExpires = nil
            ClearShieldDuration()
        end
    end
end

local function StartCastTimers()
    local now = GetTime()
    local duration = WEAKENED_SOUL_DURATION
    castTimers = { startedAt = now, shieldExpires = now + PWS_DURATION,
        soulExpires = now + duration }
    ClearShieldDuration()
    ClearWeakenedSoul()
    -- The aura/absorb update may arrive after the cast-success event.
    shieldPresenceGate:SetValue(1)
    if db and db.shieldDurationVisual then StartShieldDuration(castTimers.shieldExpires, PWS_DURATION) end
    if db and db.weakenedSoulVisual then StartWeakenedSoul(castTimers.soulExpires, duration) end
end

-- One native status bar accepts protected combat absorb values. Its fill texture
-- reveals a clipped stack of ordinary textures, avoiding 20 independent ranges.
local gate = CreateFrame("StatusBar", nil, root)
gate:SetSize(120, STACK_HEIGHT)
gate:SetPoint("CENTER", root, "CENTER", 0, 0)
gate:SetOrientation("VERTICAL")
gate:SetReverseFill(true)
gate:SetMinMaxValues(0, 1)
gate:SetValue(0)
gate:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
gate:SetStatusBarColor(1, 1, 1, 1)
local gateTexture = gate:GetStatusBarTexture()
gateTexture:SetAlpha(0)

local content = CreateFrame("Frame", nil, gate)
content:SetClipsChildren(true)
content:SetFrameLevel(root:GetFrameLevel() + 2)
content:SetAllPoints(gate)
content:Hide()

local segments, segmentBars = {}, {}
for i = 1, SEGMENT_COUNT do
    local bar = CreateFrame("StatusBar", nil, content)
    bar:SetSize(BASE_WIDTH, BASE_HEIGHT)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(1)
    bar:SetStatusBarTexture(segmentTexturePrefix .. segmentStyles[defaults.segmentStyle].file)
    bar:SetStatusBarColor(1.0, 0.91, 0.43, 1)
    local texture = bar:GetStatusBarTexture()
    -- Keep fractional curve positions instead of snapping each segment separately.
    texture:SetSnapToPixelGrid(false)
    texture:SetTexelSnappingBias(0)
    texture:SetAlpha(0)
    segments[i] = texture
    segmentBars[i] = bar
end

local function GetSegmentPixelsPerUnit()
    -- EffectiveScale is in WoW's 768-unit coordinate space, not screen pixels.
    local pixelToUI = 1
    if PixelUtil and PixelUtil.GetPixelToUIUnitFactor then
        pixelToUI = PixelUtil.GetPixelToUIUnitFactor()
    elseif GetPhysicalScreenSize then
        local _, height = GetPhysicalScreenSize()
        if height and height > 0 then pixelToUI = 768 / height end
    end
    return math.max(0.001, root:GetEffectiveScale() / pixelToUI)
end

local function GetSegmentSize(pixelsPerUnit, option)
    if pixelsPerUnit >= 1 then return BASE_WIDTH, BASE_HEIGHT end
    -- Fit the common width to whole pixels, but keep every curve center at its
    -- original fractional position. Rounding centers would step the curve.
    local width = math.max(1, math.floor(BASE_WIDTH * pixelsPerUnit + 0.5)) / pixelsPerUnit
    -- Account for each asset's transparent padding when budgeting a one-pixel
    -- gap. At very tiny scales, retain as much of the original body as fits.
    local bodyPixels = math.max(1, SEGMENT_SPACING * pixelsPerUnit - 1)
    local height = math.min(BASE_HEIGHT, bodyPixels / (option.bodyHeight * pixelsPerUnit))
    return width, height
end

local appliedSegmentTexture = segmentTexturePrefix .. segmentStyles[defaults.segmentStyle].file
local appliedSegmentFilter
local function ApplySegmentSampling(pixelsPerUnit, segmentWidth, segmentHeight)
    local settings = db or defaults
    local option = segmentStyles[settings.segmentStyle] or segmentStyles[defaults.segmentStyle]
    local horizontal = settings.style == "horizontal"
    local small = pixelsPerUnit < 1
    local file
    if small then
        -- Select an area-filtered TGA near the actual display resolution.
        -- Keep the next more detailed level to avoid over-softening the body.
        local widthPixels = math.max(1, segmentWidth * pixelsPerUnit)
        local heightPixels = math.max(1, segmentHeight * pixelsPerUnit)
        local footprint = math.max(128 / widthPixels, 64 / heightPixels)
        local level = math.max(2, math.min(7, math.floor(math.log(footprint) / math.log(2))))
        local pattern = horizontal and option.smallHorizontalFile or option.smallFile
        file = string.format(pattern, 128 / 2 ^ level)
    else
        file = horizontal and option.horizontalFile or option.file
    end
    local path = segmentTexturePrefix .. file
    local filter = "LINEAR"
    if path == appliedSegmentTexture and filter == appliedSegmentFilter then return end
    -- Reuse the native fill textures so absorb clipping and running fades survive.
    for _, texture in ipairs(segments) do
        local alpha = texture:GetAlpha()
        texture:SetTexture(path, "CLAMP", "CLAMP", filter)
        texture:SetSnapToPixelGrid(false)
        texture:SetTexelSnappingBias(0)
        texture:SetAlpha(alpha)
    end
    appliedSegmentTexture = path
    appliedSegmentFilter = filter
end

local function ApplySegmentStyle()
    if not db then return end
    local key = segmentStyles[db.segmentStyle] and db.segmentStyle or defaults.segmentStyle
    db.segmentStyle = key
    LayoutSegments()
end

-- This native bar clips the label at zero without Lua testing a protected
-- combat value. Absorb values are whole points, so any positive value fills it.
local valueGate = CreateFrame("StatusBar", nil, root)
valueGate:SetSize(100, 20)
valueGate:SetPoint("TOP", segmentBars[1], "BOTTOM", -3, 0)
valueGate:SetMinMaxValues(0, 1)
valueGate:SetValue(0)
valueGate:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
local valueGateTexture = valueGate:GetStatusBarTexture()
valueGateTexture:SetAlpha(0)

local valueClip = CreateFrame("Frame", nil, valueGate)
valueClip:SetClipsChildren(true)
valueClip:SetPoint("TOPLEFT", valueGateTexture, "TOPLEFT")
valueClip:SetPoint("BOTTOMLEFT", valueGateTexture, "BOTTOMLEFT")
valueClip:SetPoint("TOPRIGHT", valueGateTexture, "TOPRIGHT")
valueClip:SetPoint("BOTTOMRIGHT", valueGateTexture, "BOTTOMRIGHT")

local valueText = valueClip:CreateFontString(nil, "OVERLAY", "GameFontNormal")
valueText:SetPoint("CENTER", valueClip, "CENTER", 1, 0)
valueText:SetTextColor(1, 0.96, 0.73, 1)
valueText:Hide()

local function ApplyTextPosition()
    local settings = db or defaults
    local x, y = settings.textX or 0, settings.textY or 0
    -- Move the clipping gate with the label so offsets never clip the text away.
    valueGate:ClearAllPoints()
    if settings.style == "horizontal" then
        valueGate:SetPoint("RIGHT", segmentBars[1], "LEFT", -8 + x, y)
    else
        valueGate:SetPoint("TOP", segmentBars[1], "BOTTOM", -3 + x, y)
    end
end

-- The default font option keeps the original GameFontNormal appearance.
local defaultFontPath, defaultFontSize = GameFontNormal:GetFont()
local textOutlineOptions = {
    { key = "none", label = "None", flags = "" },
    { key = "outline", label = "Outline", flags = "OUTLINE" },
    { key = "thick", label = "Thick Outline", flags = "THICKOUTLINE" },
}
local textOutlines = {}
for _, option in ipairs(textOutlineOptions) do textOutlines[option.key] = option end
local textFontOptions = {
    default = { label = "Default (current)", fontObject = GameFontNormal },
    friz = { label = "Friz Quadrata", path = "Fonts\\FRIZQT__.TTF" },
    arial = { label = "Arial Narrow", path = "Fonts\\ARIALN.TTF" },
    morpheus = { label = "Morpheus", path = "Fonts\\MORPHEUS.TTF" },
    skurri = { label = "Skurri", path = "Fonts\\SKURRI.TTF" },
}
local textFontKeys = { "default", "friz", "arial", "morpheus", "skurri" }
local textFontPaths = {}
local function NormalizeFontPath(path)
    return path:gsub("/", "\\"):lower()
end
for _, key in ipairs(textFontKeys) do
    local path = textFontOptions[key].path
    if path then textFontPaths[NormalizeFontPath(path)] = key end
end

local function AddGameFont(path)
    if type(path) ~= "string" or path == "" then return end
    local normalized = NormalizeFontPath(path)
    if not normalized:match("^fonts\\") then return end
    local existing = textFontPaths[normalized]
    if existing then return existing end
    local filename = path:gsub("\\", "/"):match("([^/]+)%.[^%.]+$")
    if not filename then return end
    local label = filename:gsub("_+", " "):gsub("(%l)(%u)", "%1 %2"):gsub("%s+$", "")
    local key = "game:" .. normalized
    textFontOptions[key] = { label = label, path = path }
    textFontPaths[normalized] = key
    textFontKeys[#textFontKeys + 1] = key
    return key
end

local function RefreshAvailableTextFonts()
    if type(GetFonts) == "function" then
        local ok, names = pcall(GetFonts)
        if ok and type(names) == "table" then
            for _, name in ipairs(names) do
                local font = type(name) == "string" and _G[name]
                if not font and type(GetFontInfo) == "function" then
                    local infoOK, info = pcall(GetFontInfo, name)
                    if infoOK and type(info) == "table" then font = info.fontObject end
                end
                if font and type(font.GetFont) == "function" then
                    local fontOK, path = pcall(font.GetFont, font)
                    if fontOK then AddGameFont(path) end
                end
            end
        end
    end
    -- Keep a saved font available even if its UI font object loads later.
    if db and type(db.textFont) == "string" and db.textFont:sub(1, 5) == "game:" then
        local key = AddGameFont(db.textFont:sub(6))
        if key then db.textFont = key end
    end
    table.sort(textFontKeys, function(a, b)
        if a == "default" or b == "default" then return a == "default" and b ~= "default" end
        local first, second = textFontOptions[a].label:lower(), textFontOptions[b].label:lower()
        if first == second then return a < b end
        return first < second
    end)
end

local editHint = root:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
editHint:SetPoint("BOTTOM", segmentBars[SEGMENT_COUNT], "TOP", 0, 7)
editHint:SetText("Priest Shield Visualizer · drag to move")
editHint:Hide()

local bottomHint = CreateFrame("Button", "PriestShieldVisualDragHint", root)
bottomHint:SetSize(300, 32)
bottomHint:SetPoint("TOP", valueGate, "BOTTOM", 0, -4)
bottomHint:EnableMouse(true)
bottomHint:RegisterForDrag("LeftButton")
bottomHint:SetScript("OnDragStart", function()
    if db and not db.locked then root:StartMoving() end
end)
bottomHint:SetScript("OnDragStop", SaveRootPosition)
local bottomHintText = bottomHint:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
bottomHintText:SetPoint("CENTER")
bottomHintText:SetText("Type /psv to lock")
bottomHint:Hide()

-- Both menus share the same controls and saved values.
local settingsPanel = CreateFrame("Frame", "PriestShieldVisualSettings", UIParent)
settingsPanel:Hide()
local config = CreateFrame("Frame", "PriestShieldVisualConfig", settingsPanel)
config:Hide()

local miniMenu = CreateFrame("Frame", "PriestShieldVisualMiniMenu", UIParent, "BackdropTemplate")
miniMenu:SetSize(320, 692)
miniMenu:SetPoint("CENTER")
miniMenu:SetFrameStrata("DIALOG")
miniMenu:SetMovable(true)
miniMenu:SetClampedToScreen(true)
miniMenu:EnableMouse(true)
miniMenu:RegisterForDrag("LeftButton")
miniMenu:SetScript("OnDragStart", miniMenu.StartMoving)
miniMenu:SetScript("OnDragStop", miniMenu.StopMovingOrSizing)
miniMenu:SetBackdrop({
    bgFile = "Interface/Tooltips/UI-Tooltip-Background",
    edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
})
miniMenu:SetBackdropColor(0.04, 0.04, 0.06, 0.96)
miniMenu:Hide()
table.insert(UISpecialFrames, miniMenu:GetName())

local close = CreateFrame("Button", nil, miniMenu, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", -3, -3)

local miniMenuNotice = settingsPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
miniMenuNotice:SetPoint("TOPLEFT", 18, -14)
miniMenuNotice:SetJustifyH("LEFT")
miniMenuNotice:SetText("The mini menu is ready behind Options.\nClose Options when you are ready to adjust the visualizer.")
miniMenuNotice:Hide()

local heading = config:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
local headingFontPath, _, headingFontFlags = heading:GetFont()
heading:SetFont(headingFontPath, 20, headingFontFlags)
heading:SetPoint("TOPLEFT", 16, -14)
heading:SetText("Priest Shield Visualizer")
local logo = config:CreateTexture(nil, "ARTWORK")
logo:SetSize(32, 32)
logo:SetPoint("TOPRIGHT", -16, -8)
logo:SetTexture(segmentTexturePrefix .. "Media\\logo.tga")
local headingDivider = config:CreateTexture(nil, "ARTWORK")
headingDivider:SetSize(1, 1)
headingDivider:SetPoint("TOPLEFT", config, "TOPLEFT", 18, -48)
headingDivider:SetPoint("TOPRIGHT", config, "TOPRIGHT", -18, -48)
headingDivider:SetTexture("Interface\\Buttons\\WHITE8X8")
headingDivider:SetVertexColor(1, 0.82, 0, 0.3)
local refreshingConfig = false

local lock = CreateFrame("CheckButton", "PriestShieldVisualLockCheck", config, "UICheckButtonTemplate")
lock:SetPoint("TOPLEFT", 12, -58)
_G[lock:GetName() .. "Text"]:SetText("Lock position")
lock:SetScript("OnClick", function(self)
    db.locked = self:GetChecked()
    local unlocked = not db.locked
    root:EnableMouse(unlocked)
    editHint:SetShown(unlocked)
    bottomHint:SetShown(unlocked)
end)

local shieldDurationCheck = CreateFrame("CheckButton", "PriestShieldVisualDurationCheck", config, "UICheckButtonTemplate")
shieldDurationCheck:SetPoint("TOPLEFT", lock, "BOTTOMLEFT", 0, 0)
_G[shieldDurationCheck:GetName() .. "Text"]:SetText("Shield Duration Meter")
shieldDurationCheck:SetScript("OnClick", function(self)
    db.shieldDurationVisual = self:GetChecked() and true or false
    RefreshShieldDuration()
end)

local weakenedSoulCheck = CreateFrame("CheckButton", "PriestShieldVisualWeakenedSoulCheck", config, "UICheckButtonTemplate")
weakenedSoulCheck:SetPoint("TOPLEFT", shieldDurationCheck, "BOTTOMLEFT", 0, 0)
_G[weakenedSoulCheck:GetName() .. "Text"]:SetText("Weakened Soul Duration Meter")
weakenedSoulCheck:SetScript("OnClick", function(self)
    db.weakenedSoulVisual = self:GetChecked() and true or false
    RefreshWeakenedSoul()
end)

local visualSettingsDivider = config:CreateTexture(nil, "ARTWORK")
visualSettingsDivider:SetSize(1, 1)
visualSettingsDivider:SetPoint("TOPLEFT", config, "TOPLEFT", 18, -160)
visualSettingsDivider:SetPoint("TOPRIGHT", config, "TOPRIGHT", -18, -160)
visualSettingsDivider:SetTexture("Interface\\Buttons\\WHITE8X8")
visualSettingsDivider:SetVertexColor(1, 0.82, 0, 0.3)

local styleOptions = {
    { key = "vertical", label = "Vertical" },
    { key = "horizontal", label = "Horizontal" },
}
local styleLabel = config:CreateFontString(nil, "OVERLAY", "GameFontNormal")
styleLabel:SetPoint("TOPLEFT", 18, -179)
styleLabel:SetText("Orientation")

local styleDropdown = CreateFrame("Frame", "PriestShieldVisualStyleDropdown", config, "UIDropDownMenuTemplate")
styleDropdown:SetPoint("TOPLEFT", config, "TOPLEFT", 160, -168)
UIDropDownMenu_SetWidth(styleDropdown, 200)
local curvatureSlider

local function RefreshStyleControls()
    if db.style ~= "horizontal" then db.style = defaults.style end
    UIDropDownMenu_SetSelectedValue(styleDropdown, db.style)
    UIDropDownMenu_SetText(styleDropdown, db.style == "horizontal" and "Horizontal" or "Vertical")
    _G[curvatureSlider:GetName() .. "Low"]:SetText(db.style == "horizontal" and "Up" or "Left")
    _G[curvatureSlider:GetName() .. "High"]:SetText(db.style == "horizontal" and "Down" or "Right")
end

UIDropDownMenu_Initialize(styleDropdown, function(_, level)
    for _, option in ipairs(styleOptions) do
        local key = option.key
        local info = UIDropDownMenu_CreateInfo()
        info.text = option.label
        info.value = key
        info.checked = db and db.style == key
        info.func = function()
            if not db then return end
            db.style = key
            RefreshStyleControls()
            ApplySegmentStyle()
        end
        UIDropDownMenu_AddButton(info, level)
    end
end)

local scaleLabel = config:CreateFontString(nil, "OVERLAY", "GameFontNormal")
scaleLabel:SetPoint("TOPLEFT", 18, -259)
scaleLabel:SetText("Scale")

local scaleSlider = CreateFrame("Slider", "PriestShieldVisualScaleSlider", config, "OptionsSliderTemplate")
scaleSlider:SetPoint("TOPLEFT", config, "TOPLEFT", 180, -252)
scaleSlider:SetWidth(220)
scaleSlider:SetMinMaxValues(0.1, 2.0)
scaleSlider:SetValueStep(0.05)
scaleSlider:SetObeyStepOnDrag(true)
_G[scaleSlider:GetName() .. "Low"]:SetText("0.1")
_G[scaleSlider:GetName() .. "High"]:SetText("2.0")
_G[scaleSlider:GetName() .. "Text"]:SetText("")
scaleSlider:SetScript("OnValueChanged", function(_, value)
    if not db or refreshingConfig then return end
    value = math.floor(value * 100 + 0.5) / 100
    db.scale = value
    LayoutSegments()
end)

local transparencyLabel = config:CreateFontString(nil, "OVERLAY", "GameFontNormal")
transparencyLabel:SetPoint("TOPLEFT", 18, -305)
transparencyLabel:SetText("Transparency")

local transparencySlider = CreateFrame("Slider", "PriestShieldVisualTransparencySlider", config, "OptionsSliderTemplate")
transparencySlider:SetPoint("TOPLEFT", config, "TOPLEFT", 180, -298)
transparencySlider:SetWidth(220)
transparencySlider:SetMinMaxValues(0, 95)
transparencySlider:SetValueStep(5)
transparencySlider:SetObeyStepOnDrag(true)
_G[transparencySlider:GetName() .. "Low"]:SetText("Transparent")
_G[transparencySlider:GetName() .. "High"]:SetText("Solid")
_G[transparencySlider:GetName() .. "Text"]:SetText("")
transparencySlider:SetScript("OnValueChanged", function(_, value)
    if not db or refreshingConfig then return end
    value = math.floor(value / 5 + 0.5) * 5
    local transparency = 95 - value
    db.transparency = transparency
    root:SetAlpha(1 - transparency / 100)
end)

local curvatureLabel = config:CreateFontString(nil, "OVERLAY", "GameFontNormal")
curvatureLabel:SetPoint("TOPLEFT", 18, -351)
curvatureLabel:SetText("Curvature")

curvatureSlider = CreateFrame("Slider", "PriestShieldVisualCurvatureSlider", config, "OptionsSliderTemplate")
curvatureSlider:SetPoint("TOPLEFT", config, "TOPLEFT", 180, -344)
curvatureSlider:SetWidth(220)
curvatureSlider:SetMinMaxValues(-2, 2)
curvatureSlider:SetValueStep(0.05)
curvatureSlider:SetObeyStepOnDrag(true)
_G[curvatureSlider:GetName() .. "Low"]:SetText("Left")
_G[curvatureSlider:GetName() .. "High"]:SetText("Right")
_G[curvatureSlider:GetName() .. "Text"]:SetText("")
curvatureSlider:SetScript("OnValueChanged", function(_, value)
    if not db or refreshingConfig then return end
    value = math.floor(value * 100 + 0.5) / 100
    db.curvature = value
    LayoutSegments()
end)

local meterColorLabel = config:CreateFontString(nil, "OVERLAY", "GameFontNormal")
meterColorLabel:SetPoint("TOPLEFT", 18, -393)
meterColorLabel:SetText("Meter color")

local meterColorButton = CreateFrame("Button", "PriestShieldVisualMeterColorButton", config, "UIPanelButtonTemplate")
meterColorButton:SetSize(28, 24)
meterColorButton:SetPoint("TOPLEFT", config, "TOPLEFT", 180, -386)
meterColorButton:SetText("")
local meterColorSwatch = meterColorButton:CreateTexture(nil, "OVERLAY")
meterColorSwatch:SetSize(14, 14)
meterColorSwatch:SetPoint("CENTER", meterColorButton, "CENTER")
meterColorSwatch:SetTexture("Interface\\ChatFrame\\ChatFrameColorSwatch")

local function RefreshMeterColorSwatch()
    local color = db.meterColor or defaults.meterColor
    meterColorSwatch:SetVertexColor(color[1], color[2], color[3])
end

local function ApplyMeterColor()
    if not db then return end
    local color = db.meterColor or defaults.meterColor
    for i = 1, SEGMENT_COUNT do
        -- Recoloring must preserve hidden/depleted segments and animation opacity.
        local alpha = segments[i]:GetAlpha()
        segmentBars[i]:SetStatusBarColor(color[1], color[2], color[3], 1)
        segments[i]:SetAlpha(alpha)
    end
    for _, texture in ipairs(shieldDurationTextures) do
        SetCurveGradient(texture, color, 1, 1)
    end
    DrawShieldDuration(shieldDurationFraction)
    RefreshMeterColorSwatch()
end

local function SetMeterColor(r, g, b)
    db.meterColor = { r, g, b }
    ApplyMeterColor()
end

local function OpenColorPicker(color, onChange)
    local previous = { color[1], color[2], color[3] }
    local picker = ColorPickerFrame
    local function apply(r, g, b) onChange(r, g, b) end
    local function cancel()
        onChange(previous[1], previous[2], previous[3])
    end
    if picker.SetupColorPickerAndShow then
        picker:SetupColorPickerAndShow({
            r = color[1], g = color[2], b = color[3], hasOpacity = false,
            swatchFunc = function() local r, g, b = picker:GetColorRGB(); apply(r, g, b) end,
            cancelFunc = cancel,
        })
    else
        picker.hasOpacity = false
        picker.func = function() local r, g, b = picker:GetColorRGB(); apply(r, g, b) end
        picker.cancelFunc = cancel
        picker:SetColorRGB(color[1], color[2], color[3])
        picker:Show()
    end
end

meterColorButton:SetScript("OnClick", function()
    OpenColorPicker(db.meterColor or defaults.meterColor, SetMeterColor)
end)

local textColorLabel = config:CreateFontString(nil, "OVERLAY", "GameFontNormal")
textColorLabel:SetPoint("TOPLEFT", 18, -619)
textColorLabel:SetText("Text color")

local textColorButton = CreateFrame("Button", "PriestShieldVisualTextColorButton", config, "UIPanelButtonTemplate")
textColorButton:SetSize(28, 24)
textColorButton:SetPoint("TOPLEFT", config, "TOPLEFT", 180, -612)
textColorButton:SetText("")
local textColorSwatch = textColorButton:CreateTexture(nil, "OVERLAY")
textColorSwatch:SetSize(14, 14)
textColorSwatch:SetPoint("CENTER", textColorButton, "CENTER")
textColorSwatch:SetTexture("Interface\\ChatFrame\\ChatFrameColorSwatch")

local function RefreshTextColorSwatch()
    local color = db.textColor or defaults.textColor
    textColorSwatch:SetVertexColor(color[1], color[2], color[3])
end

local function ApplyTextColor()
    if not db then return end
    local color = db.textColor or defaults.textColor
    valueText:SetTextColor(color[1], color[2], color[3], 1)
    RefreshTextColorSwatch()
end

textColorButton:SetScript("OnClick", function()
    OpenColorPicker(db.textColor or defaults.textColor, function(r, g, b)
        db.textColor = { r, g, b }
        ApplyTextColor()
    end)
end)

local segmentStyleLabel = config:CreateFontString(nil, "OVERLAY", "GameFontNormal")
segmentStyleLabel:SetPoint("TOPLEFT", 18, -215)
segmentStyleLabel:SetText("Style")

local segmentStyleDropdown = CreateFrame("Frame", "PriestShieldVisualSegmentStyleDropdown", config, "UIDropDownMenuTemplate")
segmentStyleDropdown:SetPoint("TOPLEFT", config, "TOPLEFT", 160, -204)
UIDropDownMenu_SetWidth(segmentStyleDropdown, 200)

local function RefreshSegmentStyleControls()
    local key = segmentStyles[db.segmentStyle] and db.segmentStyle or defaults.segmentStyle
    db.segmentStyle = key
    UIDropDownMenu_SetSelectedValue(segmentStyleDropdown, key)
    UIDropDownMenu_SetText(segmentStyleDropdown, segmentStyles[key].label)
end

UIDropDownMenu_Initialize(segmentStyleDropdown, function(_, level)
    for _, option in ipairs(segmentStyleOptions) do
        local key = option.key
        local info = UIDropDownMenu_CreateInfo()
        info.text = option.label
        info.value = key
        info.checked = db and db.segmentStyle == key
        info.func = function()
            if not db then return end
            db.segmentStyle = key
            ApplySegmentStyle()
            RefreshSegmentStyleControls()
        end
        UIDropDownMenu_AddButton(info, level)
    end
end)

local hideText = CreateFrame("CheckButton", "PriestShieldVisualHideTextCheck", config, "UICheckButtonTemplate")
hideText:SetPoint("TOPLEFT", 12, -644)
_G[hideText:GetName() .. "Text"]:SetText("Hide text")
hideText:SetScript("OnClick", function(self)
    db.hideText = self:GetChecked()
    if db.hideText then
        valueText:Hide()
    elseif state.active then
        UpdateAbsorb()
    else
        valueText:Hide()
    end
end)

local function ApplyTextFont()
    if not db then return end
    local option = textFontOptions[db.textFont] or textFontOptions.default
    local size = db.textFontSize or defaultFontSize
    local outline = textOutlines[db.textOutline] or textOutlines[defaults.textOutline]
    db.textOutline = outline.key
    if option.fontObject then valueText:SetFontObject(option.fontObject) end
    valueText:SetFont(option.path or defaultFontPath, size, outline.flags)
    ApplyTextColor()
end

local textSettingsDivider = config:CreateTexture(nil, "ARTWORK")
textSettingsDivider:SetSize(1, 1)
textSettingsDivider:SetPoint("TOPLEFT", config, "TOPLEFT", 18, -428)
textSettingsDivider:SetPoint("TOPRIGHT", config, "TOPRIGHT", -18, -428)
textSettingsDivider:SetTexture("Interface\\Buttons\\WHITE8X8")
textSettingsDivider:SetVertexColor(1, 0.82, 0, 0.3)

local fontLabel = config:CreateFontString(nil, "OVERLAY", "GameFontNormal")
fontLabel:SetPoint("TOPLEFT", 18, -455)
fontLabel:SetText("Text font")

local fontDropdown = CreateFrame("Frame", "PriestShieldVisualFontDropdown", config, "UIDropDownMenuTemplate")
fontDropdown:SetPoint("TOPLEFT", config, "TOPLEFT", 160, -444)
UIDropDownMenu_SetWidth(fontDropdown, 200)
UIDropDownMenu_Initialize(fontDropdown, function(self, level)
    RefreshAvailableTextFonts()
    for _, key in ipairs(textFontKeys) do
        local option = textFontOptions[key]
        local info = UIDropDownMenu_CreateInfo()
        info.text = option.label
        info.value = key
        info.checked = db and db.textFont == key
        info.func = function()
            if not db then return end
            db.textFont = key
            UIDropDownMenu_SetSelectedValue(fontDropdown, key)
            UIDropDownMenu_SetText(fontDropdown, option.label)
            ApplyTextFont()
        end
        UIDropDownMenu_AddButton(info, level)
    end
end)

local textOutlineLabel = config:CreateFontString(nil, "OVERLAY", "GameFontNormal")
textOutlineLabel:SetPoint("TOPLEFT", 18, -497)
textOutlineLabel:SetText("Outline")

local textOutlineDropdown = CreateFrame("Frame", "PriestShieldVisualTextOutlineDropdown", config, "UIDropDownMenuTemplate")
textOutlineDropdown:SetPoint("TOPLEFT", config, "TOPLEFT", 160, -486)
UIDropDownMenu_SetWidth(textOutlineDropdown, 200)

local function RefreshTextOutlineControls()
    local option = textOutlines[db.textOutline] or textOutlines[defaults.textOutline]
    db.textOutline = option.key
    UIDropDownMenu_SetSelectedValue(textOutlineDropdown, option.key)
    UIDropDownMenu_SetText(textOutlineDropdown, option.label)
end

UIDropDownMenu_Initialize(textOutlineDropdown, function(_, level)
    for _, option in ipairs(textOutlineOptions) do
        local key = option.key
        local info = UIDropDownMenu_CreateInfo()
        info.text = option.label
        info.value = key
        info.checked = db and db.textOutline == key
        info.func = function()
            if not db then return end
            db.textOutline = key
            RefreshTextOutlineControls()
            ApplyTextFont()
        end
        UIDropDownMenu_AddButton(info, level)
    end
end)

local fontSizeLabel = config:CreateFontString(nil, "OVERLAY", "GameFontNormal")
fontSizeLabel:SetPoint("TOPLEFT", 18, -539)
fontSizeLabel:SetText("Text size")

local fontSizeInput = CreateFrame("EditBox", "PriestShieldVisualFontSizeInput", config, "InputBoxTemplate")
fontSizeInput:SetSize(48, 22)
fontSizeInput:SetPoint("TOPLEFT", 180, -533)
fontSizeInput:SetAutoFocus(false)
fontSizeInput:SetNumeric(true)
fontSizeInput:SetMaxLetters(2)
fontSizeInput:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
fontSizeInput:SetScript("OnEscapePressed", function(self)
    self:SetText(tostring(db.textFontSize or defaultFontSize))
    self:ClearFocus()
end)
fontSizeInput:SetScript("OnEditFocusLost", function(self)
    if not db then return end
    local size = tonumber(self:GetText())
    if not size then size = db.textFontSize or defaultFontSize end
    size = math.max(6, math.min(48, math.floor(size + 0.5)))
    db.textFontSize = size
    self:SetText(tostring(size))
    ApplyTextFont()
end)

local textPositionLabel = config:CreateFontString(nil, "OVERLAY", "GameFontNormal")
textPositionLabel:SetPoint("TOPLEFT", 18, -575)
textPositionLabel:SetText("Text position")

local function NormalizeTextOffset(value)
    return math.max(-1000, math.min(1000, math.floor((tonumber(value) or 0) + 0.5)))
end

local function CreateTextPositionInput(name, key, axis, x)
    local input = CreateFrame("EditBox", name, config, "InputBoxTemplate")
    input:SetSize(48, 22)
    input:SetPoint("TOPLEFT", x, -569)
    input:SetAutoFocus(false)
    -- Numeric-only edit boxes reject the minus sign needed for left/down offsets.
    input:SetNumeric(false)
    input:SetMaxLetters(6)
    local label = config:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("RIGHT", input, "LEFT", -8, 0)
    label:SetText(axis)
    input:SetScript("OnEditFocusLost", function(self)
        if not db then return end
        db[key] = NormalizeTextOffset(tonumber(self:GetText()) or db[key])
        self:SetText(tostring(db[key]))
        ApplyTextPosition()
    end)
    input:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    input:SetScript("OnEscapePressed", function(self)
        self:SetText(tostring(db and db[key] or 0))
        self:ClearFocus()
    end)
    return input
end

local textXInput = CreateTextPositionInput("PriestShieldVisualTextXInput", "textX", "X", 198)
local textYInput = CreateTextPositionInput("PriestShieldVisualTextYInput", "textY", "Y", 282)

local function RefreshTextPositionControls()
    db.textX = NormalizeTextOffset(db.textX)
    db.textY = NormalizeTextOffset(db.textY)
    textXInput:SetText(tostring(db.textX))
    textYInput:SetText(tostring(db.textY))
end

local function RefreshTextFontControls()
    RefreshAvailableTextFonts()
    local key = textFontOptions[db.textFont] and db.textFont or "default"
    db.textFont = key
    local size = tonumber(db.textFontSize) or defaultFontSize
    db.textFontSize = math.max(6, math.min(48, math.floor(size + 0.5)))
    UIDropDownMenu_SetSelectedValue(fontDropdown, key)
    UIDropDownMenu_SetText(fontDropdown, textFontOptions[key].label)
    fontSizeInput:SetText(tostring(db.textFontSize))
end

local function RefreshConfig()
    if not db then return end
    lock:SetChecked(db.locked)
    hideText:SetChecked(db.hideText)
    weakenedSoulCheck:SetChecked(db.weakenedSoulVisual)
    shieldDurationCheck:SetChecked(db.shieldDurationVisual)
    -- Loading controls is not a user edit and must not change the live meter.
    refreshingConfig = true
    scaleSlider:SetValue(db.scale)
    transparencySlider:SetValue(95 - db.transparency)
    curvatureSlider:SetValue(db.curvature)
    refreshingConfig = false
    RefreshMeterColorSwatch()
    RefreshTextColorSwatch()
    RefreshStyleControls()
    RefreshSegmentStyleControls()
    RefreshTextFontControls()
    RefreshTextOutlineControls()
    RefreshTextPositionControls()
end

local resetDefaults = CreateFrame("Button", "PriestShieldVisualResetDefaultsButton", config, "UIPanelButtonTemplate")
resetDefaults:SetSize(132, 24)
resetDefaults:SetPoint("LEFT", hideText, "LEFT", 168, 0)
resetDefaults:SetText("Reset to defaults")
resetDefaults:SetScript("OnClick", function()
    for key in pairs(db) do db[key] = nil end
    CopyDefaults()
    RefreshConfig()
    ApplySegmentStyle()
    ApplyMeterColor()
    ApplyTextFont()
    root:EnableMouse(not db.locked)
    editHint:SetShown(not db.locked)
    bottomHint:SetShown(not db.locked)
    LayoutSegments()
    RefreshWeakenedSoul()
    RefreshShieldDuration()
    if state.active and not db.hideText then
        UpdateAbsorb()
    else
        valueText:Hide()
    end
end)

local function AttachConfig(parent, compact)
    config:SetParent(parent)
    config:SetFrameStrata(parent:GetFrameStrata())
    config:ClearAllPoints()
    config:SetAllPoints(parent)
    heading:SetText("Priest Shield Visualizer")
    logo:ClearAllPoints()
    logo:SetPoint("TOPRIGHT", compact and -34 or -16, -8)
    local controlX = compact and 112 or 180
    local sliderWidth = compact and 150 or 220
    styleDropdown:SetPoint("TOPLEFT", config, "TOPLEFT", controlX - 20, -168)
    UIDropDownMenu_SetWidth(styleDropdown, compact and 155 or 200)
    segmentStyleDropdown:SetPoint("TOPLEFT", config, "TOPLEFT", controlX - 20, -204)
    UIDropDownMenu_SetWidth(segmentStyleDropdown, compact and 155 or 200)
    scaleSlider:SetPoint("TOPLEFT", config, "TOPLEFT", controlX, -252)
    scaleSlider:SetWidth(sliderWidth)
    transparencySlider:SetPoint("TOPLEFT", config, "TOPLEFT", controlX, -298)
    transparencySlider:SetWidth(sliderWidth)
    curvatureSlider:SetPoint("TOPLEFT", config, "TOPLEFT", controlX, -344)
    curvatureSlider:SetWidth(sliderWidth)
    meterColorButton:SetPoint("TOPLEFT", config, "TOPLEFT", controlX, -386)
    fontDropdown:SetPoint("TOPLEFT", config, "TOPLEFT", controlX - 20, -444)
    UIDropDownMenu_SetWidth(fontDropdown, compact and 155 or 200)
    textOutlineDropdown:SetPoint("TOPLEFT", config, "TOPLEFT", controlX - 20, -486)
    UIDropDownMenu_SetWidth(textOutlineDropdown, compact and 155 or 200)
    fontSizeInput:SetPoint("TOPLEFT", controlX, -533)
    textXInput:SetPoint("TOPLEFT", controlX + 18, -569)
    textYInput:SetPoint("TOPLEFT", controlX + 102, -569)
    textColorButton:SetPoint("TOPLEFT", config, "TOPLEFT", controlX, -612)
    resetDefaults:ClearAllPoints()
    -- One anchor keeps the button's normal height and aligns both control centers.
    resetDefaults:SetPoint("LEFT", hideText, "LEFT", compact and 162 or 168, 0)
    config:Show()
    RefreshConfig()
end

settingsPanel:SetScript("OnShow", function()
    miniMenu:Hide()
    miniMenuNotice:Hide()
    AttachConfig(settingsPanel, false)
end)
settingsPanel.OnRefresh = function()
    if settingsPanel:IsShown() then RefreshConfig() end
end
miniMenu:SetScript("OnShow", function()
    AttachConfig(miniMenu, true)
    miniMenuNotice:Show()
end)
miniMenu:SetScript("OnHide", function()
    miniMenuNotice:Hide()
    AttachConfig(settingsPanel, false)
end)

local function SetMiniMenuEscapeEnabled(enabled)
    local name = miniMenu:GetName()
    for index = #UISpecialFrames, 1, -1 do
        if UISpecialFrames[index] == name then
            if enabled then return end
            table.remove(UISpecialFrames, index)
        end
    end
    if enabled then table.insert(UISpecialFrames, name) end
end

local function UpdateMiniMenuLayer()
    local optionsShown = SettingsPanel and SettingsPanel:IsShown()
    local strata = optionsShown and "LOW" or "DIALOG"
    -- Blizzard closes all special windows when dismissing Options/game menus.
    -- The background mini menu must survive that shared closing pass.
    SetMiniMenuEscapeEnabled(not optionsShown)
    miniMenu:SetFrameStrata(strata)
    if config:GetParent() == miniMenu then
        config:SetFrameStrata(strata)
    end
end

-- Observe Blizzard closing Options without invoking its protected Close method.
EventRegistry:RegisterCallback("SettingsPanel.OnHide", function()
    -- Restore Escape handling after Blizzard finishes closing its other windows.
    C_Timer.After(0, function()
        if miniMenu:IsShown() then UpdateMiniMenuLayer() end
    end)
end, miniMenu)

local function OpenMiniMenu()
    if not db then return end
    UpdateMiniMenuLayer()
    miniMenu:Show()
end

local openMiniMenu = CreateFrame("Button", "PriestShieldVisualOpenMiniMenuButton", settingsPanel, "UIPanelButtonTemplate")
openMiniMenu:SetSize(150, 24)
openMiniMenu:SetPoint("TOPLEFT", 18, -686)
openMiniMenu:SetText("Open Mini Menu")
openMiniMenu:SetScript("OnClick", OpenMiniMenu)

LayoutSegments = function()
    local scale = db and db.scale or 1
    root:SetScale(scale)
    local transparency = db and db.transparency or 0
    local curvature = db and db.curvature or defaults.curvature
    root:SetAlpha(1 - transparency / 100)
    root:ClearAllPoints()
    local settings = db or defaults
    local horizontal = settings.style == "horizontal"
    local pixelsPerUnit = GetSegmentPixelsPerUnit()
    local option = segmentStyles[settings.segmentStyle] or segmentStyles[defaults.segmentStyle]
    local segmentWidth, segmentHeight = GetSegmentSize(pixelsPerUnit, option)
    ApplySegmentSampling(pixelsPerUnit, segmentWidth, segmentHeight)
    root:SetSize(horizontal and 280 or 160, horizontal and 160 or 280)
    root:SetPoint(settings.point or defaults.point, UIParent, settings.relativePoint or defaults.relativePoint, settings.x or 0, settings.y or -140)
    gate:SetSize(horizontal and STACK_HEIGHT or 120, horizontal and 120 or STACK_HEIGHT)
    gate:SetOrientation(horizontal and "HORIZONTAL" or "VERTICAL")
    gate:SetReverseFill(not horizontal)
    local tiltSegments = settings.segmentStyle == "chevron" or settings.segmentStyle == "curved"
    -- Keep rotated tips inside the clipping frame without changing Rectangles.
    local clipPadding = tiltSegments and BASE_WIDTH * math.sin(MAX_SEGMENT_TILT) or 0
    content:ClearAllPoints()
    content:SetPoint("TOPLEFT", gate, "TOPLEFT", horizontal and -clipPadding or 0, horizontal and 0 or clipPadding)
    content:SetPoint("BOTTOMRIGHT", gate, "BOTTOMRIGHT", horizontal and clipPadding or 0, horizontal and 0 or -clipPadding)
    local curveHeight = (SEGMENT_COUNT - 1) * SEGMENT_SPACING
    for i = 1, SEGMENT_COUNT do
        local t = (i - 1) / (SEGMENT_COUNT - 1)
        -- Rounding each offset creates isolated steps near the curve's midpoint.
        local x, y = GetCurvePoint(t, settings)
        local bar = segmentBars[i]
        bar:ClearAllPoints()
        -- Rotate the vertical layout clockwise: low indices stay on the left,
        -- so damage and expiration continue to remove the highest indices first.
        bar:SetSize(horizontal and segmentHeight or segmentWidth, horizontal and segmentWidth or segmentHeight)
        bar:SetPoint("CENTER", root, "CENTER", x, y)
        local rotation = 0
        if tiltSegments then
            -- dx/dy of the same curve used above; its normal gives the bar tilt.
            local slope = math.cos(math.pi * t) * BASE_RADIUS * 2 * curvature * math.pi / curveHeight
            rotation = -math.atan(slope) * SEGMENT_TILT_STRENGTH
            rotation = math.max(-MAX_SEGMENT_TILT, math.min(MAX_SEGMENT_TILT, rotation))
        end
        -- Horizontal assets are exact clockwise pixel rotations of the originals.
        -- Keep the same native tilt in both modes; adding 90 degrees here also
        -- transforms the non-square fill texture and distorts its proportions.
        segments[i]:SetRotation(rotation)
    end
    LayoutWeakenedSoul()
    LayoutShieldDuration()
    ApplyTextPosition()
    valueText:ClearAllPoints()
    editHint:ClearAllPoints()
    bottomHint:ClearAllPoints()
    if horizontal then
        valueText:SetPoint("RIGHT", valueGate, "RIGHT", 0, 0)
        valueText:SetJustifyH("RIGHT")
        editHint:SetPoint("BOTTOM", root, "TOP", 0, -24)
        bottomHint:SetPoint("TOP", root, "BOTTOM", 0, 24)
    else
        valueText:SetPoint("CENTER", valueClip, "CENTER", 1, 0)
        valueText:SetJustifyH("CENTER")
        editHint:SetPoint("BOTTOM", segmentBars[SEGMENT_COUNT], "TOP", 0, 7)
        bottomHint:SetPoint("TOP", valueGate, "BOTTOM", 0, -4)
    end
end

local function IsPWS(spellID)
    return type(spellID) == "number" and not IsSecret(spellID) and PWS_BASE_ABSORB[spellID] ~= nil
end

local function SetGateValue(value, rangeMax)
    -- Explicitly pass the cast-time range for protected values; otherwise use
    -- the numeric range captured while the amount is readable.
    local max = state.max or 1
    if IsSecret(rangeMax) then
        max = rangeMax
    elseif type(rangeMax) == "number" then
        max = rangeMax
    end
    if not IsSecret(max) then max = math.max(1, max) end
    pcall(gate.SetMinMaxValues, gate, 0, max)
    pcall(gate.SetValue, gate, value)
end

local function StopAnimations()
    animationSerial = animationSerial + 1
    for i = 1, SEGMENT_COUNT do
        local group = segments[i]._priestMeterAnimation
        if group then group:Stop() end
    end
    return animationSerial
end

local function FadeSegment(index, fromAlpha, toAlpha, duration, serial)
    local texture = segments[index]
    texture:SetAlpha(fromAlpha)
    local group = texture._priestMeterAnimation
    if not group then
        group = texture:CreateAnimationGroup()
        local alpha = group:CreateAnimation("Alpha")
        alpha:SetSmoothing("IN_OUT")
        group._alpha = alpha
        texture._priestMeterAnimation = group
    end
    group:Stop()
    group._alpha:SetFromAlpha(fromAlpha)
    group._alpha:SetToAlpha(toAlpha)
    group._alpha:SetDuration(duration)
    group:SetScript("OnFinished", function()
        if animationSerial == serial then
            texture:SetAlpha(toAlpha)
        end
    end)
    group:Play()
end

local function UpdateVisibleSegments(amount)
    if IsSecret(amount) or type(amount) ~= "number" then return end

    local maxAmount = state.max or 1
    if maxAmount <= 0 then return end

    -- Count only fully lost 5% chunks. A burst of damage can therefore fade
    -- several bars during this one update, while partial chunks leave bars whole.
    local lost = math.floor(((maxAmount - amount) / maxAmount) * SEGMENT_COUNT + 0.000001)
    local desired = math.max(0, math.min(SEGMENT_COUNT, SEGMENT_COUNT - lost))
    local previous = state.visibleSegments or SEGMENT_COUNT
    if desired < previous then
        local serial = animationSerial
        for index = previous, desired + 1, -1 do
            local currentAlpha = segments[index]:GetAlpha()
            if currentAlpha > 0 then
                FadeSegment(index, currentAlpha, 0, SEGMENT_FADE, serial)
            end
        end
    elseif desired > previous then
        -- A shield refresh may increase its value without a new cast event.
        local serial = animationSerial
        for index = previous + 1, desired do
            FadeSegment(index, segments[index]:GetAlpha(), 1, SEGMENT_FADE, serial)
        end
    end
    state.visibleSegments = desired
end

local function ApplySecretAbsorb(amount)
    local segmentValue = math.max(1, (state.max or 1) / SEGMENT_COUNT)
    local fadeBand = math.max(0.1, segmentValue * DAMAGE_FADE_FRACTION)
    for i = 1, SEGMENT_COUNT do
        local threshold = (i - 1) * segmentValue
        local bar = segmentBars[i]
        bar:SetMinMaxValues(threshold, threshold + fadeBand)
        if Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.ExponentialEaseOut then
            pcall(bar.SetValue, bar, amount, Enum.StatusBarInterpolation.ExponentialEaseOut)
        else
            pcall(bar.SetValue, bar, amount)
        end
    end
    SetGateValue(1, 1)
end

local function AnimateIn()
    local serial = StopAnimations()
    for i = 1, SEGMENT_COUNT do
        local delay = (i - 1) * (INTRO_DURATION - SEGMENT_FADE) / (SEGMENT_COUNT - 1)
        C_Timer.After(delay, function()
            if animationSerial == serial and state.active and i <= (state.visibleSegments or SEGMENT_COUNT) then
                FadeSegment(i, 0, 1, SEGMENT_FADE, serial)
            end
        end)
    end
end

local function AnimateOut(onComplete)
    local serial = StopAnimations()
    for i = 1, SEGMENT_COUNT do
        local index = SEGMENT_COUNT - i + 1
        local delay = (i - 1) * (OUTRO_DURATION - SEGMENT_FADE) / (SEGMENT_COUNT - 1)
        C_Timer.After(delay, function()
            if animationSerial == serial then
                FadeSegment(index, segments[index]:GetAlpha(), 0, SEGMENT_FADE, serial)
            end
        end)
    end
    C_Timer.After(OUTRO_DURATION, function()
        if animationSerial == serial and onComplete then onComplete() end
    end)
end

local function ClearSegments()
    StopAnimations()
    content:Hide()
    for i = 1, SEGMENT_COUNT do segments[i]:SetAlpha(0) end
    state.visibleSegments = 0
    SetGateValue(0)
    valueGate:SetValue(0)
end

local function ExpireTracking()
    if not state.active or state.expiring then return end
    state.expiring = true
    valueText:Hide()
    valueGate:SetValue(0)
    AnimateOut(function()
        state.active = false
        state.expiring = nil
        state.auraInstanceID = nil
        state.justCast = nil
        state.max = 1
        ClearSegments()
        valueText:Hide()
    end)
end

UpdateAbsorb = function()
    if not state.active or not UnitGetTotalAbsorbs then return end
    local amount = UnitGetTotalAbsorbs("player")
    if not IsSecret(amount) and amount == nil then
        ExpireTracking()
        return
    end

    pcall(valueGate.SetValue, valueGate, amount)
    pcall(valueText.SetFormattedText, valueText, "%d", amount)
    if db and db.hideText then
        valueText:Hide()
    else
        valueText:Show()
    end

    -- A few client builds expose the rendered digits even when the amount
    -- returned by UnitGetTotalAbsorbs is protected. Read those digits only
    -- after checking for a secret string; otherwise keep the native fallback.
    local visibleAmount
    if not IsSecret(amount) and type(amount) == "number" then
        visibleAmount = amount
    else
        local ok, renderedText = pcall(valueText.GetText, valueText)
        if ok and not IsSecret(renderedText) and type(renderedText) == "string" then
            visibleAmount = tonumber(renderedText)
        end
    end

    if visibleAmount == nil then
        if IsSecret(amount) then
            ApplySecretAbsorb(amount)
        else
            for i = 1, SEGMENT_COUNT do
                segmentBars[i]:SetMinMaxValues(0, 1)
                segmentBars[i]:SetValue(1)
            end
            SetGateValue(1, 1)
        end
        return
    end

    if state.justCast and visibleAmount > 0 then
        -- Capture the actual displayed capacity before measuring damage.
        state.max = visibleAmount
        state.justCast = nil
    end
    for i = 1, SEGMENT_COUNT do
        segmentBars[i]:SetMinMaxValues(0, 1)
        segmentBars[i]:SetValue(1)
    end
    SetGateValue(1, 1)
    UpdateVisibleSegments(visibleAmount)

    if visibleAmount <= 0 then
        valueText:Hide()
        if GetTime() - (state.startedAt or 0) >= 1 then ExpireTracking() end
    end
end

local function BeginTracking(spellID)
    if not IsPWS(spellID) then return end
    state.active = true
    state.expiring = nil
    state.spellID = spellID
    state.max = PWS_BASE_ABSORB[spellID]
    state.justCast = true
    state.visibleSegments = SEGMENT_COUNT
    state.startedAt = GetTime()
    state.expires = GetTime() + PWS_DURATION
    StopAnimations()
    for i = 1, SEGMENT_COUNT do
        segments[i]:SetAlpha(0)
        segmentBars[i]:SetMinMaxValues(0, 1)
        segmentBars[i]:SetValue(1)
    end
    SetGateValue(1, 1)
    content:Show()
    AnimateIn()
    UpdateAbsorb()
    local expectedExpiry = state.expires
    C_Timer.After(PWS_DURATION, function()
        if state.active and state.expires == expectedExpiry then
            ExpireTracking()
        end
    end)
end

local sentShieldCast
local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("UNIT_ABSORB_AMOUNT_CHANGED")
events:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
events:RegisterEvent("UNIT_SPELLCAST_SENT")
events:RegisterEvent("UNIT_AURA")
events:RegisterEvent("UI_SCALE_CHANGED")
events:RegisterEvent("DISPLAY_SIZE_CHANGED")
events:SetScript("OnEvent", function(_, event, unit, ...)
    if IsSecret(unit) then return end
    if event == "ADDON_LOADED" then
        local loadedName = unit
        if loadedName ~= ADDON_NAME then return end
        CopyDefaults()
        RefreshConfig()
        ApplySegmentStyle()
        ApplyMeterColor()
        ApplyTextFont()
        local category = Settings.RegisterCanvasLayoutCategory(settingsPanel, "Priest Shield Visualizer")
        Settings.RegisterAddOnCategory(category)
        root:EnableMouse(not db.locked)
        -- A UI reload recreates the frames; explicitly clear their visual
        -- state so stale status bar values can never appear as an active shield.
        for i = 1, SEGMENT_COUNT do
            segments[i]:SetAlpha(0)
            segmentBars[i]:SetMinMaxValues(0, 1)
            segmentBars[i]:SetValue(1)
        end
        state.active = false
        state.expiring = nil
        state.visibleSegments = 0
        content:Hide()
        SetGateValue(0, 1)
        valueGate:SetValue(0)
        valueText:Hide()
        editHint:SetShown(not db.locked)
        bottomHint:SetShown(not db.locked)
        LayoutSegments()
        RefreshWeakenedSoul()
        RefreshShieldDuration()
        UpdateShieldPresence()
        UpdateAbsorb()
    elseif event == "UNIT_ABSORB_AMOUNT_CHANGED" then
        if unit == "player" then
            UpdateShieldPresence()
            if shieldDurationState.active then RefreshShieldDuration() end
            UpdateAbsorb()
        end
    elseif event == "UNIT_SPELLCAST_SENT" then
        local target, castGUID, spellID = ...
        if unit == "player" and IsPWS(spellID) then
            sentShieldCast = nil
            if not IsSecret(target) and type(target) == "string" and target ~= "" and (UnitFullName or UnitName) then
                local ok, name, realm = pcall(UnitFullName or UnitName, "player")
                if ok and not IsSecret(name) and type(name) == "string" and not IsSecret(realm) then
                    local fullName = realm and realm ~= "" and name .. "-" .. realm or name
                    sentShieldCast = { guid = castGUID, self = target == name or target == fullName }
                end
            end
        end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        local castGUID, spellID = ...
        if unit == "player" and IsPWS(spellID) then
            local otherTarget = sentShieldCast and not IsSecret(castGUID) and not IsSecret(sentShieldCast.guid)
                and sentShieldCast.guid == castGUID and not sentShieldCast.self
            -- Recipient names are not reliable enough to veto a combat timer.
            -- Use the same successful shield-cast trigger as the segment meter.
            local inCombat = InCombatLockdown and InCombatLockdown()
            if not otherTarget or inCombat then
                StartCastTimers()
            end
            sentShieldCast = nil
            -- The line timers must start before any protected absorb rendering.
            BeginTracking(spellID)
        end
    elseif event == "UNIT_AURA" then
        local updateInfo = ...
        if unit == "player" then RefreshWeakenedSoul(updateInfo) end
        if unit == "player" then RefreshShieldDuration(updateInfo) end
        if unit == "player" and state.active and type(updateInfo) == "table" and not IsSecret(updateInfo) then
            local removed = updateInfo.removedAuraInstanceIDs
            if type(removed) == "table" and not IsSecret(removed) and state.auraInstanceID then
                for _, auraInstanceID in ipairs(removed) do
                    if not IsSecret(auraInstanceID) and auraInstanceID == state.auraInstanceID then
                        ExpireTracking()
                        break
                    end
                end
            end
            local added = updateInfo.addedAuras
            if type(added) == "table" and not IsSecret(added) then
                for _, aura in ipairs(added) do
                    if type(aura) == "table" and not IsSecret(aura) then
                        local spellID, auraInstanceID = aura.spellId, aura.auraInstanceID
                        if IsPWS(spellID) and not IsSecret(auraInstanceID) then
                            state.auraInstanceID = auraInstanceID
                        end
                    end
                end
            end
        end
        if unit == "player" then
            UpdateAbsorb()
        end
    else
        LayoutSegments()
        RefreshWeakenedSoul()
        RefreshShieldDuration()
        UpdateShieldPresence()
        UpdateAbsorb()
    end
end)

SLASH_PRIESTSHIELDVISUAL1 = "/psv"
SlashCmdList.PRIESTSHIELDVISUAL = function()
    if miniMenu:IsShown() then
        miniMenu:Hide()
    else
        OpenMiniMenu()
    end
end
