-- UsefulPlatesAndTooltips module DoTInfo: damage over time that no cast of yours puts on the target (WoW: Forever).
--
--   * Traps. Immolation Trap only arms when placed: the trap, not you, casts the DoT when an enemy walks in, so no
--     cast event says when or on whom. The DoT starts on the mob that takes the first plausible unmatched tick of
--     its school while the trap is armed. After Does It Die's springTrap (Joe Greive, MIT; see
--     LICENSE-DoesItDie.txt).
--   * Ignite (mage) and Deep Wounds (warrior). A critical hit lights them, and the client reports who was hit but
--     not who hit, so a crit counts as yours when you cast at that mob a moment before (or, for Deep Wounds, swing at
--     it while alone). The player is assumed to have the talent when their class can have it; when the talent tree
--     can be read and says no points, nothing is shown. Ignite pays 8% a point of the fire crit that lit it over 4 s
--     in two ticks (40% at 5 of 5); Deep Wounds 20% a point of the main hand's average weapon damage over 12 s in four
--     ticks (60% at 3 of 3). A crit on a running one rolls what it still owed into the new one (the beta client's
--     numbers, ElliotWood/Forever sim). Both start "waiting" for their first tick when the setting says so: the
--     attribution of a crit is a guess, the first tick proves it.
--
--   * Wyvern Sting. Cast at a known mob, but its DoT only starts when the sleep ends, and the client says nothing
--     about when. The DoT starts on that mob at the second hit of the sting's school one tick apart (see
--     springDelayed).
--   * Righteous Judgement (paladin rune, Season of Discovery). A critical Judgement or Crusader Strike lights a Holy
--     DoT worth 40% of the hit over its duration; Ignite's way, but only those two casts count, and only when the rune
--     is known.
--
-- Everything here is Forever only (Retail has no readable source for a hit).
local _, BIT = ...
local ns = BIT.Module("DoTInfo")

local P = {}
ns.ProcDots = P

local CAST_WINDOW = 3     -- seconds after a cast of yours at a mob in which its crit may be yours (projectiles)
local PENDING_WINDOW = 0.3 -- a crit can arrive just before the cast event that explains it
local FIRE_BITS = 4
local PHYSICAL = 1

local SPECS = {
    MAGE = { name = "Ignite", spellID = 412538, talentID = 11119, maxRank = 5, perRank = 0.08, duration = 4,
        interval = 2, school = 4, basis = "hit" },
    WARRIOR = { name = "Deep Wounds", spellID = 412609, talentID = 12834, maxRank = 3, perRank = 0.20, duration = 12,
        interval = 3, school = PHYSICAL, basis = "weapon", autoAttack = true },
    -- The rune's own text gives the share and the duration ("40% additional damage over 6 sec"); castSpells limits
    -- it to crits of those casts (their ids, resolved to names so every language works).
    PALADIN = { name = "Righteous Judgement", spellID = 440675, runeID = 440672, maxRank = 1, perRank = 0.40,
        interval = 2, school = 2, basis = "hit", anySchool = true, castSpells = { 20271, 2537 },
        window = 1.5, textPattern = "(%d+)%%[^%.]-over (%d+) sec" },
}

local armed          -- an armed trap or Nature's Grasp: { spellID, name, total, school, duration, interval, placedAt, expiresAt, grasp?, charges?, triggeredAt? }
local trapPreview    -- early target preview for armed trap / Nature's Grasp: { key, dot }
local TRAP_AURA_MIN_AGE = 0.1
local TRAP_MATCH_WINDOW = 0.45

-- Nature's Grasp (DoesItDie 192a6ac): buff casts Entangling Roots when a melee attack strikes the druid.
-- Shares the trap preview/spring machinery; only springs within `window` of triggeredAt + interval (so Wrath/Moonfire
-- Nature hits don't spring it early).
local GRASP = {
    spells = { ["Nature's Grasp"] = true },
    roots = "Entangling Roots",
    rankIDs = { 339, 1062, 5195, 5196, 9852, 9853 },
    procIDs = { 19975, 19974, 19973, 19972, 19971, 19970 },
    window = 0.75,
}
if ns.registerNameTable then ns.registerNameTable(GRASP.spells) end
local recent = {}    -- [mob key] = when you last cast at it
local lastCast       -- { key, at }
local pending        -- an unattributed crit, kept for a moment: { key, unit, amount, school, at }
local chains = {}    -- hits that may be a trap's ticks: [mob key] = { at = last, first = first, noisy = bool }
local delayed = {}   -- DoTs cast at a mob that start later (Wyvern Sting): [mob key] = { spellID, name, total, ... }
local delayedChains = {} -- the same kind of chain, for them
local castLog = {}   -- the spell ids of your last damaging casts, oldest first (the crit an Ignite is sized from)
-- The native aura segments (RogueAuras.lua) draw traps and delayed DoTs from the real aura: they set these flags and
-- Lua stops guessing their start from the hits. The sizes are still taken from the cast (P.NativeSize).
P.nativeTraps, P.nativeDelayed = false, false
P.sizes = {}         -- ["trap" | "delayed"] = { total, duration, interval } of the last such cast

local isSecret = BIT.IsSecret

local function I() return ns.Internals end

local function enabled()
    local internals = I()
    local settings = internals and internals.getDb()
    return settings ~= nil and settings.procDots ~= false
end

local function db() return I().getDb() end

local function trace(msg) I().trace(msg) end

local playerClass
local function spec()
    if not playerClass and type(UnitClass) == "function" then
        local ok, _, token = pcall(UnitClass, "player")
        if ok and not isSecret(token) and type(token) == "string" then playerClass = token end
    end
    local s = playerClass and SPECS[playerClass]
    if s and enabled() then return s end
end

-- The talent's rank: what the talent tree says (CastPrediction's reader, by spell id, which works even with that
-- module switched off); when the tree cannot be read, or does not list the talent, the maximum is assumed. A tree
-- that answers "no points" is believed.
local function rankOf(s)
    if s.runeID then
        -- A rune is either known or not: unknown API, unknown rune, no DoT.
        if type(IsPlayerSpell) ~= "function" then return 0 end
        local ok, known = pcall(IsPlayerSpell, s.runeID)
        return ok and not isSecret(known) and known and 1 or 0
    end
    local cast = BIT.modules and BIT.modules.CastPrediction
    local talents = type(cast) == "table" and cast.Talents
    if type(talents) == "table" and type(talents.NodeRank) == "function" then
        local ok, rank = pcall(talents.NodeRank, { s.talentID }, s.name)
        if ok and type(rank) == "number" and rank >= 0 then return math.min(rank, s.maxRank) end
    end
    return s.maxRank
end

local function fireSchool(school)
    if bit and bit.band then return bit.band(school, FIRE_BITS) ~= 0 end
    return school == FIRE_BITS or school == FIRE_BITS + 16
end

local function schoolMatches(s, school)
    if s.anySchool then return true end
    if s.school == FIRE_BITS then return fireSchool(school) end
    return school == s.school
end

---------------------------------------------------------------------------------------------
-- Ticks of a DoT this file starts: the same bookkeeping a matched tick gets in Core.lua
---------------------------------------------------------------------------------------------

local function recordTick(dot, amount, isCrit, index, now)
    local internals = I()
    dot.ticksSeen = dot.ticksSeen + 1
    dot.lastTickAmount, dot.lastTickShape, dot.lastTickCrit = amount, 1, isCrit
    dot.offBeatCandidate = nil
    if ns.Crit and amount > 0 then ns.Crit.Note(dot, isCrit) end
    local doubtful = ns.Amps and ns.Amps.Doubtful(dot)
    if not isCrit and amount > 0 and not doubtful then
        local factor = ns._tickFactor and ns._tickFactor(dot, index, now) or 1
        dot.tickSum = dot.tickSum + amount / factor
        dot.normalTicks = dot.normalTicks + 1
        internals.saveLearnedTick(dot)
    elseif doubtful and ns.Learn then
        ns.Learn.MarkAmpDoubt(dot)
    end
    return internals.anchorTick(dot, index, now)
end

---------------------------------------------------------------------------------------------
-- Traps & Nature's Grasp
---------------------------------------------------------------------------------------------

-- Consumes one charge of the armed trap / Nature's Grasp, clearing it when exhausted.
local function useTrap()
    if armed and armed.grasp and (armed.charges or 1) > 1 then
        armed.charges = armed.charges - 1
        armed.triggeredAt = nil
    else
        armed = nil
    end
    chains = {}
end

-- Earliest / latest window for the armed trap or Grasp's first tick:
-- Traps can fire any time after `placedAt + interval - slack`; Grasp only within `GRASP.window` of `triggeredAt + interval`.
local function firstTickInWindow(trap, now)
    if trap.grasp then
        if not trap.triggeredAt then return false end
        return math.abs(now - (trap.triggeredAt + trap.interval)) <= GRASP.window
    end
    return now >= trap.placedAt + trap.interval - TRAP_MATCH_WINDOW
end

-- Commits a newly sprung or preview-confirmed trap/Grasp DoT into dotsByTarget and meter learning.
local function commitTrapDot(key, dot, isGrasp)
    local internals = I()
    dot.targetKey = key
    internals.dotsByTarget[key] = internals.dotsByTarget[key] or {}
    internals.dotsByTarget[key][dot.name] = dot
    if ns.Learn then
        if isGrasp then
            -- Grasp's proc uses a separate spellID (19970-19975) from Entangling Roots (339..9853);
            -- mark Untracked so meter learning stays conservative if both share one meter bucket.
            ns.Learn.Untracked(dot.spellID)
        else
            ns.Learn.Cast(dot, 0, dot.name)
        end
    end
end

-- Confirms an active trap or Grasp preview on its first tick (amount == nil for hidden-amount combat hits).
local function confirmTrapPreview(key, unit, amount, school, isCrit, now)
    local preview = trapPreview
    if not preview or preview.key ~= key or preview.dot.school ~= school then return false end
    local dot = preview.dot
    local isGrasp = armed and armed.grasp
    local window = isGrasp and GRASP.window or TRAP_MATCH_WINDOW
    local reached = math.abs(now - (dot.appliedAt + dot.interval))
    if reached > window then return false end
    if amount ~= nil and amount ~= 0 then
        local internals = I()
        if db().ticks[dot.spellID] then
            if not internals.plausibleTickAmount(dot, amount, isCrit, 1, now) then return false end
        else
            local share = dot.total / dot.totalTicks
            local low, high = share * 0.5, share * 2.5
            if isCrit then low, high = low * 1.3, high * 2.3 end
            if amount < low or amount > high then return false end
        end
    end
    local placedAt = armed and armed.placedAt
    trapPreview = nil
    useTrap()
    commitTrapDot(key, dot, isGrasp)
    local tickIndex
    if amount == nil then
        dot.ticksSeen = 1
        dot.lastTickAmount, dot.lastTickShape, dot.lastTickCrit = 0, 1, false
        tickIndex = I().anchorTick(dot, 1, now)
    else
        tickIndex = recordTick(dot, amount, isCrit, 1, now)
    end
    trace(string.format("%s %s: first tick %d/%d on %s, %.1fs after %s (preview confirmed%s)",
        isGrasp and "GRASP" or "TRAP", dot.name, tickIndex, dot.totalTicks, unit,
        placedAt and (now - placedAt) or 0, isGrasp and "cast" or "placing",
        amount == nil and ", hidden" or string.format(", %d%s", amount, isCrit and " CRIT" or "")))
    return true
end

-- Placing a trap: arms it (a new Fire trap replaces the armed one; Explosive Trap does too, see NoteCast).
-- Returns true when the cast was a trap and is handled.
function P.ArmTrap(spellID, name, desc, total, school, duration, statedInterval)
    if not I() or not ns.TRAP_DOTS[name] then return false end
    if not enabled() then return true end -- switched off: the cast is still not a DoT on the target
    local now = GetTime()
    local interval = statedInterval or 3
    P.sizes.trap = { total = total, duration = duration, interval = interval }
    if P.nativeTraps then
        armed, trapPreview, chains = nil, nil, {}
        return true -- the aura segment shows it from the real application
    end
    local lifetime = type(desc) == "string" and not isSecret(desc) and tonumber(desc:match("[Tt]rap will exist for (%d+) min"))
    armed = { spellID = spellID, name = name, total = total, school = school, duration = duration,
        interval = interval, placedAt = now, expiresAt = now + (lifetime or 1) * 60 }
    trapPreview, chains = nil, {}
    local learned = db().ticks[spellID]
    trace(string.format("TRAP %s (id %d) armed: %.0f dmg over %ss, school %d, per-tick %s", name, spellID, total,
        duration, school, learned and ("learned " .. learned) or "from description"))
    return true
end

-- Nature's Grasp (druid buff): looks up the player's highest known Entangling Roots rank, parses its damage
-- using Core's parseDot, and arms Grasp with its charges and duration (45s default).
function P.ArmGrasp(spellID, name, desc)
    if not I() or not name or not GRASP.spells[name] then return false end
    if not enabled() then return true end
    local internals = I()
    local rootsName = GRASP.roots
    if C_Spell and type(C_Spell.GetSpellName) == "function" then
        local ok, localized = pcall(C_Spell.GetSpellName, GRASP.rankIDs[1])
        if ok and type(localized) == "string" and not isSecret(localized) and localized ~= "" then
            rootsName = localized
        end
    end
    local rootsID
    if C_Spell and type(C_Spell.GetSpellInfo) == "function" then
        local ok, info = pcall(C_Spell.GetSpellInfo, rootsName)
        if ok and type(info) == "table" and type(info.spellID) == "number" and not isSecret(info.spellID) then
            rootsID = info.spellID
        end
    end
    if not rootsID and type(IsPlayerSpell) == "function" then
        for i = #GRASP.rankIDs, 1, -1 do
            local ok, known = pcall(IsPlayerSpell, GRASP.rankIDs[i])
            if ok and known then rootsID = GRASP.rankIDs[i]; break end
        end
    end
    rootsID = rootsID or GRASP.rankIDs[1]
    local rName, rDesc = internals.spellNameAndDescription(rootsID)
    local total, parsedSchool, duration, statedInterval = internals.parseDot(rDesc)
    if not total or not duration then
        trace("GRASP skipped: could not read " .. tostring(rootsName) .. " (id " .. tostring(rootsID) .. ")")
        return true
    end
    local now = GetTime()
    local interval = statedInterval or internals.defaultTickInterval or 3
    local school = parsedSchool or (internals.schoolByName and internals.schoolByName[rName or rootsName]) or 8
    local charges = type(desc) == "string" and not isSecret(desc) and tonumber(desc:match("(%d+) charges")) or 1
    local lasts = type(desc) == "string" and not isSecret(desc) and tonumber(desc:match("[Ll]asts (%d+) sec")) or 45
    armed = {
        spellID = rootsID, name = rName or rootsName, total = total, school = school,
        duration = duration, interval = interval, placedAt = now, expiresAt = now + lasts,
        grasp = true, charges = charges,
    }
    trapPreview, chains = nil, {}
    trace(string.format("GRASP armed (%d charge%s, %ds): %s (id %d) %.0f dmg over %ss",
        charges, charges == 1 and "" or "s", lasts, armed.name, rootsID, total, duration))
    return true
end

-- UNIT_COMBAT on "player": a melee hit while Nature's Grasp is armed triggers its preview on the target.
function P.OnPlayerHit(action, school, now)
    if not I() or not enabled() then return nil end
    local trap = armed
    if not trap or not trap.grasp then return nil end
    now = now or GetTime()
    if now > trap.expiresAt then armed, trapPreview, chains = nil, nil, {}; return nil end
    if trap.triggeredAt then return nil end
    if action ~= "WOUND" and action ~= "ABSORB" and action ~= "BLOCK" then return nil end
    if not isSecret(school) and school ~= PHYSICAL then return nil end
    local key = I().unitKey("target")
    if not key then return nil end
    local ok, attackable = pcall(UnitCanAttack, "player", "target")
    if not ok or isSecret(attackable) or not attackable then return nil end
    trap.triggeredAt = now
    local dot = I().newDot(trap.spellID, trap.spellID, trap.name, trap.total, trap.school, trap.duration,
        trap.interval, now)
    dot.targetKey = key
    trapPreview = { key = key, dot = dot }
    trace(string.format("GRASP triggered by %s on player: previewing %s on %s (%.0f over %ss)",
        tostring(action), trap.name, key, trap.total, trap.duration))
    return key
end

-- An armed trap's (or triggered Grasp's) first tick: an unmatched hit of its school and a plausible size.
local function springTrap(key, unit, amount, school, isCrit, now)
    local trap = armed
    if not trap or school ~= trap.school then return false end
    if now > trap.expiresAt + trap.interval + 0.45 then armed = nil return false end
    if not firstTickInWindow(trap, now) then return false end
    local internals = I()
    local dot = internals.newDot(trap.spellID, trap.spellID, trap.name, trap.total, trap.school, trap.duration,
        trap.interval, now - trap.interval)
    dot.targetKey = key
    if amount ~= 0 then
        if db().ticks[trap.spellID] then
            if not internals.plausibleTickAmount(dot, amount, isCrit, 1, now) then return false end
        else
            local share = trap.total / dot.totalTicks
            local low, high = share * 0.5, share * 2.5
            if isCrit then low, high = low * 1.3, high * 2.3 end
            if amount < low or amount > high then return false end
        end
    end
    local isGrasp = trap.grasp
    trapPreview = nil
    useTrap()
    commitTrapDot(key, dot, isGrasp)
    local tickIndex = recordTick(dot, amount, isCrit, 1, now)
    trace(string.format("%s %s sprung on %s: first tick %d%s %.1fs after %s (tick %d/%d)",
        isGrasp and "GRASP" or "TRAP", trap.name, unit, amount, isCrit and " CRIT" or "",
        now - trap.placedAt, isGrasp and "cast" or "placing", tickIndex, dot.totalTicks))
    return true
end

-- UNIT_AURA (target): an armed trap has likely fired, one interval before its first damage tick (DoesItDie PR #38).
-- Kept in trapPreview (out of dotsByTarget) until the first tick confirms it; if none lands, dropped and trap stays armed.
function P.StartTrapPreview()
    if not I() or not enabled() or P.nativeTraps then return false end
    local trap = armed
    if not trap or trap.grasp or trapPreview then return false end
    local now = GetTime()
    if now - trap.placedAt < TRAP_AURA_MIN_AGE then return false end
    if now > trap.expiresAt then armed = nil return false end
    local key = I().unitKey("target")
    if not key then return false end
    if trap.noPreview and trap.noPreview[key] then return false end
    local dot = I().newDot(trap.spellID, trap.spellID, trap.name, trap.total, trap.school, trap.duration,
        trap.interval, now)
    dot.targetKey = key
    trapPreview = { key = key, dot = dot }
    trace(string.format("TRAP %s fired (target aura) %.1fs after placing: showing %.0f over %ss from now",
        trap.name, now - trap.placedAt, trap.total, trap.duration))
    return true
end

local function expireTrapPreview(now)
    local p = trapPreview
    if not p then return false end
    local isGrasp = armed and armed.grasp
    local window = isGrasp and GRASP.window or TRAP_MATCH_WINDOW
    if now <= p.dot.appliedAt + p.dot.interval + window then return false end
    if isGrasp then
        trace(string.format("GRASP %s preview expired without a tick (resisted, broken, or indoors)", p.dot.name or "?"))
        useTrap()
    else
        trace(string.format("TRAP %s aura preview expired without a tick; trap stays armed", p.dot.name or "?"))
        if armed then
            armed.noPreview = armed.noPreview or {}
            armed.noPreview[p.key] = true
        end
    end
    trapPreview = nil
    return true
end

-- Returns the provisional trap preview dot for `key`, or nil (expiring it if its first tick never arrived).
function P.TrapPreviewFor(key)
    if not trapPreview then return nil end
    if expireTrapPreview(GetTime()) then return nil end
    return trapPreview.key == key and trapPreview.dot or nil
end

function P.HasActive(now)
    if armed and now < (armed.expiresAt or 0) + (armed.interval or 0) + TRAP_MATCH_WINDOW then return true end
    if trapPreview and trapPreview.dot and now < (trapPreview.dot.expiresAt or 0) then return true end
    return false
end

-- Single-tick hidden-amount trap/Grasp spring (DoesItDie PR #38 + 192a6ac): in Forever combat UNIT_COMBAT amounts
-- are secret, so an armed trap or triggered Grasp's first hit of its school in window starts the DoT.
local function springTrapHidden(key, unit, school, now)
    local trap = armed
    if not trap or school ~= trap.school then return false end
    local age = now - trap.placedAt
    if now > trap.expiresAt + trap.interval + TRAP_MATCH_WINDOW then
        trace(string.format("%s %s expired after %.0fs with no first tick", trap.grasp and "GRASP" or "TRAP", trap.name, age))
        armed, trapPreview, chains = nil, nil, {}
        return false
    end
    if not firstTickInWindow(trap, now) then return false end
    local internals = I()
    local dot = internals.newDot(trap.spellID, trap.spellID, trap.name, trap.total, trap.school, trap.duration,
        trap.interval, now - trap.interval)
    local isGrasp = trap.grasp
    trapPreview = nil
    useTrap()
    commitTrapDot(key, dot, isGrasp)
    dot.ticksSeen = 1
    dot.lastTickAmount, dot.lastTickShape, dot.lastTickCrit = 0, 1, false
    local tickIndex = internals.anchorTick(dot, 1, now)
    trace(string.format("%s %s sprung on %s (amount hidden): %.1fs after %s, tick %d/%d",
        isGrasp and "GRASP" or "TRAP", trap.name, unit, age, isGrasp and "cast" or "placing", tickIndex, dot.totalTicks))
    return true
end

-- Hits that may be one DoT's ticks, told by their rhythm alone (used when the client hides the tick sizes, and for a
-- DoT whose start nothing announces). Per mob, the chain keeps the last hit of the school: a hit one interval after it,
-- with no other hit of that school on that mob in between, completes the chain. Hits that come more often (someone
-- else's spells) mark it noisy and it never completes. Returns true and the first hit's time when it completes.
local HIDDEN_RHYTHM_SLACK = 0.3
local function chainStep(store, key, now, interval)
    for k, c in pairs(store) do
        if now - c.at > interval + HIDDEN_RHYTHM_SLACK then store[k] = nil end
    end
    local c = store[key]
    if not c then
        store[key] = { at = now, first = now }
        return false
    end
    if now - c.at < interval - HIDDEN_RHYTHM_SLACK then c.noisy = true return false end
    if c.noisy then store[key] = { at = now, first = now } return false end
    store[key] = nil
    return true, c.first
end

-- A DoT found by its rhythm: both hits count as its first two ticks, none of them teaches a size.
local function startFromChain(key, spellID, name, total, school, duration, interval, first, now)
    local internals = I()
    local dot = internals.newDot(spellID, spellID, name, total, school, duration, interval, first - interval)
    dot.targetKey = key
    internals.dotsByTarget[key] = internals.dotsByTarget[key] or {}
    internals.dotsByTarget[key][name] = dot
    for index, at in ipairs({ first, now }) do
        dot.ticksSeen = dot.ticksSeen + 1
        dot.lastTickCrit = true -- a tick nobody read: keeps the learned size and the swap check out of it
        dot.offBeatCandidate = nil
        internals.anchorTick(dot, index - 1, at) -- slots count from the first tick, as anchorTick expects
    end
    return dot
end

-- Cast at a known mob, DoT later (Wyvern Sting: it starts when the sleep ends, which nothing announces). Armed per
-- mob; the DoT starts on the second hit of its school one tick after the first. With readable amounts every hit must
-- also be of a plausible size. Another Nature DoT on that mob that nothing of yours explains can pass for it.
local DELAYED_LIFETIME = 45
function P.ArmDelayed(key, spellID, name, total, school, duration, interval)
    if not I() or not key then return end
    if not enabled() then return end
    local now = GetTime()
    P.sizes.delayed = { total = total, duration = duration, interval = interval }
    if P.nativeDelayed then return end -- the aura segment shows it from the real application
    delayed[key] = { spellID = spellID, name = name, total = total, school = school, duration = duration,
        interval = interval, castAt = now, expiresAt = now + DELAYED_LIFETIME }
    delayedChains[key] = nil
    trace(string.format("DELAYED %s (id %d) cast at %s: %.0f dmg over %ss once it wakes, school %d", name, spellID, key,
        total, duration, school))
end

local function springDelayed(key, unit, amount, school, isCrit, now)
    local d = delayed[key]
    if not d then return false end
    if now > d.expiresAt then delayed[key] = nil delayedChains[key] = nil return false end
    if school ~= d.school then return false end
    if amount ~= nil and amount ~= 0 then
        local share = d.total / math.max(1, math.floor(d.duration / d.interval + 0.5))
        local low, high = share * 0.5, share * 2.5
        if isCrit then low, high = low * 1.3, high * 2.3 end
        if amount < low or amount > high then return false end
    end
    local done, first = chainStep(delayedChains, key, now, d.interval)
    if not done then return false end
    delayed[key] = nil
    local dot = startFromChain(key, d.spellID, d.name, d.total, d.school, d.duration, d.interval, first, now)
    trace(string.format("DELAYED %s started on %s%s: hits %.1fs apart, ticks 1-2 of %d", d.name, unit,
        amount and amount ~= 0 and "" or " (amounts hidden or fully absorbed)", now - first, dot.totalTicks))
    return true
end

-- The same for an armed trap when the client hides the tick sizes (amounts secret, the school still readable): no
-- size can say which hit is the trap's, so the rhythm does. Another player's Fire DoT of the same rhythm on a mob while
-- a trap is armed can still pass for it: the size check that rules that out needs readable amounts.
function P.OnHiddenHit(key, unit, school, now)
    if not I() or not enabled() then return false end
    if delayed[key] and springDelayed(key, unit, nil, school, false, now) then return true end
    if confirmTrapPreview(key, unit, nil, school, false, now) then return true end
    if armed and springTrapHidden(key, unit, school, now) then return true end
    return false
end

---------------------------------------------------------------------------------------------
-- Ignite and Deep Wounds
---------------------------------------------------------------------------------------------

local function mainHandAverage()
    local sdi = BIT.modules and BIT.modules.SpellDamageInfo
    if type(sdi) == "table" and type(sdi.MainHandAverage) == "function" then
        local ok, value = pcall(sdi.MainHandAverage)
        if ok and type(value) == "number" and value > 0 then return value end
    end
end

-- Starts the DoT a crit lights (or rolls what the running one still owed into a new one).
local function light(s, key, amount, now)
    local internals = I()
    local rank = rankOf(s)
    if rank <= 0 then return false end
    local share, duration = s.perRank * rank, s.duration
    if s.textPattern and s.runeID then
        local ok, text = pcall(function() return C_Spell.GetSpellDescription(s.runeID) end)
        if ok and type(text) == "string" and not isSecret(text) then
            local pct, secs = text:match(s.textPattern)
            if tonumber(pct) and tonumber(secs) then share, duration = tonumber(pct) / 100, tonumber(secs) end
        end
    end
    if not duration then
        trace(string.format("PROC %s: crit of %d on %s but the rune's duration is unreadable", s.name, amount, key))
        return false
    end
    local base
    if s.basis == "hit" then
        base = amount * share
    else
        local weapon = mainHandAverage()
        if not weapon then
            trace(string.format("PROC %s: crit of %d on %s but the weapon damage is unreadable", s.name, amount, key))
            return false
        end
        base = weapon * share
    end
    local dots = internals.dotsByTarget[key]
    if not dots then
        dots = {}
        internals.dotsByTarget[key] = dots
    end
    local old = dots[s.name]
    local owed = old and internals.remainingDamage(old) or 0
    local dot = internals.newDot(s.spellID, nil, s.name, owed + base, s.school, duration, s.interval, now)
    dot.targetKey = key
    dot.unsure = true -- the crit's owner is a guess until the first tick lands
    dot.procDot = true
    dot.segmentOrder = old and old.segmentOrder
    dots[s.name] = dot
    trace(string.format("PROC %s on %s: %.0f%% (rank %d) of %s -> %.0f dmg over %ss%s", s.name, key, share * 100, rank,
        s.basis == "hit" and ("a crit of " .. amount) or "the main hand's average", owed + base, duration,
        owed > 0 and string.format(", %.0f still owed rolled in", owed) or ""))
    return true
end

-- The most recent of your last damaging casts whose id is in `ids` (an array), or nil.
function P.LastCastOf(ids)
    for index = #castLog, 1, -1 do
        for _, id in ipairs(ids) do
            if castLog[index] == id then return id end
        end
    end
    return nil
end

-- What the native aura segment of a proc DoT, trap or delayed DoT is sized with (the whole effect for one
-- application), or nil when it cannot be told. "trap" and "delayed" are the sizes of the last such cast; "proc" is
-- Ignite, Deep Wound or Righteous Judgement from the talent and your stats, with no crit read from a hit (the client
-- hides the amounts): a Deep Wound is a share of the main hand's average, an Ignite or Judgement a share of the crit
-- the last matching cast would deal (the expected hit from SpellDamageInfo, times 1.5 for a spell, 2 for a melee hit).
function P.NativeSize(kind)
    if kind == "trap" or kind == "delayed" then
        local size = P.sizes[kind]
        return size and size.total or nil
    end
    local s = spec()
    if not s then return nil end
    local rank = rankOf(s)
    if rank <= 0 then return nil end
    local share = s.perRank * rank
    if s.textPattern and s.runeID then
        local ok, text = pcall(function() return C_Spell.GetSpellDescription(s.runeID) end)
        if ok and type(text) == "string" and not isSecret(text) then
            local pct = text:match(s.textPattern)
            if tonumber(pct) then share = tonumber(pct) / 100 end
        end
    end
    if s.basis ~= "hit" then
        local weapon = mainHandAverage()
        return weapon and weapon * share or nil
    end
    local sdi = BIT.modules and BIT.modules.SpellDamageInfo
    if type(sdi) ~= "table" or type(sdi.Compute) ~= "function" then return nil end
    for index = #castLog, 1, -1 do
        local id = castLog[index]
        local listed = not s.castSpells
        for _, wanted in ipairs(s.castSpells or {}) do if wanted == id then listed = true end end
        if listed then
            local ok, view = pcall(sdi.Compute, id, false)
            local direct = ok and type(view) == "table" and type(view.direct) == "table" and view.direct or nil
            local school = type(view) == "table" and view.school
            if direct and tonumber(direct.min) and tonumber(direct.max)
                and (s.anySchool or type(school) ~= "number" or schoolMatches(s, school)) then
                local crit = type(school) == "number" and school == PHYSICAL and 2 or 1.5
                return (direct.min + direct.max) / 2 * crit * share
            end
        end
    end
    return nil
end

-- Whether a crit of this school on this mob may be yours.
local castNameCache = {}
local function castNames(s)
    local names = castNameCache[s]
    if not names then
        names = {}
        for _, id in ipairs(s.castSpells) do
            local ok, name = pcall(function() return C_Spell.GetSpellName(id) end)
            if ok and type(name) == "string" and not isSecret(name) then names[name] = true end
        end
        if next(names) then castNameCache[s] = names end
    end
    return names
end

local function mine(s, key, unit, now)
    if s.castSpells then
        -- Only a crit right after one of these casts, at this mob (or at the target when the cast named nobody).
        local c = lastCast
        if not c or not c.name or now - c.at > (s.window or CAST_WINDOW) then return false end
        if not castNames(s)[c.name] then return false end
        local targetKey = I().unitKey("target")
        return (c.key == key) or (c.key == nil and targetKey ~= nil and targetKey == key)
    end
    local at = key and recent[key]
    if at and now - at <= CAST_WINDOW then return true end
    local internals = I()
    local targetKey = internals.unitKey("target")
    if lastCast and now - lastCast.at <= CAST_WINDOW and (lastCast.key == nil or lastCast.key == key)
        and targetKey and targetKey == key then
        return true
    end
    -- Auto attacks have no cast event: alone, a physical crit on the target you are swinging at is yours.
    if s.autoAttack and targetKey and targetKey == key and type(IsCurrentSpell) == "function"
        and type(IsInGroup) == "function" then
        local okA, attacking = pcall(IsCurrentSpell, 6603)
        local okG, grouped = pcall(IsInGroup)
        if okA and okG and not isSecret(attacking) and not isSecret(grouped) and attacking and not grouped then
            return true
        end
    end
    return false
end

---------------------------------------------------------------------------------------------
-- Hooks called by Core.lua
---------------------------------------------------------------------------------------------

-- Every cast of yours at a mob (key may be nil). A new Fire trap, Explosive Trap included, replaces the armed one.
function P.NoteCast(key, spellID, name, desc)
    if not I() or not enabled() then return end
    local now = GetTime()
    if armed and not armed.grasp
        and (ns.FIRE_TRAPS[name] or (type(desc) == "string" and not isSecret(desc) and desc:find("Fire trap"))) then
        armed, trapPreview = nil, nil
        trace("TRAP disarmed by " .. tostring(name) .. " (only one Fire trap can be active)")
    end
    -- A cast with no readable recipient counts only when it deals damage: a self-buff must not open the window.
    if key or (type(desc) == "string" and not isSecret(desc) and desc:find("[Dd]amage")) then
        lastCast = { key = key, at = now, name = name }
        if type(spellID) == "number" then
            castLog[#castLog + 1] = spellID
            if #castLog > 8 then table.remove(castLog, 1) end
        end
    end
    for old, at in pairs(recent) do
        if now - at > 30 then recent[old] = nil end
    end
    if key then recent[key] = now end
    -- A crit that arrived a moment before this cast event.
    if pending and now - pending.at <= PENDING_WINDOW then
        local p = pending
        pending = nil
        local s = spec()
        if s and schoolMatches(s, p.school) and (key == nil or key == p.key)
            and (not s.castSpells or castNames(s)[name]) then
            light(s, p.key, p.amount, now)
        end
    end
end

-- Whether a hit of this kind could start something here, so Core.lua keeps it even where no DoT runs.
function P.Wants(isCrit, school)
    if not I() or not enabled() then return false end
    if armed and school == armed.school then return true end
    for _, d in pairs(delayed) do
        if d.school == school then return true end
    end
    if isCrit then
        local s = spec()
        return s ~= nil and schoolMatches(s, school)
    end
    return false
end

-- A hit no DoT claimed. Returns true when it started one (the display then flashes).
function P.OnUnmatchedHit(key, unit, amount, school, isCrit, now)
    if not I() or not enabled() then return false end
    if delayed[key] and springDelayed(key, unit, amount, school, isCrit, now) then return true end
    if confirmTrapPreview(key, unit, amount, school, isCrit, now) then return true end
    if armed and springTrap(key, unit, amount, school, isCrit, now) then return true end
    if not isCrit then return false end
    local s = spec()
    if not s or not schoolMatches(s, school) then return false end
    if mine(s, key, unit, now) then return light(s, key, amount, now) end
    pending = { key = key, unit = unit, amount = amount, school = school, at = now }
    return false
end

function P.Reset()
    armed, trapPreview, lastCast, pending = nil, nil, nil, nil
    recent, chains, delayed, delayedChains = {}, {}, {}, {}
end

function P.Housekeep(now)
    if not enabled() then
        if armed or trapPreview or lastCast or pending or next(recent) or next(chains) or next(delayed) or next(delayedChains) then
            P.Reset()
        end
        return
    end
    expireTrapPreview(now)
    if armed then
        if armed.grasp then
            if armed.triggeredAt and now > armed.triggeredAt + armed.interval + GRASP.window then
                trace("GRASP " .. armed.name .. " missed its first tick")
                useTrap()
            elseif not armed.triggeredAt and now > armed.expiresAt then
                armed, trapPreview, chains = nil, nil, {}
            end
        elseif now > armed.expiresAt + armed.interval + TRAP_MATCH_WINDOW then
            armed, trapPreview, chains = nil, nil, {}
        end
    end
    for key, d in pairs(delayed) do
        if now > d.expiresAt then delayed[key], delayedChains[key] = nil, nil end
    end
end
