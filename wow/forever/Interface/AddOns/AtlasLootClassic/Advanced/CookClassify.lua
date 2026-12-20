-- Sorts a cooking recipe into a category from the crafted item's tooltip text, and builds the [+15 L35] tag. Pure logic, no
-- WoW calls. Same rules as the CookingGroups addon.
local _, ns = ...
ns = ns or {}

ns.CATEGORIES = {
  "Camping", "Everyday Meals", "Stamina Food", "Strength Food", "Agility Food", "Intellect Food",
  "Spell Damage Food", "Attack Power Food", "Combat Prowess Food", "Fisherman's Delights",
  "Delightful Drinks", "Soothing Drinks", "Miscellaneous Cuisines",
}

-- stat name in the tooltip -> category. Checked in this order, so a food with several effects goes
-- to the first matching entry (Spirit before Stamina: "Stamina and Spirit" is a drink-type food).
local STATS = {
  { "Spirit", "Delightful Drinks" },
  { "Healing Power", "Soothing Drinks" },
  { "Spell Damage", "Spell Damage Food" },
  { "Attack Power", "Attack Power Food" },
  { "Strength", "Strength Food" },
  { "Agility", "Agility Food" },
  { "Intellect", "Intellect Food" },
  { "Stamina", "Stamina Food" },
  { "Fishing Skill", "Fisherman's Delights" },
}
local COMBAT = { "Critical Strike", "Haste", "Hit", "Expertise", "Mastery", "Dodge", "Parry", "Armor Penetration", "Resilience", "Spell Penetration" }

-- game category name (as shown in the profession window) used only when no tooltip text is available yet
local GAME_FALLBACK = {
  ["Camping"] = "Camping", ["Everyday Meals"] = "Everyday Meals", ["Stamina Food"] = "Stamina Food",
  ["Strength Food"] = "Strength Food", ["Agility Food"] = "Agility Food", ["Intellect Food"] = "Intellect Food",
  ["Spell Damage Food"] = "Spell Damage Food", ["Attack Power Food"] = "Attack Power Food",
  ["Combat Prowess Food"] = "Combat Prowess Food", ["Fisherman's Delights"] = "Fisherman's Delights",
  ["Delightful Drinks"] = "Delightful Drinks", ["Soothing Drinks"] = "Soothing Drinks",
  ["Miscellaneous Cuisines"] = "Miscellaneous Cuisines",
}

function ns.IsCookingCategory(name) return GAME_FALLBACK[name or ""] ~= nil end

local function num(s) local t = (s or ""):gsub(",", ""); return tonumber(t) or 0 end

-- Returns { category = , magnitude = , amount = , summary = , pending = bool }
function ns.Classify(name, tooltip, gameCategory)
  tooltip = tooltip or ""
  local r = { magnitude = 0, amount = 0, summary = "" }
  if not tooltip:find("Use:", 1, true) then -- effect text not loaded yet (item data not cached)
    r.pending = true
    r.category = GAME_FALLBACK[gameCategory or ""] or "Miscellaneous Cuisines"
    r.summary = "(details not loaded yet)"
    return r
  end

  -- camping gear
  if tooltip:find("Builds a%w* ") and tooltip:find("campfire") or tooltip:find("camp feature") or tooltip:find("Requires a Cooking Fire") then
    r.category = "Camping"
    r.magnitude = num(tooltip:match("Requires Cooking %((%d+)%)"))
    r.summary = r.magnitude > 0 and ("Cooking " .. r.magnitude) or ""
    return r
  end

  local health = num(tooltip:match("Restores ([%d,]+) health"))
  local mana = num(tooltip:match("Restores ([%d,]+) mana"))
  r.amount = math.max(health, mana)
  local restore = health > 0 and (health .. " health") or (mana > 0 and (mana .. " mana") or "")

  -- "gain 15 Stamina", "gain 1% Critical Strike chance", "gain 6 Stamina and Spirit"
  local gains = {}
  for amount, pct, what in tooltip:gmatch("gain (%d+)(%%?) ([%a%s]-) for %d+ min") do
    gains[#gains + 1] = { amount = tonumber(amount), what = what, pct = pct == "%" }
  end
  local gainAny = tooltip:match("gain ([^%.]-) for %d+ min")
  if gainAny and #gains == 0 then gains[1] = { amount = tonumber(gainAny:match("%d+")) or 0, what = gainAny, pct = false } end

  for _, g in ipairs(gains) do
    for _, s in ipairs(STATS) do
      if g.what:find(s[1], 1, true) then
        r.category, r.magnitude = s[2], g.amount
        r.stat, r.statName = true, s[1]
        r.summary = ("+%d %s"):format(g.amount, g.what)
        if restore ~= "" then r.summary = r.summary .. ", " .. restore end
        return r
      end
    end
    for _, c in ipairs(COMBAT) do
      if g.what:find(c, 1, true) then
        r.category, r.magnitude = "Combat Prowess Food", g.amount
        r.stat, r.statName, r.pct = true, c, g.pct
        r.summary = ("+%d%s %s"):format(g.amount, g.pct and "%" or "", g.what)
        if restore ~= "" then r.summary = r.summary .. ", " .. restore end
        return r
      end
    end
  end

  -- everything else: other effects -> Miscellaneous; plain restore -> Everyday
  local wellFed = tooltip:find("well fed", 1, true) or tooltip:find("Occasionally", 1, true) or tooltip:find("Eat me", 1, true)
  if tooltip:find("Heals %d+ damage") then
    r.category, r.magnitude, r.summary = "Miscellaneous Cuisines", 1, "Heals over time (risk of poison)"
  elseif tooltip:find("Eat me", 1, true) then
    r.category, r.magnitude, r.summary = "Miscellaneous Cuisines", 4, "Use to transform"
  elseif tooltip:find("Herbalism") then
    r.category, r.magnitude, r.summary = "Miscellaneous Cuisines", 5, "+Herbalism" .. (restore ~= "" and (", " .. restore) or "")
  elseif tooltip:find("movement speed") then
    r.category, r.magnitude, r.summary = "Miscellaneous Cuisines", 3, "+movement speed (zone), " .. restore
  elseif tooltip:find("belch flame") then
    r.category, r.magnitude, r.summary = "Miscellaneous Cuisines", 2, "Belch flame at melee attackers"
  elseif wellFed then
    r.category, r.magnitude, r.summary = "Miscellaneous Cuisines", 0, "Special effect"
  elseif restore ~= "" then
    r.category, r.summary = "Everyday Meals", restore
  else
    r.category, r.summary = "Miscellaneous Cuisines", ""
  end
  return r
end

-- Order inside a category: strongest effect first, then bigger restore, then name.
function ns.Less(a, b)
  if a.magnitude ~= b.magnitude then return a.magnitude > b.magnitude end
  if a.amount ~= b.amount then return a.amount > b.amount end
  return (a.name or "") < (b.name or "")
end

-- ---------- the "[+15 L35]" tag shown in front of each recipe name
local COLORS = { poor = "ff9d9d9d", common = "ffffffff", uncommon = "ff1eff00", rare = "ff0070dd",
  epic = "ffa335ee", legendary = "ffff8000", artifact = "ffe6cc80" }
local QUALITY = { "poor", "common", "uncommon", "rare", "epic", "legendary" }
local TIERS = {
  default = { 1, 3, 5, 10, 15, 20 },
  ["Attack Power"] = { 2, 6, 10, 20, 30, 40 },       -- attack power is doubled to stay in the same budget
  ["Spell Damage"] = { 1, 4, 7, 14, 22, 28 },
  ["Healing Power"] = { 2, 7, 11, 22, 33, 44 },      -- the teas, minimum levels none/5/15/25/35/45
  ["Fishing Skill"] = { 3, 5, 8, 12, 18 },           -- five tiers only
}
local function tierColor(statName, value)
  local t = TIERS[statName] or TIERS.default
  if value > t[#t] and #t == 6 then return COLORS.artifact end
  local q = 1
  for i, threshold in ipairs(t) do if value >= threshold then q = i end end
  return COLORS[QUALITY[q]]
end
ns.tierColor = tierColor

-- c = result of Classify (with c.level set from the tooltip). Returns "" when no tag applies.
function ns.Badge(c)
  if c.pending or c.category == "Camping" then return "" end
  local level = c.level or 1
  local color, number
  if c.stat then
    if c.statName == "Critical Strike" or c.pct then
      color, number = COLORS.legendary, c.magnitude .. "%"   -- 1% crit needs an iron oven; change here if other tiers appear
    else
      color, number = tierColor(c.statName, c.magnitude), tostring(c.magnitude)
    end
  elseif c.category == "Everyday Meals" then
    color = (c.amount <= 58) and COLORS.poor or COLORS.common
  elseif c.category == "Miscellaneous Cuisines" then
    color = (c.magnitude == 2) and COLORS.epic or COLORS.common   -- magnitude 2 = Dragonbreath Chili
  else
    color = COLORS.common
  end
  if c.epic then color = COLORS.epic end            -- strong combat effects (Dragonbreath Chili, Plated Armorfish, Thistle Tea)
  local inner = number and ("+" .. number .. " L" .. level) or ("L" .. level)
  return "|c" .. color .. "[" .. inner .. "]|r "
end
