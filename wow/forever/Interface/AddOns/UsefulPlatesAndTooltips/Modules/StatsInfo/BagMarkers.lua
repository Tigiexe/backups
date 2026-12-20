-- UsefulPlatesAndTooltips module StatsInfo: over the game's own bag buttons, a small arrow that
-- tells whether the item is an upgrade for some spec against what is worn in that slot,
-- and, on an upgrade, one beneficiary-spec icon (Blizzard assets only).
-- Copyright (c) 2026 Ironship. GPL-3.0-or-later, see LICENSE.
--
-- Loaded after StatsInfo.lua (see UsefulPlatesAndTooltips.toc). Everything here uses the module's
-- own existing evaluator (M.Compare, M.SpecRatings and their generated Weights.lua) and the
-- tooltip's own 0.05% display threshold, so a badge never disagrees with the tooltip's
-- score lines. The meaning is "against what you wear in that slot", never a BiS claim.
--
-- Verdict rules (stats-bag-marker-r1, binding):
--   * per spec: UP only when at least one rating part is positive and none is negative;
--     DOWN only when at least one is negative and none positive; a tank whose survival
--     and threat parts push opposite ways is AMBIGUOUS and gets no verdict. Secret,
--     missing, malformed or nonfinite data is unknown, never numerically coerced.
--   * overall: green (UP) when at least one spec has an unequivocal UP in at least one
--     legal replacement comparison; red (DOWN) only when every replacement path is
--     strictly worse for every evaluated spec (no positive, neutral, ambiguous or
--     unknown path). Equal is no arrow.
--   * fallback: when every weighted rating is neutral because the changed stats are not
--     modelled (armor-only cloth on a damage class), a conservative raw-diff dominance
--     decides per path: some positive and none negative -> up, some negative and none
--     positive -> down. It never overrides contradictory nonzero weighted parts.
--   * a druid Restoration gain is the heuristic's approximate score: the badge shows the
--     spec icon with a tiny "~" (never a claim of measured healing), the exact meaning
--     stays in the settings legend and the tooltip marks "(approx.)".
--
-- On a native bag button the green UP arrow is the button's OWN native UpgradeIcon (Blizzard
-- ships one on every native container button; Pawn-style, clean-room -- Pawn is CC BY-NC-ND,
-- its code is not copied). Every other green UP (the Baganator corner widget, buttons without
-- the native icon) and every red DOWN (the native icon is green-only) is ONE texture of the
-- game's own: Interface\Buttons\UI-MicroStream-Green, mirrored vertically so its tip points up,
-- and Interface\Buttons\UI-MicroStream-Red as shipped -- the small stream arrows Blizzard draws
-- with itself (the micro button's download status, FrameXML/MainMenuBarMicroButtons.lua), in
-- the very green/red the badge's meaning needs: no custom pixels and no vertex tinting. A
-- client that cannot take the file on a texture keeps the old WHITE8X8 four-piece arrow as a
-- fallback. Never the native JunkIcon/new-item textures or their positions. The badge fits the
-- top-right corner, small and noninteractive. The beneficiary icon is the spec's own
-- row.spec.icon.
--
-- Native integration (primaries: forever-mainline-container.lua/XML, pinned Gethe
-- wow-ui-source 966519cf0ad2c10301ea011a88c14b25697c9687; the Camelot override only
-- touches the portrait and the combined-footer jump hints): the refresh reads the
-- buttons of the client's own bag frames (their Items up to their size, individual and
-- combined frames alike; read from the frames, see nativeFrames) and the hyperlink the
-- client itself reads at UpdateItems (C_Container.GetContainerItemInfo; the classic
-- global as a guarded fallback). It is driven by secure post-hooks only
-- (hooksecurefunc on the mixin's UpdateItems, on ContainerFrame_UpdateAll, and on
-- ContainerFrame_Update when the enumerator is absent -- the legacy path marks only
-- buttons whose bag identity the button itself can give), plus event-driven/coalesced
-- refreshes (bag changes, item data arrival, equipment swap, spec change, bag close,
-- combat-regen for deferred creation). No OnUpdate polling, no scans while the module
-- or the setting is off, no touching of the buttons' identities, scripts or overlays.

local _, BIT = ...
local M = BIT.Module("StatsInfo")

local THRESHOLD = 0.05 -- the tooltip's display threshold (changesNothing in StatsInfo.lua)

-- A secret value is never touched: issecretvalue is asked inside a pcall (as in
-- ResourceDing/Core.lua:179-184), so a client whose own check raises still reads as
-- "not secret" here, never as an error out of a bag handler.
local isSecret = BIT.IsSecret

local function ask(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c, d, e, f, g = pcall(fn, ...)
  if not ok then return nil end
  return a, b, c, d, e, f, g
end

-------------------------------------------------------------------------------------------------
-- Safe arithmetic: the values the real evaluator (M.Compare / M.SpecRatings with the real
-- M.SPECS weights) can hold. A stat that could push any of its multiplications past the
-- double range must be rejected as unknown BEFORE the capped percent can conceal it.
-------------------------------------------------------------------------------------------------

local active = false -- the badge part is running (module on, setting on AND the live switch on)

-- Defined in the sections below; the readiness/arrival machinery needs them while it is
-- defined earlier (Lua locals are captured by reference, so these forward declarations
-- keep the closures bound to the real functions, not to nil globals).
local scheduleRefresh, requestBaganatorRefresh
-- /upt bagprobe reads these while it is defined before them, same capture rule.
local widgetProbes, baganatorRegistered, moduleOn

local safeBound
local function safeStatBound()
  if safeBound then return safeBound end
  local _, class = ask(UnitClass, "player")
  local specs = type(class) == "string" and not isSecret(class) and M.SPECS and M.SPECS[class]
  local maxW = 0
  for _, spec in ipairs(specs or {}) do
    for _, kind in ipairs({ "survival", "threat", "damage", "healing" }) do
      local measure = spec[kind]
      if type(measure) == "table" and type(measure.weights) == "table" then
        for _, w in pairs(measure.weights) do
          if type(w) == "number" and math.abs(w) > maxW then maxW = math.abs(w) end
        end
        for _, key in ipairs({ "mainHand", "offHand", "ranged" }) do
          local w = measure[key]
          if type(w) == "number" and math.abs(w) > maxW then maxW = math.abs(w) end
        end
      end
    end
  end
  -- The evaluator multiplies a stat by a weight, sums about sixty such terms (two items,
  -- both hands, several stats) and multiplies the result by 100 for the percent: a safe
  -- value must keep every step finite. Derived from the REAL weights: no invented cap.
  local bound = 1.7e308 / ((maxW * 100) + 1) / 64
  if not (bound > 1) then bound = 1.7e308 / 64 end -- no weighted measure: raw diffs only
  if specs then safeBound = bound end -- a hidden class may become readable after combat
  return bound
end

-------------------------------------------------------------------------------------------------
-- The verdict
-------------------------------------------------------------------------------------------------

-------------------------------------------------------------------------------------------------
-- Data readiness: every answer is one of
--   "ok"   the item's stats are real, finite, non-secret and loadable -> classify
--   "wait" the data may still arrive: a bounded/coalesced request is (or was) issued and
--          the arrival events re-run the evaluation
--   "dead" a permanent unknown: secret/malformed/nonfinite data, or a state that stayed
--          unresolved after arrival -- never retried, never read as a zero
-------------------------------------------------------------------------------------------------

-- The candidate/worn item id for the cache check and the load request: the client's own
-- answer first, then the classic link's own item:<id> (the hyperlink shape is defined by
-- the client; the id needs no cached data to parse).
local function itemIDOf(link)
  if type(link) ~= "string" or isSecret(link) then return nil end
  local id = ask(C_Item and C_Item.GetItemInfoInstant, link)
  if isSecret(id) then return nil end
  if type(id) == "number" then return id end
  return tonumber(link:match("^item:(%d+):")) or tonumber(link:match("item:(%d+):"))
end

-- C_Item.IsItemDataCachedByID boundary: "proceed" | "wait" | "dead". A FAILED available
-- API (error/nil) stays unknown: it must never read as an implicit "ready".
local function cacheState(link)
  if not (C_Item and type(C_Item.IsItemDataCachedByID) == "function") then return "proceed" end
  local id = itemIDOf(link)
  if not id then return "proceed" end -- nothing to verify against; the stats check decides
  local cached = ask(C_Item.IsItemDataCachedByID, id)
  if isSecret(cached) then return "dead" end
  if cached == nil then return "dead" end
  if cached == false then return "wait" end
  return "proceed"
end

-- Bounded, coalesced missing-data requests (candidate AND worn). wanted/outstanding are
-- flushed by ONE timer; arrived marks that the client's arrival event came back for the
-- id, after which an unresolved state is FINAL (never a nil-retry loop forever).
local REQUEST_FLUSH_DELAY = 0.1
local REQUEST_FLUSH_MAX = 20
local MAX_WAIT_STATE = 30
local wanted, outstanding, arrived, waits = {}, {}, {}, {}
local flushTimer = false

local function scheduleRequestFlush()
  if flushTimer then return end
  if type(C_Timer) ~= "table" or type(C_Timer.After) ~= "function" then
    flushTimer = false
    return
  end
  flushTimer = true
  C_Timer.After(REQUEST_FLUSH_DELAY, function()
    flushTimer = false
    local sent = 0
    for id in pairs(wanted) do
      if sent >= REQUEST_FLUSH_MAX then
        scheduleRequestFlush() -- the rest goes on the next tick (bounded per flush)
        return
      end
      wanted[id] = nil
      outstanding[id] = true
      sent = sent + 1
      ask(C_Item and C_Item.RequestLoadItemDataByID, id)
    end
  end)
end

local function requestState(link)
  if not active then return "dead" end
  local id = itemIDOf(link)
  if not id then return "dead" end
  -- A secret id must never key the plain request tables (arrived/waits/outstanding/wanted):
  -- the client raises "cannot be indexed with secret keys" on any touch, and type() reads a
  -- secret number as a number. Asked once here, before any of them is indexed at all.
  if isSecret(id) then return "dead" end
  -- One arrival may land BEFORE the data is queryable (the result event races the cache):
  -- a single arrived mark re-arms one bounded request cycle instead of killing the item
  -- forever. The second arrival with the data still unreadable is final.
  if (arrived[id] or 0) >= 2 then return "dead" end
  if waits[id] and waits[id] >= MAX_WAIT_STATE then return "dead" end
  if outstanding[id] or wanted[id] then return "wait" end
  wanted[id] = true
  scheduleRequestFlush()
  return "wait"
end

-- One link's readiness: stats shape first (malformed/secret/nonfinite/huge values are a
-- PERMANENT unknown; an EMPTY {} table is the API-failure shape and waits for arrival),
-- then the cache boundary, then the request machine.
local function itemReadiness(link)
  if type(link) ~= "string" or isSecret(link) then return "dead" end
  local stats = ask(C_Item and C_Item.GetItemStats, link)
  if type(stats) ~= "table" then stats = ask(GetItemStats, link) end
  if type(stats) ~= "table" then
    if not ((C_Item and type(C_Item.GetItemStats) == "function") or type(GetItemStats) == "function") then
      return "dead" -- no stats API anywhere: nothing can ever be known
    end
    return requestState(link)
  end
  local bound = safeStatBound()
  local n = 0
  for k, v in pairs(stats) do
    n = n + 1
    if isSecret(k) or isSecret(v) then return "dead" end
    if type(v) ~= "number" then return "dead" end
    if v ~= v or v == math.huge or v == -math.huge then return "dead" end
    if math.abs(v) > bound then return "dead" end
  end
  if n == 0 then
    -- {} is either "not loaded yet" or a GENUINELY statless item (a shirt, a bag, a gray):
    -- the cache boundary tells them apart. A cached {} is known (the verdict below prices
    -- it honestly); only an uncached {} asks for the data.
    if cacheState(link) == "proceed" then return "ok" end
    return requestState(link)
  end
  local cached = cacheState(link)
  if cached == "wait" then return requestState(link) end -- not cached -> request it
  if cached ~= "proceed" then return cached end
  return "ok"
end

-- The arrival events (ITEM_DATA_LOAD_RESULT / GET_ITEM_INFO_RECEIVED): forget the pending
-- request, mark the id as arrived-once, and wake both renderers.
local function onItemDataArrived(id)
  -- Same secret-id rule as requestState: type() reads a secret number as a number, and a
  -- secret id must never key outstanding/wanted/arrived below ("cannot be indexed with
  -- secret keys"), so it is asked once here, before any of them is touched.
  if type(id) ~= "number" or isSecret(id) then return end
  if outstanding[id] or wanted[id] or arrived[id] then
    outstanding[id] = nil
    wanted[id] = nil
    arrived[id] = (arrived[id] or 0) + 1
    waits[id] = nil -- the arrival starts a fresh bounded wait cycle
    -- Only an id this module asked for (or already saw) repaints anything: other addons load
    -- items while a tooltip is hovered, and every one of those events used to recompute every
    -- bag button's corner widget (issue #75).
    scheduleRefresh()
    requestBaganatorRefresh()
  end
end

-- Stat keys the model prices for this class (any spec, any measure, nonzero):
-- only their losses can veto an arrow. An unmodelled loss (3 armor the class
-- never converts) still prints its line, but never blocks an upgrade alone.
local function modelledKeys()
  local _, class = ask(UnitClass, "player")
  local specs = type(class) == "string" and not isSecret(class) and M.SPECS and M.SPECS[class]
  local set = {}
  if specs then for _, spec in ipairs(specs) do
    for _, mname in ipairs({ "damage", "survival", "threat", "healing" }) do
      local m = spec[mname]
      if type(m) == "table" then
        if type(m.weights) == "table" then
          for k, v in pairs(m.weights) do if v ~= 0 then set[k] = true end end
        end
        if (m.mainHand or 0) ~= 0 or (m.offHand or 0) ~= 0 or (m.ranged or 0) ~= 0 then
          set["ITEM_MOD_DAMAGE_PER_SECOND_SHORT"] = true
        end
      end
    end
  end end
  return set
end

-- One replacement path's verdict; nil when the ratings cannot be computed (the class is
-- not known, or it has no SPECS entry): that path is unknown and no arrow may use it.
local function comparisonVerdict(link, c)
  local ratings = M.SpecRatings(link, c.against, c.slots, c.offHand)
  if not ratings then return nil end
  local sawUp, sawDown, sawNeutral, sawSignificant = false, false, false, false
  local upSpecs = {}
  for _, row in ipairs(ratings) do
    local v, approx = M.RatingVerdict(row.parts)
    if v == "up" then
      sawUp = true
      upSpecs[#upSpecs + 1] = { spec = row.spec, approx = approx }
    elseif v == "down" then
      sawDown = true
    else
      sawNeutral = true
    end
    -- any part beyond the display threshold, whatever its direction, counts as a
    -- modelled opinion: it blocks the raw fallback (a contradictory nonzero answer is
    -- never overridden by a raw-diff guess)
    for _, p in ipairs(row.parts) do
      local pv = p.percent or 0
      if pv >= THRESHOLD or pv <= -THRESHOLD then sawSignificant = true end
    end
  end
  if sawUp then return { verdict = "up", upSpecs = upSpecs } end
  if sawDown and not sawNeutral then return { verdict = "down" } end
  if sawDown or sawSignificant then return { verdict = "none" } end
  -- Every rated part is neutral: the changed stats are not modelled for these specs
  -- (armor-only cloth on a damage class). The conservative raw-diff dominance
  -- fallback, per path: up if some diff is positive and no MODELLED diff is negative
  -- (an unmodelled loss never vetoes alone: 3 armor a rogue never converts cannot block
  -- +2 stamina, though its line still prints). Off-armor with stats therefore gets arrows
  -- too -- an up arrow only.
  local modelled = modelledKeys()
  local pos, negModelled = false, false
  for _, d in ipairs(c.diffs) do
    if d.diff > 0 then pos = true
    elseif d.diff < 0 and modelled[d.key] then negModelled = true end
  end
  if pos and not negModelled then return { verdict = "up", fallback = true } end
  -- No arrow when every modelled opinion is neutral (never invent a down for zero-opinion
  -- items): the legend's red down is "every replacement path is strictly worse for every
  -- spec" (StatsInfo.lua:1262), and raw diffs with no opinion behind them cannot prove
  -- that. Zero gains (not pos) is that case: no plus, no arrow.
  return { verdict = "none", fallback = true }
end

-- The level gate (the bag badges and the quest reward badges share it): an item whose
-- required level is above the player's cannot be worn yet, so it never gets a badge -- it
-- reads "dead", no verdict and no retry. A requirement the client hides is unknown and never
-- coerced; a player level the client will not answer for is not a gate (nothing is proven
-- against it), and an item with no requirement on record passes to the other gates.
local function levelGate(link)
  local _, _, _, _, minLevel = ask(C_Item and C_Item.GetItemInfo, link)
  if isSecret(minLevel) then return "dead" end
  if minLevel == nil then return "ok" end
  if type(minLevel) ~= "number" or minLevel ~= minLevel
      or minLevel == math.huge or minLevel == -math.huge then
    return "dead" -- a malformed requirement is unknown, never a number to compare with
  end
  local level = ask(UnitLevel, "player")
  if type(level) ~= "number" or isSecret(level) or level ~= level then return "ok" end
  if minLevel > level then return "dead" end
  return "ok"
end

-- The item's equip location, from the client's own GetItemInfoInstant answer (its 4th
-- return): nil for anything that goes nowhere.
local function equipLocOf(link)
  local _, _, _, loc = ask(C_Item and C_Item.GetItemInfoInstant, link)
  return type(loc) == "string" and not isSecret(loc) and loc ~= "" and loc or nil
end

-- Whether the player can wear and use link. The client's own answers are the whole truth:
-- an explicit FALSE is a veto (an item nobody can wear, or one this class cannot use), and
-- a missing API -- or one that raises/returns nothing -- proves nothing and is NEVER a veto
-- on its own: the equip location the client itself reports stands in. A badge is a hint
-- against what you wear, never a claim about class restrictions; a hint must never vanish
-- silently because one API is absent (the tooltip path has no such gate and kept working).
local function wearable(link)
  if C_Item and type(C_Item.IsEquippableItem) == "function" then
    local r = ask(C_Item.IsEquippableItem, link)
    if isSecret(r) then return false end
    if r == false then return false end
    if r ~= true and not equipLocOf(link) then return false end
  elseif not equipLocOf(link) then
    return false
  end
  -- IsUsableItem is deliberately NOT a veto (the probe showed it false on a belt the
  -- tooltip rates up): Pawn checks only the item level, and the tooltip has no such gate.
  -- An explicit equippable=false still vetoes; a missing or erroring API proves nothing.
  return true
end

-- The badge verdict for a bag item. BagVerdictState answers the tri-state the Baganator
-- corner contract needs:
--   "dead"                 permanent unknown (secret/malformed/nonfinite/unresolved,
--                          ineligible, worn, or a path nobody can rate) -> never retried
--   "wait"                 the data may still arrive; a request was issued -> retry later
--   "ok", { verdict = ... } computed verdict:
--     { verdict = "up",   beneficiaries = { { spec, approx }, ... } } -- the specs that gain,
--                                                                     in the class's SPECS order
--     { verdict = "down" }                                            -- every path strictly worse
--     { verdict = "none" }                                            -- computed neutral (equal ...)
-- The per-link answer memo, next to the per-slot one below (refreshCounter's note): a
-- Baganator corner-widget callback asks for the same link again on every button refresh,
-- and the full comparison behind an "ok" answer is this module's heaviest per-item work.
-- Within one revision an "ok" verdict is computed once per link (bag fulls of one potion
-- share it too); "wait"/"dead" are never remembered (data may still arrive, combat secrets
-- clear) and are re-asked, failing cheaply before the weights. Every bumpRevision clears
-- it, exactly the events that can give an unchanged link a new answer. Capped: a session
-- sweeping a whole bank clears it when full and re-learns the visible few.
local verdictMemo, verdictMemoCount = {}, 0
local function rememberVerdict(link, verdict)
  if verdictMemoCount >= 1024 then
    for k in pairs(verdictMemo) do verdictMemo[k] = nil end
    verdictMemoCount = 0
  end
  verdictMemo[link] = verdict
  verdictMemoCount = verdictMemoCount + 1
end

function M.BagVerdictState(link)
  if type(link) ~= "string" or isSecret(link) then return "dead" end
  -- Only remembered while the marker subsystem runs: its invalidation events (the revision
  -- bumps) are registered with it, while world/quest markers call this function even when
  -- the bags themselves are off -- a hit from a stale revision would freeze their arrows.
  local hit = active and verdictMemo[link]
  if hit then return "ok", hit end
  local r = itemReadiness(link)
  if r ~= "ok" then return r end
  if levelGate(link) ~= "ok" then return "dead" end -- above the player's level: never a badge
  -- Equippability AND current-player usability, from the pinned C_Item boundaries
  -- (forever-item-documentation.lua:1324/1627). An explicit "cannot wear/use" vetoes; a
  -- missing, erroring or silent API proves nothing and never vetoes (see wearable).
  if not wearable(link) then return "dead" end
  local comparisons = M.Compare(link)
  if not comparisons then return "dead" end
  for _, c in ipairs(comparisons) do
    for _, worn in ipairs(c.against) do
      local wr = itemReadiness(worn)
      if wr ~= "ok" then return wr end
    end
  end
  local upSpecs, sawUp, sawDown, sawUseless = {}, false, false, false
  for _, c in ipairs(comparisons) do
    local v = comparisonVerdict(link, c)
    if not v then return "dead" end
    if v.verdict == "up" then
      sawUp = true
      for _, u in ipairs(v.upSpecs or {}) do
        local known
        for _, b in ipairs(upSpecs) do
          if b.spec == u.spec then known = b break end
        end
        if known then
          if u.approx and not known.approx then known.approx = true end
        else
          upSpecs[#upSpecs + 1] = u
        end
      end
    elseif v.verdict == "down" then
      sawDown = true
    else
      sawUseless = true
    end
  end
  local answer
  if sawUp then
    if #upSpecs > 0 then answer = { verdict = "up", beneficiaries = upSpecs }
    else answer = { verdict = "up" } end -- fallback gain only: no beneficiary spec
  elseif sawDown and not sawUseless then
    answer = { verdict = "down" }
  else
    answer = { verdict = "none" }
  end
  if active then rememberVerdict(link, answer) end
  return "ok", answer
end

-- The R1-compatible single answer: nil unless the item can be classified right now.
function M.BagVerdict(link)
  local state, verdict = M.BagVerdictState(link)
  if state ~= "ok" then return nil end
  return verdict
end

-- Bag-arrow diagnostics: /upt bagprobe <shift-clicked item> prints every gate of
-- the marker pipeline, so a never-showing arrow can be pinned to one cause.
function M.BagProbe(link)
  local function say(m) if BIT.Say then BIT.Say("bagprobe: " .. tostring(m)) end end
  -- the wiring itself first: a gate here means no badge can ever draw, whatever the item
  say(string.format("wiring: active=%s running=%s switch=%s setting=%s baganator=%s",
    tostring(active), tostring(BIT.IsRunning("StatsInfo")), tostring(moduleOn()),
    tostring(M.settings and M.settings.bagMarkers),
    (baganatorRegistered and "widget registered" or "NO WIDGET (Baganator missing at load)")))
  if type(link) ~= "string" or link == "" then
    say("shift-click an item after the command, e.g. /upt bagprobe [Sword]")
    return
  end
  if isSecret(link) then say("link is secret -> dead (wait for data, then retry)") return end
  say("item id=" .. tostring(itemIDOf(link)))
  local stats = ask(C_Item and C_Item.GetItemStats, link)
  local n = 0
  if type(stats) == "table" then for _ in pairs(stats) do n = n + 1 end else n = -1 end
  say("stats entries=" .. tostring(n) .. " cached=" .. tostring(cacheState(link)))
  local r = itemReadiness(link)
  say("readiness=" .. tostring(r))
  if r ~= "ok" then
    say(r == "wait" and "data still loading: keep bags open, it retries on arrival"
      or "item data unusable: check the tooltip loads")
    return
  end
  local gate = levelGate(link)
  local _, _, _, _, minLevel = ask(C_Item and C_Item.GetItemInfo, link)
  say("level gate=" .. tostring(gate) .. " (requires " .. tostring(minLevel)
    .. ", player " .. tostring(ask(UnitLevel, "player")) .. ")"
    .. (gate == "dead" and " (above the player's level: never a badge)" or ""))
  say("equippable=" .. tostring(ask(C_Item and C_Item.IsEquippableItem, link))
    .. " usable=" .. tostring(ask(C_Item and C_Item.IsUsableItem, link))
    .. " wearable(gate)=" .. tostring(wearable(link)))
  local comparisons = M.Compare(link)
  if not comparisons then say("no worn slot to compare against -> dead") return end
  say("paths=" .. tostring(#comparisons))
  for i, c in ipairs(comparisons) do
    local v = comparisonVerdict(link, c)
    say("path" .. tostring(i) .. "=" .. (v and (v.verdict .. (v.fallback and " (raw fallback)" or "")) or "dead (class has no spec weights)"))
  end
  local state, verdict = M.BagVerdictState(link)
  if state == "ok" and verdict and verdict.verdict == "up" and verdict.beneficiaries then
    local names = {}
    for _, u in ipairs(verdict.beneficiaries) do names[#names + 1] = tostring(u.spec and u.spec.name or "?") end
    say("final=ok/up for: " .. table.concat(names, ", "))
  else
    say("final=" .. tostring(state) .. (verdict and ("/" .. tostring(verdict.verdict)) or "")
      .. (state == "wait" and " (keep bags open)" or state == "dead" and " (see reason above)" or ""))
  end
  -- what the Baganator corner widget itself answered for this item since the reload
  local d = widgetProbes and widgetProbes[itemIDOf(link) or -1]
  if d then
    say(string.format("widget: last=%s up=%s down=%s none=%s wait=%s dead=%s not-owned=%s no-link=%s guidTypes=%s/%s",
      tostring(d.last), tostring(d.up), tostring(d.down), tostring(d.none), tostring(d.wait),
      tostring(d.dead), tostring(d["not-owned"]), tostring(d["no-link"]),
      tostring(d.guidType), tostring(d.liveGuidType)))
  else
    say("widget: never asked for this item (is the bag open? the corner widget runs per visible button)")
  end
  if M.BagProbeButtons then M.BagProbeButtons(link) end
end
if BIT.RegisterCommand then BIT.RegisterCommand("bagprobe", function(rest) M.BagProbe(rest) end) end

-------------------------------------------------------------------------------------------------
-- The overlay over a bag button
-------------------------------------------------------------------------------------------------

-- The arrow is ONE texture of the game's own, filling the 24x24 marker box in the button's
-- TOPRIGHT corner: Interface\Buttons\UI-MicroStream-Green for an upgrade and Interface\Buttons\
-- UI-MicroStream-Red for a downgrade -- the small stream arrows Blizzard draws with itself (the
-- micro button's download status: FrameXML/MainMenuBarMicroButtons.lua sets MainMenuBarDownload
-- to exactly these files), a shaft and a chevron head already in the green/red the badge's
-- meaning needs. UI-MicroStream-Green ships pointing DOWN (a download chevron), so the UP arrow
-- mirrors the texture vertically with SetTexCoord (top and bottom swapped); UI-MicroStream-Red
-- keeps the file's own coordinates. The glyph's own margins inside its square do the insetting
-- from the corner. Never tinted on this path: the Blizzard colours are the point. The
-- beneficiary icon sits in the corner next to the arrow and the arrow shifts left of the icon
-- when both are shown. A client that cannot take the file on a texture at all (arrowMode below)
-- keeps the old arrow as a FALLBACK: a shaft and three head steps, each a piece of the game's
-- own WHITE8X8 texture, vertex-coloured like the tooltip's green/red, with the old geometry.
-- Native WoW coordinates: positive y is UP (pinned Blizzard
-- AnchorUtil.lua: a lower row stacks with a NEGATIVE y offset, line 188; labels above
-- a frame use positive offsets, as do BIT ShieldsInfo.lua:428 and DoTInfo
-- Nameplates.lua:228), so a TOPRIGHT-anchored piece paints the native rectangle
-- (x-width, y-height, x, y). The fallback's green UP arrow's 2x2 tip is the piece with the
-- LARGEST y (tip above the shaft); the red DOWN arrow's tip has the SMALLEST y.
local STATS_TEX_DIR = "Interface\\AddOns\\UsefulPlatesAndTooltips\\Modules\\StatsInfo\\Textures\\"
local UP_TEXTURE = STATS_TEX_DIR .. "ArrowUp"
local DOWN_TEXTURE = STATS_TEX_DIR .. "ArrowDown"
local function arrowTextures()
  if BIT and BIT.Art and type(BIT.Art.Texture) == "function" then
    return BIT.Art.Texture("arrowUp") or UP_TEXTURE,
      BIT.Art.Texture("arrowDown") or DOWN_TEXTURE,
      BIT.Art.ArrowFlipUp and BIT.Art.ArrowFlipUp() or false
  end
  return UP_TEXTURE, DOWN_TEXTURE, false
end
local WHITE = "Interface\\Buttons\\WHITE8X8" -- the fallback pieces' primitive
local UP_R, UP_G, UP_B = 0.302, 1, 0.302
local DOWN_R, DOWN_G, DOWN_B = 1, 0.349, 0.349
local MARKER_W, MARKER_H = 24, 24          -- accurate size for the anchor and Baganator's layout
local MARKER_DX, MARKER_DY = -2, -2        -- TOPRIGHT of the button, 2px inside the corner
local ICON_SIZE = 12
local ICON_DX, ICON_DY = -2, -12           -- the icon: 12x12 fully inside the corner (native rect (x-12, y-12, x, y))
local PLUSN_DX, PLUSN_DY = -2, -16         -- the +N / ~ cues: a second row below the icon
local ARROW_SHIFT = -14                    -- arrow moves left of the icon when the icon is shown
-- The FALLBACK's up arrow (tip at the TOP, largest y): { width, height, TOPRIGHT-x, TOPRIGHT-y }
-- of the marker. Native rectangles touch edge-to-edge: tip (-6,-6,-4,-4), step (-8,-9,-2,-6),
-- flare (-10,-12,0,-9), shaft (-6,-20,-4,-12).
local UP_PIECES = { { 2, 2, -4, -4 }, { 6, 3, -2, -6 }, { 10, 3, 0, -9 }, { 2, 8, -4, -12 } }
-- Down arrow: the mirror image (tip at the BOTTOM, smallest y): shaft (-6,-14,-4,-6),
-- flare (-10,-17,0,-14), step (-8,-20,-2,-17), tip (-6,-22,-4,-20).
local DOWN_PIECES = { { 2, 8, -4, -6 }, { 10, 3, 0, -14 }, { 6, 3, -2, -17 }, { 2, 2, -4, -20 } }

local markers = {}      -- button -> marker frame (pooled per button, as the buttons are)
M._bagMarkers = markers -- the tests read these; not part of the addon's interface
function M._bagMarkerFor(button) return markers[button] end
local pendingCreate = {} -- buttons whose marker waited for PLAYER_REGEN_ENABLED
-- button -> { refresh, link }: the revision and item this button was last judged for. Kept here, not as fields
-- on the button: a field written onto a Blizzard item button from addon code is tainted state on a secure frame.
local checked = setmetatable({}, { __mode = "k" })
M._pendingCreate = pendingCreate -- test seam, not part of the addon's interface

-- Forward declarations: defined in the lifecycle section below (after scheduleRefresh);
-- eachVisibleButton and the event handler need them while they are defined earlier.
local ensureFrameHook, eachContainerFrame
-- driveNativeUpgradeIcon is defined with applyMarker below; hideMarker above calls
-- it, so the local must be declared here (a later `local function` would read as
-- a nil global inside hideMarker).
local driveNativeUpgradeIcon

-- The badge content is SHARED verbatim between a native bag button's marker frame and
-- the Baganator832 corner widget: the same arrow texture, the same anchors (children of the
-- CONTAINER, TOPRIGHT, inside the 24x24 face), the same sizes and colours. The arrow is ONE
-- texture, created here and reused for the container's whole life; the white-primitive
-- fallback's four pieces are created once, only on a client that needs them (arrowMode below).
-- Where the player wants the arrows (StatsInfo > Arrows): the item's corner, a nudge in pixels and a size.
-- Another addon's mark (a junk coin, an item level) may own the default corner. sx/sy mirror the layout: the
-- spec icon stays in the chosen corner and the arrow steps away from it toward the item's middle.
local CORNERS = {
  topright = { point = "TOPRIGHT", sx = 1, sy = 1 },
  topleft = { point = "TOPLEFT", sx = -1, sy = 1 },
  bottomright = { point = "BOTTOMRIGHT", sx = 1, sy = -1 },
  bottomleft = { point = "BOTTOMLEFT", sx = -1, sy = -1 },
}
local function clampSetting(v, lo, hi, fallback)
  v = tonumber(v)
  if not v or v ~= v then return fallback end
  if v < lo then return lo elseif v > hi then return hi end
  return v
end
function M.MarkerLayout()
  local s = M.settings or {}
  local corner = CORNERS[s.bagArrowCorner] or CORNERS.topright
  return corner, clampSetting(s.bagArrowX, -20, 20, 0), clampSetting(s.bagArrowY, -20, 20, 0),
    clampSetting(s.bagArrowScale, 50, 150, 100) / 100
end

-- Seats a marker frame of this file's size in the chosen corner of an item button (our own frames only: a
-- Baganator widget is anchored by Baganator, in the corner picked in its own Icon Corners settings).
function M.SeatMarker(marker, host)
  if type(marker) ~= "table" or type(host) ~= "table" then return end
  local corner = M.MarkerLayout()
  marker:ClearAllPoints()
  marker:SetPoint(corner.point, host, corner.point, MARKER_DX * corner.sx, MARKER_DY * corner.sy)
end

-- The arrow, the spec icon and the +N cue live on `body`, a frame inside the container: the nudge and the
-- size are its anchor and its scale, so they work the same on a native button, a Baganator widget, an
-- EllesmereUI slot and the loot, roll and merchant buttons.
local function initContents(container)
  local body = CreateFrame("Frame", nil, container)
  body:SetSize(MARKER_W, MARKER_H)
  body:SetPoint("TOPRIGHT", container, "TOPRIGHT", 0, 0)
  if type(body.EnableMouse) == "function" then body:EnableMouse(false) end
  container.body = body
  container.arrow = body:CreateTexture(nil, "OVERLAY")
  container.arrow:SetSize(MARKER_W, MARKER_H)
  container.icon = body:CreateTexture(nil, "OVERLAY")
  container.icon:SetSize(ICON_SIZE, ICON_SIZE)
  container.plusN = body:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  container.tilde = body:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
end

-- The fallback's four primitive pieces: created once per container and only when this client
-- cannot draw the Blizzard arrow, then pooled like every texture here (never created twice).
local function fallbackPieces(container)
  if container.arrowPieces then return container.arrowPieces end
  container.arrowPieces = {}
  for _ = 1, 4 do
    container.arrowPieces[#container.arrowPieces + 1] = (container.body or container):CreateTexture(nil, "OVERLAY")
  end
  return container.arrowPieces
end

-- Which look this client can draw: the Blizzard file on one texture, or the white-primitive
-- pieces. Decided once, lazily, from the first texture that is handed the file: a client that
-- takes it and reports it back draws the Blizzard arrow, one where SetTexture raises or
-- GetTexture answers nothing keeps the primitive pieces. A MISSING file is not detectable from
-- Lua (the engine draws its own invalid-resource marker and still reports the path), so the
-- choice of file itself rests on the client's own code drawing exactly these files
-- (FrameXML/MainMenuBarMicroButtons.lua) -- this probe covers the API shape only. Both files
-- are asked for: the pair ships together and one draw must never half-succeed.
local arrowMode -- nil = undecided, else "blizzard" or "primitive"
local function decideArrowMode(t)
  if arrowMode then return end
  ask(t.SetTexture, t, UP_TEXTURE)
  local up = ask(t.GetTexture, t)
  ask(t.SetTexture, t, DOWN_TEXTURE)
  local down = ask(t.GetTexture, t)
  local ok = up ~= nil and up ~= "" and down ~= nil and down ~= ""
  arrowMode = ok and "blizzard" or "primitive"
end

-- Always clear stale pixels/text BEFORE a false/nil answer: a hidden widget must never
-- leave an old arrow behind for the next true.
local function clearContents(container)
  if not container then return end
  if container.arrow then container.arrow:Hide() end
  for _, t in ipairs(container.arrowPieces or {}) do t:Hide() end
  if container.icon then container.icon:Hide() end
  if container.plusN then container.plusN:SetText("") end
  if container.tilde then container.tilde:SetText("") end
end

local function paintContents(container, verdict, nativeUp)
  local up = verdict.verdict == "up"
  local s = M.settings
  local gave = verdict.beneficiaries and verdict.beneficiaries[1]
  -- The arrow and the icon share the corner: when the icon is shown the arrow moves
  -- one icon-width + gap to the left; without the icon the arrow owns the corner.
  -- nativeUp: the button's own UpgradeIcon carries the green UP, so no custom
  -- arrow is painted (only the icon row below is ours).
  local corner, nudgeX, nudgeY, scale = M.MarkerLayout()
  local point, sx, sy = corner.point, corner.sx, corner.sy
  local body = container.body
  if body then
    body:SetScale(scale)
    body:ClearAllPoints()
    body:SetPoint(point, container, point, nudgeX / scale, nudgeY / scale) -- the nudge in screen pixels, whatever the size
  else
    body = container
  end
  local shift = (up and not nativeUp and s and s.bagSpecIcons and gave) and ARROW_SHIFT * sx or 0
  decideArrowMode(container.arrow)
  if nativeUp then
    container.arrow:Hide()
    for _, t in ipairs(container.arrowPieces or {}) do t:Hide() end
  elseif arrowMode == "blizzard" then
    for _, t in ipairs(container.arrowPieces or {}) do t:Hide() end
    local t = container.arrow
    local upTex, downTex, flipUp = arrowTextures()
    t:SetTexture(up and upTex or downTex)
    -- Only Classic's UI-MicroStream-Green ships pointing down; Stylized 2D and Pixel Art arrows already point up.
    if up and flipUp then t:SetTexCoord(0, 1, 1, 0) else t:SetTexCoord(0, 1, 0, 1) end
    t:SetVertexColor(1, 1, 1, 1)
    t:ClearAllPoints()
    t:SetPoint(point, body, point, shift, 0)
    t:Show()
  else
    -- the white-primitive fallback: the old arrow, unchanged geometry and colours
    container.arrow:Hide()
    local r, g, b = up and UP_R or DOWN_R, up and UP_G or DOWN_G, up and UP_B or DOWN_B
    local geom = up and UP_PIECES or DOWN_PIECES
    for i, t in ipairs(fallbackPieces(container)) do
      local p = geom[i]
      t:SetTexture(WHITE)
      t:SetVertexColor(r, g, b, 1)
      t:SetSize(p[1], p[2])
      t:ClearAllPoints()
      -- the pieces draw at the box's right edge; on a left corner the arrow starts at its left edge instead
      t:SetPoint("TOPRIGHT", body, "TOPRIGHT", p[3] + (sx < 0 and -14 or 0) + shift, p[4])
      t:Show()
    end
  end
  if up and s and s.bagSpecIcons and gave then
    container.icon:SetTexture(gave.spec.icon)
    container.icon:ClearAllPoints()
    container.icon:SetPoint(point, body, point, ICON_DX * sx, ICON_DY * sy)
    container.icon:Show()
    container.plusN:ClearAllPoints()
    container.plusN:SetPoint(point, body, point, PLUSN_DX * sx, PLUSN_DY * sy)
    container.plusN:SetText(#verdict.beneficiaries > 1 and ("+" .. (#verdict.beneficiaries - 1)) or "")
    container.tilde:ClearAllPoints()
    if sx > 0 then container.tilde:SetPoint("RIGHT", container.plusN, "LEFT", -1, 0)
    else container.tilde:SetPoint("LEFT", container.plusN, "RIGHT", 1, 0) end
    container.tilde:SetText(gave.approx and "~" or "") -- the heuristic's (approx.) cue
  else
    container.icon:Hide()
    container.plusN:SetText("")
    container.tilde:SetText("")
  end
end

local function hideMarker(button)
  if button then checked[button] = nil end
  driveNativeUpgradeIcon(button, false)
  local marker = markers[button]
  if not marker then return end
  marker:Hide()
  clearContents(marker)
end

local function hideAll()
  for button in pairs(markers) do hideMarker(button) end
end

local function createMarker(button)
  local marker = CreateFrame("Frame", nil, button)
  marker:EnableMouse(false)
  marker:Hide()
  marker:SetSize(MARKER_W, MARKER_H)
  if type(button.GetFrameLevel) == "function" then
    marker:SetFrameLevel((button:GetFrameLevel() or 1) + 1)
  end
  marker:SetPoint("TOPRIGHT", button, "TOPRIGHT", MARKER_DX, MARKER_DY)
  initContents(marker)
  markers[button] = marker
  return marker
end

-- The same arrow WorldMarkers paints on loot, roll and merchant buttons. No second verdict.
function M.PaintVerdictMarker(container, verdict)
  if type(container) ~= "table" then return end
  if not container.arrow then initContents(container) end
  if not verdict or (verdict.verdict ~= "up" and verdict.verdict ~= "down") then
    clearContents(container)
    if type(container.Hide) == "function" then container:Hide() end
    return
  end
  paintContents(container, verdict, false)
  if type(container.Show) == "function" then container:Show() end
end

-- Pawn-style, clean-room (Pawn is CC BY-NC-ND: technique only, no code copied):
-- an UP verdict lights the button's OWN native UpgradeIcon instead of the custom
-- green arrow. DOWN/none/unknown always hide it (the native icon is green-only).
-- Buttons without the texture (older templates) keep the custom arrows. SetShown
-- on an existing texture is combat-safe; no frames are created here.
driveNativeUpgradeIcon = function(button, show)
  local icon = type(button) == "table" and button.UpgradeIcon
  if type(icon) ~= "table" or type(icon.SetShown) ~= "function" then return false end
  icon:SetShown(show == true)
  return true
end

local function applyMarker(button, verdict)
  local up = verdict and verdict.verdict == "up"
  -- The game's own upgrade arrow sits where Blizzard put it. With "bagNativeUp" off it stays hidden and the
  -- addon's arrow is drawn instead, in the corner the player chose.
  local useNative = not (M.settings and M.settings.bagNativeUp == false)
  local native = driveNativeUpgradeIcon(button, up and useNative) and useNative
  local marker = markers[button]
  if not verdict or verdict.verdict == "none" then
    if marker then hideMarker(button) end
    return
  end
  if not marker then
    if type(InCombatLockdown) == "function" and InCombatLockdown() then
      pendingCreate[button] = verdict
      return
    end
    marker = createMarker(button)
  end
  M.SeatMarker(marker, button)
  paintContents(marker, verdict, up and native)
  marker:Show()
end
M._applyMarker = applyMarker -- test seam, not part of the addon's interface

-------------------------------------------------------------------------------------------------
-- Baganator832 (the user's installed bag addon): one composite corner widget via the
-- public API (payload/API/Main.lua:229-242). Baganator owns showing/hiding/reparenting/
-- anchors; children anchor to THIS widget. The widget answers the tri-state contract:
-- true (show), false (permanent no-visual), nil (data not yet available -> bounded).
-------------------------------------------------------------------------------------------------

local WIDGET_ID = "statsinfo_bag_arrows"
baganatorRegistered = false

-- Which live slot is THIS player's own to mark. details.bagType is the BAG's own type
-- (0 = regular bag, 1..10 = a specialty bag, or "quiver"/"reagentBag"/"keyring" --
-- Baganator ItemViewCommon/Utilities.lua:325-341 GetBagType against Core/Constants.lua:
-- 192-208 ContainerKeyToInfo), never the CONTAINER context: "backpack"/"character_bank"/
-- "warband_bank" live only on the sort API (Baganator.API.Constants.ContainerType,
-- API/Main.lua) and never appear on a button's details, so a context gate keyed on
-- bagType could not match a single slot (BagLayout puts the GetBagType answer there,
-- CategoryViews/BagLayout.lua:50-54) and no arrow could ever show. The live
-- itemLocation IS the context: bags and the character bank are the player's own, an
-- account/warband bank tab is a shared context and is never marked.
local function ownSlot(loc)
  local bag = loc.bagID
  -- {equipmentSlotIndex} and any other shape is not a container slot: never marked
  if type(bag) ~= "number" or isSecret(bag) then return false end
  if type(Enum) == "table" and type(Enum.BagIndex) == "table" then
    for i = 1, 9 do
      local tab = Enum.BagIndex["AccountBankTab_" .. i]
      if tab ~= nil and bag == tab then return false end -- the shared warband bank
    end
  end
  return true
end

-- Current-player ownership of a Baganator button, and the stale-pool guard. Baganator sets
-- BGR.guid and BGR.itemLocation ONLY for live containers the player can see (ItemViewCommon/
-- ItemButton.lua:667-674, 1177-1182); cached other-character/alt/mail/auction/guild views
-- have neither. The slot must still hold the item the button was filled with (pool reuse).
--
-- That stale proof is the LIVE ITEM ID (the client's own field on its own info table) with
-- the guid as a tie-breaker -- never the guid alone. The guid's Lua representation is
-- client-specific (forever-item-documentation.lua:501-514 types it WOWGUID, and this client
-- has already answered with a non-string once): a boxed, secret or otherwise uncomparable
-- guid must never read as "stale", or EVERY button silently loses its badge while the
-- tooltip -- which never touches the guid -- keeps working. Only two proven-plain values
-- that differ prove a stale button.
local function liveOwned(details, info)
  local loc = details.itemLocation
  if type(loc) ~= "table" then return false end
  if not ownSlot(loc) then return false end
  if not (C_Item and type(C_Item.DoesItemExist) == "function") then return false end
  if ask(C_Item.DoesItemExist, loc) ~= true then return false end
  -- stale proof 1: the live slot's item id is the button's item id
  local liveID = type(info) == "table" and info.itemID or nil
  local wantID = details.itemID
  if type(liveID) == "number" and not isSecret(liveID)
      and type(wantID) == "number" and not isSecret(wantID) then
    return liveID == wantID
  end
  -- stale proof 2: the guid, only when both sides are plain comparable values
  local guid = details.guid
  if guid == nil or isSecret(guid) then
    -- no recorded guid and no comparable item id: nothing proven stale, the live slot
    -- exists and is this player's own (checked above)
    return true
  end
  local live = ask(C_Item.GetItemGUID, loc)
  -- Only a proven-plain guid may be compared with the recorded one: a secret one raises
  -- on the comparison itself (and on every table touch it would flow into). The client
  -- hands back either a string or a number guid (Baganator's own "none" sentinel is the
  -- string "-1", Sorting/OrderBags.lua:54), so both are plain here.
  local liveType, guidType = type(live), type(guid)
  local bothPlain = (liveType == "string" or liveType == "number")
    and (guidType == "string" or guidType == "number")
  if bothPlain and not isSecret(live) then return live == guid end
  -- representations this client does not expose as plain Lua values (a boxed WOWGUID,
  -- a combat secret): unknown is never "stale"
  return true
end

-- /upt bagprobe diagnostics: what the Baganator corner callback actually answered for each
-- item id since the last reload. Counters only (no timers, no scans), so a never-showing
-- arrow can be pinned to one gate of the live widget path instead of guessed at.
widgetProbes = {}
M._widgetProbes = widgetProbes -- test seam, not part of the addon's interface
-- Capped like the other diagnostics memos: one entry per item id ever seen would grow for
-- the whole session; when full it starts over (the probe prints totals since the last reload).
local widgetProbeCount = 0
local function noteWidget(id, outcome, extra)
  if type(id) ~= "number" or isSecret(id) then return end
  local d = widgetProbes[id]
  if not d then
    if widgetProbeCount >= 1024 then
      for k in pairs(widgetProbes) do widgetProbes[k] = nil end
      widgetProbeCount = 0
    end
    d = {}
    widgetProbes[id] = d
    widgetProbeCount = widgetProbeCount + 1
  end
  d[outcome] = (d[outcome] or 0) + 1
  d.last = outcome
  if type(extra) == "table" then for k, v in pairs(extra) do d[k] = v end end
end

local function baganatorOnInit(itemButton)
  local widget = CreateFrame("Frame", nil, itemButton)
  widget:SetSize(MARKER_W, MARKER_H)
  widget:EnableMouse(false)
  widget:Hide()
  widget.padding = 1 -- Baganator's corner padding multiplier (default 1)
  initContents(widget)
  return widget
end

local function baganatorOnUpdate(widget, details)
  clearContents(widget)
  widget:Hide()
  if not active then return false end
  if type(details) ~= "table" then return false end
  local loc = details.itemLocation
  if type(loc) ~= "table" then
    noteWidget(details.itemID, "not-owned")
    return false
  end
  -- the hyperlink the client itself reads for the live container; the BGR link as the
  -- guarded fallback (Syndicator may lag the container by a tick)
  local info = ask(C_Container and C_Container.GetContainerItemInfo, loc.bagID, loc.slotIndex)
  if not liveOwned(details, info) then
    noteWidget(details.itemID, "not-owned", { guidType = type(details.guid) })
    return false
  end
  local link
  local stackCount
  if type(info) == "table" then stackCount = info.stackCount end
  if isSecret(stackCount) then stackCount = nil end
  if stackCount == 0 then return false end -- a slot being emptied or moved: never a marker
  if type(info) == "table" and type(info.hyperlink) == "string" and not isSecret(info.hyperlink) then
    link = info.hyperlink
  elseif type(details.itemLink) == "string" and not isSecret(details.itemLink) then
    link = details.itemLink
  end
  if not link then
    noteWidget(details.itemID, "no-link")
    return false
  end
  local state, verdict = M.BagVerdictState(link)
  if state == "wait" then
    -- the client retries while the data loads; we already issued the coalesced request.
    -- Bound the waits so a never-loading item ends as false, not as an endless nil loop.
    -- A secret id never keys waits either (type() reads it as a number; indexing raises).
    local id = details.itemID
    if type(id) == "number" and not isSecret(id) then waits[id] = (waits[id] or 0) + 1 end
    noteWidget(id, "wait")
    return nil
  end
  if state ~= "ok" then
    noteWidget(details.itemID, "dead")
    return false
  end
  if verdict.verdict == "none" then
    noteWidget(details.itemID, "none")
    return false
  end
  paintContents(widget, verdict)
  widget:Show()
  noteWidget(details.itemID, verdict.verdict,
    { guidType = type(details.guid), liveGuidType = type(ask(C_Item and C_Item.GetItemGUID, loc)) })
  return true
end

-- Ask Baganator to re-run the corner callbacks (ItemWidgets only: no search reflow).
-- Never called from onUpdate itself; the loader's events and the item-data arrivals
-- drive it, and the API coalesces the actual RefreshStateChange.
requestBaganatorRefresh = function()
  if not baganatorRegistered then return end
  if not (Baganator and Baganator.API and type(Baganator.API.RequestItemButtonsRefresh) == "function"
      and Baganator.Constants and Baganator.Constants.RefreshReason
      and Baganator.Constants.RefreshReason.ItemWidgets) then return end
  Baganator.API.RequestItemButtonsRefresh({ Baganator.Constants.RefreshReason.ItemWidgets })
end

local function registerBaganator()
  if baganatorRegistered then return end
  if not active then return end -- startup-off: zero plugin resources
  if not (Baganator and Baganator.API and type(Baganator.API.RegisterCornerWidget) == "function") then
    return -- Baganator not loaded (yet); a later ADDON_LOADED retries
  end
  baganatorRegistered = true
  Baganator.API.RegisterCornerWidget(
    BIT.L("DoesItDiePlus StatsInfo: green up / red down against what you wear"),
    WIDGET_ID, (BIT.Perf and BIT.Perf.Wrap("StatsInfo.baganatorOverlay", baganatorOnUpdate) or baganatorOnUpdate), baganatorOnInit, { corner = "top_right", priority = 5 })
  requestBaganatorRefresh()
end

-------------------------------------------------------------------------------------------------
-- The refresh
-------------------------------------------------------------------------------------------------

-- The buttons of the visible native bag frames, combined bags included (the combined
-- frame's buttons carry their own bag ids, exactly as the individual frames' do).
--
-- The game's bag frames, read from its own tables. NEVER through
-- ContainerFrameUtil_EnumerateContainerFrames: that function builds its list on first use and
-- keeps it in a private variable, so when addon code is the first caller the list is tainted
-- and every later Blizzard pass over the bags runs tainted. Opening the bank is such a pass:
-- it then stored a tainted bank type, and right-clicking a bag item was blocked until a
-- reload (issue #54).
local function nativeFrames()
  local list = {}
  local combined = ContainerFrameCombinedBags
  if type(combined) == "table" then list[1] = combined end
  local holder = ContainerFrameContainer
  local known = type(holder) == "table" and holder.ContainerFrames
  if type(known) == "table" then
    for i = 1, 256 do
      local frame = known[i]
      if frame == nil then break end
      if type(frame) == "table" and frame ~= combined then list[#list + 1] = frame end
    end
  else
    for i = 1, 256 do
      local frame = _G["ContainerFrame" .. i]
      if not frame then break end
      if frame ~= combined then list[#list + 1] = frame end
    end
  end
  return list
end

-- The item buttons of one shown bag frame. frame.Items up to frame.size is what the game's
-- EnumerateValidItems walks; it is read directly because that method fills in a missing size
-- on the frame, which addon code must not do. Older frames keep their own paths.
local function eachButtonOf(frame, cb)
  local items, size = frame.Items, frame.size
  if type(items) == "table" and type(size) == "number" and not isSecret(size) then
    for i = 1, size do
      local button = items[i]
      if type(button) == "table" then cb(button) end
    end
  elseif type(items) == "table" or type(frame.EnumerateValidItems) == "function" then
    return -- a frame the game has not filled or sized yet shows no items
  else
    local name = type(frame.GetName) == "function" and frame:GetName()
    if type(name) == "string" then
      for j = 1, 256 do
        local button = _G[name .. "Item" .. j]
        if not button then break end
        cb(button)
      end
    end
  end
end

local function eachVisibleButton(cb)
  for _, frame in ipairs(nativeFrames()) do
    ensureFrameHook(frame) -- instance methods, old and pooled frames alike
    if not (type(frame.IsShown) == "function" and not frame:IsShown()) then
      eachButtonOf(frame, function(button)
        -- SLOT FIRST, BAG SECOND (native). A button without the native accessor takes the
        -- legacy GetBagID/GetID pair; one whose bag neither names is skipped, never guessed.
        if type(button.GetSlotAndBagID) == "function" then
          local slot, bag = button:GetSlotAndBagID()
          cb(button, bag, slot)
        else
          local bag = type(button.GetBagID) == "function" and button:GetBagID() or nil
          if bag ~= nil then cb(button, bag, button:GetID()) end
        end
      end)
    end
  end
end

-- One slot's hyperlink and stack count: the one the native code itself reads at UpdateItems
-- (C_Container.GetContainerItemInfo; the classic global GetContainerItemInfo as the
-- guarded fallback), else nil (an empty or unreadable slot). A stack count of 0 means the
-- slot is being emptied or moved; a hidden count is unknown, never compared with.
local function linkOf(bag, slot)
  local info = ask(C_Container and C_Container.GetContainerItemInfo, bag, slot)
  if type(info) == "table" then
    local count = info.stackCount
    if isSecret(count) then count = nil end
    if type(info.hyperlink) == "string" and not isSecret(info.hyperlink) then return info.hyperlink, count end
    return nil, count
  end
  -- the classic global answers (texture, itemCount, locked, quality, readable, lootable,
  -- itemLink, ...): the link is the 7th return and the count the 2nd, never the first (that
  -- one is the texture)
  local _, itemCount, _, _, _, _, l = ask(GetContainerItemInfo, bag, slot)
  if isSecret(itemCount) then itemCount = nil end
  if type(l) == "string" and not isSecret(l) then return l, itemCount end
  return nil, itemCount
end

-- EUI's public painter runs on secure item buttons: keep all state on our own frames/tables.
local euiSlots = setmetatable({}, { __mode = "k" })
local euiRegistered
local function paintEUI(button, record)
  local marker = record.marker
  local link, count = linkOf(record.bag, record.slot)
  local verdict
  if active and M.settings and M.settings.bagMarkers and BIT.IsSwitchedOn("StatsInfo") and type(record.link) == "string"
      and ask(button.IsVisible, button) == true and link == record.link and count ~= 0 then
    local state, answer = M.BagVerdictState(link)
    if state == "ok" then verdict = answer end
  end
  if not verdict or verdict.verdict == "none" then
    if marker then M.PaintVerdictMarker(marker, nil) end
    return
  end
  if not marker then
    if ask(InCombatLockdown) == true then return end
    marker = CreateFrame("Frame", nil, record.host)
    marker:EnableMouse(false)
    marker:SetSize(MARKER_W, MARKER_H)
    marker:SetPoint("TOPRIGHT", record.host, "TOPRIGHT", MARKER_DX, MARKER_DY)
    marker:SetFrameLevel((ask(record.host.GetFrameLevel, record.host) or 1) + 1)
    record.marker = marker
  end
  M.SeatMarker(marker, record.host)
  M.PaintVerdictMarker(marker, verdict)
end

local function euiOnUpdate(button, data)
  if isSecret(button) or type(button) ~= "table" or isSecret(data) then return end
  local record = euiSlots[button]
  local host = rawget(button, "_textOverlay")
  if type(data) ~= "table" or isSecret(data.bag) or isSecret(data.slot) or isSecret(data.itemLink)
      or type(data.bag) ~= "number" or type(data.slot) ~= "number" or data.slot < 1
      or type(data.itemLink) ~= "string" or isSecret(host) or type(host) ~= "table" then
    if record and record.marker then M.PaintVerdictMarker(record.marker, nil) end
    if record then record.link = nil end
    return
  end
  if record and record.host ~= host then
    if record.marker then M.PaintVerdictMarker(record.marker, nil) end
    record = nil
  end
  record = record or { host = host }
  record.bag, record.slot, record.link = data.bag, data.slot, data.itemLink
  euiSlots[button] = record
  paintEUI(button, record)
end

local function registerEUI()
  local api = EUI_Bags
  if not active or euiRegistered == api or type(api) ~= "table"
      or type(api.RegisterItemOverlayIcon) ~= "function" then return end
  local ok = pcall(api.RegisterItemOverlayIcon, WIDGET_ID, euiOnUpdate)
  if not ok then return end
  euiRegistered = api
  if ask(api.IsShown, api) == true and ask(InCombatLockdown) ~= true then ask(api.RefreshInventory, api) end
end

local function unregisterEUI()
  if euiRegistered then ask(euiRegistered.UnregisterItemOverlayIcon, WIDGET_ID); euiRegistered = nil end
  for _, record in pairs(euiSlots) do
    if record.marker then M.PaintVerdictMarker(record.marker, nil) end
  end
end

-- The per-slot memo (Pawn-style, clean-room: the pattern, not the code): a verdict is
-- recomputed only when the slot's link changed, or when the revision counter grew -- a
-- settings change, a gear swap or a level-up, i.e. anything that can give an UNCHANGED
-- (slot, link) pair a NEW verdict. Only a computed "ok" verdict is remembered; a "wait" or
-- "dead" answer is never pinned to a slot (data may still arrive, combat secrets clear) and
-- is re-asked on the next pass, where it fails cheaply before the weights. The per-link
-- verdictMemo above is cleared here as well: it must not outlive the same invalidations.
local refreshCounter = 0
local function bumpRevision()
  refreshCounter = refreshCounter + 1
  if verdictMemoCount > 0 then
    for k in pairs(verdictMemo) do verdictMemo[k] = nil end
    verdictMemoCount = 0
  end
end

-- One button: the hyperlink and the stack count, then the verdict, then the marker.
local function evaluate(button, bag, slot)
  local link, stackCount = linkOf(bag, slot)
  if not link or stackCount == 0 then
    -- no item, or a slot being emptied or moved: never a marker
    applyMarker(button, nil)
    checked[button] = nil
    return
  end
  local last = checked[button]
  if last and last.refresh == refreshCounter and last.link == link then
    return -- the same item in the same slot since the last revision: the verdict cannot have changed
  end
  local state, verdict = M.BagVerdictState(link)
  if state ~= "ok" then
    -- "wait"/"dead": clear now; the arrival events (ITEM_DATA_LOAD_RESULT / ...) re-run this
    applyMarker(button, nil)
    checked[button] = nil
    return
  end
  applyMarker(button, verdict)
  checked[button] = { refresh = refreshCounter, link = link }
end

-- The live module switch (Core/Settings.lua writes BIT.SetSwitchedOn): the reload-scoped
-- core latch stays as it is for every module, but THIS marker subsystem reads the live
-- IsSwitchedOn switch at every refresh and clears/registers through a narrow seam.
moduleOn = function() return BIT.IsSwitchedOn("StatsInfo") end

local function refreshVisible()
  for button, record in pairs(euiSlots) do paintEUI(button, record) end
  -- `active` first: DisableBagMarkers must stop the drawing at once even when the setting
  -- itself is still on (the live module switch), or the very refresh it calls repaints.
  if not active or not (M.settings and M.settings.bagMarkers)
      or not BIT.IsRunning("StatsInfo") or not moduleOn() then
    hideAll()
    return
  end
  eachVisibleButton(evaluate)
end

-- A narrow refresh API for the settings boxes (and the tests): immediate, no events sway.
-- It grows the memo's revision counter first: a settings change can give an unchanged
-- (slot, link) pair a new verdict, so nothing may be skipped after it.
function M.RefreshBags(force)
  bumpRevision()
  refreshVisible()
  if requestBaganatorRefresh then requestBaganatorRefresh() end -- its corner widgets repaint with the new settings
end

-- The marker pipeline over the buttons the client shows right now: one line per button --
-- which link (if any) the client reads there, what it verdicts to, and whether a marker
-- frame exists and is shown. /upt bagprobe runs it after the per-link report; want (a
-- shift-clicked link) narrows it to that item's buttons.
function M.BagProbeButtons(want)
  local function say(m) if BIT.Say then BIT.Say("bagprobe: " .. tostring(m)) end end
  local setting = M.settings and M.settings.bagMarkers
  say("buttons: bagMarkers=" .. tostring(setting) .. " running=" .. tostring(BIT.IsRunning("StatsInfo"))
    .. " switch=" .. tostring(moduleOn()) .. " active=" .. tostring(active) .. " baganator="
    .. (baganatorRegistered and "widget registered" or "no widget (Baganator not loaded)"))
  if not (setting and BIT.IsRunning("StatsInfo") and moduleOn() and active) then
    say("buttons: the gate above is off, nothing is drawn")
    return
  end
  -- the native path only ever sees the game's own ContainerFrame buttons: with Baganator
  -- (or any bag addon) they are not what the player looks at -- the widget lines above are
  -- the live path. Both are printed so a zero here is never read as "broken".
  local wanted = type(want) == "string" and tonumber(want:match("item:(%d+)")) or nil
  local n, shown = 0, 0
  eachVisibleButton(function(button, bag, slot)
    local link = linkOf(bag, slot)
    if not link then return end
    if wanted and tonumber(link:match("item:(%d+)")) ~= wanted then return end
    n = n + 1
    local state, verdict = M.BagVerdictState(link)
    local marker = markers[button]
    local isShown = marker and type(marker.IsShown) == "function" and marker:IsShown() or false
    if isShown then shown = shown + 1 end
    say(string.format("button %s/%s: link=ok state=%s verdict=%s marker=%s",
      tostring(bag), tostring(slot), tostring(state),
      tostring(verdict and verdict.verdict or "-"),
      marker and (isShown and "shown" or "hidden") or "none"))
  end)
  say("native buttons: " .. n .. " with this item, " .. shown .. " marker(s) shown")
  say("native note: " .. (n == 0
    and "no game ContainerFrame button holds it (a bag addon owns the view: see the widget line above)"
    or "these are the game's own frames; Baganator users see the widget line above"))
  -- what the corner widget answered for EVERY item since the reload (cap the spam)
  if type(want) ~= "string" then
    local ids = {}
    for id in pairs(widgetProbes or {}) do ids[#ids + 1] = id end
    table.sort(ids)
    for i = 1, math.min(#ids, 12) do
      local d = widgetProbes[ids[i]]
      say(string.format("widget item %s: last=%s up=%s down=%s none=%s wait=%s dead=%s not-owned=%s no-link=%s guidTypes=%s/%s",
        tostring(ids[i]), tostring(d.last), tostring(d.up), tostring(d.down), tostring(d.none),
        tostring(d.wait), tostring(d.dead), tostring(d["not-owned"]), tostring(d["no-link"]),
        tostring(d.guidType), tostring(d.liveGuidType)))
    end
    say("widget items tracked: " .. tostring(#ids))
  end
end

-------------------------------------------------------------------------------------------------
-- Hooks, events, lifecycle
-------------------------------------------------------------------------------------------------

local loader = CreateFrame("Frame")
loader.bagMarkersLoader = true -- the tests identify the loader by this

local installedHooks = false
local hookedSwitch = false
local scheduled = false

scheduleRefresh = function()
  if not active then return end
  if scheduled then return end
  scheduled = true
  local function flush()
    scheduled = false
    refreshVisible()
  end
  if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
    C_Timer.After(0.05, flush) -- coalesces the BAG_UPDATE storms; no OnUpdate polling
  else
    flush()
  end
end

-- The client's Mixin() COPIES the container methods onto every frame instance at
-- OnLoad (SharedXMLBase/Mixin.lua), so a post-hook on the mixin TABLE entry alone is
-- inert for frames that existed before this addon loaded. Each frame's own instance
-- method gets its own secure post-hook, once per frame lifetime (weak-keyed: pooled
-- frames are reused and the hook dies with the frame).
local hookedFrames = setmetatable({}, { __mode = "k" })
ensureFrameHook = function(frame)
  if hookedFrames[frame] then return end
  hookedFrames[frame] = true
  if type(frame) == "table" and type(frame.UpdateItems) == "function"
      and type(hooksecurefunc) == "function" then
    hooksecurefunc(frame, "UpdateItems", scheduleRefresh)
  end
end

-- Every container frame the client knows (shown or pooled), on any client shape.
eachContainerFrame = function(cb)
  for _, frame in ipairs(nativeFrames()) do cb(frame) end
end

local REFRESH_EVENTS = {
  -- NOTE: there is no ITEM_DATA_LOADED on any client (Baganator only ever touches
  -- ITEM_DATA_LOAD_RESULT); registering it raises and kills the whole wiring.
  "BAG_UPDATE", "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED",
  "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP",
}

local function ensureEvents()
  if not active then return end
  for _, e in ipairs(REFRESH_EVENTS) do loader:RegisterEvent(e) end
  loader:RegisterEvent("ITEM_DATA_LOAD_RESULT") -- request arrivals (Baganator's loader too)
  loader:RegisterEvent("ADDON_LOADED")           -- a LATE Baganator load still registers
  -- A new spec or a talent change moves "Specs to rate: Automatic"; every name is tried alone,
  -- a client that does not know one raises on it (see the note on ITEM_DATA_LOADED above).
  if type(GetSpecialization) == "function" or type(C_SpecializationInfo) == "table" then
    for _, e in ipairs({ "PLAYER_SPECIALIZATION_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_TALENT_UPDATE" }) do
      pcall(loader.RegisterEvent, loader, e)
    end
  end
  loader:RegisterEvent("BAG_CLOSED")
  loader:RegisterEvent("PLAYER_REGEN_ENABLED")
end

local function clearEvents()
  loader:UnregisterAllEvents()
end

local function installHooks()
  if installedHooks then return end
  installedHooks = true
  if type(ContainerFrameMixin) == "table" and type(ContainerFrameMixin.UpdateItems) == "function"
      and type(hooksecurefunc) == "function" then
    hooksecurefunc(ContainerFrameMixin, "UpdateItems", scheduleRefresh)
  end
  if type(ContainerFrameUtil_EnumerateContainerFrames) ~= "function" and type(ContainerFrame_Update) == "function" then
    hooksecurefunc("ContainerFrame_Update", scheduleRefresh)
  end
  if type(ContainerFrame_UpdateAll) == "function" then
    hooksecurefunc("ContainerFrame_UpdateAll", scheduleRefresh)
  end
  -- frames that existed before this addon loaded hold INSTANCE COPIES of the methods;
  -- hook each frame's own UpdateItems once (new/pooled frames are hooked at first sight)
  eachContainerFrame(ensureFrameHook)
  -- the narrow lifecycle seam: the marker subsystem reacts to the core module switch
  -- IMMEDIATELY (clear + unregister / re-enable), while every other module keeps the
  -- core's reload-scoped semantics untouched.
  if type(BIT.SetSwitchedOn) == "function" and type(hooksecurefunc) == "function"
      and not hookedSwitch then
    hookedSwitch = true
    hooksecurefunc(BIT, "SetSwitchedOn", function(name, on)
      if name ~= "StatsInfo" then return end
      if on then M.EnableBagMarkers() else M.DisableBagMarkers() end
    end)
  end
end

-- The settings boxes (StatsInfo.lua) and the core module switch (via the SetSwitchedOn
-- seam below) call these when the user flips their respective toggles.
function M.EnableBagMarkers()
  if not (M.settings and M.settings.bagMarkers == true) then
    active = false
    unregisterEUI()
    clearEvents()
    hideAll()
    return
  end
  active = true
  installHooks()
  ensureEvents()
  registerBaganator()
  registerEUI()
  M.RefreshBags(true)
  requestBaganatorRefresh()
end

function M.DisableBagMarkers()
  active = false
  unregisterEUI()
  clearEvents()
  for k in pairs(pendingCreate) do pendingCreate[k] = nil end
  for _, map in ipairs({ wanted, outstanding, arrived, waits }) do
    for k in pairs(map) do map[k] = nil end
  end
  M.RefreshBags(true) -- hides whatever is out there
  requestBaganatorRefresh() -- the corner widgets clear through onUpdate (active is off)
end

loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(self, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 == "EllesmereUIBags" then registerEUI(); return end
    if arg1 == "Baganator" then
      -- the user enabled Baganator later; Baganator owns the bag grid now
      registerBaganator()
      return
    end
    if arg1 ~= BIT.name then return end
    self:UnregisterEvent("ADDON_LOADED")
    if not BIT.ShouldRun("StatsInfo") then self:UnregisterAllEvents() return end
    active = M.settings and M.settings.bagMarkers == true
    return
  elseif event == "PLAYER_LOGIN" then
    self:UnregisterEvent("PLAYER_LOGIN")
    if not active then self:UnregisterAllEvents() return end
    installHooks()
    ensureEvents()
    registerBaganator()
    registerEUI()
    return
  end
  if not active then return end
  if event == "ITEM_DATA_LOAD_RESULT" or event == "GET_ITEM_INFO_RECEIVED" then
    -- Ids this module never requested are ignored (a secret id is not used as a key at all).
    if type(arg1) == "number" and not isSecret(arg1)
        and (outstanding[arg1] or wanted[arg1] or arrived[arg1]) then
      bumpRevision() -- an unchanged link may now include stats or an enchant absent on the last pass
      onItemDataArrived(arg1)
    end
    return
  end
  if event == "PLAYER_REGEN_ENABLED" then
    local waiting = {}
    for button in pairs(pendingCreate) do
      waiting[#waiting + 1] = button
      pendingCreate[button] = nil
    end
    for _, button in ipairs(waiting) do createMarker(button) end
    scheduleRefresh()
    return
  end
  if event == "BAG_CLOSED" then
    -- hide ONLY the closed bag's buttons (arg1 = bag index); the other open bags keep
    -- their markers, and the re-read re-evaluates anything the pool reshuffled
    if type(arg1) == "number" then
      for button in pairs(markers) do
        local bag = type(button.GetBagID) == "function" and button:GetBagID() or nil
        if bag == arg1 then hideMarker(button) end
      end
    else
      hideAll() -- a close without a bag index (never sent by the client): clear all
    end
    scheduleRefresh()
    return
  end
  if event == "PLAYER_EQUIPMENT_CHANGED" or event == "PLAYER_LEVEL_UP"
      or event == "PLAYER_SPECIALIZATION_CHANGED" or event == "ACTIVE_TALENT_GROUP_CHANGED"
      or event == "PLAYER_TALENT_UPDATE" then
    -- the verdict is against what is worn (and gated by the player's level): an unchanged
    -- (slot, link) pair can answer differently now, so the memo must not skip this pass
    bumpRevision()
  end
  scheduleRefresh()
  requestBaganatorRefresh() -- the corner widgets follow the same events (never from onUpdate)
end)

if BIT.Art and type(BIT.Art.Subscribe) == "function" then
  BIT.Art.Subscribe(function()
    if not active then return end
    if type(M.RefreshBags) == "function" then M.RefreshBags(true) end
    requestBaganatorRefresh()
  end)
end
