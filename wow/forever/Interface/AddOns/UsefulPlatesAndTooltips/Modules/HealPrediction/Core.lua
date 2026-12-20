-- UsefulPlatesAndTooltips module HealPrediction: the incoming healing the client already knows,
-- drawn on Blizzard's unit frames as a segment that starts at the
-- health edge and reaches as far as the heal will (the classic heal-prediction look).
--
-- The number comes straight from the client (UnitGetIncomingHeals): on both clients this is the
-- native projection the raid frames themselves use, fed by the healer's own addon-visible casts
-- or by the game's own bookkeeping. Direct healing only redraws what the client reports; own
-- targeted HoTs are separate description-based estimates. Everything the client reports as a
-- secret value flows into StatusBar setters untouched, exactly like ShieldsInfo's absorb bars.
--
-- v1 draws the player's OWN incoming heals (UnitGetIncomingHeals(unit, "player")); the switch
-- "All healers" asks for the client's total (UnitGetIncomingHeals(unit)) instead, where the
-- client can tell. /upt healprobe prints what is readable right now.
local ADDON_NAME, BIT = ...
local ns = BIT.Module("HealPrediction")

local UPDATE_INTERVAL = 0.2

local DEFAULTS = {
    target = true,   -- the target frame
    player = true,   -- the player frame
    focus = true,
    targettarget = true,
    party = true,    -- classic and compact party frames
    raid = true,     -- raid frames (the compact container)
    nameplates = true, -- accessible nameplates (Blizzard, Plater, Platynator, EllesmereUI, etc.)
    allHealers = false, -- ask for the client's total instead of only your own heals
    fillColor = "green",
    fillOpacity = 55,
    fillTexture = "flat", -- the shared texture catalog (Core/Looks.lua), one per band
    otherTexture = "flat",
    hotTexture = "flat",
    showOthers = true,  -- the other healers' share, behind your own (needs the client to tell them apart)
    otherColor = "cyan",
    otherOpacity = 40,
    showHots = true,    -- your own heals over time, which the client's projection leaves out
    hotColor = "gold",
    hotOpacity = 40,
    hotWhole = true,    -- draw the whole healing a heal over time still has to do (not only the next hotHorizon seconds)
    hotHorizon = 4,     -- seconds of each heal over time drawn ahead, when hotWhole is off
    showFood = true,    -- the health the food you are eating still has to give, as one more heal over time on your frame
    showDrink = true,   -- the mana the drink you are drinking still has to give, on your mana bar
    heightPercent = 100, -- full interior height by default (matches DoTInfo / CastPrediction / Blizzard native)
    showText = false,   -- a small number at the segment's right end ("~120")
    debug = false,
}

local COLOR_PRESETS = {
    { id = "green",  label = "Green",  rgb = { 0.3, 1, 0.3 } },
    { id = "cyan",   label = "Cyan",   rgb = { 0.2, 0.9, 1 } },
    { id = "gold",   label = "Gold",   rgb = { 1, 0.85, 0.1 } },
    { id = "white",  label = "White",  rgb = { 1, 1, 1 } },
    { id = "purple", label = "Purple", rgb = { 0.7, 0.3, 1 } },
    { id = "black",  label = "Black",  rgb = { 0, 0, 0 } },
}
local COLOR_BY_ID = {}
for _, preset in ipairs(COLOR_PRESETS) do COLOR_BY_ID[preset.id] = preset.rgb end
-- The shared palette (Core/Looks.lua) is authoritative for every shared color name; a saved "#rrggbb" id is read by colorOf.
do
    for _, preset in ipairs(BIT.Looks and BIT.Looks.Palette or {}) do
        COLOR_BY_ID[preset.id] = preset.rgb
    end
end

local WHITE = "Interface\\Buttons\\WHITE8X8"

local settings
local function db() return settings end

local function print(msg)
    if BIT.SayModule then
        BIT.SayModule("HealPrediction", msg, "66ff99")
    elseif DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff66ff99HealPrediction|r: " .. tostring(msg))
    end
end

local warned = false
local function trace(msg)
    if settings and settings.debug then print(msg) end
end

local isSecret = BIT.IsSecret or function(v) return type(issecretvalue) == "function" and issecretvalue(v) or false end

local function ask(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if not ok then return nil end
    return a, b
end

-- How far ahead each of your heals over time is drawn: the whole healing it still has to do (its description's
-- total, running down as the ticks land), or, with "Whole remaining effect" off, only the next hotHorizon seconds.
-- The horizon used to be the only mode (4 s by default), which drew about one tick of a 12 s Rejuvenation.
function ns.HotHorizon()
    if not settings or settings.hotWhole ~= false then return math.huge end
    return tonumber(settings.hotHorizon) or 4
end

local function colorOf(id, opacityPercent)
    if BIT.Looks and BIT.Looks.Rgba then return BIT.Looks.Rgba(id, opacityPercent, "green") end
    local rgb = COLOR_BY_ID[id] or COLOR_BY_ID.green
    return rgb[1], rgb[2], rgb[3], (tonumber(opacityPercent) or 100) / 100
end
ns.ColorOf = colorOf

---------------------------------------------------------------------------------------------
-- The reading
---------------------------------------------------------------------------------------------

-- What the client says is coming to this unit from the player (allHealers: from everyone the
-- client tracks). nil when the API is missing or refused; a secret value is a value and is
-- returned untouched -- it only ever reaches the setters.
local function readIncoming(unit, allHealers)
    if type(UnitGetIncomingHeals) ~= "function" then return nil end
    local ok, v
    if allHealers then
        ok, v = pcall(UnitGetIncomingHeals, unit)
    else
        ok, v = pcall(UnitGetIncomingHeals, unit, "player")
    end
    if not ok then return nil end
    return v
end
ns.ReadIncoming = readIncoming

---------------------------------------------------------------------------------------------
-- The overlay: a clipping frame at the health edge, and the segment inside it
---------------------------------------------------------------------------------------------

-- healthBar -> { clip = Frame, bar = StatusBar, label = FontString, unit = unit }
local overlays = setmetatable({}, { __mode = "k" })

local function hideOverlay(o)
    if not o or not o.shown then return end
    o.shown = false
    pcall(o.clip.Hide, o.clip)
    if o.others then pcall(o.others.clip.Hide, o.others.clip) end
    if o.hot then pcall(o.hot.clip.Hide, o.hot.clip) end
end

local function usableBar(frame)
    if type(frame) ~= "table" then return nil end
    if type(frame.IsForbidden) == "function" then
        local ok, forbidden = pcall(frame.IsForbidden, frame)
        if not ok or forbidden then return nil end
    end
    return frame
end

-- The health bar's width, for the segment's own scale: the very same number the health bar
-- uses (the fill fraction is heal / maxHealth of the bar's whole width). A secret or missing
-- width falls back to 150, like DoTInfo's shine sweep does.
local function healthBarWidth(healthBar)
    local width = ask(healthBar.GetWidth, healthBar)
    if isSecret(width) or type(width) ~= "number" or width <= 0 or width == math.huge then return 150 end
    return width
end

local function healthBarHeight(healthBar)
    local height = ask(healthBar.GetHeight, healthBar)
    if isSecret(height) or type(height) ~= "number" or height <= 0 or height == math.huge then return 20 end
    return height
end

local function plainLevel(frame)
    local lvl = ask(frame.GetFrameLevel, frame)
    if isSecret(lvl) or type(lvl) ~= "number" then return 200 end
    return lvl
end

-- One band of the overlay: a clipping frame and the status bar inside it.
local function newLayer(parent, healthBar, levelOffset, withLabel)
    local clip = CreateFrame("Frame", nil, parent)
    clip:SetClipsChildren(true)
    clip:SetFrameLevel(plainLevel(healthBar) + levelOffset)
    local bar = CreateFrame("StatusBar", nil, clip)
    bar:SetStatusBarTexture(WHITE)
    -- The frame's own HealthBarMask keeps the segment inside the visible bar.
    if BIT.UI and BIT.UI.BarMask then BIT.UI.BarMask.ApplyToBar(bar, healthBar, true) end
    local layer = { clip = clip, bar = bar }
    if withLabel then
        layer.label = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        local font = (type(GameFontHighlightSmall) == "table" and type(GameFontHighlightSmall.GetFont) == "function"
            and GameFontHighlightSmall:GetFont()) or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
        pcall(layer.label.SetFont, layer.label, font, 10, "OUTLINE")
        layer.label:SetPoint("LEFT", bar:GetStatusBarTexture(), "RIGHT", 2, 0)
    end
    clip:Hide()
    return layer
end

local function plateHostFor(plate, healthBar)
    if type(plate) ~= "table" then return healthBar end
    local host = BIT.Plate and type(BIT.Plate.WidgetHost) == "function" and BIT.Plate.WidgetHost(plate) or plate
    if usableBar(host) then return host end
    return healthBar
end

-- Nameplates change strata/level dynamically (target selection, overlap): keep every band above
-- the health bar and below kill icons (+20).
local function keepPlateAbove(o, healthBar)
    if not o.isPlate then return end
    local strata = ask(healthBar.GetFrameStrata, healthBar)
    if isSecret(strata) or type(strata) ~= "string" then strata = nil end
    local lvl = plainLevel(healthBar)
    if o.barStrata == strata and o.barLevel == lvl then return end
    local function raise(layer, offset)
        if not layer then return end
        if strata and type(layer.clip.SetFrameStrata) == "function" then
            pcall(layer.clip.SetFrameStrata, layer.clip, strata)
        end
        if type(layer.clip.SetFrameLevel) == "function" then
            pcall(layer.clip.SetFrameLevel, layer.clip, lvl + offset)
        end
        if strata and type(layer.bar.SetFrameStrata) == "function" then
            pcall(layer.bar.SetFrameStrata, layer.bar, strata)
        end
        if type(layer.bar.SetFrameLevel) == "function" then
            pcall(layer.bar.SetFrameLevel, layer.bar, lvl + offset + 1)
        end
    end
    raise(o.others, 4)
    raise(o, 6)
    raise(o.hot, 8)
    o.barStrata, o.barLevel = strata, lvl
end

-- The overlay for one health bar, created once and reused: the other healers' band at the back, your own
-- direct heal over it, and your heals over time after the direct heal's end. Creation can run in combat,
-- where the client may refuse a child of a protected bar: the build is wrapped and nothing is
-- cached on failure, so the next tick retries. Nameplate overlays are parented to the plate's widget host
-- (not the native StatusBar) so they stay visible and remain creatable on plates in combat.
local function overlayFor(healthBar, plate)
    if type(healthBar) ~= "table" then return nil end
    if not usableBar(healthBar) then return nil end
    local isPlate = type(plate) == "table"
    local parent = isPlate and plateHostFor(plate, healthBar) or healthBar
    local o = overlays[healthBar]
    if o then
        if isPlate then
            o.isPlate = true
            if o.parent ~= parent then
                pcall(o.clip.SetParent, o.clip, parent)
                if o.others then pcall(o.others.clip.SetParent, o.others.clip, parent) end
                if o.hot then pcall(o.hot.clip.SetParent, o.hot.clip, parent) end
                o.parent = parent
                o.layoutSignature, o.barLevel, o.barStrata = nil, nil, nil
            end
        end
        return o
    end
    if not isPlate and ask(InCombatLockdown) == true and ask(healthBar.IsProtected, healthBar) == true then return nil end
    local ok, built = pcall(function()
        local others = newLayer(parent, healthBar, isPlate and 4 or 1, false)
        local own = newLayer(parent, healthBar, isPlate and 6 or 2, true)
        local hot = newLayer(parent, healthBar, isPlate and 8 or 3, false)
        return { clip = own.clip, bar = own.bar, label = own.label, others = others, hot = hot,
            parent = parent, isPlate = isPlate, unit = nil, height = nil, colors = nil }
    end)
    if not ok or type(built) ~= "table" then return nil end
    overlays[healthBar] = built
    return built
end

local function validRegion(r)
    return r ~= nil and (type(r) == "table" or type(r) == "userdata")
end

-- Anchors each band's clip cleanly after the previous band so own direct heals, other healers' share,
-- and your heals over time never bleed into one another, and crops overheal at the bar's right end.
local function layoutOverlay(o, healthBar, hasDirectHeal, hasOthers)
    local scaleRatio = 1
    if o.isPlate then
        local barScale = ask(healthBar.GetEffectiveScale, healthBar)
        local ownScale = ask(o.clip.GetEffectiveScale, o.clip)
        if not isSecret(barScale) and not isSecret(ownScale)
            and type(barScale) == "number" and barScale > 0
            and type(ownScale) == "number" and ownScale > 0 then
            scaleRatio = barScale / ownScale
        end
    end
    local width = healthBarWidth(healthBar) * scaleRatio
    local height = healthBarHeight(healthBar) * scaleRatio
    local topInset, bottomInset = 0, 0
    if BIT.Plate and type(BIT.Plate.BarInset) == "function" then
        topInset, bottomInset = BIT.Plate.BarInset(healthBar)
        topInset, bottomInset = topInset * scaleRatio, bottomInset * scaleRatio
    end
    local visibleHeight = math.max(2, height - topInset - bottomInset)
    local fraction = (tonumber(db().heightPercent) or 100) / 100
    local fullHeight = fraction >= 1
    local segmentHeight = math.max(2, math.floor(visibleHeight * fraction + 0.5))
    local signature = width .. ":" .. height .. ":" .. topInset .. ":" .. bottomInset .. ":" .. segmentHeight
        .. ":" .. tostring(fullHeight) .. ":" .. tostring(hasDirectHeal and true or false) .. ":" .. tostring(hasOthers and true or false)
    local fill = ask(healthBar.GetStatusBarTexture, healthBar)
    if isSecret(fill) then fill = nil end
    local ownFill = ask(o.bar.GetStatusBarTexture, o.bar)
    if isSecret(ownFill) then ownFill = nil end
    local othersFill = o.others and ask(o.others.bar.GetStatusBarTexture, o.others.bar) or nil
    if isSecret(othersFill) then othersFill = nil end
    if o.layoutSignature == signature and o.healthFill == fill and o.ownFill == ownFill and o.othersFill == othersFill then return end
    local hasFill = validRegion(fill)
    local hasOwnFill = hasDirectHeal and validRegion(ownFill)
    local hasOthersFill = hasOthers and validRegion(othersFill)
    -- Secret-safe: each anchor is the preceding fill's moving right edge; no Lua math on values.
    local function anchorClip(clip, after)
        clip:ClearAllPoints()
        if after then
            clip:SetPoint("TOPLEFT", after, "TOPRIGHT")
            clip:SetPoint("BOTTOMRIGHT", healthBar, "BOTTOMRIGHT")
        else
            clip:SetAllPoints(healthBar)
        end
    end
    -- Full height (100%) pins both TOPLEFT and BOTTOMLEFT to the visible interior (pixel-exact);
    -- partial height (< 100%) pins only TOPLEFT so SetHeight takes effect cleanly.
    local function sizeBar(layer, barAnchor, anchorPoint, yOffset)
        local anchor = barAnchor or layer.clip
        local point = anchorPoint or "TOPLEFT"
        layer.bar:ClearAllPoints()
        layer.bar:SetPoint("TOPLEFT", anchor, point, 0, yOffset ~= nil and yOffset or -topInset)
        layer.bar:SetWidth(width)
        if fullHeight then
            layer.bar:SetPoint("BOTTOMLEFT", anchor, point == "TOPRIGHT" and "BOTTOMRIGHT" or "BOTTOMLEFT", 0, bottomInset)
        else
            layer.bar:SetHeight(segmentHeight)
        end
    end
    anchorClip(o.clip, hasFill and fill or nil)
    sizeBar(o)
    if o.others then
        -- Other healers' StatusBar receives the total incoming heal (own + others, secret-safe), so it
        -- begins at o.clip's TOPLEFT (identical anchor to o.bar — zero vertical rounding drift) while
        -- its own clip begins at ownFill's right edge (zero overlap with own).
        if hasOwnFill then
            anchorClip(o.others.clip, ownFill)
            sizeBar(o.others, o.clip, "TOPLEFT")
        else
            anchorClip(o.others.clip, hasFill and fill or nil)
            sizeBar(o.others)
        end
    end
    if o.hot then
        -- After the furthest direct-heal edge: other healers' total when visible, else own direct heal, else health.
        local after = (hasOthersFill and othersFill) or (hasOwnFill and ownFill) or (hasFill and fill or nil)
        anchorClip(o.hot.clip, after)
        -- When anchored to othersFill/ownFill, clip TOPLEFT already sits at -topInset; only healthFill starts at y = 0.
        sizeBar(o.hot, nil, nil, (hasOthersFill or hasOwnFill) and 0 or -topInset)
    end
    o.layoutSignature, o.healthFill, o.ownFill, o.othersFill = signature, fill, ownFill, othersFill
end

local function paintLayer(layer, color, opacity, textureId)
    local r, g, b, a = colorOf(color, opacity)
    local entry = BIT.Looks and BIT.Looks.Texture(textureId or "flat") or nil
    -- A fade-in gradient is a trick of DoTInfo's fill, not a texture: a status bar's fill stays flat there.
    local path = entry and not entry.gradient and entry.path or WHITE
    local tiled = entry and not entry.gradient and entry.tiled or false
    if entry and entry.raw then r, g, b = 1, 1, 1 end -- a texture with colours of its own: only the opacity applies
    -- Repainting only when the look changed keeps the bar's shape mask on the fill between updates.
    local last = layer.paintKey
    if last and last[1] == path and last[2] == tiled and last[3] == r and last[4] == g and last[5] == b and last[6] == a then return end
    pcall(function()
        layer.bar:SetStatusBarTexture(path)
        local fill = layer.bar:GetStatusBarTexture()
        if fill then
            if tiled then
                fill:SetTexture(path, "REPEAT", "REPEAT")
                fill:SetHorizTile(true)
                fill:SetVertTile(true)
            else
                fill:SetHorizTile(false)
                fill:SetVertTile(false)
            end
        end
        layer.bar:SetStatusBarColor(r, g, b, a)
        if BIT.UI and BIT.UI.BarMask then BIT.UI.BarMask.Refresh(layer.bar) end -- the repaint may drop the shape mask
        layer.paintKey = { path, tiled, r, g, b, a } -- only a repaint that went through is remembered
    end)
end

local function paintOverlay(o)
    paintLayer(o, db().fillColor, db().fillOpacity, db().fillTexture)
    if o.others then paintLayer(o.others, db().otherColor, db().otherOpacity, db().otherTexture) end
    if o.hot then paintLayer(o.hot, db().hotColor, db().hotOpacity, db().hotTexture) end
end

-- Feeds one band: the value goes to the status bar untouched (it may be secret); a plain zero hides it.
local function setLayer(layer, maxHealth, value)
    if not layer then return end
    if value == nil or (not isSecret(value) and (type(value) ~= "number" or value <= 0)) then
        layer.clip:Hide()
        return
    end
    layer.bar:SetMinMaxValues(0, maxHealth)
    layer.bar:SetValue(value)
    layer.bar:Show()
    layer.clip:Show()
end

local function setLabel(o, incoming, hot, everyone)
    local amount
    if not isSecret(incoming) and (incoming == nil or type(incoming) == "number") then
        amount = (incoming or 0) + (hot or 0)
    end
    local shown = db().showText and amount and amount > 0
    o.label:SetShown(shown and true or false)
    if shown then
        o.label:ClearAllPoints()
        local anchorBar = (hot and hot > 0 and o.hot.bar)
            or (everyone and o.others and o.others.bar)
            or o.bar
        o.label:SetPoint("LEFT", anchorBar:GetStatusBarTexture(), "RIGHT", 2, 0)
        o.label:SetText(string.format("~%d", math.floor(amount + 0.5)))
    end
end

local function applyHealBar(o, healthBar, maxHealth, incoming, plainZero, everyone, hot)
    keepPlateAbove(o, healthBar)
    paintOverlay(o)
    layoutOverlay(o, healthBar, not plainZero, everyone ~= nil)
    -- Keep the direct band empty while only the other bands carry healing.
    if plainZero then
        o.bar:SetMinMaxValues(0, maxHealth)
        o.bar:SetValue(0)
        o.bar:Show()
        o.clip:Show()
    else
        setLayer(o, maxHealth, incoming)
    end
    setLayer(o.others, maxHealth, everyone)
    setLayer(o.hot, maxHealth, hot)
    setLabel(o, plainZero and 0 or incoming, hot, everyone)
    o.shown = true
end

-- One unit's incoming heals on one health bar. Secret-safe: the reading (plain or secret) is
-- fed only into SetMinMaxValues/SetValue; only a proven-plain zero hides the segment.
local function updateBar(unit, healthBar, enabled, plate)
    local o = type(healthBar) == "table" and overlays[healthBar] or nil
    if type(healthBar) ~= "table" or not enabled or isSecret(unit) or type(unit) ~= "string" then
        hideOverlay(o)
        return
    end
    if (unit == "target" or unit == "focus" or unit == "targettarget" or plate ~= nil) and type(UnitExists) == "function"
        and ask(UnitExists, unit) == false then
        hideOverlay(o)
        return
    end
    if type(UnitIsDeadOrGhost) == "function" then
        local ok, dead = pcall(UnitIsDeadOrGhost, unit)
        if ok and not isSecret(dead) and dead == true then hideOverlay(o) return end
    end
    local incoming = readIncoming(unit, db().allHealers)
    local plainZero = incoming == nil or (not isSecret(incoming) and (type(incoming) ~= "number" or incoming <= 0))
    -- The other healers' share: the client's total behind your own band (when "All healers" already
    -- draws the total in your color there is nothing to add).
    local everyone
    if db().showOthers ~= false and not db().allHealers then
        everyone = readIncoming(unit, true)
        if everyone ~= nil and not isSecret(everyone) and (type(everyone) ~= "number" or everyone <= 0) then
            everyone = nil
        end
    end
    -- Where the client cannot tell the healers apart the two readings are equal: nothing of theirs to show.
    if everyone ~= nil and not isSecret(everyone) and not isSecret(incoming) and type(incoming) == "number"
        and everyone <= incoming then
        everyone = nil
    end
    local hot = ns.Hots and ns.Hots.AmountFor(unit, ns.HotHorizon()) or nil
    if plainZero and everyone == nil and hot == nil then hideOverlay(o) return end
    local maxHealth = ask(UnitHealthMax, unit)
    if maxHealth == nil then hideOverlay(o) return end
    if not o or plate ~= nil then
        o = overlayFor(healthBar, plate)
        if not o then return end
    end
    o.unit = unit
    local ok, err = pcall(applyHealBar, o, healthBar, maxHealth, incoming, plainZero, everyone, hot)
    if not ok then
        o.layoutSignature = nil
        o.shown = true
        hideOverlay(o)
        if o.lastError ~= err then
            o.lastError = err
            trace("ERROR in display update: " .. tostring(err))
            print("Display error: " .. tostring(err))
        end
    end
end
ns.UpdateBar = updateBar

---------------------------------------------------------------------------------------------
-- Which frames to draw on (the same representations ShieldsInfo supports)
---------------------------------------------------------------------------------------------

local function playerBar()
    if BIT.Plate and BIT.Plate.UnitFrame then return select(2, BIT.Plate.UnitFrame("player")) end
    return type(_G.PlayerFrameHealthBar) == "table" and _G.PlayerFrameHealthBar or nil
end

local function targetBar()
    if BIT.Plate and BIT.Plate.UnitFrame then return select(2, BIT.Plate.UnitFrame("target")) end
    return type(_G.TargetFrameHealthBar) == "table" and _G.TargetFrameHealthBar or nil
end

local function focusBar()
    if BIT.Plate and BIT.Plate.UnitFrame then return select(2, BIT.Plate.UnitFrame("focus")) end
    return type(_G.FocusFrameHealthBar) == "table" and _G.FocusFrameHealthBar or nil
end

local function targetTargetBar()
    if BIT.Plate and BIT.Plate.UnitFrame then return select(2, BIT.Plate.UnitFrame("targettarget")) end
    local frame = _G.TargetFrameToT or (type(_G.TargetFrame) == "table" and _G.TargetFrame.totFrame)
    if type(frame) == "table" then
        local bar = frame.HealthBar or frame.healthbar or frame.healthBar
        if type(bar) == "table" then return bar end
    end
    return type(_G.TargetFrameToTHealthBar) == "table" and _G.TargetFrameToTHealthBar or nil
end

local function memberUnit(frame)
    local unit = frame and frame.unit or ask(frame.GetAttribute, frame, "unit")
    if isSecret(unit) or type(unit) ~= "string" then return nil end
    if unit:match("^party%d+$") or unit:match("^raid%d+$") then return unit end
    return nil
end

local function collectMember(frame, bars)
    if type(frame) ~= "table" then return end
    local ok = pcall(function()
        if type(frame.IsForbidden) == "function" and frame:IsForbidden() then error("forbidden") end
    end)
    if not ok then return end
    local unit = memberUnit(frame)
    if not unit then return end
    local bar = frame.HealthBar or frame.healthBar
    if type(frame.HealthBarContainer) == "table" and type(frame.HealthBarContainer.HealthBar) == "table" then
        bar = frame.HealthBarContainer.HealthBar
    end
    if type(bar) ~= "table" then return end
    bars[#bars + 1] = { unit = unit, bar = bar }
end

local function poolFrames(pool, bars)
    if type(pool) ~= "table" then return end
    local members = pool.unitFrames or pool.activeFrames
    if type(members) == "table" then
        for _, frame in pairs(members) do
            local unit = memberUnit(frame)
            if unit then
                local bar = frame.HealthBar or frame.healthBar
                if type(bar) == "table" then bars[#bars + 1] = { unit = unit, bar = bar } end
            end
        end
    end
end

-- Classic party frames, the PartyFrame pool, the compact party/raid members and the EUI raid
-- members: one bar is listed once no matter how many owners report it.
local function groupBars()
    local bars = {}
    for i = 1, 4 do
        local g = _G["PartyMemberFrame" .. i]
        local bar = g and (g.HealthBar or g.healthBar)
        if type(bar) ~= "table" then bar = _G["PartyMemberFrame" .. i .. "HealthBar"] end
        if type(bar) == "table" then bars[#bars + 1] = { unit = "party" .. i, bar = bar } end
    end
    local pf = _G.PartyFrame
    if type(pf) == "table" then poolFrames(pf.PartyMemberFramePool, bars) end
    local cpf = _G.CompactPartyFrame
    if type(cpf) == "table" and type(cpf.memberUnitFrames) == "table" then
        for _, frame in pairs(cpf.memberUnitFrames) do collectMember(frame, bars) end
    end
    local crc = _G.CompactRaidFrameContainer
    if type(crc) == "table" then
        if type(crc.memberUnitFrames) == "table" then
            for _, frame in pairs(crc.memberUnitFrames) do collectMember(frame, bars) end
        else
            poolFrames(crc, bars)
        end
    end
    if BIT.Plate and BIT.Plate.CollectGroupFrames then
        BIT.Plate.CollectGroupFrames(bars)
    end
    local seen, out = {}, {}
    for _, b in ipairs(bars) do
        if not seen[b.bar] then
            seen[b.bar] = true
            out[#out + 1] = b
        end
    end
    return out
end

local MAX_PLATES = 40
local PLATE_UNITS = {}
for i = 1, MAX_PLATES do PLATE_UNITS[i] = "nameplate" .. i end

local function nameplateHealthBar(plate)
    if not usableBar(plate) then return nil end
    if BIT.Plate and type(BIT.Plate.HealthBar) == "function" then
        local bar = BIT.Plate.HealthBar(plate)
        if type(bar) == "table" then return usableBar(bar) end
    end
    local uf = plate.UnitFrame
    if type(uf) == "table" then
        local container = uf.HealthBarsContainer
        local bar = (type(container) == "table" and (container.healthBar or container.HealthBar))
            or uf.healthBar or uf.HealthBar
        if type(bar) == "table" then return usableBar(bar) end
    end
    return nil
end

local function nameplateBars()
    local out, seenPlates, seenBars = {}, {}, {}
    if type(C_NamePlate) ~= "table" then return out end
    if type(C_NamePlate.GetNamePlateForUnit) == "function" then
        for i = 1, MAX_PLATES do
            local unit = PLATE_UNITS[i]
            if type(UnitExists) ~= "function" or ask(UnitExists, unit) == true then
                local plate = ask(C_NamePlate.GetNamePlateForUnit, unit)
                if usableBar(plate) and not seenPlates[plate] then
                    seenPlates[plate] = true
                    local bar = nameplateHealthBar(plate)
                    if bar and not seenBars[bar] then
                        seenBars[bar] = true
                        out[#out + 1] = { unit = unit, bar = bar, plate = plate }
                    end
                end
            end
        end
        return out
    end
    if type(C_NamePlate.GetNamePlates) ~= "function" then return out end
    local ok, plates = pcall(C_NamePlate.GetNamePlates)
    if not ok or type(plates) ~= "table" then return out end
    for _, plate in ipairs(plates) do
        if usableBar(plate) and not seenPlates[plate] then
            seenPlates[plate] = true
            local uf = plate.UnitFrame
            local unit = (type(uf) == "table" and (uf.unit or uf.displayedUnit)) or plate.namePlateUnitToken
            if not isSecret(unit) and type(unit) == "string" and unit ~= "" then
                local bar = nameplateHealthBar(plate)
                if bar and not seenBars[bar] then
                    seenBars[bar] = true
                    out[#out + 1] = { unit = unit, bar = bar, plate = plate }
                end
            end
        end
    end
    return out
end

---------------------------------------------------------------------------------------------
-- The mana a drink still has to give, on the player's mana bar
---------------------------------------------------------------------------------------------

-- The segment starts at the end of the current mana and runs on to what the drink will have restored, like the heal segment
-- on the health bar. It is a StatusBar anchored to the mana bar's fill (the maximum may be secret in combat; a StatusBar
-- takes it), clipped to the mana bar. Uses BIT.Plate.PowerBar (ElvUI, DaylightUI, EllesmereUI, Blizzard).
local manaOverlay -- { clip, bar, host }

local function usableManaBar(bar)
    return type(bar) == "table" and ask(bar.IsForbidden, bar) ~= true and ask(bar.IsVisible, bar) == true
        and ask(bar.GetObjectType, bar) == "StatusBar"
end

local function playerManaBar()
    if BIT.Plate and BIT.Plate.PowerBar then return BIT.Plate.PowerBar("player") end
    local frame = _G.PlayerFrame
    local content = type(frame) == "table" and frame.PlayerFrameContent
    local main = type(content) == "table" and content.PlayerFrameContentMain
    local area = type(main) == "table" and main.ManaBarArea
    local bar = type(area) == "table" and area.ManaBar
    if usableManaBar(bar) then return bar end
    if usableManaBar(_G.PlayerFrameManaBar) then return _G.PlayerFrameManaBar end
end

local function hideMana()
    if manaOverlay then manaOverlay.clip:Hide() end
end

local function updateMana()
    local amount = settings and settings.player ~= false and settings.showDrink ~= false and ns.Hots
        and ns.Hots.ManaFor("player", ns.HotHorizon()) or nil
    local host = amount and playerManaBar() or nil
    local fill = host and ask(host.GetStatusBarTexture, host) or nil
    if not fill then return hideMana() end
    if not manaOverlay then
        local clip = CreateFrame("Frame", nil, host)
        clip:SetClipsChildren(true)
        local bar = CreateFrame("StatusBar", nil, clip)
        bar:SetStatusBarTexture(WHITE)
        manaOverlay = { clip = clip, bar = bar }
    end
    local o = manaOverlay
    if o.host ~= host then
        o.clip:SetParent(host)
        o.clip:ClearAllPoints()
        o.clip:SetAllPoints(host)
        o.host = host
    end
    o.clip:SetFrameLevel(host:GetFrameLevel() + 2)
    local width = ask(host.GetWidth, host)
    local ok = pcall(function()
        o.bar:SetStatusBarColor(0.3, 0.6, 1, math.max(0.5, (tonumber(settings.hotOpacity) or 40) / 100))
        o.bar:ClearAllPoints()
        o.bar:SetPoint("TOPLEFT", fill, "TOPRIGHT")
        o.bar:SetPoint("BOTTOMLEFT", fill, "BOTTOMRIGHT")
        o.bar:SetWidth(type(width) == "number" and width > 0 and width or 100)
        o.bar:SetMinMaxValues(0, UnitPowerMax("player", 0))
        o.bar:SetValue(amount)
    end)
    o.clip:SetShown(ok)
end

local seenScratch = {}
local function updateAll()
    if not settings then return end
    local seen = seenScratch
    for k in pairs(seen) do seen[k] = nil end
    local pBar, tBar, fBar, ttBar = playerBar(), targetBar(), focusBar(), targetTargetBar()
    if type(pBar) == "table" then seen[pBar] = true end
    updateBar("player", pBar, settings.player)
    if type(tBar) == "table" then seen[tBar] = true end
    updateBar("target", tBar, settings.target)
    if type(fBar) == "table" then seen[fBar] = true end
    updateBar("focus", fBar, settings.focus)
    if type(ttBar) == "table" then seen[ttBar] = true end
    updateBar("targettarget", ttBar, settings.targettarget)
    if (settings.party or settings.raid) and (type(IsInGroup) ~= "function" or ask(IsInGroup) ~= false) then
        for _, entry in ipairs(groupBars()) do
            local isRaid = entry.kind == "raid" or (entry.kind == nil and entry.unit:match("^raid%d+$") ~= nil)
            local wanted
            if isRaid then wanted = settings.raid else wanted = settings.party end
            if type(entry.bar) == "table" then seen[entry.bar] = true end
            updateBar(entry.unit, entry.bar, wanted)
        end
    end
    if settings.nameplates then
        for _, entry in ipairs(nameplateBars()) do
            if type(entry.bar) == "table" then seen[entry.bar] = true end
            updateBar(entry.unit, entry.bar, settings.nameplates, entry.plate)
        end
    end
    -- Replaced primary bars, departed group bars and hidden nameplates must all leave the display.
    -- (the settings window's sample bar is not one of them: its overlay belongs to the preview, which draws and hides it itself)
    for healthBar, o in pairs(overlays) do
        if not seen[healthBar] and not o.sample then hideOverlay(o) end
    end
    local okMana, errMana = pcall(updateMana)
    if not okMana then
        hideMana()
        trace("ERROR in mana update: " .. tostring(errMana))
    end
    if ns.afterRefresh then pcall(ns.afterRefresh) end
end
ns.UpdateAll = updateAll

---------------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------------

local UNIT_EVENTS = {
    UNIT_HEAL_PREDICTION = true,
    UNIT_HEALTH = true,
    UNIT_MAXHEALTH = true,
}

local function migrateSettings(s)
    if type(s) ~= "table" then return end
    if s.heightDefaultVersion ~= 1 then
        if s.heightPercent == 45 then s.heightPercent = 100 end
        s.heightDefaultVersion = 1
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("GROUP_ROSTER_UPDATE")
frame:RegisterEvent("PLAYER_TARGET_CHANGED")
frame:RegisterEvent("PLAYER_FOCUS_CHANGED")
frame:RegisterEvent("NAME_PLATE_UNIT_ADDED")
frame:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
for event in pairs(UNIT_EVENTS) do frame:RegisterEvent(event) end

frame:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON_NAME then return end
        if BIT.ShouldRun and not BIT.ShouldRun("HealPrediction") then
            ns.off = true
            self:UnregisterAllEvents()
            self:SetScript("OnUpdate", nil)
            return
        end
        settings = BIT.Settings("HealPrediction", DEFAULTS)
        migrateSettings(settings)
        ns.settings = settings
        updateAll()
        self:UnregisterEvent("ADDON_LOADED")
        return
    end
    if not settings then return end
    if event == "NAME_PLATE_UNIT_REMOVED" then
        if type(C_NamePlate) == "table" and type(C_NamePlate.GetNamePlateForUnit) == "function" and type(arg1) == "string" then
            local plate = ask(C_NamePlate.GetNamePlateForUnit, arg1)
            local bar = nameplateHealthBar(plate)
            if bar then hideOverlay(overlays[bar]) end
        end
        return
    end
    if event == "NAME_PLATE_UNIT_ADDED" then
        if settings.nameplates then updateAll() end
        return
    end
    if UNIT_EVENTS[event] then
        -- The events fire for every unit and every change; one bounded pass on the tick keeps
        -- the group scans off the event path (a 40-man health tick storm stays cheap).
        if event == "UNIT_HEAL_PREDICTION" and ns.onHealPredictionEvent then
            ns.onHealPredictionEvent(arg1)
        end
        return
    end
    -- World, group, target or focus changes.
    updateAll()
end)

-- Periodic updates also advance HoTs and discover late or replaced frames.
local sinceUpdate = 0
frame:SetScript("OnUpdate", function(self, elapsed)
    if not settings then return end
    sinceUpdate = sinceUpdate + elapsed
    if sinceUpdate < UPDATE_INTERVAL then return end
    sinceUpdate = 0
    local ok, err = pcall(updateAll)
    if not ok and not warned then
        warned = true
        print("Update error (logged once): " .. tostring(err))
    end
end)
if BIT.Perf then BIT.Perf.Watch(frame, "OnEvent", "HealPrediction") end
if BIT.Perf then BIT.Perf.Watch(frame, "OnUpdate", "HealPrediction") end

---------------------------------------------------------------------------------------------
-- The probe: what the client answers right now
---------------------------------------------------------------------------------------------

local function probeValue(v)
    if v == nil then return "nil" end
    if isSecret(v) then return "secret" end
    if type(v) == "number" then return tostring(math.floor(v + 0.5)) end
    return "unknown"
end

function ns.Probe()
    local lines = {}
    lines[#lines + 1] = "UnitGetIncomingHeals " .. (type(UnitGetIncomingHeals) == "function" and "present" or "missing")
        .. "; C_UnitAuras " .. (type(C_UnitAuras) == "table" and "present" or "missing")
    local function line(unit)
        if type(UnitExists) == "function" then
            local ok, exists = pcall(UnitExists, unit)
            if not ok or not exists then return end
        end
        lines[#lines + 1] = string.format("%s: own %s, all %s, maxHealth %s", unit,
            probeValue(readIncoming(unit, false)), probeValue(readIncoming(unit, true)),
            probeValue(ask(UnitHealthMax, unit)))
    end
    line("player")
    line("target")
    for i = 1, 40 do
        local unit = "raid" .. i
        if type(UnitExists) == "function" then
            local ok, exists = pcall(UnitExists, unit)
            if not ok or not exists then break end
            line(unit)
        else
            break
        end
    end
    for i = 1, 4 do line("party" .. i) end
    for _, entry in ipairs(nameplateBars()) do
        local own = readIncoming(entry.unit, false)
        local all = readIncoming(entry.unit, true)
        local isTarget = ask(UnitIsUnit, entry.unit, "target") == true
        local hasIncoming = isSecret(own) or (type(own) == "number" and own > 0)
            or isSecret(all) or (type(all) == "number" and all > 0)
        if isTarget or hasIncoming then line(entry.unit) end
    end
    for _, text in ipairs(lines) do print(text) end
    return lines
end

local function findNameplateBar(unit)
    local plates = nameplateBars()
    for _, entry in ipairs(plates) do
        if unit == "nameplate" then
            if ask(UnitIsUnit, entry.unit, "target") == true then return entry.unit, entry.bar end
        elseif entry.unit == unit then
            return entry.unit, entry.bar
        end
    end
    if unit == "nameplate" and plates[1] then return plates[1].unit, plates[1].bar end
    return nil, nil
end

if BIT.RegisterCommand then
    BIT.RegisterCommand("healprobe", function() ns.Probe() end)
    -- ponytail: temporary HoT diagnosis; remove once the overlay is confirmed in game.
    BIT.RegisterCommand("healdebug", function(unit)
        if not unit or unit == "" then unit = "player" end
        local bars = { player = playerBar, target = targetBar, focus = focusBar, targettarget = targetTargetBar }
        local resolvedUnit, bar, enabledKey = unit, nil, unit
        if bars[unit] then
            bar = bars[unit]()
        elseif unit == "nameplate" or unit:match("^nameplate%d+$") then
            resolvedUnit, bar = findNameplateBar(unit)
            enabledKey = "nameplates"
            if not resolvedUnit then print("No matching nameplate visible.") return end
        else
            print("/upt healdebug player|target|focus|targettarget|nameplate")
            return
        end
        if not ns.Hots then print("Hots module not loaded") return end
        for _, text in ipairs(ns.Hots.Debug(resolvedUnit)) do print(text) end
        -- what the client itself projects for the unit (a HoT's next tick may be in it) and what the bar can show
        print(string.format("%s: client incoming own %s, all %s; health %s / %s; horizon used %s", resolvedUnit,
            probeValue(readIncoming(resolvedUnit, false)), probeValue(readIncoming(resolvedUnit, true)),
            probeValue(ask(UnitHealth, resolvedUnit)), probeValue(ask(UnitHealthMax, resolvedUnit)),
            tostring(ns.HotHorizon())))
        local o = type(bar) == "table" and overlays[bar] or nil
        local function safe(value)
            if isSecret(value) then return "SECRET" end
            return tostring(value)
        end
        local function shown(f) local ok, v = pcall(f.IsShown, f) return ok and safe(v) or "?" end
        print(string.format("%s bar=%s width=%s overlay=%s enabled=%s", resolvedUnit, tostring(bar),
            type(bar) == "table" and safe(ask(bar.GetWidth, bar)) or "-", o and "yes" or "no", tostring(settings and settings[enabledKey])))
        if o and o.label then
            local okText, text = pcall(o.label.GetText, o.label)
            print("number label: shown=" .. shown(o.label) .. " text=" .. (okText and safe(text) or "?")
                .. " (Show a number: " .. tostring(settings and settings.showText) .. ")")
        end
        if o and o.hot then
            local ok, v = pcall(o.hot.bar.GetValue, o.hot.bar)
            local okW, w = pcall(o.hot.clip.GetWidth, o.hot.clip)
            print(string.format("hot layer: clip shown=%s bar shown=%s value=%s clipWidth=%s", shown(o.hot.clip),
                shown(o.hot.bar), ok and safe(v) or "?", okW and safe(w) or "?"))
        end
    end)
end

-- The settings tab's sample: the very same overlay, on a mock bar, with plain numbers.
-- flag: the setting that switches this frame on ("target" by default; "player", "party" ... for the preview's other mocks)
function ns.DrawSample(healthBar, maxHealth, heal, others, hot, flag)
    if not settings then return false end
    local o = overlayFor(healthBar)
    if not o then return false end
    o.sample = true
    if settings[flag or "target"] == false then
        hideOverlay(o)
        return true
    end
    local incoming = settings.allHealers and others or heal
    local everyone = settings.showOthers ~= false and not settings.allHealers and others or nil
    if everyone ~= nil and (everyone <= 0 or (type(incoming) == "number" and everyone <= incoming)) then
        everyone = nil
    end
    local hasDirect = incoming ~= nil and incoming > 0
    local hasOthers = everyone ~= nil and everyone > 0
    local ok = pcall(function()
        paintOverlay(o)
        layoutOverlay(o, healthBar, hasDirect, hasOthers)
        setLayer(o, maxHealth, incoming)
        if not hasDirect then
            o.bar:SetMinMaxValues(0, maxHealth)
            o.bar:SetValue(0)
            o.bar:Show()
            o.clip:Show()
        end
        setLayer(o.others, maxHealth, everyone)
        local shownHot = settings.showHots ~= false and hot or nil
        setLayer(o.hot, maxHealth, shownHot)
        setLabel(o, incoming, shownHot, everyone)
        o.shown = true
    end)
    return ok
end

function ns.HideSample(healthBar)
    local o = overlays[healthBar]
    if o then hideOverlay(o) end
end

-- Shared with the options module.
ns._settings = function() return settings end
ns._defaults = function() return DEFAULTS end
ns._updateAll = updateAll
ns.DEFAULTS = DEFAULTS

if BIT.RegisterWaker then
    BIT.RegisterWaker("HealPrediction", function()
        if not settings and type(BIT.Settings) == "function" then
            settings = BIT.Settings("HealPrediction", DEFAULTS)
            migrateSettings(settings)
            ns.settings = settings
        end
    end)
end
