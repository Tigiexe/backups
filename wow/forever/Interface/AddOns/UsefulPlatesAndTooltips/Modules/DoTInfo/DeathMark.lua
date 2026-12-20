-- UsefulPlatesAndTooltips module DoTInfo: Death Mark (WoW: Forever rogue talent).
-- Ported from Does It Die PR #91 (nicolasbrugneaux / Joe Greive, MIT; see LICENSE-DoesItDie.txt).
--
-- For 6 s Death Mark stores a share of the rogue's damage to the mob, then bursts for what it stored up to a
-- tooltip cap (Garrote and Rupture store double). Because combat hit amounts/sources are hidden or unattributed
-- in Forever, the default "dots" mode predicts the stored burst from the player's own DoT ticks inside the 6 s
-- window (safe in groups, errs slightly low because melee hits aren't counted); "cap" assumes the full cap,
-- and "off" disables it. Everything here is Forever only.
local _, BIT = ...
local ns = BIT.Module("DoTInfo")

local M = {
    duration = 6,
    burstGrace = 0.1,
    modes = {
        { id = "dots", label = "Count stored DoT damage (safe)" },
        { id = "cap",  label = "Assume it reaches its cap" },
        { id = "off",  label = "Off" },
    },
}
ns.DeathMark = M
if ns.lists then ns.lists.deathMarkModes = M.modes end

local PHYSICAL_SCHOOL = 1
local SPELL_IDS = { [1316709] = true, [1325756] = true, [1325757] = true, [1325758] = true } -- ranks 1-4
local NAMES = { ["Death Mark"] = true }
local DOUBLED = { ["Garrote"] = true, ["Rupture"] = true }

if ns.registerNameTable then
    ns.registerNameTable(NAMES)
    ns.registerNameTable(DOUBLED)
end

local isSecret = BIT.IsSecret
local marks = {} -- [targetKey] = { name, spellID, castAt, expiresAt, points, pct, cap, past = { [dot] = stored } }
M._marks = marks

local function I() return ns.Internals end
local function trace(msg) if ns.trace then ns.trace(msg) end end

function M.Is(spellID, name)
    if not isSecret(spellID) and SPELL_IDS[spellID] then return true end
    return type(name) == "string" and not isSecret(name) and NAMES[name] == true
end

-- Reads "<points> point(s): <pct>% stored, <cap> damage cap" language-independently as five
-- rising (1..5, pct, cap) number triples (adapted from DeathMarkLine / DoesItDie PR #91).
function M.Parse(desc)
    if type(desc) ~= "string" or isSecret(desc) then return nil end
    local text = desc:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", " "):gsub("|n", " ")
    text = text:gsub("\194\160", " "):gsub("\226\128\175", " ")
    local before
    repeat -- thousands separators: "1,234" / "1.234" / "1 234"
        before = text
        text = text:gsub("(%d)[,%.' ](%d%d%d)%f[%D]", "%1%2")
    until text == before
    local nums = {}
    for d in text:gmatch("%d+") do nums[#nums + 1] = tonumber(d) end
    for s = 1, #nums - 14 do
        local ok, caps, pcts = true, {}, {}
        for k = 1, 5 do
            local i = s + 3 * (k - 1)
            if nums[i] ~= k or nums[i + 1] <= 0 or nums[i + 1] > 100 or nums[i + 2] <= nums[i + 1]
                or (k > 1 and nums[i + 2] <= caps[k - 1]) then
                ok = false
                break
            end
            pcts[k], caps[k] = nums[i + 1], nums[i + 2]
        end
        if ok then return caps, pcts end
    end
    return nil
end

function M.OnCast(key, spellID, name, desc, comboPoints, comboSource, avoidedAction)
    if not M.Is(spellID, name) then return false end
    if not key then
        trace(string.format("DEATH MARK %s (id %d): no target, not tracked", tostring(name), tonumber(spellID) or 0))
        return true
    end
    local caps, pcts = M.Parse(desc)
    if not caps then
        trace(string.format("DEATH MARK (id %s): tooltip not read: %s", tostring(spellID), tostring(desc)))
        return true
    end
    if avoidedAction then
        trace(string.format("AVOID %s right before %s; skipped", tostring(avoidedAction), tostring(name)))
        return true
    end
    local n = math.max(1, math.min(comboPoints and comboPoints > 0 and comboPoints or 1, #caps))
    local now = GetTime()
    marks[key] = {
        name = name, spellID = spellID, castAt = now, expiresAt = now + M.duration,
        points = n, pct = pcts[n], cap = caps[n], past = {},
    }
    local targetKey = I() and I().unitKey and I().unitKey("target")
    trace(string.format("DEATH MARK %s (id %d) %d combo points (%s): %d%% stored, cap %d%s",
        tostring(name), tonumber(spellID) or 0, n, tostring(comboSource or "unknown"), pcts[n], caps[n],
        key ~= targetKey and (" on " .. tostring(key)) or ""))
    return true, key
end

-- Damage `dot` deals inside Death Mark's 6 s window, split into past (already due, only once ticksSeen > 0)
-- and future (still to land, only when not waiting). Doubled for Garrote and Rupture.
function M.WindowDamage(dot, mark, now)
    if not dot or dot.predictionOnly or not dot.interval or dot.interval <= 0 then return 0, 0 end
    local internals = I()
    if not (internals and internals.expectedTick and internals.tickNumberAt and internals.isWaiting) then return 0, 0 end
    local average = internals.expectedTick(dot)
    local past, future = 0, 0
    local countPast, countFuture = (dot.ticksSeen or 0) > 0, not internals.isWaiting(dot)
    local span = math.ceil(M.duration / dot.interval) + 2
    local lastTickAt = dot.expiresAt + dot.interval / 2
    for k = -span, span do
        local at = dot.nextTickAt + k * dot.interval
        if at > dot.appliedAt and at <= lastTickAt and at >= mark.castAt and at <= mark.expiresAt then
            local factor = ns._tickFactor and ns._tickFactor(dot, internals.tickNumberAt(dot, at), at) or 1
            local amount = average * factor
            if at <= now then
                if countPast then past = past + amount end
            elseif countFuture then
                future = future + amount
            end
        end
    end
    local double = DOUBLED[dot.name] and 2 or 1
    return past * double, future * double
end

-- Breakdown entry for dotBreakdown(key), or nil when inactive / disabled / < 1 damage.
function M.Entry(key, now)
    local mark = key and marks[key]
    if not mark then return nil end
    now = now or GetTime()
    if now > mark.expiresAt + M.burstGrace then
        marks[key] = nil
        return nil
    end
    local db = ns.db or (I() and I().getDb and I().getDb())
    local mode = db and db.deathMark
    if mode == "off" or mode == false then return nil end
    local burst
    if mode == "cap" then
        burst = mark.cap
    else
        local dots = I() and I().dotsByTarget and I().dotsByTarget[key]
        local future = 0
        for _, dot in pairs(dots or {}) do
            local p, f = M.WindowDamage(dot, mark, now)
            if p > 0 or mark.past[dot] then mark.past[dot] = p end
            future = future + f
        end
        local stored = future
        for _, p in pairs(mark.past) do stored = stored + p end
        burst = math.min(mark.cap, stored * mark.pct / 100)
    end
    if burst < 1 then return nil end
    return {
        name = mark.name, spellID = mark.spellID, school = PHYSICAL_SCHOOL,
        appliedAt = mark.castAt, expiresAt = mark.expiresAt, damage = burst,
        segmentOrder = { rank = 1, appliedAt = mark.castAt },
    }
end

function M.HasActive(now)
    for _, mark in pairs(marks) do
        if mark.expiresAt > now then return true end
    end
    return false
end

function M.Housekeep(now)
    for key, mark in pairs(marks) do
        if now > mark.expiresAt + M.burstGrace then marks[key] = nil end
    end
end

function M.ClearKey(key)
    if key then marks[key] = nil end
end

function M.Reset()
    for key in pairs(marks) do marks[key] = nil end
end
