-- UsefulPlatesAndTooltips module StatsInfo: tooltip enchant stat parser (M.WithoutEnchant, M.TooltipEnchant).
-- Copyright (c) 2026 Ironship. GPL-3.0-or-later, see LICENSE.

local _, BIT = ...
local M = BIT.Module("StatsInfo")
local core = M._core
local isSecret = BIT.IsSecret
local ask, statName, take = core.ask, core.statName, core.take
local RATINGS, TEXT_MEMO_MAX = core.RATINGS, core.TEXT_MEMO_MAX

---------------------------------------------------------------------------------------------
-- The tooltip's enchant line (ENCHANT): C_Item.GetItemStats may leave an item's enchant out, so
-- the enchant's stats are read from the client's own words (the localized ITEM_ENCHANTMENT
-- header, or the enchant line type when the client has one) -- nothing guessed. The client's own
-- GetItemStats answer for the whole link is the baseline: a key the enchant names is reconciled
-- against the answer for the link without its enchant field (base + enchant), every other key
-- keeps the baseline, and without the clean answer nothing is invented or doubled. Only a line
-- the client marks as an enchant counts: the localized ITEM_ENCHANTMENT header (which may be a
-- format with a %s in it), or the enchant tooltip line type (Enum.TooltipDataLineType.
-- ItemEnchantmentPermanent) when the client has one; the ordinary stat, equip and proc lines are
-- never read. Only the stats this module knows are taken, and an enchant the words do not give
-- cleanly (a proc phrase, a percent, a duration, a name with no number, any prose around the
-- stat) adds nothing: a missing enchant beats a wrong stat. A phrase naming a bundle of stats
-- at once ("+4 All Stats", "Alle Werte +4") is taken as the keys it is made of (ENCHANT_BUNDLES
-- below). A tooltip that was not there (no
-- data, no lines, or only the bare title) is never cached as "no enchant", and neither is a
-- tooltip with a secret line: the scan is re-run when the lines may have arrived.
---------------------------------------------------------------------------------------------

-- The link without its enchant field (the second number after "item:", everything else
-- kept: the base for GetItemStats; a link without the field is returned as it is),
-- memoized per link (the same handful of links is rewritten on every hover), bounded like
-- the other memos: a plain gsub allocated a fresh string per link per hover.
local plainMemo, plainCount = {}, 0
function M.WithoutEnchant(link)
  if type(link) ~= "string" then return link end
  local hit = plainMemo[link]
  if hit then return hit end
  local plain = (link:gsub("item:(%d+):(%d+)", "item:%1:", 1))
  if plainCount >= TEXT_MEMO_MAX then
    for k in pairs(plainMemo) do plainMemo[k] = nil end
    plainCount = 0
  end
  plainMemo[link] = plain
  plainCount = plainCount + 1
  return plain
end

-- The keys an enchant can give, by their client names; the longer name first, so "Attack Power"
-- is matched whole and "Power" never inside it. A key the client has no name for cannot be read
-- back out of a tooltip line.
local ENCHANT_KEYS = {
  "ITEM_MOD_STRENGTH_SHORT", "ITEM_MOD_AGILITY_SHORT", "ITEM_MOD_STAMINA_SHORT",
  "ITEM_MOD_INTELLECT_SHORT", "ITEM_MOD_SPIRIT_SHORT", "RESISTANCE0_NAME",
  "ITEM_MOD_DAMAGE_PER_SECOND_SHORT", "ITEM_MOD_ATTACK_POWER_SHORT",
  "ITEM_MOD_SPELL_HEALING_DONE_SHORT", "ITEM_MOD_SPELL_POWER_SHORT",
  "ITEM_MOD_SPELL_DAMAGE_DONE_SHORT", "ITEM_MOD_SHADOW_DAMAGE_DONE_SHORT",
  "ITEM_MOD_PHYSICAL_DAMAGE_DONE_SHORT", "ITEM_MOD_ARMOR_PENETRATION_RATING_SHORT",
  "ITEM_MOD_DEFENSE_SKILL_SHORT", "ITEM_MOD_BLOCK_VALUE_SHORT",
  "ITEM_MOD_HEALTH_SHORT", "ITEM_MOD_MANA_SHORT",
  "ITEM_MOD_MANA_REGENERATION_SHORT", "ITEM_MOD_POWER_REGEN0_SHORT",
  "ITEM_MOD_FERAL_ATTACK_POWER_SHORT",
  "RESISTANCE1_NAME", "RESISTANCE2_NAME", "RESISTANCE3_NAME",
  "RESISTANCE4_NAME", "RESISTANCE5_NAME", "RESISTANCE6_NAME",
  "ITEM_MOD_HOLY_RESISTANCE_SHORT", "ITEM_MOD_FIRE_RESISTANCE_SHORT",
  "ITEM_MOD_NATURE_RESISTANCE_SHORT", "ITEM_MOD_FROST_RESISTANCE_SHORT",
  "ITEM_MOD_SHADOW_RESISTANCE_SHORT", "ITEM_MOD_ARCANE_RESISTANCE_SHORT",
}
for key in pairs(RATINGS) do ENCHANT_KEYS[#ENCHANT_KEYS + 1] = key end

-- A bundle of stats an enchant names as one phrase ("+4 All Stats", "Alle Werte +4"): no key
-- and no client name of its own names the bundle (no GlobalString holds it), so the enchant's
-- own words are read in the locales it is written in and expanded into the keys it is made
-- of; a phrase behind one connector ("+4 to All Stats", "+4 auf alle Werte") is the same
-- component. The marker keys never reach the stats: parseEnchantText expands them and a
-- leaked one names no stat. Anything else stays prose and adds nothing.
local ENCHANT_BUNDLES = {
  { marker = "\1all", -- the five primary stats
    keys = { "ITEM_MOD_STRENGTH_SHORT", "ITEM_MOD_AGILITY_SHORT", "ITEM_MOD_STAMINA_SHORT",
      "ITEM_MOD_INTELLECT_SHORT", "ITEM_MOD_SPIRIT_SHORT" },
    phrases = { "All Stats", "Alle Werte", "Wszystkie statystyki", "Все характеристики",
      "Toutes les caractéristiques", "Todas las estadísticas", "Tutte le statistiche" } },
  { marker = "\1res", -- every school of resistance, but never Armor
    keys = { "RESISTANCE1_NAME", "RESISTANCE2_NAME", "RESISTANCE3_NAME",
      "RESISTANCE4_NAME", "RESISTANCE5_NAME", "RESISTANCE6_NAME" },
    phrases = { "All Resistances", "Alle Widerstandsarten", "Wszystkie odporności",
      "Все сопротивления", "Toutes les résistances", "Todas las resistencias",
      "Tutte le resistenze" } },
}
-- The words a phrase may stand behind ("to All Stats", "auf alle Werte"), and the phrase
-- itself: one connector between the number and the phrase, in the languages above.
local BUNDLE_BRIDGES = { "", "to ", "to the ", "auf ", "zu ", "um ", "de ", "para ", "per " }
local bundleKeys = {}
for _, b in ipairs(ENCHANT_BUNDLES) do
  bundleKeys[b.marker] = b.keys
  b.names = {}
  for _, phrase in ipairs(b.phrases) do
    for _, form in ipairs({ phrase, (phrase:gsub("^%a", string.lower)), (phrase:lower()) }) do
      for _, bridge in ipairs(BUNDLE_BRIDGES) do
        b.names[#b.names + 1] = bridge .. form
      end
    end
  end
end

-- The names an enchant can be written with, longest first. They are the client's own global
-- strings (fixed per locale) with the bundles' static phrases on top: the ~400-entry list is
-- built and sorted once and then reused -- it was rebuilt and re-sorted on every parse, which
-- on an uncacheable tooltip meant every hover. The snapshot is thrown away and rebuilt only
-- when one of the global strings behind it actually changes (the test suites rebind them to
-- model another locale).
local enchantNamesCache, enchantNamesSig = nil, nil

local function enchantNames()
  if enchantNamesCache then
    local same = true
    for i = 1, #ENCHANT_KEYS do
      local key = ENCHANT_KEYS[i]
      if enchantNamesSig[key] ~= _G[key] then
        same = false
        break
      end
    end
    if same then return enchantNamesCache end
  end
  local byName = {}
  for _, key in ipairs(ENCHANT_KEYS) do
    local name = statName(key)
    if name and not byName[name] then byName[name] = { name = name, key = key } end
  end
  for _, b in ipairs(ENCHANT_BUNDLES) do
    for _, name in ipairs(b.names) do
      if not byName[name] then byName[name] = { name = name, key = b.marker } end
    end
  end
  local names = {}
  for _, n in pairs(byName) do names[#names + 1] = n end
  table.sort(names, function(a, b) return #a.name > #b.name end)
  enchantNamesCache = names
  enchantNamesSig = {}
  for i = 1, #ENCHANT_KEYS do
    local key = ENCHANT_KEYS[i]
    enchantNamesSig[key] = _G[key]
  end
  return names
end

-- The line type the client marks an enchant line with, when it exposes one: the client's own
-- enum name for it (the generated TooltipInfoSharedDocumentation; on Classic: ItemEnchantmentPermanent).
local function enchantLineType()
  local t = Enum and Enum.TooltipDataLineType
  if type(t) ~= "table" then return nil end
  local v = t.ItemEnchantmentPermanent
  return type(v) == "number" and v or nil
end

-- The line type the client marks a tooltip's title (the item's name line) with, when it
-- exposes one: a tooltip whose only line is the title has not built its lines yet.
local function nameLineType()
  local t = Enum and Enum.TooltipDataLineType
  if type(t) ~= "table" then return nil end
  local v = t.ItemName
  return type(v) == "number" and v or nil
end

-- The enchant's words of a tooltip line (after the header), or nil when the line is not marked
-- as an enchant.
local function enchantTextOf(line)
  -- The client wraps a tooltip line in colour codes (|cAARRGGBB ... |r) when it is coloured:
  -- they are taken off first, so the header is found inside them.
  local text = type(line) == "table" and line.leftText or nil
  if type(text) ~= "string" or isSecret(text) then return nil end
  text = (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
  local header = _G.ITEM_ENCHANTMENT
  if type(header) == "string" and header ~= "" then
    -- The header may be a format with a %s in it ("Enchanted: %s"): the words before the %s are
    -- the prefix the line starts with.
    local prefix = header:gsub("%%s", "")
    if prefix ~= "" and text:sub(1, #prefix) == prefix then return text:sub(#prefix + 1) end
  end
  local t = enchantLineType()
  if t and line.type == t then return text end
  return nil
end

-- A signed number straight after a position ("+1 ..."), or the one straight before it
-- ("... +1"), the two ways an enchant names its stats; as text, or nil.
local function numberAt(text, at)
  local t = text:match("^%s*(%+?%-?%d+%.?%d*)", at)
  return t and t ~= "" and t or nil
end

-- The words between two stat components of an enchant: a comma or the word "and"
-- ("und" in German), with the spaces around it; nil when other words stand there.
local function separatorAt(text, at)
  local rest = text:sub(at)
  local sep = rest:match("^%s*,%s*") or rest:match("^%s+and%s+") or rest:match("^%s+und%s+")
  return sep and #sep or nil
end

-- One stat component at position at: a known stat name with a signed number on one side
-- of it ("Stamina +1", "+8 Armor", "Stamina+1"), the name at a word's boundary; the key,
-- the number and the position after the component, or nothing when the words there are
-- not a component (a name without a number, a number with no name beside it, prose).
local function componentAt(text, names, at)
  local start, name, key
  for _, n in ipairs(names) do
    local s = text:find(n.name, at, true)
    if s and (not start or s < start) then start, name, key = s, n.name, n.key end
  end
  if start and not text:sub(at, start - 1):match("%S") then
    local before, afterC = text:sub(start - 1, start - 1), text:sub(start + #name, start + #name)
    if not (before:match("%w") or afterC:match("%w")) then
      local n = numberAt(text, start + #name)
      if n then
        local _, numEnd = text:find("^%s*(%+?%-?%d+%.?%d*)", start + #name)
        return key, tonumber(n), numEnd + 1
      end
    end
  end
  local n = numberAt(text, at)
  if n then
    local _, numEnd = text:find("^%s*(%+?%-?%d+%.?%d*)", at)
    local s2, name2, key2
    for _, n2 in ipairs(names) do
      local s = text:find(n2.name, numEnd + 1, true)
      if s and (not s2 or s < s2) then s2, name2, key2 = s, n2.name, n2.key end
    end
    if s2 and not text:sub(numEnd + 1, s2 - 1):match("%S") then
      local before = text:sub(s2 - 1, s2 - 1)
      local afterC = text:sub(s2 + #name2, s2 + #name2)
      if not (before:match("%w") or afterC:match("%w")) then
        return key2, tonumber(n), s2 + #name2
      end
    end
  end
  return nil
end

-- The stats of an enchant's words: only clean stat components count -- a name with its
-- number on one side ("Stamina +1", "+8 Armor", "Stamina+1"), a component joined to the
-- next by a comma or "and"/"und". Any other word (a proc phrase like "Chance on hit: ..."
-- or "Use: ...", a percent, a duration, a name without a number) makes the whole line
-- prose, and the enchant adds nothing: only the stats this module knows are taken, and a
-- missing enchant beats a wrong stat.
local function parseEnchantText(text)
  local out = take("parseOut") -- merged into tooltipEnchant's own table at once
  local names = enchantNames()
  local pos, len = 1, #text
  local first = true
  while pos <= len do
    if text:sub(pos):match("^%s*$") then break end -- trailing whitespace ends the words
    if not first then
      local sep = separatorAt(text, pos)
      if not sep then return {} end
      pos = pos + sep
    end
    local key, n, nextPos = componentAt(text, names, pos)
    if not key then return {} end
    local bundle = bundleKeys[key]
    if bundle then
      for _, real in ipairs(bundle) do out[real] = (out[real] or 0) + n end
    else
      out[key] = (out[key] or 0) + n
    end
    pos = nextPos
    first = false
  end
  return out
end

-- The enchant stats read for link, cached once the tooltip data was there: an enchant is fixed in
-- the link, so a read tooltip's answer stands. A tooltip that has not built its lines (the item's
-- data has not arrived: no data, no lines at all, or only the bare title) is scanned again when it
-- may have arrived -- never kept as "no enchant". Neither is a tooltip holding a secret line (a
-- value the client hides may be the enchant line): the scan is re-run then too. The memo holds at
-- most ENCHANT_MEMO_MAX links (a session hovering the whole bank would otherwise grow it without
-- limit): when it is full the next new link wipes it and the reads start over.
local ENCHANT_MEMO_MAX = 256
local enchantMemo, enchantMemoCount = {}, 0
function M.TooltipEnchant(link)
  -- A nil or secret link must never index the memo: the client raises on secret keys.
  if type(link) ~= "string" or isSecret(link) then return {} end
  local known = enchantMemo[link]
  if known ~= nil then return known end
  local out = {}
  local data = ask(C_TooltipInfo and C_TooltipInfo.GetHyperlink, link)
  -- The read tooltip's answer is kept only when it is complete and nothing is hidden: at
  -- least one line beyond the bare title (the item's name line, the only line of a tooltip
  -- whose data has not arrived), and no secret line. A title-only tooltip and a tooltip
  -- with a secret line are scanned again, and an enchant they do not show is not invented.
  if type(data) == "table" and type(data.lines) == "table" and #data.lines > 0 then
    local cacheable, hidden, titleType = false, false, nameLineType()
    for _, line in ipairs(data.lines) do
      if type(line) == "table" and isSecret(line.leftText) then
        hidden = true -- the hidden line may be the enchant: not a final answer
      elseif not (titleType and line.type == titleType) then
        cacheable = true -- a line beyond the title: the tooltip was built
        local text = enchantTextOf(line)
        if text then
          for key, n in pairs(parseEnchantText(text)) do out[key] = (out[key] or 0) + n end
        end
      end
    end
    -- a hidden line anywhere sticks: the scan is re-run when nothing is hidden any more
    if cacheable and not hidden then
      if enchantMemoCount >= ENCHANT_MEMO_MAX then
        for k in pairs(enchantMemo) do enchantMemo[k] = nil end
        enchantMemoCount = 0
      end
      enchantMemo[link] = out
      enchantMemoCount = enchantMemoCount + 1
    end
  end
  return out
end

