-- UsefulPlatesAndTooltips module DoTInfo: combat damage modifiers and per-mob immunity memory (WoW: Forever).
-- Ported from Does It Die (Joe Greive, MIT; see LICENSE-DoesItDie.txt):
--   * ns.Crit    — DoT tick crit tracking, character-sheet prior blend, and optional "Count crits" estimate factor.
--   * ns.Amps    — target damage-amplifying debuffs (Hemorrhage, Curse of the Elements, Improved Kidney Shot),
--                  avoid filtering, 30s unseen early-forget, and meter-learning doubt checks.
--   * ns.Talents — dynamic combat talent bonuses (Rend and Tear, Fire Power, Shadow and Flame, Arcane Power,
--                  Death Wish), shared hitFactor for Execute.lua, and PR #93 safe Rend and Tear migration.
--   * ns.Immune  — per-NPC-ID immunity memory when a DoT repeatedly drops without ticking or reporting IMMUNE.
--
-- Kept out of Core.lua to preserve modularity and stay under Lua 5.1's 200-local limit. Forever only.

local _, BIT = ...
local ns = BIT.Module("DoTInfo")

local PHYSICAL_SCHOOL = 1
local AMP_UNSEEN_SECONDS = 30
local IMMUNE_DROPS = 2
local MELEE_ONLY_AVOIDS = { DODGE = true, PARRY = true, DEFLECT = true }

local wipe = wipe or function(t) for k in pairs(t) do t[k] = nil end return t end

local isSecret = BIT.IsSecret

local function trace(msg)
    if ns.trace then ns.trace(msg) end
end

local function playerClass()
    if type(UnitClass) ~= "function" then return nil end
    local ok, _, token = pcall(UnitClass, "player")
    if ok and not isSecret(token) and type(token) == "string" then return token end
    return nil
end

---------------------------------------------------------------------------
-- Crits (ns.Crit)
---------------------------------------------------------------------------

local Crit = {
    spellMultiplier = 1.5,
    physicalMultiplier = 2,
    priorTicks = 10,
    keepTicks = 200,
    sheet = {},
    sheetReadAt = {},
}
ns.Crit = Crit

-- Character sheet crit chance (0-1) for a school: melee for Physical, else spell school crit.
-- Cached for 5 s so the last readable out-of-combat value survives combat when stats turn secret.
function Crit.SheetChance(school)
    local index = 0
    if school ~= PHYSICAL_SCHOOL then
        index = 2
        if type(school) == "number" then
            for i = 1, 6 do
                if school % (2 ^ (i + 1)) >= 2 ^ i then index = i + 1; break end
            end
        end
    end
    local now = GetTime()
    if not Crit.sheetReadAt[index] or now - Crit.sheetReadAt[index] > 5 then
        Crit.sheetReadAt[index] = now
        local ok, chance
        if index == 0 and type(GetCritChance) == "function" then
            ok, chance = pcall(GetCritChance)
        elseif index > 0 and type(GetSpellCritChance) == "function" then
            ok, chance = pcall(GetSpellCritChance, index)
        end
        if ok and not isSecret(chance) and type(chance) == "number" then
            Crit.sheet[index] = math.max(0, math.min(100, chance)) / 100
        end
    end
    return Crit.sheet[index] or 0
end

function Crit.Multiplier(school)
    return school == PHYSICAL_SCHOOL and Crit.physicalMultiplier or Crit.spellMultiplier
end

-- Empirical crit rate (0-1) for `name`, smoothed toward the character sheet's crit chance.
function Crit.Rate(name, school)
    local db = ns.db
    local seen = db and db.crits and name and db.crits[name]
    local ticks = seen and seen.ticks or 0
    local crits = seen and seen.crits or 0
    local prior = Crit.priorTicks
    return (crits + prior * Crit.SheetChance(school)) / (ticks + prior)
end

-- Records whether a tick crit; isCrit == nil means the flag was unreadable and is skipped.
function Crit.Note(dot, isCrit)
    local db = ns.db
    if not db or isCrit == nil or not dot or not dot.name then return end
    db.crits = db.crits or {}
    local seen = db.crits[dot.name]
    if not seen then
        seen = { ticks = 0, crits = 0 }
        db.crits[dot.name] = seen
    end
    seen.ticks = seen.ticks + 1
    if isCrit then seen.crits = seen.crits + 1 end
    if seen.ticks > Crit.keepTicks then
        seen.ticks, seen.crits = seen.ticks / 2, seen.crits / 2
    end
end

-- Expected remaining-damage multiplier: 1 unless "Count crits" is enabled.
function Crit.Factor(dot)
    local db = ns.db
    if not db or not db.countCrits or not dot then return 1 end
    return 1 + Crit.Rate(dot.name, dot.school) * (Crit.Multiplier(dot.school) - 1)
end

function Crit.Reset()
    if ns.db and ns.db.crits then wipe(ns.db.crits) end
    wipe(Crit.sheet)
    wipe(Crit.sheetReadAt)
end

---------------------------------------------------------------------------
-- Damage Amplifiers (ns.Amps)
---------------------------------------------------------------------------

local HEMORRHAGE_AFFECTS = { ["Garrote"] = true, ["Rupture"] = true }
local KIDNEY_AFFECTS = { ["Garrote"] = true, ["Rupture"] = true, ["Eviscerate"] = true }
local DAMAGE_AMPLIFIERS = {
    ["Hemorrhage"] = { bonus = 0.40, duration = 15, affects = HEMORRHAGE_AFFECTS, class = "ROGUE" },
    -- Forever's Curse of the Elements raises all Magic damage taken; bonusByID covers non-English clients.
    ["Curse of the Elements"] = {
        bonus = 0.04, duration = 300, magic = true, slot = "Curse", class = "WARLOCK", school = 32,
        bonusByID = { [440892] = 0.04, [1311676] = 0.06, [1311677] = 0.08, [1311680] = 0.10 },
    },
    -- Only one Warlock Curse per mob: other Curses overwrite Curse of the Elements without adding a bonus.
    ["Curse of Weakness"] = { bonus = 0, duration = 120, slot = "Curse", class = "WARLOCK", school = 32 },
    ["Curse of Recklessness"] = { bonus = 0, duration = 120, slot = "Curse", class = "WARLOCK", school = 32 },
    ["Curse of Tongues"] = { bonus = 0, duration = 30, slot = "Curse", class = "WARLOCK", school = 32 },
    ["Curse of Exhaustion"] = { bonus = 0, duration = 12, slot = "Curse", class = "WARLOCK", school = 32 },
    -- Improved Kidney Shot (PR #90): +5%/10% from poisons/attacks while stunned (2..6s by combo points).
    ["Kidney Shot"] = {
        bonus = 0, duration = 2, affects = KIDNEY_AFFECTS, class = "ROGUE",
        talent = "Improved Kidney Shot", perPoint = true,
    },
}

if ns.registerNameTable then
    ns.registerNameTable(HEMORRHAGE_AFFECTS)
    ns.registerNameTable(KIDNEY_AFFECTS)
    ns.registerNameTable(DAMAGE_AMPLIFIERS)
end

local Amps = {}
ns.Amps = Amps

local ampsByTarget = {} -- [targetKey] = { [slot] = { name, factor, affects, magic, school, appliedAt, expiresAt, ... } }
local lastAmpCast       -- { key, slot, amp, previous, at, landedAt }

local function ampCovers(amp, dot)
    if amp.magic then return type(dot.school) == "number" and dot.school ~= PHYSICAL_SCHOOL end
    return amp.affects ~= nil and dot.name ~= nil and amp.affects[dot.name] == true
end

local function parseAmplifier(desc, spec, spellID)
    local bonus, duration = spec.bonus, spec.duration
    if spec.bonusByID and spellID and not isSecret(spellID) and spec.bonusByID[spellID] then
        bonus = spec.bonusByID[spellID]
    end
    if type(desc) == "string" and not isSecret(desc) then
        local pct = tonumber(desc:match("(%d+)%%%s+increased")) or tonumber(desc:match("damage taken by (%d+)%%"))
        if pct and pct > 0 and pct <= 100 and spec.bonus > 0 then bonus = pct / 100 end
        local secs = tonumber(desc:match("[Ll]asts (%d+%.?%d*) sec"))
        local mins = tonumber(desc:match("for (%d+%.?%d*) min"))
        if not secs and mins then secs = mins * 60 end
        if secs and secs > 0 then duration = secs end
    end
    return 1 + bonus, duration
end

-- Whether an avoid on the mob can belong to an amplifier cast.
-- Melee amps (no school) take any avoid; spell amps ignore melee avoids and avoids in another known school.
function Amps.OwnsAvoid(spellSchool, action, school)
    if not spellSchool then return true end
    if MELEE_ONLY_AVOIDS[action] then return false end
    if type(school) == "number" and not isSecret(school) and school ~= spellSchool then return false end
    return true
end

function Amps.Has(key)
    return key ~= nil and ampsByTarget[key] ~= nil
end

function Amps.HasActive(now)
    if lastAmpCast and now - lastAmpCast.at < 2 then return true end
    for _, amps in pairs(ampsByTarget) do
        for _, amp in pairs(amps) do
            if not amp.forgotten and amp.expiresAt > now then return true end
        end
    end
    return false
end

function Amps.Factor(dot, when)
    local amps = dot and dot.targetKey and ampsByTarget[dot.targetKey]
    if not amps then return 1 end
    local at = when or GetTime()
    local factor = 1
    for _, amp in pairs(amps) do
        if not amp.forgotten and at <= amp.expiresAt and ampCovers(amp, dot) then
            factor = factor * amp.factor
        end
    end
    return factor
end

-- True when a bonus forgotten early (amp.forgotten) may still be active on this DoT's mob,
-- so ticks there must not teach unbuffed tick sizes until the debuff would have expired.
function Amps.Doubtful(dot)
    local amps = dot and dot.targetKey and ampsByTarget[dot.targetKey]
    if not amps then return false end
    for _, amp in pairs(amps) do
        if amp.forgotten and amp.factor ~= 1 and ampCovers(amp, dot) then return true end
    end
    return false
end

function Amps.OnCast(key, spellID, name, desc, avoidedAction, avoidedSchool, targetKey, comboPoints)
    if not key or not name then return false end
    local spec = DAMAGE_AMPLIFIERS[name]
    if not spec then return false end
    if spec.class and playerClass() ~= spec.class then return false end
    local talentBonus
    if spec.talent then
        talentBonus = ns.Talents and ns.Talents.BonusOf(spec.talent) or 0
        if talentBonus <= 0 then return false end
    end
    if avoidedAction and Amps.OwnsAvoid(spec.school, avoidedAction, avoidedSchool) then
        trace(string.format("AVOID %s right before %s; skipped", avoidedAction, name))
        return true
    end
    local now = GetTime()
    local factor, duration = parseAmplifier(desc, spec, spellID)
    if talentBonus then factor = 1 + talentBonus end
    if spec.perPoint then
        local pts = type(comboPoints) == "number" and comboPoints > 0 and comboPoints or 1
        duration = 1 + math.min(5, pts)
    end
    local slot = spec.slot or name
    ampsByTarget[key] = ampsByTarget[key] or {}
    local previous = ampsByTarget[key][slot]
    local amp = {
        name = name, factor = factor, affects = spec.affects, magic = spec.magic,
        school = spec.school, appliedAt = now, expiresAt = now + duration,
    }
    ampsByTarget[key][slot] = amp
    lastAmpCast = { key = key, slot = slot, amp = amp, previous = previous, at = now }
    trace(string.format("AMP %s (id %d): x%.2f for %gs%s", name, spellID, factor, duration,
        key ~= targetKey and (" on " .. tostring(key) .. ", the target when sent") or ""))
    return true
end

-- Amplifier multiplier for a single direct hit (Execute.lua: Eviscerate under Improved Kidney Shot,
-- Hammer of Wrath / SW:D / Shadowburn under Curse of the Elements).
function Amps.HitFactor(key, name, schoolMask, now, namesOut)
    local amps = key and ampsByTarget[key]
    if not amps then return 1 end
    now = now or GetTime()
    local factor = 1
    local probe = { name = name, school = schoolMask }
    for _, amp in pairs(amps) do
        if not amp.forgotten and now <= amp.expiresAt and amp.factor ~= 1 and ampCovers(amp, probe) then
            factor = factor * amp.factor
            if namesOut then namesOut[#namesOut + 1] = amp.name end
        end
    end
    return factor
end

function Amps.OnAvoided(key, action, school, now, window)
    if not lastAmpCast or lastAmpCast.key ~= key then return end
    if now - lastAmpCast.at > window then
        lastAmpCast = nil
    elseif not lastAmpCast.landedAt and Amps.OwnsAvoid(lastAmpCast.amp.school, action, school) then
        local amps = ampsByTarget[key]
        if amps and amps[lastAmpCast.slot] == lastAmpCast.amp then
            amps[lastAmpCast.slot] = lastAmpCast.previous
            if next(amps) == nil then ampsByTarget[key] = nil end
            trace(string.format("AVOID %s (school %s) right after %s; %s", action, tostring(school),
                lastAmpCast.amp.name, lastAmpCast.previous and "keeping the earlier one" or "dropped"))
        end
        lastAmpCast = nil
    end
end

-- Spell amplifiers deal no damage, so a hit on the mob only confirms non-spell amps (e.g. Hemorrhage).
function Amps.OnHit(key, now)
    if lastAmpCast and lastAmpCast.key == key and not lastAmpCast.landedAt and not lastAmpCast.amp.school then
        lastAmpCast.landedAt = now
    end
end

function Amps.Housekeep(now, dotsByTarget, isObservable, matchWindow)
    for key, amps in pairs(ampsByTarget) do
        local idle = dotsByTarget[key] == nil
        for slot, amp in pairs(amps) do
            if now > amp.expiresAt + matchWindow then
                amps[slot] = nil
                trace("EXPIRE " .. amp.name)
            elseif amp.forgotten then
                -- Kept until expiry only so Amps.Doubtful blocks learning on that mob.
            elseif not idle then
                amp.seenAt = now
            elseif not amp.checkedAt or now - amp.checkedAt >= 1 then
                amp.checkedAt = now
                if isObservable(key) then
                    amp.seenAt = now
                elseif now - (amp.seenAt or amp.appliedAt) > AMP_UNSEEN_SECONDS then
                    amp.forgotten = true
                    trace(string.format("FORGET %s: no DoTs on its mob and not seen for %ds",
                        amp.name, AMP_UNSEEN_SECONDS))
                end
            end
        end
        if next(amps) == nil then ampsByTarget[key] = nil end
    end
end

function Amps.ClearKey(key)
    if key then ampsByTarget[key] = nil end
end

function Amps.ClearPending()
    lastAmpCast = nil
end

function Amps.Reset()
    wipe(ampsByTarget)
    lastAmpCast = nil
end

---------------------------------------------------------------------------
-- Per-NPC-Type Immunity Memory (ns.Immune)
---------------------------------------------------------------------------

local Immune = {}
ns.Immune = Immune

function Immune.Key(targetKey, name)
    if not name or type(ns.npcID) ~= "function" then return nil end
    local npc = ns.npcID(targetKey)
    return npc and (npc .. ":" .. name) or nil
end

function Immune.CheckOnCast(dot, targetKey, name)
    local db = ns.db
    if not db or not dot then return end
    local ik = Immune.Key(targetKey, name)
    dot.immuneKey = ik
    if ik and dot.ticksSeen == 0 and db.immune and (db.immune[ik] or 0) >= IMMUNE_DROPS then
        dot.doubtful = true
        trace(string.format("IMMUNE? %s never ticked on this creature type before (%s): waiting for its first tick",
            name, ik))
    end
end

function Immune.Forget(dot)
    local db = ns.db
    local ik = dot and dot.immuneKey
    if ik and db and db.immune and db.immune[ik] then
        db.immune[ik] = nil
        trace("IMMUNE forgotten: " .. ik .. " took a tick")
    end
end

function Immune.NoteDrop(dot)
    local db = ns.db
    local ik = dot and dot.immuneKey
    if ik and db and not dot.avoided then
        db.immune = db.immune or {}
        db.immune[ik] = (db.immune[ik] or 0) + 1
        trace(string.format("IMMUNE %s: %d of %d drops", ik, db.immune[ik], IMMUNE_DROPS))
    end
end

function Immune.Reset()
    if ns.db and ns.db.immune then wipe(ns.db.immune) end
end

---------------------------------------------------------------------------
-- Dynamic Combat Talent Bonuses (ns.Talents, DoesItDie PR #89/#90/#93)
---------------------------------------------------------------------------
-- Delegates trait-tree reading to BIT.Talents (CastPrediction/Talents.lua) so
-- C_Traits is only walked in one place across the whole addon.

local Talents = {}
ns.Talents = Talents

local FIRE_SCHOOL = 4
local SHADOW_SCHOOL = 32

local SHADOW_FLAME_TRIGGERS = { ["Conflagrate"] = SHADOW_SCHOOL, ["Shadowburn"] = FIRE_SCHOOL }
local TALENT_CASTS = {
    ["Arcane Power"] = { class = "MAGE", spellID = 12042, bonus = 0.30, duration = 15, magic = true },
    ["Death Wish"]   = { class = "WARRIOR", spellID = 12292, bonus = 0.20, duration = 30, school = PHYSICAL_SCHOOL },
}
local TALENT_LIST = {
    { name = "Rend and Tear",        class = "DRUID",   ids = { 1223246 }, perRank = 0.03, maxRank = 5, kind = "bleeding" },
    { name = "Fire Power",           class = "MAGE",    ids = { 11124 },   perRank = 0.01, maxRank = 3, kind = "count", school = FIRE_SCHOOL, cap = 4 },
    { name = "Shadow and Flame",     class = "WARLOCK", ids = { 426316 },  perRank = 0.04, maxRank = 5, kind = "buff", duration = 20, triggers = SHADOW_FLAME_TRIGGERS },
    { name = "Improved Kidney Shot", class = "ROGUE",   ids = { 14174 },   perRank = 0.05, maxRank = 2, kind = "amp" },
}
local TALENT_BY_NAME = {}
for _, def in ipairs(TALENT_LIST) do TALENT_BY_NAME[def.name] = def end

-- Known Druid bleed spell IDs (all ranks whose learned sizes could have included Rend and Tear before PR #89).
local DRUID_BLEED_NAMES = { ["Rake"] = true, ["Rip"] = true, ["Lacerate"] = true, ["Pounce"] = true }
local MAGE_FIRE_DOT_NAMES = { ["Fireball"] = true, ["Pyroblast"] = true, ["Ignite"] = true }

if ns.registerNameTable then
    ns.registerNameTable(SHADOW_FLAME_TRIGGERS)
    ns.registerNameTable(TALENT_CASTS)
    ns.registerNameTable(DRUID_BLEED_NAMES)
    ns.registerNameTable(MAGE_FIRE_DOT_NAMES)
end

local activeBuffs = {} -- [slot] = { name, factor, school, magic, expiresAt }

local function talentRank(def)
    if not def then return nil, nil end
    if def.class and playerClass() ~= def.class then return 0, "otherClass" end
    if BIT.Talents and type(BIT.Talents.NodeRank) == "function" then
        return BIT.Talents.NodeRank(def.ids, def.name)
    end
    return nil, nil
end

function Talents.RankOf(name)
    return talentRank(TALENT_BY_NAME[name])
end

function Talents.BonusOf(name)
    local def = TALENT_BY_NAME[name]
    if not def then return 0 end
    local rank = talentRank(def)
    if not rank or rank <= 0 then return 0 end
    return math.min(rank, def.maxRank) * def.perRank
end

-- PR #93 safe one-time migration helper for Rend and Tear:
-- Never treats a rank-0 read ("tree0") or unreadable tree (nil) as final; rescales once on the first
-- positive rank, and corrects once more if a rank-1 IsPlayerSpell guess ("known") is later read for real ("tree").
-- Returns multiplier, newSavedEntry (or nil when nothing should be rescaled).
function Talents.MigrateRendAndTear(saved)
    local def = TALENT_BY_NAME["Rend and Tear"]
    if not def or playerClass() ~= "DRUID" then return nil end
    local rank, source = talentRank(def)
    if not rank or rank <= 0 or source == "tree0" then return nil end
    local factor = 1 + math.min(rank, def.maxRank) * def.perRank
    local guessed = (source == "known")
    if type(saved) ~= "table" then
        return 1 / factor, { factor = factor, guessed = guessed }
    end
    if saved.guessed and not guessed and type(saved.factor) == "number" and saved.factor > 0 then
        return saved.factor / factor, { factor = factor, guessed = false }
    end
    return nil
end

local function spellNameForTickKey(tickKey)
    local spellID = type(tickKey) == "number" and tickKey or tonumber(tostring(tickKey):match("^(%d+)"))
    return spellID and C_Spell and C_Spell.GetSpellName and BIT.SafeCall(C_Spell.GetSpellName, spellID) or nil
end

local function migrateRendAndTearTicks()
    local db = ns.db
    if not db or not db.ticks or playerClass() ~= "DRUID" then return end
    db.rendAndTearScaled = db.rendAndTearScaled or {}
    local by, entry = Talents.MigrateRendAndTear(db.rendAndTearScaled.ticks)
    if not by then return end
    db.rendAndTearScaled.ticks = entry
    if by == 1 then return end
    for tickKey, val in pairs(db.ticks) do
        local sname = type(val) == "number" and spellNameForTickKey(tickKey)
        if sname and DRUID_BLEED_NAMES[sname] then
            db.ticks[tickKey] = math.floor(val * by * 100 + 0.5) / 100
            trace(string.format("TALENT Rend and Tear: rescaled %s (%s) %.1f -> %.1f", sname, tostring(tickKey), val, db.ticks[tickKey]))
        end
    end
end

local function migrateFirePowerTicks()
    local db = ns.db
    if not db or not db.ticks or playerClass() ~= "MAGE" then return end
    if db.firePowerRelearned then return end
    if Talents.BonusOf("Fire Power") <= 0 then return end
    db.firePowerRelearned = true
    for tickKey in pairs(db.ticks) do
        local sname = spellNameForTickKey(tickKey)
        if sname and MAGE_FIRE_DOT_NAMES[sname] then
            db.ticks[tickKey] = nil
            if db.tickWeights then db.tickWeights[tickKey] = nil end
            trace(string.format("TALENT Fire Power: forgot learned tick for %s (%s) to relearn unbuffed", sname, tostring(tickKey)))
        end
    end
end

local function countFireDots(targetKey, when, includeDot)
    return type(ns._countEffects) == "function"
        and ns._countEffects(targetKey, FIRE_SCHOOL, nil, 4, when, includeDot, false) or 0
end

local function hasOwnBleed(targetKey, now)
    return type(ns._countEffects) == "function"
        and ns._countEffects(targetKey, PHYSICAL_SCHOOL, nil, 1, now, nil, false) > 0 or false
end

local function buffCovers(buff, schoolMask)
    if buff.magic then return type(schoolMask) == "number" and schoolMask ~= PHYSICAL_SCHOOL end
    return buff.school ~= nil and buff.school == schoolMask
end

function Talents.OnPlayerCast(spellID, name, now)
    if not name then return end
    now = now or GetTime()
    local class = playerClass()
    local castSpec = TALENT_CASTS[name]
    if not castSpec and type(spellID) == "number" and not isSecret(spellID) then
        for _, spec in pairs(TALENT_CASTS) do
            if spec.spellID == spellID then castSpec = spec; break end
        end
    end
    if castSpec and (not castSpec.class or castSpec.class == class) then
        activeBuffs[name] = {
            name = name, factor = 1 + castSpec.bonus,
            school = castSpec.school, magic = castSpec.magic,
            expiresAt = now + castSpec.duration,
        }
        trace(string.format("TALENT BUFF %s: x%.2f for %ds", name, 1 + castSpec.bonus, castSpec.duration))
        return
    end
    if class == "WARLOCK" then
        local targetSchool = SHADOW_FLAME_TRIGGERS[name]
        if targetSchool then
            local bonus = Talents.BonusOf("Shadow and Flame")
            if bonus > 0 then
                local slot = "Shadow and Flame:" .. targetSchool
                activeBuffs[slot] = {
                    name = "Shadow and Flame", factor = 1 + bonus,
                    school = targetSchool, expiresAt = now + 20,
                }
                trace(string.format("TALENT BUFF Shadow and Flame (%s): x%.2f for 20s", name, 1 + bonus))
            end
        end
    end
end

-- Called when a player DoT is created: attaches cast-time Rend and Tear factor on Druid bleeds and runs
-- one-time migration of previously learned tick sizes if applicable.
function Talents.OnDotCast(dot)
    if not dot then return end
    local class = playerClass()
    if class == "DRUID" and dot.school == PHYSICAL_SCHOOL then
        migrateRendAndTearTicks()
        local bonus = Talents.BonusOf("Rend and Tear")
        if bonus > 0 then dot.talentFactor = 1 + bonus end
    elseif class == "MAGE" and dot.school == FIRE_SCHOOL then
        migrateFirePowerTicks()
    end
end

function Talents.HasDynamic(dot, now)
    if not dot then return false end
    if dot.talentFactor and dot.talentFactor ~= 1 then return true end
    if dot.school == FIRE_SCHOOL and playerClass() == "MAGE" and Talents.BonusOf("Fire Power") > 0 then return true end
    now = now or GetTime()
    for _, buff in pairs(activeBuffs) do
        if buff.expiresAt >= now and buffCovers(buff, dot.school) then return true end
    end
    return false
end

function Talents.TickFactor(dot, when)
    if not dot then return 1 end
    when = when or GetTime()
    local factor = dot.talentFactor or 1
    if dot.school == FIRE_SCHOOL and playerClass() == "MAGE" then
        local bonus = Talents.BonusOf("Fire Power")
        if bonus > 0 then
            local n = math.min(4, countFireDots(dot.targetKey, when, dot))
            if n > 0 then factor = factor * (1 + bonus * n) end
        end
    end
    for _, buff in pairs(activeBuffs) do
        if when <= buff.expiresAt and buffCovers(buff, dot.school) then
            factor = factor * buff.factor
        end
    end
    return factor
end

-- Combined hit multiplier for Execute.lua (amplifiers + Rend and Tear + active buffs + Fire Power).
function Talents.HitFactor(unitOrKey, name, schoolMask, now)
    now = now or GetTime()
    local key = unitOrKey
    if unitOrKey == "target" or unitOrKey == "focus" or (type(unitOrKey) == "string" and unitOrKey:find("^nameplate")) then
        key = ns.Internals and ns.Internals.unitKey and ns.Internals.unitKey(unitOrKey) or unitOrKey
    end
    local names = {}
    local factor = Amps.HitFactor(key, name, schoolMask, now, names)
    local class = playerClass()
    if class == "DRUID" and schoolMask == PHYSICAL_SCHOOL and hasOwnBleed(key, now) then
        local bonus = Talents.BonusOf("Rend and Tear")
        if bonus > 0 then
            factor = factor * (1 + bonus)
            names[#names + 1] = "Rend and Tear"
        end
    elseif class == "MAGE" and schoolMask == FIRE_SCHOOL then
        local bonus = Talents.BonusOf("Fire Power")
        if bonus > 0 then
            local n = math.min(4, countFireDots(key, now))
            if n > 0 then
                factor = factor * (1 + bonus * n)
                names[#names + 1] = string.format("Fire Power x%d", n)
            end
        end
    end
    for _, buff in pairs(activeBuffs) do
        if now <= buff.expiresAt and buffCovers(buff, schoolMask) then
            factor = factor * buff.factor
            names[#names + 1] = buff.name
        end
    end
    return factor, table.concat(names, " + ")
end

function Talents.HasActive(now)
    for _, buff in pairs(activeBuffs) do
        if buff.expiresAt > now then return true end
    end
    return false
end

function Talents.Housekeep(now)
    for slot, buff in pairs(activeBuffs) do
        if now > buff.expiresAt + 1 then activeBuffs[slot] = nil end
    end
end

function Talents.StatusLines()
    local class = playerClass() or "?"
    local src = BIT.Talents and BIT.Talents.ReadSource and BIT.Talents.ReadSource() or "unreadable"
    local lines = { string.format("DoTInfo talents (%s): %s", class, src) }
    local any = false
    for _, def in ipairs(TALENT_LIST) do
        if def.class == class then
            any = true
            local rank, how = talentRank(def)
            local pct = rank and rank > 0 and (math.min(rank, def.maxRank) * def.perRank * 100) or 0
            lines[#lines + 1] = string.format("  %s: %s/%d (%s, +%.0f%%)", def.name,
                rank ~= nil and tostring(rank) or "?", def.maxRank, tostring(how or "unknown"), pct)
        end
    end
    if not any then lines[#lines + 1] = "  (no dynamic DoT talents for this class)" end
    local now = GetTime()
    for _, buff in pairs(activeBuffs) do
        if buff.expiresAt > now then
            lines[#lines + 1] = string.format("  active buff: %s x%.2f (%.1fs left)", buff.name, buff.factor, buff.expiresAt - now)
        end
    end
    return lines
end

function Talents.Reset()
    wipe(activeBuffs)
end
