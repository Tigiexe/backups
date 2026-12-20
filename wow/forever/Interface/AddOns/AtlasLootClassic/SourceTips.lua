-- ============================================================================
-- AtlasLoot Classic Forever Source Tooltips
-- Live origin tooltips parsed directly from AtlasLoot item tables.
-- ============================================================================

local AtlasLoot = _G.AtlasLoot
if not (AtlasLoot and AtlasLoot.ItemDB) then return end

local AtlasDB = AtlasLoot.ItemDB
local AtlasLocales = AtlasLoot.Locales or {}

-- ----------------------------------------------------------------------------
-- Settings & Visual Palette
-- ----------------------------------------------------------------------------
local SETTINGS = {
    autoPreload = true,
    maxDisplayHeaders = 4,
    scanThrottleInterval = 0.05,
}

local PALETTE = {
    title     = { 0.40, 0.78, 1.00 }, -- light blue
    category  = { 1.00, 0.82, 0.00 }, -- gold
    encounter = { 1.00, 1.00, 0.40 }, -- yellow
    standard  = { 1.00, 1.00, 1.00 }, -- white
}

-- ----------------------------------------------------------------------------
-- Sanitization & String Parsing Utilities
-- ----------------------------------------------------------------------------
local StringUtils = {}

function StringUtils.stripFormatting(str)
    if type(str) ~= "string" then return "" end
    str = str:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
    return (str:gsub("%s+", " "):match("^%s*(.-)%s*$"))
end

function StringUtils.invoke(target, method, ...)
    if not (target and target[method]) then return nil end
    local success, result = pcall(target[method], target, ...)
    return success and result or nil
end

-- ----------------------------------------------------------------------------
-- Loot Database & Registry
-- ----------------------------------------------------------------------------
local SourceCatalog = {
    inventory = {},
    indexedModules = {},
}

function SourceCatalog:register(itemID, primaryLabel, secondaryLabel)
    if type(itemID) ~= "number" or itemID <= 0 then return end

    local entries = self.inventory[itemID]
    if not entries then
        entries = {}
        self.inventory[itemID] = entries
    end

    local isTrash = primaryLabel:find("Trash Drop") ~= nil

    for i = 1, #entries do
        local entry = entries[i]
        if entry[1] == primaryLabel and entry[2] == secondaryLabel then
            return
        end
        -- Prevent redundant Trash Drop lines for the same item across multiple dungeons
        if isTrash and entry[1]:find("Trash Drop") then
            return
        end
    end

    entries[#entries + 1] = { primaryLabel, secondaryLabel }
end

function SourceCatalog:getSources(itemID)
    return self.inventory[itemID]
end

function SourceCatalog:isModuleIndexed(moduleName)
    return self.indexedModules[moduleName] == true
end

function SourceCatalog:markModuleIndexed(moduleName)
    self.indexedModules[moduleName] = true
end

function SourceCatalog:getStatistics()
    local totalItems, totalModules = 0, 0
    for _ in pairs(self.inventory) do totalItems = totalItems + 1 end
    for _ in pairs(self.indexedModules) do totalModules = totalModules + 1 end
    return totalItems, totalModules
end

-- ----------------------------------------------------------------------------
-- Content Row Parsing & Traversers
-- ----------------------------------------------------------------------------
local ContentParser = {
    hordeSlot = _G.ATLASLOOT_IT_HORDE,
    allianceSlot = _G.ATLASLOOT_IT_ALLIANCE,
}

function ContentParser:extractItemIdentifiers(row)
    local value = row[2]
    if type(value) == "string" then
        value = tonumber(value:match("^%d+"))
    end
    if value then return value end
    if self.hordeSlot then
        return row[self.hordeSlot], row[self.allianceSlot]
    end
end

function ContentParser:iterateNodeRows(nodeTable)
    return coroutine.wrap(function()
        for diffKey, diffEntries in pairs(nodeTable) do
            if type(diffKey) == "number" and type(diffEntries) == "table" then
                for _, rowData in ipairs(diffEntries) do
                    if type(rowData) == "table" then
                        coroutine.yield(rowData, diffKey)
                    end
                end
            end
        end
    end)
end

-- ----------------------------------------------------------------------------
-- Source Classification Engine
-- ----------------------------------------------------------------------------
local SourceClassifier = {
    trashIdentifier = (AtlasLocales["Trash"] or "Trash"):lower(),
    specializedModules = {
        AtlasLootClassic_Factions    = "Faction",
        AtlasLootClassic_PvP         = "PvP",
        AtlasLootClassic_WorldEvents = "World Event",
        AtlasLootClassic_Collections = "Collections",
    },
}

local function isUndermineReal(str)
    return type(str) == "string" and str:lower():find("tarnished undermine real", 1, true) ~= nil
end

SourceClassifier.decisionTree = {
    {
        evaluate = function(ctx)
            return isUndermineReal(ctx.instanceTitle) or isUndermineReal(ctx.entityTitle)
        end,
        produce  = function(ctx)
            local title = isUndermineReal(ctx.instanceTitle) and ctx.instanceTitle or ctx.entityTitle
            return title, "Vendor in Booty Bay"
        end,
    },
    {
        evaluate = function(ctx) return ctx.specialModule == "Faction" end,
        produce  = function(ctx)
            local factionName = (ctx.instanceTitle ~= "" and ctx.instanceTitle ~= "UNKNOWN" and ctx.instanceTitle) or ctx.dataKey or ctx.entityTitle
            return "Faction: " .. factionName, ""
        end,
    },
    {
        evaluate = function(ctx) return ctx.specialModule ~= nil end,
        produce  = function(ctx)
            local subTitle = (ctx.entityTitle ~= ctx.instanceTitle) and ctx.entityTitle or ""
            return ctx.specialModule .. ": " .. ctx.instanceTitle, subTitle
        end,
    },
    {
        evaluate = function(ctx) return ctx.dataKey == "WorldBosses" end,
        produce  = function(ctx)
            return "World Boss Drop: " .. ctx.entityTitle, ""
        end,
    },
    {
        evaluate = function(ctx) return ctx.bossNode.ExtraList and not ctx.bossNode.npcID end,
        produce  = function(ctx)
            local normalizedTitle = ctx.entityTitle:lower()
            if normalizedTitle:find(SourceClassifier.trashIdentifier, 1, true) == 1 then
                return ctx.zoneClassification .. " Trash Drop: " .. ctx.instanceTitle, ""
            elseif normalizedTitle:find("quest", 1, true) then
                return "Quest Reward: " .. ctx.instanceTitle, ""
            end
            return ctx.zoneClassification .. ": " .. ctx.instanceTitle, ctx.entityTitle
        end,
    },
    {
        evaluate = function(ctx) return ctx.entityTitle ~= "" end,
        produce  = function(ctx)
            local head = ctx.zoneClassification .. ": " .. ctx.instanceTitle
            local sub = ctx.isDungeonsAndRaids and ("Boss: " .. ctx.entityTitle) or ctx.entityTitle
            return head, sub
        end,
    },
    {
        evaluate = function() return true end,
        produce  = function(ctx)
            return ctx.zoneClassification .. ": " .. ctx.instanceTitle, ""
        end,
    },
}

function SourceClassifier:resolveMetadata(context)
    for i = 1, #self.decisionTree do
        local rule = self.decisionTree[i]
        if rule.evaluate(context) then
            return rule.produce(context)
        end
    end
end

-- ----------------------------------------------------------------------------
-- AddOn Table Ingestion
-- ----------------------------------------------------------------------------
local IngestionPipeline = {}

function IngestionPipeline.processLootData(addonName, storageInstance)
    local specialModuleType = SourceClassifier.specializedModules[addonName]
    local isDungeonsAndRaids = (type(addonName) == "string" and addonName:find("DungeonsAndRaids", 1, true) ~= nil)

    for key, contentGroup in pairs(storageInstance) do
        if type(contentGroup) == "table" and type(contentGroup.items) == "table"
            and contentGroup.GetName and not contentGroup.IgnoreAsSource then

            local instanceName = StringUtils.stripFormatting(StringUtils.invoke(contentGroup, "GetName"))
            if instanceName ~= "" and instanceName ~= "UNKNOWN" then
                local contentType = StringUtils.invoke(contentGroup, "GetContentType")
                local isRaid = type(contentType) == "string" and contentType:lower():find("raid", 1, true) ~= nil
                local zoneType = isRaid and "Raid" or "Dungeon"

                for bossIdx, bossNode in ipairs(contentGroup.items) do
                    if type(bossNode) == "table" and not bossNode.IgnoreAsSource then
                        local bossName = StringUtils.stripFormatting(bossNode.name)
                        if bossName == "" then
                            bossName = StringUtils.stripFormatting(StringUtils.invoke(contentGroup, "GetNameForItemTable", bossIdx))
                        end

                        local primaryLabel, secondaryLabel = SourceClassifier:resolveMetadata({
                            dataKey            = key,
                            bossNode           = bossNode,
                            instanceTitle      = instanceName,
                            entityTitle        = bossName,
                            zoneClassification = zoneType,
                            specialModule      = specialModuleType,
                            isDungeonsAndRaids = isDungeonsAndRaids,
                        })

                        for rowData in ContentParser:iterateNodeRows(bossNode) do
                            local idA, idB = ContentParser:extractItemIdentifiers(rowData)
                            SourceCatalog:register(idA, primaryLabel, secondaryLabel)
                            SourceCatalog:register(idB, primaryLabel, secondaryLabel)
                        end
                    end
                end
            end
        end
    end
end

function IngestionPipeline.processProfessionData(storageInstance)
    for key, craftGroup in pairs(storageInstance) do
        if type(craftGroup) == "table" and type(craftGroup.items) == "table" and key ~= "__atlaslootdata" then
            local headerLabel = "Profession: " .. StringUtils.stripFormatting(craftGroup.name or key)
            for _, craftCategory in ipairs(craftGroup.items) do
                if type(craftCategory) == "table" then
                    local subLabel = StringUtils.stripFormatting(craftCategory.name)
                    for rowData in ContentParser:iterateNodeRows(craftCategory) do
                        local itemID = ContentParser:extractItemIdentifiers(rowData)
                        SourceCatalog:register(itemID, headerLabel, subLabel)
                    end
                end
            end
        end
    end
end

function IngestionPipeline.indexModule(moduleName)
    if SourceCatalog:isModuleIndexed(moduleName) then return end
    local dataStore = AtlasDB.Storage and AtlasDB.Storage[moduleName]
    if not dataStore then return end

    SourceCatalog:markModuleIndexed(moduleName)
    if moduleName == "AtlasLootClassic_Crafting" then
        IngestionPipeline.processProfessionData(dataStore)
    else
        IngestionPipeline.processLootData(moduleName, dataStore)
    end
end

-- ----------------------------------------------------------------------------
-- Asynchronous Addon Dispatcher
-- ----------------------------------------------------------------------------
local AddonScanner = {
    isActive = false,
    cursor = 0,
    moduleQueue = nil,
}

local SystemAddOns = _G.C_AddOns or {}
local getNumAddOns   = SystemAddOns.GetNumAddOns   or _G.GetNumAddOns
local getAddOnInfo   = SystemAddOns.GetAddOnInfo   or _G.GetAddOnInfo
local isAddOnLoaded  = SystemAddOns.IsAddOnLoaded  or _G.IsAddOnLoaded
local loadAddOn      = SystemAddOns.LoadAddOn      or _G.LoadAddOn

function AddonScanner.isEligibleModule(name)
    return type(name) == "string" 
        and name:find("^AtlasLootClassic_") 
        and name ~= "AtlasLootClassic_Options"
        and name ~= "AtlasLootClassic_Crafting"
		and name ~= "AtlasLootClassic_BiS"
end

function AddonScanner.isExecutionAllowed()
    if InCombatLockdown() then return false end
    local inInstance, instanceType = IsInInstance()
    return not (inInstance and (instanceType == "party" or instanceType == "raid"))
end

function AddonScanner.cycleNext()
    if not AddonScanner.isExecutionAllowed() then
        AddonScanner.isActive = false
        return
    end

    AddonScanner.cursor = AddonScanner.cursor + 1
    local currentAddon = AddonScanner.moduleQueue[AddonScanner.cursor]
    if not currentAddon then
        AddonScanner.isActive = false
        return
    end

    if SETTINGS.autoPreload and not isAddOnLoaded(currentAddon) then
        pcall(loadAddOn, currentAddon)
    end

    if isAddOnLoaded(currentAddon) then
        pcall(IngestionPipeline.indexModule, currentAddon)
    end

    C_Timer.After(SETTINGS.scanThrottleInterval, AddonScanner.cycleNext)
end

function AddonScanner.beginCrawling()
    if AddonScanner.isActive or not AddonScanner.isExecutionAllowed() or not AtlasDB.Storage then
        return
    end

    if not AddonScanner.moduleQueue then
        AddonScanner.moduleQueue = {}
        for index = 1, getNumAddOns() do
            local addonName = getAddOnInfo(index)
            if AddonScanner.isEligibleModule(addonName) then
                AddonScanner.moduleQueue[#AddonScanner.moduleQueue + 1] = addonName
            end
        end
    end

    AddonScanner.isActive = true
    C_Timer.After(0, AddonScanner.cycleNext)
end

-- ----------------------------------------------------------------------------
-- Tooltip Presentation & Layout
-- ----------------------------------------------------------------------------
local TooltipDecorator = {}

local fetchItemInfo    = (C_Item and C_Item.GetItemInfo)        or _G.GetItemInfo
local fetchInstantInfo = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant

local function sortEntries(alpha, beta)
    if alpha[1] ~= beta[1] then
        return alpha[1] < beta[1]
    end
    return alpha[2] < beta[2]
end

function TooltipDecorator.buildLayout(itemID)
    if _G.slcDB and _G.slcDB.showItemSource == 0 then
        return nil
    end

    local records = SourceCatalog:getSources(itemID)
    if not records then return nil end

    local itemClassID = select(6, fetchInstantInfo(itemID))
    if itemClassID ~= 2 and itemClassID ~= 4 then return nil end

    table.sort(records, sortEntries)

    local displayStack = {}
    local function appendLine(displayText, colorCode)
        displayStack[#displayStack + 1] = { displayText, colorCode }
    end

    appendLine("AtlasLoot Classic Forever", PALETTE.title)

    local activeHeader, renderedCount, suppressedCount, isSectionOpen = nil, 0, 0, false
    for i = 1, #records do
        local headText, subText = records[i][1], records[i][2]

        if headText ~= activeHeader then
            activeHeader = headText
            isSectionOpen = renderedCount < SETTINGS.maxDisplayHeaders

            if isSectionOpen then
                renderedCount = renderedCount + 1
                local displayHeading = (renderedCount > 1 and "& " or "") .. headText
                appendLine(displayHeading, PALETTE.category)
            else
                suppressedCount = suppressedCount + 1
            end
        end

        if isSectionOpen and subText ~= "" then
            local detailColor = subText:find("^Boss: ") and PALETTE.encounter or PALETTE.standard
            appendLine(subText, detailColor)
        end
    end

    if suppressedCount > 0 then
        appendLine("& +" .. suppressedCount .. " more", PALETTE.category)
    end

    return displayStack
end

function TooltipDecorator.renderToFrame(tooltipFrame, layoutRows)
    tooltipFrame:AddLine(" ")
    for i = 1, #layoutRows do
        local row = layoutRows[i]
        local color = row[2]
        tooltipFrame:AddLine(row[1], color[1], color[2], color[3], true)
    end
    tooltipFrame:AddLine(" ")
    tooltipFrame:Show()
end

function TooltipDecorator.renderItemSource(tooltipFrame, itemID)
    if not itemID or not tooltipFrame or (tooltipFrame.IsForbidden and tooltipFrame:IsForbidden()) then
        return
    end

    if not tooltipFrame.__alsrcHooked and tooltipFrame.HookScript then
        tooltipFrame.__alsrcHooked = true
        pcall(tooltipFrame.HookScript, tooltipFrame, "OnTooltipCleared", function(self)
            self.__alsrcActiveId = nil
        end)
    end

    if tooltipFrame.__alsrcActiveId == itemID then return end
    tooltipFrame.__alsrcActiveId = itemID

    local visualLines = TooltipDecorator.buildLayout(itemID)
    if visualLines then
        TooltipDecorator.renderToFrame(tooltipFrame, visualLines)
    end
end

local function extractItemIdFromTooltip(tooltipFrame)
    if not (tooltipFrame and tooltipFrame.GetItem) then return nil end
    local _, itemLink = tooltipFrame:GetItem()
    return itemLink and tonumber(itemLink:match("item:(%d+)")) or nil
end

-- ----------------------------------------------------------------------------
-- Tooltip Hooks
-- ----------------------------------------------------------------------------
if _G.TooltipDataProcessor and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt, data)
        local extractedId = (data and data.id) or extractItemIdFromTooltip(tt)
        TooltipDecorator.renderItemSource(tt, extractedId)
    end)
else
    for _, frameName in ipairs({ "GameTooltip", "ItemRefTooltip" }) do
        local targetFrame = _G[frameName]
        if targetFrame and targetFrame.HookScript then
            targetFrame:HookScript("OnTooltipSetItem", function(self)
                TooltipDecorator.renderItemSource(self, extractItemIdFromTooltip(self))
            end)
        end
    end
end

-- ----------------------------------------------------------------------------
-- Lifecycle Watcher & Slash Commands
-- ----------------------------------------------------------------------------
local function scheduleCrawling()
    C_Timer.After(1, AddonScanner.beginCrawling)
end

local EventRouter = CreateFrame("Frame")
local eventSubscribers = {
    PLAYER_LOGIN          = scheduleCrawling,
    PLAYER_ENTERING_WORLD = scheduleCrawling,
    PLAYER_REGEN_ENABLED  = scheduleCrawling,
    ADDON_LOADED = function(name)
        if AddonScanner.isEligibleModule(name) then
            C_Timer.After(0, function()
                if not InCombatLockdown() then
                    pcall(IngestionPipeline.indexModule, name)
                end
            end)
        end
    end,
}

for eventName in pairs(eventSubscribers) do
    EventRouter:RegisterEvent(eventName)
end

EventRouter:SetScript("OnEvent", function(_, eventName, eventArg)
    eventSubscribers[eventName](eventArg)
end)

SLASH_ATLASSRC1 = "/alsrc"
SlashCmdList.ATLASSRC = function()
    local itemCount, moduleCount = SourceCatalog:getStatistics()
    local loadingIndicator = AddonScanner.isActive and " (loading...)" or ""
    print(("|cffffd100Sources:|r %d items from %d modules%s"):format(itemCount, moduleCount, loadingIndicator))
end