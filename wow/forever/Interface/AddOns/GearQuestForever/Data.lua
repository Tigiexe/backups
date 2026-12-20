local _, GQ = ...
local L = GQ.L

GQ.Data = GQ.Data or {}

-- Hunt rows live in the class addons. The old Horde starter pins
-- (foreverDelta) duplicated items the scorer already emits.

-- Second ring-slot milestone: level 10 band adds more Finger upgrades.
GQ.Data.RING_SLOT_2_MILESTONE_LEVEL = 10

-- Crafted output names for trainer matching when GetItemInfo is not cached yet.
local PROFESSION_ITEM_NAMES = {
    [10421] = "Rough Copper Vest",
    [2853] = "Copper Bracers",
    [3469] = "Copper Chain Boots",
    [2852] = "Copper Chain Pants",
    [3471] = "Copper Chain Vest",
    [2851] = "Copper Chain Belt",
    [2580] = "Reinforced Linen Cape",
    [2570] = "Linen Cloak",
    [3472] = "Runed Copper Gauntlets",
    [2310] = "Embossed Leather Cloak",
    [3473] = "Runed Copper Pants",
    [3474] = "Gemmed Copper Gauntlets",
    [3488] = "Copper Battle Axe",
    [253887] = "Novice Ardent's Sash",
    [253885] = "Novice Arcanist's Sash",
    [250482] = "Glowing Copper Boots",
    [250621] = "Strange Copper Boots",
    [250620] = "Gemmed Copper Boots",
    [254001] = "Gilded Slippers",
    [254003] = "Frothing Slippers",
    [254005] = "Fiery Slippers",
    [254009] = "Golden Slippers",
    [254007] = "Black Slippers",
}
GQ.Data.entries = {}

local SLOT_TO_INVENTORY = {
    Head = 1,
    Neck = 2,
    Shoulder = 3,
    Back = 15,
    Chest = 5,
    Shirt = 4,
    Tabard = 19,
    Wrist = 9,
    Hands = 10,
    Waist = 6,
    Legs = 7,
    Feet = 8,
    Finger0 = 11,
    Finger1 = 12,
    Trinket0 = 13,
    Trinket1 = 14,
    MainHand = 16,
    SecondaryHand = 17,
    Ranged = 18,
}

-- Log categories: both finger/trinket inventory slots share one upgrade list each.
GQ.Data.MERGED_SLOT_INVENTORY = {
    Finger = { 11, 12 },
    Trinket = { 13, 14 },
}

function GQ.Data:NormalizeSlotName(slotName)
    if slotName == "Shield" then
        return "SecondaryHand"
    end
    if slotName == "Finger0" or slotName == "Finger1" then
        return "Finger"
    end
    if slotName == "Trinket0" or slotName == "Trinket1" then
        return "Trinket"
    end
    return slotName
end

function GQ.Data:GetInventorySlots(slotName)
    slotName = self:NormalizeSlotName(slotName)
    if self.MERGED_SLOT_INVENTORY[slotName] then
        return self.MERGED_SLOT_INVENTORY[slotName]
    end

    local inv = SLOT_TO_INVENTORY[slotName]
    if inv then
        return { inv }
    end
    return {}
end

function GQ.Data:GetInventorySlot(slotName)
    local slots = self:GetInventorySlots(slotName)
    return slots[1]
end

function GQ.Data:EntryMatchesSlot(entry, slotName)
    if not entry or not entry.slot then
        return false
    end
    return self:NormalizeSlotName(entry.slot) == self:NormalizeSlotName(slotName)
end

function GQ.Data:GetCandidateSlotKeys(slotName)
    slotName = self:NormalizeSlotName(slotName)
    if slotName == "Finger" then
        return { "Finger", "Finger0", "Finger1" }
    end
    if slotName == "Trinket" then
        return { "Trinket", "Trinket0", "Trinket1" }
    end
    if slotName == "SecondaryHand" then
        return { "SecondaryHand", "Shield" }
    end
    return { slotName }
end

function GQ.Data:GetForeverAudit(itemId)
    if not itemId or not self.foreverAudit then
        return nil
    end
    return self.foreverAudit[itemId]
end

function GQ.Data:GetForeverStatus(itemId)
    local audit = self:GetForeverAudit(itemId)
    return audit and audit.status or nil
end

function GQ.Data:IsForeverMissing(itemId)
    return self:GetForeverStatus(itemId) == "missing"
end

function GQ.Data:TipHasCombatStats(tip)
    if type(tip) ~= "string" or tip == "" then
        return false
    end
    if tip:find("%+%d") then
        return true
    end
    if tip:find("Armor", 1, true) or tip:find("Damage", 1, true) then
        return true
    end
    if tip:find("Equip:", 1, true) or tip:find("Use:", 1, true) then
        return true
    end
    if tip:find("Chance on hit", 1, true) then
        return true
    end
    return false
end

function GQ.Data:HasCombatTooltipData(entry)
    if not entry then
        return false
    end
    if entry.suffixRange and entry.suffixRange ~= "" then
        return true
    end
    if entry.proc and entry.proc ~= "" then
        return true
    end
    local fact = self:GetItemFact(entry.itemId)
    if fact and fact.proc and fact.proc ~= "" then
        return true
    end
    if fact and fact.stats then
        for _, value in pairs(fact.stats) do
            if type(value) == "number" and value ~= 0 then
                return true
            end
        end
    end
    local audit = self:GetForeverAudit(entry.itemId)
    if audit and self:TipHasCombatStats(audit.tip) then
        return true
    end
    return false
end

function GQ.Data:NeedsDatamineNotice(entry)
    if not entry then
        return false
    end
    if self:IsForeverMissing(entry.itemId) then
        return false
    end
    if self:HasCombatTooltipData(entry) then
        return false
    end
    -- A live client tooltip already has stats / suffixes / effects.
    if entry.itemId and self.ItemInfoIsReady and self:ItemInfoIsReady(entry.itemId) then
        return false
    end
    return true
end

function GQ.Data:AppendDatamineNotice(tooltip, entry)
    if not tooltip or not self:NeedsDatamineNotice(entry) then
        return
    end
    tooltip:AddLine(L["Has not been datamined yet"], 1, 0.82, 0)
end

function GQ.Data:PruneMissingForever()
    if not self.entries or not self.foreverAudit then
        return
    end

    local kept = {}
    for i = 1, #self.entries do
        local entry = self.entries[i]
        if not self:IsForeverMissing(entry and entry.itemId) then
            kept[#kept + 1] = entry
        end
    end
    self.entries = kept
end

function GQ.Data:BuildIndex()
    self:PruneMissingForever()
    self.bySlot = {}
    self.byItemId = {}
    -- Curated/custom IDs are indexed directly. Generated IDs are resolved from
    -- the existing item bucket when first used, then cached until the rebuild.
    -- This keeps legacy saved hunt IDs without storing every generated string.
    self.byId = setmetatable({}, {
        __index = function(index, id)
            local entry = self:ResolveGeneratedEntryId(id)
            if entry then
                rawset(index, id, entry)
            end
            return entry
        end,
    })
    self.byClassSlot = {}
    self.byClassSlotSpec = {}
    for _, entry in ipairs(self.entries) do
        local slot = self:NormalizeSlotName(entry.slot)
        self.bySlot[slot] = self.bySlot[slot] or {}
        table.insert(self.bySlot[slot], entry)
        self.byItemId[entry.itemId] = self.byItemId[entry.itemId] or {}
        table.insert(self.byItemId[entry.itemId], entry)
        local mt = getmetatable(entry)
        if not (mt and mt.__gqCompact) and entry.id then
            self.byId[entry.id] = entry
        end
        if entry.classes then
            for classFile in pairs(entry.classes) do
                self.byClassSlot[classFile] = self.byClassSlot[classFile] or {}
                self.byClassSlot[classFile][slot] = self.byClassSlot[classFile][slot] or {}
                table.insert(self.byClassSlot[classFile][slot], entry)

                self.byClassSlotSpec[classFile] = self.byClassSlotSpec[classFile] or {}
                self.byClassSlotSpec[classFile][slot] = self.byClassSlotSpec[classFile][slot] or { _any = {} }
                local specMap = self.byClassSlotSpec[classFile][slot]
                local placed = false
                if entry.specs then
                    for specName, enabled in pairs(entry.specs) do
                        if enabled then
                            specMap[specName] = specMap[specName] or {}
                            table.insert(specMap[specName], entry)
                            placed = true
                        end
                    end
                end
                if not placed then
                    table.insert(specMap._any, entry)
                end
            end
        end
    end
    self:InvalidateQueryCache()
end

function GQ.Data:GetClassSlotEntryList(slotName)
    slotName = self:NormalizeSlotName(slotName)
    local classFile = GQ:GetEffectiveClass()
    local specMap = classFile
        and self.byClassSlotSpec
        and self.byClassSlotSpec[classFile]
        and self.byClassSlotSpec[classFile][slotName]
    if specMap then
        local spec = GQ.GetEffectiveSpec and GQ:GetEffectiveSpec()
        local cacheKey = tostring(spec or "")
        -- One list per spec. The other-spec tooltip ranks ask for several
        -- specs in a row, and one shared slot rebuilt the copy on each ask.
        local lookups = specMap._lookups
        if not lookups then
            lookups = {}
            specMap._lookups = lookups
        end
        if lookups[cacheKey] then
            return lookups[cacheKey]
        end
        local specList = spec and specMap[spec]
        local anyList = specMap._any
        local lookup
        if specList and anyList and #anyList > 0 then
            lookup = {}
            for i = 1, #specList do
                lookup[#lookup + 1] = specList[i]
            end
            for i = 1, #anyList do
                lookup[#lookup + 1] = anyList[i]
            end
        else
            lookup = specList or anyList or {}
        end
        lookups[cacheKey] = lookup
        return lookup
    end
    if classFile and self.byClassSlot and self.byClassSlot[classFile] then
        return self.byClassSlot[classFile][slotName]
    end
    return self.bySlot and self.bySlot[slotName]
end

function GQ.Data:GetEntriesByItemId(itemId)
    if not itemId then
        return {}
    end
    return self.byItemId and self.byItemId[itemId] or {}
end

-- At most `limit` generic world drops for one slot at this level, class,
-- faction, and spec. Packed catalogs replace this with a scan that builds
-- only those rows. This fallback is the already-loaded class arrays.
function GQ.Data:WorldDropSlotEntries(slotName, limit)
    limit = limit or 10
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    local spec = GQ.GetEffectiveSpec and GQ:GetEffectiveSpec()
    local level = (GQ.GetEffectiveLevel and GQ:GetEffectiveLevel()) or 1
    local ranges = self.genericWorldDropRanges
    if not classFile or not spec or type(ranges) ~= "table" then
        return {}
    end
    local best = {}
    local seen = {}
    local function consider(entry)
        if not entry or not entry.itemId or seen[entry.itemId] then
            return
        end
        if type(ranges[entry.itemId]) ~= "table" then
            return
        end
        if not self:EntryMatchesPlayer(entry) then
            return
        end
        if level < (entry.minLevel or 1) or level > (entry.maxLevel or level) then
            return
        end
        local fact = self:GetItemFact(entry.itemId)
        local req = fact and fact.reqLevel
        if type(req) == "number" and req > 1 and req > level then
            return
        end
        seen[entry.itemId] = true
        local score = entry.pipelineScore or 0
        if #best >= limit and score <= (best[#best].pipelineScore or 0) then
            return
        end
        best[#best + 1] = entry
        table.sort(best, function(a, b)
            return (a.pipelineScore or 0) > (b.pipelineScore or 0)
        end)
        if #best > limit then
            best[limit + 1] = nil
        end
    end
    local map = self.byClassSlotSpec and self.byClassSlotSpec[classFile]
    local keys = self:GetCandidateSlotKeys(slotName) or { slotName }
    for i = 1, #keys do
        local slotMap = map and map[self:NormalizeSlotName(keys[i])]
        local rows = slotMap and slotMap[spec]
        if rows then
            for r = 1, #rows do
                consider(rows[r])
            end
        end
        local anyRows = slotMap and slotMap._any
        if anyRows then
            for r = 1, #anyRows do
                consider(anyRows[r])
            end
        end
    end
    return best
end

-- Searched in this order. Names, not a table built per call: list building
-- runs this for every catalog entry. A nil table is skipped so a loaded
-- class whose facts sit after an unloaded one is still found.
local ITEM_FACT_TABLES = {
    "itemFacts",
    "warriorItemFacts",
    "hunterItemFacts",
    "druidItemFacts",
    "shamanItemFacts",
    "rogueItemFacts",
    "priestItemFacts",
    "priestEarly1to9Facts",
    "warlockItemFacts",
    "warlockEarly1to9Facts",
    "mageItemFacts",
    "mageEarly1to9Facts",
    "paladinEarly1to9Facts",
    "warriorEarly1to9Facts",
    "hunterEarly1to9Facts",
    "druidEarly1to9Facts",
    "shamanEarly1to9Facts",
    "rogueEarly1to9Facts",
}

function GQ.Data:GetItemFact(itemId)
    if not itemId then
        return nil
    end

    local numeric = tonumber(itemId)
    local alt = (numeric and numeric ~= itemId) and numeric or nil

    for i = 1, #ITEM_FACT_TABLES do
        local facts = self[ITEM_FACT_TABLES[i]]
        if facts then
            local fact = facts[itemId]
            if not fact and alt then
                fact = facts[alt]
            end
            if fact then
                return fact
            end
        end
    end

    return nil
end

function GQ.Data:NoteClientItemMissing(itemId)
    itemId = tonumber(itemId)
    if not itemId then
        return
    end
    self._clientMissing = self._clientMissing or {}
    self._clientMissing[itemId] = true
end

function GQ.Data:IsClientItemMissing(itemId)
    itemId = tonumber(itemId)
    return itemId and self._clientMissing and self._clientMissing[itemId] == true
end

function GQ.Data:RequestItemInfo(itemIdOrLink, force)
    if not itemIdOrLink then
        return
    end

    local itemId = tonumber(itemIdOrLink)
    if not itemId and type(itemIdOrLink) == "string" then
        itemId = self:ItemLinkToId(itemIdOrLink)
    end
    if GQ.Equip and GQ.Equip.RequestItemInfo and itemId then
        GQ.Equip:RequestItemInfo(itemId, force)
    end
    if force and type(itemIdOrLink) == "string" and GetItemInfo then
        GetItemInfo(itemIdOrLink)
    end
end

function GQ.Data:IsPlaceholderItemName(name, itemId)
    if type(name) ~= "string" then
        return true
    end
    name = name:match("^%s*(.-)%s*$") or ""
    if name == "" then
        return true
    end
    -- Forever's client answers GetItemInfo with "Item 23173" until the
    -- real name is in its cache. That is not a name.
    if name:find("^Item #?%d+$") then
        return true
    end
    if itemId and name == tostring(itemId) then
        return true
    end
    return false
end

function GQ.Data:GetItemDisplayName(itemId)
    if not itemId then
        return nil
    end

    local clientName = GetItemInfo and GetItemInfo(itemId)
    if clientName and not self:IsPlaceholderItemName(clientName, itemId) then
        return clientName
    end

    local localized = GQ.LocaleActive and GQ.LocaleItemNames and GQ.LocaleItemNames[itemId]
    if localized then
        return localized
    end

    local fact = self:GetItemFact(itemId)
    if fact and fact.name and not self:IsPlaceholderItemName(fact.name, itemId) then
        return GQ.TN("item", fact.name)
    end

    local audit = self:GetForeverAudit(itemId)
    if audit and audit.name and not self:IsPlaceholderItemName(audit.name, itemId) then
        return GQ.TN("item", audit.name)
    end

    local prof = PROFESSION_ITEM_NAMES[itemId]
    if prof and not self:IsPlaceholderItemName(prof, itemId) then
        return GQ.TN("item", prof)
    end

    return nil
end

function GQ.Data:GetEntryDisplayName(entry)
    if not entry then
        return nil
    end

    local base = self:GetItemDisplayName(entry.itemId) or ("Item " .. tostring(entry.itemId))
    local suffix = entry.suffix
    if suffix and suffix ~= "" then
        suffix = L[(tostring(suffix):gsub("^%s+", ""))]
        return base .. " " .. suffix
    end

    return base
end

-- The name to print when a language pack is on. Matching a looted item
-- still uses GetEntryDisplayName, which follows the client.
function GQ.Data:LocaleItemName(itemId)
    if not itemId or not GQ.LocaleActive then
        return nil
    end
    local localized = GQ.LocaleItemNames and GQ.LocaleItemNames[itemId]
    if type(localized) == "string" and localized ~= "" and not self:IsPlaceholderItemName(localized, itemId) then
        return localized
    end
    local fact = self.GetItemFact and self:GetItemFact(itemId)
    local english = fact and fact.name
    if (not english or english == "") and self.GetForeverAudit then
        local audit = self:GetForeverAudit(itemId)
        english = audit and audit.name
    end
    if english and not self:IsPlaceholderItemName(english, itemId) then
        local translated = GQ.TN("item", english)
        if translated and translated ~= english then
            return translated
        end
    end
    return nil
end

function GQ.Data:ShownEntryName(entry)
    if not entry then
        return nil
    end
    local base = self:LocaleItemName(entry.itemId) or self:GetItemDisplayName(entry.itemId)
    if not base or base == "" then
        return nil
    end
    local suffix = entry.suffix
    if suffix and suffix ~= "" then
        suffix = L[(tostring(suffix):gsub("^%s+", ""))]
        return base .. " " .. suffix
    end
    return base
end

function GQ.Data:ItemNameMatchesSuffixTarget(itemName, targetName, entry)
    itemName = self:NormalizeItemName(itemName)
    targetName = self:NormalizeItemName(targetName)
    if not itemName or not targetName then
        return false
    end

    if itemName == targetName then
        return true
    end

    if entry and entry.suffix and entry.suffix ~= "" then
        local suffix = tostring(entry.suffix)
        if suffix:sub(1, 1) ~= " " then
            suffix = " " .. suffix
        end
        if itemName:sub(-#suffix) == suffix then
            return true
        end
    end

    return false
end

function GQ.Data:EntryDisplayNameReady(entry)
    if not entry or not entry.itemId then
        return false
    end

    local base = self:GetItemDisplayName(entry.itemId)
    if not base or base:find("^Item %d+$", 1) then
        return false
    end

    return true
end

function GQ.Data:SanitizeText(text)
    text = GQ.PublicText(text)
    if not text then
        return text
    end

    text = tostring(text)
    -- WoW fonts lack these glyphs and draw them as empty boxes.
    text = text:gsub("\239\191\189", "'") -- U+FFFD replacement char
    text = text:gsub("\226\128\148", "-") -- em dash
    text = text:gsub("\226\128\147", "-") -- en dash
    text = text:gsub("\226\128\146", "-") -- figure dash
    text = text:gsub("\194\183", ", ") -- middle dot
    text = text:gsub("\226\128\166", "...") -- ellipsis
    text = text:gsub("\226\128\156", "'") -- left double quote
    text = text:gsub("\226\128\157", "'") -- right double quote
    text = text:gsub("\226\128\152", "'") -- left single quote
    text = text:gsub("\226\128\153", "'") -- right single quote
    text = text:gsub("\194\160", " ")
    -- Stray cp1252 bytes, only after an ASCII byte. The same bytes are UTF-8
    -- continuation bytes inside French letters (oe ligature C5 93, O circumflex C3 94).
    text = "\0" .. text
    text = text:gsub("([%z\1-\127])\147", "%1'") -- cp1252 left double quote
    text = text:gsub("([%z\1-\127])\148", "%1'") -- cp1252 right double quote
    text = text:gsub("([%z\1-\127])\145", "%1'")
    text = text:gsub("([%z\1-\127])\146", "%1'")
    text = text:gsub("([%z\1-\127])\151", "%1-")
    text = text:gsub("([%z\1-\127])\150", "%1-")
    text = text:sub(2)
    -- Wowhead quest text keeps HTML entities. &nbsp; is a space, and
    -- &lt;name&gt; is the character. Decode those before the parchment draws.
    local named = {
        nbsp = " ", ensp = " ", emsp = " ",
        amp = "&", lt = "<", gt = ">",
        quot = '"', apos = "'",
    }
    local function decodeChar(n)
        if n == 160 or n == 32 then
            return " "
        end
        if n >= 32 and n < 127 then
            return string.char(n)
        end
        return " "
    end
    for _ = 1, 2 do
        local decoded = text:gsub("&(%a+);", function(name)
            return named[name:lower()]
        end)
        decoded = decoded:gsub("&#(%d+);", function(num)
            return decodeChar(tonumber(num) or -1)
        end)
        decoded = decoded:gsub("&#[xX](%x+);", function(hex)
            return decodeChar(tonumber(hex, 16) or -1)
        end)
        if decoded == text then
            break
        end
        text = decoded
    end
    local function playerBit(token)
        token = token:lower()
        if token == "name" then
            local name = UnitName and UnitName("player")
            if type(name) == "string" and name ~= "" and not (issecretvalue and issecretvalue(name)) then
                return name
            end
            return "you"
        end
        if token == "class" then
            local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
            local localized = classFile and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[classFile]
            if type(localized) == "string" and localized ~= "" then
                return localized
            end
            local unitClass = UnitClass and UnitClass("player")
            if type(unitClass) == "string" and unitClass ~= "" then
                return unitClass
            end
            return "adventurer"
        end
        if token == "race" then
            local race = UnitRace and UnitRace("player")
            if type(race) == "string" and race ~= "" then
                return race
            end
            return "adventurer"
        end
    end
    text = text:gsub("<(%a+)>", playerBit)
    -- <sir/madam> and the same shape. 2 is male, 3 is female.
    text = text:gsub("<([^<>]-)/([^<>]-)>", function(left, right)
        local sex = UnitSex and UnitSex("player")
        if sex == 3 then
            return right
        end
        return left
    end)
    -- <Lieutenant Haggerdin salutes.> is an action, not a tag.
    text = text:gsub("<([^<>]+)>", " %1 ")
    text = text:gsub("([!?])(%u)", "%1 %2")
    -- FFFD/em-dash pairs became quote-space-quote after a bad decode.
    text = text:gsub("' '", " - ")
    text = text:gsub('" "', " - ")
    text = text:gsub(" +", " ")
    text = text:gsub(" ,", ",")
    return text
end

-- Wowhead tips were stored with HTML stripped and no line breaks, so
-- "Item Level 27Binds when equippedShoulderMail142" reads as one word.
local FOREVER_TIP_BREAKS = {
    "Item Level ",
    "Binds when ",
    "Unique%-Equipped",
    "Unique",
    "Requires Level ",
    "Requires ",
    "Classes:",
    "Sell Price",
    "Durability",
    "Dropped by:",
    "Drop Chance:",
    "Durability",
    "Restores ",
    "Equip:",
    "Use:",
    "Chance on hit:",
}

local GREEN_STAT = {
    "Spell Power", "Damage Done", "Healing Done", "Ranged Attack Power",
    "Attack Power", "Critical Strike", "Expertise", "Hit", "Haste",
    "Defense", "Dodge", "Parry", "Resistance",
}

function GQ.Data:FormatAuditTip(tip)
    tip = self:SanitizeText(tip)
    if not tip or tip == "" then
        return tip
    end
    -- Wowhead already broke the lines. Rebuilding them is what glued
    -- "Restores" to the next stat and shoved Drop Chance into the middle.
    if tip:find("\n", 1, true) then
        tip = tip:gsub("(Binds when equipped)", "%1\n")
        tip = tip:gsub("(Binds when picked up)", "%1\n")
        -- "Unique-Equipped Finger" is a slot. "Unique-Equipped: Talisman of
        -- Battle (1)" is one Wowhead line; a break there leaves the colon.
        tip = tip:gsub("(Unique%-Equipped)%s*([^:%s])", "%1\n%2")
        tip = tip:gsub("\n+", "\n")
        return tip:match("^%s*(.-)%s*$")
    end
    tip = tip:gsub("(%d)(%u)", "%1 %2")
    tip = tip:gsub("(%l)(%u)", "%1 %2")
    tip = tip:gsub("(%l)(%d)", "%1 %2")
    tip = tip:gsub("(%l)(%+)", "%1 %2")
    tip = tip:gsub("%)(%u)", ")\n%1")
    tip = tip:gsub("%.%(", ".\n(")
    tip = tip:gsub("%.(%u)", ".\n%1")
    tip = tip:gsub("(Binds when equipped)", "%1\n")
    tip = tip:gsub("(Binds when picked up)", "%1\n")
    tip = tip:gsub("(Unique)(%s)", "%1\n")
    tip = tip:gsub(" (%d+) Armor", "\n%1 Armor")
    tip = tip:gsub("(%a)(%d+) Armor", "%1\n%2 Armor")
    tip = tip:gsub("(%d+) Block", "\n%1 Block")
    -- Wowhead prints one line per bonus: "(2) Set : +10 Intellect."
    -- "Set:" and "Set :" both occur. Keep the +N on that line; the stat
    -- splitter below is for "+6 Strength+4 Stamina", not for set bonuses.
    tip = tip:gsub("(%(%d+%)%s*Set%s*:)", "\n%1")
    tip = tip:gsub("(Requires Level %d+)%s+", "%1\n")
    for _, head in ipairs(FOREVER_TIP_BREAKS) do
        tip = tip:gsub("(" .. head .. ")", "\n%1")
    end
    tip = tip:gsub("(%(%d+%)%s*Set%s*:%s*)%+(%d+)", "%1\1%2")
    tip = tip:gsub("%+(%d+)%s+", "\n+%1 ")
    tip = tip:gsub("(%(%d+%)%s*Set%s*:%s*)\1(%d+)", "%1+%2")
    tip = tip:gsub("(%(%d+%)%s*Set%s*:)%s*\n%s*(%+%d+)", "%1 %2")
    -- "Unique-EquippedFinger" is a slot on the next line. A colon stays,
    -- so "Unique-Equipped: Talisman of Battle (1)" is not split.
    tip = tip:gsub("(Unique%-Equipped)%s*([^:%s])", "%1\n%2")
    tip = tip:gsub(" +", " ")
    tip = tip:gsub("\n+", "\n")
    return tip:match("^%s*(.-)%s*$")
end

local GOLD_COIN = "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:2:0|t"
local SILVER_COIN = "|TInterface\\MoneyFrame\\UI-SilverIcon:12:12:2:0|t"
local COPPER_COIN = "|TInterface\\MoneyFrame\\UI-CopperIcon:12:12:2:0|t"

function GQ.Data:FormatSellPriceLine(line)
    local rest = line and line:match("^Sell Price:%s*(.*)$")
    if not rest or rest == "" then
        return line
    end
    local nums = {}
    for n in rest:gmatch("%d+") do
        nums[#nums + 1] = tonumber(n)
    end
    if #nums == 0 then
        return line
    end
    local gold, silver, copper = 0, 0, 0
    if #nums == 1 then
        copper = nums[1]
    elseif #nums == 2 then
        silver, copper = nums[1], nums[2]
    else
        gold, silver, copper = nums[1], nums[2], nums[3]
    end
    local amount = gold * 10000 + silver * 100 + copper
    local coin
    if GetCoinTextureString then
        coin = GetCoinTextureString(amount)
    elseif C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString then
        coin = C_CurrencyInfo.GetCoinTextureString(amount)
    end
    if coin and coin ~= "" then
        return "Sell Price: " .. coin
    end
    local parts = {}
    if gold > 0 then
        parts[#parts + 1] = gold .. GOLD_COIN
    end
    if silver > 0 or gold > 0 then
        parts[#parts + 1] = silver .. SILVER_COIN
    end
    parts[#parts + 1] = copper .. COPPER_COIN
    return "Sell Price: " .. table.concat(parts, " ")
end

local function lua_escape(s)
    return (s:gsub("(%W)", "%%%1"))
end

-- Infer the shared piece prefix from the mashed list ("Savage Gladiator Helm
-- Savage Gladiator Chain..."), not from the set title. "The Gladiator (0/6)"
-- is the Wowhead set name; splitting on "Gladiator" alone cuts every piece.
function GQ.Data:InferSetPiecePrefix(blob, total)
    if not blob or blob == "" then
        return nil
    end
    total = tonumber(total)
    local words = {}
    for w in blob:gmatch("%S+") do
        words[#words + 1] = w
    end
    local best, bestLen = nil, 0
    for len = math.min(4, #words), 1, -1 do
        local prefix = table.concat(words, " ", 1, len)
        local count = 0
        local pos = 1
        while true do
            local a, b = blob:find(prefix, pos, true)
            if not a then
                break
            end
            count = count + 1
            pos = b + 1
        end
        if count >= 2 and len > bestLen then
            best = prefix
            bestLen = len
            if total and count == total then
                return prefix
            end
        end
    end
    return best
end

-- Wowhead stores set blocks as "Cryptstalker Armor (0/9)Cryptstalker BootsCryptstalker Girdle...".
-- After camel-case spacing that is one long line; split it like the client tooltip.
function GQ.Data:SplitSetPieceNames(header, blob, total)
    local family = self:InferSetPiecePrefix(blob, total)
    if not family or family == "" then
        return blob
    end
    local out = blob
    out = out:gsub("of the " .. family, "of the\0" .. family)
    out = out:gsub(" (" .. lua_escape(family) .. ")", "\n" .. family)
    out = out:gsub("of the\0", "of the ")
    out = out:gsub(" (Ring of )", "\nRing of ")
    out = out:gsub(" (Cloak of )", "\nCloak of ")
    out = out:gsub(" (Band of )", "\nBand of ")
    out = out:gsub(" (Pendant of )", "\nPendant of ")
    out = out:gsub(" (Medallion of )", "\nMedallion of ")
    return out
end

function GQ.Data:ExpandForeverSetLines(lines)
    local out = {}
    local i = 1
    while i <= #lines do
        local line = lines[i]
        local req, rest = line:match("^(Requires Level %d+)%s+(.+)$")
        if req and rest then
            out[#out + 1] = req
            line = rest
        end
        local classesLine, afterClasses = line:match("^(Classes: [%a, ]+)%s+(.+)$")
        if classesLine and afterClasses and afterClasses:find("%(%d+/%d+%)") then
            classesLine = classesLine:gsub("%s+$", "")
            -- Keep only real class names; "Classes: Priest Vestments..." is mashed.
            local kept = {}
            for word in classesLine:gmatch("%u%l+") do
                if word == "Warrior" or word == "Paladin" or word == "Hunter"
                    or word == "Rogue" or word == "Priest" or word == "Shaman"
                    or word == "Mage" or word == "Warlock" or word == "Druid" then
                    kept[#kept + 1] = word
                end
            end
            if #kept > 0 then
                out[#out + 1] = "Classes: " .. table.concat(kept, ", ")
                line = afterClasses:match("^%s*(.-)%s*$") or afterClasses
            end
        end
        local name, worn, total, trail = line:match("^(.-)%s*%((%d+)/(%d+)%)%s*(.*)$")
        if name and total then
            out[#out + 1] = name .. " (" .. worn .. "/" .. total .. ")"
            local blob = trail
            if (not blob or blob == "") and lines[i + 1]
                and not lines[i + 1]:find("^%(%d+%) Set")
                and not lines[i + 1]:find("^Sell Price")
                and not lines[i + 1]:find("^Equip:") then
                blob = lines[i + 1]
                i = i + 1
            end
            if blob and blob ~= "" then
                local pieces = self:SplitSetPieceNames(name .. " (" .. worn .. "/" .. total .. ")", blob, total)
                for piece in string.gmatch(pieces .. "\n", "([^\n]*)\n") do
                    piece = piece:match("^%s*(.-)%s*$") or ""
                    if piece ~= "" then
                        out[#out + 1] = self:ResolveSetPieceLine(piece)
                    end
                end
            end
            i = i + 1
        else
            if line ~= "" then
                out[#out + 1] = line
            end
            i = i + 1
        end
    end
    return out
end

function GQ.Data:ForeverLineIsName(line, ...)
    if not line or line == "" then
        return false
    end
    local folded = line:lower()
    for i = 1, select("#", ...) do
        local name = select(i, ...)
        if type(name) == "string" and name ~= "" and folded == name:lower() then
            return true
        end
    end
    return false
end

function GQ.Data:ForeverTooltipLines(tip)
    local text = self:FormatAuditTip(tip)
    if not text then
        return {}
    end
    local lines = {}
    for line in string.gmatch(text .. "\n", "([^\n]*)\n") do
        line = line:match("^%s*(.-)%s*$") or ""
        if line ~= "" then
            if line:find("^Sell Price") then
                line = self:FormatSellPriceLine(line)
            end
            lines[#lines + 1] = line
        end
    end
    local merged = {}
    local i = 1
    while i <= #lines do
        local line = lines[i]
        local nxt = lines[i + 1]
        if line == "Restores" and nxt and (nxt:find("^%+%d+ mana") or nxt:find("^%+%d+ health")) then
            merged[#merged + 1] = "Restores " .. nxt
            i = i + 2
        else
            merged[#merged + 1] = line
            i = i + 1
        end
    end
    return self:SplitForeverLayoutLines(self:ExpandForeverSetLines(merged))
end

function GQ.Data:ForeverLineColor(line)
    if line:find("^Equip:") or line:find("^Use:") or line:find("^Chance on hit")
        or line:find("^Restores") or line:find("mana per 5", 1, true) then
        return 0, 1, 0
    end
    if line:find("^%+") then
        for _, label in ipairs(GREEN_STAT) do
            if line:find(label, 1, true) then
                return 0, 1, 0
            end
        end
        return 1, 1, 1
    end
    if line:find("^%(%d+%) Set") then
        return 0.5, 0.5, 0.5
    end
    if line:find("%(%d+/%d+%)$") then
        return 1, 0.82, 0.1
    end
    if line:find("^Item Level") then
        return 1, 0.82, 0.1
    end
    if line:find("^Sell Price") then
        return 1, 1, 1
    end
    if line:find("^Dropped by") or line:find("^Drop Chance") then
        return 0.62, 0.62, 0.62
    end
    return 1, 1, 1
end

function GQ.Data:IsSetHeaderLine(line)
    return type(line) == "string" and line:find("%(%d+/%d+%)%s*$")
end

-- Client tooltips put slot on the left and armor/weapon type on the right.
-- Wowhead Forever prints them on two lines ("Feet" then "Cloth") or mashes
-- them ("Shoulder Leather"). Lua patterns have no alternation, so this is a
-- lookup, not a "|" pattern.
local EQUIP_SLOTS = {
    "Held In Off-hand", "Held In Off-Hand", "One-Hand", "Two-Hand",
    "Main Hand", "Off Hand", "Shoulder", "Finger", "Trinket", "Chest",
    "Wrist", "Hands", "Waist", "Legs", "Feet", "Head", "Neck", "Back",
    "Ranged", "Thrown", "Relic",
}
local EQUIP_TYPES = {
    "Fist Weapon", "Fishing Pole", "Leather", "Cloth", "Mail", "Plate",
    "Shield", "Sword", "Dagger", "Staff", "Polearm", "Mace", "Axe",
    "Crossbow", "Wand", "Bow", "Gun", "Thrown", "Libram", "Totem", "Idol",
    "Miscellaneous",
}
local EQUIP_SLOT_SET, EQUIP_TYPE_SET = {}, {}
for _, name in ipairs(EQUIP_SLOTS) do
    EQUIP_SLOT_SET[name] = true
end
for _, name in ipairs(EQUIP_TYPES) do
    EQUIP_TYPE_SET[name] = true
end
table.sort(EQUIP_SLOTS, function(a, b)
    return #a > #b
end)

local function mashedSlotType(line)
    for _, slot in ipairs(EQUIP_SLOTS) do
        if line:sub(1, #slot) == slot then
            local rest = line:sub(#slot + 1):match("^%s*(.-)%s*$")
            if rest and rest ~= "" and EQUIP_TYPE_SET[rest] then
                return slot, rest
            end
        end
    end
end

function GQ.Data:SplitForeverLayoutLines(lines)
    local out = {}
    local i = 1
    while i <= #lines do
        local line = lines[i]
        local nxt = lines[i + 1]
        if type(line) ~= "string" then
            out[#out + 1] = line
            i = i + 1
        else
            local left, right = mashedSlotType(line)
            if left and right then
                out[#out + 1] = { left = left, right = right }
                i = i + 1
            elseif EQUIP_SLOT_SET[line] and type(nxt) == "string" and EQUIP_TYPE_SET[nxt] then
                out[#out + 1] = { left = line, right = nxt }
                i = i + 2
            else
                local dmg, spd = line:match("^(%d+ %- %d+ Damage)%s+(Speed [%d%.]+)$")
                if dmg and spd then
                    out[#out + 1] = { left = dmg, right = spd }
                    i = i + 1
                elseif line:match("^%d+ %- %d+ Damage$") and type(nxt) == "string" and nxt:match("^Speed ") then
                    out[#out + 1] = { left = line, right = nxt }
                    i = i + 2
                else
                    out[#out + 1] = line
                    i = i + 1
                end
            end
        end
    end
    return out
end

function GQ.Data:AddForeverTooltipLines(tooltip, lines, displayName, auditName)
    local setPhase
    local worn = 0
    local lastBlank = false
    local wrapWidth = 300

    local function addBlank()
        if lastBlank then
            return
        end
        tooltip:AddLine(" ")
        lastBlank = true
    end

    -- A width has to exist before wrap, or the words sit on one row.
    -- SetMinimumWidth is what gives Equip and set-bonus lines a real edge
    -- to break on, instead of chopping them into 64-character rows.
    if wrapWidth and tooltip.SetMinimumWidth then
        tooltip:SetMinimumWidth(wrapWidth)
    end

    local function addText(text, r, g, b, wrap)
        if not wrap or not text or tooltip.SetMinimumWidth then
            tooltip:AddLine(text, r, g, b, wrap and true or false)
            return
        end
        local current = ""
        for word in text:gmatch("%S+") do
            if current ~= "" and (#current + 1 + #word) > 72 then
                tooltip:AddLine(current, r, g, b, false)
                current = word
            elseif current == "" then
                current = word
            else
                current = current .. " " .. word
            end
        end
        if current ~= "" then
            tooltip:AddLine(current, r, g, b, false)
        end
    end

    for _, line in ipairs(lines) do
        if type(line) == "table" then
            tooltip:AddDoubleLine(GQ.TL(line.left or ""), GQ.TL(line.right or ""), 1, 1, 1, 1, 1, 1)
            lastBlank = false
        else
            local isHeader = self:IsSetHeaderLine(line)
            local isBonus = line:find("^%(%d+%) Set")
            local isTail = line:find("^Sell Price") or line:find("^Dropped by") or line:find("^Drop Chance")
            if isHeader then
                addBlank()
                setPhase = "pieces"
                worn = tonumber(line:match("%((%d+)/%d+%)%s*$")) or 0
            elseif isBonus then
                setPhase = "bonus"
            elseif isTail then
                if setPhase == "bonus" or setPhase == "pieces" then
                    addBlank()
                end
                setPhase = nil
            end

            -- Skip a leftover title line. Never drop the hovered piece from the set list.
            if setPhase == "pieces" or not self:ForeverLineIsName(line, displayName, auditName) then
                local text = line
                if setPhase == "pieces" and not isHeader and not text:find("^%s") then
                    text = "  " .. text
                end
                local lr, lg, lb
                if isHeader then
                    lr, lg, lb = 1, 0.82, 0.1
                elseif isBonus then
                    local need = tonumber(line:match("^%((%d+)%) Set"))
                    if need and worn >= need then
                        lr, lg, lb = 0, 1, 0
                    else
                        lr, lg, lb = 0.5, 0.5, 0.5
                    end
                elseif setPhase == "pieces" then
                    lr, lg, lb = 0.5, 0.5, 0.5
                else
                    lr, lg, lb = self:ForeverLineColor(line)
                end

                local wrap = isBonus or (not isHeader and setPhase ~= "pieces" and not isTail)
                if setPhase == "pieces" and not isHeader then
                    text = text:gsub("^(%s*)(.-)$", function(pad, name) return pad .. GQ.TN("item", name) end)
                else
                    text = GQ.TL(text)
                end
                addText(text, lr, lg, lb, wrap)
                lastBlank = false
            end
        end
    end
end

function GQ.Data:ResolveSetPieceLine(line)
    local id = line and line:match("^Item #(%d+)$")
    if not id then
        return line
    end
    id = tonumber(id)
    local name = self:GetItemDisplayName(id)
    if name then
        return name
    end
    self:RequestItemInfo(id, true)
    return line
end

function GQ.Data:ReadScannerLeftLines(scanner)
    local name = scanner and scanner.GetName and scanner:GetName()
    local out = {}
    local n = (scanner and scanner.NumLines and scanner:NumLines()) or 0
    for i = 1, n do
        local fs = name and _G[name .. "TextLeft" .. i]
        local text = GQ.PublicText(fs and fs.GetText and fs:GetText())
        if text then
            text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", ""):gsub("%s+$", "")
        end
        if text and text ~= "" then
            out[#out + 1] = text
        end
    end
    return out
end

function GQ.Data:ParseSetBlockFromLines(lines)
    local start
    for i = 1, #lines do
        if lines[i]:find("%(%d+/%d+%)$") then
            start = i
            break
        end
    end
    if not start then
        return nil
    end
    local block = { header = lines[start], pieces = {}, bonuses = {} }
    for i = start + 1, #lines do
        local line = lines[i]
        if line:find("^Requires Level") or line:find("^Sell Price") or line:find("^Dropped")
            or line:find("^You haven") or line:find("^Press F")
            or line:find("^Item Level") or line:find("^Binds when") or line:find("^Durability") then
            break
        end
        if line:find("^Classes:") or line:find("^Item #") or self:IsSetHeaderLine(line) then
            -- Classes can sit above or below the bonuses; Item # / extra headers are not pieces.
        elseif line:find("^%(%d+%) Set") then
            block.bonuses[#block.bonuses + 1] = line
        else
            block.pieces[#block.pieces + 1] = line
        end
    end
    return block
end

function GQ.Data:ClientSetBlockIsUsable(block)
    if not block or not block.bonuses or #block.bonuses == 0 then
        return false
    end
    if block.header then
        local total = tonumber(block.header:match("%(%d+/(%d+)%)"))
        if total == 0 then
            return false
        end
    end
    local filled = 0
    for i = 1, #block.bonuses do
        local rest = block.bonuses[i]:match("^%(%d+%) Set%s*:?%s*(.*)$")
        if rest and rest:match("%S") then
            filled = filled + 1
        end
    end
    return filled > 0
end

function GQ.Data:ScannerSetLooksComplete(lines)
    for i = 1, #lines do
        if lines[i]:find("^Sell Price") or lines[i]:find("^Classes:") or lines[i]:find("^Press F") then
            return true
        end
    end
    return false
end

function GQ.Data:InvalidateClientSetBlock(itemId)
    if itemId and self._clientSetBlock then
        self._clientSetBlock[itemId] = nil
    end
end

-- Use the live client set block only when it actually has (2)/(4)/… bonuses.
-- Empty client bonuses (Savage Gladiator) stay on the Wowhead Forever piece list.
function GQ.Data:GetClientSetBlock(itemId)
    if not itemId then
        return nil, false
    end
    self._clientSetBlock = self._clientSetBlock or {}
    local cached = self._clientSetBlock[itemId]
    if cached ~= nil then
        if cached == false then
            return nil, false
        end
        return cached, false
    end

    self:RequestItemInfo(itemId, true)
    local scanner = self:GetTooltipScanner()
    scanner:SetOwner(UIParent, "ANCHOR_NONE")
    scanner:ClearLines()
    if not self:SetTooltipItem(scanner, itemId) or self:TooltipLooksRetrieving(scanner) then
        scanner:Hide()
        return nil, true
    end
    local lines = self:ReadScannerLeftLines(scanner)
    scanner:Hide()
    local block = self:ParseSetBlockFromLines(lines)
    if not block then
        if self:ScannerSetLooksComplete(lines) then
            self._clientSetBlock[itemId] = false
            return nil, false
        end
        return nil, true
    end
    if #block.bonuses > 0 and self:ClientSetBlockIsUsable(block) then
        self._clientSetBlock[itemId] = block
        return block, false
    end
    if self:ScannerSetLooksComplete(lines) then
        self._clientSetBlock[itemId] = false
        return nil, false
    end
    return nil, true
end

function GQ.Data:SetBlockEnds(line)
    return type(line) == "string" and (
        line:find("^Sell Price") or line:find("^Dropped by") or line:find("^Drop Chance")
        or line:find("^Requires Level") or line:find("^Classes:")
        or line:find("^Equip:") or line:find("^Use:") or line:find("^Chance on hit")
        or line:find("^Item Level") or line:find("^Binds") or line:find("^Durability")
        or line:find("^%+") or line:find(" Armor$")
    )
end

-- Swap in the live client set where the Wowhead set sits. Leave every other
-- line where Wowhead put it. Pulling Requires Level and Drop Chance out is
-- what parked Drop Chance between Equip and Requires Level.
function GQ.Data:ReplaceSetBlock(lines, block)
    if not block or not block.header then
        return lines
    end
    local function emitSet(out)
        out[#out + 1] = block.header
        for p = 1, #block.pieces do
            out[#out + 1] = block.pieces[p]
        end
        for b = 1, #block.bonuses do
            out[#out + 1] = block.bonuses[b]
        end
    end

    local out = {}
    local i = 1
    local replaced = false
    while i <= #lines do
        local line = lines[i]
        local start = type(line) == "string" and (
            self:IsSetHeaderLine(line) or line:find("^Item #") or line:find("^%(%d+%) Set"))
        if start and not replaced then
            emitSet(out)
            replaced = true
            i = i + 1
            while i <= #lines do
                local nxt = lines[i]
                if type(nxt) ~= "string" or self:SetBlockEnds(nxt) then
                    break
                end
                i = i + 1
            end
        else
            out[#out + 1] = line
            i = i + 1
        end
    end
    if replaced then
        return out
    end

    local inserted = {}
    local did = false
    for n = 1, #lines do
        local line = lines[n]
        if not did and self:SetBlockEnds(line) and (
            line:find("^Sell Price") or line:find("^Dropped by") or line:find("^Drop Chance")) then
            emitSet(inserted)
            did = true
        end
        inserted[#inserted + 1] = line
    end
    if not did then
        emitSet(inserted)
    end
    return inserted
end

function GQ.Data:LinesHaveSetHeader(lines)
    for i = 1, #lines do
        if self:IsSetHeaderLine(lines[i]) then
            return true
        end
    end
    return false
end

function GQ.Data:TipLinesHaveSetBonus(lines)
    for i = 1, #lines do
        local line = lines[i]
        if type(line) == "string" and line:find("^%(%d+%) Set") then
            return true
        end
    end
    return false
end

function GQ.Data:ApplyClientSetBlock(lines, block)
    if not block or not block.bonuses or #block.bonuses == 0 then
        return lines
    end
    local pieces = {}
    for i = 1, #(block.pieces or {}) do
        local piece = block.pieces[i]
        if piece and piece ~= "" and not piece:find("^Item #") and not self:IsSetHeaderLine(piece) then
            pieces[#pieces + 1] = piece
        end
    end
    return self:ReplaceSetBlock(lines, {
        header = block.header,
        pieces = pieces,
        bonuses = block.bonuses,
    })
end

-- Imbued result items. Printed stats stay the normal colors. Only the effect
-- the scroll adds is grey. Do not repeat that effect from entry.proc.
-- In its place: "Use: Combine the <base weapon> and <scroll>."
-- Add a row here and imbueBase / imbueScroll on the client override when
-- another weapon is made the same way.
local CLIENT_IMBUE = {
    [276631] = {
        scroll = "Imbue Blade",
        base = "Blade of Silverlaine",
        effect = {
            "Melee attacks deal",
            "against Frozen",
        },
    },
}

function GQ.Data:HideImbueScrollTooltip()
    if self._imbueTip then
        self._imbueTip:Hide()
    end
end

function GQ.Data:ShowImbueScrollTooltip(owner, info)
    if not owner or not info or not info.scroll then
        return
    end
    if not self._imbueTip then
        self._imbueTip = CreateFrame("GameTooltip", "GearQuestImbueTooltip", UIParent, "GameTooltipTemplate")
    end
    local tip = self._imbueTip
    tip:SetOwner(owner, "ANCHOR_NONE")
    tip:ClearAllPoints()
    tip:SetPoint("LEFT", owner, "RIGHT", 8, 0)
    tip:SetText(info.scroll, 0.75, 0.75, 0.75)
    tip:Show()
end

function GQ.Data:ImbueInfo(itemId)
    return CLIENT_IMBUE[itemId]
end

function GQ.Data:ImbueCombineLine(info)
    if not info or not info.base or info.base == "" or not info.scroll or info.scroll == "" then
        return nil
    end
    return "Use: Combine the " .. info.base .. " and " .. info.scroll .. "."
end

function GQ.Data:LineIsImbued(text, info)
    if not text or not info or not info.effect then
        return false
    end
    for i = 1, #info.effect do
        if text:find(info.effect[i], 1, true) then
            return true
        end
    end
    return false
end

function GQ.Data:TooltipAlreadySays(tooltip, text)
    if not tooltip or not text or text == "" or not tooltip.NumLines or not tooltip.GetName then
        return false
    end
    local name = tooltip:GetName()
    if not name then
        return false
    end
    local function norm(value)
        value = tostring(value or "")
        value = value:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        value = value:gsub("%s+", " ")
        if strtrim then
            value = strtrim(value)
        end
        return value:lower()
    end
    local needle = norm(text)
    if needle == "" then
        return false
    end
    local body = needle:match("^[^:]+:%s*(.+)$")
    if not body or #body < 12 then
        body = nil
    end
    for i = 1, tooltip:NumLines() do
        local fs = _G[name .. "TextLeft" .. i]
        local line = fs and fs.GetText and fs:GetText()
        if line and line ~= "" then
            local hay = norm(line)
            if hay == needle or (hay ~= "" and hay:find(needle, 1, true)) or (body and hay:find(body, 1, true)) then
                return true
            end
        end
    end
    return false
end

function GQ.Data:AppendImbueOrProc(tooltip, entry)
    if not tooltip or not entry then
        return
    end
    local info = self:ImbueInfo(entry.itemId)
    if info then
        local line = self:ImbueCombineLine(info)
        if line and not self:TooltipAlreadySays(tooltip, line) then
            tooltip:AddLine(" ")
            tooltip:AddLine(line, 0, 1, 0, true)
        end
        return
    end
    if entry.proc and entry.proc ~= "" and not self:TooltipAlreadySays(tooltip, entry.proc) then
        tooltip:AddLine(" ")
        tooltip:AddLine(GQ.TL(entry.proc), 1, 1, 1, true)
    end
end

function GQ.Data:ApplyImbueTooltipLines(tooltip, itemId)
    self:HideImbueScrollTooltip()
    local pool = tooltip and tooltip.gqImbueButtons
    if pool then
        for i = 1, #pool do
            pool[i]:Hide()
        end
    end
    local info = CLIENT_IMBUE[itemId]
    if not info or not tooltip or not tooltip.NumLines or not tooltip.GetName then
        return
    end
    local name = tooltip:GetName()
    if not name then
        return
    end
    if not self._imbueHooked and GameTooltip and GameTooltip.HookScript then
        GameTooltip:HookScript("OnHide", function()
            GQ.Data:HideImbueScrollTooltip()
        end)
        self._imbueHooked = true
    end
    pool = tooltip.gqImbueButtons or {}
    tooltip.gqImbueButtons = pool
    local used = 0
    local n = tooltip:NumLines() or 0
    for i = 1, n do
        local fs = _G[name .. "TextLeft" .. i]
        local text = fs and fs.GetText and fs:GetText()
        if text and self:LineIsImbued(text, info) then
            fs:SetTextColor(0.55, 0.55, 0.55)
            used = used + 1
            local btn = pool[used]
            if not btn then
                btn = CreateFrame("Button", nil, tooltip)
                btn:SetScript("OnEnter", function(self)
                    GQ.Data:ShowImbueScrollTooltip(self, self.gqImbue)
                end)
                btn:SetScript("OnLeave", function()
                    GQ.Data:HideImbueScrollTooltip()
                end)
                pool[used] = btn
            end
            btn.gqImbue = info
            btn:ClearAllPoints()
            btn:SetAllPoints(fs)
            btn:SetFrameLevel((tooltip:GetFrameLevel() or 0) + 20)
            btn:Show()
        end
    end
end

-- Stored Wowhead tip. The hunt hover does not call this. It uses the
-- client tooltip. Kept for a caller that still wants the stored lines.
-- The client still shows Classic Equip:
-- "Increases damage and healing done by up to N" for items that Wowhead
-- already prints as +N Spell Power / Damage Done / Healing Done.
function GQ.Data:ShowForeverItemTooltip(tooltip, entry)
    if not tooltip or not entry then
        return false
    end
    local audit = self:GetForeverAudit(entry.itemId)
    if not audit or not audit.tip or audit.tip == "" then
        return false
    end

    local displayName = (self.ShownEntryName and self:ShownEntryName(entry))
        or self:GetEntryDisplayName(entry) or audit.name or ("Item " .. tostring(entry.itemId))
    local quality = self:GetItemQualityForDisplay(entry.itemId)
    local r, g, b = 1, 0.82, 0
    local c = ITEM_QUALITY_COLORS and quality and ITEM_QUALITY_COLORS[quality]
    if c then
        r, g, b = c.r, c.g, c.b
    elseif quality then
        r, g, b = GetItemQualityColor(quality)
    end

    tooltip:ClearLines()
    tooltip:SetText(displayName, r, g, b)

    if audit.status == "missing" then
        tooltip:AddLine(L["Not found on Wowhead Forever"], 1, 0.2, 0.2)
    end

    local lines = self:ForeverTooltipLines(audit.tip)
    -- Wowhead already listed the bonuses. The client block was moving
    -- Requires Level and Drop Chance out of that order.
    local clientSet, setPending
    if not self:TipLinesHaveSetBonus(lines) then
        clientSet, setPending = self:GetClientSetBlock(entry.itemId)
        if clientSet and clientSet.bonuses and #clientSet.bonuses > 0 then
            lines = self:ApplyClientSetBlock(lines, clientSet)
        end
    end
    self._pendingClientSet = setPending and self:LinesHaveSetHeader(lines)
    self:AddForeverTooltipLines(tooltip, lines, displayName, audit.name)

    self:AppendImbueOrProc(tooltip, entry)
    self:AppendSuffixRangeLines(tooltip, entry)
    local suffixHint = self:GetSuffixHint(entry)
    if suffixHint then
        tooltip:AddLine(" ")
        tooltip:AddLine(L["Target random enchant: "] .. suffixHint, 0.7, 0.9, 1, true)
    end
    self:AppendDatamineNotice(tooltip, entry)
    self:ApplyImbueTooltipLines(tooltip, entry.itemId)
    return true
end

function GQ.Data:GetSuffixHint(entry)
    if not entry or not entry.suffix then
        return nil
    end

    local parts = { L[entry.suffix] }
    if entry.suffixRange and entry.suffixRange ~= "" then
        parts[#parts + 1] = GQ.TL(self:FormatSuffixRangeText(entry.suffixRange) or entry.suffixRange)
    elseif entry.suffixId then
        parts[#parts + 1] = string.format(L["tier %s"], tostring(entry.suffixId))
    end

    local hint = table.concat(parts, ", ")
    if entry.suffixChance then
        hint = hint .. string.format(L[" (slim ~%s%% roll -- BiS if you get it)"], tostring(entry.suffixChance))
    end

    return hint
end

-- Novelty on-use effects (fall damage/speed, drunk, party-only buffs, etc.) are not
-- real upgrades for the level band — hide them from picks.
local NOVELTY_PROC_PATTERNS = {
    "fall speed",
    "fall damage",
    "slow fall",
    "safe fall",
    "parachute",
    "gets you quite drunk",
    "unless it explodes",
    "turns the target into a chicken",
    "look far into the distance",
    "nearby party members",
    "party members within",
    "summons the truesilver boar",
}

function GQ.Data:GetEntryProcText(entry)
    if not entry then
        return nil
    end

    if entry.proc and entry.proc ~= "" then
        return entry.proc
    end

    local facts = self.itemFacts
    if facts and entry.itemId then
        local fact = facts[entry.itemId]
        if fact and fact.proc and fact.proc ~= "" then
            return fact.proc
        end
    end

    return nil
end

function GQ.Data:IsNoveltyProcItem(entry)
    local proc = self:GetEntryProcText(entry)
    if not proc then
        return false
    end

    local lower = string.lower(tostring(proc))
    for i = 1, #NOVELTY_PROC_PATTERNS do
        if lower:find(NOVELTY_PROC_PATTERNS[i], 1, true) then
            return true
        end
    end

    return false
end

-- Ranged weapons whose DPS/procs only matter for Hunters (pull-slot filler for others).
GQ.Data.HUNTER_ONLY_RANGED_ITEMS = {
    [2825] = true, -- Bow of Searing Arrows
}

function GQ.Data:IsHunterOnlyRangedItem(entry)
    if not entry or not entry.itemId then
        return false
    end
    return self.HUNTER_ONLY_RANGED_ITEMS[entry.itemId] == true
end

-- Melee attack-speed on-use (not spell haste) — bear/feral only for druids.
GQ.Data.DRUID_MELEE_HASTE_ITEMS = {
    [9449] = true, -- Manual Crowd Pummeler
}

function GQ.Data:IsDruidMeleeHasteForCaster(entry)
    if not entry or not entry.itemId then
        return false
    end
    if not self.DRUID_MELEE_HASTE_ITEMS[entry.itemId] then
        return false
    end
    if not entry.specs then
        return false
    end
    return entry.specs.balance or entry.specs.restoration
end

-- Rune Broker relics are sold by different NPCs per faction (ingest_forever_wowhead.py).
-- Generated itemFacts are keyed by itemId only, so Alliance broker copy must not
-- gate Horde lists at display time until the next re-score removes bad rows.
GQ.Data.RUNE_BROKER_ALLIANCE = {
    [205420] = true, [208849] = true, [208851] = true, [211472] = true,
}
GQ.Data.RUNE_BROKER_HORDE = {
    [206381] = true, [206382] = true, [206386] = true, [206387] = true,
    [206388] = true, [225838] = true,
}
GQ.Data.RUNE_BROKER_BOTH = {
    [206954] = true, [208414] = true, [208689] = true,
    [210534] = true, [220915] = true, [227444] = true,
}
GQ.Data.RUNE_BROKER_INSTRUCTIONS = {
    Alliance = "Bought from Rune Broker in Stormwind, Ironforge, Darnassus, Elwynn Forest, Dun Morogh, and Teldrassil.",
    Horde = "Bought from Rune Broker in Orgrimmar, Thunder Bluff, Undercity, Durotar, Mulgore, and Tirisfal Glades.",
    Both = "Bought from Rune Broker in Stormwind, Ironforge, Darnassus, Elwynn Forest, Dun Morogh, and Teldrassil, "
        .. "and in Orgrimmar, Thunder Bluff, Undercity, Durotar, Mulgore, and Tirisfal Glades.",
}

-- Capitals only. A both-faction quest can start in the Barrens or Elwynn.
-- A pin inside the other faction's city still stays off that side.
GQ.Data.FACTION_CITY_DENY = {
    Alliance = {
        ["Orgrimmar"] = true, ["Thunder Bluff"] = true, ["Undercity"] = true,
    },
    Horde = {
        ["Stormwind City"] = true, ["Ironforge"] = true, ["Darnassus"] = true,
    },
}

-- One-faction maps (mirrors pipeline ALLIANCE_MAPS / HORDE_MAPS). A pin in the
-- other faction's city is never shown, even when the spot was tagged wrong.
GQ.Data.FACTION_ZONE_DENY = {
    Alliance = {
        ["Valley of Trials"] = true, ["Durotar"] = true, ["Razor Hill"] = true, ["Orgrimmar"] = true,
        ["Mulgore"] = true, ["Camp Narache"] = true, ["Thunder Bluff"] = true, ["Deathknell"] = true,
        ["Tirisfal Glades"] = true, ["Brill"] = true, ["Undercity"] = true,
        ["Silverpine Forest"] = true, ["The Barrens"] = true, ["Camp Mojache"] = true,
    },
    Horde = {
        ["Northshire Valley"] = true, ["Elwynn Forest"] = true, ["Dun Morogh"] = true,
        ["Coldridge Valley"] = true, ["Kharanos"] = true, ["Teldrassil"] = true, ["Shadowglen"] = true,
        ["Darnassus"] = true, ["Ironforge"] = true, ["Stormwind City"] = true, ["Loch Modan"] = true,
        ["Westfall"] = true, ["Darkshore"] = true, ["Redridge Mountains"] = true, ["Duskwood"] = true,
    },
}

-- A dungeon door, a boss, a rare, or a farm is the place itself. Wailing
-- Caverns is in the Barrens and both factions walk in, so that pin is not
-- a Horde leveling pin. A quest start ignores that leveling-zone list, and
-- still hides a pin inside the other faction's capital. City vendors stay.
function GQ.Data:PinIgnoresFactionZone(row)
    local note = row and row.note
    if note == "beginning of the quest or chain" then
        return "quest"
    end
    if note == "where this rare spawns"
        or note == "a farming spot"
        or note == "where the recipe drops"
        or note == "entrance to dungeon or raid"
        or note == "where this boss spawns"
        or note == "one of the spots to farm it" then
        return true
    end
    -- Ratchet sits on the Barrens map, and both factions shop there. A row
    -- whose pins are all untagged and all on that one map is the shop.
    -- Darkmoon Faire keeps one pin in Elwynn and one in Mulgore, so the
    -- map list still shows each faction its own faire.
    if note == "vendor that sells this" or note == "vendor that sells the recipe" then
        local spots = row.spots
        if not spots or #spots == 0 then
            return false
        end
        local map = spots[1].map
        for i = 1, #spots do
            local spot = spots[i]
            if (spot.faction and spot.faction ~= "") or spot.map ~= map then
                return false
            end
        end
        return true
    end
    return false
end

function GQ.Data:SpotVisible(spot, faction, ignoreMapDeny)
    if not spot then
        return false
    end
    if ignoreMapDeny == "quest" then
        local cities = faction and self.FACTION_CITY_DENY and self.FACTION_CITY_DENY[faction]
        if cities and spot.map and cities[spot.map] then
            return false
        end
    elseif not ignoreMapDeny then
        local deny = faction and self.FACTION_ZONE_DENY[faction]
        if deny and spot.map and deny[spot.map] then
            return false
        end
    end
    if spot.faction and spot.faction ~= "" and faction and spot.faction ~= faction then
        return false
    end
    return true
end

-- On-use AOE / novelty trinkets that are not real stat upgrades for leveling BiS.
GQ.Data.EXCLUDED_ITEMS = {
    [13515] = true, -- Ramstein's Lightning Bolts
}

function GQ.Data:IsExcludedItem(entry)
    if not entry or not entry.itemId then
        return false
    end
    return self.EXCLUDED_ITEMS[entry.itemId] == true
end

function GQ.Data:EntryMatchesPlayerFaction(entry)
    if not entry then
        return false
    end

    local faction = GQ:GetEffectiveFaction()
    if entry.factions and not entry.factions[faction] then
        return false
    end

    local itemId = entry.itemId
    -- Rune Broker relics are not hunts. Wowhead still marks them unconfirmed.
    if itemId and (self.RUNE_BROKER_ALLIANCE[itemId] or self.RUNE_BROKER_HORDE[itemId] or self.RUNE_BROKER_BOTH[itemId]) then
        return false
    end
    if entry.npc == "Rune Broker" then
        return false
    end

    -- A faction zone is not a lock on every hunt. The Barrens is the example.
    -- Elwynn does not hide a wolf from Horde, and the Barrens does not hide a
    -- drop or a both-faction quest from Alliance. A Horde-only hunt stays off
    -- Alliance, and an Alliance-only hunt stays off Horde.
    local zone = entry.zone
    local openHunt = entry.sourceType == "world_drop" or entry.sourceType == "rare_npc"
        or entry.sourceType == "quest_reward"
    if not openHunt and not entry.zoneOpen and zone and self.FACTION_ZONE_DENY[faction] and self.FACTION_ZONE_DENY[faction][zone] then
        return false
    end

    local function lockedSide(tbl)
        local side = tbl and itemId and tbl[itemId]
        return side and side ~= faction
    end
    if lockedSide(self.questFaction) or lockedSide(self.vendorSide) or lockedSide(self.dropFaction) then
        return false
    end

    -- A quest whose every pin is the other faction's city is not this side's quest.
    if entry.sourceType == "quest_reward" and entry.itemId
        and not self:CoordinateAllowsFaction(entry.itemId, faction) then
        return false
    end

    return true
end

function GQ.Data:GetEntryInstructions(entry)
    if not entry then
        return nil
    end

    local text = entry.instructions
    local itemId = entry.itemId
    -- Tremors of the Earth and Broken Alliances reward the same four pieces.
    -- The stored paragraph is Garek. Horde starts with Gorn.
    if itemId and (itemId == 11193 or itemId == 11194 or itemId == 11195 or itemId == 11196) then
        local faction = GQ.GetEffectiveFaction and GQ:GetEffectiveFaction()
        if faction == "Horde" then
            text = "Reward from the quest 'Broken Alliances'. Pick it over the other reward choices. Starts with Gorn in the Badlands. Objective: Use the Sign of the Earth to activate the Pillars of Diamond, Opal, and Amethyst and obtain the Runestones. Place the runestones in the Seal of the Earth to free Blacklash and Hematus. Slay them and return Blacklash's Bindings, the Chains of Hematus, and the Sign of the Earth to Gorn."
        end
    end
    if itemId and (self.RUNE_BROKER_ALLIANCE[itemId] or self.RUNE_BROKER_HORDE[itemId]) then
        local faction = GQ:GetEffectiveFaction()
        if self.RUNE_BROKER_ALLIANCE[itemId] and self.RUNE_BROKER_HORDE[itemId] then
            text = self.RUNE_BROKER_INSTRUCTIONS.Both
        elseif faction == "Horde" and self.RUNE_BROKER_HORDE[itemId] then
            text = self.RUNE_BROKER_INSTRUCTIONS.Horde
        else
            text = self.RUNE_BROKER_INSTRUCTIONS.Alliance
        end
    end

    return text
end

-- The stored line names one seller. The pin is the closest seller, so the
-- description names that person. A later sentence, such as the honor cost, stays.
function GQ.Data:VendorBoughtLine(entry)
    if not entry or entry.sourceType ~= "vendor" then
        return nil
    end
    local spot = self.NearestCoordinateSpot and self:NearestCoordinateSpot(entry.itemId)
    local npc = spot and spot.npc
    if type(npc) ~= "string" or npc == "" then
        return nil
    end
    local text = self:GetEntryInstructions(entry) or entry.instructions or ""
    local note = " (be aware that some vendors sell items at random)"
    local rest = text:match("^Bought from .-%.%s*(.*)$")
    if rest ~= nil then
        if rest ~= "" then
            return "Bought from " .. npc .. "." .. note .. " " .. rest
        end
        return "Bought from " .. npc .. "." .. note
    end
    -- "Bought from " is 12 characters. A line with no period still names this seller.
    if text == "" or text:sub(1, 12) == "Bought from " then
        return "Bought from " .. npc .. "." .. note
    end
    return nil
end

function GQ.Data:HuntIconCount(count, texture)
    return tostring(count) .. "|T" .. texture .. ":0:0:2:0|t"
end

-- The number sits beside the same coin used in the money frame. Zero
-- denominations are left out, the same way the game writes a price.
function GQ.Data:CoinIcons(copper)
    copper = math.floor(tonumber(copper) or 0)
    if copper <= 0 then
        return nil
    end
    if GetCoinTextureString then
        local text = GetCoinTextureString(copper)
        if type(text) == "string" and text ~= "" then
            return (text:gsub("^%s+", ""):gsub("%s+$", ""))
        end
    end
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local rest = copper % 100
    local parts = {}
    if gold > 0 then
        parts[#parts + 1] = self:HuntIconCount(gold, "Interface\\MoneyFrame\\UI-GoldIcon")
    end
    if silver > 0 then
        parts[#parts + 1] = self:HuntIconCount(silver, "Interface\\MoneyFrame\\UI-SilverIcon")
    end
    if rest > 0 or #parts == 0 then
        parts[#parts + 1] = self:HuntIconCount(rest, "Interface\\MoneyFrame\\UI-CopperIcon")
    end
    return table.concat(parts, " ")
end

function GQ.Data:StripGenericVendorCost(text)
    if type(text) ~= "string" or text == "" then
        return text
    end
    local cleaned = text
    cleaned = cleaned:gsub("%s*Costs Honor Points and tokens %(Marks of Honor%)%.?", "")
    cleaned = cleaned:gsub("%s*%-?%s*[Cc]osts tokens or reputation%.?", "")
    cleaned = cleaned:gsub("%s%s+", " ")
    cleaned = cleaned:gsub("%s+%.", ".")
    cleaned = cleaned:gsub("^%s+", ""):gsub("%s+$", "")
    if cleaned == "" then
        return nil
    end
    return cleaned
end

-- copper is the in-game money price. honor is honor points. tokens are
-- {count, icon} or {count, icon, id}. The icon has no Interface\\Icons\\
-- prefix. Honor, a mark, and Tarnished Undermine Real (3469) are buttons
-- so the tooltip can open. Honor uses the faction honor icon. The id on
-- a mark is the item. Honor Points are currency 1792.
local UNDERMINE_REAL = 3469
local HONOR_CURRENCY = 1792

function GQ.Data:VendorCostLine(entry)
    local row = self.vendorCost and entry and entry.itemId and self.vendorCost[entry.itemId]
    if type(row) ~= "table" then
        return nil
    end
    local copper = row.copper
    if type(row.sellers) == "table" then
        local spot = self.NearestCoordinateSpot and entry.itemId and self:NearestCoordinateSpot(entry.itemId)
        local npc = spot and spot.npc
        if type(npc) == "string" and row.sellers[npc] then
            copper = row.sellers[npc]
        end
    end
    local segments = {}
    local hover = false
    local function addText(text)
        if not text or text == "" then
            return
        end
        local last = segments[#segments]
        if last and last.text then
            last.text = last.text .. text
        else
            segments[#segments + 1] = { text = text }
        end
    end
    local function addIcon(icon)
        segments[#segments + 1] = icon
        hover = true
    end
    addText("Costs ")
    local coins = self:CoinIcons(copper)
    if coins then
        addText(coins)
        addText(" ")
    end
    local honor = tonumber(row.honor)
    if honor and honor > 0 then
        local faction = GQ.GetEffectiveFaction and GQ:GetEffectiveFaction()
        local texture = faction == "Horde"
            and "Interface\\PVPFrame\\PVP-Currency-Horde"
            or "Interface\\PVPFrame\\PVP-Currency-Alliance"
        addText(tostring(math.floor(honor)))
        addIcon({ currencyId = HONOR_CURRENCY, icon = texture })
        addText(" ")
    end
    if type(row.tokens) == "table" then
        for i = 1, #row.tokens do
            local token = row.tokens[i]
            local count = token and tonumber(token[1])
            local icon = token and token[2]
            local currencyId = token and tonumber(token[3])
            if count and count > 0 and type(icon) == "string" and icon ~= "" then
                count = math.floor(count)
                addText(tostring(count))
                if currencyId == UNDERMINE_REAL then
                    addIcon({
                        currencyId = currencyId,
                        icon = "Interface\\Icons\\" .. icon,
                    })
                elseif currencyId then
                    addIcon({
                        itemId = currencyId,
                        icon = "Interface\\Icons\\" .. icon,
                    })
                else
                    addIcon({ icon = "Interface\\Icons\\" .. icon })
                end
                addText(" ")
            end
        end
    end
    local last = segments[#segments]
    if last and last.text then
        last.text = last.text:gsub("%s+$", "")
        if last.text == "" then
            segments[#segments] = nil
        end
    end
    if #segments == 0 or (not hover and not coins) then
        return nil
    end
    addText(".")
    if not hover then
        local text = ""
        for i = 1, #segments do
            text = text .. (segments[i].text or "")
        end
        return text
    end
    return nil, { segments = segments }
end

local PVP_RANK_TITLES = {
    { "Lieutenant Commander's", "Lieutenant Commander (Rank 10)" },
    { "Lieutenant General's", "Lieutenant General (Rank 11)" },
    { "Knight-Lieutenant's", "Knight-Lieutenant (Rank 7)" },
    { "Knight-Captain's", "Knight-Captain (Rank 8)" },
    { "Knight-Champion's", "Knight-Champion (Rank 9)" },
    { "Senior Sergeant's", "Senior Sergeant (Rank 4)" },
    { "Master Sergeant's", "Master Sergeant (Rank 4)" },
    { "Sergeant Major's", "Sergeant Major (Rank 5)" },
    { "First Sergeant's", "First Sergeant (Rank 5)" },
    { "Field Marshal's", "Field Marshal (Rank 13)" },
    { "Grand Marshal's", "Grand Marshal (Rank 14)" },
    { "Stone Guard's", "Stone Guard (Rank 6)" },
    { "High Warlord's", "High Warlord (Rank 14)" },
    { "Blood Guard's", "Blood Guard (Rank 7)" },
    { "Legionnaire's", "Legionnaire (Rank 8)" },
    { "Centurion's", "Centurion (Rank 9)" },
    { "Champion's", "Champion (Rank 10)" },
    { "Warlord's", "Warlord (Rank 13)" },
    { "Marshal's", "Marshal (Rank 12)" },
    { "Commander's", "Commander (Rank 11)" },
    { "General's", "General (Rank 12)" },
    { "Private's", "Private (Rank 1)" },
    { "Corporal's", "Corporal (Rank 2)" },
    { "Sergeant's", "Sergeant (Rank 3)" },
    { "Knight's", "Knight (Rank 6)" },
    { "Scout's", "Scout (Rank 1)" },
    { "Grunt's", "Grunt (Rank 2)" },
}

-- Season 1 rare sets keep these titles and are bought with Honor.
-- The Forever tooltip has no rank line. Premier epics are not in this list.
local RARE_SET_HONOR_ONLY = {
    "Lieutenant Commander's",
    "Knight-Lieutenant's",
    "Knight-Captain's",
    "Knight-Champion's",
    "Blood Guard's",
    "Legionnaire's",
    "Centurion's",
    "Champion's",
}

function GQ.Data:RarePvpSetBoughtWithHonor(name)
    if type(name) ~= "string" or name == "" or name:sub(1, 8) == "Premier " then
        return false
    end
    for i = 1, #RARE_SET_HONOR_ONLY do
        local prefix = RARE_SET_HONOR_ONLY[i]
        if name:sub(1, #prefix) == prefix then
            return true
        end
    end
    return false
end

function GQ.Data:PvpRankLabel(name)
    if type(name) ~= "string" or name == "" then
        return nil
    end
    local bare = name
    if bare:sub(1, 8) == "Premier " then
        bare = bare:sub(9)
    end
    for i = 1, #PVP_RANK_TITLES do
        local prefix = PVP_RANK_TITLES[i][1]
        if bare:sub(1, #prefix) == prefix then
            return PVP_RANK_TITLES[i][2]
        end
    end
    if name:sub(1, 20) == "Insignia of the Horde" then
        return "Grunt (Rank 2)"
    end
    if name:sub(1, 23) == "Insignia of the Alliance" then
        return "Corporal (Rank 2)"
    end
    return nil
end

function GQ.Data:AccessLine(entry)
    if not entry then
        return nil
    end
    local src = entry.sourceType
    local dropLike = src == "boss_drop" or src == "raid_trash" or src == "world_drop" or src == "rare_npc"
    local questLike = src == "quest_reward"
    if not dropLike and not questLike then
        return nil
    end
    local function onyxiaLine()
        local faction = GQ.GetEffectiveFaction and GQ:GetEffectiveFaction()
        if faction == "Horde" then
            return L["Onyxia's Lair requires the Drakefire Amulet. That chain ends with Blood of the Black Dragon Champion."]
        end
        return L["Onyxia's Lair requires the Drakefire Amulet. That chain ends with Drakefire Amulet."]
    end
    local function dalaranLine()
        local faction = GQ.GetEffectiveFaction and GQ:GetEffectiveFaction()
        if faction == "Horde" then
            return L["City of Dalaran has an attunement. Start with Key to the City from Magus Wordeen Voidglare in Tarren Mill. Heart of Disruption awards the Dalaran Sewer Key for the entrance on the northwest side of the city. One person in the group needs it. Defeating Shade of the Archmage and finishing Shrewd Negotiations makes the city guards neutral. Most citizens still will not offer their services."]
        end
        return L["City of Dalaran has an attunement. Pick up An Alarming Request from Emissary Jacques at the Southshore Town Hall in Hillsbrad Foothills. The Alliance entrance is in front of the city in Alterac Mountains. Image of Archmage Modera teleports you in, and the dungeon pipe is inside at Cantrips & Crows. The outside sewer on the northwest shore is the Horde entrance."]
    end
    local function accessFor(name)
        if name == "Onyxia's Lair" then
            return onyxiaLine()
        end
        if name == "City of Dalaran" then
            return dalaranLine()
        end
        return nil
    end
    local function textHas(text, needle)
        return type(text) == "string" and text:find(needle, 1, true) ~= nil
    end
    local function entersDalaran()
        if entry.zone == "City of Dalaran" then
            return true
        end
        if entry.questName == "Heart of Disruption" or textHas(entry.questName, "City of Dalaran") then
            return true
        end
        if textHas(entry.instructions, "City of Dalaran") or textHas(entry.instructions, "Heart of Disruption") then
            return true
        end
        local steps = self.QuestChainSteps and self:QuestChainSteps(entry)
        if steps then
            for i = 1, #steps do
                local step = steps[i]
                local name = type(step) == "table" and step[2]
                if name == "Heart of Disruption" or textHas(name, "City of Dalaran") then
                    return true
                end
            end
        end
        return false
    end
    if dropLike then
        local line = accessFor(entry.zone)
        if line then
            return line
        end
        local row = self.coordinates and entry.itemId and self.coordinates[entry.itemId]
        if row and row.spots then
            for i = 1, #row.spots do
                line = accessFor(row.spots[i] and row.spots[i].map)
                if line then
                    return line
                end
            end
        end
    end
    if entersDalaran() then
        return dalaranLine()
    end
    return nil
end

function GQ.Data:QuestChainSteps(entry, minSteps)
    local row = self.questChain and entry and entry.itemId and self.questChain[entry.itemId]
    if type(row) ~= "table" then
        return nil
    end
    -- The chain filter wants two steps. No Dungeons also reads a one-step row.
    if type(minSteps) ~= "number" or minSteps < 1 then
        minSteps = 2
    end
    local function usable(steps)
        local first = type(steps) == "table" and steps[1]
        return type(steps) == "table" and #steps >= minSteps
            and type(first) == "table" and type(first[2]) == "string" and first[2] ~= ""
    end
    if row.Alliance or row.Horde then
        local faction = GQ.GetEffectiveFaction and GQ:GetEffectiveFaction()
        local picked = faction and row[faction]
        if not usable(picked) then
            picked = row.Alliance or row.Horde
        end
        if usable(picked) then
            return picked
        end
        return nil
    end
    if usable(row) then
        return row
    end
    if type(row[1]) == "table" and (row[1].Alliance or row[1].Horde or type(row[1][1]) == "string") then
        local faction = GQ.GetEffectiveFaction and GQ:GetEffectiveFaction()
        local fallback
        for i = 1, #row do
            local chain = row[i]
            local side = chain[1]
            local steps = chain[2]
            if type(side) == "string" and usable(steps) then
                if faction and side == faction then
                    return steps
                end
                if side == "" and not fallback then
                    fallback = steps
                end
                local last = steps[#steps]
                local lastName = type(last) == "table" and last[2]
                if entry.questName and lastName == entry.questName then
                    return steps
                end
            end
        end
        return fallback
    end
    return nil
end

function GQ.Data:QuestChainLines(entry)
    local steps = self.questChain and entry and entry.itemId and self.questChain[entry.itemId]
    if type(steps) ~= "number" then
        return nil, nil
    end
    if steps < 2 then
        if steps == 1 then
            return L["No prequests. You can pick this quest up without finishing another quest first."], nil
        end
        return nil, nil
    end
    return L["Part of a quest chain."], string.format(L["%d quests until you get this."], math.floor(steps))
end

-- The title the installed client uses for this quest. The stored Forever
-- title is the fallback when the client has not loaded that quest yet.
function GQ.Data:QuestStepTitle(questId, englishName)
    questId = tonumber(questId)
    if questId and C_QuestLog and C_QuestLog.GetTitleForQuestID then
        local ok, title = pcall(C_QuestLog.GetTitleForQuestID, questId)
        if ok and type(title) == "string" and title ~= "" then
            return title
        end
    end
    local byId = GQ.LocaleQuestTitle
    local stored = byId and questId and byId[questId]
    if type(stored) == "string" and stored ~= ""
        and not (stored:sub(1, 1) == "[" and stored:sub(-1) == "]" and stored:find("%[", 2) == nil) then
        return stored
    end
    if type(englishName) == "string" and englishName ~= "" then
        if GQ.TN then
            return GQ.TN("quest", englishName)
        end
        return englishName
    end
    return nil
end

function GQ.Data:RewardQuestTitle(entry)
    local name = entry and entry.questName
    if type(name) ~= "string" or name == "" then
        return nil
    end
    if self.QuestChainSteps and self.QuestStepTitle then
        local steps = self:QuestChainSteps(entry)
        if steps then
            for i = #steps, 1, -1 do
                local step = steps[i]
                if type(step) == "table" and step[2] == name then
                    return self:QuestStepTitle(tonumber(step[1]), name)
                end
            end
            -- Horde Broken Alliances rewards the same pieces as Alliance
            -- Tremors of the Earth. The stored name is the Alliance quest.
            local last = steps[#steps]
            if type(last) == "table" and type(last[2]) == "string" and last[2] ~= "" then
                return self:QuestStepTitle(tonumber(last[1]), last[2])
            end
        end
    end
    if GQ.TN then
        return GQ.TN("quest", name)
    end
    return name
end

-- The quest that hands over this reward. A one-step hunt stores no id, so
-- the title of the completed quest is the other way to recognize it.
function GQ.Data:RewardQuestId(entry)
    local name = entry and entry.questName
    if type(name) ~= "string" or name == "" or not self.QuestChainSteps then
        return nil
    end
    local steps = self:QuestChainSteps(entry, 1)
    if not steps then
        return nil
    end
    for i = #steps, 1, -1 do
        local step = steps[i]
        if type(step) == "table" and step[2] == name then
            return tonumber(step[1])
        end
    end
    return nil
end

-- A title that shows up twice in one stored chain. Completing the earlier
-- step must not close the hunt that the last step rewards.
function GQ.Data:SharedQuestTitles()
    if self._sharedQuestTitles then
        return self._sharedQuestTitles
    end
    local shared = {}
    local function consume(steps)
        if type(steps) ~= "table" then
            return
        end
        local counts = {}
        for i = 1, #steps do
            local step = steps[i]
            if type(step) == "table" and type(step[2]) == "string" then
                local key = self:QuestTitleKey(step[2])
                if key then
                    counts[key] = (counts[key] or 0) + 1
                end
            end
        end
        for key, n in pairs(counts) do
            if n >= 2 then
                shared[key] = true
            end
        end
    end
    local chains = self.questChain
    if type(chains) == "table" then
        for _, row in pairs(chains) do
            if type(row) == "table" then
                if row.Alliance or row.Horde then
                    consume(row.Alliance)
                    consume(row.Horde)
                elseif type(row[1]) == "table" and type(row[1][1]) == "string" and type(row[1][2]) == "table" then
                    for i = 1, #row do
                        local chain = row[i]
                        if type(chain) == "table" then
                            consume(chain[2])
                        end
                    end
                else
                    consume(row)
                end
            end
        end
    end
    self._sharedQuestTitles = shared
    return shared
end

function GQ.Data:QuestTitleKey(name)
    if type(name) ~= "string" then
        return nil
    end
    name = name:lower()
    name = name:gsub("|c%x%x%x%x%x%x%x%x", "")
    name = name:gsub("|r", "")
    name = name:gsub("[\"'`]", "")
    name = name:gsub("%s+", " ")
    name = name:match("^%s*(.-)%s*$")
    if not name or name == "" then
        return nil
    end
    return name
end

function GQ.Data:CompletedQuestMarks()
    if self._doneQuestTitles and self._doneQuestIds then
        return self._doneQuestIds, self._doneQuestTitles
    end
    local ids = {}
    local titles = {}
    local resolved = 0
    local count = 0
    local function addTitle(title)
        local key = self:QuestTitleKey(title)
        if key then
            titles[key] = true
            resolved = resolved + 1
        end
    end
    local function addId(id)
        id = tonumber(id)
        if not id or ids[id] then
            return
        end
        ids[id] = true
        count = count + 1
        if C_QuestLog and C_QuestLog.GetTitleForQuestID then
            local ok, title = pcall(C_QuestLog.GetTitleForQuestID, id)
            if ok then
                addTitle(title)
            end
        end
    end
    local listed = false
    if C_QuestLog and C_QuestLog.GetAllCompletedQuestIDs then
        local ok, list = pcall(C_QuestLog.GetAllCompletedQuestIDs)
        if ok and type(list) == "table" and #list > 0 then
            listed = true
            for i = 1, #list do
                addId(list[i])
            end
        end
    end
    if not listed and GetQuestsCompleted then
        local ok, map = pcall(GetQuestsCompleted)
        if ok and type(map) == "table" then
            for id, done in pairs(map) do
                if done == true or done == 1 then
                    addId(id)
                end
            end
        end
    end
    self._doneQuestIds = ids
    self._doneQuestTitles = titles
    self._doneQuestCount = count
    self._doneQuestTitlesWeak = (count > 0 and resolved == 0) or nil
    return ids, titles
end

function GQ.Data:QuestTitleDone(name, titles)
    local key = self:QuestTitleKey(name)
    if key and titles[key] then
        return true
    end
    if GQ.TN and type(name) == "string" and name ~= "" then
        local shown = self:QuestTitleKey(GQ.TN("quest", name))
        if shown and titles[shown] then
            return true
        end
    end
    return false
end

-- A Better Ingredient gives Forest's Embrace, Grizzled Pelt, and Moonshadow
-- Stave together. Forever still prints a choice header. Finishing the quest
-- means the character received all three.
GQ.Data.QuestGaveAllRewards = {
    [22272] = true,
    [22274] = true,
    [22458] = true,
}

function GQ.Data:QuestRewardClosed(entry)
    if not entry or entry.sourceType ~= "quest_reward" then
        return false
    end
    local questId = self:RewardQuestId(entry)
    if questId then
        if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
            local ok, flagged = pcall(C_QuestLog.IsQuestFlaggedCompleted, questId)
            if ok then
                return flagged and true or false
            end
        end
        local doneIds = self:CompletedQuestMarks()
        return doneIds[questId] and true or false
    end
    local key = self:QuestTitleKey(entry.questName)
    if key and self:SharedQuestTitles()[key] then
        return false
    end
    local _, titles = self:CompletedQuestMarks()
    return self:QuestTitleDone(entry.questName, titles)
end

function GQ.Data:NoteCompletedQuestChange(log)
    if self._doneQuestTitlesWeak then
        local tries = self._doneQuestTries or 0
        if tries >= 3 then
            self._doneQuestTitlesWeak = nil
            return
        end
        local now = GetTime and GetTime() or 0
        if self._doneQuestRetry and (now - self._doneQuestRetry) < 2 then
            return
        end
        self._doneQuestRetry = now
        self._doneQuestTries = tries + 1
    else
        local count
        if C_QuestLog and C_QuestLog.GetAllCompletedQuestIDs then
            local ok, list = pcall(C_QuestLog.GetAllCompletedQuestIDs)
            if ok and type(list) == "table" and #list > 0 then
                count = #list
            end
        end
        if count == nil and GetQuestsCompleted then
            local ok, map = pcall(GetQuestsCompleted)
            if ok and type(map) == "table" then
                count = 0
                for _, done in pairs(map) do
                    if done then
                        count = count + 1
                    end
                end
            end
        end
        if count == nil or count == self._doneQuestCount then
            return
        end
        self._doneQuestCount = count
        self._doneQuestTries = 0
        self._questCountArmedUntil = nil
    end
    self._doneQuestIds = nil
    self._doneQuestTitles = nil
    if log and log.frame and log.frame:IsShown() and log.Refresh and not log._questRefresh then
        log._questRefresh = true
        log:Refresh()
        log._questRefresh = nil
    end
end

function GQ.Data:VisibleCoordinateSpots(itemId)
    local row = self.coordinates and itemId and self.coordinates[itemId]
    if not row or not row.spots or #row.spots == 0 then
        return nil, nil
    end
    local faction = GQ.GetEffectiveFaction and GQ:GetEffectiveFaction() or nil
    local openWorld = self:PinIgnoresFactionZone(row)
    local mine = {}
    for i = 1, #row.spots do
        local spot = row.spots[i]
        if self:SpotVisible(spot, faction, openWorld) then
            mine[#mine + 1] = spot
        end
    end
    if #mine == 0 then
        return nil, row
    end
    return mine, row
end

function GQ.Data:SpotMapId(spot)
    if not spot then
        return nil
    end
    -- The zone name is the client map. A stored id can be a Wowhead id, and
    -- then the distance between camps cannot be measured.
    if spot.map and GQ.Map and GQ.Map.ZoneMap then
        local mapId = GQ.Map:ZoneMap(spot.map)
        if mapId then
            return mapId
        end
    end
    return spot.mapId
end

local function WorldXY(world)
    if type(world) ~= "table" then
        return nil
    end
    if world.GetXY then
        local x, y = world:GetXY()
        if type(x) == "number" and type(y) == "number" then
            return x, y
        end
    end
    if type(world.x) == "number" and type(world.y) == "number" then
        return world.x, world.y
    end
    return nil
end

function GQ.Data:MapVector(x, y)
    if not CreateVector2D then
        return nil
    end
    local vec = self._mapVector
    if not vec then
        vec = CreateVector2D(x or 0, y or 0)
        self._mapVector = vec
        return vec
    end
    if vec.SetXY then
        vec:SetXY(x or 0, y or 0)
    else
        vec.x = x or 0
        vec.y = y or 0
    end
    return vec
end

function GQ.Data:PlayerWorld()
    local now = GetTime and GetTime() or 0
    if self._playerWorldAt and (now - self._playerWorldAt) < 0.4 then
        return self._playerWorld or nil
    end
    self._playerWorldAt = now
    self._playerWorld = nil
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition and CreateVector2D) then
        return nil
    end
    local mapId = C_Map.GetBestMapForUnit("player")
    local pos = mapId and C_Map.GetPlayerMapPosition(mapId, "player")
    if not mapId or not pos or not pos.GetXY then
        return nil
    end
    local px, py = pos:GetXY()
    if not px or not py or (px == 0 and py == 0) then
        return nil
    end
    local here = { mapId = mapId, x = px * 100, y = py * 100 }
    if C_Map.GetWorldPosFromMapPos then
        local vec = self:MapVector(px, py)
        local ok, continent, world = vec and pcall(C_Map.GetWorldPosFromMapPos, mapId, vec)
        local wx, wy = ok and WorldXY(world) or nil
        if ok and continent and wx and wy then
            here.continent = continent
            here.wx = wx
            here.wy = wy
        end
    end
    self._playerWorld = here
    return here
end

function GQ.Data:SpotWorld(spot)
    local mapId = self:SpotMapId(spot)
    if not mapId or not spot.x or not spot.y or not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then
        return nil
    end
    self._spotWorld = self._spotWorld or {}
    local key = mapId .. ":" .. tostring(spot.x) .. ":" .. tostring(spot.y)
    local cached = self._spotWorld[key]
    if cached then
        return cached
    end
    local vec = self:MapVector(spot.x / 100, spot.y / 100)
    local ok, continent, world = vec and pcall(C_Map.GetWorldPosFromMapPos, mapId, vec)
    local wx, wy = ok and WorldXY(world) or nil
    if not (continent and wx and wy) then
        return nil
    end
    local row = { continent = continent, x = wx, y = wy, mapId = mapId }
    self._spotWorld[key] = row
    return row
end

-- Squared yards when both spots share a continent. Same-map fallback uses
-- zone coordinates, which are only comparable on that one map.
function GQ.Data:SpotDistance(spot, player)
    if not spot or not player then
        return nil
    end
    local world = self:SpotWorld(spot)
    if world and player.continent and world.continent == player.continent and player.wx and player.wy then
        local dx = world.x - player.wx
        local dy = world.y - player.wy
        return dx * dx + dy * dy
    end
    local mapId = self:SpotMapId(spot)
    if mapId and mapId == player.mapId and spot.x and spot.y and player.x and player.y then
        local dx = spot.x - player.x
        local dy = spot.y - player.y
        return dx * dx + dy * dy
    end
    return nil
end

local function SameCoordinateSpot(a, b)
    return a and b and a.map == b.map and a.x == b.x and a.y == b.y and a.faction == b.faction
end

function GQ.Data:SortedCoordinateSpots(itemId)
    local spots = self:VisibleCoordinateSpots(itemId)
    if not spots then
        return nil
    end
    if #spots < 2 then
        return spots
    end
    local player = self:PlayerWorld()
    if not player then
        return spots
    end
    local dist = {}
    for i = 1, #spots do
        dist[spots[i]] = self:SpotDistance(spots[i], player)
    end
    table.sort(spots, function(a, b)
        local da = dist[a]
        local db = dist[b]
        if da and db and da ~= db then
            return da < db
        end
        if da and not db then
            return true
        end
        if db and not da then
            return false
        end
        return false
    end)
    -- Keep the last shown spot until another is clearly closer, so a camp of
    -- spawn points does not swap the line on every step.
    self._nearestChoice = self._nearestChoice or {}
    local prev = self._nearestChoice[itemId]
    local best = spots[1]
    if prev and best and not SameCoordinateSpot(prev, best) then
        local dPrev, dBest
        for i = 1, #spots do
            if SameCoordinateSpot(spots[i], prev) then
                dPrev = dist[spots[i]]
                break
            end
        end
        dBest = dist[best]
        if dPrev and dBest and (math.sqrt(dPrev) - math.sqrt(dBest)) < 20 then
            local held
            local rest = {}
            for i = 1, #spots do
                if not held and SameCoordinateSpot(spots[i], prev) then
                    held = spots[i]
                else
                    rest[#rest + 1] = spots[i]
                end
            end
            if held then
                spots = { held }
                for i = 1, #rest do
                    spots[#spots + 1] = rest[i]
                end
            end
        end
    end
    self._nearestChoice[itemId] = spots[1]
    return spots
end

function GQ.Data:NearestCoordinateSpot(itemId)
    local spots = self:SortedCoordinateSpots(itemId)
    if not spots or #spots == 0 then
        return nil
    end
    return spots[1], spots
end

function GQ.Data:CoordinateLine(itemId)
    local spot, spots = self:NearestCoordinateSpot(itemId)
    if not spot then
        return nil
    end
    local row = self.coordinates and self.coordinates[itemId]
    local line = string.format(L["Coordinates: %s %.1f, %.1f"], GQ.TN("zone", spot.map or ""), spot.x or 0, spot.y or 0)
    if row and row.note and row.note ~= "" then
        line = line .. " (" .. L[row.note] .. ")"
    end
    return line, spots
end

-- The checks below read only the entry, static generated data, class and
-- faction; never level. A ding rebuilds every slot, so remember the answer
-- per entry. EnsureClassLoaded clears it when class tips arrive.
function GQ.Data:ShouldShowEntry(entry)
    if not entry then
        return false
    end
    local classFile = GQ:GetEffectiveClass()
    local faction = GQ:GetEffectiveFaction()
    local memo = self._showEntryMemo
    if not memo or memo.class ~= classFile or memo.faction ~= faction then
        memo = { class = classFile, faction = faction, results = setmetatable({}, { __mode = "k" }) }
        self._showEntryMemo = memo
    end
    local cached = memo.results[entry]
    if cached == nil then
        cached = self:ComputeShouldShowEntry(entry)
        memo.results[entry] = cached
    end
    return cached
end

function GQ.Data:ComputeShouldShowEntry(entry)
    if not entry or self:IsNoveltyProcItem(entry) or self:IsExcludedItem(entry) then
        return false
    end

    if self:IsHunterOnlyRangedItem(entry) and GQ:GetEffectiveClass() ~= "HUNTER" then
        return false
    end

    if self:IsDruidMeleeHasteForCaster(entry) then
        return false
    end

    if not self:EntryMatchesPlayerClass(entry) then
        return false
    end

    if not self:EntryMatchesPlayerFaction(entry) then
        return false
    end

    return true
end

GQ.Data.TIP_CLASS_NAMES = {
    Warrior = "WARRIOR", Paladin = "PALADIN", Hunter = "HUNTER",
    Rogue = "ROGUE", Priest = "PRIEST", Shaman = "SHAMAN",
    Mage = "MAGE", Warlock = "WARLOCK", Druid = "DRUID",
}

-- Longest first. Forever remakes often omit Classes: on a piece (Deathmist Robe).
GQ.Data.CLASS_SET_PREFIX = {
    {"beaststalker", "HUNTER"}, {"giantstalker", "HUNTER"}, {"dragonstalker", "HUNTER"},
    {"cryptstalker", "HUNTER"}, {"beastmaster", "HUNTER"},
    {"predator", "HUNTER"}, {"striker", "HUNTER"},
    {"deathmist", "WARLOCK"}, {"dreadmist", "WARLOCK"}, {"plagueheart", "WARLOCK"},
    {"felheart", "WARLOCK"}, {"demoniac", "WARLOCK"}, {"doomcaller", "WARLOCK"},
    {"nemesis", "WARLOCK"},
    {"netherwind", "MAGE"}, {"frostfire", "MAGE"}, {"illusionist", "MAGE"},
    {"sorcerer", "MAGE"}, {"arcanist", "MAGE"}, {"magister", "MAGE"}, {"enigma", "MAGE"},
    {"transcendence", "PRIEST"}, {"confessor", "PRIEST"}, {"prophecy", "PRIEST"},
    {"virtuous", "PRIEST"}, {"devout", "PRIEST"},
    {"nightslayer", "ROGUE"}, {"shadowcraft", "ROGUE"}, {"darkmantle", "ROGUE"},
    {"bonescythe", "ROGUE"}, {"deathdealer", "ROGUE"}, {"bloodfang", "ROGUE"},
    {"madcap", "ROGUE"},
    {"feralheart", "DRUID"}, {"dreamwalker", "DRUID"}, {"wildheart", "DRUID"},
    {"cenarion", "DRUID"}, {"stormrage", "DRUID"}, {"haruspex", "DRUID"},
    {"genesis", "DRUID"},
    {"lawbringer", "PALADIN"}, {"lightforge", "PALADIN"}, {"soulforge", "PALADIN"},
    {"freethinker", "PALADIN"}, {"redemption", "PALADIN"}, {"judgement", "PALADIN"},
    {"judgment", "PALADIN"}, {"avenger", "PALADIN"},
    {"earthshatter", "SHAMAN"}, {"stormcaller", "SHAMAN"}, {"earthfury", "SHAMAN"},
    {"augur", "SHAMAN"},
    {"dreadnaught", "WARRIOR"}, {"vindicator", "WARRIOR"}, {"conqueror", "WARRIOR"},
}

GQ.Data.CLASS_SET_SUFFIX = {
    {" of the gathering storm", "SHAMAN"},
    {" of the earthshatterer", "SHAMAN"},
    {" of the five thunders", "SHAMAN"},
    {" of the ten storms", "SHAMAN"},
    {" of the unseen path", "HUNTER"},
    {" of the oracle", "PRIEST"},
    {" of elements", "SHAMAN"},
    {" of heroism", "WARRIOR"},
    {" of valor", "WARRIOR"},
    {" of faith", "PRIEST"},
    {" of might", "WARRIOR"},
    {" of wrath", "WARRIOR"},
}

function GQ.Data:SetFamilyClass(name)
    if not name or name == "" then
        return nil
    end
    local cache = self._setFamilyCache
    if not cache then
        cache = {}
        self._setFamilyCache = cache
    end
    if cache[name] ~= nil then
        return cache[name] or nil
    end
    local lower = name:lower()
    local found
    for i = 1, #self.CLASS_SET_PREFIX do
        local row = self.CLASS_SET_PREFIX[i]
        if lower:sub(1, #row[1]) == row[1] then
            found = row[2]
            break
        end
    end
    if not found then
        for i = 1, #self.CLASS_SET_SUFFIX do
            local row = self.CLASS_SET_SUFFIX[i]
            if lower:sub(-#row[1]) == row[1] then
                found = row[2]
                break
            end
        end
    end
    cache[name] = found or false
    return found
end

function GQ.Data:TipRequiredClasses(tip)
    if not tip or tip == "" then
        return nil
    end
    local pos = tip:find("Classes:", 1, true)
    if not pos then
        return nil
    end
    local after = tip:sub(pos + 8)
    local found = {}
    for word in after:gmatch("(%u%l+)") do
        local token = self.TIP_CLASS_NAMES[word]
        if not token then
            break
        end
        found[#found + 1] = token
    end
    if #found == 0 then
        return nil
    end
    return found
end

function GQ.Data:EntryMatchesPlayerClass(entry)
    if not entry or not entry.itemId then
        return true
    end
    local classFile = GQ:GetEffectiveClass()
    if not classFile then
        return true
    end
    -- The same item is one row per level band and suffix. The set class does
    -- not change between those rows, so the string scan runs once per item.
    local cache = self._classMatchCache
    if not cache then
        cache = {}
        self._classMatchCache = cache
    end
    local itemCache = cache[entry.itemId]
    if itemCache and itemCache[classFile] ~= nil then
        return itemCache[classFile]
    end
    local audit = self:GetForeverAudit(entry.itemId)
    local named = audit and audit.name
    if named == nil and entry.itemId then
        local fact = self:GetItemFact(entry.itemId)
        named = (fact and fact.name) or entry.name
    end
    local family = self:SetFamilyClass(named)
    local required = family and { family } or self:TipRequiredClasses(audit and audit.tip)
    local ok = true
    if required then
        ok = false
        for i = 1, #required do
            if required[i] == classFile then
                ok = true
                break
            end
        end
    end
    if not itemCache then
        itemCache = {}
        cache[entry.itemId] = itemCache
    end
    itemCache[classFile] = ok
    return ok
end

function GQ.Data:GetTooltipScanner()
    if not self._tooltipScanner then
        self._tooltipScanner = CreateFrame("GameTooltip", "GearQuestTooltipScanner", UIParent, "GameTooltipTemplate")
    end
    return self._tooltipScanner
end

-- Craft skill from item tooltip ("Leatherworking (260)"), not equip level req.
local function StripTooltipText(text)
    text = GQ.PublicText(text)
    if not text then
        return ""
    end
    return text
        :gsub("|c%x%x%x%x%x%x%x%x", "")
        :gsub("|r", "")
        :gsub("|A:.-|a", "")
        :gsub("|T.-|t", "")
        :gsub("^%s+", "")
        :gsub("%s+$", "")
end

function GQ.Data:InvalidateCraftSkillCache(itemId)
    if not itemId or not self._craftSkillCache then
        return
    end
    self._craftSkillCache[itemId] = nil
end

-- BRD Chest of The Seven: boss reward chest after the Seven encounter, not a random world container.
local BOSS_CHEST_SEVEN = {
    sourceType = "boss_drop",
    instructions = "Drops from the Chest of The Seven after defeating the Seven in Blackrock Depths.",
    zone = "Blackrock Depths",
    npc = "The Seven",
}
GQ.Data.BOSS_CHEST_SOURCES = {
    [11921] = BOSS_CHEST_SEVEN,
    [11923] = BOSS_CHEST_SEVEN,
    [11925] = BOSS_CHEST_SEVEN,
    [11926] = BOSS_CHEST_SEVEN,
    [11927] = BOSS_CHEST_SEVEN,
    [11929] = BOSS_CHEST_SEVEN,
    [11945] = BOSS_CHEST_SEVEN,
    [11946] = BOSS_CHEST_SEVEN,
}

function GQ.Data:EnrichBossChestEntry(entry)
    if not entry or not entry.itemId then
        return entry
    end

    local override = self.BOSS_CHEST_SOURCES and self.BOSS_CHEST_SOURCES[entry.itemId]
    if not override then
        return entry
    end

    entry.sourceType = override.sourceType
    entry.instructions = override.instructions
    entry.zone = override.zone
    entry.npc = override.npc
    return entry
end

function GQ.Data:CacheTradeSkillRecipes()
    if not GetNumTradeSkills or not GetTradeSkillInfo or not GetTradeSkillItemLink then
        return
    end

    self._craftSkillCache = self._craftSkillCache or {}
    local num = GetNumTradeSkills()
    for i = 1, num do
        local _, skillType, _, _, skillLevel = GetTradeSkillInfo(i)
        if skillType ~= "header" and skillLevel and skillLevel > 0 then
            local link = GetTradeSkillItemLink(i)
            local itemId = link and self:ItemLinkToId(link)
            if itemId then
                self._craftSkillCache[itemId] = skillLevel
            end
        end
    end
end

function GQ.Data:CraftSkillFromText(text, profession)
    if not text or text == "" then
        return nil
    end
    if profession then
        local skill = tonumber(text:match(profession .. "%s*%((%d+)%)"))
        if skill and skill > 0 then
            return skill
        end
        skill = tonumber(text:match("requires skill (%d+)"))
        if skill and skill > 0 and text:find(profession, 1, true) then
            return skill
        end
    end
    local skill = tonumber(text:match("requires skill (%d+)"))
    if skill and skill > 0 then
        return skill
    end
    return nil
end

function GQ.Data:LookupProfessionCraftSkill(itemId, profession)
    if not itemId then
        return nil
    end

    if GQ.CraftSkills and GQ.CraftSkills[itemId] and GQ.CraftSkills[itemId].skill then
        return GQ.CraftSkills[itemId].skill
    end

    self._craftSkillCache = self._craftSkillCache or {}
    local cached = self._craftSkillCache[itemId]
    if cached == false then
        return nil
    end
    if cached and cached > 0 then
        return cached
    end

    local audit = self:GetForeverAudit(itemId)
    local craftSkill = self:CraftSkillFromText(audit and audit.tip, profession)
    if craftSkill and craftSkill > 0 then
        self._craftSkillCache[itemId] = craftSkill
        return craftSkill
    end

    -- Item tooltips do not include recipe skill. Do not SetHyperlink-scan here:
    -- LoadGenerated used to do that for every profession row and hit
    -- "script ran too long".
    self._craftSkillCache[itemId] = false
    return nil
end

function GQ.Data:ProfessionMaterialsLine(entry)
    if not entry or not entry.itemId or not GQ.CraftSkills then
        return nil
    end
    local known = GQ.CraftSkills[entry.itemId]
    if not known then
        return nil
    end

    local function formatReagentList(rows)
        if not rows or #rows == 0 then
            return nil
        end
        local parts = {}
        for i = 1, #rows do
            local row = rows[i]
            local name = row and row[3]
            local count = row and row[2] or 1
            if name and name ~= "" then
                parts[#parts + 1] = string.format("%s (%d)", GQ.TN("item", name), count)
            end
        end
        if #parts == 0 then
            return nil
        end
        return table.concat(parts, ", ")
    end

    local required = formatReagentList(known.reagents)
    if not required then
        return nil
    end
    local line = string.format(L["Materials: %s."], required)
    local optional = formatReagentList(known.optional)
    if optional then
        line = line .. string.format(L[" Optional: %s."], optional)
    end
    return line
end

-- withoutMaterials: the caller already shows the recipe, whose tooltip lists them.
function GQ.Data:GetProfessionInstructions(entry, withoutMaterials)
    if not entry or entry.sourceType ~= "profession" then
        return entry and entry.instructions
    end

    -- The skill lives on the line before Source. Drop the older
    -- "Crafted with … (requires skill N)." sentence, and keep anything after it.
    local rest
    local instructions = entry.instructions or ""
    local after = instructions:match("^[Cc]rafted with [^.]*%.%s*(.*)$")
    if after ~= nil then
        if after:find("%S") then
            rest = after:gsub("^%s+", ""):gsub("%s+$", "")
        end
    elseif instructions:find("%S") then
        rest = instructions
    end

    local materials = not withoutMaterials and self:ProfessionMaterialsLine(entry)
    if materials and rest then
        return materials .. "\n" .. rest
    end
    return materials or rest or ""
end

-- A boss, trash, or world drop that is also a craft is the pattern. The
-- finished piece is made afterwards. Vendor recipes and trainer recipes
-- stay on their own sources.
function GQ.Data:PatternDropCraft(entry)
    if not entry or not entry.itemId then
        return nil, nil
    end
    local src = entry.sourceType
    if src ~= "boss_drop" and src ~= "raid_trash" and src ~= "world_drop"
        and src ~= "rare_npc" and src ~= "object_drop" then
        return nil, nil
    end
    local known = GQ.CraftSkills and GQ.CraftSkills[entry.itemId]
    if not known or not known.profession or not known.skill or known.skill <= 0 then
        return nil, nil
    end
    return known.profession, known.skill
end

function GQ.Data:ProfessionCraftRequirement(entry)
    if not entry or entry.sourceType ~= "profession" then
        return nil, nil
    end
    local profession = entry.profession
    local known = GQ.CraftSkills and entry.itemId and GQ.CraftSkills[entry.itemId]
    if known and known.skill and known.skill > 0 then
        return known.profession or profession, known.skill
    end
    local skill = self:CraftSkillFromText(entry.instructions, profession)
    if not skill or skill <= 1 then
        skill = nil
        if entry.reqSkills then
            for i = 1, #entry.reqSkills do
                local row = entry.reqSkills[i]
                local rank = row and row[2]
                if rank and rank > 1 and (not profession or not row[1] or row[1] == profession) then
                    skill = rank
                    profession = profession or row[1]
                    break
                end
            end
        end
    end
    if not profession or not skill or skill <= 0 then
        return nil, nil
    end
    return profession, skill
end

function GQ.Data:EnsureProfessionCraftSkillListener()
    if self._professionCraftSkillListener then
        return
    end

    local frame = CreateFrame("Frame")
    GQ.RegisterEvent(frame, "GET_ITEM_INFO_RECEIVED")
    frame:SetScript("OnEvent", function(_, _, itemId)
        if not itemId then
            return
        end

        GQ.Data:InvalidateCraftSkillCache(itemId)

        if GQ.Log and GQ.Log.frame and GQ.Log.frame:IsShown() then
            local entry = GQ.Log.DetailEntry and GQ.Log:DetailEntry() or GQ.Log.selectedEntry
            if entry and entry.sourceType == "profession" and entry.itemId == itemId then
                if GQ.Equip and GQ.Equip.IsBindOnPickup and GQ.Equip:IsBindOnPickup(itemId) then
                    GQ.Data:EnrichProfessionEntry(entry)
                    GQ.Log:ApplyEntryDetail(entry)
                end
            end
        end
    end)
    self._professionCraftSkillListener = frame
end

function GQ.Data:EnrichProfessionEntry(entry)
    if not entry or entry.sourceType ~= "profession" then
        return entry
    end
    -- Leave entry.instructions alone. The parchment strips the old skill
    -- sentence at display time, and the stored sentence is still the
    -- fallback when CraftSkills has no rank.
    return entry
end

function GQ.Data:CacheOwnedSuffixItemLink(entry, link)
    if not entry or not link then
        return
    end

    local key = self:EntryListKey(entry)
    if not key then
        return
    end

    self._ownedSuffixLinks = self._ownedSuffixLinks or {}
    self._ownedSuffixLinks[key] = link
end

function GQ.Data:GetCachedSuffixItemLink(entry)
    if not entry then
        return nil
    end

    local key = self:EntryListKey(entry)
    if not key then
        return nil
    end

    if self._ownedSuffixLinks and self._ownedSuffixLinks[key] then
        return self._ownedSuffixLinks[key]
    end

    return nil
end

function GQ.Data:FindCachedItemLink(entry)
    if not entry or not entry.itemId then
        return nil
    end

    local cached = self:GetCachedSuffixItemLink(entry)
    if cached then
        return cached
    end

    local function checkLink(link)
        if not link or self:ItemLinkToId(link) ~= entry.itemId then
            return nil
        end

        if entry.suffix and entry.suffix ~= "" then
            if not self:EntrySuffixMatchesLink(entry, link) then
                return nil
            end
        end

        self:CacheOwnedSuffixItemLink(entry, link)
        return link
    end

    for invSlot = 1, 19 do
        local link = checkLink(GetInventoryItemLink("player", invSlot))
        if link then
            return link
        end
    end

    local numBags = NUM_BAG_SLOTS or 4
    for bag = 0, numBags do
        local numSlots
        if C_Container and C_Container.GetContainerNumSlots then
            numSlots = C_Container.GetContainerNumSlots(bag) or 0
        elseif GetContainerNumSlots then
            numSlots = GetContainerNumSlots(bag) or 0
        else
            numSlots = 0
        end

        for slot = 1, numSlots do
            local link
            if C_Container and C_Container.GetContainerItemLink then
                link = C_Container.GetContainerItemLink(bag, slot)
            elseif GetContainerItemLink then
                link = GetContainerItemLink(bag, slot)
            end

            link = checkLink(link)
            if link then
                return link
            end
        end
    end

    return nil
end

function GQ.Data:ExtractItemStringFromHyperlink(hyperlink)
    if not hyperlink or hyperlink == "" then
        return nil
    end

    local itemString = hyperlink:match("|H(item:[^|]+)|h")
    if itemString then
        return itemString
    end

    if hyperlink:match("^item:") then
        return hyperlink
    end

    return nil
end

function GQ.Data:SuffixIdFromLink(link)
    if not link then
        return nil
    end

    local itemString = self:ExtractItemStringFromHyperlink(link)
    if not itemString and link:match("^item:") then
        itemString = link
    end
    if not itemString then
        return nil
    end

    -- suffixId sits after enchant and the four gem fields. Take that one
    -- field only. select() would hand the rest of the link to tonumber,
    -- and an empty field (Sorcerer Collar, any unsuffixed piece) errors.
    local suffixField = itemString:match("^item:%d*:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:([^:]*)")
    local id = tonumber(suffixField)
    if id and id ~= 0 then
        return id
    end
    return nil
end

function GQ.Data:ParseSuffixIdFromItemString(itemString)
    if not itemString then
        return nil
    end

    return tonumber(itemString:match("^item:%d+:0:0:0:0:0:(%-?%d+):"))
end

function GQ.Data:GetSuffixLinkLevel(entry)
    local fallback = GQ.MAX_PLAYER_LEVEL or 60
    if not entry then
        return fallback
    end

    if GetItemInfo and entry.itemId then
        local _, _, _, iLevel, reqLevel = GetItemInfo(entry.itemId)
        if iLevel and iLevel > 0 then
            return iLevel
        end
        if reqLevel and reqLevel > 0 then
            return reqLevel
        end
    end

    if entry.minLevel and entry.minLevel > 0 then
        return entry.minLevel
    end

    return fallback
end

-- Random enchant tooltips and completion use pipeline suffixId only.
-- Positive field-7 id = ItemRandomProperties (fixed tier lookup).
-- Negative field-7 id = ItemRandomSuffix (ilvl-scaled; factor in field 8).
function GQ.Data:MakeSuffixTargetLink(entry)
    if not entry or not entry.itemId then
        return nil
    end

    if not entry.suffixId or entry.suffixId == 0 then
        return nil
    end

    if entry.suffixId < 0 then
        local factor = entry.suffixFactor or self:GetSuffixLinkLevel(entry)
        return string.format("item:%d:0:0:0:0:0:%d:%d:0", entry.itemId, entry.suffixId, factor)
    end

    return string.format("item:%d:0:0:0:0:0:%d:0:0", entry.itemId, entry.suffixId)
end

function GQ.Data:EntrySuffixMatchesLink(entry, link)
    if not entry or not link then
        return false
    end

    if self:ItemLinkToId(link) ~= entry.itemId then
        return false
    end

    if not entry.suffix or entry.suffix == "" then
        return true
    end

    -- The full green name is the hunt. "of the Bear" is not "of the Falcon",
    -- even though both share the base item id. A higher suffix id is a
    -- different enchant, not a better roll of this one.
    local fullName = self:ItemLinkFullName(link)
    local target = self:GetEntryDisplayName(entry)
    if fullName and target and not self:IsPlaceholderItemName(target, entry.itemId) then
        return fullName:lower() == self:NormalizeItemName(target):lower()
    end

    local rolledId = self:SuffixIdFromLink(link)
    if entry.suffixId and entry.suffixId ~= 0 and rolledId then
        return rolledId == entry.suffixId
    end

    return false
end

function GQ.Data:ResolveSuffixItemLink(entry)
    if not entry or not entry.suffix or entry.suffix == "" or not entry.itemId then
        return nil
    end

    self:EnrichEntrySuffix(entry)
    return self:MakeSuffixTargetLink(entry)
end

function GQ.Data:FormatSuffixRangeText(text)
    text = self:NormalizeItemName(text)
    if not text or text == "" then
        return nil
    end

    -- Pipeline keys first (longest match), then leftover "sp".
    text = text:gsub("spNature", "Nature Spell Power")
    text = text:gsub("spFire", "Fire Spell Power")
    text = text:gsub("spFrost", "Frost Spell Power")
    text = text:gsub("spShadow", "Shadow Spell Power")
    text = text:gsub("spArcane", "Arcane Spell Power")
    text = text:gsub("spHoly", "Holy Spell Power")
    text = text:gsub("(%d)%s+sp%f[%A]", "%1 Spell Power")
    return GQ.TL((text:gsub("^%s+", "")))
end

function GQ.Data:AppendSuffixRangeLines(tooltip, entry)
    if not tooltip or not entry or not entry.suffixRange or entry.suffixRange == "" then
        return
    end

    for part in string.gmatch(entry.suffixRange, "[^,]+") do
        local text = self:FormatSuffixRangeText(part)
        if text and text ~= "" then
            tooltip:AddLine(text, 0, 1, 0)
        end
    end
end

-- Forever often answers SetHyperlink(item:...:suffixId) with the BASE green
-- (name + armor only). The hunt text already has the roll; the tooltip must too.
function GQ.Data:TooltipShowsEntrySuffix(tooltip, entry)
    if not tooltip or not entry or not entry.suffix or entry.suffix == "" then
        return false
    end

    local name = tooltip.GetName and tooltip:GetName()
    local fs = name and _G[name .. "TextLeft1"]
    local title = GQ.PublicText(fs and fs.GetText and fs:GetText())
    if not title or title == "" then
        return false
    end

    local suffix = tostring(entry.suffix):gsub("^%s+", "")
    -- The client titles the item in its own language.
    return title:lower():find(suffix:lower(), 1, true) ~= nil
        or title:lower():find(L[suffix]:lower(), 1, true) ~= nil
end

function GQ.Data:GetItemQualityForDisplay(itemId)
    if not itemId then
        return nil
    end
    -- The hunt line uses the same quality as the tooltip on screen. A loaded
    -- client item wins. Sprightring Helm stayed blue on the list while its
    -- tooltip was already green, because the stored record was still rare.
    local known = GQ.Equip and GQ.Equip.GetKnownItemQuality and GQ.Equip:GetKnownItemQuality(itemId)
    if type(known) == "number" then
        return known
    end
    local audit = self:GetForeverAudit(itemId)
    if audit and type(audit.quality) == "number" then
        return audit.quality
    end
    local fact = self:GetItemFact(itemId)
    if fact and type(fact.quality) == "number" then
        return fact.quality
    end
    return nil
end

function GQ.Data:ShowLoadingItemTooltip(tooltip, entry)
    self:ShowFactFallbackTooltip(tooltip, entry)
end

function GQ.Data:ShowFactFallbackTooltip(tooltip, entry)
    if not tooltip or not entry then
        return
    end

    local displayName = self:GetEntryDisplayName(entry) or ("Item " .. tostring(entry.itemId))
    local quality = self:GetItemQualityForDisplay(entry.itemId)
    local r, g, b = 1, 0.82, 0
    local c = ITEM_QUALITY_COLORS and quality and ITEM_QUALITY_COLORS[quality]
    if c then
        r, g, b = c.r, c.g, c.b
    elseif quality then
        r, g, b = GetItemQualityColor(quality)
    end

    tooltip:ClearLines()
    tooltip:SetText(displayName, r, g, b)

    local fact = self:GetItemFact(entry.itemId)
    local audit = self:GetForeverAudit(entry.itemId)
    if audit and audit.status == "missing" then
        tooltip:AddLine(L["Not found on Wowhead Forever"], 1, 0.2, 0.2)
    end
    if audit and audit.tip and audit.tip ~= "" then
        local lines = self:ForeverTooltipLines(audit.tip)
        if not self:TipLinesHaveSetBonus(lines) then
            local clientSet = self:GetClientSetBlock(entry.itemId)
            if clientSet and clientSet.bonuses and #clientSet.bonuses > 0 then
                lines = self:ApplyClientSetBlock(lines, clientSet)
            end
        end
        self:AddForeverTooltipLines(tooltip, lines, displayName, audit.name)
    else
        if entry.slot then
            tooltip:AddLine(entry.slot, 1, 1, 1)
        end
        if fact and fact.kind then
            tooltip:AddLine(fact.kind, 0.8, 0.8, 0.8)
        end
        local reqLevel = fact and fact.reqLevel
        if reqLevel and reqLevel > 0 then
            tooltip:AddLine(string.format(L["Requires Level %s"], tostring(reqLevel)), 1, 1, 1)
        end
        if fact and fact.stats then
            for stat, value in pairs(fact.stats) do
                if type(value) == "number" and value ~= 0 then
                    tooltip:AddLine(string.format("+%s %s", tostring(value), tostring(stat)), 0, 1, 0)
                end
            end
        end
        local instructions = self:GetEntryInstructions(entry) or (fact and fact.instructions)
        if instructions and instructions ~= "" then
            instructions = self:SanitizeText(GQ.TL(instructions)) or instructions

            tooltip:AddLine(" ")
            tooltip:AddLine(instructions, 0.8, 0.8, 0.8, true)
        end
    end
    self:AppendImbueOrProc(tooltip, entry)
    self:AppendSuffixRangeLines(tooltip, entry)
    self:AppendDatamineNotice(tooltip, entry)
end

function GQ.Data:ItemInfoIsReady(itemIdOrLink)
    if not itemIdOrLink or not GetItemInfo then
        return false
    end

    local itemId = tonumber(itemIdOrLink)
    if not itemId and type(itemIdOrLink) == "string" then
        itemId = self:ItemLinkToId(itemIdOrLink)
    end

    local cached = itemId and GQ.Equip and GQ.Equip.IsItemDataCached and GQ.Equip:IsItemDataCached(itemId)
    local name, _, quality = GetItemInfo(itemIdOrLink)
    if (not name or name == "") and itemId then
        name, _, quality = GetItemInfo(itemId)
    end
    if not name or name == "" then
        return false
    end
    if cached then
        return true
    end
    -- Stub GetItemInfo often returns quality 0 until the tooltip payload arrives.
    return type(quality) == "number" and quality > 0
end

function GQ.Data:TooltipLooksRetrieving(tooltip)
    if not tooltip then
        return false
    end

    local retrieving = RETRIEVING_ITEM_INFO or "Retrieving item information"
    local name = tooltip.GetName and tooltip:GetName()
    local lineCount = (tooltip.NumLines and tooltip:NumLines()) or 0
    for i = 1, math.min(lineCount, 5) do
        local fs = name and _G[name .. "TextLeft" .. i]
        local text = GQ.PublicText(fs and fs.GetText and fs:GetText())
        if text and (text == retrieving or text:find("Retrieving", 1, true)) then
            return true
        end
    end
    return false
end

function GQ.Data:SetTooltipItem(tooltip, itemIdOrLink)
    if not tooltip or not itemIdOrLink then
        return false
    end

    local ok
    if type(itemIdOrLink) == "number" then
        if tooltip.SetItemByID then
            ok = pcall(tooltip.SetItemByID, tooltip, itemIdOrLink)
            if ok and not self:TooltipLooksRetrieving(tooltip) then
                return true
            end
        end
        ok = pcall(tooltip.SetHyperlink, tooltip, "item:" .. itemIdOrLink)
        return ok == true
    end

    ok = pcall(tooltip.SetHyperlink, tooltip, itemIdOrLink)
    return ok == true
end

function GQ.Data:RefreshPendingTooltip(tooltip, entry, forceFallback)
    if not tooltip or not entry then
        return
    end
    if tooltip.gqItemInfoRefreshing then
        return
    end

    tooltip.gqItemInfoRefreshing = true
    tooltip.gqSkipScoreHook = true
    tooltip.gqScoreLineAdded = nil
    tooltip.gqEnchantAdded = nil
    if forceFallback then
        if entry.itemId then
            self:NoteClientItemMissing(entry.itemId)
        end
        self:ShowClientMissingTooltip(tooltip, entry)
        self:ClearPendingItemTooltip(tooltip)
    else
        self:PopulateEntryItemTooltip(tooltip, entry)
    end
    if entry.itemId then
        self:ApplyImbueTooltipLines(tooltip, entry.itemId)
    end
    self:AppendGearScoreLine(tooltip, entry)
    self:AppendOtherSpecRanksForEntry(tooltip, entry)
    if tooltip.Show then
        tooltip:Show()
    end
    tooltip.gqSkipScoreHook = nil
    tooltip.gqItemInfoRefreshing = nil
end

function GQ.Data:EnsurePendingTooltipRefresh()
    if self._pendingTooltipRefresh then
        return
    end

    local frame = CreateFrame("Frame")
    GQ.RegisterEvent(frame, "GET_ITEM_INFO_RECEIVED")
    frame:SetScript("OnEvent", function(_, _, itemId, success)
        itemId = tonumber(itemId)
        local pending = self._pendingItemTooltips
        if not pending then
            return
        end

        for tooltip, entry in pairs(pending) do
            if not tooltip or not tooltip.IsShown or not tooltip:IsShown() then
                pending[tooltip] = nil
            elseif entry and itemId and entry.itemId == itemId then
                self:InvalidateClientSetBlock(itemId)
                local failed = success == false and entry and entry.itemId == itemId
                self:RefreshPendingTooltip(tooltip, entry, failed)
            end
        end
    end)
    self._pendingTooltipRefresh = frame
end

function GQ.Data:EnsurePendingTooltipPoll()
end

function GQ.Data:TrackPendingItemTooltip(tooltip, entry)
    if not tooltip or not entry then
        return
    end

    self:EnsurePendingTooltipRefresh()
    self._pendingItemTooltips = self._pendingItemTooltips or {}
    self._pendingItemTooltips[tooltip] = entry
    if entry.itemId then
        self:RequestItemInfo(entry.itemId, true)
        local link = self:ResolveSuffixItemLink(entry)
        if link then
            self:RequestItemInfo(link, true)
        end
    end
end

function GQ.Data:ClearPendingItemTooltip(tooltip)
    self:HideImbueScrollTooltip()
    if self._pendingItemTooltips and tooltip then
        self._pendingItemTooltips[tooltip] = nil
    end
    if self._pendingTooltipStartedAt and tooltip then
        self._pendingTooltipStartedAt[tooltip] = nil
    end
end

function GQ.Data:TryShowSuffixTargetTooltip(tooltip, entry)
    if not tooltip or not entry then
        return false
    end

    self:EnrichEntrySuffix(entry)
    local link = self:MakeSuffixTargetLink(entry)
    if not link then
        return false
    end

    self:RequestItemInfo(link)
    if not self:ItemInfoIsReady(link) then
        return false
    end

    if not self:SetTooltipItem(tooltip, link) or self:TooltipLooksRetrieving(tooltip) then
        return false
    end
    return self:TooltipShowsEntrySuffix(tooltip, entry)
end

function GQ.Data:CopyTooltipLinesFromScanner(tooltip, scanner, skipTitle)
    local scannerName = scanner:GetName()
    local startLine = skipTitle and 2 or 1

    for i = startLine, scanner:NumLines() do
        local left = _G[scannerName .. "TextLeft" .. i]
        local right = _G[scannerName .. "TextRight" .. i]
        if left then
            local text = GQ.PublicText(left:GetText())
            if text then
                local lr, lg, lb = left:GetTextColor()
                if right then
                    local rightText = GQ.PublicText(right:GetText())
                    if rightText then
                        local rr, rg, rb = right:GetTextColor()
                        tooltip:AddDoubleLine(text, rightText, lr, lg, lb, rr, rg, rb)
                    else
                        tooltip:AddLine(text, lr, lg, lb)
                    end
                else
                    tooltip:AddLine(text, lr, lg, lb)
                end
            end
        end
    end
end

function GQ.Data:ShowSuffixFallbackTooltip(tooltip, entry)
    local itemId = entry.itemId
    local scanner = self:GetTooltipScanner()
    scanner:SetOwner(UIParent, "ANCHOR_NONE")
    scanner:ClearLines()
    scanner:SetHyperlink("item:" .. itemId)

    local displayName = self:GetEntryDisplayName(entry)
    local _, _, quality = GetItemInfo(itemId)
    local r, g, b = GetItemQualityColor(quality or 1)

    tooltip:ClearLines()
    tooltip:SetText(displayName, r, g, b)
    self:CopyTooltipLinesFromScanner(tooltip, scanner, true)
    self:AppendSuffixRangeLines(tooltip, entry)

    local suffixHint = self:GetSuffixHint(entry)
    if suffixHint then
        tooltip:AddLine(" ")
        tooltip:AddLine(L["Target random enchant: "] .. suffixHint, 0.7, 0.9, 1, true)
    end
    self:AppendDatamineNotice(tooltip, entry)

    scanner:Hide()
end

function GQ.Data:GetEntryItemHyperlink(entry)
    if not entry or not entry.itemId then
        return nil
    end

    if entry.suffix and entry.suffix ~= "" then
        self:EnrichEntrySuffix(entry)
        local link = self:MakeSuffixTargetLink(entry)
        if link then
            local _, itemHyperlink = GetItemInfo(link)
            if itemHyperlink and itemHyperlink ~= "" then
                return itemHyperlink
            end
            return link
        end
    end

    local _, itemHyperlink = GetItemInfo(entry.itemId)
    if itemHyperlink and itemHyperlink ~= "" then
        return itemHyperlink
    end

    return "item:" .. entry.itemId
end

function GQ.Data:ShowClientItemTooltip(tooltip, entry)
    if not tooltip or not entry or not entry.itemId then
        return false
    end
    -- A random green's client tooltip is the base piece. The suffix line
    -- under it names the roll. The suffix link comes back as that base too.
    if not self:SetTooltipItem(tooltip, entry.itemId) or self:TooltipLooksRetrieving(tooltip) then
        return false
    end
    return true
end

function GQ.Data:AppendRandomEnchantLine(tooltip, entry)
    if not tooltip or not entry or not entry.suffix or entry.suffix == "" then
        return
    end
    local suffixHint = self:GetSuffixHint(entry)
    if not suffixHint or suffixHint == "" then
        return
    end
    tooltip:AddLine(" ")
    tooltip:AddLine(L["Target random enchant: "] .. suffixHint, 0.7, 0.9, 1, true)
end

function GQ.Data:EntryUsesRebuiltTooltip(entry)
    if not entry then
        return false
    end
    -- The hover no longer paints this. A suffix still means the client
    -- tooltip is only the base piece, and AppendRandomEnchantLine names it.
    if entry.suffix and entry.suffix ~= "" then
        return true
    end
    -- A fixed green world drop or rare uses the Wowhead tip. A blue from a
    -- rare is not a jackpot green either.
    if entry.sourceType ~= "world_drop" and entry.sourceType ~= "rare_npc" then
        return false
    end
    local quality = self:GetItemQualityForDisplay(entry.itemId)
    return quality == 2
end

function GQ.Data:AppendImbueCombineLine(tooltip, entry)
    if not tooltip or not entry then
        return
    end
    local info = self:ImbueInfo(entry.itemId)
    if not info then
        return
    end
    local line = self:ImbueCombineLine(info)
    if not line then
        return
    end
    tooltip:AddLine(" ")
    tooltip:AddLine(line, 0, 1, 0, true)
end

function GQ.Data:AppendClientMissingLines(tooltip)
    if not tooltip then
        return
    end
    tooltip:AddLine(" ")
    tooltip:AddLine(L["Wowhead Forever lists this item."], 1, 0.2, 0.2)
    tooltip:AddLine(L["This game client does not have it yet."], 1, 0.2, 0.2)
end

-- The stored Wowhead tip, without the GearQuest rank lines. Used when the
-- client has no item. The red notice is added under it.
function GQ.Data:ShowStoredForeverTooltip(tooltip, entry)
    if not tooltip or not entry then
        return false
    end
    local audit = self:GetForeverAudit(entry.itemId)
    if not audit or not audit.tip or audit.tip == "" then
        return false
    end

    local displayName = (self.ShownEntryName and self:ShownEntryName(entry))
        or self:GetEntryDisplayName(entry) or audit.name or ("Item " .. tostring(entry.itemId))
    local quality = self:GetItemQualityForDisplay(entry.itemId)
    local r, g, b = 1, 0.82, 0
    local c = ITEM_QUALITY_COLORS and quality and ITEM_QUALITY_COLORS[quality]
    if c then
        r, g, b = c.r, c.g, c.b
    elseif quality then
        r, g, b = GetItemQualityColor(quality)
    end

    tooltip:ClearLines()
    tooltip:SetText(displayName, r, g, b)

    local lines = self:ForeverTooltipLines(audit.tip)
    local clientSet, setPending
    if not self:TipLinesHaveSetBonus(lines) then
        clientSet, setPending = self:GetClientSetBlock(entry.itemId)
        if clientSet and clientSet.bonuses and #clientSet.bonuses > 0 then
            lines = self:ApplyClientSetBlock(lines, clientSet)
        end
    end
    self._pendingClientSet = setPending and self:LinesHaveSetHeader(lines)
    self:AddForeverTooltipLines(tooltip, lines, displayName, audit.name)
    self:AppendImbueOrProc(tooltip, entry)
    return true
end

function GQ.Data:ShowClientMissingTooltip(tooltip, entry)
    if self:ShowStoredForeverTooltip(tooltip, entry) then
        self:AppendRandomEnchantLine(tooltip, entry)
        self:AppendClientMissingLines(tooltip)
        return
    end
    self:ShowClientWaitTooltip(tooltip, entry, true)
    self:AppendRandomEnchantLine(tooltip, entry)
end

function GQ.Data:ShowClientWaitTooltip(tooltip, entry, missing)
    local displayName = self:GetEntryDisplayName(entry) or ("Item " .. tostring(entry.itemId))
    local quality = self:GetItemQualityForDisplay(entry.itemId)
    local r, g, b = 1, 0.82, 0
    local c = ITEM_QUALITY_COLORS and quality and ITEM_QUALITY_COLORS[quality]
    if c then
        r, g, b = c.r, c.g, c.b
    elseif quality then
        r, g, b = GetItemQualityColor(quality)
    end
    tooltip:ClearLines()
    tooltip:SetText(displayName, r, g, b)
    if missing then
        tooltip:AddLine(L["Wowhead Forever lists this item."], 1, 0.2, 0.2)
        tooltip:AddLine(L["This game client does not have it yet."], 1, 0.2, 0.2)
    else
        tooltip:AddLine(RETRIEVING_ITEM_INFO or "Retrieving item information", 1, 1, 1)
    end
end

local SCORED_STAT_ORDER = GQ.LocaleTable({
    { key = "armor", label = L["Armor"] },
    { key = "str", label = L["Strength"] },
    { key = "agi", label = L["Agility"] },
    { key = "sta", label = L["Stamina"] },
    { key = "int", label = L["Intellect"] },
    { key = "spi", label = L["Spirit"] },
    { key = "sp", label = L["Spell Power"] },
    { key = "heal", label = L["Healing"] },
    { key = "ap", label = L["Attack Power"] },
})

function GQ.Data:TooltipPlainText(tooltip)
    if not tooltip or not tooltip.GetName or not tooltip.NumLines then
        return ""
    end
    local name = tooltip:GetName()
    local parts = {}
    for i = 1, tooltip:NumLines() or 0 do
        local fs = name and _G[name .. "TextLeft" .. i]
        local text = GQ.PublicText(fs and fs.GetText and fs:GetText())
        if text and text ~= "" then
            parts[#parts + 1] = text
        end
    end
    return table.concat(parts, "\n")
end

-- Items with no Wowhead tip still have the stats we score from. If the
-- client tooltip already printed them, leave it alone.
function GQ.Data:AppendScoredStatLines(tooltip, itemId)
    local row = self.scoredStats and itemId and self.scoredStats[itemId]
    if not tooltip or not row then
        return
    end
    local body = self:TooltipPlainText(tooltip):lower()
    for i = 1, #SCORED_STAT_ORDER do
        local spec = SCORED_STAT_ORDER[i]
        local value = row[spec.key]
        if type(value) == "number" and value ~= 0 and not body:find(spec.label:lower(), 1, true) then
            local line
            if spec.key == "armor" then
                line = string.format(L["%d Armor"], value)
            elseif value > 0 then
                line = string.format("+%d %s", value, spec.label)
            else
                line = string.format("%d %s", value, spec.label)
            end
            local r, g, b = 0, 1, 0
            if value < 0 then
                r, g, b = 1, 0.2, 0.2
            end
            tooltip:AddLine(line, r, g, b)
            body = body .. "\n" .. spec.label:lower()
        end
    end
end

function GQ.Data:PopulateEntryItemTooltip(tooltip, entry)
    if not tooltip or not entry or not entry.itemId then
        return false
    end

    -- The client tooltip is the body. GearQuest lines are added by the caller.
    -- A random green is that same base tooltip, plus the suffix line.
    -- When the client has no item, the stored Wowhead tip is the body and
    -- the red notice sits under it.
    if self:IsClientItemMissing(entry.itemId) then
        self:ShowClientMissingTooltip(tooltip, entry)
        self:ClearPendingItemTooltip(tooltip)
        return true
    end

    if self:ShowClientItemTooltip(tooltip, entry) then
        self:AppendRandomEnchantLine(tooltip, entry)
        self:ClearPendingItemTooltip(tooltip)
        return true
    end

    self:ShowClientWaitTooltip(tooltip, entry, false)
    self:AppendRandomEnchantLine(tooltip, entry)
    self:TrackPendingItemTooltip(tooltip, entry)
    return true
end

function GQ.Data:ShowEntryItemTooltip(tooltip, owner, entry, anchor, ...)
    if not tooltip or not entry or not entry.itemId then
        return
    end

    tooltip.gqSkipScoreHook = true
    tooltip.gqScoreLineAdded = nil
    tooltip.gqEnchantAdded = nil
    tooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT", ...)
    self:PopulateEntryItemTooltip(tooltip, entry)
    self:ApplyImbueTooltipLines(tooltip, entry.itemId)
    self:AppendGearScoreLine(tooltip, entry)
    self:AppendOtherSpecRanksForEntry(tooltip, entry)
    tooltip:Show()
    self:SolidItemTooltip(tooltip)
    tooltip.gqSkipScoreHook = nil
end

-- The log sits under this hover. A clear tooltip center lets "Select an
-- upgrade..." show through the set list.
function GQ.Data:SolidItemTooltip(tooltip)
    if not tooltip or not tooltip.CreateTexture then
        return
    end
    tooltip:SetFrameStrata("TOOLTIP")
    local bg = tooltip.gqSolidBg
    if not bg then
        bg = tooltip:CreateTexture(nil, "BACKGROUND", nil, -8)
        bg:SetPoint("TOPLEFT", tooltip, "TOPLEFT", 2, -2)
        bg:SetPoint("BOTTOMRIGHT", tooltip, "BOTTOMRIGHT", -2, 2)
        if bg.SetColorTexture then
            bg:SetColorTexture(0.07, 0.07, 0.07, 1)
        else
            bg:SetTexture("Interface\\Buttons\\WHITE8X8")
            bg:SetVertexColor(0.07, 0.07, 0.07, 1)
        end
        tooltip.gqSolidBg = bg
    end
    bg:Show()
end

function GQ.Data:CacheContainerItemLinks()
    if not self.byItemId then
        return
    end

    local function cacheLink(link)
        if not link then
            return
        end

        local itemId = self:ItemLinkToId(link)
        if not itemId then
            return
        end

        local itemName = self:ItemNameFromLink(link)
        if not itemName or not itemName:find(" of ", 1, true) then
            return
        end

        for _, entry in ipairs(self.byItemId[itemId] or {}) do
            if entry.suffix and self:EntrySuffixMatchesLink(entry, link) then
                self:CacheOwnedSuffixItemLink(entry, link)
            end
        end
    end

    for invSlot = 1, 19 do
        cacheLink(GetInventoryItemLink("player", invSlot))
    end

    local numBags = NUM_BAG_SLOTS or 4
    for bag = 0, numBags do
        local numSlots
        if C_Container and C_Container.GetContainerNumSlots then
            numSlots = C_Container.GetContainerNumSlots(bag) or 0
        elseif GetContainerNumSlots then
            numSlots = GetContainerNumSlots(bag) or 0
        else
            numSlots = 0
        end

        for slot = 1, numSlots do
            local link
            if C_Container and C_Container.GetContainerItemLink then
                link = C_Container.GetContainerItemLink(bag, slot)
            elseif GetContainerItemLink then
                link = GetContainerItemLink(bag, slot)
            end
            cacheLink(link)
        end
    end
end

function GQ.Data:NormalizeItemName(name)
    if not name then
        return nil
    end

    if strtrim then
        return strtrim(name)
    end

    return (name:gsub("^%s*(.-)%s*$", "%1"))
end

function GQ.Data:ItemNameMatchesEntry(itemName, entry)
    if not itemName or not entry then
        return false
    end

    return self:NormalizeItemName(itemName) == self:GetEntryDisplayName(entry)
end

function GQ.Data:ItemLinkToId(link)
    if not link then
        return nil
    end

    return tonumber(link:match("item:(%d+)"))
end

function GQ.Data:ItemLinkFullName(link)
    if not link then
        return nil
    end

    local bracket = link:match("%[(.-)%]")
    if bracket and bracket ~= "" and not self:IsPlaceholderItemName(bracket) then
        return self:NormalizeItemName(bracket)
    end

    if GetItemInfo then
        local name = GetItemInfo(link)
        if type(name) == "string" and name ~= "" and not self:IsPlaceholderItemName(name) then
            return self:NormalizeItemName(name)
        end
    end

    return nil
end

function GQ.Data:ItemNameFromLink(link)
    if not link then
        return nil
    end

    local itemId = self:ItemLinkToId(link)
    if itemId then
        local name = self:GetItemDisplayName(itemId)
        if name then
            return name
        end
    end

    local bracket = link:match("%[(.-)%]")
    if bracket and not self:IsPlaceholderItemName(bracket, itemId) then
        return bracket
    end
    return nil
end

function GQ.Data:PlayerOwnsEntryItem(entry)
    if not entry or not entry.itemId then
        return false
    end

    self:EnrichEntrySuffix(entry)

    local itemId = entry.itemId
    local needsSuffix = entry.suffix and entry.suffix ~= ""

    local function linkMatches(link)
        if self:ItemLinkToId(link) ~= itemId then
            return false
        end

        if needsSuffix then
            return self:EntrySuffixMatchesLink(entry, link)
        end

        return true
    end

    local ok, owned = pcall(function()
        for invSlot = 1, 19 do
            if linkMatches(GetInventoryItemLink("player", invSlot)) then
                return true
            end
        end

        local numBags = NUM_BAG_SLOTS or 4
        for bag = 0, numBags do
            local numSlots
            if C_Container and C_Container.GetContainerNumSlots then
                numSlots = C_Container.GetContainerNumSlots(bag) or 0
            elseif GetContainerNumSlots then
                numSlots = GetContainerNumSlots(bag) or 0
            else
                numSlots = 0
            end

            for slot = 1, numSlots do
                local link
                if C_Container and C_Container.GetContainerItemLink then
                    link = C_Container.GetContainerItemLink(bag, slot)
                elseif GetContainerItemLink then
                    link = GetContainerItemLink(bag, slot)
                end

                if linkMatches(link) then
                    return true
                end
            end
        end

        return false
    end)

    return ok and owned or false
end

function GQ.Data:ResolveGeneratedEntryId(id)
    if type(id) ~= "string" then
        return nil
    end
    local classFile, itemId, slot, minLevel, spec, faction = id:match(
        "^gen:([^:]+):(%d+):([^:]+):(%d+):([^:]+):([^:]+)$"
    )
    if not classFile then
        return nil
    end
    classFile = string.upper(classFile)
    itemId, minLevel = tonumber(itemId), tonumber(minLevel)
    local list = self.byItemId and self.byItemId[itemId]
    -- BuildIndex previously kept the last entry when generated IDs collided.
    -- Preserve that ordering and match the exact old ID before returning.
    for i = list and #list or 0, 1, -1 do
        local entry = list[i]
        if entry.classes and entry.classes[classFile]
            and entry.slot == slot and entry.minLevel == minLevel
            and ((spec == "nil" and not entry.specs) or (entry.specs and entry.specs[spec]))
            and ((faction == "nil" and not entry.factions) or (entry.factions and entry.factions[faction]))
            and entry.id == id then
            return entry
        end
    end
    return nil
end

function GQ.Data:GetEntryById(id)
    if not id then
        return nil
    end
    -- Generated IDs use a small item bucket on first access, then the byId
    -- cache. Never scan the whole catalog after indexes have been built.
    if self.byId then
        local entry = self.byId[id]
        if entry == nil and self._detachedById then
            entry = self._detachedById[id]
        end
        return entry
    end
    for _, entry in ipairs(self.entries or {}) do
        if entry.id == id then
            return entry
        end
    end
    return nil
end

function GQ.Data:InvalidatePlayerBandCache()
    self:InvalidateQueryCache()
end

function GQ.Data:InvalidateSpecCache()
    self._queryCache = nil
    self._warmUnfinished = nil
    self._activeBandCache = nil
end

function GQ.Data:InvalidateQueryCache()
    self._queryCache = nil
    self._warmUnfinished = nil
    self._activeBandCache = nil
    self._gearScoreCache = nil
    self._linkEntryCache = nil
    self._scoreMissCache = nil
    self._unitGearCache = nil
    self._unitGearWarmDone = nil
    if GQ.Log then
        GQ.Log._slotRankCache = nil
        GQ.Log._slotRankBand = nil
        GQ.Log._specProbeStore = nil
        GQ.Log._otherSpecRankCache = nil
        GQ.Log._otherSpecWarmBand = nil
        GQ.Log._otherSpecWarmGen = (GQ.Log._otherSpecWarmGen or 0) + 1
    end
    if GQ.Log and GQ.Log.InvalidateSourceFilterCache then
        GQ.Log:InvalidateSourceFilterCache()
    end
end

function GQ.Data:ScheduleQueryRefresh()
    self:InvalidateQueryCache()
    if GQ.Log and GQ.Log.PlayStyleWatchesProfessions and GQ.Log:PlayStyleWatchesProfessions() and GQ.Log.InvalidateSourceFilterCache then
        GQ.Log:InvalidateSourceFilterCache()
    end
    if self._queryRefreshScheduled then
        return
    end
    self._queryRefreshScheduled = true
    local function fire()
        self._queryRefreshScheduled = false
        if GQ.RefreshUI then
            GQ:RefreshUI()
        end
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0.25, fire)
    else
        fire()
    end
end

-- Re-filter once GetItemInfo reports a real required level (unknown was allowed).
function GQ.Data:NotePendingRequiredLevel(itemId)
end

function GQ.Data:EnsureRequiredLevelListener()
    if self._requiredLevelListener then
        return
    end

    local frame = CreateFrame("Frame")
    GQ.RegisterEvent(frame, "GET_ITEM_INFO_RECEIVED")
    frame:SetScript("OnEvent", function(_, _, itemId)
        itemId = tonumber(itemId)
        local pending = GQ.Data._pendingRequiredLevel
        if not itemId or not pending or not pending[itemId] then
            return
        end
        pending[itemId] = nil
        GQ.Data:ScheduleQueryRefresh()
    end)
    self._requiredLevelListener = frame
end

function GQ.Data:InvalidateClassCache()
    self:InvalidateQueryCache()
end

function GQ.Data:GetQueryCacheKey()
    return self:GetActiveBandCacheKey()
end

function GQ.Data:EnsureQueryCache()
    local cacheKey = self:GetQueryCacheKey()
    if self._queryCache and self._queryCache.key == cacheKey then
        return
    end

    self._queryCache = {
        key = cacheKey,
        candidates = {},
        topUpgrades = {},
        activeBandMin = nil,
    }
end

function GQ.Data:GetActiveBandCacheKey()
    local spec = GQ.GetEffectiveSpec and GQ:GetEffectiveSpec() or ""
    return (GQ:GetEffectiveLevel() or 0) .. ":"
        .. (GQ:GetEffectiveClass() or "") .. ":"
        .. (GQ:GetEffectiveFaction() or "") .. ":"
        .. tostring(spec)
end

function GQ.Data:EntryMatchesPlayerBand(entry)
    if not entry or not entry.slot then
        return false
    end

    if not self:IsSlotUnlocked(entry.slot) then
        return false
    end

    local classFile = GQ:GetEffectiveClass()
    if entry.classes and not entry.classes[classFile] then
        return false
    end

    local faction = GQ:GetEffectiveFaction()
    if entry.factions and not entry.factions[faction] then
        return false
    end

    if not GQ.Equip:EntryWithinLevelBand(entry) then
        return false
    end

    if GQ.Equip.EntryMatchesSpec and not GQ.Equip:EntryMatchesSpec(entry) then
        return false
    end

    return true
end

function GQ.Data:EntryMatchesPlayer(entry)
    if not self:EntryMatchesPlayerBand(entry) then
        return false
    end

    -- The stored band can cover levels before this piece can be worn. Fiery
    -- War Axe is required level 35, and a 30-35 band was still listing it at
    -- 30. Use the stored Wowhead required level. Do not ask the client while
    -- building the list: priming every tooltip dropped FPS, and an uncached
    -- GetItemInfo treated the requirement as unknown and let the piece show.
    local fact = self:GetItemFact(entry.itemId)
    local req = fact and fact.reqLevel
    if type(req) == "number" and req > 1 and req > (GQ:GetEffectiveLevel() or 1) then
        return false
    end

    -- Required level, class equip, and spec. Simulator uses GetEffectiveLevel.
    if not GQ.Equip:EntryMatchesItemRules(entry) then
        return false
    end

    return true
end

function GQ.Data:SelectActiveBand(entries, playerLevel)
    playerLevel = playerLevel or GQ:GetEffectiveLevel()
    local bestMinLevel
    local bestMaxLevel

    for _, entry in ipairs(entries or {}) do
        local minLevel = entry.minLevel or 1
        local maxLevel = entry.maxLevel or playerLevel
        if playerLevel >= minLevel and playerLevel <= maxLevel then
            if not bestMinLevel
                or minLevel > bestMinLevel
                or (minLevel == bestMinLevel and maxLevel < bestMaxLevel) then
                bestMinLevel = minLevel
                bestMaxLevel = maxLevel
            end
        end
    end

    if not bestMinLevel then
        -- Wide bands (e.g. seasonal head through level 8): fall back to highest minLevel reached.
        for _, entry in ipairs(entries or {}) do
            local minLevel = entry.minLevel or 1
            if playerLevel >= minLevel then
                if not bestMinLevel or minLevel > bestMinLevel then
                    bestMinLevel = minLevel
                    bestMaxLevel = nil
                end
            end
        end
    end

    return bestMinLevel, bestMaxLevel
end

function GQ.Data:EntryInActiveBand(entry, activeMinLevel, activeMaxLevel)
    if not entry then
        return false
    end

    -- Forever hand-adds stay in the hunt for every overlapping generated band.
    -- Compare still caps the list at top 3 by score.
    if entry.foreverDelta then
        local playerLevel = GQ:GetEffectiveLevel()
        return playerLevel >= (entry.minLevel or 1)
            and playerLevel <= (entry.maxLevel or playerLevel)
    end

    if not activeMinLevel then
        return false
    end

    if (entry.minLevel or 1) ~= activeMinLevel then
        return false
    end

    if activeMaxLevel then
        return (entry.maxLevel or activeMaxLevel) == activeMaxLevel
    end

    return true
end

function GQ.Data:FilterToActiveBand(entries)
    if not entries or #entries == 0 then
        return entries
    end

    local playerLevel = GQ:GetEffectiveLevel()
    local activeMinLevel, activeMaxLevel = self:SelectActiveBand(entries, playerLevel)

    if not activeMinLevel then
        return entries
    end

    local filtered = {}
    for _, entry in ipairs(entries) do
        if self:EntryInActiveBand(entry, activeMinLevel, activeMaxLevel) then
            table.insert(filtered, entry)
        end
    end

    return filtered
end

function GQ.Data:EntryListKey(entry)
    if not entry or not entry.itemId then
        return nil
    end

    if entry.suffix and entry.suffix ~= "" then
        if entry.suffixId and entry.suffixId ~= 0 then
            return entry.itemId .. "\0" .. tostring(entry.suffixId)
        end
        return entry.itemId .. "\0" .. entry.suffix
    end

    return tostring(entry.itemId)
end

function GQ.Data:PreferEntry(a, b)
    if not a then
        return false
    end
    if not b then
        return true
    end

    if a.generated ~= b.generated then
        return not a.generated
    end

    local rankA = a.curatedRank or 99
    local rankB = b.curatedRank or 99
    if rankA ~= rankB then
        return rankA < rankB
    end

    return (a.minLevel or 0) > (b.minLevel or 0)
end

function GQ.Data:DeduplicateEntriesByItem(entries)
    local best = {}
    local order = {}

    for _, entry in ipairs(entries or {}) do
        local key = self:EntryListKey(entry)
        if key then
            local prev = best[key]
            if not prev then
                order[#order + 1] = key
                best[key] = entry
            elseif self:PreferEntry(entry, prev) then
                best[key] = entry
            end
        end
    end

    local results = {}
    for i = 1, #order do
        results[i] = best[order[i]]
    end

    return results
end

function GQ.Data:BackfillCandidates(allEntries, filtered, minCount)
    minCount = minCount or 3
    filtered = self:DeduplicateEntriesByItem(filtered)
    if not filtered or #filtered >= minCount then
        return filtered
    end

    local playerLevel = GQ:GetEffectiveLevel()
    local activeMinLevel, activeMaxLevel = self:SelectActiveBand(allEntries, playerLevel)

    local seen = {}
    local seenItem = {}
    for _, entry in ipairs(filtered) do
        seen[entry.id] = true
        local key = self:EntryListKey(entry)
        if key then
            seenItem[key] = true
        end
    end

    local extras = {}
    for _, entry in ipairs(allEntries or {}) do
        if not seen[entry.id] and self:ShouldShowEntry(entry)
            and self:EntryMatchesPlayer(entry) then
            local key = self:EntryListKey(entry)
            if key and not seenItem[key] and activeMinLevel
                and self:EntryInActiveBand(entry, activeMinLevel, activeMaxLevel) then
                extras[#extras + 1] = entry
            end
        end
    end

    table.sort(extras, function(a, b)
        local rankA = a.curatedRank or 99
        local rankB = b.curatedRank or 99
        if rankA ~= rankB then
            return rankA < rankB
        end
        return (a.minLevel or 0) > (b.minLevel or 0)
    end)

    for _, entry in ipairs(extras) do
        if #filtered >= minCount then
            break
        end
        local key = self:EntryListKey(entry)
        if key and not seenItem[key] then
            seen[entry.id] = true
            seenItem[key] = true
            filtered[#filtered + 1] = entry
        end
    end

    return self:DeduplicateEntriesByItem(filtered)
end


function GQ.Data:GetActiveBandMinLevel()
    local cacheKey = self:GetActiveBandCacheKey()
    if self._activeBandCache and self._activeBandCache.key == cacheKey then
        return self._activeBandCache.value
    end

    self:EnsureQueryCache()
    if self._queryCache.activeBandMin ~= nil then
        self._activeBandCache = { key = cacheKey, value = self._queryCache.activeBandMin }
        return self._queryCache.activeBandMin
    end

    local merged = {}
    for _, slotName in ipairs(self.BASE_SLOTS) do
        if self:IsSlotUnlocked(slotName) then
            local candidates = self:GetCandidatesForSlot(slotName)
            for i = 1, math.min(#candidates, 8) do
                merged[#merged + 1] = candidates[i]
            end
            if #merged >= 16 then
                break
            end
        end
    end

    local activeMinLevel = self:SelectActiveBand(merged)
    self._queryCache.activeBandMin = activeMinLevel
    self._activeBandCache = { key = cacheKey, value = activeMinLevel }
    return activeMinLevel
end

function GQ.Data:PreviousLevelShownKeys()
    self:EnsureQueryCache()
    local cache = self._queryCache
    if cache.previousListKeys then
        return cache.previousListKeys
    end

    local level = GQ:GetEffectiveLevel() or 1
    if level <= 1 or GQ._listProbeLevel then
        cache.previousListKeys = {}
        return cache.previousListKeys
    end

    -- Last level's lists are another full catalog walk. After a ding that is
    -- a second hitch, so build one slot per frame and show no "new" labels
    -- until it is done.
    if cache.previousListBuilding then
        return nil
    end
    cache.previousListBuilding = true

    local keys = {}
    local probe = { level = level - 1 }
    local function withProbe(fn)
        local savedCache = self._queryCache
        local savedBand = self._activeBandCache
        GQ._listProbeLevel = probe.level
        self._queryCache = probe.cache
        self._activeBandCache = probe.band
        local ok, result = pcall(fn)
        probe.cache = self._queryCache
        probe.band = self._activeBandCache
        GQ._listProbeLevel = nil
        self._queryCache = savedCache
        self._activeBandCache = savedBand
        return ok, result
    end
    local function addSlot(slotName)
        return withProbe(function()
            -- The hunt list shows Hunts per gear slot, which can be more than
            -- the three the score bar uses. A rank that was already on that
            -- longer list is not new this level.
            local limit = 3
            if GQ.Log and GQ.Log.HuntsPerSlot then
                limit = GQ.Log:HuntsPerSlot()
            end
            local top = self:GetTopUpgradesForSlot(slotName, limit)
            for j = 1, #top do
                local key = self:EntryListKey(top[j])
                if key then
                    keys[key] = true
                end
            end
        end)
    end
    local _, slots = withProbe(function()
        return self:WarmSlotNames()
    end)
    slots = type(slots) == "table" and slots or {}

    if not (C_Timer and C_Timer.After) then
        for i = 1, #slots do
            addSlot(slots[i])
        end
        cache.previousListBuilding = nil
        cache.previousListKeys = keys
        return keys
    end

    local index = 0
    local gapLeft = 0
    local gap = GQ._levelUpGap or 0
    GQ._levelUpGap = nil
    local function step()
        if self._queryCache ~= cache then
            return
        end
        if gapLeft > 0 then
            gapLeft = gapLeft - 1
            C_Timer.After(0, step)
            return
        end
        index = index + 1
        if slots[index] then
            addSlot(slots[index])
            gapLeft = gap
            C_Timer.After(0, step)
            return
        end
        cache.previousListBuilding = nil
        cache.previousListKeys = keys
        if GQ.Log and GQ.Log.ScheduleListRefresh then
            GQ.Log:ScheduleListRefresh()
        end
    end
    C_Timer.After(0, step)
    return nil
end

function GQ.Data:IsEntryNewForPlayer(entry)
    if not entry or GQ._listProbeLevel then
        return false
    end

    local level = GQ:GetEffectiveLevel() or 1
    if level <= 1 then
        return false
    end

    -- The shown-hunt run is the same test in simulation. The viewed level
    -- is the simulated level. New means that run starts at the level on
    -- screen. An empty previous-level cache used to mark every row new.
    local since = self:EntryListSinceLevel(entry)
    if not since then
        return false
    end
    return since >= level
end

-- First level of the current run on the hunt list. A row counts when its
-- stored rank was inside the hunt count, or at least as good as the row
-- showing now. A gap ends the run.
function GQ.Data:EntryListSinceLevel(entry)
    local function flagsMatch(a, b)
        if a == b then
            return true
        end
        if not a or not b then
            return false
        end
        for key, value in pairs(a) do
            if value and not b[key] then
                return false
            end
        end
        for key, value in pairs(b) do
            if value and not a[key] then
                return false
            end
        end
        return true
    end
    if not entry or not entry.itemId then
        return nil
    end
    local level = GQ:GetEffectiveLevel() or 1
    local limit = 3
    if GQ.Log and GQ.Log.HuntsPerSlot then
        limit = GQ.Log:HuntsPerSlot()
    end
    local rankLine = entry.curatedRank or limit
    if rankLine < limit then
        rankLine = limit
    end
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    local slot = self.NormalizeSlotName and self:NormalizeSlotName(entry.slot) or entry.slot
    local suffix = entry.suffix or ""
    if classFile and self.IsClassExpanded and not self:IsClassExpanded(classFile) then
        return entry.minLevel or level
    end
    local cacheKey = table.concat({
        tostring(entry.id),
        tostring(level),
        tostring(limit),
        tostring(rankLine),
        tostring(classFile),
        tostring(slot),
        suffix,
    }, ":")
    self._sinceLevel = self._sinceLevel or {}
    local cached = self._sinceLevel[cacheKey]
    if cached ~= nil then
        if cached == false then
            return nil
        end
        return cached
    end
    local spans = {}
    local rows = self:GetEntriesByItemId(entry.itemId)
    for i = 1, #rows do
        local row = rows[i]
        local rowSlot = self.NormalizeSlotName and self:NormalizeSlotName(row.slot) or row.slot
        if rowSlot == slot
            and (row.suffix or "") == suffix
            and (not row.classes or not classFile or row.classes[classFile])
            and flagsMatch(row.specs, entry.specs)
            and flagsMatch(row.factions, entry.factions)
        then
            local lo = row.minLevel or 1
            local hi = row.maxLevel or lo
            local covers = level >= lo and level <= hi
            local rank = row.curatedRank or 99
            if covers or rank <= rankLine then
                spans[#spans + 1] = { lo, hi }
            end
        end
    end
    if #spans == 0 then
        local fallback = entry.minLevel or level
        self._sinceLevel[cacheKey] = fallback
        return fallback
    end
    local since = level
    local cursor = level
    local guard = 0
    while cursor >= 1 and guard < 80 do
        guard = guard + 1
        local found
        for i = 1, #spans do
            local lo = spans[i][1]
            local hi = spans[i][2]
            if lo <= cursor and hi >= cursor and (not found or lo < found) then
                found = lo
            end
        end
        if not found then
            break
        end
        since = found
        if found <= 1 then
            break
        end
        cursor = found - 1
    end
    self._sinceLevel[cacheKey] = since
    return since
end

-- Active-band candidates the player can equip now (required level uses GetEffectiveLevel).
-- Runs inside one class/level/faction/spec snapshot (GQ:WithContextSnapshot).
function GQ.Data:GetCandidatesForSlot(slotName)
    return GQ:WithContextSnapshot(self.BuildCandidatesForSlot, self, slotName)
end

function GQ.Data:BuildCandidatesForSlot(slotName)
    slotName = self:NormalizeSlotName(slotName)
    self:EnsureQueryCache()

    local cached = self._queryCache.candidates[slotName]
    if cached then
        return cached
    end

    local results = {}
    local seen = {}
    local equip = GQ.Equip

    -- Level is a number compare. The class-set name check is not, and most
    -- rows are other bands. Skip those before ShouldShowEntry.
    local playerLevel = GQ:GetEffectiveLevel() or 1
    local grace = (equip and equip.LEVEL_GRACE) or 0

    local function walk()
        for _, key in ipairs(self:GetCandidateSlotKeys(slotName)) do
            for _, entry in ipairs(self:GetClassSlotEntryList(key, true) or {}) do
                if not seen[entry.id]
                    and playerLevel >= (entry.minLevel or 1)
                    and playerLevel <= (entry.maxLevel or playerLevel) + grace
                    and self:ShouldShowEntry(entry)
                    and self:EntryMatchesPlayer(entry)
                    and (not equip or not equip.EntryArmorIsWearable or equip:EntryArmorIsWearable(entry, slotName)) then
                    seen[entry.id] = true
                    table.insert(results, entry)
                end
            end
        end
    end
    if equip then
        equip:WithoutItemPrime(walk)
    else
        walk()
    end

    local allMatching = results
    results = self:FilterToActiveBand(results)
    results = self:BackfillCandidates(allMatching, results, 3)
    results = self:DeduplicateEntriesByItem(results)
    self._queryCache.candidates[slotName] = results
    return results
end

GQ.Data.SLOT_LABELS = GQ.LocaleTable({
    Head = L["Head"],
    Neck = L["Neck"],
    Shoulder = L["Shoulder"],
    Back = L["Back"],
    Chest = L["Chest"],
    Wrist = L["Wrist"],
    Hands = L["Hands"],
    Waist = L["Waist"],
    Legs = L["Legs"],
    Feet = L["Feet"],
    Finger = L["Finger"],
    Trinket = L["Trinket"],
    MainHand = L["Main Hand"],
    SecondaryHand = L["Off Hand"],
    Ranged = L["Ranged"],
})

GQ.Data.BASE_SLOTS = {
    "Head", "Neck", "Shoulder", "Back", "Chest", "Wrist", "Hands",
    "Waist", "Legs", "Feet", "Finger", "Trinket",
    "MainHand", "SecondaryHand",
}

-- CharacterFrame slot buttons (Character{Name}Slot). Ranged is one UI slot for all
-- class relics: librams/relics, idols, totems, wands, bows/guns/crossbows.
GQ.Data.PAPER_DOLL_SLOTS = {
    "Head", "Neck", "Shoulder", "Back", "Chest", "Wrist", "Hands",
    "Waist", "Legs", "Feet", "Finger0", "Finger1", "Trinket0", "Trinket1",
    "MainHand", "SecondaryHand", "Ranged",
}

GQ.Data.CLASS_RANGED = {
    WARRIOR = true,
    ROGUE = true,
    HUNTER = true,
    MAGE = true,
    PRIEST = true,
    WARLOCK = true,
    SHAMAN = true,
    PALADIN = true,
    DRUID = true,
}

-- GearQuest log/popup slots that unlock at specific character levels.
-- Milestone chat messages for these slots: see docs/DATA_RULES.md § Slot unlock & level-up messages.
GQ.Data.SLOT_UNLOCK_LEVEL = {
    Finger = 9,
    Shoulder = 9,
}

function GQ.Data:GetSlotUnlockLevel(slotName)
    slotName = self:NormalizeSlotName(slotName)
    return self.SLOT_UNLOCK_LEVEL[slotName] or 1
end

function GQ.Data:IsSlotUnlocked(slotName)
    return GQ:GetEffectiveLevel() >= self:GetSlotUnlockLevel(slotName)
end

function GQ.Data:SlotHasHunts(slotName)
    local candidates = self:GetCandidatesForSlot(slotName)
    return candidates and #candidates > 0
end

function GQ.Data:GetSlotsForClass(classFile)
    local slots = {}
    local seen = {}

    for _, slotName in ipairs(self.BASE_SLOTS) do
        slotName = self:NormalizeSlotName(slotName)
        if not seen[slotName] and self:IsSlotUnlocked(slotName) and self:SlotHasHunts(slotName) then
            seen[slotName] = true
            table.insert(slots, slotName)
        end
    end

    if self.CLASS_RANGED[classFile] and not seen.Ranged and self:SlotHasHunts("Ranged") then
        table.insert(slots, "Ranged")
    end

    return slots
end

function GQ.Data:GetMaxUpgradesForSlot(slotName)
    return 3
end

function GQ.Data:RegisterPipelineScore(itemId, slot, minLevel, faction, spec, score)
    if not score then
        return
    end
    self._pipelineScoreExtra = self._pipelineScoreExtra or {}
    local key = string.format(
        "%d:%s:%d:%s:%s",
        itemId or 0,
        slot or "",
        minLevel or 0,
        tostring(faction),
        tostring(spec)
    )
    self._pipelineScoreExtra[key] = score
end

function GQ.Data:LookupPipelineScore(itemId, slot, minLevel, faction, spec)
    if not itemId then
        return nil
    end
    if self._pipelineScoreExtra then
        local key = string.format(
            "%d:%s:%d:%s:%s",
            itemId or 0,
            slot or "",
            minLevel or 0,
            tostring(faction),
            tostring(spec)
        )
        local extra = self._pipelineScoreExtra[key]
        if extra then
            return extra
        end
    end
    local function match(entry)
        if not entry or not entry.generated or entry.customSpec then
            return false
        end
        if entry.itemId ~= itemId or not entry.pipelineScore then
            return false
        end
        if (entry.slot or "") ~= (slot or "") or (entry.minLevel or 0) ~= (minLevel or 0) then
            return false
        end
        if faction == nil then
            if entry.factions ~= nil then
                return false
            end
        elseif not (entry.factions and entry.factions[faction]) then
            return false
        end
        if spec == nil then
            if entry.specs ~= nil then
                return false
            end
        elseif not (entry.specs and entry.specs[spec]) then
            return false
        end
        return true
    end
    local list = self.byItemId and self.byItemId[itemId]
    if list then
        for i = #list, 1, -1 do
            if match(list[i]) then
                return list[i].pipelineScore
            end
        end
    end
    local entries = self.entries
    if entries then
        for i = #entries, 1, -1 do
            if match(entries[i]) then
                return entries[i].pipelineScore
            end
        end
    end
    return nil
end

-- Tooltip display only. pipelineScore and curatedRank stay the hunt order.
-- This maps the slot's raw scores onto 0..100 so the best piece in the
-- slot reads 100 and the worst reads 0. Finger and Trinket are worn in
-- pairs, so the best and the second best both read 100.
function GQ.Data:SlotScoreSpan(slotName, handKind)
    local minScore, maxScore, secondScore
    local function push(score)
        if type(score) ~= "number" then
            return
        end
        if not minScore or score < minScore then
            minScore = score
        end
        if not maxScore or score > maxScore then
            secondScore = maxScore
            maxScore = score
        elseif score < maxScore and (not secondScore or score > secondScore) then
            secondScore = score
        end
    end
    if GQ.Log and GQ.Log.GetSlotRankList and slotName then
        -- The bar's 0-100 span is the scored list. Only Guide Gear and the
        -- other filters change which hunts show. They do not change this span.
        for _, entry in ipairs(GQ.Log:GetSlotRankList(slotName, handKind, true) or {}) do
            local score = entry.pipelineScore
            if handKind == "both" then
                score = self:DisplayedWeaponScore(entry)
            end
            push(score)
        end
    end
    if (slotName == "Finger" or slotName == "Trinket")
        and secondScore and maxScore and secondScore < maxScore and (not minScore or secondScore > minScore) then
        maxScore = secondScore
    end
    return minScore, maxScore
end

function GQ.Data:WornSlotIndex(slotName, itemId, handKind, itemLink)
    if not itemId then
        return 0
    end
    local function indexFrom(score)
        if type(score) ~= "number" or score <= 0 then
            return nil
        end
        local minScore, maxScore = self:SlotScoreSpan(slotName, handKind)
        if not minScore then
            return nil
        end
        return self:GearScoreIndex(score, minScore, maxScore)
    end
    -- The row for the link the character is wearing, including its suffix.
    -- Another suffix of the same item must not stand in for this roll.
    if itemLink and self.EntryForItemLink then
        local entry = self:EntryForItemLink(itemLink)
        if entry and type(entry.pipelineScore) == "number" then
            local indexScore = entry.pipelineScore
            -- A ranged suffix is stored at the top of the range. The index
            -- on the worn piece is the roll in the link.
            if entry.suffixRange and string.find(entry.suffixRange, "%d+%-%d+")
                and GQ.Compare and GQ.Compare.ScoreItemLinkStats then
                local actual = GQ.Compare:ScoreItemLinkStats(itemLink, slotName)
                if type(actual) == "number" and actual > 0 and actual < indexScore then
                    indexScore = actual
                end
            end
            if self.EntryIsDamagingWeapon and self:EntryIsDamagingWeapon(entry) then
                local shown = self:DisplayedWeaponScore(entry)
                if type(shown) == "number" and shown > 0 then
                    indexScore = shown
                end
            end
            local index = indexFrom(indexScore)
            if type(index) == "number" and index > 0 then
                return index
            end
        end
    end
    local stored = indexFrom(self:EquippedPipelineScore(itemId, slotName))
    if type(stored) == "number" and stored > 0 then
        return stored
    end
    -- A worn piece that never made this list still has stats. Scaled Cloak
    -- of Shadow Wrath is +9 shadow spell power, the same roll Sage's Cloak
    -- indexes at 74, and the bar was printing 0. A non-positive link score
    -- means the client has not loaded the item yet.
    local linkIndex
    if itemLink and GQ.Compare and GQ.Compare.ScoreItemLinkStats then
        linkIndex = indexFrom(GQ.Compare:ScoreItemLinkStats(itemLink, slotName))
    end
    if type(linkIndex) == "number" and linkIndex > 0 then
        return linkIndex
    end
    if type(stored) == "number" then
        return stored
    end
    if type(linkIndex) == "number" then
        return linkIndex
    end
    return 0
end

-- A two-hander replaces both hands. The hunt stores each weapon alone, so the
-- arrow and the bar add the main hand and the off hand (a second weapon, a
-- shield, or a held item) before they call one loadout better.
local DUAL_WIELD_READY = { HUNTER = 20, ROGUE = 10, WARRIOR = 20 }

function GQ.Data:ItemCountsAsTwoHand(itemId)
    if not itemId then
        return false
    end
    local entries = self.GetEntriesByItemId and self:GetEntriesByItemId(itemId)
    if entries then
        for i = 1, #entries do
            local hand = entries[i].hand
            if hand == "two" then
                return true
            end
            if hand == "main" or hand == "one" or hand == "off" then
                return false
            end
        end
    end
    if GQ.Equip and GQ.Equip.GetEquipSlot and GQ.Equip:GetEquipSlot(itemId) then
        return GQ.Equip:IsTwoHandWeapon(itemId) and true or false
    end
    return false
end

function GQ.Data:DualWieldReady()
    if not self:CanDualWield() then
        return false
    end
    local level = GQ.GetEffectiveLevel and GQ:GetEffectiveLevel() or 1
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    local need = classFile and DUAL_WIELD_READY[classFile]
    if need and level < need then
        return false
    end
    return true
end

-- Pipeline score of one worn weapon. An empty hand is 0. Nil means the item
-- is equipped but the client has not loaded it yet.
function GQ.Data:WornHandScore(invSlot, slotName)
    if not GetInventoryItemLink then
        return 0
    end
    local link = GetInventoryItemLink("player", invSlot)
    if not link then
        return 0
    end
    local itemId = tonumber(string.match(link, "item:(%d+)"))
    local score = itemId and self:WornRollScore(itemId, slotName, link)
    if type(score) == "number" then
        return score
    end
    if GQ.Compare and GQ.Compare.ScoreItemLinkStats then
        local linkScore = GQ.Compare:ScoreItemLinkStats(link, slotName)
        if type(linkScore) == "number" and linkScore > 0 then
            return linkScore
        end
    end
    return nil
end

function GQ.Data:WornWeaponHands()
    local main = self:WornHandScore(16, "MainHand")
    local off = self:WornHandScore(17, "SecondaryHand")
    if main == nil or off == nil then
        return nil
    end
    local mainIsTwo = self:ItemCountsAsTwoHand(self:EquippedItemId(16))
    if mainIsTwo then
        off = 0
    end
    return main, off, mainIsTwo
end

function GQ.Data:TwoHandCompetesWithPair()
    -- Enhancement has no second weapon. A rogue cannot wear a two-hander.
    -- Feral stays on the two-hand list. Everyone else can hold a two-hander
    -- or a main hand plus an off-hand piece, so those two loadouts share a scale.
    -- Protection paladin does not hunt a two-hander. A one-hander plus a shield
    -- still competes with a two-hander the character is already wearing.
    if self:UsesTwoHandOnlyWeapons() then
        return false
    end
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    if classFile == "ROGUE" then
        return false
    end
    if classFile == "WARRIOR" or classFile == "HUNTER" or classFile == "PALADIN"
        or classFile == "PRIEST" or classFile == "MAGE" or classFile == "WARLOCK" then
        return true
    end
    local spec = self.RuleSpec and self:RuleSpec()
    if classFile == "DRUID" then
        return spec ~= "feral"
    end
    if classFile == "SHAMAN" then
        return spec == "elemental" or spec == "restoration" or spec == "enhancement_tank"
    end
    return false
end

function GQ.Data:BestOffHandPartner()
    if self:UsesTwoHandOnlyWeapons() then
        return nil
    end
    local ctx = self.GetActiveBandCacheKey and self:GetActiveBandCacheKey() or ""
    local kind = self:DualWieldReady() and "weapon" or "item"
    if self._offPartnerBand == ctx and self._offPartnerKind == kind then
        return self._offPartnerEntry
    end
    local offList = self:GetCandidatesForSlot("SecondaryHand") or {}
    local mainList = self:GetCandidatesForSlot("MainHand") or {}
    if #offList == 0 and #mainList == 0 then
        return nil
    end
    local best
    local wantWeapon = kind == "weapon"
    for _, entry in ipairs(offList) do
        if type(entry.pipelineScore) == "number" and not self:EntryIsTwoHand(entry) then
            local weapon = self:EntryIsDamagingWeapon(entry)
            if weapon == wantWeapon and (not best or entry.pipelineScore > best.pipelineScore) then
                best = entry
            end
        end
    end
    self._offPartnerBand = ctx
    self._offPartnerKind = kind
    self._offPartnerEntry = best
    return best
end

function GQ.Data:BestDualWieldPartnerFor(excludeEntry)
    local excludeId = excludeEntry and excludeEntry.itemId
    local best
    local second
    for _, entry in ipairs(self:GetCandidatesForSlot("SecondaryHand") or {}) do
        if type(entry.pipelineScore) == "number" and self:EntryIsDamagingWeapon(entry)
            and not self:EntryIsTwoHand(entry)
            and (not excludeId or entry.itemId ~= excludeId)
        then
            if not best or entry.pipelineScore > best.pipelineScore then
                second = best
                best = entry
            elseif not second or entry.pipelineScore > second.pipelineScore then
                second = entry
            end
        end
    end
    if excludeId and best and best.itemId == excludeId then
        return second
    end
    return best
end

function GQ.Data:HunterDualWieldPairScore()
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    if classFile ~= "HUNTER" or not self:DualWieldReady() then
        return nil
    end
    local first
    local second
    for _, entry in ipairs(self:GetCandidatesForSlot("SecondaryHand") or {}) do
        if type(entry.pipelineScore) == "number" and self:EntryIsDamagingWeapon(entry)
            and not self:EntryIsTwoHand(entry)
        then
            if not first or entry.pipelineScore > first.pipelineScore then
                second = first
                first = entry
            elseif not second or entry.pipelineScore > second.pipelineScore then
                second = entry
            end
        end
    end
    if not first then
        return 0
    end
    if not second then
        return first.pipelineScore or 0
    end
    return (first.pipelineScore or 0) + (second.pipelineScore or 0)
end

function GQ.Data:BestOneHandPartner()
    local ctx = self.GetActiveBandCacheKey and self:GetActiveBandCacheKey() or ""
    if self._onePartnerBand == ctx then
        return self._onePartnerEntry
    end
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    if classFile == "HUNTER" and self:DualWieldReady() then
        local hunterBest = self:BestDualWieldPartnerFor(nil)
        self._onePartnerBand = ctx
        self._onePartnerEntry = hunterBest
        return hunterBest
    end
    local list = self:GetCandidatesForSlot("MainHand") or {}
    if #list == 0 then
        return nil
    end
    local best
    for _, entry in ipairs(list) do
        if type(entry.pipelineScore) == "number" and not self:EntryIsTwoHand(entry) then
            if not best or entry.pipelineScore > best.pipelineScore then
                best = entry
            end
        end
    end
    self._onePartnerBand = ctx
    self._onePartnerEntry = best
    return best
end

function GQ.Data:BestWeaponLoadoutScore()
    local ctx = self.GetActiveBandCacheKey and self:GetActiveBandCacheKey() or ""
    if self._loadoutBand == ctx and self._loadoutBest then
        return self._loadoutBest
    end
    local bestTwo, bestOne = 0, 0
    for _, entry in ipairs(self:GetCandidatesForSlot("MainHand") or {}) do
        local score = entry.pipelineScore
        if type(score) == "number" then
            if self:EntryIsTwoHand(entry) then
                if score > bestTwo then
                    bestTwo = score
                end
            elseif score > bestOne then
                bestOne = score
            end
        end
    end
    local pair
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    if classFile == "HUNTER" and self:DualWieldReady() then
        pair = self:HunterDualWieldPairScore() or 0
    else
        local partner = self:BestOffHandPartner()
        pair = bestOne + ((partner and partner.pipelineScore) or 0)
    end
    local best = bestTwo > pair and bestTwo or pair
    self._loadoutBand = ctx
    self._loadoutBest = best
    return best
end

-- Nil when this piece does not replace the other hand. The second return is
-- true when a weapon is already worn, so an empty pair stays the old path.
function GQ.Data:WeaponLoadoutPipelineDelta(entry)
    if not entry or type(entry.pipelineScore) ~= "number" then
        return nil
    end
    local slot = self:NormalizeSlotName(entry.slot)
    if slot ~= "MainHand" and slot ~= "SecondaryHand" then
        return nil
    end
    if not self:TwoHandCompetesWithPair() then
        return nil
    end
    local mainScore, offScore, mainIsTwo = self:WornWeaponHands()
    if mainScore == nil or offScore == nil then
        return nil
    end
    local somethingWorn = mainIsTwo or mainScore > 0 or offScore > 0
    if not somethingWorn then
        return nil
    end
    local isTwo = self:EntryIsTwoHand(entry)
    local candidate
    if isTwo then
        candidate = entry.pipelineScore
    elseif mainIsTwo and slot == "SecondaryHand" then
        local one = self:BestDualWieldPartnerFor(entry)
        candidate = entry.pipelineScore + ((one and one.pipelineScore) or 0)
    elseif mainIsTwo then
        local off = self:BestOffHandPartner()
        candidate = entry.pipelineScore + ((off and off.pipelineScore) or 0)
    else
        -- The other piece stays. A better one-hander is judged on the weapon
        -- list, where the white numbers already live. Adding the shield here
        -- would only cancel, and it would put the arrow on a different scale
        -- from the number printed beside it.
        return nil
    end
    local worn = mainIsTwo and mainScore or (mainScore + offScore)
    return candidate - worn, true
end

-- One index for the weapon set, shared by both hands, so a two-hander and a
-- pair move the bar in the same direction. Nil keeps each hand on its own index.
function GQ.Data:WornWeaponLoadoutIndex()
    if not self:TwoHandCompetesWithPair() then
        return nil
    end
    local mainScore, offScore, mainIsTwo = self:WornWeaponHands()
    if mainScore == nil or offScore == nil then
        return nil
    end
    local filledPair = (not mainIsTwo) and mainScore > 0 and offScore > 0
    if not mainIsTwo and not filledPair then
        return nil
    end
    local best = self:BestWeaponLoadoutScore()
    if not best or best <= 0 then
        return nil
    end
    local loadout = mainIsTwo and mainScore or (mainScore + offScore)
    return self:GearScoreIndex(loadout, 0, best)
end

-- One row per slot that goes into the bar. An empty slot counts as 0.
-- A two-hand weapon fills both weapon rows with the loadout index when a
-- one-hand pair is a real alternative. It does not leave the off hand at 0.
function GQ.Data:GearScoreWornRows()
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    if not classFile then
        return {}
    end
    local slots = self:GetSlotsForClass(classFile) or {}
    local mainLink = GetInventoryItemLink and GetInventoryItemLink("player", 16)
    local mainId = mainLink and tonumber(string.match(mainLink, "item:(%d+)"))
    local mainLoc
    if mainId and GetItemInfo then
        mainLoc = select(9, GetItemInfo(mainId))
    end
    local mainIsTwo = self:ItemCountsAsTwoHand(mainId)
    local twoHandWorn = mainIsTwo or mainLoc == "INVTYPE_2HWEAPON"
    local loadoutIndex = self:WornWeaponLoadoutIndex()
    local skipOff = (twoHandWorn or self:UsesTwoHandOnlyWeapons()) and not loadoutIndex
    local rows = {}

    local function add(slotName, invSlot, handKind, indexOverride, nameOverride, itemOverride)
        local link = GetInventoryItemLink and GetInventoryItemLink("player", invSlot)
        local itemId = itemOverride or (link and tonumber(string.match(link, "item:(%d+)")))
        local name = nameOverride or (link and string.match(link, "%[(.-)%]"))
        if name == "" then
            name = nil
        end
        local label = slotName
        if self.SlotHeaderLabel then
            label = self:SlotHeaderLabel(slotName)
        end
        local index = 0
        if indexOverride ~= nil then
            index = indexOverride
        elseif itemId then
            index = self:WornSlotIndex(slotName, itemId, handKind, link)
        end
        rows[#rows + 1] = {
            slot = label,
            name = name,
            itemId = itemId,
            empty = not itemId,
            index = index,
        }
    end

    for i = 1, #slots do
        local slotName = slots[i]
        if slotName == "SecondaryHand" and twoHandWorn and loadoutIndex then
            -- The two-hander stands in for the off hand as well, on the same
            -- loadout index as the pair it replaced.
            local mainName = mainLink and string.match(mainLink, "%[(.-)%]")
            add("SecondaryHand", 17, nil, loadoutIndex, mainName, mainId)
        elseif slotName == "SecondaryHand" and skipOff then
            -- A two-hand weapon fills this slot. It is not a second piece of gear.
        elseif slotName == "Finger" then
            add("Finger", 11)
            add("Finger", 12)
        elseif slotName == "Trinket" then
            add("Trinket", 13)
            add("Trinket", 14)
        elseif slotName == "MainHand" then
            -- The whole main-hand list, two-hand and one-hand together.
            -- The weapon filter hides hunt rows. It does not change this index.
            -- A pair and a two-hander share one loadout index when both routes exist.
            add("MainHand", 16, nil, loadoutIndex)
        elseif slotName == "SecondaryHand" and loadoutIndex then
            add("SecondaryHand", 17, nil, loadoutIndex)
        else
            local invSlot = self:GetInventorySlot(slotName)
            if invSlot then
                add(slotName, invSlot)
            end
        end
    end

    return rows
end

-- Average index of the gear this character is wearing, clamped to 0..100.
function GQ.Data:GearScoreBarAverage()
    local rows = self:GearScoreWornRows()
    local count = #rows
    if count == 0 then
        return 0
    end
    local sum = 0
    for i = 1, count do
        local index = rows[i].index or 0
        if index < 0 then
            index = 0
        end
        sum = sum + index
    end
    local avg = sum / count
    if avg < 0 then
        return 0
    end
    if avg > 100 then
        return 100
    end
    return avg
end

-- The hunt rank and the white 0-100 number use this score. A one-hander that
-- is worn with an off hand includes that off hand. A two-hander stays itself.
-- A later level band does not change the number.
function GQ.Data:DisplayedWeaponScore(entry)
    if entry and self.EntryIsDamagingWeapon and self:EntryIsDamagingWeapon(entry)
        and GQ.Log and GQ.Log.WeaponCompareScore then
        return GQ.Log:WeaponCompareScore(entry)
    end
    return entry and entry.pipelineScore
end

-- The page place is a label. The 0-100 index stays the scored list, including
-- while Only Guide Gear is showing only that page.
function GQ.Data:GuideList(slotName)
    if self._guideListBusy or not (GQ.Log and GQ.Log.GetSlotRankList) or not slotName then
        return nil
    end
    local slot = slotName
    if self.NormalizeSlotName then
        slot = self:NormalizeSlotName(slotName) or slotName
    end
    if slot == "OffHand" then
        slot = "SecondaryHand"
    end
    self._guideListBusy = true
    local list = GQ.Log:GetSlotRankList(slot)
    self._guideListBusy = nil
    if not list or #list == 0 then
        return nil
    end
    for i = 1, #list do
        if list[i].origin ~= "guide" then
            return nil
        end
    end
    return list
end

function GQ.Data:GuideRankIndex(entry)
    -- Page place must not become the 0-100 score. First on the Wowhead page
    -- is not rank 1 of this slot unless the scorer put it there.
    return nil
end

function GQ.Data:WornGuideBaseline(entry)
    if not entry then
        return nil
    end
    local slot = entry.slot
    if self.NormalizeSlotName then
        slot = self:NormalizeSlotName(slot) or slot
    end
    local list = self:GuideList(slot)
    if not list then
        return nil
    end
    local slots = self:GetInventorySlots(slot) or {}
    local filled = 0
    local worst
    for i = 1, #slots do
        local itemId = self:EquippedItemId(slots[i])
        if itemId then
            filled = filled + 1
            local index = 0
            for j = 1, #list do
                if list[j].itemId == itemId then
                    index = self:GuideRankIndex(list[j]) or 0
                    break
                end
            end
            if not worst or index < worst then
                worst = index
            end
        end
    end
    if filled == 0 or (#slots > 1 and filled < #slots) then
        return nil
    end
    return worst or 0
end

function GQ.Data:GearScoreIndex(score, minScore, maxScore)
    if type(score) ~= "number" then
        return nil
    end
    if type(minScore) ~= "number" or type(maxScore) ~= "number" or maxScore <= minScore then
        return 100
    end
    local index = ((score - minScore) / (maxScore - minScore)) * 100
    if index > 100 then
        index = 100
    elseif index < 0 then
        index = 0
    end
    return math.floor(index + 0.5)
end

function GQ.Data:EquippedItemId(invSlot)
    if not invSlot or not GetInventoryItemLink then
        return nil
    end
    local link = GetInventoryItemLink("player", invSlot)
    if not link then
        return nil
    end
    return tonumber(string.match(link, "item:(%d+)"))
end

function GQ.Data:ShownPipelineScore(itemId, slotName)
    if not itemId or not slotName then
        return nil
    end
    local best
    local function consider(entry)
        if entry and entry.itemId == itemId and type(entry.pipelineScore) == "number"
            and self:EntryMatchesPlayerBand(entry) then
            if not best or entry.pipelineScore > best then
                best = entry.pipelineScore
            end
        end
    end
    for _, entry in ipairs(self:GetCandidatesForSlot(slotName) or {}) do
        consider(entry)
    end
    return best
end

function GQ.Data:GearScoreEquipKey(slotName)
    local slots = slotName and self:GetInventorySlots(slotName) or {}
    local parts = {}
    for i = 1, #slots do
        local link = GetInventoryItemLink and GetInventoryItemLink("player", slots[i])
        parts[i] = link or tostring(self:EquippedItemId(slots[i]) or 0)
    end
    return table.concat(parts, ",")
end

-- The hunt row for a random suffix is the top of the range. Infiltrator
-- Bracers of Agility are stored as +7, and the +6 she is wearing is a
-- worse piece. The arrow uses the roll on the link.
function GQ.Data:WornRollScore(itemId, slotName, itemLink)
    -- The worn piece is compared to the jackpot the hunt shows for this
    -- exact suffix. A lower number in that range is not the piece on the
    -- list, and a different "of" is a different enchant.
    if itemLink and self.EntryForItemLink then
        local entry = self:EntryForItemLink(itemLink)
        if entry and entry.suffix and entry.suffix ~= ""
            and self:EntrySuffixMatchesLink(entry, itemLink)
            and type(entry.pipelineScore) == "number" then
            return entry.pipelineScore
        end
        if entry and (not entry.suffix or entry.suffix == "")
            and type(entry.pipelineScore) == "number" then
            return entry.pipelineScore
        end
    end
    local stored = self:EquippedPipelineScore(itemId, slotName)
    if itemLink and self.ItemLinkFullName then
        local fullName = self:ItemLinkFullName(itemLink)
        if fullName and string.find(fullName, " of ", 1, true) then
            if GQ.Compare and GQ.Compare.ScoreItemLinkStats then
                local actual = GQ.Compare:ScoreItemLinkStats(itemLink, slotName)
                if type(actual) == "number" and actual > 0 then
                    return actual
                end
            end
            return nil
        end
    end
    return stored
end

-- The row of this item on the list in front of the player. Another spec's
-- row of the same item is a different score, and using it as the worn piece
-- makes that piece the 100 mark on a list where it is not rank 1.
function GQ.Data:WornListScore(itemId, slotName)
    if not itemId then
        return nil
    end
    local slot = slotName and self:NormalizeSlotName(slotName)
    local matched
    local matchedScore
    for _, entry in ipairs(self:GetEntriesByItemId(itemId) or {}) do
        if type(entry.pipelineScore) == "number"
            and self:EntryMatchesPlayerBand(entry)
            and (not slot or self:NormalizeSlotName(entry.slot) == slot) then
            if not matchedScore or entry.pipelineScore > matchedScore then
                matched = entry
                matchedScore = entry.pipelineScore
            end
        end
    end
    if matched then
        local shown = self:DisplayedWeaponScore(matched)
        if type(shown) == "number" and shown > 0 then
            return shown
        end
    end
    return self:EquippedPipelineScore(itemId, slotName)
end

function GQ.Data:GearScoreContext(slotName, handKind)
    local dataSlot = slotName == "WeaponPair" and "MainHand" or slotName
    local band = self:GetActiveBandCacheKey()
    local cacheKey = band .. ":" .. tostring(slotName) .. ":" .. tostring(handKind) .. ":" .. self:GearScoreEquipKey(dataSlot)
    local cache = self._gearScoreCache
    if cache and cache[cacheKey] ~= nil then
        return cache[cacheKey] or nil
    end
    local scores = {}
    local bestList
    local function push(score, fromList)
        if type(score) ~= "number" then
            return
        end
        scores[#scores + 1] = score
        if fromList and (not bestList or score > bestList) then
            bestList = score
        end
    end

    if GQ.Log and GQ.Log.GetSlotRankList and slotName then
        for _, entry in ipairs(GQ.Log:GetSlotRankList(slotName, handKind, true) or {}) do
            -- Shields stay in the off-hand slot. A shield score is several
            -- times a weapon score, and putting it on this scale turned the
            -- rank #1 weapon into a 9.
            if not (handKind == "both" and self.EntryIsDamagingWeapon and not self:EntryIsDamagingWeapon(entry)) then
                local listed = entry.pipelineScore
                if handKind == "both" then
                    listed = self:DisplayedWeaponScore(entry)
                end
                push(listed, true)
            end
        end
    end

    local equippedIds = {}
    local worn = {}
    local wornOff
    local empty = false
    local unscoredWorn = {}
    local slots = dataSlot and self:GetInventorySlots(dataSlot) or {}
    for i = 1, #slots do
        local invSlot = slots[i]
        local itemId = self:EquippedItemId(invSlot)
        if not itemId then
            empty = true
        else
            equippedIds[itemId] = true
            local wornLink = GetInventoryItemLink and GetInventoryItemLink("player", invSlot)
            local score = self:WornRollScore(itemId, dataSlot, wornLink)
            if handKind == "both" then
                local shown = self:WornListScore(itemId, dataSlot)
                if type(shown) == "number" then
                    score = shown
                end
            end
            if score then
                worn[#worn + 1] = score
                push(score)
            else
                local link = GetInventoryItemLink and GetInventoryItemLink("player", invSlot)
                if link then
                    unscoredWorn[#unscoredWorn + 1] = { link = link, slot = dataSlot }
                end
            end
        end
    end

    -- The merged weapon list compares each hand to the piece worn there.
    if handKind == "both" then
        for _, invSlot in ipairs(self:GetInventorySlots("SecondaryHand") or {}) do
            local offId = self:EquippedItemId(invSlot)
            if offId then
                equippedIds[offId] = true
                local offIsWeapon = false
                for _, entry in ipairs(self:GetEntriesByItemId(offId) or {}) do
                    if self.EntryIsDamagingWeapon and self:EntryIsDamagingWeapon(entry) then
                        offIsWeapon = true
                        break
                    end
                end
                local offScore = offIsWeapon and self:WornListScore(offId, "SecondaryHand")
                if offScore then
                    wornOff = offScore
                    push(offScore)
                end
            end
        end
    end

    if #scores == 0 then
        self._gearScoreCache = self._gearScoreCache or {}
        self._gearScoreCache[cacheKey] = false
        return nil
    end
    local minScore, maxScore = scores[1], scores[1]
    for i = 2, #scores do
        if scores[i] < minScore then
            minScore = scores[i]
        end
        if scores[i] > maxScore then
            maxScore = scores[i]
        end
    end

    local baselineScore
    -- A free finger or trinket slot is a fill, not a replacement.
    if #slots > 1 then
        if not empty and #worn > 0 then
            baselineScore = worn[1]
            for i = 2, #worn do
                if worn[i] < baselineScore then
                    baselineScore = worn[i]
                end
            end
        end
    elseif #worn > 0 then
        baselineScore = worn[1]
    end
    local baseline
    if baselineScore ~= nil then
        baseline = self:GearScoreIndex(baselineScore, minScore, maxScore)
    end
    local handBaseline
    if handKind == "both" then
        handBaseline = {}
        if baseline ~= nil then
            handBaseline.MainHand = baseline
        end
        if wornOff ~= nil then
            handBaseline.SecondaryHand = self:GearScoreIndex(wornOff, minScore, maxScore)
        end
    end
    local ctx = {
        minScore = minScore,
        maxScore = maxScore,
        baseline = baseline,
        baselineScore = baselineScore,
        handBaseline = handBaseline,
        equippedIds = equippedIds,
        bestListScore = bestList,
        lines = {},
        empty = empty,
        unscoredWorn = unscoredWorn,
    }
    self._gearScoreCache = self._gearScoreCache or {}
    self._gearScoreCache[cacheKey] = ctx
    return ctx
end

function GQ.Data:EquippedPipelineScore(itemId, slotName)
    local current = self:ShownPipelineScore(itemId, slotName)
    if current then
        return current
    end
    slotName = self:NormalizeSlotName(slotName)
    local spec = GQ.GetEffectiveSpec and GQ:GetEffectiveSpec()
    local faction = GQ.GetEffectiveFaction and GQ:GetEffectiveFaction()
    local level = GQ.GetEffectiveLevel and GQ:GetEffectiveLevel() or 1
    local below, belowEnd, above, aboveStart
    for _, entry in ipairs(self:GetEntriesByItemId(itemId)) do
        if type(entry.pipelineScore) == "number"
            and self:NormalizeSlotName(entry.slot) == slotName
            and (not spec or not entry.specs or entry.specs[spec])
            and (not faction or not entry.factions or entry.factions[faction]) then
            local lo = entry.minLevel or 0
            local hi = entry.maxLevel or lo
            if hi <= level then
                if not belowEnd or hi > belowEnd then
                    below = entry.pipelineScore
                    belowEnd = hi
                end
            elseif not aboveStart or lo < aboveStart then
                above = entry.pipelineScore
                aboveStart = lo
            end
        end
    end
    return below or above
end

-- A worn piece that is not on the hunt list has no pipeline score. Scale the
-- candidate's score by the stat ratio so the slot is not treated as empty.
-- The worn roll is the exact item link. A zero score is not cached: the
-- item is not loaded yet, and the next call tries again.
function GQ.Data:EstimateUnscoredBaseline(entry, ctx, slotName)
    if not entry or type(entry.pipelineScore) ~= "number" or not ctx or ctx.empty or ctx.baselineScore ~= nil then
        return nil
    end
    local links = ctx.unscoredWorn
    if not links or #links == 0 or not GQ.Compare or not GQ.Compare.ScoreItemLinkStats then
        return nil
    end
    local wornScore = ctx.unscoredStat
    if wornScore == nil then
        local weakest
        for i = 1, #links do
            local row = links[i]
            local score = GQ.Compare:ScoreItemLinkStats(row.link, row.slot)
            if not score or score <= 0 then
                return nil
            end
            if not weakest or score < weakest then
                weakest = score
            end
        end
        wornScore = weakest
        ctx.unscoredStat = wornScore
    end
    local itemId = entry.itemId
    if not itemId then
        return nil
    end
    if GQ.Equip and GQ.Equip.IsItemDataCached and not GQ.Equip:IsItemDataCached(itemId) then
        if GQ.Equip.PrimeItem then
            GQ.Equip:PrimeItem(itemId)
        end
        return nil
    end
    local link = GetItemInfo and select(2, GetItemInfo(itemId))
    if not link then
        return nil
    end
    local candSlot = slotName == "WeaponPair" and "MainHand" or slotName
    if entry.slot and self.NormalizeSlotName then
        local entrySlot = self:NormalizeSlotName(entry.slot)
        if entrySlot == "MainHand" or entrySlot == "SecondaryHand" or entrySlot == "Ranged" then
            candSlot = entrySlot
        end
    end
    ctx.candStat = ctx.candStat or {}
    local candScore = ctx.candStat[itemId]
    if candScore == nil then
        candScore = GQ.Compare:ScoreItemLinkStats(link, candSlot)
        if not candScore or candScore <= 0 then
            return nil
        end
        ctx.candStat[itemId] = candScore
    end
    return entry.pipelineScore * (wornScore / candScore)
end

-- How much of an upgrade this piece is versus what is worn in the slot.
-- The number is raw pipeline score, the same currency in every slot, so a
-- weapon upgrade can beat filling an empty shoulder. An empty slot's gain
-- is the piece's own score. It is not the index jump from nothing to +100.
-- Already wearing it is 0.
function GQ.Data:GearScoreUpgradeDelta(entry, slotName, handKind)
    if not entry or type(entry.pipelineScore) ~= "number" then
        return nil
    end
    local ctx = self:GearScoreContext(slotName, handKind)
    if not ctx then
        return nil
    end
    if entry.itemId and ctx.equippedIds and ctx.equippedIds[entry.itemId] then
        if not entry.suffix or entry.suffix == "" then
            return 0
        end
        local dataSlot = slotName == "WeaponPair" and "MainHand" or slotName
        local wearingRoll = false
        if GetInventoryItemLink then
            for _, invSlot in ipairs(self:GetInventorySlots(dataSlot) or {}) do
                local link = GetInventoryItemLink("player", invSlot)
                if link and self:ItemLinkToId(link) == entry.itemId
                    and self:EntrySuffixMatchesLink(entry, link) then
                    wearingRoll = true
                    break
                end
            end
        end
        if wearingRoll then
            return 0
        end
    end
    local loadoutDelta, loadoutWorn = self:WeaponLoadoutPipelineDelta(entry)
    if loadoutWorn and type(loadoutDelta) == "number" then
        return loadoutDelta, true
    end
    if ctx.baselineScore ~= nil then
        return entry.pipelineScore - ctx.baselineScore, true
    end
    if not ctx.empty then
        local estimate = self:EstimateUnscoredBaseline(entry, ctx, slotName)
        if estimate then
            return entry.pipelineScore - estimate, true
        end
    end
    return entry.pipelineScore, false
end

function GQ.Data:GearScoreDeltaText(index, baseline)
    if not index or baseline == nil then
        return ""
    end
    local delta = index - baseline
    if delta == 0 then
        return ""
    end
    local addon = GQ.ADDON_NAME or "GearQuestForever"
    local file = delta > 0 and "GQ-ArrowUp.png" or "GQ-ArrowDown.png"
    local arrow = "|TInterface\\AddOns\\" .. addon .. "\\Art\\" .. file .. ":14:14:0:0|t"
    if delta > 0 then
        return string.format("  %s |cff00ff00+%d|r", arrow, delta)
    end
    return string.format("  %s |cffff4040%d|r", arrow, delta)
end

-- The same green or red number the item tooltip prints. Positive beats
-- what is worn. Negative is a downgrade. Nil means the worn piece could
-- not be compared. Zero means the same piece, or a tie.
function GQ.Data:GearScoreArrowDelta(entry, ctx)
    if not ctx or not entry or type(entry.pipelineScore) ~= "number" then
        return nil
    end
    if entry.itemId and ctx.equippedIds and ctx.equippedIds[entry.itemId] then
        if not entry.suffix or entry.suffix == "" then
            return 0
        end
    end
    local indexScore = entry.pipelineScore
    if self.EntryIsDamagingWeapon and self:EntryIsDamagingWeapon(entry) then
        local shown = self:DisplayedWeaponScore(entry)
        if type(shown) == "number" then
            indexScore = shown
        end
    end
    local index = self:GearScoreIndex(indexScore, ctx.minScore, ctx.maxScore)
    if not index then
        return nil
    end
    local baseline = ctx.baseline
    if ctx.handBaseline then
        local slot = entry.slot
        if self.NormalizeSlotName then
            slot = self:NormalizeSlotName(slot) or slot
        end
        if slot == "OffHand" then
            slot = "SecondaryHand"
        end
        baseline = ctx.handBaseline[slot]
    end
    if baseline == nil and not ctx.empty then
        local estimate = self:EstimateUnscoredBaseline(entry, ctx, entry.slot)
        if estimate then
            baseline = self:GearScoreIndex(estimate, ctx.minScore, ctx.maxScore)
        end
    end
    -- The white index stays this piece's place among weapons. A one-hander
    -- worn against a one-hander keeps the off-hand, so that arrow is the gap
    -- between the two white numbers. A two-hander replaces the off-hand too,
    -- shield included, and that arrow uses the loadout scale below. The same
    -- split runs the other way when a two-hander is what you are wearing. The
    -- shield is not the 100 mark on the white number.
    local loadoutDelta, loadoutWorn = self:WeaponLoadoutPipelineDelta(entry)
    -- A two-hander replaces the off-hand as well, shield included. The worn
    -- pair is part of the scale, so an off-hand that outscores the current
    -- band does not turn a small gap into a huge red number.
    local loadoutBest = loadoutWorn and self:BestWeaponLoadoutScore() or 0
    local wornLoadout = 0
    if loadoutWorn then
        local mainScore, offScore, mainIsTwo = self:WornWeaponHands()
        if type(mainScore) == "number" then
            wornLoadout = mainIsTwo and mainScore or (mainScore + (offScore or 0))
        end
    end
    local loadoutTop = loadoutBest
    if wornLoadout > loadoutTop then
        loadoutTop = wornLoadout
    end
    local loadoutSpan = (loadoutTop > 0) and loadoutTop
        or ((ctx.maxScore and ctx.minScore and ctx.maxScore > ctx.minScore) and (ctx.maxScore - ctx.minScore))
    if loadoutWorn and type(loadoutDelta) == "number" and loadoutSpan then
        local indexDelta = loadoutDelta / loadoutSpan * 100
        if indexDelta > 0 then
            indexDelta = math.floor(indexDelta + 0.5)
        elseif indexDelta < 0 then
            indexDelta = -math.floor(-indexDelta + 0.5)
        else
            indexDelta = 0
        end
        if indexDelta == 0 and loadoutDelta > 0 then
            indexDelta = 1
        elseif indexDelta == 0 and loadoutDelta < 0 then
            indexDelta = -1
        end
        return indexDelta
    end
    if baseline == nil then
        return nil
    end
    return index - baseline
end

function GQ.Data:GearScoreTrail(entry, ctx)
    if not ctx or not entry or type(entry.pipelineScore) ~= "number" then
        return ""
    end
    local indexScore = entry.pipelineScore
    if self.EntryIsDamagingWeapon and self:EntryIsDamagingWeapon(entry) then
        local shown = self:DisplayedWeaponScore(entry)
        if type(shown) == "number" then
            indexScore = shown
        end
    end
    local index = self:GearScoreIndex(indexScore, ctx.minScore, ctx.maxScore)
    if not index then
        return ""
    end
    local delta = ""
    if not (entry.itemId and ctx.equippedIds and ctx.equippedIds[entry.itemId]) then
        local arrow = self:GearScoreArrowDelta(entry, ctx)
        if arrow and arrow ~= 0 then
            delta = self:GearScoreDeltaText(arrow, 0)
        end
    end
    return string.format("|cffffffff%d|r%s", index, delta)
end

function GQ.Data:GearScoreTooltipLine(entry)
    if not entry then
        return nil
    end
    -- The 0-100 score stays off while simulating. The rank is the simulated
    -- level, and the line says so.
    local simulating = not GQ._tooltipsPanelPreview and GQ.IsPreviewEnabled and GQ:IsPreviewEnabled()
    local slotName, handKind
    if GQ.Log and GQ.Log.RankListContext then
        slotName, handKind = GQ.Log:RankListContext(entry)
    else
        slotName = self:NormalizeSlotName(entry.slot)
    end
    local ctx = self:GearScoreContext(slotName, handKind)
    local lineKey = entry.id or entry.itemId
    if simulating and lineKey then
        lineKey = tostring(lineKey) .. ":sim"
    end
    if ctx and ctx.lines and lineKey and ctx.lines[lineKey] ~= nil then
        local cached = ctx.lines[lineKey]
        if cached == false then
            return nil
        end
        return cached.line, cached.note
    end
    local visibleRank = GQ.Log and GQ.Log.VisibleSlotRank and GQ.Log:VisibleSlotRank(entry)
    local level = GQ.GetEffectiveLevel and GQ:GetEffectiveLevel() or 1
    local inBand = level >= (entry.minLevel or 1) and level <= (entry.maxLevel or level)
    local rankText
    if visibleRank then
        rankText = string.format(L["Rank #%d for your level"], visibleRank)
    elseif inBand and entry.curatedRank then
        rankText = string.format(L["Rank #%d for your level"], entry.curatedRank)
    else
        rankText = nil
    end
    local specName
    if GQ.Spec and GQ.GetEffectiveClass and GQ.GetEffectiveSpec then
        local classFile = GQ:GetEffectiveClass()
        local spec = GQ:GetEffectiveSpec()
        if classFile and GQ.Spec.GetOptions then
            for _, opt in ipairs(GQ.Spec:GetOptions(classFile) or {}) do
                if opt.id == spec then
                    specName = L[opt.label] or opt.label
                    break
                end
            end
        end
    end
    if rankText and specName and specName ~= "" then
        rankText = string.format(L["%s (your selected spec): %s"], specName, rankText)
    end
    if rankText and GQ.Log and GQ.Log.OffHandPairNote then
        local pairNote = GQ.Log:OffHandPairNote(entry)
        if pairNote then
            rankText = rankText .. " " .. pairNote
        end
    end
    if simulating and rankText then
        rankText = rankText .. " " .. L["(Simulated)"]
    end
    local trail = (not simulating and ctx) and self:GearScoreTrail(entry, ctx) or ""
    local note
    if entry.setPiece and entry.curatedRank == 1 and ctx and ctx.bestListScore
        and type(entry.pipelineScore) == "number"
        and entry.pipelineScore < ctx.bestListScore - 0.01 then
        note = "|cffd9bf73Rank 1 when you wear multiple pieces of this set.|r"
    end
    if simulating and rankText and not note then
        note = L["|cffb0b0b0Turn off simulation mode to see your GearQuest Score for this item|r"]
    end
    local line
    if not rankText then
        line = simulating and L["|cffb0b0b0Turn off simulation mode to see your GearQuest Score for this item|r"] or nil
    elseif trail == "" then
        line = "|cffffd100" .. rankText .. "|r"
    else
        line = "|cffffd100" .. rankText .. "|r  " .. trail
    end
    if ctx and ctx.lines and lineKey then
        ctx.lines[lineKey] = line and { line = line, note = note } or false
    end
    return line, note
end

function GQ.Data:GearScoreTooltipEnabled()
    local settings = GearQuestForeverDB and GearQuestForeverDB.settings
    if settings and settings.showGearScore == false then
        return false
    end
    return true
end

function GQ.Data:OtherSpecRanksEnabled()
    local settings = GearQuestForeverDB and GearQuestForeverDB.settings
    return not (settings and settings.showOtherSpecRanks == false)
end

-- Simulation still gets these lines. A rank does not depend on worn gear.
function GQ.Data:AppendOtherSpecRanks(tooltip, link, entry)
    if not (link or entry) or not (GQ.Log and GQ.Log.OtherSpecRankLines) then
        return
    end
    -- The spec on screen stays, including "Enhancement: Not ranked for your
    -- level". The Tooltips page hides the specs that are not selected.
    local currentLine = GQ.Log.CurrentSpecRankLine and GQ.Log:CurrentSpecRankLine(link, entry)
    local lines
    if self:OtherSpecRanksEnabled() then
        local ok, result = pcall(GQ.Log.OtherSpecRankLines, GQ.Log, link, entry)
        if ok then
            lines = result
        end
    end
    if not currentLine and (not lines or #lines == 0) then
        return
    end
    if not tooltip.gqScoreLineAdded then
        tooltip.gqScoreLineAdded = true
        tooltip:AddLine(" ")
    end
    if not tooltip.gqGearQuestHeader then
        tooltip.gqGearQuestHeader = true
        tooltip:AddLine("|cffffd100" .. L["GearQuest"] .. "|r")
    end
    if currentLine then
        tooltip:AddLine(currentLine, 1, 1, 1)
    end
    if lines then
        for i = 1, #lines do
            tooltip:AddLine("|cffd9bf73" .. lines[i] .. "|r", 1, 1, 1)
        end
    end
end

-- Hunt, Lookup, and rank-list hovers skip the item hook, so they add these here.
-- A random green shows the base piece, so its link has no suffix. The hunt
-- entry names the suffix the other specs are matched on.
function GQ.Data:AppendOtherSpecRanksForEntry(tooltip, entry)
    if not tooltip or not entry then
        return
    end
    local link
    if tooltip.GetItem then
        local _, shown = tooltip:GetItem()
        link = shown
    end
    if not link and self.GetEntryItemHyperlink then
        link = self:GetEntryItemHyperlink(entry)
    end
    self:AppendOtherSpecRanks(tooltip, link, entry)
end

function GQ.Data:AppendGearScoreLine(tooltip, entry)
    if not tooltip or not tooltip.AddLine or not entry or tooltip.gqScoreLineAdded then
        return
    end
    local showScore = self:GearScoreTooltipEnabled()
    local line, note
    if showScore then
        line, note = self:GearScoreTooltipLine(entry)
    end
    local enchant = GQ.Enchant and GQ.Enchant.Text and not tooltip.gqEnchantAdded and GQ.Enchant:Text(nil, entry)
    if not line and not enchant then
        return
    end
    tooltip.gqScoreLineAdded = true
    tooltip:AddLine(" ")
    if not tooltip.gqGearQuestHeader then
        tooltip.gqGearQuestHeader = true
        tooltip:AddLine("|cffffd100" .. L["GearQuest"] .. "|r")
    end
    if enchant then
        tooltip.gqEnchantAdded = true
        GQ.Enchant:AddLines(tooltip, enchant)
    end
    if line then
        tooltip:AddLine(line, 1, 1, 1)
        if note then
            tooltip:AddLine(note, 1, 1, 1)
        end
    end
end

function GQ.Data:EntryForItemLink(link)
    local itemId = self:ItemLinkToId(link)
    if not itemId then
        return nil
    end
    local band = self:GetActiveBandCacheKey()
    local bucket = self._linkEntryCache
    if not bucket or bucket.band ~= band then
        bucket = { band = band }
        self._linkEntryCache = bucket
    end
    local suffixId = self:SuffixIdFromLink(link) or 0
    local fullName = self:ItemLinkFullName(link)
    local cacheKey = itemId .. ":" .. suffixId .. ":" .. (fullName and fullName:lower() or "")
    local hit = bucket[cacheKey]
    if hit ~= nil then
        return hit or nil
    end
    local function prefer(current, entry)
        if not current then
            return entry
        end
        local rankA = current.curatedRank or 99
        local rankB = entry.curatedRank or 99
        if rankA ~= rankB then
            if rankB < rankA then
                return entry
            end
            return current
        end
        if (entry.pipelineScore or 0) > (current.pipelineScore or 0) then
            return entry
        end
        return current
    end
    local level = GQ.GetEffectiveLevel and GQ:GetEffectiveLevel() or 1
    local function inStrictBand(entry)
        return level >= (entry.minLevel or 1) and level <= (entry.maxLevel or level)
    end
    local suffixRows, rows = {}, {}
    for _, entry in ipairs(self:GetEntriesByItemId(itemId)) do
        -- The five-level grace keeps a hunt on the list a little past its band.
        -- The tooltip uses the band that contains this level. A grace-only row
        -- used to match, then print nothing under the enchant.
        if type(entry.pipelineScore) == "number" and inStrictBand(entry) and self:EntryMatchesPlayerBand(entry) then
            if entry.suffix and entry.suffix ~= "" then
                if self:EntrySuffixMatchesLink(entry, link) then
                    suffixRows[#suffixRows + 1] = entry
                end
            else
                rows[#rows + 1] = entry
            end
        end
    end
    local pool = #suffixRows > 0 and suffixRows or rows
    local active = self:FilterToActiveBand(pool)
    if active and #active > 0 then
        pool = active
    end
    local best
    for i = 1, #pool do
        best = prefer(best, pool[i])
    end
    bucket[cacheKey] = best or false
    return best
end

function GQ.Data:TooltipItemLink(tooltip)
    if not tooltip then
        return nil
    end
    if tooltip.GetItem then
        local _, link = tooltip:GetItem()
        if type(link) == "string" and link ~= "" then
            return link
        end
    end
    if TooltipUtil and TooltipUtil.GetDisplayedItem then
        local ok, link = pcall(TooltipUtil.GetDisplayedItem, tooltip)
        if ok and type(link) == "string" and link ~= "" then
            return link
        end
    end
    if tooltip.GetTooltipData then
        local ok, data = pcall(tooltip.GetTooltipData, tooltip)
        if ok and type(data) == "table" then
            if type(data.hyperlink) == "string" and data.hyperlink ~= "" then
                return data.hyperlink
            end
            if data.guid and C_Item and C_Item.GetItemLinkByGUID then
                local okGuid, byGuid = pcall(C_Item.GetItemLinkByGUID, data.guid)
                if okGuid and type(byGuid) == "string" and byGuid ~= "" then
                    return byGuid
                end
            end
            local id = tonumber(data.id)
            if id and id > 0 then
                return "item:" .. id
            end
            local first = data.lines and data.lines[1]
            local named = first and (first.leftText or (first.args and first.args[2]))
            local worn = self:WornLinkForItemName(named)
            if worn then
                return worn
            end
        end
    end
    local frameName = tooltip.GetName and tooltip:GetName()
    local line = frameName and _G[frameName .. "TextLeft1"]
    local shown = line and line.GetText and line:GetText()
    return self:WornLinkForItemName(shown)
end

function GQ.Data:LinkFromTooltipData(data)
    if type(data) ~= "table" then
        return nil
    end
    if type(data.hyperlink) == "string" and data.hyperlink ~= "" then
        return data.hyperlink
    end
    if data.guid and C_Item and C_Item.GetItemLinkByGUID then
        local ok, link = pcall(C_Item.GetItemLinkByGUID, data.guid)
        if ok and type(link) == "string" and link ~= "" then
            return link
        end
    end
    local id = tonumber(data.id)
    if id and id > 0 then
        return "item:" .. id
    end
    return nil
end

function GQ.Data:WornLinkForItemName(text)
    text = GQ.PublicText and GQ.PublicText(text) or nil
    if not text or not GetInventoryItemLink then
        return nil
    end
    local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local bracket = plain:match("%[(.-)%]")
    if bracket then
        plain = bracket
    end
    if plain == "" then
        return nil
    end
    for slot = 1, 19 do
        local link = GetInventoryItemLink("player", slot)
        local worn = link and link:match("%[(.-)%]")
        if worn and worn == plain then
            return link
        end
    end
    return nil
end

function GQ.Data:IsShoppingTooltip(tooltip)
    if not tooltip then
        return false
    end
    if tooltip == _G.ShoppingTooltip1 or tooltip == _G.ShoppingTooltip2 then
        return true
    end
    local tips = GameTooltip and GameTooltip.shoppingTooltips
    if type(tips) == "table" then
        for i = 1, #tips do
            if tips[i] == tooltip then
                return true
            end
        end
    end
    local frameName = tooltip.GetName and tooltip:GetName()
    if type(frameName) == "string" and frameName:find("ShoppingTooltip", 1, true) then
        return true
    end
    return false
end

function GQ.Data:TooltipShowsGearQuest(tooltip)
    local name = tooltip and tooltip.GetName and tooltip:GetName()
    if not name or not tooltip.NumLines then
        return false
    end
    -- AutoBiographer and other addons taint the equipped compare tooltip.
    -- A secret line still reports as a string, and calling :find on it throws.
    name = GQ.PublicText and GQ.PublicText(name) or nil
    if not name then
        return false
    end
    local okCount, count = pcall(tooltip.NumLines, tooltip)
    if not okCount or type(count) ~= "number" or count < 1 then
        return false
    end
    local needle = L["GearQuest"] or "GearQuest"
    for i = count, 1, -1 do
        local line = _G[name .. "TextLeft" .. i]
        local raw = line and line.GetText and line:GetText()
        local text = GQ.PublicText and GQ.PublicText(raw) or nil
        if text and text:find(needle, 1, true) then
            return true
        end
    end
    return false
end

function GQ.Data:AddGearScoreToItemTooltip(tooltip, explicitLink)
    if not tooltip or tooltip.gqSkipScoreHook or tooltip.gqScoreLineAdded or tooltip.gqScoreBusy then
        return
    end
    local link = (type(explicitLink) == "string" and explicitLink ~= "") and explicitLink or self:TooltipItemLink(tooltip)
    if not link or link == "" then
        return
    end
    local scoreOn = self:GearScoreTooltipEnabled()
    if not scoreOn then
        if GQ.Enchant and GQ.Enchant.Text and not tooltip.gqEnchantAdded then
            local enchant = GQ.Enchant:Text(link, nil)
            if enchant then
                tooltip.gqScoreLineAdded = true
                tooltip.gqEnchantAdded = true
                tooltip:AddLine(" ")
                GQ.Enchant:AddLines(tooltip, enchant)
            end
        end
        self:AppendOtherSpecRanks(tooltip, link)
        return
    end
    tooltip.gqScoreBusy = true
    local entry = self:EntryForItemLink(link)
    if not entry then
        local currentLine = GQ.Log and GQ.Log.CurrentSpecRankLine and GQ.Log:CurrentSpecRankLine(link, nil)
        local miss = not currentLine and self:GearScoreMissText(link)
        local enchant = GQ.Enchant and GQ.Enchant.Text and not tooltip.gqEnchantAdded and GQ.Enchant:Text(link, nil)
        if not miss and not enchant then
            self:AppendOtherSpecRanks(tooltip, link)
            tooltip.gqScoreBusy = nil
            return
        end
        tooltip.gqScoreLineAdded = true
        tooltip:AddLine(" ")
        if enchant then
            tooltip.gqEnchantAdded = true
            GQ.Enchant:AddLines(tooltip, enchant)
        end
        if miss then
            tooltip:AddLine(miss, 0.69, 0.69, 0.69)
        end
        self:AppendOtherSpecRanks(tooltip, link)
        tooltip.gqScoreBusy = nil
        return
    end
    self:AppendGearScoreLine(tooltip, entry)
    if not tooltip.gqScoreLineAdded then
        local currentLine = GQ.Log and GQ.Log.CurrentSpecRankLine and GQ.Log:CurrentSpecRankLine(link, entry)
        local miss = not currentLine and self:GearScoreMissText(link)
        local enchant = GQ.Enchant and GQ.Enchant.Text and not tooltip.gqEnchantAdded and GQ.Enchant:Text(link, entry)
        if miss or enchant then
            tooltip.gqScoreLineAdded = true
            tooltip:AddLine(" ")
            if enchant then
                tooltip.gqEnchantAdded = true
                GQ.Enchant:AddLines(tooltip, enchant)
            end
            if miss then
                tooltip:AddLine(miss, 0.69, 0.69, 0.69)
            end
        end
    end
    self:AppendOtherSpecRanks(tooltip, link)
    tooltip.gqScoreBusy = nil
end

function GQ.Data:LinkIsGear(link, itemId)
    if itemId and #(self:GetEntriesByItemId(itemId) or {}) > 0 then
        return true
    end
    if itemId and self.UnexpandedRowSpecs and self:UnexpandedRowSpecs(itemId) then
        return true
    end
    -- Instant does not request the tooltip. Food, reagents, and quest items
    -- are not gear, so they get no "no score" line.
    if not GetItemInfoInstant then
        return false
    end
    local _, _, _, equipLoc, _, classID = GetItemInfoInstant(link or itemId)
    if classID ~= 2 and classID ~= 4 then
        return false
    end
    if not equipLoc or equipLoc == ""
        or equipLoc == "INVTYPE_NON_EQUIP"
        or equipLoc == "INVTYPE_NON_EQUIP_IGNORE"
        or equipLoc == "INVTYPE_BAG"
        or equipLoc == "INVTYPE_QUIVER"
        or equipLoc == "INVTYPE_AMMO" then
        return false
    end
    return true
end

function GQ.Data:GearScoreMissText(link)
    local itemId = self:ItemLinkToId(link)
    if not itemId or not self:LinkIsGear(link, itemId) then
        return nil
    end
    local band = self:GetActiveBandCacheKey()
    local bucket = self._scoreMissCache
    if not bucket or bucket.band ~= band then
        bucket = { band = band }
        self._scoreMissCache = bucket
    end
    local suffixId = self:SuffixIdFromLink(link) or 0
    local fullName = self:ItemLinkFullName(link)
    local settings = GearQuestForeverDB and GearQuestForeverDB.settings
    local showMiss = not settings or settings.showGearScoreMiss ~= false
    local cacheKey = itemId .. ":" .. suffixId .. ":" .. (fullName and fullName:lower() or "")
        .. (showMiss and ":1" or ":0")
    local hit = bucket[cacheKey]
    if hit ~= nil then
        return hit or nil
    end
    local function remember(text)
        bucket[cacheKey] = text or false
        return text
    end
    local rows = self:GetEntriesByItemId(itemId)
    -- Only one faction is expanded. The other faction's rows still count here.
    local hidden = self.UnexpandedRowSpecs and self:UnexpandedRowSpecs(itemId)
    if #rows == 0 and not hidden then
        if not showMiss then
            return remember(nil)
        end
        return remember(L["GearQuest is not scoring this item for your class."])
    end

    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    local spec = GQ.GetEffectiveSpec and GQ:GetEffectiveSpec()
    local faction = GQ.GetEffectiveFaction and GQ:GetEffectiveFaction()
    local level = GQ.GetEffectiveLevel and GQ:GetEffectiveLevel() or 1
    local forClass, forSpec, forSide, forLevel = 0, 0, 0, 0
    local lo, hi
    local suffixNames = {}
    for _, entry in ipairs(rows) do
        if type(entry.pipelineScore) == "number" then
            local classOk = not entry.classes or (classFile and entry.classes[classFile])
            local specOk = not entry.specs or (spec and entry.specs[spec])
            local sideOk = not entry.factions or (faction and entry.factions[faction])
            local levelOk = level >= (entry.minLevel or 1) and level <= (entry.maxLevel or level)
            if classOk then
                forClass = forClass + 1
                if specOk then
                    forSpec = forSpec + 1
                    if sideOk then
                        forSide = forSide + 1
                        local bandLo = entry.minLevel or 1
                        local bandHi = entry.maxLevel or bandLo
                        if not lo or bandLo < lo then
                            lo = bandLo
                        end
                        if not hi or bandHi > hi then
                            hi = bandHi
                        end
                        if levelOk then
                            forLevel = forLevel + 1
                            if entry.suffix and entry.suffix ~= "" then
                                local label = self.GetEntryDisplayName and self:GetEntryDisplayName(entry)
                                suffixNames[label or entry.suffix] = true
                            end
                        end
                    end
                end
            end
        end
    end
    local hiddenSpecs = hidden and classFile and hidden[string.upper(classFile)]
    if hiddenSpecs then
        forClass = forClass + 1
        if hiddenSpecs._any or (spec and hiddenSpecs[spec]) then
            forSpec = forSpec + 1
        end
    end

    if forClass == 0 then
        return remember(L["Not ranked for your class."])
    end
    if forSpec == 0 then
        local specName = spec
        if GQ.Spec and GQ.Spec.GetOptions and classFile then
            for _, opt in ipairs(GQ.Spec:GetOptions(classFile) or {}) do
                if opt.id == spec then
                    specName = opt.label
                    break
                end
            end
        end
        return remember(string.format(L["Not ranked for %s."], specName or L["your current spec"]))
    end
    if forSide == 0 then
        return remember(L["Not ranked for your faction."])
    end
    if forLevel == 0 then
        if lo and hi and lo ~= hi then
            return remember(string.format(L["Not ranked at your level. Ranked from %d to %d."], lo, hi))
        end
        if lo then
            return remember(string.format(L["Not ranked at your level. Ranked at level %d."], lo))
        end
        return remember(L["Not ranked at your level."])
    end

    local names = {}
    for label in pairs(suffixNames) do
        names[#names + 1] = label
    end
    table.sort(names)
    if #names == 1 then
        return remember(string.format(L["Only %s is ranked for your level."], names[1]))
    end
    if #names > 1 then
        return remember(string.format(L["Not this roll. Ranked for your level: %s."], table.concat(names, ", ")))
    end
    return remember(L["Not ranked for your level."])
end

function GQ.Data:CompareSlotLabel(invSlot)
    if invSlot == 11 then
        return L["Ring 1"]
    end
    if invSlot == 12 then
        return L["Ring 2"]
    end
    if invSlot == 13 then
        return L["Trinket 1"]
    end
    if invSlot == 14 then
        return L["Trinket 2"]
    end
    return nil
end

function GQ.Data:MatchEquippedSlot(link, used)
    if not link or link == "" or not GetInventoryItemLink then
        return nil
    end
    used = used or {}
    local wantId = self:ItemLinkToId(link)
    local byId
    for slot = 1, 19 do
        if not used[slot] then
            local worn = GetInventoryItemLink("player", slot)
            if worn and worn ~= "" then
                if worn == link then
                    return slot
                end
                if not byId and wantId and self:ItemLinkToId(worn) == wantId then
                    byId = slot
                end
            end
        end
    end
    return byId
end

-- Bag comparison uses ShoppingTooltip. The worn piece gets the same rank
-- line as a hunt hover, and a ring or trinket says which one is replaced.
function GQ.Data:NoteEquippedCompareTips(rows)
    if not rows or #rows == 0 then
        return
    end
    local function indexOf(row)
        if not row or not row.link or not row.slot then
            return nil
        end
        local slotName
        if row.slot == 11 or row.slot == 12 then
            slotName = "Finger"
        elseif row.slot == 13 or row.slot == 14 then
            slotName = "Trinket"
        end
        if not slotName then
            return nil
        end
        local itemId = self:ItemLinkToId(row.link)
        if not itemId or not self.WornSlotIndex then
            return nil
        end
        local index = self:WornSlotIndex(slotName, itemId, nil, row.link)
        if type(index) ~= "number" or index <= 0 then
            return nil
        end
        return index
    end
    local function weakerSlot(a, b)
        if not a or not b then
            return nil
        end
        local ia, ib = indexOf(a), indexOf(b)
        if not ia or not ib or ia == ib then
            return nil
        end
        if ia < ib then
            return a.slot
        end
        return b.slot
    end
    local ringA, ringB, trinkA, trinkB
    for i = 1, #rows do
        local slot = rows[i].slot
        if slot == 11 or slot == 12 then
            if not ringA then
                ringA = rows[i]
            else
                ringB = rows[i]
            end
        elseif slot == 13 or slot == 14 then
            if not trinkA then
                trinkA = rows[i]
            else
                trinkB = rows[i]
            end
        end
    end
    local weakRing = weakerSlot(ringA, ringB)
    local weakTrinket = weakerSlot(trinkA, trinkB)
    for i = 1, #rows do
        local row = rows[i]
        local tip = row.tip
        if tip then
            local linesBefore = tip.NumLines and tip:NumLines() or 0
            -- The compare tooltip is rebuilt after the item hook. A flag
            -- from that pass would skip the score even though the lines
            -- are gone. Paint again when the GearQuest header is missing.
            if not self:TooltipShowsGearQuest(tip) then
                tip.gqScoreLineAdded = nil
                tip.gqGearQuestHeader = nil
                tip.gqEnchantAdded = nil
                tip.gqScoreBusy = nil
                if self.AddGearScoreToItemTooltip then
                    self:AddGearScoreToItemTooltip(tip, row.link)
                end
            end
            if not tip.gqCompareNoted then
                local label = self:CompareSlotLabel(row.slot)
                local weak = (row.slot == 11 or row.slot == 12) and weakRing
                    or ((row.slot == 13 or row.slot == 14) and weakTrinket or nil)
                local line
                if label and weak and row.slot == weak then
                    line = label .. ". " .. L["This is the weaker one. A new piece replaces it."]
                elseif label and weak then
                    line = label .. ". " .. L["Your other equipped piece."]
                elseif label then
                    line = label .. ". " .. L["Currently equipped"]
                else
                    line = L["Currently equipped"]
                end
                tip:AddLine(line, 1, 0.82, 0)
                tip.gqCompareNoted = true
            end
            -- A second Show rebuilds the comparison tooltip and drops the
            -- lines this pass just added. The item processor paints them
            -- while the tooltip is built, so they stay on screen.
            local modern = TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall
            if not modern and tip.Show and tip.NumLines and tip:NumLines() > linesBefore then
                tip.gqComparePainting = true
                tip:Show()
                tip.gqComparePainting = false
            end
        end
    end
end

function GQ.Data:HookOneShoppingTip(tip)
    if not tip or tip.gqShoppingShowHooked or not tip.HookScript then
        return
    end
    tip.gqShoppingShowHooked = true
    tip:HookScript("OnShow", function(self)
        if self.gqComparePainting then
            return
        end
        GQ.Data:ScheduleEquippedCompareScore()
    end)
    tip:HookScript("OnTooltipCleared", function(self)
        self.gqScoreLineAdded = nil
        self.gqEnchantAdded = nil
        self.gqGearQuestHeader = nil
        self.gqCompareNoted = nil
    end)
end

function GQ.Data:ShownShoppingTips()
    local tips = {}
    local seen = {}
    local function add(tip)
        if not tip or seen[tip] then
            return
        end
        seen[tip] = true
        self:HookOneShoppingTip(tip)
        if tip.IsShown and tip:IsShown() then
            tips[#tips + 1] = tip
        end
    end
    add(_G.ShoppingTooltip1)
    add(_G.ShoppingTooltip2)
    local extra = GameTooltip and GameTooltip.shoppingTooltips
    if type(extra) == "table" then
        for i = 1, #extra do
            add(extra[i])
        end
    end
    return tips
end

function GQ.Data:ShoppingTipIndex(tooltip)
    if tooltip == _G.ShoppingTooltip2 then
        return 2
    end
    local tips = GameTooltip and GameTooltip.shoppingTooltips
    if type(tips) == "table" then
        for i = 1, #tips do
            if tips[i] == tooltip then
                return i
            end
        end
    end
    return 1
end

-- The comparison tooltip does not expose its item. The hovered item does.
-- A bow compares with the ranged slot, so the worn gun is that inventory link.
function GQ.Data:LinkForShoppingTip(tooltip)
    local direct = self:TooltipItemLink(tooltip)
    if direct and direct ~= "" then
        return direct, self:MatchEquippedSlot(direct)
    end
    local hovered
    if GameTooltip and GameTooltip.GetItem then
        local _, link = GameTooltip:GetItem()
        hovered = link
    end
    if not hovered or hovered == "" then
        hovered = self:TooltipItemLink(GameTooltip)
    end
    if not hovered or hovered == "" or not GetItemInfoInstant or not GetInventoryItemLink then
        return nil
    end
    local _, _, _, equipLoc = GetItemInfoInstant(hovered)
    local slots = {
        INVTYPE_HEAD = { 1 },
        INVTYPE_NECK = { 2 },
        INVTYPE_SHOULDER = { 3 },
        INVTYPE_BODY = { 4 },
        INVTYPE_CHEST = { 5 },
        INVTYPE_ROBE = { 5 },
        INVTYPE_WAIST = { 6 },
        INVTYPE_LEGS = { 7 },
        INVTYPE_FEET = { 8 },
        INVTYPE_WRIST = { 9 },
        INVTYPE_HAND = { 10 },
        INVTYPE_FINGER = { 11, 12 },
        INVTYPE_TRINKET = { 13, 14 },
        INVTYPE_CLOAK = { 15 },
        INVTYPE_WEAPON = { 16, 17 },
        INVTYPE_WEAPONMAINHAND = { 16 },
        INVTYPE_2HWEAPON = { 16 },
        INVTYPE_SHIELD = { 17 },
        INVTYPE_WEAPONOFFHAND = { 17 },
        INVTYPE_HOLDABLE = { 17 },
        INVTYPE_RANGED = { 18 },
        INVTYPE_RANGEDRIGHT = { 18 },
        INVTYPE_THROWN = { 18 },
        INVTYPE_RELIC = { 18 },
        INVTYPE_TABARD = { 19 },
    }
    local candidates = equipLoc and slots[equipLoc]
    if not candidates then
        return nil
    end
    local filled = {}
    for i = 1, #candidates do
        local worn = GetInventoryItemLink("player", candidates[i])
        if worn and worn ~= "" then
            filled[#filled + 1] = { link = worn, slot = candidates[i] }
        end
    end
    local row = filled[self:ShoppingTipIndex(tooltip)] or filled[1]
    if not row then
        return nil
    end
    return row.link, row.slot
end

function GQ.Data:AnnotateShoppingCompares()
    local rows = {}
    local used = {}
    local tips = self:ShownShoppingTips()
    for i = 1, #tips do
        local tip = tips[i]
        local link, slot = self:LinkForShoppingTip(tip)
        if link and link ~= "" then
            if not slot then
                slot = self:MatchEquippedSlot(link, used)
            end
            if slot then
                used[slot] = true
            end
            rows[#rows + 1] = { tip = tip, link = link, slot = slot }
        end
    end
    self:NoteEquippedCompareTips(rows)
end

function GQ.Data:ScheduleEquippedCompareScore()
    local function run(again)
        local tips = self:ShownShoppingTips()
        local waiting = false
        for i = 1, #tips do
            if not self:TooltipItemLink(tips[i]) then
                waiting = true
            end
        end
        if #tips > 0 then
            self:AnnotateShoppingCompares()
        end
        if waiting and again and C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                run(false)
            end)
        end
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0, function()
            run(true)
        end)
    else
        run(false)
    end
end

function GQ.Data:HookShoppingCompare()
    if self._shoppingCompareHooked then
        return
    end
    self._shoppingCompareHooked = true
    self:HookOneShoppingTip(_G.ShoppingTooltip1)
    self:HookOneShoppingTip(_G.ShoppingTooltip2)
    local extra = GameTooltip and GameTooltip.shoppingTooltips
    if type(extra) == "table" then
        for i = 1, #extra do
            self:HookOneShoppingTip(extra[i])
        end
    end
    if hooksecurefunc and GameTooltip_ShowCompareItem then
        hooksecurefunc("GameTooltip_ShowCompareItem", function()
            GQ.Data:ScheduleEquippedCompareScore()
        end)
    end
end

function GQ.Data:HookItemScoreTooltips()
    local function hookClear(tip)
        if not tip or tip.gqScoreClearHooked or not tip.HookScript then
            return
        end
        tip.gqScoreClearHooked = true
        tip:HookScript("OnTooltipCleared", function(self)
            self.gqScoreLineAdded = nil
            self.gqEnchantAdded = nil
            self.gqGearQuestHeader = nil
            self.gqCompareNoted = nil
        end)
    end

    local hasProcessor = TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall
        and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item

    -- OnTooltipSetItem runs inside the bag button. That taints the button, and
    -- a right-click sell at a vendor is then blocked. The tooltip processor
    -- adds the score line without that. Showing the tooltip from the hook
    -- redraws it during the click and swallows the sell.
    self:HookShoppingCompare()

    if hasProcessor then
        hookClear(GameTooltip)
        hookClear(ItemRefTooltip)
        if not self._scoreTooltipProcessor then
            self._scoreTooltipProcessor = true
            TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
                -- Forever's compare frame and the character sheet leave
                -- GetItem empty. The post-call data has the id, and sometimes
                -- only a guid. Do not Show() here. The processor sizes the tip.
                local link = GQ.Data:LinkFromTooltipData(data)
                if GQ.Data:IsShoppingTooltip(tooltip) then
                    local slot
                    if not link or link == "" then
                        link, slot = GQ.Data:LinkForShoppingTip(tooltip)
                    end
                    if link and not slot then
                        slot = GQ.Data:MatchEquippedSlot(link)
                    end
                    GQ.Data:NoteEquippedCompareTips({ { tip = tooltip, link = link, slot = slot } })
                    return
                end
                GQ.Data:AddGearScoreToItemTooltip(tooltip, link)
            end)
        end
        return
    end

    local function hook(tip)
        if not tip or tip.gqScoreHooked or not tip.HookScript then
            return
        end
        tip.gqScoreHooked = true
        hookClear(tip)
        pcall(tip.HookScript, tip, "OnTooltipSetItem", function(self)
            if GQ.Data:IsShoppingTooltip(self) then
                return
            end
            GQ.Data:AddGearScoreToItemTooltip(self)
        end)
    end
    hook(GameTooltip)
    hook(ItemRefTooltip)
    if not self._scoreTooltipWatcher and CreateFrame then
        local watcher = CreateFrame("Frame")
        watcher:RegisterEvent("PLAYER_LOGIN")
        watcher:SetScript("OnEvent", function()
            GQ.Data:HookItemScoreTooltips()
        end)
        self._scoreTooltipWatcher = watcher
    end
end

GQ.Data:HookItemScoreTooltips()

function GQ.Data:GetRankableEntriesForSlot(slotName)
    slotName = self:NormalizeSlotName(slotName)
    local merged = {}
    local seen = {}

    local function add(entry)
        if not entry or not entry.id or seen[entry.id] then
            return
        end
        seen[entry.id] = true
        merged[#merged + 1] = entry
    end

    for _, entry in ipairs(self:GetCandidatesForSlot(slotName)) do
        add(entry)
    end

    return merged
end

function GQ.Data:ClearTopUpgradeCache()
    if self._queryCache and self._queryCache.topUpgrades then
        self._queryCache.topUpgrades = {}
    end
end

-- Runs inside one class/level/faction/spec snapshot (GQ:WithContextSnapshot).
function GQ.Data:GetTopUpgradesForSlot(slotName, maxResults, ignoreWeaponFilter)
    return GQ:WithContextSnapshot(self.BuildTopUpgradesForSlot, self, slotName, maxResults, ignoreWeaponFilter)
end

function GQ.Data:BuildTopUpgradesForSlot(slotName, maxResults, ignoreWeaponFilter)
    slotName = self:NormalizeSlotName(slotName)
    maxResults = maxResults or self:GetMaxUpgradesForSlot(slotName)
    self:EnsureQueryCache()

    local guideMode = GQ.Log and GQ.Log.OnlyGuideGearEnabled and GQ.Log:OnlyGuideGearEnabled()
    local cacheKey = self:TopUpgradeCacheKey(slotName, maxResults, ignoreWeaponFilter)
    local cached = self._queryCache.topUpgrades[cacheKey]
    if cached then
        return cached
    end

    if guideMode then
        local guide = {}
        for _, entry in ipairs(self:GetCandidatesForSlot(slotName)) do
            if entry.guidePlace
                and self:EntryFitsPaperDollSlot(entry, slotName, ignoreWeaponFilter)
                and not (GQ.Log and GQ.Log.IsHuntRemoved and GQ.Log:IsHuntRemoved(entry)) then
                guide[#guide + 1] = entry
            end
        end
        if #guide > 0 then
            table.sort(guide, function(a, b)
                local placeA = a.guidePlace or 99
                local placeB = b.guidePlace or 99
                if placeA ~= placeB then
                    return placeA < placeB
                end
                return (a.itemId or 0) < (b.itemId or 0)
            end)
            local results = {}
            local count = math.min(maxResults, #guide)
            for i = 1, count do
                results[i] = guide[i]
            end
            self._queryCache.topUpgrades[cacheKey] = results
            return results
        end
    end

    local removedAny = false
    local mains = {}
    local reserves = {}
    for _, entry in ipairs(self:GetCandidatesForSlot(slotName)) do
        if not self:EntryFitsPaperDollSlot(entry, slotName, ignoreWeaponFilter) then
            -- Main-hand-only weapons stay in the log. The Main Hand slot is the
            -- two-hand list, and they cannot be equipped in the off hand.
        elseif GQ.Log and GQ.Log.IsHuntRemoved and GQ.Log:IsHuntRemoved(entry) then
            removedAny = true
        elseif entry.reserve then
            reserves[#reserves + 1] = entry
        else
            mains[#mains + 1] = entry
        end
    end
    local ranked = GQ.Compare:RankEntries(mains, slotName, maxResults)
    if removedAny and #ranked < maxResults and #reserves > 0 then
        local fill = GQ.Compare:RankEntries(reserves, slotName, maxResults - #ranked)
        for i = 1, #fill do
            ranked[#ranked + 1] = fill[i]
        end
    end
    local results = {}
    for i = 1, #ranked do
        results[i] = ranked[i]
    end
    self._queryCache.topUpgrades[cacheKey] = results
    return results
end

-- Nil when this level, class, and spec have not built the slot yet.
-- Does not build it. Auto-complete on a loot event must not.
function GQ.Data:PeekTopUpgradesForSlot(slotName)
    local cache = self._queryCache
    if not cache or cache.key ~= self:GetQueryCacheKey() or not cache.topUpgrades then
        return nil
    end
    slotName = self:NormalizeSlotName(slotName)
    return cache.topUpgrades[self:TopUpgradeCacheKey(slotName)]
end

-- The warm, the peek, and the "is this slot done" check have to use one key.
-- Only Guide Gear stores slot:3:guide. Looking up slot:3 never hit, so the
-- warm never counted as finished and auto-complete started it again.
function GQ.Data:TopUpgradeCacheKey(slotName, maxResults, ignoreWeaponFilter)
    slotName = self:NormalizeSlotName(slotName)
    maxResults = maxResults or self:GetMaxUpgradesForSlot(slotName)
    local guideMode = GQ.Log and GQ.Log.OnlyGuideGearEnabled and GQ.Log:OnlyGuideGearEnabled()
    return slotName .. ":" .. maxResults
        .. (ignoreWeaponFilter and ":open" or "")
        .. (guideMode and ":guide" or "")
end

function GQ.Data:WarmSlotNames()
    local names = {}
    local seen = {}
    for _, slotName in ipairs(self.BASE_SLOTS) do
        slotName = self:NormalizeSlotName(slotName)
        if not seen[slotName] and self:IsSlotUnlocked(slotName) then
            seen[slotName] = true
            names[#names + 1] = slotName
        end
    end
    local classFile = GQ:GetEffectiveClass()
    if classFile and self.CLASS_RANGED[classFile] and not seen.Ranged then
        names[#names + 1] = "Ranged"
    end
    return names
end

function GQ.Data:IsQueryCacheWarm()
    local cache = self._queryCache
    if not cache or cache.key ~= self:GetQueryCacheKey() then
        return false
    end
    local failed = cache.warmFailed
    for _, slotName in ipairs(self:WarmSlotNames()) do
        if not (failed and failed[slotName]) then
            local candidates = cache.candidates and cache.candidates[slotName]
            if not candidates then
                return false
            end
            local maxResults = self:GetMaxUpgradesForSlot(slotName)
            local topKey = self:TopUpgradeCacheKey(slotName, maxResults)
            if #candidates > 0 and not (cache.topUpgrades and cache.topUpgrades[topKey]) then
                return false
            end
        end
    end
    return true
end

function GQ.Data:QueryCacheNeedsWarm()
    return not self:IsQueryCacheWarm()
end

local WARM_MAX_PASSES = 3

function GQ.Data:WeaponWarmSlot(slotName)
    slotName = self:NormalizeSlotName(slotName)
    return slotName == "MainHand" or slotName == "SecondaryHand" or slotName == "Ranged"
end

-- A ding walks the weapon catalog a few milliseconds at a time. The filtered
-- list is stored only when the walk finishes, the same rows BuildCandidatesForSlot
-- would have kept. Other slots stay one frame. A warm that is not a ding still
-- builds a weapon slot in one frame.
function GQ.Data:WarmWeaponSlotAsync(slotName, onDone)
    slotName = self:NormalizeSlotName(slotName)
    self:EnsureQueryCache()
    local key = self._queryCache and self._queryCache.key
    local cached = self._queryCache and self._queryCache.candidates and self._queryCache.candidates[slotName]
    if cached then
        local ok = pcall(function()
            if #cached > 0 then
                self:GetTopUpgradesForSlot(slotName)
            end
        end)
        if not ok and self._queryCache and self._queryCache.key == key then
            self._queryCache.warmFailed = self._queryCache.warmFailed or {}
            self._queryCache.warmFailed[slotName] = true
        end
        if onDone then
            onDone()
        end
        return
    end

    local lists = {}
    local listIndex = 1
    local rowIndex = 0
    local results = {}
    local seen = {}
    local listed = false
    local CHUNK_MS = 4
    local CHUNK_ROWS = 400

    local function done()
        if onDone then
            onDone()
        end
    end

    local function fail()
        if self._queryCache and self._queryCache.key == key then
            self._queryCache.warmFailed = self._queryCache.warmFailed or {}
            self._queryCache.warmFailed[slotName] = true
        end
        done()
    end

    local function finishWalk()
        if not self._queryCache or self._queryCache.key ~= key then
            done()
            return
        end
        local equip = GQ.Equip
        local prevSuppress = equip and equip._suppressItemPrime
        if equip then
            equip._suppressItemPrime = true
        end
        local ok = pcall(function()
            if not self._queryCache.candidates[slotName] then
                local filtered = self:FilterToActiveBand(results)
                filtered = self:BackfillCandidates(results, filtered, 3)
                filtered = self:DeduplicateEntriesByItem(filtered)
                self._queryCache.candidates[slotName] = filtered
            end
            local rows = self._queryCache.candidates[slotName]
            if rows and #rows > 0 then
                self:GetTopUpgradesForSlot(slotName)
            end
        end)
        if equip then
            equip._suppressItemPrime = prevSuppress
        end
        if not ok then
            fail()
            return
        end
        done()
    end

    local function chunk()
        if not self._queryCache or self._queryCache.key ~= key then
            done()
            return
        end
        if self._queryCache.candidates[slotName] then
            finishWalk()
            return
        end
        local equip = GQ.Equip
        local prevSuppress = equip and equip._suppressItemPrime
        if equip then
            equip._suppressItemPrime = true
        end
        local playerLevel = GQ:GetEffectiveLevel() or 1
        local grace = (equip and equip.LEVEL_GRACE) or 0
        local stamp = debugprofilestop and debugprofilestop()
        local walked = 0
        local ok = pcall(function()
            if not listed then
                listed = true
                for _, slotKey in ipairs(self:GetCandidateSlotKeys(slotName)) do
                    lists[#lists + 1] = self:GetClassSlotEntryList(slotKey, true) or {}
                end
            end
            while listIndex <= #lists do
                local list = lists[listIndex]
                rowIndex = rowIndex + 1
                local entry = list[rowIndex]
                if not entry then
                    listIndex = listIndex + 1
                    rowIndex = 0
                else
                    walked = walked + 1
                    if playerLevel >= (entry.minLevel or 1)
                        and playerLevel <= (entry.maxLevel or playerLevel) + grace
                        and not seen[entry.id]
                        and self:ShouldShowEntry(entry)
                        and self:EntryMatchesPlayer(entry)
                        and (not equip or not equip.EntryArmorIsWearable or equip:EntryArmorIsWearable(entry, slotName)) then
                        seen[entry.id] = true
                        results[#results + 1] = entry
                    end
                    local timed = stamp and debugprofilestop and (debugprofilestop() - stamp) >= CHUNK_MS
                    if timed or (not stamp and walked >= CHUNK_ROWS) then
                        break
                    end
                end
            end
        end)
        if equip then
            equip._suppressItemPrime = prevSuppress
        end
        if not ok then
            fail()
            return
        end
        if listIndex > #lists then
            local quiet = stamp and debugprofilestop and (debugprofilestop() - stamp) < 2
            if quiet or not (C_Timer and C_Timer.After) then
                finishWalk()
            else
                C_Timer.After(0, function()
                    if GQ.WithContextSnapshot then
                        GQ:WithContextSnapshot(finishWalk)
                    else
                        finishWalk()
                    end
                end)
            end
            return
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                if GQ.WithContextSnapshot then
                    GQ:WithContextSnapshot(chunk)
                else
                    chunk()
                end
            end)
        else
            chunk()
        end
    end

    if GQ.WithContextSnapshot then
        GQ:WithContextSnapshot(chunk)
    else
        chunk()
    end
end

-- One slot per frame. Building every slot on a ding, or inside a bag event
-- after a dungeon kill, trips a hitch or "script ran too long".
-- gapFrames is extra idle frames after each slot. A ding passes 1 so the
-- level-up frame and the game's own level-up work are not on top of a scan.
-- That same ding walks each weapon list a few milliseconds at a time.
function GQ.Data:WarmQueryCacheAsync(onComplete, gapFrames)
    if not (C_Timer and C_Timer.After) or self:IsQueryCacheWarm() then
        if onComplete then
            onComplete()
        end
        return
    end

    gapFrames = tonumber(gapFrames) or 0
    if gapFrames < 0 then
        gapFrames = 0
    end

    self._warmCallbacks = self._warmCallbacks or {}
    if onComplete then
        self._warmCallbacks[#self._warmCallbacks + 1] = onComplete
    end
    if self._warmRunning then
        if gapFrames > (self._warmGap or 0) then
            self._warmGap = gapFrames
        end
        return
    end
    self._warmRunning = true
    self._warmGap = gapFrames
    self._warmSplitWeapons = gapFrames >= 1

    local slots = {}
    local index = 0
    local passes = 0
    local gapLeft = 0
    local function finish()
        self._warmRunning = false
        self._warmGap = nil
        self._warmSplitWeapons = nil
        local callbacks = self._warmCallbacks or {}
        self._warmCallbacks = nil
        for i = 1, #callbacks do
            local ok, err = pcall(callbacks[i])
            if not ok and geterrorhandler then
                geterrorhandler()(err)
            end
        end
        if GQ.Log and GQ.Log.WarmOtherSpecRanksAsync then
            pcall(GQ.Log.WarmOtherSpecRanksAsync, GQ.Log)
        end
    end
    local function step()
        if gapLeft > 0 then
            gapLeft = gapLeft - 1
            C_Timer.After(0, step)
            return
        end
        if index >= #slots then
            -- A talent or preview change mid-warm swaps the cache key. Go
            -- round again; slots already built come straight from the cache.
            if self:IsQueryCacheWarm() or passes >= WARM_MAX_PASSES then
                finish()
                return
            end
            passes = passes + 1
            slots = self:WarmSlotNames()
            index = 0
        end
        index = index + 1
        local slotName = slots[index]
        if slotName and self._warmSplitWeapons and self:WeaponWarmSlot(slotName) and C_Timer and C_Timer.After then
            local started = pcall(function()
                self:WarmWeaponSlotAsync(slotName, function()
                    gapLeft = self._warmGap or 0
                    C_Timer.After(0, step)
                end)
            end)
            if started then
                return
            end
            if self._queryCache and self._queryCache.key == self:GetQueryCacheKey() then
                self._queryCache.warmFailed = self._queryCache.warmFailed or {}
                self._queryCache.warmFailed[slotName] = true
            end
        elseif slotName then
            local built = pcall(function()
                if #self:GetCandidatesForSlot(slotName) > 0 then
                    self:GetTopUpgradesForSlot(slotName)
                end
            end)
            if not built and self._queryCache and self._queryCache.key == self:GetQueryCacheKey() then
                self._queryCache.warmFailed = self._queryCache.warmFailed or {}
                self._queryCache.warmFailed[slotName] = true
            end
            gapLeft = self._warmGap or 0
        end
        C_Timer.After(0, step)
    end
    C_Timer.After(0, step)
end

function GQ.Data:GetWeaponRouteForBand()
    for _, slot in ipairs({ "MainHand", "SecondaryHand" }) do
        for _, entry in ipairs(self:GetCandidatesForSlot(slot)) do
            if entry.route then
                return entry.route
            end
        end
    end
    return nil
end

local SHIELD_SPECS = {
    PALADIN = { protection = true, holy = true, shockadin = true },
    WARRIOR = { protection = true },
    SHAMAN = { elemental = true, restoration = true, enhancement_tank = true },
}

local DUAL_WIELD_SPECS = {
    HUNTER = { beast_mastery = true, marksmanship = true, survival = true },
    ROGUE = { combat = true, assassination = true, subtlety = true },
    WARRIOR = { fury = true },
}

local TWO_HAND_SPECS = {
    PALADIN = { retribution = true },
    WARRIOR = { arms = true },
}

-- Hunter: Two-hand on the Main Hand slot, either-hand weapons on the Off Hand
-- slot. A main-hand weapon (tooltip "Main Hand") is one-handed but cannot go
-- in the off hand, so it stays in the log and on neither paper-doll slot.
-- Enhancement: two-handers only.
function GQ.Data:RuleSpec()
    local spec = GQ.GetEffectiveSpec and GQ:GetEffectiveSpec()
    if GQ.Spec and GQ.Spec.GetRuleSpec then
        return GQ.Spec:GetRuleSpec(spec)
    end
    return spec
end

function GQ.Data:UsesHunterWeaponPairs()
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    return classFile == "HUNTER"
end

function GQ.Data:UsesRogueWeaponHands()
    -- Rogue and fury each wear a one-hander in the main hand and another in
    -- the off hand. A shield stays on Protection.
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    if classFile == "ROGUE" then
        return true
    end
    local spec = self:RuleSpec()
    return classFile == "WARRIOR" and spec == "fury"
end

function GQ.Data:UsesTwoHandOnlyWeapons()
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    local spec = GQ.GetEffectiveSpec and GQ:GetEffectiveSpec()
    return classFile == "SHAMAN" and spec == "enhancement"
end

function GQ.Data:UsesOneHandAndShield()
    -- Protection paladin wears a one-hander and a shield. A two-hander is not a hunt.
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    local spec = self:RuleSpec()
    return classFile == "PALADIN" and spec == "protection"
end

function GQ.Data:ClientEquipIsTwoHand(itemId)
    if not itemId or not GetItemInfoInstant then
        return false
    end
    local _, _, _, equipLoc = GetItemInfoInstant(itemId)
    return equipLoc == "INVTYPE_2HWEAPON"
end

function GQ.Data:AssassinationDaggerOnly()
    -- Ambush, Backstab, and Mutilate require a dagger in both hands.
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    local spec = self:RuleSpec()
    return classFile == "ROGUE" and spec == "assassination"
end

function GQ.Data:DropsNonDagger(entry)
    if not self:AssassinationDaggerOnly() then
        return false
    end
    local kind = self:WeaponTypeOf(entry)
    if not kind then
        return false
    end
    return kind ~= "Dagger"
end

function GQ.Data:DropsTwoHandWeapon(entry)
    if not self:UsesOneHandAndShield() then
        return false
    end
    if self:EntryIsTwoHand(entry) then
        return true
    end
    return entry and self:ClientEquipIsTwoHand(entry.itemId) or false
end

function GQ.Data:PairsWeaponWithOffHand()
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    local spec = self.RuleSpec and self:RuleSpec() or (GQ.GetEffectiveSpec and GQ:GetEffectiveSpec())
    if classFile == "PRIEST" or classFile == "MAGE" or classFile == "WARLOCK" then
        return true
    end
    if classFile == "DRUID" and spec ~= "feral" then
        return true
    end
    if classFile == "SHAMAN" and (spec == "elemental" or spec == "restoration") then
        return true
    end
    return false
end

function GQ.Data:UsesBothWeaponStyles()
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    local spec = GQ.GetEffectiveSpec and GQ:GetEffectiveSpec()
    -- A staff or other two-hander and a one-hander are both worn, so the
    -- one-hander that pairs with the off-hand starts on beside the staff.
    if classFile == "SHAMAN" and (spec == "elemental" or spec == "restoration") then
        return true
    end
    if classFile == "PALADIN" and (spec == "holy" or spec == "shockadin") then
        return true
    end
    if classFile == "PRIEST" or classFile == "MAGE" or classFile == "WARLOCK" then
        return true
    end
    if classFile == "DRUID" and spec ~= "feral" then
        return true
    end
    return false
end

function GQ.Data:EntryIsMainHandOnly(entry)
    if not entry then
        return false
    end
    if entry.hand == "main" then
        return true
    end
    if entry.hand == "two" or entry.hand == "one" then
        return false
    end
    if entry.itemId and GetItemInfo then
        local equipLoc = select(9, GetItemInfo(entry.itemId))
        return equipLoc == "INVTYPE_WEAPONMAINHAND"
    end
    return false
end

function GQ.Data:EntryIsEitherHand(entry)
    if not entry then
        return false
    end
    if entry.hand == "one" then
        return true
    end
    if entry.hand == "main" or entry.hand == "two" or entry.hand == "off" then
        return false
    end
    if entry.itemId and GetItemInfo then
        local equipLoc = select(9, GetItemInfo(entry.itemId))
        return equipLoc == "INVTYPE_WEAPON"
    end
    return false
end

function GQ.Data:EntryIsOffHandOnly(entry)
    if not entry then
        return false
    end
    if entry.hand == "off" then
        return true
    end
    if entry.hand == "main" or entry.hand == "two" or entry.hand == "one" then
        return false
    end
    if entry.itemId and GetItemInfo then
        local equipLoc = select(9, GetItemInfo(entry.itemId))
        return equipLoc == "INVTYPE_WEAPONOFFHAND"
    end
    return false
end

function GQ.Data:EntryFitsPaperDollSlot(entry, slotName, ignoreWeaponFilter)
    slotName = self:NormalizeSlotName(slotName)
    if (slotName == "MainHand" or slotName == "SecondaryHand") and (self:DropsTwoHandWeapon(entry) or self:DropsNonDagger(entry)) then
        return false
    end
    local function allow(ok)
        if not ok then
            return false
        end
        if ignoreWeaponFilter or not (GQ.Log and GQ.Log.WeaponStyleEnabled and GQ.Log.WeaponTypeAllowed) then
            return true
        end
        local hand = "main"
        if self:EntryIsTwoHand(entry) then
            hand = "two"
        elseif slotName == "SecondaryHand" then
            hand = "off"
        end
        if not GQ.Log:WeaponStyleEnabled(hand) or not GQ.Log:WeaponTypeAllowed(entry, hand) then
            return false
        end
        return true
    end
    if self:UsesTwoHandOnlyWeapons() then
        if slotName == "SecondaryHand" then
            return false
        end
        if slotName == "MainHand" then
            return allow(self:EntryIsTwoHand(entry))
        end
    end
    if self:UsesHunterWeaponPairs() then
        if slotName == "MainHand" then
            return allow(self:EntryIsTwoHand(entry))
        end
        if slotName == "SecondaryHand" then
            -- The off-hand character panel bar is one-handers only.
            return allow(self:EntryIsEitherHand(entry))
        end
    end
    if self:UsesRogueWeaponHands() then
        if slotName == "MainHand" then
            -- A One-Hand weapon can be worn in the main hand. Main-hand-only
            -- stays here. Off-hand-only stays on the off-hand slot.
            return allow(self:EntryIsMainHandOnly(entry) or self:EntryIsEitherHand(entry))
        end
        if slotName == "SecondaryHand" then
            return allow(self:EntryIsEitherHand(entry) or self:EntryIsOffHandOnly(entry))
        end
    end
    if slotName == "Ranged" then
        local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
        if classFile == "HUNTER" and not ignoreWeaponFilter and GQ.Log and GQ.Log.RangedPassesFilter then
            return GQ.Log:RangedPassesFilter(entry)
        end
        return true
    end
    if slotName ~= "MainHand" and slotName ~= "SecondaryHand" then
        return true
    end
    if not self:EntryIsDamagingWeapon(entry) then
        -- Shields and held items stay on the off-hand slot.
        return slotName == "SecondaryHand"
    end
    -- The paper doll and the popup follow the weapon filter. Bag arrows pass
    -- ignoreWeaponFilter so the unfiltered best still gets an arrow.
    if not ignoreWeaponFilter and GQ.Log and GQ.Log.WeaponStyleEnabled and GQ.Log.WeaponTypeAllowed then
        local hand = self:EntryIsTwoHand(entry) and "two" or (slotName == "SecondaryHand" and "off" or "main")
        if not GQ.Log:WeaponStyleEnabled(hand) or not GQ.Log:WeaponTypeAllowed(entry, hand) then
            return false
        end
    end
    local style = self:EntryIsTwoHand(entry) and "two" or "one"
    return self:WeaponFitsPaperSlot(entry, slotName, style)
end

function GQ.Data:EntryIsTwoHand(entry)
    if not entry then
        return false
    end
    if entry.hand == "two" then
        return true
    end
    if entry.hand == "main" or entry.hand == "one" then
        return false
    end
    if entry.itemId and GQ.Equip and GQ.Equip.IsTwoHandWeapon then
        return GQ.Equip:IsTwoHandWeapon(entry.itemId) and true or false
    end
    return false
end

function GQ.Data:TopUniqueEntries(entries, maxCount)
    maxCount = maxCount or 3
    table.sort(entries, function(a, b)
        local rankA = a.curatedRank or 99
        local rankB = b.curatedRank or 99
        if rankA ~= rankB then
            return rankA < rankB
        end
        return (a.pipelineScore or 0) > (b.pipelineScore or 0)
    end)
    local out = {}
    local seen = {}
    for i = 1, #entries do
        local entry = entries[i]
        local name = self.GetEntryDisplayName and self:GetEntryDisplayName(entry) or ""
        if name ~= "" and not seen[name] then
            seen[name] = true
            out[#out + 1] = entry
            if #out >= maxCount then
                break
            end
        end
    end
    return out
end

function GQ.Data:WeaponHeaderSuffix(slotName)
    local classFile = GQ:GetEffectiveClass()
    local spec = self:RuleSpec()
    local shield = SHIELD_SPECS[classFile]
    if shield and shield[spec] then
        if slotName == "SecondaryHand" then
            return L["Shield"]
        end
        return nil
    end
    if classFile == "HUNTER" then
        if slotName == "MainHand" then
            return L["Two-hand or dual wield"]
        end
        return nil
    end
    local dual = DUAL_WIELD_SPECS[classFile]
    if dual and dual[spec] then
        if slotName == "MainHand" then
            return L["Dual wield"]
        end
        return nil
    end
    local twoHand = TWO_HAND_SPECS[classFile]
    if twoHand and twoHand[spec] then
        if slotName == "MainHand" then
            return L["Two-hand"]
        end
        return nil
    end
    if classFile == "SHAMAN" and spec == "enhancement" then
        if slotName == "MainHand" then
            return L["Two-hand or main hand"]
        end
        return nil
    end
    if classFile == "MAGE" or classFile == "PRIEST" or classFile == "WARLOCK" then
        if slotName == "MainHand" then
            return L["Staff or main hand"]
        end
        return nil
    end
    if classFile == "DRUID" then
        if slotName == "MainHand" then
            return L["Two-hand or main hand"]
        end
        return nil
    end
    if slotName == "MainHand" and self:GetWeaponRouteForBand() then
        return L["Two-hand or main hand"]
    end
    return nil
end

-- Hunters, rogues, and fury warriors can put a damaging weapon in the off hand.
-- Shamans cannot dual wield. A shield spec still uses the off-hand slot for a shield.
function GQ.Data:CanDualWield()
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    local spec = self:RuleSpec()
    if classFile == "SHAMAN" then
        return false
    end
    if classFile == "HUNTER" or classFile == "ROGUE" then
        return true
    end
    local dual = DUAL_WIELD_SPECS[classFile]
    return dual and spec and dual[spec] and true or false
end

function GQ.Data:DefaultWeaponStyle()
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    local spec = self:RuleSpec()
    if classFile == "HUNTER" then
        return "two"
    end
    if classFile == "SHAMAN" and spec == "enhancement" then
        return "two"
    end
    if classFile == "SHAMAN" then
        return "one"
    end
    if classFile == "DRUID" and spec == "feral" then
        return "two"
    end
    local two = TWO_HAND_SPECS[classFile]
    if two and spec and two[spec] then
        return "two"
    end
    return "one"
end

function GQ.Data:OffHandShowsShieldOrHeld()
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    local spec = GQ.GetEffectiveSpec and GQ:GetEffectiveSpec()
    local shield = classFile and SHIELD_SPECS[classFile]
    if shield and spec and shield[spec] then
        return true
    end
    if classFile == "MAGE" or classFile == "PRIEST" or classFile == "WARLOCK" then
        return true
    end
    if classFile == "DRUID" and spec ~= "feral" then
        return true
    end
    return false
end

local WEAPON_TYPE_LINES = {
    ["Dagger"] = "Dagger",
    ["Sword"] = "Sword",
    ["Mace"] = "Mace",
    ["Axe"] = "Axe",
    ["Fist Weapon"] = "Fist",
    ["Polearm"] = "Polearm",
    ["Staff"] = "Staff",
}

-- Some Forever tips put the hand and the type on one line:
-- "Binds when equippedOne-HandMace", "Main HandAxe", "Two-HandSword".
local WEAPON_TYPE_MARKS = {
    { "Fist Weapon", "Fist" },
    { "Polearm", "Polearm" },
    { "Dagger", "Dagger" },
    { "Sword", "Sword" },
    { "Mace", "Mace" },
    { "Axe", "Axe" },
    { "Staff", "Staff" },
}

local NOT_A_WEAPON_LINE = {
    ["Shield"] = true,
    ["Held In Off-hand"] = true,
    ["Fishing Pole"] = true,
    ["Libram"] = true,
    ["Totem"] = true,
    ["Idol"] = true,
    ["Wand"] = true,
    ["Bow"] = true,
    ["Gun"] = true,
    ["Crossbow"] = true,
    ["Thrown"] = true,
}

local RANGED_TYPE_LINES = {
    ["Crossbow"] = "Crossbow",
    ["Bow"] = "Bow",
    ["Gun"] = "Gun",
}
local RANGED_TYPE_MARKS = {
    { "Crossbow", "Crossbow" },
    { "Bow", "Bow" },
    { "Gun", "Gun" },
}

-- Weapon subclass -> the spell that teaches it. A priest starts with maces
-- and buys daggers and staves from a weapon master.
GQ.Data.WEAPON_SKILL_SPELLS = {
    [0] = { 196, "One-Handed Axes" },
    [1] = { 197, "Two-Handed Axes" },
    [2] = { 264, "Bows" },
    [3] = { 266, "Guns" },
    [4] = { 198, "One-Handed Maces" },
    [5] = { 199, "Two-Handed Maces" },
    [6] = { 200, "Polearms" },
    [7] = { 201, "One-Handed Swords" },
    [8] = { 202, "Two-Handed Swords" },
    [10] = { 227, "Staves" },
    [13] = { 15590, "Fist Weapons" },
    [15] = { 1180, "Daggers" },
    [16] = { 2567, "Thrown" },
    [18] = { 5011, "Crossbows" },
    [19] = { 5009, "Wands" },
}

-- The character on screen has not learned this weapon type. A simulated
-- character is not this one. When none of the weapon skills reads as known,
-- the spell check is not working, and every weapon would turn red.
function GQ.Data:WeaponSkillLine(entry)
    if not entry or not entry.itemId or not GetItemInfoInstant or not IsPlayerSpell then
        return nil
    end
    if GQ.IsPreviewEnabled and GQ:IsPreviewEnabled() then
        return nil
    end
    local _, _, _, _, _, classID, subclassID = GetItemInfoInstant(entry.itemId)
    if classID ~= 2 then
        return nil
    end
    local skill = self.WEAPON_SKILL_SPELLS[subclassID]
    if not skill then
        return nil
    end
    local ok, known = pcall(IsPlayerSpell, skill[1])
    if not ok or known then
        return nil
    end
    local anyKnown = false
    for _, other in pairs(self.WEAPON_SKILL_SPELLS) do
        local okOther, has = pcall(IsPlayerSpell, other[1])
        if okOther and has then
            anyKnown = true
            break
        end
    end
    if not anyKnown then
        return nil
    end
    local name = L[skill[2]] or skill[2]
    if GQ.ActiveLocale == GQ.LOCALE and GetSpellInfo then
        local okName, clientName = pcall(GetSpellInfo, skill[1])
        if okName and type(clientName) == "string" and clientName ~= "" then
            name = clientName
        end
    end
    return string.format(L["|cff6e1212You haven't learned to use %s yet.|r"], name)
end

function GQ.Data:RangedTypeOf(entry)
    if not entry or not entry.itemId then
        return nil
    end
    self._rangedTypeById = self._rangedTypeById or {}
    local cached = self._rangedTypeById[entry.itemId]
    if cached ~= nil then
        if cached == "" then
            return nil
        end
        return cached
    end
    local found = ""
    local audit = self.GetForeverAudit and self:GetForeverAudit(entry.itemId)
    local tip = audit and audit.tip or ""
    if tip ~= "" then
        local head = tip
        local damageAt = string.find(string.lower(tip), "damage", 1, true)
        if damageAt and damageAt > 1 then
            head = string.sub(tip, 1, damageAt - 1)
        end
        for line in string.gmatch(head, "[^\n]+") do
            local mapped = RANGED_TYPE_LINES[line]
            if mapped then
                found = mapped
                break
            end
        end
        if found == "" then
            for i = 1, #RANGED_TYPE_MARKS do
                local mark = RANGED_TYPE_MARKS[i]
                if string.find(head, mark[1], 1, true) then
                    found = mark[2]
                    break
                end
            end
        end
    end
    self._rangedTypeById[entry.itemId] = found
    if found == "" then
        return nil
    end
    return found
end

function GQ.Data:WeaponTypeOf(entry)
    if not entry or not entry.itemId then
        return nil
    end
    self._weaponTypeById = self._weaponTypeById or {}
    local cached = self._weaponTypeById[entry.itemId]
    if cached ~= nil then
        if cached == "" then
            return nil
        end
        return cached
    end
    local found = ""
    local audit = self.GetForeverAudit and self:GetForeverAudit(entry.itemId)
    local tip = audit and audit.tip or ""
    if tip ~= "" then
        local head = tip
        local damageAt = string.find(string.lower(tip), "damage", 1, true)
        if damageAt and damageAt > 1 then
            head = string.sub(tip, 1, damageAt - 1)
        end
        for line in string.gmatch(head, "[^\n]+") do
            local mapped = WEAPON_TYPE_LINES[line]
            if mapped then
                found = mapped
                break
            end
        end
        if found == "" then
            for i = 1, #WEAPON_TYPE_MARKS do
                local mark = WEAPON_TYPE_MARKS[i]
                if string.find(head, mark[1], 1, true) then
                    found = mark[2]
                    break
                end
            end
        end
    end
    self._weaponTypeById[entry.itemId] = found
    if found == "" then
        return nil
    end
    return found
end

function GQ.Data:EntryIsDamagingWeapon(entry)
    if not entry or not entry.itemId then
        return false
    end
    self._damagingWeapon = self._damagingWeapon or {}
    local cached = self._damagingWeapon[entry.itemId]
    if cached ~= nil then
        return cached
    end
    local slot = self:NormalizeSlotName(entry.slot)
    local result = false
    if slot == "MainHand" or slot == "SecondaryHand" then
        local audit = self.GetForeverAudit and self:GetForeverAudit(entry.itemId)
        local tip = audit and audit.tip or ""
        local blocked = false
        local hasDps = false
        if tip ~= "" then
            local lower = string.lower(tip)
            hasDps = string.find(lower, "damage per second", 1, true) ~= nil
            for line in string.gmatch(tip, "[^\n]+") do
                if NOT_A_WEAPON_LINE[line] then
                    blocked = true
                    break
                end
            end
        end
        if not blocked then
            local hand = entry.hand
            if hand == "two" or hand == "main" or hand == "one" or hand == "off" then
                result = tip == "" or hasDps
            elseif slot == "MainHand" and (tip == "" or hasDps) then
                result = true
            end
        end
    end
    self._damagingWeapon[entry.itemId] = result
    return result
end

-- Hands a weapon can be worn in. For a dual-wield spec, a One-Hand weapon
-- belongs to both Main Hand and Off Hand, so each hand can turn that type
-- off on its own. Main-hand-only stays out of Off Hand. Off-hand-only stays
-- out of Main Hand. A spec that cannot dual wield has no Off Hand, and Main
-- Hand keeps the one-handers.
function GQ.Data:WeaponCanEquipHand(entry, hand)
    if hand ~= "two" and hand ~= "main" and hand ~= "off" then
        return false
    end
    if not entry or not self:EntryIsDamagingWeapon(entry) then
        return false
    end
    if self:DropsTwoHandWeapon(entry) or self:DropsNonDagger(entry) then
        return false
    end
    if hand == "two" then
        return self:EntryIsTwoHand(entry)
    end
    if self:EntryIsTwoHand(entry) or self:UsesTwoHandOnlyWeapons() then
        return false
    end
    local offOnly = entry.hand == "off" or self:EntryIsOffHandOnly(entry)
    local mainOnly = entry.hand == "main" or (entry.hand ~= "off" and entry.hand ~= "one" and self:EntryIsMainHandOnly(entry))
    if entry.hand == "one" then
        mainOnly = false
        offOnly = false
    end
    if hand == "off" then
        if not self:CanDualWield() then
            return false
        end
        return not mainOnly
    end
    return not offOnly
end

-- Tooltip split kept for style checks. The menu and the hunt use
-- WeaponCanEquipHand, so a One-Hand weapon is listed under both hands.
function GQ.Data:WeaponFitsFilterHand(entry, hand)
    if hand ~= "two" and hand ~= "main" and hand ~= "off" then
        return false
    end
    if not entry or not self:EntryIsDamagingWeapon(entry) then
        return false
    end
    if self:DropsTwoHandWeapon(entry) or self:DropsNonDagger(entry) then
        return false
    end
    if hand == "two" then
        return self:EntryIsTwoHand(entry)
    end
    if self:EntryIsTwoHand(entry) or self:UsesTwoHandOnlyWeapons() then
        return false
    end
    local offOnly = entry.hand == "off" or self:EntryIsOffHandOnly(entry)
    local mainOnly = entry.hand == "main" or (entry.hand ~= "off" and entry.hand ~= "one" and self:EntryIsMainHandOnly(entry))
    if entry.hand == "one" then
        mainOnly = false
        offOnly = false
    end
    if hand == "off" then
        if not self:CanDualWield() then
            return false
        end
        return not mainOnly
    end
    if self:CanDualWield() then
        return mainOnly
    end
    return not offOnly
end

function GQ.Data:WeaponFitsStyle(entry, style)
    if not entry then
        return false
    end
    if style == "main" or style == "off" then
        return self:WeaponFitsFilterHand(entry, style)
    end
    local two = self:EntryIsTwoHand(entry)
    if style == "two" then
        return two
    end
    return not two
end

function GQ.Data:WeaponFitsPaperSlot(entry, slotName, style)
    if not self:WeaponFitsStyle(entry, style) then
        return false
    end
    if style == "two" then
        return slotName == "MainHand"
    end
    local offOnly = entry.hand == "off" or self:EntryIsOffHandOnly(entry)
    local mainOnly = entry.hand == "main" or (entry.hand ~= "off" and entry.hand ~= "one" and self:EntryIsMainHandOnly(entry))
    if entry.hand == "one" then
        mainOnly = false
        offOnly = false
    end
    if slotName == "MainHand" then
        return not offOnly
    end
    if slotName == "SecondaryHand" then
        if not self:CanDualWield() then
            return false
        end
        return not mainOnly
    end
    return false
end

function GQ.Data:EntryOffWeaponRoute(entry, slotName)
    if not entry or not entry.route then
        return false
    end
    slotName = self:NormalizeSlotName(slotName)
    if entry.route == "twohand" then
        return slotName == "SecondaryHand"
    end
    if entry.route == "onehand" and slotName == "MainHand" and GQ.Equip then
        return GQ.Equip:IsTwoHandWeapon(entry.itemId)
    end
    return false
end

function GQ.Data:SlotHeaderLabel(slotName)
    slotName = self:NormalizeSlotName(slotName)
    local label = self:SlotLabel(slotName)
    local routeLabel = self:WeaponHeaderSuffix(slotName)
    if routeLabel then
        if slotName == "Ranged" then
            return routeLabel
        end
        return label .. " — " .. routeLabel
    end
    return label
end

function GQ.Data:SlotLabel(slotName)
    slotName = self:NormalizeSlotName(slotName)
    if slotName == "Ranged" then
        local classFile = GQ:GetEffectiveClass()
        if classFile == "SHAMAN" then
            return L["Totem"]
        end
        if classFile == "DRUID" then
            return L["Idol"]
        end
        if classFile == "PALADIN" then
            return L["Relic"]
        end
        if classFile == "MAGE" or classFile == "PRIEST" or classFile == "WARLOCK" then
            return L["Wand"]
        end
    end
    return self.SLOT_LABELS[slotName] or slotName
end
