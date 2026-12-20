local ADDON_NAME, GQ = ...
local L = GQ.L

GQ.Log = GQ.Log or {}

local FRAME_WIDTH = 768
local FRAME_HEIGHT = 512
local ROW_HEIGHT = 16
-- A hunt is two of those lines: the name, then the notes.
local TAB_HEIGHT = 24
local CONTEXT_BAND_HEIGHT = 46
local CONTEXT_BAND_TOP = -27
local TAB_TOP_OFFSET = 56 + CONTEXT_BAND_HEIGHT
local PORTRAIT_TEXTURE = "Interface\\AddOns\\" .. tostring(ADDON_NAME) .. "\\Art\\GearQuest-Portrait"
local PORTRAIT_DISPLAY_SIZE = 61
local PORTRAIT_OFFSET_X = -6
local PORTRAIT_OFFSET_Y = 7

-- Track and Show on map sit inside the description. Remove sits to the right of those.
-- A removed hunt's parchment shows Restore only. Exit sits in the footer on every tab.
local FOOTER_OFFSET = 42
local FOOTER_BUTTON_Y = 14
local DETAIL_BUTTON_BAND = 36
local CONTENT_LEFT = 14
local CONTENT_RIGHT_GUTTER = 14
local COLUMN_GAP = 8
local USABLE_WIDTH = FRAME_WIDTH - CONTENT_LEFT - CONTENT_RIGHT_GUTTER
local LEFT_COLUMN_WIDTH = math.floor((USABLE_WIDTH - COLUMN_GAP) / 2)
local RIGHT_COLUMN_WIDTH = USABLE_WIDTH - COLUMN_GAP - LEFT_COLUMN_WIDTH
local PANEL_INSET = 4
local FILTER_TAB_OVERLAP = 3
local FILTER_TAB_LEFT = 12
-- Four list tabs share their row. Collapse and Filter sit on the row above it.
local LIST_TAB_COUNT = 4
local LIST_TAB_GAP = 4
local FILTER_BUTTON_WIDTH = 72
local FILTER_ROW_HEIGHT = 28
GQ.Log.HuntsFooterGap = 6
GQ.Log.ArmorTypeOrder = { "Cloth", "Leather", "Mail", "Plate" }
GQ.Log.ArmorTypeSet = { Cloth = true, Leather = true, Mail = true, Plate = true }
GQ.Log.ClothOnlyClasses = { MAGE = true, WARLOCK = true, PRIEST = true }
GQ.Log.ArmorSubclassById = { [1] = "Cloth", [2] = "Leather", [3] = "Mail", [4] = "Plate" }
local FILTER_TAB_WIDTH = math.floor(
    (LEFT_COLUMN_WIDTH - FILTER_TAB_LEFT - 2
        - LIST_TAB_GAP * (LIST_TAB_COUNT - 1)) / LIST_TAB_COUNT
)
-- Status band lives on the main frame above logPage; tabs still sit on the list edge.
local LOG_SECTION_TOP = -(TAB_HEIGHT - FILTER_TAB_OVERLAP)
local SIDE_TAB_HEIGHT = 53
local SIDE_TAB_WIDTH = 53
local SIDE_TAB_OVERLAP = 8
local SIDE_TAB_GAP = 10
local SIDE_TAB_ICON_SIZE = 36
-- Just under the title, in line with the Professions book's first side tab.
local SIDE_TAB_TOP = -48
local TAB_BORDER_EDGE = 12
local FILTER_BORDER_EDGE = 8
local HANDLE_ART = {
    log = "Interface\\AddOns\\" .. tostring(ADDON_NAME) .. "\\Art\\GQ-Handle-Log.png",
    simulator = "Interface\\AddOns\\" .. tostring(ADDON_NAME) .. "\\Art\\GQ-Handle-Simulator.png",
    settings = "Interface\\AddOns\\" .. tostring(ADDON_NAME) .. "\\Art\\GQ-Handle-Settings.png",
    lookup = "Interface\\AddOns\\" .. tostring(ADDON_NAME) .. "\\Art\\GQ-Handle-Lookup.png",
    orders = "Interface\\AddOns\\" .. tostring(ADDON_NAME) .. "\\Art\\GQ-Handle-Orders.png",
    glow = "Interface\\AddOns\\" .. tostring(ADDON_NAME) .. "\\Art\\GQ-Handle-InnerGlow.png",
}
local SECTION_DIVIDER_HEIGHT = 3
local METAL_EDGE = "Interface\\Tooltips\\UI-Tooltip-Border"
local GOLD = { 0.90, 0.75, 0.28 }
local GOLD_DIM = { 0.55, 0.45, 0.22 }
local FRAME_METAL = { 0.78, 0.72, 0.58 }
local PANEL_BG = { 0.14, 0.10, 0.06, 1 }
local LIST_BG = { 0.02, 0.02, 0.02, 1 }
local WHEEL_STEP = ROW_HEIGHT * 4
GQ.Log.ITEM_ROW_HEIGHT = ROW_HEIGHT * 2
GQ.Log.HUNT_ICON_SIZE = 28
GQ.Log.HUNT_ROW_GAP = 4
local REWARD_ICON_SIZE = 44
local REWARD_NAME_MIN_WIDTH = 150
local REWARD_NAME_TEXT_PAD = 18

local function TruncateFontStringToWidth(fontString, text, maxWidth)
    text = text and tostring(text) or ""
    fontString:SetText(text)
    if text == "" then
        return text
    end

    if (fontString:GetStringWidth() or 0) <= maxWidth then
        return text
    end

    local ellipsis = "..."
    for len = #text - 1, 1, -1 do
        local candidate = text:sub(1, len) .. ellipsis
        fontString:SetText(candidate)
        if (fontString:GetStringWidth() or 0) <= maxWidth then
            return candidate
        end
    end

    fontString:SetText(ellipsis)
    return ellipsis
end

local LIST_ROW_RIGHT_PAD = 6
local LIST_ROW_ITEM_LEFT = 20
local LIST_NEW_LABEL = " |cffFFD200New|r" -- through L at use: the language is known after load
local LIST_TOOLTIP_X_GAP = 20
local SCROLLBAR_WIDTH = 18
local SCROLLBAR_INSET = SCROLLBAR_WIDTH + 8

local function SafeGetItemIcon(itemId)
    if not itemId then
        return nil
    end
    if GQ.Equip and GQ.Equip.GetItemIconTexture then
        return GQ.Equip:GetItemIconTexture(itemId)
    end
    if type(GetItemIcon) == "function" then
        return GetItemIcon(itemId)
    end
    return select(10, GetItemInfo(itemId))
end

local function GetListRowTextMaxWidth(row, leftInset)
    local width = row:GetWidth()
    if not width or width <= 0 then
        width = LEFT_COLUMN_WIDTH - (PANEL_INSET * 2)
    end
    local right = (row and row._huntRightPad) or LIST_ROW_RIGHT_PAD
    return math.max(40, width - leftInset - right)
end

local function ApplyHuntRowHighlight(tex)
    tex:SetTexture("Interface\\Buttons\\WHITE8X8")
    tex:SetVertexColor(1, 1, 1, 1)
    local leftR, leftG, leftB, leftA = 0.28, 0.22, 0.08, 0.55
    local applied = false
    if tex.SetGradient and CreateColor then
        applied = pcall(tex.SetGradient, tex, "HORIZONTAL",
            CreateColor(leftR, leftG, leftB, leftA),
            CreateColor(leftR, leftG, leftB, 0))
    end
    if not applied and tex.SetGradientAlpha then
        applied = pcall(tex.SetGradientAlpha, tex, "HORIZONTAL",
            leftR, leftG, leftB, leftA,
            leftR, leftG, leftB, 0)
    end
    if not applied then
        tex:SetColorTexture(leftR, leftG, leftB, leftA)
    end
end

local function IsListRowHighlightable(rowType)
    return rowType == "item"
end

local function UpdateListRowHighlight(row)
    if not row or not row.highlight then
        return
    end
    if not IsListRowHighlightable(row.rowType) then
        row.highlight:Hide()
        return
    end

    local log = _G.GearQuest and _G.GearQuest.Log
    local selected = log and row.entry and row.entry.id and row.entry.id == log.selectedHuntId
    if selected or row:IsMouseOver() then
        row.highlight:Show()
    else
        row.highlight:Hide()
    end
end

local function AnchorListRow(row, scrollChild, scroll, yOffset)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 0, -yOffset)
    if scroll then
        row:SetPoint("RIGHT", scroll, "RIGHT", 0, 0)
    else
        row:SetPoint("RIGHT", scrollChild, "RIGHT", 0, 0)
    end
end

local function GetListItemQualityColor(itemId)
    if not itemId then
        return 1, 0.82, 0
    end

    local quality = GQ.Data and GQ.Data.GetItemQualityForDisplay and GQ.Data:GetItemQualityForDisplay(itemId)
    if not quality then
        return 1, 0.82, 0
    end
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    if c then
        return c.r, c.g, c.b
    end
    return GetItemQualityColor(quality)
end

local function PrimeListEntryItemInfo(entry)
end

local function BuildListItemTags(entry, status, includeNewLabel, slotName)
    local tags = ""

    if entry and entry.origin == "guide" then
        tags = tags .. L[" |cff88ccff(Guide)|r"]
    end

    if entry and entry.setPiece then
        tags = tags .. L[" |cff88ccff(Set piece)|r"]
    end

    if GQ.Log and GQ.Log.EntryIsPvp and GQ.Log:EntryIsPvp(entry) then
        tags = tags .. L[" |cff88ccff(PvP)|r"]
    end

    if includeNewLabel and entry and GQ.Data:IsEntryNewForPlayer(entry) then
        tags = tags .. L[LIST_NEW_LABEL]
    end

    if status == "tracked" then
        tags = tags .. L[" |cff00ff00(Tracked)|r"]
    end

    return tags
end

local function FormatListItemText(fontString, name, entry, status, includeNewLabel, maxWidth, r, g, b, slotName)
    local tags = BuildListItemTags(entry, status, includeNewLabel, slotName)

    fontString:SetText(tags)
    local tagsWidth = fontString:GetStringWidth() or 0
    local nameMaxWidth = math.max(20, maxWidth - tagsWidth)

    TruncateFontStringToWidth(fontString, name, nameMaxWidth)
    local truncatedName = fontString:GetText() or name

    local hex = string.format("%02x%02x%02x",
        math.floor(r * 255 + 0.5),
        math.floor(g * 255 + 0.5),
        math.floor(b * 255 + 0.5))
    return "|cff" .. hex .. truncatedName .. "|r" .. tags
end

local function SetListRowItemText(row, leftInset, name, entry, status, showNewLabel, r, g, b, slotName, extraRight)
    local maxWidth = GetListRowTextMaxWidth(row, leftInset) - (extraRight or 0)
    if maxWidth < 20 then
        maxWidth = 20
    end
    local text = FormatListItemText(row.text, name, entry, status, showNewLabel, maxWidth, r, g, b, slotName)
    row.text:SetText(text)
    row.text:SetTextColor(1, 1, 1)
end

local SPEC_PICKER_WIDTH = 228
local SPEC_PICKER_ROW_HEIGHT = 20
local SPEC_PICKER_PAD = 4
local SPEC_ICON_SIZE = 22
local SPEC_ARROW_SIZE = 30
local SPEC_CONTROL_GAP = 2
local SPEC_LABEL_WIDTH = 130
local SPEC_CONTROL_WIDTH = SPEC_LABEL_WIDTH + SPEC_CONTROL_GAP + SPEC_ICON_SIZE + SPEC_CONTROL_GAP + SPEC_ARROW_SIZE
local SPEC_CONTROL_HEIGHT = math.max(SPEC_ICON_SIZE, SPEC_ARROW_SIZE)
local LOG_FRAME_STRATA = "DIALOG"
local LOG_FRAME_LEVEL = 100

local function SafeRegisterForClicks(frame, ...)
    if not frame or type(frame.RegisterForClicks) ~= "function" then
        return
    end
    pcall(frame.RegisterForClicks, frame, ...)
end

local function ApplyLogWindowLayer(frame)
    if not frame then
        return
    end

    if frame.SetFrameStrata then
        frame:SetFrameStrata(LOG_FRAME_STRATA)
    end
    if frame.SetFrameLevel then
        frame:SetFrameLevel(LOG_FRAME_LEVEL)
    end
end

local function BringLogWindowToFront(frame)
    ApplyLogWindowLayer(frame)
    if frame and frame.Raise then
        frame:Raise()
    end
    local log = _G.GearQuest and _G.GearQuest.Log
    if log and log.LayoutSideTabs then
        log:LayoutSideTabs(frame)
    end
end
local DETAIL_TEXT_COLOR = { 0, 0, 0 }
local LORE_TEXT_COLOR = { 0, 0, 0 }
-- Same faces as the quest log: QuestTitleFont for the title and
-- DESCRIPTION/REWARD headers, QuestFont for the paragraph.
local QUEST_DETAIL_TITLE_FONTS = {
    "QuestTitleFont", "QuestFont_Super_Huge", "QuestFont_Huge", "QuestFont_Large",
}

local QUEST_DETAIL_HEADER_FONTS = {
    "QuestTitleFont", "QuestFont_Large", "QuestFont",
}

local QUEST_DETAIL_BODY_FONTS = {
    "QuestFont", "QuestFontNormalSmall", "QuestFont_Large",
}

local SETTINGS_NOTE_FONTS = {
    "QuestFontNormalSmall",
    "SystemFont_Small",
    "SystemFont_Shadow_Small",
    "QuestFont",
}

local function CopyProgressMap(src)
    local out = {}
    if type(src) ~= "table" then
        return out
    end
    for k, v in pairs(src) do
        if type(v) == "table" then
            local row = {}
            for rk, rv in pairs(v) do
                row[rk] = rv
            end
            out[k] = row
        else
            out[k] = v
        end
    end
    return out
end

local function EnsureProgressTables(db)
    db.hunts = db.hunts or {}
    db.obtained = db.obtained or {}
    db.obtainedItems = db.obtainedItems or {}
    db.crafted = db.crafted or {}
    return db
end

local function CharProgress()
    if type(GearQuestForeverCharDB) ~= "table" then
        GearQuestForeverCharDB = {}
        _G.GearQuestForeverCharDB = GearQuestForeverCharDB
    end
    local guid = UnitGUID and UnitGUID("player")
    if GearQuestForeverCharDB.progressReady then
        return EnsureProgressTables(GearQuestForeverCharDB)
    end
    if not guid then
        return EnsureProgressTables(GearQuestForeverCharDB)
    end
    GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
    if not GearQuestForeverDB.settings.completedClaimedBy then
        GearQuestForeverCharDB.hunts = CopyProgressMap(GearQuestForeverDB.hunts)
        GearQuestForeverCharDB.obtained = CopyProgressMap(GearQuestForeverDB.obtained)
        GearQuestForeverCharDB.obtainedItems = CopyProgressMap(GearQuestForeverDB.obtainedItems)
        GearQuestForeverCharDB.crafted = CopyProgressMap(GearQuestForeverDB.crafted)
        GearQuestForeverDB.settings.completedClaimedBy = guid
    end
    GearQuestForeverCharDB.progressReady = true
    return EnsureProgressTables(GearQuestForeverCharDB)
end

function GQ.Log:CharProgress()
    return CharProgress()
end

local function GetHuntRecord(id)
    local db = CharProgress()
    return db.hunts[id]
end

local function GetObtainedTimestamp(id)
    local db = CharProgress()
    return db.obtained[id]
end

local function IsDismissedCompleted(id)
    GearQuestForeverDB.dismissedCompleted = GearQuestForeverDB.dismissedCompleted or {}
    return GearQuestForeverDB.dismissedCompleted[id] == true
end

local function EnsureHuntRecord(id)
    local db = CharProgress()
    if not db.hunts[id] then
        db.hunts[id] = {
            status = "tracked",
            trackedAt = time(),
        }
    end
    return db.hunts[id]
end

local function NormalizeHuntStatus(status)
    if status == "active" then
        return "tracked"
    end
    return status
end

local function GetHuntStatus(id)
    local record = GetHuntRecord(id)
    if not record then
        return "available"
    end
    return NormalizeHuntStatus(record.status or "tracked")
end

local function FormatCompletedDate(timestamp)
    if not timestamp then
        return nil
    end
    if date then
        return date("%B %d, %Y at %H:%M", timestamp)
    end
    return tostring(timestamp)
end

local function ItemLinkToId(link)
    if not link then
        return nil
    end
    local ok, id = pcall(function()
        return tonumber(link:match("item:(%d+)"))
    end)
    if not ok then
        return nil
    end
    return id
end

local function GetBagItemLink(bag, slot)
    if C_Container and C_Container.GetContainerItemLink then
        return C_Container.GetContainerItemLink(bag, slot)
    end
    if GetContainerItemLink then
        return GetContainerItemLink(bag, slot)
    end
end

local function GetBagSlotCount(bag)
    if C_Container and C_Container.GetContainerNumSlots then
        return C_Container.GetContainerNumSlots(bag) or 0
    end
    if GetContainerNumSlots then
        return GetContainerNumSlots(bag) or 0
    end
    return 0
end

local function PlayerOwnsItem(itemId)
    if not itemId then
        return false
    end

    local ok, owned = pcall(function()
        for invSlot = 1, 19 do
            if ItemLinkToId(GetInventoryItemLink("player", invSlot)) == itemId then
                return true
            end
        end

        local numBags = NUM_BAG_SLOTS or 4
        for bag = 0, numBags do
            local numSlots = GetBagSlotCount(bag)
            for slot = 1, numSlots do
                if ItemLinkToId(GetBagItemLink(bag, slot)) == itemId then
                    return true
                end
            end
        end

        return false
    end)

    return ok and owned or false
end

local function GetCraftedTimestamp(itemId)
    local db = CharProgress()
    return db.crafted[itemId] or db.crafted[tostring(itemId)]
end

-- True when msg starts with the fixed text of a client format string, such
-- as LOOT_ITEM_SELF ("Vous recevez le butin : %s."), so any language matches.
local function StartsWithGlobalFormat(msg, globalName)
    local fmt = _G[globalName]
    if type(fmt) ~= "string" then
        return false
    end
    local prefix = fmt:match("^(.-)%%")
    return prefix ~= nil and prefix ~= "" and msg:sub(1, #prefix) == prefix
end

local function ExtractItemIdFromChatMessage(msg)
    if not msg then
        return nil
    end
    -- Forever marks some loot/craft lines as secret. Reading them from addon
    -- code errors instead of returning the text.
    if issecretvalue and issecretvalue(msg) then
        return nil
    end

    -- Only the local player's craft/loot lines — never party loot chat with item links.
    if msg:find("You create", 1, true)
        or StartsWithGlobalFormat(msg, "LOOT_ITEM_CREATED_SELF")
        or StartsWithGlobalFormat(msg, "LOOT_ITEM_CREATED_SELF_MULTIPLE") then
        local itemId = tonumber(msg:match("item:(%d+)"))
        if itemId then
            return itemId
        end

        local itemName = msg:match("You create %[(.-)%]")
            or msg:match("You create (.+)%.")
        if not itemName then
            return nil
        end

        itemName = strtrim(itemName)

        for _, entry in GQ.Data:IterCatalog() do
            if entry.sourceType == "profession" and entry.itemId then
                local name = (GQ.Data.GetItemDisplayName and GQ.Data:GetItemDisplayName(entry.itemId))
                    or GetItemInfo(entry.itemId)
                if name == itemName then
                    return entry.itemId
                end
            end
        end

        return nil
    end

    if msg:find("You receive loot", 1, true) or msg:find("You loot", 1, true)
        or StartsWithGlobalFormat(msg, "LOOT_ITEM_SELF")
        or StartsWithGlobalFormat(msg, "LOOT_ITEM_SELF_MULTIPLE")
        or StartsWithGlobalFormat(msg, "LOOT_ITEM_PUSHED_SELF")
        or StartsWithGlobalFormat(msg, "LOOT_ITEM_PUSHED_SELF_MULTIPLE") then
        return tonumber(msg:match("item:(%d+)"))
    end

    return nil
end

local function PlayerHasProducedProfessionItem(entry)
    if not entry or entry.sourceType ~= "profession" or not entry.itemId then
        return false
    end
    return GetCraftedTimestamp(entry.itemId) ~= nil
end

local function PlayerHasObtainedEntryItem(entry)
    if not entry then
        return false
    end

    if entry.sourceType == "profession" then
        if PlayerHasProducedProfessionItem(entry) then
            return true
        end
        return GQ.Data:PlayerOwnsEntryItem(entry)
    end

    return GQ.Data:PlayerOwnsEntryItem(entry)
end

local function HideEquippedCompare()
    for i = 1, 2 do
        local tip = _G["ShoppingTooltip" .. i]
        if tip then
            tip:Hide()
        end
    end
end

local function ShowEquippedCompare(entry)
    HideEquippedCompare()
    if not entry or not entry.slot or not GQ.Data or not GQ.Data.GetInventorySlots then
        return
    end
    if not GetInventoryItemLink then
        return
    end

    local tips = {}
    local rows = {}
    for _, invSlot in ipairs(GQ.Data:GetInventorySlots(entry.slot)) do
        if #tips >= 2 then
            break
        end
        local worn = GetInventoryItemLink("player", invSlot)
        if worn then
            local tip = _G["ShoppingTooltip" .. (#tips + 1)]
            if tip and tip.SetInventoryItem then
                tip.gqScoreLineAdded = nil
                tip.gqEnchantAdded = nil
                tip.gqScoreBusy = nil
                tip.gqCompareNoted = nil
                tip:SetOwner(GameTooltip, "ANCHOR_NONE")
                tip:SetInventoryItem("player", invSlot)
                rows[#rows + 1] = { tip = tip, link = worn, slot = invSlot }
                tips[#tips + 1] = tip
            end
        end
    end
    if GQ.Data.NoteEquippedCompareTips then
        GQ.Data:NoteEquippedCompareTips(rows)
    end

    if #tips == 0 then
        return
    end

    local totalWidth = 0
    for i = 1, #tips do
        totalWidth = totalWidth + (tips[i]:GetWidth() or 0)
    end
    local tooltipRight = GameTooltip:GetRight() or 0
    local screenRight = (UIParent and UIParent:GetRight()) or tooltipRight
    local placeRight = (tooltipRight + totalWidth) <= (screenRight - 8)
    local point, relative, x = "TOPLEFT", "TOPRIGHT", 0
    if not placeRight then
        point, relative, x = "TOPRIGHT", "TOPLEFT", 0
    end

    local anchor = GameTooltip
    for i = 1, #tips do
        tips[i]:ClearAllPoints()
        tips[i]:SetPoint(point, anchor, relative, x, 0)
        anchor = tips[i]
    end
end

local function ShowItemTooltipForRow(row)
    if GQ.Log and GQ.Log.HideSlotRankPanel then
        GQ.Log:HideSlotRankPanel()
    end
    if not row or not row.entry or not GQ.Data then
        return
    end

    GameTooltip.gqSkipScoreHook = true
    GameTooltip.gqScoreLineAdded = nil
    GameTooltip.gqEnchantAdded = nil
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GQ.Data:PopulateEntryItemTooltip(GameTooltip, row.entry)

    local textTop = row.text and row.text:GetTop()
    local textBottom = row.text and row.text:GetBottom()
    local textLeft = row.text and row.text:GetLeft()
    local textWidth = row.text and row.text:GetStringWidth()
    if textTop and textBottom then
        local textCenterY = (textTop + textBottom) / 2
        local anchorX = row:GetRight()
        if not anchorX and textLeft and textWidth then
            anchorX = textLeft + textWidth
        end
        if anchorX then
            GameTooltip:ClearAllPoints()
            GameTooltip:SetPoint("LEFT", UIParent, "BOTTOMLEFT", anchorX + LIST_TOOLTIP_X_GAP, textCenterY)
        end
    end

    if row.entry.itemId and GQ.Data.ApplyImbueTooltipLines then
        GQ.Data:ApplyImbueTooltipLines(GameTooltip, row.entry.itemId)
    end
    if GQ.Data.AppendGearScoreLine then
        GQ.Data:AppendGearScoreLine(GameTooltip, row.entry)
        GQ.Data:AppendOtherSpecRanksForEntry(GameTooltip, row.entry)
    end
    GameTooltip:Show()
    if GQ.Data.SolidItemTooltip then
        GQ.Data:SolidItemTooltip(GameTooltip)
    end
    GameTooltip.gqSkipScoreHook = nil
    ShowEquippedCompare(row.entry)
end

local function HideItemTooltip()
    HideEquippedCompare()
    if GQ.Data and GQ.Data.ClearPendingItemTooltip then
        GQ.Data:ClearPendingItemTooltip(GameTooltip)
    end
    GameTooltip:Hide()
end

local function TryHandleModifiedItemClick(entry)
    if not entry or not entry.itemId or not IsModifiedClick or not IsModifiedClick() then
        return false
    end

    local link = GQ.Data and GQ.Data.GetEntryItemHyperlink and GQ.Data:GetEntryItemHyperlink(entry)
        or select(2, GetItemInfo(entry.itemId))
        or ("item:" .. entry.itemId)

    if HandleModifiedItemClick then
        local handled = HandleModifiedItemClick(link)
        if handled then
            return true
        end
    end

    if IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
        ChatEdit_InsertLink(link)
        return true
    end

    if IsModifiedClick("DRESSUP") then
        if DressUpItemLink then
            DressUpItemLink(link)
            return true
        end
        if DressUpFrame and DressUpFrame_Show then
            DressUpFrame_Show(DressUpFrame)
            if DressUpFrameModel and DressUpFrameModel.TryOn then
                DressUpFrameModel:TryOn(link)
                return true
            end
        end
    end

    return false
end

local function OnListRowItemClick(entry)
    if not entry or not entry.id then
        return
    end

    if entry.itemId and TryHandleModifiedItemClick(entry) then
        HideItemTooltip()
        return
    end

    local log = _G.GearQuest and _G.GearQuest.Log
    if log and IsAltKeyDown and IsAltKeyDown()
        and not (IsShiftKeyDown and IsShiftKeyDown())
        and not (IsControlKeyDown and IsControlKeyDown()) then
        log:AddCraftingOrder(entry)
    end
    if log then
        log:SelectHunt(entry.id, false, entry)
    end
end

function GQ.Log.HuntRowDisplayName(entry)
    if GQ.Data and GQ.Data.ShownEntryName then
        local shown = GQ.Data:ShownEntryName(entry)
        if shown and shown ~= "" then
            return shown
        end
    end
    if GQ.Data and GQ.Data.GetEntryDisplayName then
        local shown = GQ.Data:GetEntryDisplayName(entry)
        if shown and shown ~= "" then
            return shown
        end
    end
    return entry and entry.name
end

function GQ.Log:CopyHuntName(entry)
    local name = GQ.Log.HuntRowDisplayName(entry)
    if not name or name == "" then
        return
    end
    -- Our own box. CopyToClipboard is protected, and calling it from this
    -- menu is what the client blocks. A focused edit box can still copy.
    -- The hunt window sits at DIALOG level 100, so this box has to open
    -- above it or the click looks like it did nothing.
    local box = self.copyNameBox
    if not box then
        local catcher = CreateFrame("Frame", "GearQuestCopyNameCatcher", UIParent)
        catcher:SetAllPoints(UIParent)
        catcher:SetFrameStrata("FULLSCREEN_DIALOG")
        catcher:SetFrameLevel(80)
        catcher:EnableMouse(true)
        catcher:Hide()

        box = CreateFrame("Frame", "GearQuestCopyName", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
        box:SetFrameStrata("FULLSCREEN_DIALOG")
        box:SetFrameLevel(200)
        box:SetSize(440, 92)
        box:SetPoint("CENTER", UIParent, "CENTER", 0, 48)
        box:EnableMouse(true)
        if box.SetClampedToScreen then
            box:SetClampedToScreen(true)
        end
        box:Hide()
        if box.SetBackdrop then
            box:SetBackdrop({
                bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
                edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
                tile = true,
                tileSize = 32,
                edgeSize = 16,
                insets = { left = 5, right = 5, top = 5, bottom = 5 },
            })
            box:SetBackdropColor(0.05, 0.05, 0.08, 0.96)
            box:SetBackdropBorderColor(0.85, 0.65, 0.12, 1)
        else
            local bg = box:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            bg:SetColorTexture(0.05, 0.05, 0.08, 0.96)
        end

        local function hide()
            if box.edit then
                box.edit:ClearFocus()
            end
            box:Hide()
            catcher:Hide()
        end
        box.HideCopy = hide
        catcher:SetScript("OnMouseDown", hide)

        box.title = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        box.title:SetPoint("TOP", box, "TOP", 0, -14)
        box.title:SetText(L["Press Ctrl+C"])
        local edit = CreateFrame("EditBox", nil, box, "InputBoxTemplate")
        edit:SetSize(360, 22)
        edit:SetPoint("BOTTOM", box, "BOTTOM", 0, 16)
        edit:SetAutoFocus(false)
        edit:SetFontObject("GameFontHighlight")
        edit:SetScript("OnEscapePressed", hide)
        edit:SetScript("OnEnterPressed", hide)
        edit:SetScript("OnEditFocusGained", function(self)
            self:HighlightText()
        end)
        -- The client copies from this field on Ctrl+C. Passing the key on
        -- also opens the character panel, because that binding is C.
        local function onCopyKey(self, key)
            if self.SetPropagateKeyboardInput then
                self:SetPropagateKeyboardInput(false)
            end
            if (key == "C" or key == "c") and IsControlKeyDown and IsControlKeyDown() and not box._copyNoted then
                box._copyNoted = true
                C_Timer.After(0, function()
                    box._copyNoted = nil
                    hide()
                    if GQ.Orders and GQ.Orders.ShowNotice then
                        GQ.Orders:ShowNotice(L["Name copied!"])
                    end
                end)
            end
        end
        edit:SetScript("OnKeyDown", onCopyKey)
        edit:SetScript("OnKeyUp", onCopyKey)
        local close = CreateFrame("Button", nil, box, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", box, "TOPRIGHT", 2, 2)
        close:SetScript("OnClick", hide)
        box:SetScript("OnMouseDown", function()
            edit:SetFocus()
            edit:HighlightText()
        end)
        box.edit = edit
        box.catcher = catcher
        self.copyNameBox = box
    end
    box._copyNoted = nil
    box.edit:SetText(name)
    box.catcher:Show()
    box:Show()
    if box.Raise then
        box:Raise()
    end
    -- The menu click clears focus after this returns. Take it back once that
    -- click is finished, and again a moment later in case the menu wins.
    local edit = box.edit
    local function focus()
        if not box:IsShown() then
            return
        end
        edit:SetFocus()
        edit:HighlightText()
    end
    C_Timer.After(0, focus)
    C_Timer.After(0.1, focus)
end

function GQ.Log:ShowHuntRowMenu(entry)
    if not entry or not entry.id or not UIDropDownMenu_Initialize or not ToggleDropDownMenu then
        return
    end
    if not GQ.Log.huntRowMenu then
        GQ.Log.huntRowMenu = CreateFrame("Frame", "GearQuestHuntRowMenu", UIParent, "UIDropDownMenuTemplate")
    end
    local tracked = GetHuntStatus(entry.id) == "tracked"
    local hasSpot = GQ.Map and GQ.Map.HasSpot and GQ.Map:HasSpot(entry) and true or false
    UIDropDownMenu_Initialize(GQ.Log.huntRowMenu, function()
        local function add(text, func, disabled)
            local info = UIDropDownMenu_CreateInfo()
            info.text = text
            info.notCheckable = true
            info.disabled = disabled and true or nil
            info.func = func
            UIDropDownMenu_AddButton(info)
        end
        add(tracked and L["Untrack"] or L["Track"], function()
            if tracked then
                GQ.Log:RequestUntrackHunt(entry.id)
            else
                GQ.Log:TrackHunt(entry.id)
            end
        end)
        local craft = GQ.Log.CraftedProfession and GQ.Log:CraftedProfession(entry)
        if craft and craft ~= "" then
            local ordered = GQ.Log.CraftingOrderIndex and GQ.Log:CraftingOrderIndex(entry)
            add(ordered and L["Remove order"] or L["Add order"], function()
                GQ.Log:ToggleCraftingOrder(entry)
            end)
        end
        add(L["Copy name"], function()
            GQ.Log:CopyHuntName(entry)
        end)
        add(L["Show on map"], function()
            if hasSpot and GQ.Map and GQ.Map.Show then
                GQ.Map:Show(entry)
            end
        end, not hasSpot)
    end, "MENU")
    -- The same mouse-up that opened the row would close the menu.
    C_Timer.After(0, function()
        if not GQ.Log.huntRowMenu then
            return
        end
        ToggleDropDownMenu(1, nil, GQ.Log.huntRowMenu, "cursor", 0, 0)
    end)
end

local function CreateRewardItemButton(parent, name)
    local button = CreateFrame("Button", name, parent)
    button:SetHeight(REWARD_ICON_SIZE)
    button:SetWidth(REWARD_ICON_SIZE + REWARD_NAME_MIN_WIDTH)

    local iconFrame = CreateFrame("Frame", nil, button)
    iconFrame:SetSize(REWARD_ICON_SIZE, REWARD_ICON_SIZE)
    iconFrame:SetPoint("LEFT", button, "LEFT", 0, 0)
    iconFrame:EnableMouse(false)

    button.icon = iconFrame:CreateTexture(nil, "ARTWORK")
    button.icon:SetAllPoints(iconFrame)

    -- The quest log keeps the reward name white and paints rarity on the icon.
    local iconBorder = iconFrame:CreateTexture(nil, "OVERLAY")
    iconBorder:SetTexture("Interface\\Common\\WhiteIconFrame")
    iconBorder:SetAllPoints(iconFrame)
    iconBorder:Hide()
    button.iconBorder = iconBorder

    local foreverMark = CreateFrame("Frame", nil, button)
    foreverMark:SetSize(REWARD_ICON_SIZE, REWARD_ICON_SIZE)
    foreverMark:SetPoint("LEFT", button, "RIGHT", 12, 0)
    foreverMark:EnableMouse(true)
    foreverMark:Hide()
    local foreverTex = foreverMark:CreateTexture(nil, "ARTWORK")
    foreverTex:SetAllPoints()
    foreverTex:SetTexture("Interface\\AddOns\\" .. tostring(ADDON_NAME) .. "\\Art\\GQ-ForeverMark.png")
    foreverMark:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["New in Forever"])
        GameTooltip:Show()
    end)
    foreverMark:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    button.foreverMark = foreverMark

    button.nameBg = button:CreateTexture(nil, "BACKGROUND")
    button.nameBg:SetPoint("LEFT", iconFrame, "RIGHT", 0, 0)
    button.nameBg:SetPoint("RIGHT", button, "RIGHT", 0, 0)
    button.nameBg:SetPoint("TOP", button, "TOP", 0, 0)
    button.nameBg:SetPoint("BOTTOM", button, "BOTTOM", 0, 0)
    button.nameBg:SetColorTexture(0, 0, 0, 0.68)

    button.name = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    button.name:SetPoint("LEFT", button.nameBg, "LEFT", 8, 0)
    button.name:SetPoint("RIGHT", button.nameBg, "RIGHT", -10, 0)
    button.name:SetJustifyH("LEFT")
    button.name:SetWordWrap(false)
    button.name:SetTextColor(1, 1, 1)

    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    button:SetScript("OnEnter", function(self)
        if not self.entry and not self.itemId then
            return
        end
        local entry = self.entry or { itemId = self.itemId }
        if GQ.Data and GQ.Data.ShowEntryItemTooltip then
            GQ.Data:ShowEntryItemTooltip(GameTooltip, self, entry, "ANCHOR_RIGHT")
        else
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink("item:" .. self.itemId)
            GameTooltip:Show()
        end
        ShowEquippedCompare(entry)
    end)

    button:SetScript("OnLeave", function()
        HideItemTooltip()
    end)

    button:SetScript("OnClick", function(self)
        local entry = self.entry or (self.itemId and { itemId = self.itemId })
        if entry and TryHandleModifiedItemClick(entry) then
            HideItemTooltip()
        end
    end)

    return button
end

local function CreateFontStringWithFallback(parent, candidates)
    local created
    for _, font in ipairs(candidates) do
        local ok, made = pcall(parent.CreateFontString, parent, nil, "ARTWORK", font)
        if ok and made then
            created = made
            break
        end
    end
    if not created then
        created = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    end
    return GQ:CalmFont(created)
end

local function CreateSettingTitle(parent, detail)
    local fs
    if detail and detail._gqTooltipsPanel then
        fs = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        if GQ.CalmFont then
            GQ:CalmFont(fs)
        end
        fs:SetTextColor(1, 0.95, 0.85)
    else
        fs = CreateFontStringWithFallback(parent, QUEST_DETAIL_TITLE_FONTS)
        fs:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    end
    if fs.SetJustifyH then
        fs:SetJustifyH("LEFT")
    end
    return fs
end

local function CreateSettingHint(parent, detail)
    local fs
    if detail and detail._gqTooltipsPanel then
        fs = parent:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        if GQ.CalmFont then
            GQ:CalmFont(fs)
        end
        fs:SetTextColor(0.78, 0.75, 0.7)
    else
        fs = CreateFontStringWithFallback(parent, SETTINGS_NOTE_FONTS)
        fs:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
    end
    if fs.SetJustifyH then
        fs:SetJustifyH("LEFT")
    end
    if fs.SetWordWrap then
        fs:SetWordWrap(true)
    end
    return fs
end

local PARCHMENT_TEXTURE = "Interface\\AddOns\\" .. tostring(ADDON_NAME) .. "\\Textures\\GQ-Parchment.png"
local SHAMAN_LOG_SCENE = "Interface\\AddOns\\" .. tostring(ADDON_NAME) .. "\\Art\\GQ-LogScene-Shaman.png"
local SHAMAN_LOG_VIGNETTE = "Interface\\AddOns\\" .. tostring(ADDON_NAME) .. "\\Art\\GQ-LogScene-Vignette.png"
local SHAMAN_LIST_SHADE = "Interface\\AddOns\\" .. tostring(ADDON_NAME) .. "\\Art\\GQ-ListShade.png"
local SHAMAN_PARCHMENT_ALPHA = 0.72

local function LogSceneArt(file)
    return "Interface\\AddOns\\" .. tostring(ADDON_NAME) .. "\\Art\\" .. file
end

local function ApplyParchmentBackground(parent)
    if parent.parchmentApplied then
        return
    end
    parent.parchmentApplied = true

    local parchment = parent:CreateTexture(nil, "BACKGROUND", nil, 0)
    parchment:SetTexture(PARCHMENT_TEXTURE)
    parchment:SetAllPoints()
    parent.gqParchment = parchment
    -- Stretch once so clean top/left and worn bottom/right stay anchored to the panel.
end

local function ApplyFill(parent, color)
    if not parent.blackBg then
        local bg = parent:CreateTexture(nil, "BACKGROUND", nil, -8)
        bg:SetAllPoints()
        parent.blackBg = bg
    end
    parent.blackBg:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
end

local function ApplyBlackBackground(parent)
    ApplyFill(parent, LIST_BG)
end

local function ApplyPanelBackground(parent)
    ApplyFill(parent, PANEL_BG)
end

local function EnsureBackdrop(frame)
    if not frame then
        return false
    end
    if frame.SetBackdrop then
        return true
    end
    if Mixin and BackdropTemplateMixin then
        Mixin(frame, BackdropTemplateMixin)
        if frame.OnBackdropLoaded then
            pcall(frame.OnBackdropLoaded, frame)
        end
    end
    return frame.SetBackdrop ~= nil
end

local function ApplyDrawnGoldBorder(frame)
    if frame.gqBorderTop then
        return
    end
    local function makeEdge()
        local tex = frame:CreateTexture(nil, "OVERLAY")
        tex:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.95)
        return tex
    end
    frame.gqBorderTop = makeEdge()
    frame.gqBorderTop:SetHeight(1)
    frame.gqBorderTop:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    frame.gqBorderTop:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    frame.gqBorderBottom = makeEdge()
    frame.gqBorderBottom:SetHeight(1)
    frame.gqBorderBottom:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    frame.gqBorderBottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    frame.gqBorderLeft = makeEdge()
    frame.gqBorderLeft:SetWidth(1)
    frame.gqBorderLeft:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    frame.gqBorderLeft:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    frame.gqBorderRight = makeEdge()
    frame.gqBorderRight:SetWidth(1)
    frame.gqBorderRight:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    frame.gqBorderRight:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
end

local function ApplyMetalEdge(frame, edgeSize)
    if not frame then
        return
    end
    if not EnsureBackdrop(frame) then
        ApplyDrawnGoldBorder(frame)
        return
    end
    frame:SetBackdrop({
        edgeFile = METAL_EDGE,
        tile = true,
        tileSize = 16,
        edgeSize = edgeSize or 16,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    if frame.SetBackdropBorderColor then
        frame:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 1)
    end
end

local function HideRegion(obj)
    if obj and obj.Hide then
        obj:Hide()
    end
end

local SetupQuestLogPortrait

local function HideDefaultFrameArt(frame)
    if not frame then
        return
    end

    -- Keep PortraitFrame metal (NineSlice) and the circular portrait well.
    -- Strip only interior fills so the panel can be tinted warmer.
    for _, key in ipairs({
        "Bg", "TitleBg", "TopTileStreaks", "Inset",
    }) do
        HideRegion(frame[key])
    end

    local name = frame.GetName and frame:GetName()
    if name then
        for _, suffix in ipairs({
            "TitleBg", "Bg", "TopTileStreaks", "Inset",
        }) do
            HideRegion(_G[name .. suffix])
        end
    end

    if frame.gqBookIcon then
        frame.gqBookIcon:Hide()
    end
    if frame.gqHeaderBar then
        frame.gqHeaderBar:Hide()
    end
    if frame.gqOuterBorder then
        frame.gqOuterBorder:Hide()
    end
end

local PORTRAIT_NINESLICE_LAYOUTS = {
    "PortraitFrameTemplate",
    "PortraitFrameTemplateMinimizable",
}

local function HideNineSliceCenter(container)
    if container and container.Center then
        container.Center:SetAlpha(0)
        HideRegion(container.Center)
    end
end

local function TryApplyPortraitFrameLayout(container)
    if not container or not NineSliceUtil then
        return false
    end
    local apply = NineSliceUtil.ApplyLayout
    local applyByName = NineSliceUtil.ApplyLayoutByName
    if not apply and not applyByName then
        return false
    end

    for _, layoutName in ipairs(PORTRAIT_NINESLICE_LAYOUTS) do
        if applyByName then
            local ok = pcall(applyByName, container, layoutName)
            if ok then
                HideNineSliceCenter(container)
                return true
            end
        end
        if apply and NineSliceLayouts and NineSliceLayouts[layoutName] then
            local ok = pcall(apply, container, NineSliceLayouts[layoutName])
            if ok then
                HideNineSliceCenter(container)
                return true
            end
        end
    end
    return false
end

local function GetFrameTitle(frame)
    if frame.TitleContainer and frame.TitleContainer.TitleText then
        return frame.TitleContainer.TitleText
    end
    if frame.TitleText then
        return frame.TitleText
    end
    local name = frame.GetName and frame:GetName()
    return name and _G[name .. "TitleText"] or nil
end

local function EnsurePortraitBorderMetal(frame)
    if not frame then
        return
    end

    local ns = frame.NineSlice
    if ns then
        ns:Show()
        if ns.SetFrameLevel then
            -- Above the portrait face so the TopLeftCorner ring matches the window edge.
            ns:SetFrameLevel((frame:GetFrameLevel() or 1) + 3)
        end
        local corner = ns.TopLeftCorner
        if corner then
            corner:Show()
            corner:SetAlpha(1)
        end
    end

    if frame.gqPortraitBorderRing then
        frame.gqPortraitBorderRing:Hide()
    end
end

local function GetFrameCloseButton(frame)
    if frame.CloseButton then
        return frame.CloseButton
    end
    local name = frame.GetName and frame:GetName()
    return name and _G[name .. "CloseButton"] or nil
end

local function ApplyOuterWindowBorder(frame)
    if not frame then
        return
    end

    if frame.gqOuterBorder then
        frame.gqOuterBorder:Hide()
    end
    if frame.gqHeaderBar then
        frame.gqHeaderBar:Hide()
    end

    local ns = frame.NineSlice
    local hasMetal = false
    if ns then
        ns:Show()
        ns:SetFrameLevel((frame:GetFrameLevel() or 1) + 2)
        TryApplyPortraitFrameLayout(ns)
        HideNineSliceCenter(ns)
        hasMetal = ns.TopLeftCorner or ns.TopEdge or ns.LeftEdge
    else
        hasMetal = TryApplyPortraitFrameLayout(frame)
        HideNineSliceCenter(frame)
    end

    if not hasMetal then
        if not frame.gqOuterBorder then
            local ok, created = pcall(CreateFrame, "Frame", nil, frame, "BackdropTemplate")
            frame.gqOuterBorder = (ok and created) or CreateFrame("Frame", nil, frame)
            frame.gqOuterBorder:SetAllPoints(frame)
            frame.gqOuterBorder:EnableMouse(false)
        end
        frame.gqOuterBorder:Show()
        frame.gqOuterBorder:SetFrameLevel((frame:GetFrameLevel() or 1) + 2)
        ApplyMetalEdge(frame.gqOuterBorder, 16)
    end

    EnsurePortraitBorderMetal(frame)

    if frame.OverlayElements and frame.OverlayElements.Show then
        frame.OverlayElements:Show()
    end

    local close = GetFrameCloseButton(frame)
    if close then
        close:SetParent(frame)
        close:ClearAllPoints()
        close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -6, 1)
        if close.SetFrameLevel then
            close:SetFrameLevel((frame:GetFrameLevel() or 1) + 10)
        end
        close:Show()
    end
end

local function ApplyModernChrome(frame)
    if not frame then
        return
    end

    HideDefaultFrameArt(frame)
    ApplyPanelBackground(frame)
    ApplyOuterWindowBorder(frame)
    if SetupQuestLogPortrait then
        SetupQuestLogPortrait(frame)
    end

    local title = GetFrameTitle(frame)
    if frame.TitleContainer then
        frame.TitleContainer:Show()
        frame.TitleContainer:ClearAllPoints()
        frame.TitleContainer:SetPoint("TOPLEFT", frame, "TOPLEFT", 58, -1)
        frame.TitleContainer:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -30, -1)
        frame.TitleContainer:SetHeight(22)
    end
    if title then
        if frame.TitleContainer then
            title:SetParent(frame.TitleContainer)
            title:ClearAllPoints()
            title:SetPoint("CENTER", frame.TitleContainer, "CENTER", 0, 0)
        else
            title:SetParent(frame)
            title:ClearAllPoints()
            title:SetPoint("TOP", frame, "TOP", 0, -12)
        end
        if title.SetJustifyH then
            title:SetJustifyH("CENTER")
        end
        title:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
        title:Show()
    end

    if frame.gqHeaderLine then
        frame.gqHeaderLine:Hide()
    end
end

local function StripDefaultButtonArt(btn)
    if not btn then
        return
    end
    local getters = {
        btn.GetNormalTexture,
        btn.GetPushedTexture,
        btn.GetHighlightTexture,
        btn.GetDisabledTexture,
    }
    for _, getter in ipairs(getters) do
        if getter then
            HideRegion(getter(btn))
        end
    end
    local name = btn.GetName and btn:GetName()
    if name then
        for _, part in ipairs({
            "Left", "Middle", "Right",
            "LeftDisabled", "MiddleDisabled", "RightDisabled",
            "HighlightLeft", "HighlightMiddle", "HighlightRight",
        }) do
            HideRegion(_G[name .. part])
        end
    end
end

local function BackdropFrameTemplate()
    if BackdropTemplateMixin then
        return "BackdropTemplate"
    end
    return nil
end

local function HideTabEdges(btn)
    if not btn then
        return
    end
    for _, key in ipairs({ "gqEdgeTop", "gqEdgeBottom", "gqEdgeLeft", "gqEdgeRight" }) do
        if btn[key] then
            btn[key]:Hide()
        end
    end
end

local function EnsureTabChrome(btn)
    if not btn then
        return
    end
    if not btn.gqFill then
        btn.gqFill = btn:CreateTexture(nil, "BACKGROUND")
        btn.gqFill:SetAllPoints()
    end
    if not btn.gqOpenCover then
        local cover = btn:CreateTexture(nil, "OVERLAY")
        cover:SetDrawLayer("OVERLAY", 7)
        btn.gqOpenCover = cover
    end
    HideTabEdges(btn)
end

local function LayoutOpenCover(btn, opts, fill, edgeSize)
    local cover = btn.gqOpenCover
    if not cover then
        return
    end
    cover:SetColorTexture(fill[1], fill[2], fill[3], fill[4] or 1)
    cover:ClearAllPoints()
    local coverSize = math.max(3, math.floor(edgeSize * 0.7))
    if opts.hideLeft then
        cover:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
        cover:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 0, 0)
        cover:SetWidth(coverSize)
        cover:Show()
    elseif opts.hideBottom then
        -- Just inside the side metal, so the opening meets the borders.
        cover:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 2, 0)
        cover:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 0)
        cover:SetHeight(edgeSize)
        cover:SetDrawLayer("OVERLAY", 5)
        cover:Show()
    else
        cover:Hide()
    end
end

local function LayoutTabChrome(btn, opts)
    if not btn then
        return
    end

    EnsureTabChrome(btn)
    opts = opts or {}
    local fill = opts.fill or LIST_BG
    local border = opts.border or GOLD
    local edgeSize = opts.edgeSize or TAB_BORDER_EDGE
    local thick = opts.thick or 1

    if EnsureBackdrop(btn) then
        if btn.gqFill then
            btn.gqFill:Hide()
        end
        HideTabEdges(btn)
        btn:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = METAL_EDGE,
            tile = true,
            tileSize = 8,
            edgeSize = edgeSize,
            insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
        if btn.SetBackdropColor then
            btn:SetBackdropColor(fill[1], fill[2], fill[3], fill[4] or 1)
        end
        if btn.SetBackdropBorderColor then
            btn:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 1)
        end
        LayoutOpenCover(btn, opts, fill, edgeSize)
        return
    end

    if btn.gqFill then
        btn.gqFill:Show()
        btn.gqFill:SetColorTexture(fill[1], fill[2], fill[3], fill[4] or 1)
    end

    local function ensureEdge(key)
        if not btn[key] then
            btn[key] = btn:CreateTexture(nil, "OVERLAY")
        end
        return btn[key]
    end

    local function paint(edge, shown)
        if not edge then
            return
        end
        edge:SetColorTexture(border[1], border[2], border[3], border[4] or 1)
        if shown then
            edge:Show()
        else
            edge:Hide()
        end
    end

    local top = ensureEdge("gqEdgeTop")
    top:ClearAllPoints()
    top:SetHeight(thick)
    top:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
    top:SetPoint("TOPRIGHT", btn, "TOPRIGHT", 0, 0)
    paint(top, not opts.hideTop)

    local bottom = ensureEdge("gqEdgeBottom")
    bottom:ClearAllPoints()
    bottom:SetHeight(thick)
    bottom:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 0, 0)
    bottom:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 0, 0)
    paint(bottom, not opts.hideBottom)

    local left = ensureEdge("gqEdgeLeft")
    left:ClearAllPoints()
    left:SetWidth(thick)
    left:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 0, 0)
    paint(left, not opts.hideLeft)

    local right = ensureEdge("gqEdgeRight")
    right:ClearAllPoints()
    right:SetWidth(thick)
    right:SetPoint("TOPRIGHT", btn, "TOPRIGHT", 0, 0)
    right:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 0, 0)
    paint(right, not opts.hideRight)

    LayoutOpenCover(btn, opts, fill, thick + 2)
end

local function StyleGoldTab(btn, selected)
    if not btn then
        return
    end

    StripDefaultButtonArt(btn)
    btn:EnableMouse(true)
    if btn.SetEnabled then
        btn:SetEnabled(true)
    end

    if btn.gqTabBg then
        btn.gqTabBg:Hide()
    end
    if btn.gqTabTop then
        btn.gqTabTop:Hide()
    end
    if btn.gqTabBottom then
        btn.gqTabBottom:Hide()
    end

    local fs = btn:GetFontString()
    if not fs then
        fs = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        fs:SetPoint("CENTER")
        btn:SetFontString(fs)
    end
    fs:Show()

    if selected then
        btn:SetHeight(TAB_HEIGHT)
        LayoutTabChrome(btn, {
            fill = LIST_BG,
            border = GOLD,
            hideBottom = true,
            edgeSize = FILTER_BORDER_EDGE,
        })
        fs:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    else
        btn:SetHeight(TAB_HEIGHT)
        LayoutTabChrome(btn, {
            fill = { 0.05, 0.05, 0.05, 1 },
            border = GOLD_DIM,
            hideBottom = false,
            edgeSize = FILTER_BORDER_EDGE,
        })
        fs:SetTextColor(GOLD_DIM[1], GOLD_DIM[2], GOLD_DIM[3])
    end

    if btn.gqOpenMask then
        btn.gqOpenMask:Hide()
    end

    if not btn.gqHover then
        local hover = btn:CreateTexture(nil, "ARTWORK", nil, 6)
        hover:SetPoint("TOPLEFT", btn, "TOPLEFT", 2, -2)
        hover:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
        hover:SetBlendMode("BLEND")
        hover:SetColorTexture(0.90, 0.75, 0.28, 0.14)
        hover:Hide()
        btn.gqHover = hover
        btn:HookScript("OnEnter", function(self)
            if self.gqHover then
                self.gqHover:Show()
            end
        end)
        btn:HookScript("OnLeave", function(self)
            if self.gqHover then
                self.gqHover:Hide()
            end
        end)
    end
    -- The open bottom edge sits above ARTWORK. Lift the wash over it, then the label.
    if btn.gqHover then
        btn.gqHover:SetDrawLayer("OVERLAY", 6)
    end
    if fs.SetWordWrap then
        fs:SetWordWrap(false)
    end
    if GQ.FitCalmFont then
        GQ:FitCalmFont(fs, (btn:GetWidth() or FILTER_TAB_WIDTH) - 14, 8)
    end
    if fs.SetDrawLayer then
        fs:SetDrawLayer("OVERLAY", 7)
    end
end

local function CreateGoldTab(parent, name, label, width)
    local btn = CreateFrame("Button", name, parent, BackdropFrameTemplate())
    btn:SetSize(width, TAB_HEIGHT)
    local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fs:SetPoint("CENTER")
    fs:SetText(label)
    btn:SetFontString(fs)
    StyleGoldTab(btn, false)
    return btn
end

local function StyleHandleTab(btn, selected)
    if not btn then
        return
    end

    StripDefaultButtonArt(btn)
    btn:EnableMouse(true)
    if btn.SetEnabled then
        btn:SetEnabled(true)
    end
    btn:SetSize(SIDE_TAB_WIDTH, SIDE_TAB_HEIGHT)

    local fs = btn:GetFontString()
    if fs then
        fs:Hide()
    end
    if btn.gqTabBg then
        btn.gqTabBg:Hide()
    end
    if btn.gqTabTop then
        btn.gqTabTop:Hide()
    end
    if btn.gqTabBottom then
        btn.gqTabBottom:Hide()
    end
    if btn.gqTabRight then
        btn.gqTabRight:Hide()
    end

    if btn.gqMetalHost then
        btn.gqMetalHost:Hide()
    end
    if btn.gqHandleFill then
        btn.gqHandleFill:Hide()
    end
    for _, key in ipairs({
        "gqMetalTL", "gqMetalTR", "gqMetalBL", "gqMetalBR",
        "gqMetalTop", "gqMetalBottom", "gqMetalLeft", "gqMetalRight",
    }) do
        if btn[key] then
            btn[key]:Hide()
        end
    end

    if not btn.gqIcon then
        btn.gqIcon = btn:CreateTexture(nil, "OVERLAY")
    end
    btn.gqIcon:SetDrawLayer("OVERLAY", 6)
    btn.gqIcon:ClearAllPoints()
    btn.gqIcon:SetSize(SIDE_TAB_ICON_SIZE, SIDE_TAB_ICON_SIZE)
    btn.gqIcon:SetPoint("CENTER", btn, "CENTER", 0, 0)
    if btn.gqIconPath then
        btn.gqIcon:SetTexture(btn.gqIconPath)
    end
    btn.gqIcon:Show()

    if selected then
        LayoutTabChrome(btn, {
            fill = PANEL_BG,
            border = FRAME_METAL,
            hideLeft = true,
            edgeSize = FILTER_BORDER_EDGE,
        })
        btn.gqIcon:SetVertexColor(1, 1, 1, 1)
    else
        LayoutTabChrome(btn, {
            fill = { 0.05, 0.04, 0.03, 1 },
            border = FRAME_METAL,
            hideLeft = true,
            edgeSize = FILTER_BORDER_EDGE,
        })
        btn.gqIcon:SetVertexColor(0.55, 0.50, 0.42, 1)
    end

    if not btn.gqEdgeGlow then
        local glow = btn:CreateTexture(nil, "ARTWORK", nil, 4)
        glow:SetAllPoints()
        glow:SetTexture(HANDLE_ART.glow)
        glow:SetBlendMode("BLEND")
        glow:Hide()
        btn.gqEdgeGlow = glow
    end
end

local function CreateHandleTab(parent, name, label, iconPath)
    local btn = CreateFrame("Button", name, parent, BackdropFrameTemplate())
    btn:SetSize(SIDE_TAB_WIDTH, SIDE_TAB_HEIGHT)
    btn.gqLabel = label
    btn.gqIconPath = iconPath
    StyleHandleTab(btn, false)
    btn:SetScript("OnEnter", function(self)
        if self.gqEdgeGlow then
            self.gqEdgeGlow:Show()
        end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(self.gqLabel or "", 1, 1, 1)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function(self)
        if self.gqEdgeGlow then
            self.gqEdgeGlow:Hide()
        end
        GameTooltip:Hide()
    end)
    return btn
end

local function GetScrollRange(scroll)
    if not scroll then
        return 0
    end
    if scroll.GetVerticalScrollRange then
        local range = scroll:GetVerticalScrollRange()
        if range and range > 0 then
            return range
        end
    end
    local scrollName = scroll.GetName and scroll:GetName()
    local bar = scroll.ScrollBar or (scrollName and _G[scrollName .. "ScrollBar"])
    if bar and bar.GetMinMaxValues then
        local minVal, maxVal = bar:GetMinMaxValues()
        return math.max(0, (maxVal or 0) - (minVal or 0))
    end
    return 0
end

local function ScrollFrameOnMouseWheel(scroll, delta)
    if not scroll or not scroll.IsShown or not scroll:IsShown() then
        return
    end

    local range = GetScrollRange(scroll)
    if not range or range <= 0 then
        return
    end

    local current = 0
    if scroll.GetVerticalScroll then
        current = scroll:GetVerticalScroll() or 0
    end
    local dest = current - (delta * WHEEL_STEP)
    if dest < 0 then
        dest = 0
    elseif dest > range then
        dest = range
    end

    if scroll.SetVerticalScroll then
        scroll:SetVerticalScroll(dest)
    end

    local log = _G.GearQuest and _G.GearQuest.Log
    if log and log.frame and scroll == log.frame.scroll and log.ClampListRowMouse then
        log:ClampListRowMouse()
    end

    local scrollName = scroll.GetName and scroll:GetName()
    local bar = scroll.ScrollBar or (scrollName and _G[scrollName .. "ScrollBar"])
    if bar and bar.SetValue then
        bar:SetValue(dest)
    end
end

local function ApplyScrollBarVisibility(scroll)
    if not scroll then
        return
    end
    local scrollName = scroll.GetName and scroll:GetName()
    local bar = scroll.ScrollBar or (scrollName and _G[scrollName .. "ScrollBar"])
    if not bar then
        return
    end
    if GetScrollRange(scroll) > 0 then
        bar:Show()
    else
        if scroll.SetVerticalScroll then
            scroll:SetVerticalScroll(0)
        end
        if bar.SetValue then
            bar:SetValue(0)
        end
        bar:Hide()
    end
end

function GQ.Log:ApplyTooltipsScrollBars(panel)
    if not panel then
        return
    end
    if self.UpdateTooltipsSlimScrollBar then
        self:UpdateTooltipsSlimScrollBar(panel.leftScroll)
        self:UpdateTooltipsSlimScrollBar(panel.rightScroll)
        return
    end
    ApplyScrollBarVisibility(panel.leftScroll)
    ApplyScrollBarVisibility(panel.rightScroll)
    if self.StyleTooltipsSlimScrollBar then
        self:StyleTooltipsSlimScrollBar(panel.leftScroll)
        self:StyleTooltipsSlimScrollBar(panel.rightScroll)
    end
end

local function WireLogWindowMouseWheel(frame)
    if not frame or not frame.EnableMouseWheel then
        return
    end
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel", function(self, delta)
        local log = _G.GearQuest and _G.GearQuest.Log
        if not log then
            return
        end
        local page = log:GetPageTab()
        if page == "lookup" then
            if self.detailBg and self.detailBg.IsMouseOver and self.detailBg:IsMouseOver() then
                ScrollFrameOnMouseWheel(self.detailScroll, delta)
            elseif self.lookupInset and self.lookupInset.IsMouseOver and self.lookupInset:IsMouseOver() then
                ScrollFrameOnMouseWheel(self.lookupScroll, delta)
            end
            return
        end
        if page == "simulator" then
            if self.simDetail and self.simDetail.IsMouseOver and self.simDetail:IsMouseOver() then
                ScrollFrameOnMouseWheel(self.simScroll, delta)
            end
            return
        end
        if page ~= "log" then
            return
        end
        if self.detailBg and self.detailBg.IsMouseOver and self.detailBg:IsMouseOver() then
            ScrollFrameOnMouseWheel(self.detailScroll, delta)
        else
            ScrollFrameOnMouseWheel(self.scroll, delta)
        end
    end)
end

local function WireMouseWheel(frame, scroll)
    if not frame or not scroll or not frame.EnableMouseWheel then
        return
    end
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel", function(_, delta)
        ScrollFrameOnMouseWheel(scroll, delta)
    end)
end

local function LayoutColumnScroll(scroll, host, bottomPad)
    if not scroll or not host then
        return
    end

    scroll:SetParent(host)
    scroll:ClearAllPoints()
    scroll:SetPoint("TOPLEFT", host, "TOPLEFT", PANEL_INSET, -PANEL_INSET)
    scroll:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -(PANEL_INSET + SCROLLBAR_WIDTH + 6), bottomPad or PANEL_INSET)

    local scrollName = scroll.GetName and scroll:GetName()
    local bar = scrollName and _G[scrollName .. "ScrollBar"]
    if bar then
        if bar.gqTrackBg then
            bar.gqTrackBg:Hide()
        end
        -- Keep the bar parented to the scroll frame so UIPanelScrollBar OnValueChanged works.
        if bar.SetFrameLevel then
            bar:SetFrameLevel(scroll:GetFrameLevel() + 5)
        end
        ApplyScrollBarVisibility(scroll)
    end

    if scrollName then
        for _, suffix in ipairs({ "Top", "Bottom", "Middle" }) do
            local tex = _G[scrollName .. suffix]
            if tex and tex.Show then
                tex:Show()
            end
        end
    end

    WireMouseWheel(scroll, scroll)
    WireMouseWheel(host, scroll)
    if scroll.GetScrollChild then
        WireMouseWheel(scroll:GetScrollChild(), scroll)
    end
end

local function CreateSectionDivider(parent)
    local divider = CreateFrame("Frame", nil, parent)
    divider:SetHeight(SECTION_DIVIDER_HEIGHT)

    local top = divider:CreateTexture(nil, "ARTWORK")
    top:SetPoint("TOPLEFT", divider, "TOPLEFT", 0, 0)
    top:SetPoint("TOPRIGHT", divider, "TOPRIGHT", 0, 0)
    top:SetHeight(1)
    top:SetColorTexture(0.62, 0.54, 0.36, 1)

    local bottom = divider:CreateTexture(nil, "ARTWORK")
    bottom:SetPoint("BOTTOMLEFT", divider, "BOTTOMLEFT", 0, 0)
    bottom:SetPoint("BOTTOMRIGHT", divider, "BOTTOMRIGHT", 0, 0)
    bottom:SetHeight(1)
    bottom:SetColorTexture(0.22, 0.19, 0.14, 1)

    return divider
end

local function EnableClipping(frame)
    if frame and frame.SetClipsChildren then
        frame:SetClipsChildren(true)
    end
end

local function ConfigurePanelScrollBar(scroll)
    if not scroll or not scroll.GetName then
        return
    end

    local scrollBar = _G[scroll:GetName() .. "ScrollBar"]
    if scrollBar then
        if scrollBar.gqTrackBg then
            scrollBar.gqTrackBg:Hide()
        end
        scrollBar:Show()
    end
end

local function LayoutDetailScroll(frame)
    if not frame or not frame.detailScroll or not frame.detailBg then
        return
    end

    LayoutColumnScroll(frame.detailScroll, frame.detailBg, DETAIL_BUTTON_BAND)
    local log = _G.GearQuest and _G.GearQuest.Log
    if log and log.GetPageTab and log:GetPageTab() == "simulator" then
        frame.detailScroll:Hide()
        local bar = frame.detailScroll.GetName and _G[frame.detailScroll:GetName() .. "ScrollBar"]
        if bar then
            bar:Hide()
        end
    else
        frame.detailScroll:Show()
    end
end

local function CreatePanelScrollFrame(name, parent)
    local scrollOk, scroll = pcall(CreateFrame, "ScrollFrame", name, parent, "UIPanelScrollFrameTemplate")
    if not scrollOk or not scroll then
        scroll = CreateFrame("ScrollFrame", name, parent)
    end

    return scroll
end

local function UpdateScrollChildRect(scroll)
    if not scroll then
        return
    end
    if scroll.UpdateScrollChildRect then
        scroll:UpdateScrollChildRect()
    elseif _G.ScrollFrame_UpdateScrollChildRect then
        ScrollFrame_UpdateScrollChildRect(scroll)
    end
end

local function SetFrameTitle(frame, text)
    if frame.TitleText then
        frame.TitleText:SetText(text)
        return
    end
    local title = frame:GetName() and _G[frame:GetName() .. "TitleText"]
    if title then
        title:SetText(text)
    end
end

local function GearQuestWindowTitle()
    local version = (GQ and GQ.VERSION) or ""
    if version == "" then
        return "GearQuest Forever"
    end
    return "GearQuest Forever v" .. version
end

local function GetPortraitTexture(frame)
    if not frame then
        return nil
    end

    if frame.portrait then
        return frame.portrait
    end
    local container = frame.PortraitContainer or (frame.GetName and _G[frame:GetName() .. "PortraitContainer"])
    if container and container.portrait then
        return container.portrait
    end
    if container and container.GetName then
        local named = _G[container:GetName() .. "Portrait"]
        if named then
            return named
        end
    end

    if frame.GetName then
        return _G[frame:GetName() .. "Portrait"]
    end
    return nil
end

local CIRCLE_MASKS = {
    "Interface\\Masks\\CircleMaskScalable",
    "Interface\\CharacterFrame\\TempPortraitAlphaMask",
}

local function CollectPortraitMasks(tex, owner)
    local masks = {}
    local seen = {}
    local function add(mask)
        if mask and not seen[mask] then
            seen[mask] = true
            masks[#masks + 1] = mask
        end
    end
    if owner then
        add(owner.CircleMask)
    end
    add(tex.gqCircleMask)
    local okCount, count = pcall(function()
        return tex.GetNumMaskTextures and tex:GetNumMaskTextures()
    end)
    if okCount and count and tex.GetMaskTexture then
        for i = 1, count do
            local okMask, mask = pcall(tex.GetMaskTexture, tex, i)
            if okMask then
                add(mask)
            end
        end
    end
    return masks
end

local function ApplyCircleMask(tex, owner)
    if not tex then
        return
    end
    if owner and owner.CircleMask and tex.AddMaskTexture then
        pcall(tex.AddMaskTexture, tex, owner.CircleMask)
        return
    end
    if tex.gqCircleMask or (owner and owner.CircleMask) then
        return
    end
    if not owner or not owner.CreateMaskTexture then
        return
    end
    for _, maskPath in ipairs(CIRCLE_MASKS) do
        local mask = owner:CreateMaskTexture()
        mask:SetAllPoints(tex)
        if pcall(mask.SetTexture, mask, maskPath) then
            tex:AddMaskTexture(mask)
            tex.gqCircleMask = mask
            return
        end
        HideRegion(mask)
    end
end

local function ApplyPortraitTexture(tex, texturePath, owner)
    if not tex or not texturePath then
        return
    end

    owner = owner or (tex.GetParent and tex:GetParent())
    local masks = CollectPortraitMasks(tex, owner)
    if tex.RemoveMaskTexture then
        for _, mask in ipairs(masks) do
            pcall(tex.RemoveMaskTexture, tex, mask)
        end
    end

    tex:Show()
    tex:SetTexture(texturePath)
    -- WoW TGA rows are bottom-up; flip V so the portrait is right-side up.
    -- SetTexCoord is illegal while a mask is attached (PortraitFrame CircleMask).
    pcall(tex.SetTexCoord, tex, 0, 1, 1, 0)

    local restored = false
    if tex.AddMaskTexture then
        for _, mask in ipairs(masks) do
            if pcall(tex.AddMaskTexture, tex, mask) then
                restored = true
            end
        end
    end
    if not restored then
        ApplyCircleMask(tex, owner)
    end
end

local function EnsureFallbackPortraitIcon(frame, container)
    if frame.gqPortraitIcon and frame.gqPortraitHolder then
        return frame.gqPortraitIcon, frame.gqPortraitHolder
    end

    local parent = container or frame
    local holder = CreateFrame("Frame", nil, parent)
    local icon = holder:CreateTexture(nil, "ARTWORK")
    frame.gqPortraitHolder = holder
    frame.gqPortraitIcon = icon
    return icon, holder
end

local function PlacePortraitOnFrame(region, frame)
    region:ClearAllPoints()
    region:SetSize(PORTRAIT_DISPLAY_SIZE, PORTRAIT_DISPLAY_SIZE)
    region:SetPoint("TOPLEFT", frame, "TOPLEFT", PORTRAIT_OFFSET_X, PORTRAIT_OFFSET_Y)
    if region.SetFrameLevel and frame.GetFrameLevel then
        -- Under PortraitFrame NineSlice (+3) so the same metal ring shows around the face.
        region:SetFrameLevel(frame:GetFrameLevel() + 1)
    end
    region:Show()
end

function SetupQuestLogPortrait(frame)
    if frame.gqBookIcon then
        frame.gqBookIcon:Hide()
    end
    if frame.gqHeaderBar then
        frame.gqHeaderBar:Hide()
    end

    local name = frame.GetName and frame:GetName()
    local container = frame.PortraitContainer or (name and _G[name .. "PortraitContainer"])
    if container then
        PlacePortraitOnFrame(container, frame)
    end

    if frame.portrait then
        frame.portrait:Show()
    end
    if name then
        local named = _G[name .. "Portrait"]
        if named and named.Show then
            named:Show()
        end
    end

    local tex = GetPortraitTexture(frame)
    if tex then
        if frame.gqPortraitHolder then
            frame.gqPortraitHolder:Hide()
        end
        if container then
            tex:ClearAllPoints()
            tex:SetAllPoints(container)
        else
            PlacePortraitOnFrame(tex, frame)
        end
        ApplyPortraitTexture(tex, PORTRAIT_TEXTURE, container or frame)
        EnsurePortraitBorderMetal(frame)
        return
    end

    local icon, holder = EnsureFallbackPortraitIcon(frame, frame)
    if holder:GetParent() ~= frame then
        holder:SetParent(frame)
    end
    PlacePortraitOnFrame(holder, frame)
    icon:ClearAllPoints()
    icon:SetAllPoints(holder)
    ApplyPortraitTexture(icon, PORTRAIT_TEXTURE, holder)
    holder:Show()
    EnsurePortraitBorderMetal(frame)
end

-- One scene file per class. Only the active class is SetTexture'd, so the
-- other eight stay on disk until that class (or its simulator) is shown.
local LOG_SCENE_TEXTURE = {
    DRUID = LogSceneArt("GQ-LogScene-Druid.png"),
    HUNTER = LogSceneArt("GQ-LogScene-Hunter.png"),
    MAGE = LogSceneArt("GQ-LogScene-Mage.png"),
    PALADIN = LogSceneArt("GQ-LogScene-Paladin.png"),
    PRIEST = LogSceneArt("GQ-LogScene-Priest.png"),
    ROGUE = LogSceneArt("GQ-LogScene-Rogue.png"),
    SHAMAN = SHAMAN_LOG_SCENE,
    WARLOCK = LogSceneArt("GQ-LogScene-Warlock.png"),
    WARRIOR = LogSceneArt("GQ-LogScene-Warrior.png"),
}

-- Pixel size of each scene file. The log is taller than these pictures, so
-- the visible window is a center crop. Nothing is scaled on one axis.
local LOG_SCENE_SIZE = {
    DRUID = { 1024, 572 },
    HUNTER = { 1024, 572 },
    MAGE = { 1024, 572 },
    PALADIN = { 1024, 572 },
    PRIEST = { 1024, 572 },
    ROGUE = { 1024, 559 },
    SHAMAN = { 1024, 512 },
    WARLOCK = { 1024, 572 },
    WARRIOR = { 1024, 572 },
}

local SIM_CLASS_ROW_SHADE = LogSceneArt("GQ-ClassRowShade.png")
local SIM_CLASS_ROW_PAD = 10
local SIM_CLASS_ROW_GAP = 1
local SIM_CLASS_FONTS = { "QuestFont_Super_Huge", "QuestFont_Huge", "QuestTitleFont", "GameFontNormalLarge" }

local function SimulatorClassInsetHeight(inset)
    local h = inset and inset.GetHeight and inset:GetHeight() or 0
    if h and h > 80 then
        return h
    end
    return (FRAME_HEIGHT - TAB_TOP_OFFSET) + LOG_SECTION_TOP - FOOTER_OFFSET
end

local function ApplySimClassRowCrop(tex, classFile, rowW, rowH)
    local size = LOG_SCENE_SIZE[classFile]
    if not size or not rowW or not rowH or rowW <= 1 or rowH <= 1 then
        tex:SetTexCoord(0, 1, 0, 1)
        return
    end
    local rowAspect = rowW / rowH
    local texAspect = size[1] / size[2]
    if rowAspect >= texAspect then
        local pad = (1 - (texAspect / rowAspect)) * 0.5
        tex:SetTexCoord(0, 1, pad, 1 - pad)
    else
        local pad = (1 - (rowAspect / texAspect)) * 0.5
        tex:SetTexCoord(pad, 1 - pad, 0, 1)
    end
end

local function ApplyLogSceneCrop(tex, frame, classFile)
    local size = classFile and LOG_SCENE_SIZE[classFile]
    local viewW = (frame:GetWidth() or 0) - 4
    local viewH = (frame:GetHeight() or 0) - 4
    if not size or viewW <= 1 or viewH <= 1 then
        tex:SetTexCoord(0, 1, 0, 1)
        return
    end
    local viewAspect = viewW / viewH
    local texAspect = size[1] / size[2]
    if viewAspect < texAspect then
        local pad = (1 - (viewAspect / texAspect)) * 0.5
        tex:SetTexCoord(pad, 1 - pad, 0, 1)
    else
        local pad = (1 - (texAspect / viewAspect)) * 0.5
        tex:SetTexCoord(0, 1, pad, 1 - pad)
    end
end

function GQ.Log:LogSceneTexture()
    local settings = GearQuestForeverDB and GearQuestForeverDB.settings
    if settings and settings.hideLogArt then
        return nil
    end
    local classFile = GQ:GetEffectiveClass()
    return classFile and LOG_SCENE_TEXTURE[classFile] or nil
end

function GQ.Log:UpdateLogScene()
    local frame = self.frame
    if not frame then
        return
    end

    if not frame.gqLogScene then
        local tex = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
        tex:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
        tex:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 2)
        frame.gqLogScene = tex
        local shade = frame:CreateTexture(nil, "BACKGROUND", nil, 2)
        shade:SetPoint("TOPLEFT", tex, "TOPLEFT", 0, 0)
        shade:SetPoint("BOTTOMRIGHT", tex, "BOTTOMRIGHT", 0, 0)
        frame.gqLogSceneShade = shade
    end

    local texture = self:LogSceneTexture()
    if texture then
        if frame.gqLogScenePath ~= texture then
            frame.gqLogScene:SetTexture(texture)
            frame.gqLogScenePath = texture
        end
        ApplyLogSceneCrop(frame.gqLogScene, frame, GQ:GetEffectiveClass())
        if not frame.gqLogSceneShadeLoaded then
            frame.gqLogSceneShade:SetTexture(SHAMAN_LOG_VIGNETTE)
            frame.gqLogSceneShadeLoaded = true
        end
        frame.gqLogScene:Show()
        frame.gqLogSceneShade:Show()
        if frame.blackBg then
            frame.blackBg:SetAlpha(0)
        end
    else
        frame.gqLogScene:Hide()
        frame.gqLogSceneShade:Hide()
        if frame.blackBg then
            frame.blackBg:SetAlpha(1)
        end
    end

    local listBg = frame.listInset and frame.listInset.blackBg
    if listBg then
        -- Layout paints a solid fill on this same texture. Re-apply the shade
        -- whenever a scene is showing so that fill cannot stick.
        if texture then
            listBg:SetTexture(SHAMAN_LIST_SHADE)
            listBg:SetVertexColor(1, 1, 1, 1)
        else
            listBg:SetColorTexture(LIST_BG[1], LIST_BG[2], LIST_BG[3], LIST_BG[4] or 1)
        end
    end

    local parchment = frame.detailBg and frame.detailBg.gqParchment
    if parchment then
        parchment:SetAlpha(texture and SHAMAN_PARCHMENT_ALPHA or 1)
    end

    if self.UpdateSimClassRowArt then
        self:UpdateSimClassRowArt()
    end
end

function GQ.Log:UpdateSimClassRowArt()
    local frame = self.frame
    local buttons = frame and frame.simClassButtons
    if not buttons then
        return
    end
    local settings = GearQuestForeverDB and GearQuestForeverDB.settings
    local show = self:GetPageTab() == "simulator" and not (settings and settings.hideLogArt)
    for _, btn in ipairs(buttons) do
        if not btn.scene then
            return
        end
        if show then
            local path = LOG_SCENE_TEXTURE[btn.classFile]
            if path and btn.scenePath ~= path then
                btn.scene:SetTexture(path)
                btn.scenePath = path
            end
            ApplySimClassRowCrop(btn.scene, btn.classFile, btn.rowW, btn.rowH)
            btn.scene:Show()
            if not btn.shadeLoaded then
                btn.shade:SetTexture(SIM_CLASS_ROW_SHADE)
                btn.shadeLoaded = true
            end
            btn.shade:Show()
        elseif btn.scenePath then
            btn.scene:SetTexture(nil)
            btn.scenePath = nil
            btn.scene:Hide()
            btn.shade:Hide()
        end
    end
end

function GQ.Log:GetListTab()
    GearQuestForeverDB.ui = GearQuestForeverDB.ui or {}
    return GearQuestForeverDB.ui.listTab or "active"
end

function GQ.Log:SetListTab(tab)
    GearQuestForeverDB.ui = GearQuestForeverDB.ui or {}
    GearQuestForeverDB.ui.listTab = tab
    self.selectedHuntId = nil
    self.selectedEntry = nil
    self:ClearDetail()
    self:Refresh()
end

function GQ.Log:GetPageTab()
    GearQuestForeverDB.ui = GearQuestForeverDB.ui or {}
    return GearQuestForeverDB.ui.pageTab or "log"
end

function GQ.Log:SetPageTab(tab)
    tab = tab or "log"
    local leavingLookup = self:GetPageTab() == "lookup" and tab ~= "lookup"
    GearQuestForeverDB.ui = GearQuestForeverDB.ui or {}
    GearQuestForeverDB.ui.pageTab = tab
    self:HideSpecPicker()
    if leavingLookup then
        self:ReleaseLookupIndex()
        self:RestoreHuntDetail()
    end
    self:ApplyPageTab()
    if self:GetPageTab() == "simulator" then
        self:SeedSimulatorFromCharacter()
        self:RefreshSimulator()
    elseif self:GetPageTab() == "settings" then
        self:RefreshSettings()
    elseif self:GetPageTab() == "lookup" then
        self:RefreshLookup()
    elseif self:GetPageTab() ~= "orders" then
        self:Refresh()
    end
end

function GQ.Log:EntryMatchesTrackedHunt(entry)
    if not entry then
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

    if GQ.Equip and GQ.Equip.EntryMatchesSpec and not GQ.Equip:EntryMatchesSpec(entry) then
        return false
    end

    return true
end

function GQ.Log:IsSlotCollapsed(slotName, cachedUpgrades)
    slotName = GQ.Data:NormalizeSlotName(slotName)
    GearQuestForeverDB.ui = GearQuestForeverDB.ui or {}
    GearQuestForeverDB.ui.collapsedSlots = GearQuestForeverDB.ui.collapsedSlots or {}

    if GearQuestForeverDB.ui.collapsedSlots[slotName] ~= nil then
        return GearQuestForeverDB.ui.collapsedSlots[slotName]
    end

    -- Migrate saved collapse state from old duplicate categories.
    if slotName == "Finger" then
        for _, legacy in ipairs({ "Finger0", "Finger1" }) do
            if GearQuestForeverDB.ui.collapsedSlots[legacy] ~= nil then
                return GearQuestForeverDB.ui.collapsedSlots[legacy]
            end
        end
    elseif slotName == "Trinket" then
        for _, legacy in ipairs({ "Trinket0", "Trinket1" }) do
            if GearQuestForeverDB.ui.collapsedSlots[legacy] ~= nil then
                return GearQuestForeverDB.ui.collapsedSlots[legacy]
            end
        end
    end

    if cachedUpgrades ~= nil then
        return #cachedUpgrades == 0
    end

    -- WeaponPair is not a paper-doll slot, so the empty-slot fallback would
    -- report it collapsed and the first header click would not fold it.
    if slotName == "WeaponPair" then
        return false
    end

    local upgrades = GQ.Data:GetTopUpgradesForSlot(slotName, 1)
    return #upgrades == 0 and #self:GetActiveSlotListEntries(slotName) == 0
end

function GQ.Log:SetSlotCollapsed(slotName, collapsed)
    slotName = GQ.Data:NormalizeSlotName(slotName)
    GearQuestForeverDB.ui = GearQuestForeverDB.ui or {}
    GearQuestForeverDB.ui.collapsedSlots = GearQuestForeverDB.ui.collapsedSlots or {}
    GearQuestForeverDB.ui.collapsedSlots[slotName] = collapsed
end

function GQ.Log:ToggleSlotCollapsed(slotName)
    self:SetSlotCollapsed(slotName, not self:IsSlotCollapsed(slotName))
    self:Refresh()
end

local SOURCE_FILTERS = GQ.LocaleTable({
    { id = "boss_drop", label = L["Boss drop"] },
    { id = "object_drop", label = L["Container"] },
    { id = "raid_trash", label = L["Dungeon & Raid trash"] },
    { id = "profession", label = L["Profession"] },
    { id = "quest_reward", label = L["Quest reward"] },
    { id = "rare_npc", label = L["Rare NPC"] },
    { id = "vendor", label = L["Vendor"] },
    { id = "world_drop", label = L["World drop"] },
    { id = "unsourced", label = L["Unsourced"] },
})

GQ.Log.UNIT_GEAR_SOURCE_FILTERS = GQ.LocaleTable({
    { id = "world_drop", label = L["World drop"] },
    { id = "quest_reward", label = L["Quest reward"] },
    { id = "rare_npc", label = L["Rare NPC"] },
    { id = "vendor", label = L["Vendor"] },
    { id = "profession", label = L["Profession"] },
    { id = "boss_drop", label = L["Boss drop"], disabled = true },
    { id = "raid_trash", label = L["Dungeon & Raid trash"], disabled = true },
})

-- Every profession that has a hunt item, at any level and for any class.
-- The branch stays this full list so a box you clear stays cleared when you
-- level up or simulate a class that gains a different craft.
local PROFESSION_FILTERS = {
    "Alchemy",
    "Blacksmithing",
    "Enchanting",
    "Engineering",
    "Fishing",
    "Leatherworking",
    "Tailoring",
}

-- Dungeons and raids, alphabetical. The flyout only lists the ones that
-- have a boss-drop hunt in the current level window, including ranks below
-- the top 3. A cleared box stays cleared.
GQ.Log.DUNGEON_FILTERS = {
    "Ahn'Qiraj",
    "Alcaz Prison",
    "Blackfathom Deeps",
    "Blackmaw Hold",
    "Blackrock Depths",
    "Blackrock Spire",
    "Blackwing Lair",
    "City of Dalaran",
    "Dire Maul",
    "Excavation Site",
    "Gnomeregan",
    "Hall of Thanes",
    "Krol'dok Stronghold",
    "Maraudon",
    "Molten Core",
    "Naxxramas",
    "Onyxia's Lair",
    "Other",
    "Ragefire Chasm",
    "Razorfen Downs",
    "Razorfen Kraul",
    "Ruins of Ahn'Qiraj",
    "Ruins of Lordaeron",
    "Scarlet Monastery",
    "Scholomance",
    "Shadowfang Keep",
    "Shaper's Terrace",
    "Stratholme",
    "Sunken Temple",
    "Temple of Ahn'Qiraj",
    "The Deadmines",
    "The Drowned City",
    "The Stockade",
    "Uldaman",
    "Wailing Caverns",
    "Zul'Farrak",
    "Zul'Gurub",
}

-- Closed until those raids open. Shown grey at the bottom of the boss and
-- trash flyouts at level 60. They are not checkboxes. The heading says
-- Coming soon.
GQ.Log.COMING_RAIDS = {
    "Barrow Deeps (10-player)",
    "Hyjal Summit (20-player)",
    "Onyxia's Lair (40-player)",
}

-- A few instance bosses are stored under the entrance zone, or with no zone.
-- The flyout still files them with the instance.
GQ.Log.BOSS_DUNGEON = {
    ["Ragnaros"] = "Molten Core",
    ["Nefarian"] = "Blackwing Lair",
    ["Lord Valthalak"] = "Blackrock Spire",
    ["Warchief Rend Blackhand"] = "Blackrock Spire",
    ["High Priestess Arlokk"] = "Zul'Gurub",
    ["Wushoolay"] = "Zul'Gurub",
    ["Sapphiron"] = "Naxxramas",
    ["General Rajaxx"] = "Ruins of Ahn'Qiraj",
    ["Ouro"] = "Temple of Ahn'Qiraj",
    ["Relic Guardian"] = "Excavation Site",
    ["Titanosaur"] = "Shaper's Terrace",
    ["Venomridge"] = "Shaper's Terrace",
    ["Thunderhoof"] = "Shaper's Terrace",
    ["Direhorn Matriarch"] = "Shaper's Terrace",
    ["Cinder"] = "Shaper's Terrace",
    ["Bolt"] = "Shaper's Terrace",
    ["Snowtalon"] = "Shaper's Terrace",
    ["Vitrix"] = "Shaper's Terrace",
    ["King Op"] = "Shaper's Terrace",
    ["Nanaya"] = "Shaper's Terrace",
    ["Izha'Rel and Tor'Rel"] = "Shaper's Terrace",
    ["Withermaw"] = "Blackmaw Hold",
    ["Impaan the Imprisoner"] = "Blackmaw Hold",
    ["Bonesnout the Unbroken"] = "Blackmaw Hold",
    ["Varrox Bleakhoof"] = "Blackmaw Hold",
    ["Elder Shaman Bloodmane"] = "Blackmaw Hold",
    ["Blackmaw Behemoth"] = "Blackmaw Hold",
    ["Unbound Spirit"] = "Blackmaw Hold",
    ["Moontouched Wanderer"] = "Blackmaw Hold",
    ["Gortek the Apprentice"] = "Blackmaw Hold",
    ["Tunnelweb Matriarch"] = "Blackmaw Hold",
    ["Overseer Wrex"] = "Alcaz Prison",
    ["Tidemistress Ca'zass"] = "Alcaz Prison",
    ["Katerina the Cleaner"] = "Alcaz Prison",
    ["The Questioner"] = "Alcaz Prison",
    ["Blazeroar"] = "Alcaz Prison",
    ["Kroog"] = "Krol'dok Stronghold",
    ["Slavecrusher Grox"] = "Krol'dok Stronghold",
    ["Twilight Commander Zarmok"] = "Krol'dok Stronghold",
    ["War Handler Ashka"] = "Krol'dok Stronghold",
    ["Nar'gurk"] = "Krol'dok Stronghold",
    ["Bossman Toof"] = "Krol'dok Stronghold",
    ["Overlord Mugg"] = "Krol'dok Stronghold",
    ["Antu'sul"] = "Zul'Farrak",
    ["Ruuzlu"] = "Zul'Farrak",
    ["Sergeant Bly"] = "Zul'Farrak",
    ["Urok Doomhowl"] = "Blackrock Spire",
    ["Death Knight Darkreaver"] = "Scholomance",
    ["Isalien"] = "Dire Maul",
    ["Mor Grayhoof"] = "Dire Maul",
    ["Grand Crusader Dathrohan"] = "Stratholme",
    ["Magistrate Barthilas"] = "Stratholme",
    ["The Great Fras Siabi"] = "Stratholme",
    ["Plaguemaw the Rotting"] = "Razorfen Downs",
    ["Amnennar the Coldbringer"] = "Razorfen Downs",
    ["Glutton"] = "Razorfen Downs",
}

-- Vendor flyout. Checked means show. Ordinary is a purchase with no faction
-- standing and no honor cost. An item that needs both standing and honor
-- hides when either of those boxes is off.
GQ.Log.VENDOR_KINDS = GQ.LocaleTable({
    { id = "reputation", label = L["Reputation"] },
    { id = "honor", label = L["Honor (PvP)"] },
    { id = "gold", label = L["Ordinary"] },
})

-- Quest reward flyout. A dungeon quest is one whose steps enter an instance.
-- The same test as No Dungeons. A quest that stays outdoors is regular.
-- Chain and single are a second cut of the same list. A stored series of
-- one quest is single. Two or more steps, or a written chain, is a chain.
GQ.Log.QUEST_KINDS = GQ.LocaleTable({
    { id = "regular", label = L["Regular quest"] },
    { id = "dungeon", label = L["Dungeon quest"] },
    { id = "chain", label = L["Quest chain"] },
    { id = "single", label = L["Single quest"] },
})

-- Sellers whose stock is battleground marks, arena points, or PvP rank gear.
-- A general merchant who happens to sell one rank-named piece is not on this
-- list. Thrallmar and Honor Hold quartermasters are reputation, not honor.
GQ.Log.HONOR_VENDORS = {
    ["Brave Stonehide"] = true,
    ["Blood Guard Porung"] = true,
    ["Captain Dirgehammer"] = true,
    ["Captain O'Neal"] = true,
    ["Creeg Bothunk"] = true,
    ["Doris Volanthius"] = true,
    ["First Sergeant Hola'mahi"] = true,
    ["Gaelden Hammersmith"] = true,
    ["Grunnda Wolfheart"] = true,
    ["Illiyana Moonblaze"] = true,
    ["Jekyll Flandring"] = true,
    ["Kayri"] = true,
    ["Kelm Hargunth"] = true,
    ["Lady Palanseer"] = true,
    ["Lieutenant Jackspring"] = true,
    ["Lieutenant Tristia"] = true,
    ["Master Sergeant Biggins"] = true,
    ["Rutherford Twing"] = true,
    ["Samuel Hawke"] = true,
    ["Sergeant Major Clate"] = true,
    ["Sergeant Thunderhorn"] = true,
    ["Stone Guard Zarg"] = true,
    ["Thanthaldis Snowgleam"] = true,
    ["Sergeant Ba'sha"] = true,
    ["Officer Areyn"] = true,
}

-- Standing with one of these means the purchase is also a battleground reward.
GQ.Log.HONOR_FACTIONS = {
    ["Frostwolf Clan"] = true,
    ["Silverwing Sentinels"] = true,
    ["Stormpike Guard"] = true,
    ["The Defilers"] = true,
    ["The League of Arathor"] = true,
    ["Warsong Outriders"] = true,
    ["Darkspear Raiders"] = true,
}

-- Warsong Gulch and Alterac Valley sell the same item to both factions.
-- The tooltip lists both standings. The player only has one of them.
GQ.Log.BATTLEGROUND_REP_SIDE = {
    ["Silverwing Sentinels"] = "Alliance",
    ["Warsong Outriders"] = "Horde",
    ["Stormpike Guard"] = "Alliance",
    ["Frostwolf Clan"] = "Horde",
}

-- Longest first, so "Sergeant Major's" is not filed as "Sergeant's".
GQ.Log.HONOR_PREFIXES = {
    "Lieutenant Commander's",
    "Lieutenant General's",
    "Knight-Lieutenant's",
    "Senior Sergeant's",
    "Knight-Champion's",
    "Master Sergeant's",
    "Sergeant Major's",
    "First Sergeant's",
    "Field Marshal's",
    "Grand Marshal's",
    "Knight-Captain's",
    "Stone Guard's",
    "High Warlord's",
    "Blood Guard's",
    "Legionnaire's",
    "Bloodguard's",
    "Protector's",
    "Commander's",
    "Centurion's",
    "Outrider's",
    "Sentinel's",
    "Champion's",
    "Marksman's",
    "Stormpike",
    "Frostwolf",
    "Warlord's",
    "Advisor's",
    "Marshal's",
    "Private's",
    "Corporal's",
    "Sergeant's",
    "General's",
    "Knight's",
    "Scout's",
    "Grunt's",
}

function GQ.Log:GetHiddenSources()
    GearQuestForeverDB.ui = GearQuestForeverDB.ui or {}
    GearQuestForeverDB.ui.hiddenSources = GearQuestForeverDB.ui.hiddenSources or {}
    -- Unsourced starts off. A later check or uncheck is remembered.
    if not GearQuestForeverDB.ui.unsourcedDefaulted then
        GearQuestForeverDB.ui.unsourcedDefaulted = true
        if GearQuestForeverDB.ui.hiddenSources.unsourced == nil then
            GearQuestForeverDB.ui.hiddenSources.unsourced = true
        end
    end
    return GearQuestForeverDB.ui.hiddenSources
end

function GQ.Log:GetHiddenProfessions()
    -- Same saved table as the source filter, so it is still there after logout.
    GearQuestForeverDB.ui = GearQuestForeverDB.ui or {}
    GearQuestForeverDB.ui.hiddenProfessions = GearQuestForeverDB.ui.hiddenProfessions or {}
    return GearQuestForeverDB.ui.hiddenProfessions
end

function GQ.Log:GetHiddenDungeons()
    GearQuestForeverDB.ui = GearQuestForeverDB.ui or {}
    GearQuestForeverDB.ui.hiddenDungeons = GearQuestForeverDB.ui.hiddenDungeons or {}
    return GearQuestForeverDB.ui.hiddenDungeons
end

function GQ.Log:ProfessionSubfilterActive()
    if self:GetHiddenSources().profession then
        return false
    end
    local hidden = self:GetHiddenProfessions()
    for _ in pairs(hidden) do
        return true
    end
    return false
end

function GQ.Log:DungeonSubfilterActive()
    if self:GetHiddenSources().boss_drop then
        return false
    end
    local hidden = self:GetHiddenDungeons()
    local reachable = self:ReachableBossDungeons()
    for i = 1, #reachable do
        if hidden[reachable[i]] then
            return true
        end
    end
    return false
end

function GQ.Log:GetHiddenTrashDungeons()
    GearQuestForeverDB.ui = GearQuestForeverDB.ui or {}
    GearQuestForeverDB.ui.hiddenTrashDungeons = GearQuestForeverDB.ui.hiddenTrashDungeons or {}
    return GearQuestForeverDB.ui.hiddenTrashDungeons
end

function GQ.Log:TrashSubfilterActive()
    if self:GetHiddenSources().raid_trash then
        return false
    end
    local hidden = self:GetHiddenTrashDungeons()
    local reachable = self:ReachableTrashDungeons()
    for i = 1, #reachable do
        if hidden[reachable[i]] then
            return true
        end
    end
    return false
end

function GQ.Log:GetHiddenVendors()
    GearQuestForeverDB.ui = GearQuestForeverDB.ui or {}
    GearQuestForeverDB.ui.hiddenVendors = GearQuestForeverDB.ui.hiddenVendors or {}
    return GearQuestForeverDB.ui.hiddenVendors
end

function GQ.Log:VendorSubfilterActive()
    if self:GetHiddenSources().vendor then
        return false
    end
    local hidden = self:GetHiddenVendors()
    local kinds = self.VENDOR_KINDS or {}
    for i = 1, #kinds do
        if hidden[kinds[i].id] then
            return true
        end
    end
    return false
end

function GQ.Log:GetHiddenQuests()
    GearQuestForeverDB.ui = GearQuestForeverDB.ui or {}
    GearQuestForeverDB.ui.hiddenQuests = GearQuestForeverDB.ui.hiddenQuests or {}
    return GearQuestForeverDB.ui.hiddenQuests
end

function GQ.Log:QuestSubfilterActive()
    if self:GetHiddenSources().quest_reward then
        return false
    end
    local hidden = self:GetHiddenQuests()
    local kinds = self.QUEST_KINDS or {}
    for i = 1, #kinds do
        if hidden[kinds[i].id] then
            return true
        end
    end
    return false
end

function GQ.Log:SourceIconKind(entry)
    local kind = entry and entry.sourceType or ""
    if GQ.NormalizeSourceType then
        kind = GQ:NormalizeSourceType(kind)
    end
    if kind == "" then
        kind = "unsourced"
    end
    if kind == "quest_reward" and self:EntryRequiresInstance(entry) then
        return "quest_dungeon"
    end
    return kind
end

function GQ.Log:EntryProfessionName(entry)
    local name = entry and entry.profession
    if (not name or name == "") and entry then
        local src = entry.sourceType
        if src == "fishing" then
            name = "Fishing"
        elseif src == "skinning" then
            name = "Skinning"
        end
    end
    if not name or name == "" then
        return nil
    end
    return name
end

-- A profession uses its own picture. Every other source uses the filter icon,
-- including a quest, which is the regular or dungeon mark.
function GQ.Log:SourceMarkKind(entry)
    local kind = self:SourceIconKind(entry)
    if kind == "profession" then
        local name = self:EntryProfessionName(entry)
        if name then
            return "profession:" .. name
        end
    end
    return kind
end

function GQ.Log:SourceSubfilterLabel(entry)
    local kind = self:SourceIconKind(entry)
    if kind == "boss_drop" or kind == "raid_trash" then
        local dungeon = self:BossDungeonKey(entry)
        if dungeon == "Other" then
            return L["Other"]
        end
        if dungeon and dungeon ~= "" then
            return GQ.TX(dungeon)
        end
    elseif kind == "profession" then
        local name = self:EntryProfessionName(entry)
        if name then
            return GQ.TX(name)
        end
    elseif kind == "quest_reward" then
        return L["Regular quest"]
    elseif kind == "quest_dungeon" then
        return L["Dungeon quest"]
    elseif kind == "vendor" then
        local rep, honor = self:VendorFlags(entry)
        if rep and honor then
            return L["Reputation"] .. ", " .. L["Honor (PvP)"]
        end
        if honor then
            return L["Honor (PvP)"]
        end
        if rep then
            return L["Reputation"]
        end
        return L["Ordinary"]
    end
    return nil
end

function GQ.Log:SourceMarkLabel(entry)
    local kind = self:SourceIconKind(entry)
    local main = GQ:GetSourceLabel(kind)
    if kind == "quest_reward" or kind == "quest_dungeon" then
        main = L["Quest reward"]
    end
    local sub = self:SourceSubfilterLabel(entry)
    if not sub or sub == "" then
        return main
    end
    if kind == "boss_drop" or kind == "raid_trash" then
        return string.format(L["%s in %s"], main, sub)
    end
    return main .. ": " .. sub
end

function GQ.Log:VendorFlags(entry)
    if not entry then
        return false, false
    end
    if entry._gqVendorChecked then
        return entry._gqVendorRep, entry._gqVendorHonor
    end
    local rep = false
    local bgRep = false
    local reps = entry.reqRep
    if reps and #reps > 0 then
        rep = true
        local factions = self.HONOR_FACTIONS
        for i = 1, #reps do
            local row = reps[i]
            local faction = row and (row[1] or row.faction)
            if faction and factions and factions[faction] then
                bgRep = true
                break
            end
        end
    end
    local honor = bgRep
    local npc = entry.npc
    if not honor and npc and npc ~= "" and self.HONOR_VENDORS and self.HONOR_VENDORS[npc] then
        honor = true
    end
    if not honor then
        local instructions = entry.instructions
        if type(instructions) == "string" and (
            string.find(instructions, "costs tokens", 1, true)
            or string.find(instructions, "Honor Points", 1, true)
        ) then
            honor = true
        end
    end
    -- A rank-named piece with no seller still belongs in Honor. The same
    -- prefix on a town vendor (Legionnaire's Leggings, Grunt's Harness) does not.
    -- Champion's Girdle is a green world drop. The name is not the rank set.
    if not honor and entry.sourceType ~= "world_drop" and (not npc or npc == "") then
        local name
        if GQ.Data and GQ.Data.GetItemFact and entry.itemId then
            local fact = GQ.Data:GetItemFact(entry.itemId)
            name = fact and fact.name
        end
        local prefixes = self.HONOR_PREFIXES
        if type(name) == "string" and prefixes then
            for i = 1, #prefixes do
                local prefix = prefixes[i]
                if string.sub(name, 1, #prefix) == prefix then
                    honor = true
                    break
                end
            end
        end
    end
    entry._gqVendorChecked = true
    entry._gqVendorRep = rep and true or false
    entry._gqVendorHonor = honor and true or false
    return entry._gqVendorRep, entry._gqVendorHonor
end

-- Same pieces the Honor (PvP) filter keeps: battleground reputation, a
-- battleground or rank vendor, an honor price, or a rank title with no
-- town seller. Level does not matter.
function GQ.Log:EntryIsPvp(entry)
    if not entry then
        return false
    end
    local _, honor = self:VendorFlags(entry)
    return honor and true or false
end

function GQ.Log:DungeonFilterSet()
    if self._dungeonFilterSet then
        return self._dungeonFilterSet
    end
    local set = {}
    local list = self.DUNGEON_FILTERS or {}
    for i = 1, #list do
        local name = list[i]
        if name ~= "Other" then
            set[name] = true
        end
    end
    self._dungeonFilterSet = set
    return set
end

function GQ.Log:BossDungeonKey(entry)
    local zone = entry and entry.zone
    if zone and zone ~= "" and self:DungeonFilterSet()[zone] then
        return zone
    end
    local npc = entry and entry.npc
    local mapped = npc and self.BOSS_DUNGEON and self.BOSS_DUNGEON[npc]
    if mapped then
        return mapped
    end
    return "Other"
end

function GQ.Log:ReachableBossDungeons()
    -- Dungeons that have a boss-drop hunt for this class, spec, faction, and
    -- level, including ranks the log does not show.
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass() or ""
    local spec = GQ.GetEffectiveSpec and GQ:GetEffectiveSpec() or ""
    local faction = GQ.GetEffectiveFaction and GQ:GetEffectiveFaction() or ""
    local level = GQ.GetEffectiveLevel and GQ:GetEffectiveLevel() or 1
    local cacheKey = table.concat({ tostring(classFile), tostring(spec), tostring(faction), tostring(level) }, "|")
    if self._reachableDungeonsKey == cacheKey and self._reachableDungeons then
        return self._reachableDungeons
    end
    local present = {}
    local slots = {}
    local base = GQ.Data and GQ.Data.BASE_SLOTS or {}
    for i = 1, #base do
        slots[#slots + 1] = base[i]
    end
    slots[#slots + 1] = "Ranged"
    for i = 1, #slots do
        local list = GQ.Data and GQ.Data.GetClassSlotEntryList and GQ.Data:GetClassSlotEntryList(slots[i], true)
        if list then
            for j = 1, #list do
                local entry = list[j]
                local src = GQ.NormalizeSourceType and GQ:NormalizeSourceType((entry and entry.sourceType) or "")
                if src == "boss_drop" and GQ.Data:EntryMatchesPlayerBand(entry) then
                    present[self:BossDungeonKey(entry)] = true
                end
            end
        end
    end
    local names = {}
    local catalog = self.DUNGEON_FILTERS or {}
    for i = 1, #catalog do
        if present[catalog[i]] then
            names[#names + 1] = catalog[i]
        end
    end
    self._reachableDungeons = names
    self._reachableDungeonsKey = cacheKey
    return names
end

function GQ.Log:ReachableTrashDungeons()
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass() or ""
    local spec = GQ.GetEffectiveSpec and GQ:GetEffectiveSpec() or ""
    local faction = GQ.GetEffectiveFaction and GQ:GetEffectiveFaction() or ""
    local level = GQ.GetEffectiveLevel and GQ:GetEffectiveLevel() or 1
    local cacheKey = table.concat({ tostring(classFile), tostring(spec), tostring(faction), tostring(level) }, "|")
    if self._reachableTrashKey == cacheKey and self._reachableTrash then
        return self._reachableTrash
    end
    local present = {}
    local slots = {}
    local base = GQ.Data and GQ.Data.BASE_SLOTS or {}
    for i = 1, #base do
        slots[#slots + 1] = base[i]
    end
    slots[#slots + 1] = "Ranged"
    for i = 1, #slots do
        local list = GQ.Data and GQ.Data.GetClassSlotEntryList and GQ.Data:GetClassSlotEntryList(slots[i], true)
        if list then
            for j = 1, #list do
                local entry = list[j]
                local src = GQ.NormalizeSourceType and GQ:NormalizeSourceType((entry and entry.sourceType) or "")
                if src == "raid_trash" and GQ.Data:EntryMatchesPlayerBand(entry) then
                    present[self:BossDungeonKey(entry)] = true
                end
            end
        end
    end
    local names = {}
    local catalog = self.DUNGEON_FILTERS or {}
    for i = 1, #catalog do
        if present[catalog[i]] then
            names[#names + 1] = catalog[i]
        end
    end
    self._reachableTrash = names
    self._reachableTrashKey = cacheKey
    return names
end

-- Dungeons inside the other faction's capital. Their Cities hides these
-- hunts. The rows stay on both lists so the rank numbers do not close up.
GQ.Log.ENEMY_CITY_DUNGEONS = {
    Alliance = { ["Ragefire Chasm"] = true, ["Ruins of Lordaeron"] = true },
    Horde = { ["The Stockade"] = true, ["Hall of Thanes"] = true },
}

function GQ.Log:NoDungeonsEnabled()
    local ui = GearQuestForeverDB and GearQuestForeverDB.ui
    return ui and ui.playNoDungeons and true or false
end

function GQ.Log:TheirCitiesEnabled()
    local ui = GearQuestForeverDB and GearQuestForeverDB.ui
    return ui and ui.playTheirCities and true or false
end

function GQ.Log:EntryInEnemyCityDungeon(entry)
    local faction = GQ.GetEffectiveFaction and GQ:GetEffectiveFaction()
    local deny = faction and self.ENEMY_CITY_DUNGEONS and self.ENEMY_CITY_DUNGEONS[faction]
    if not deny or not entry then
        return false
    end
    local zone = entry.zone
    if zone and deny[zone] then
        return true
    end
    local key = self:BossDungeonKey(entry)
    return key and deny[key] and true or false
end

function GQ.Log:DungeonEnjoyerEnabled()
    local ui = GearQuestForeverDB and GearQuestForeverDB.ui
    return ui and ui.playDungeonEnjoyer and true or false
end

function GQ.Log:ManageableDungeonsEnabled()
    local ui = GearQuestForeverDB and GearQuestForeverDB.ui
    return ui and ui.playManageableDungeons and true or false
end

function GQ.Log:BuyItEnabled()
    local ui = GearQuestForeverDB and GearQuestForeverDB.ui
    return ui and ui.playBuyIt and true or false
end

function GQ.Log:ManageableQuestsEnabled()
    local ui = GearQuestForeverDB and GearQuestForeverDB.ui
    return ui and ui.playManageableQuests and true or false
end

function GQ.Log:FocusZoneEnabled()
    local ui = GearQuestForeverDB and GearQuestForeverDB.ui
    return ui and ui.playFocusZone and true or false
end

function GQ.Log:NoZephrasEnabled()
    local ui = GearQuestForeverDB and GearQuestForeverDB.ui
    return ui and ui.playNoZephras and true or false
end

function GQ.Log:NoCraftedBoPEnabled()
    local ui = GearQuestForeverDB and GearQuestForeverDB.ui
    return ui and ui.playNoCraftedBoP and true or false
end

function GQ.Log:OnlyGuideGearEnabled()
    local level = GQ.GetEffectiveLevel and GQ:GetEffectiveLevel() or 1
    if level < 60 then
        return false
    end
    local ui = GearQuestForeverDB and GearQuestForeverDB.ui
    return ui and ui.playOnlyGuideGear and true or false
end

-- Both styles read the character's professions, so a skill-up or a new
-- profession has to rebuild the list.
function GQ.Log:PlayStyleWatchesProfessions()
    return self:GetItTodayEnabled() or self:NoCraftedBoPEnabled()
end

-- Zephras Isle is the Skyborne island. A hunt is only there when its zone is
-- the island and none of its spots are somewhere else. A vendor or a world
-- drop that also exists on the mainland stays.
function GQ.Log:EntryOnlyOnZephras(entry)
    if not entry then
        return false
    end
    local zone = entry.zone
    if zone and zone ~= "" and zone ~= "Zephras Isle" then
        return false
    end
    local spots = GQ.Data and GQ.Data.VisibleCoordinateSpots and entry.itemId and GQ.Data:VisibleCoordinateSpots(entry.itemId)
    local sawIsle = zone == "Zephras Isle"
    if spots then
        for i = 1, #spots do
            local spot = spots[i]
            local map = spot.map
            local onIsle = spot.mapId == 2521 or map == "Zephras Isle"
            if (map and map ~= "" and not onIsle) or (spot.mapId and spot.mapId ~= 2521 and not onIsle) then
                return false
            end
            if onIsle then
                sawIsle = true
            end
        end
    end
    return sawIsle
end

function GQ.Log:PlayStyleActive()
    return self:NoDungeonsEnabled() or self:DungeonEnjoyerEnabled() or self:GetItTodayEnabled()
        or self:ManageableDungeonsEnabled() or self:BuyItEnabled() or self:ManageableQuestsEnabled()
        or self:FocusZoneEnabled() or self:TheirCitiesEnabled() or self:NoZephrasEnabled()
        or self:NoCraftedBoPEnabled() or self:OnlyGuideGearEnabled()
end

function GQ.Log:PlayerZoneName()
    local zone = ""
    if GetRealZoneText then
        zone = GetRealZoneText() or ""
    end
    if zone == "" and GetZoneText then
        zone = GetZoneText() or ""
    end
    return zone
end

function GQ.Log:ZoneNamesMatch(a, b)
    if not a or not b or a == "" or b == "" then
        return false
    end
    if a == b then
        return true
    end
    if string.lower(a) == string.lower(b) then
        return true
    end
    -- Data zones are English; a non-English client names the player's zone in its language.
    local localized = GQ.TClient and GQ.TClient("zone", a)
    return localized ~= a and string.lower(localized) == string.lower(b)
end

-- A hunt can be finished here when its zone, or any spot this faction can
-- use, is the zone the character is standing in. No place means it stays out.
function GQ.Log:EntryInPlayerZone(entry)
    if not entry then
        return false
    end
    local zone = self:PlayerZoneName()
    if zone == "" then
        zone = self._focusZoneSeen or ""
    end
    if zone == "" then
        return true
    end
    local itemId = entry.itemId
    local cache = self._focusZoneMatch
    if itemId and cache and self._focusZoneCacheName == zone then
        local hit = cache[itemId]
        if hit ~= nil then
            return hit
        end
    end
    local function remember(ok)
        if itemId and self._focusZoneMatch and self._focusZoneCacheName == zone then
            self._focusZoneMatch[itemId] = ok and true or false
        end
        return ok
    end
    if self:ZoneNamesMatch(entry.zone, zone) then
        return remember(true)
    end
    local spots = GQ.Data and GQ.Data.VisibleCoordinateSpots and itemId and GQ.Data:VisibleCoordinateSpots(itemId)
    if spots then
        for i = 1, #spots do
            if self:ZoneNamesMatch(spots[i].map, zone) then
                return remember(true)
            end
        end
    end
    return remember(false)
end

-- The rows on screen stay until each slot has been checked, one slot per
-- frame with an idle frame between slots. The list swaps once at the end.
function GQ.Log:ScheduleFocusZoneRefresh()
    if not self:FocusZoneEnabled() then
        return
    end
    if not (self.frame and self.frame:IsShown()) then
        return
    end
    if self._focusZoneWarm then
        self._focusZoneWarmAgain = true
        return
    end
    if not (C_Timer and C_Timer.After) then
        self:Refresh()
        return
    end
    self._focusZoneWarm = true
    local zone = self:PlayerZoneName()
    if zone == "" then
        zone = self._focusZoneSeen or ""
    end
    self._focusZoneSeen = zone
    self._focusZoneCacheName = zone
    self._focusZoneMatch = {}
    local slots = (GQ.Data and GQ.Data.GetSlotsForClass and GQ.Data:GetSlotsForClass(GQ:GetEffectiveClass())) or {}
    local index = 0
    local phase = "slots"
    local gapLeft = 0
    local function finish()
        self._focusZoneWarm = false
        if not (self.frame and self.frame:IsShown() and self:FocusZoneEnabled()) then
            return
        end
        local nowZone = self:PlayerZoneName()
        if self._focusZoneWarmAgain or (nowZone ~= "" and nowZone ~= zone) then
            self._focusZoneWarmAgain = nil
            self:ScheduleFocusZoneRefresh()
            return
        end
        self:Refresh()
    end
    local function step()
        if not (self.frame and self:FocusZoneEnabled()) then
            self._focusZoneWarm = false
            self._focusZoneWarmAgain = nil
            return
        end
        local nowZone = self:PlayerZoneName()
        if nowZone ~= "" and nowZone ~= zone then
            self._focusZoneWarm = false
            self:ScheduleFocusZoneRefresh()
            return
        end
        if gapLeft > 0 then
            gapLeft = gapLeft - 1
            C_Timer.After(0, step)
            return
        end
        if phase == "slots" then
            index = index + 1
            local slotName = slots[index]
            if slotName then
                local handKind = nil
                if slotName == "MainHand" and self.WeaponHeaderKind then
                    handKind = self:WeaponHeaderKind()
                end
                local list = self:GetSlotRankList(slotName, handKind)
                if list then
                    for i = 1, #list do
                        self:EntryInPlayerZone(list[i])
                    end
                end
                gapLeft = 1
                C_Timer.After(0, step)
                return
            end
            phase = "weapons"
            gapLeft = 1
            C_Timer.After(0, step)
            return
        end
        if phase == "weapons" then
            phase = "done"
            local pool = self:CollectWeaponPool()
            if pool then
                for i = 1, #pool do
                    self:EntryInPlayerZone(pool[i])
                end
            end
            gapLeft = 1
            C_Timer.After(0, step)
            return
        end
        C_Timer.After(0, finish)
    end
    C_Timer.After(0, step)
end

function GQ.Log:UsesWideHuntList()
    return self:SourceFilterActive() or self:PlayStyleActive()
end

function GQ.Log:TextNamesInstance(text)
    if not text or text == "" then
        return false
    end
    local catalog = self.DUNGEON_FILTERS or {}
    for i = 1, #catalog do
        local name = catalog[i]
        if name ~= "Other" and name ~= "Excavation Site" and string.find(text, name, 1, true) then
            return true
        end
    end
    if string.find(text, "Excavation Site", 1, true) and not string.find(text, "Whelgar Excavation Site", 1, true) then
        return true
    end
    return false
end

-- A stored step sends you into an instance when Wowhead Forever marks that
-- quest as a dungeon quest, or as a raid quest filed in a raid. The direct
-- reward list is the gear those quests hand out, including a chain that was
-- not stored. Steps after the reward quest are ignored.
function GQ.Log:ChainEntersInstance(entry)
    if not entry then
        return false
    end
    local faction = GQ.GetEffectiveFaction and GQ:GetEffectiveFaction() or ""
    if entry._gqInstanceFaction == faction and entry._gqInstanceChain ~= nil then
        return entry._gqInstanceChain
    end
    local enters = false
    local rewards = GQ.Data and GQ.Data.instanceReward
    if rewards and entry.itemId and rewards[entry.itemId] then
        enters = true
    end
    if not enters and GQ.Data and GQ.Data.QuestChainSteps then
        local steps = GQ.Data:QuestChainSteps(entry, 1)
        if steps then
            local last = #steps
            local rewardName = entry.questName
            if type(rewardName) == "string" and rewardName ~= "" then
                for i = 1, #steps do
                    local step = steps[i]
                    if type(step) == "table" and step[2] == rewardName then
                        last = i
                    end
                end
            end
            local quests = GQ.Data.instanceQuest
            for i = 1, last do
                local step = steps[i]
                local qid = type(step) == "table" and tonumber(step[1])
                local name = type(step) == "table" and step[2]
                if (qid and quests and quests[qid]) or self:TextNamesInstance(name) then
                    enters = true
                    break
                end
            end
        end
    end
    entry._gqInstanceFaction = faction
    entry._gqInstanceChain = enters
    return enters
end

function GQ.Log:EntryRequiresInstance(entry)
    if not entry then
        return false
    end
    local src = GQ.NormalizeSourceType and GQ:NormalizeSourceType(entry.sourceType or "") or (entry.sourceType or "")
    if src == "raid_trash" then
        return true
    end
    if src == "boss_drop" then
        return self:BossDungeonKey(entry) ~= "Other"
    end
    if src == "profession" or src == "world_drop" then
        return false
    end
    local zone = entry.zone
    if zone and zone ~= "" and self:DungeonFilterSet()[zone] then
        return true
    end
    local coords = GQ.Data and GQ.Data.coordinates
    local row = coords and entry.itemId and coords[entry.itemId]
    if row and row.note and string.find(row.note, "entrance to dungeon", 1, true) then
        return true
    end
    if src == "quest_reward" then
        if self:ChainEntersInstance(entry) then
            return true
        end
        if self:TextNamesInstance(entry.instructions) or self:TextNamesInstance(entry.questName) then
            return true
        end
    end
    return false
end

function GQ.Log:GetItTodayEnabled()
    local ui = GearQuestForeverDB and GearQuestForeverDB.ui
    return ui and ui.playGetItToday and true or false
end

-- Stored item level. Manageable Quests and Manageable Dungeons wait until
-- the viewed level reaches this minus 4. That wait never goes past 60.
function GQ.Log:QuestRewardItemLevel(entry)
    if not entry then
        return nil
    end
    -- Remembered on the row. A play style checks this once per hunt while the
    -- list is built, and a later rebuild must not walk the fact tables again.
    local cached = entry._gqIlvl
    if cached ~= nil then
        if cached == false then
            return nil
        end
        return cached
    end
    local ilvl
    if entry.itemId and GQ.Data and GQ.Data.GetItemFact then
        local fact = GQ.Data:GetItemFact(entry.itemId)
        ilvl = fact and tonumber(fact.ilvl)
        if not ilvl or ilvl < 1 then
            ilvl = nil
        end
    end
    entry._gqIlvl = ilvl or false
    return ilvl
end

-- Same wait as Manageable Quests: 4 under the item level, and never past 60.
-- A quest that cannot be picked up until later uses that pickup level, so
-- the recommendation is never lower than the level the quest actually starts.
function GQ.Log:QuestRewardRecommendedLevel(entry)
    local ilvl = self:QuestRewardItemLevel(entry)
    if not ilvl then
        return nil
    end
    local floor = ilvl - 4
    if floor > 60 then
        floor = 60
    end
    if floor < 1 then
        floor = 1
    end
    local src = entry and (GQ.NormalizeSourceType and GQ:NormalizeSourceType(entry.sourceType or "") or entry.sourceType or "")
    if src == "quest_reward" and entry.itemId and GQ.Data and GQ.Data.GetItemFact then
        local fact = GQ.Data:GetItemFact(entry.itemId)
        local pickup = fact and tonumber(fact.reqLevel)
        if pickup and pickup > floor then
            floor = pickup
        end
        if floor > 60 then
            floor = 60
        end
    end
    return floor
end

-- Same wait as Manageable Dungeons: 4 under the item level, never past 60.
-- Green once the viewed level has reached it, red before that.
function GQ.Log:AppendDungeonEntryLine(lines, entry)
    local recommended = self:QuestRewardRecommendedLevel(entry)
    if type(recommended) ~= "number" or recommended < 1 then
        return
    end
    local level = GQ.GetEffectiveLevel and GQ:GetEffectiveLevel() or 1
    local color = level >= recommended and "|cff0c4a1c" or "|cff6e1212"
    table.insert(lines, string.format(
        L["\n%sRecommended dungeon entry at level %d.|r"],
        color,
        math.floor(recommended)
    ))
end

function GQ.Log:ItemLevelTooSoon(entry)
    local floor = self:QuestRewardRecommendedLevel(entry)
    if not floor then
        return false
    end
    local level = GQ.GetEffectiveLevel and GQ:GetEffectiveLevel() or 1
    return level < floor
end

function GQ.Log:QuestRewardTooHard(entry)
    if not entry then
        return false
    end
    local src = GQ.NormalizeSourceType and GQ:NormalizeSourceType(entry.sourceType or "") or (entry.sourceType or "")
    if src ~= "quest_reward" then
        return false
    end
    return self:ItemLevelTooSoon(entry)
end

function GQ.Log:DungeonDropTooSoon(entry)
    if not entry then
        return false
    end
    local src = GQ.NormalizeSourceType and GQ:NormalizeSourceType(entry.sourceType or "") or (entry.sourceType or "")
    if src ~= "boss_drop" and src ~= "raid_trash" then
        return false
    end
    return self:ItemLevelTooSoon(entry)
end

function GQ.Log:EntryCanBeBought(entry)
    if not entry then
        return false
    end
    local src = GQ.NormalizeSourceType and GQ:NormalizeSourceType(entry.sourceType or "") or (entry.sourceType or "")
    if src == "vendor" or src == "auction_house" then
        return true
    end
    local bindType = GQ.Equip and GQ.Equip.GetItemBindType and GQ.Equip:GetItemBindType(entry.itemId)
    if bindType == nil then
        return true
    end
    local onPickup = (Enum and Enum.ItemBind and Enum.ItemBind.OnAcquire) or 1
    local onQuest = (Enum and Enum.ItemBind and Enum.ItemBind.Quest) or 4
    if bindType == onPickup or bindType == onQuest then
        return false
    end
    return true
end

function GQ.Log:RepRank(standing)
    local map = self._repRankByName
    if not map then
        map = {
            Hated = 1, Hostile = 2, Unfriendly = 3, Neutral = 4,
            Friendly = 5, Honored = 6, Revered = 7, Exalted = 8,
        }
        self._repRankByName = map
    end
    return standing and map[standing]
end

function GQ.Log:RepStandingName(standingId)
    local names = self._repNameById
    if not names then
        names = {
            "Hated", "Hostile", "Unfriendly", "Neutral",
            "Friendly", "Honored", "Revered", "Exalted",
        }
        self._repNameById = names
    end
    return names[standingId]
end

function GQ.Log:FactionStandingId(standings, faction)
    if not standings or type(faction) ~= "string" or faction == "" then
        return nil
    end
    local have = standings[faction] or standings[string.lower(faction)]
    if have then
        return have
    end
    -- The client lists factions in its own language; data names them in English.
    local localized = GQ.TClient and GQ.TClient("faction", faction)
    if localized and localized ~= faction then
        have = standings[localized] or standings[string.lower(localized)]
        if have then
            return have
        end
    end
    local key = string.lower(faction)
    key = string.gsub(key, "^%s+", "")
    key = string.gsub(key, "%s+$", "")
    key = string.gsub(key, "^the ", "")
    return standings[key]
end

-- Both battleground factions on one item means each side buys it with its own standing.
function GQ.Log:ReputationRowApplies(reps, faction)
    local sides = self.BATTLEGROUND_REP_SIDE
    if not reps or not sides or not sides[faction] then
        return true
    end
    local alliance, horde = false, false
    for i = 1, #reps do
        local row = reps[i]
        local which = sides[row[1] or row.faction]
        if which == "Alliance" then
            alliance = true
        elseif which == "Horde" then
            horde = true
        end
    end
    if not (alliance and horde) then
        return true
    end
    local mine = GQ.GetEffectiveFaction and GQ:GetEffectiveFaction()
    if mine ~= "Alliance" and mine ~= "Horde" then
        return true
    end
    return sides[faction] == mine
end

function GQ.Log:ReputationRequirementLine(faction, standing)
    local need = self:RepRank(standing)
    local factionName = GQ.TN("faction", faction)
    local standings = self:PlayerFactionStandings()
    -- A failed read is not the same as a faction this character has never seen.
    if not standings then
        return string.format(L["\nRequires %s with %s."], L[standing], factionName)
    end
    local have = self:FactionStandingId(standings, faction)
    if not have then
        return string.format(
            L["\nRequires %s with %s. |cff6e1212You have not met this faction yet.|r"],
            L[standing],
            factionName
        )
    end
    local haveName = L[self:RepStandingName(have) or "Unknown"]
    local met = need and have >= need
    local color = met and "|cff0c4a1c" or "|cff6e1212"
    return string.format(
        L["\nRequires %s with %s. %sYour standing is %s.|r"],
        L[standing],
        factionName,
        color,
        haveName
    )
end

function GQ.Log:ReadFactionStandings()
    -- This character's reputation panel only. Nothing here is saved or shared.
    local ranks = {}
    local function note(name, standingId, isHeader, hasRep)
        if issecretvalue and (issecretvalue(name) or issecretvalue(standingId) or issecretvalue(isHeader)) then
            return
        end
        if type(name) ~= "string" or name == "" then
            return
        end
        standingId = tonumber(standingId)
        if not standingId or standingId < 1 then
            return
        end
        if isHeader and not hasRep then
            return
        end
        ranks[name] = standingId
        local key = string.lower(name)
        key = string.gsub(key, "^%s+", "")
        key = string.gsub(key, "%s+$", "")
        ranks[key] = standingId
        local bare = string.gsub(key, "^the ", "")
        ranks[bare] = standingId
    end

    local cRep = C_Reputation
    if cRep and cRep.GetNumFactions and cRep.GetFactionDataByIndex then
        local opened = {}
        local guard = 0
        while guard < 40 do
            guard = guard + 1
            local expanded = false
            local okCount, count = pcall(cRep.GetNumFactions)
            if not okCount or type(count) ~= "number" then
                break
            end
            for i = 1, count do
                local okRow, data = pcall(cRep.GetFactionDataByIndex, i)
                if okRow and type(data) == "table" and data.isHeader and data.isCollapsed and cRep.ExpandFactionHeader then
                    pcall(cRep.ExpandFactionHeader, i)
                    if type(data.name) == "string" then
                        opened[#opened + 1] = data.name
                    end
                    expanded = true
                    break
                end
            end
            if not expanded then
                break
            end
        end
        local okCount, count = pcall(cRep.GetNumFactions)
        if okCount and type(count) == "number" then
            for i = 1, count do
                local okRow, data = pcall(cRep.GetFactionDataByIndex, i)
                if okRow and type(data) == "table" then
                    note(data.name, data.reaction, data.isHeader, data.isHeaderWithRep)
                end
            end
        end
        if cRep.CollapseFactionHeader then
            for n = #opened, 1, -1 do
                local want = opened[n]
                local okBack, total = pcall(cRep.GetNumFactions)
                if okBack and type(total) == "number" then
                    for i = total, 1, -1 do
                        local okRow, data = pcall(cRep.GetFactionDataByIndex, i)
                        if okRow and type(data) == "table" and data.isHeader and not data.isCollapsed and data.name == want then
                            pcall(cRep.CollapseFactionHeader, i)
                            break
                        end
                    end
                end
            end
        end
        if next(ranks) then
            return ranks
        end
    end

    if not GetNumFactions or not GetFactionInfo then
        return nil
    end
    local opened = {}
    local guard = 0
    while guard < 30 do
        guard = guard + 1
        local expanded = false
        local count = GetNumFactions()
        for i = 1, count do
            local name, _, _, _, _, _, _, _, isHeader, isCollapsed = GetFactionInfo(i)
            if isHeader and isCollapsed and ExpandFactionHeader then
                ExpandFactionHeader(i)
                if name then
                    opened[#opened + 1] = name
                end
                expanded = true
                break
            end
        end
        if not expanded then
            break
        end
    end
    for i = 1, GetNumFactions() do
        local name, _, standingId, _, _, _, _, _, isHeader, _, hasRep = GetFactionInfo(i)
        note(name, standingId, isHeader, hasRep)
    end
    if CollapseFactionHeader then
        for n = #opened, 1, -1 do
            local want = opened[n]
            for i = GetNumFactions(), 1, -1 do
                local name, _, _, _, _, _, _, _, isHeader, isCollapsed = GetFactionInfo(i)
                if isHeader and not isCollapsed and name == want then
                    CollapseFactionHeader(i)
                    break
                end
            end
        end
    end
    if not next(ranks) then
        return nil
    end
    return ranks
end

-- The client names professions in its own language. The data uses English.
-- The language on screen is separate from the client, so the check follows
-- the skill line id. A specialization is still that profession.
GQ.Log.PROFESSIONS = {
    "Alchemy", "Blacksmithing", "Enchanting", "Engineering", "Fishing",
    "Herbalism", "Leatherworking", "Tailoring",
}
GQ.Log.PROFESSION_SKILL_LINE = {
    [129] = "First Aid",
    [164] = "Blacksmithing",
    [165] = "Leatherworking",
    [171] = "Alchemy",
    [182] = "Herbalism",
    [185] = "Cooking",
    [186] = "Mining",
    [197] = "Tailoring",
    [202] = "Engineering",
    [333] = "Enchanting",
    [356] = "Fishing",
    [393] = "Skinning",
    [9787] = "Blacksmithing",
    [9788] = "Blacksmithing",
    [17039] = "Blacksmithing",
    [17040] = "Blacksmithing",
    [17041] = "Blacksmithing",
    [10656] = "Leatherworking",
    [10658] = "Leatherworking",
    [10660] = "Leatherworking",
    [20219] = "Engineering",
    [20222] = "Engineering",
    [28672] = "Alchemy",
    [28675] = "Alchemy",
    [28677] = "Alchemy",
    [26797] = "Tailoring",
    [26798] = "Tailoring",
    [26801] = "Tailoring",
}
-- Names the skill list can return. A Spanish Era client says Marroquinería,
-- Botánica, and Costura. A specialization uses its own name.
GQ.Log.PROFESSION_CLIENT_NAMES = {
    ["Alchemie"] = "Alchemy",
    ["Alchimie"] = "Alchemy",
    ["Alquimia"] = "Alchemy",
    ["Алхимия"] = "Alchemy",
    ["연금술"] = "Alchemy",
    ["炼金术"] = "Alchemy",
    ["鍊金術"] = "Alchemy",
    ["Schmiedekunst"] = "Blacksmithing",
    ["Forge"] = "Blacksmithing",
    ["Herrería"] = "Blacksmithing",
    ["Ferraria"] = "Blacksmithing",
    ["Кузнечное дело"] = "Blacksmithing",
    ["대장기술"] = "Blacksmithing",
    ["锻造"] = "Blacksmithing",
    ["鍛造"] = "Blacksmithing",
    ["Verzauberkunst"] = "Enchanting",
    ["Enchantement"] = "Enchanting",
    ["Encantamiento"] = "Enchanting",
    ["Encantamento"] = "Enchanting",
    ["Наложение чар"] = "Enchanting",
    ["마법부여"] = "Enchanting",
    ["附魔"] = "Enchanting",
    ["Ingenieurskunst"] = "Engineering",
    ["Ingénierie"] = "Engineering",
    ["Ingeniería"] = "Engineering",
    ["Engenharia"] = "Engineering",
    ["Инженерное дело"] = "Engineering",
    ["기계공학"] = "Engineering",
    ["工程学"] = "Engineering",
    ["工程學"] = "Engineering",
    ["Angeln"] = "Fishing",
    ["Pêche"] = "Fishing",
    ["Pesca"] = "Fishing",
    ["Рыбная ловля"] = "Fishing",
    ["낚시"] = "Fishing",
    ["钓鱼"] = "Fishing",
    ["釣魚"] = "Fishing",
    ["Kräuterkunde"] = "Herbalism",
    ["Herboristerie"] = "Herbalism",
    ["Herboristería"] = "Herbalism",
    ["Botánica"] = "Herbalism",
    ["Herborismo"] = "Herbalism",
    ["Травничество"] = "Herbalism",
    ["약초채집"] = "Herbalism",
    ["草药学"] = "Herbalism",
    ["草藥學"] = "Herbalism",
    ["Lederverarbeitung"] = "Leatherworking",
    ["Travail du cuir"] = "Leatherworking",
    ["Peletería"] = "Leatherworking",
    ["Marroquinería"] = "Leatherworking",
    ["Couraria"] = "Leatherworking",
    ["Кожевничество"] = "Leatherworking",
    ["가죽세공"] = "Leatherworking",
    ["制皮"] = "Leatherworking",
    ["製皮"] = "Leatherworking",
    ["Dragonscale Leatherworking"] = "Leatherworking",
    ["Elemental Leatherworking"] = "Leatherworking",
    ["Tribal Leatherworking"] = "Leatherworking",
    ["Drachenlederverarbeitung"] = "Leatherworking",
    ["Elementarlederverarbeitung"] = "Leatherworking",
    ["Stammeslederverarbeitung"] = "Leatherworking",
    ["Travail du cuir d'écailles de dragon"] = "Leatherworking",
    ["Travail du cuir élémentaire"] = "Leatherworking",
    ["Travail du cuir tribal"] = "Leatherworking",
    ["Peletería de escamas de dragón"] = "Leatherworking",
    ["Peletería dragontina"] = "Leatherworking",
    ["Peletería elemental"] = "Leatherworking",
    ["Peletería tribal"] = "Leatherworking",
    ["Couraria Dragônica"] = "Leatherworking",
    ["Couraria Elemental"] = "Leatherworking",
    ["Couraria Tribal"] = "Leatherworking",
    ["Кожевничество: чешуя драконов"] = "Leatherworking",
    ["Кожевничество: сила стихий"] = "Leatherworking",
    ["Кожевничество: традиции предков"] = "Leatherworking",
    ["용비늘 가죽세공"] = "Leatherworking",
    ["원소 가죽세공"] = "Leatherworking",
    ["전통 가죽세공"] = "Leatherworking",
    ["龙鳞制皮"] = "Leatherworking",
    ["元素制皮"] = "Leatherworking",
    ["部族制皮"] = "Leatherworking",
    ["龍鱗製皮"] = "Leatherworking",
    ["元素製皮"] = "Leatherworking",
    ["部族製皮"] = "Leatherworking",
    ["Schneiderei"] = "Tailoring",
    ["Couture"] = "Tailoring",
    ["Sastrería"] = "Tailoring",
    ["Costura"] = "Tailoring",
    ["Alfaiataria"] = "Tailoring",
    ["Портняжное дело"] = "Tailoring",
    ["재봉술"] = "Tailoring",
    ["裁缝"] = "Tailoring",
    ["裁縫"] = "Tailoring",
}
function GQ.Log:EnglishProfession(name)
    if not self.englishProfession then
        self.englishProfession = {}
        local ui = GQ.LocaleUI or {}
        for i = 1, #self.PROFESSIONS do
            local english = self.PROFESSIONS[i]
            self.englishProfession[english] = english
            local shown = ui[english]
            if type(shown) == "string" and shown ~= "" then
                self.englishProfession[shown] = english
            end
        end
        local client = self.PROFESSION_CLIENT_NAMES
        if client then
            for shown, english in pairs(client) do
                self.englishProfession[shown] = english
            end
        end
    end
    return self.englishProfession[name] or name
end

function GQ.Log:ReadProfessionRanks()
    local ranks = {}
    local scanned = false
    local function note(name, rank)
        if issecretvalue and issecretvalue(name) then
            return
        end
        if type(name) == "string" then
            name = self:EnglishProfession(name)
        end
        rank = tonumber(rank)
        if type(name) ~= "string" or name == "" or not rank or rank <= 0 then
            return
        end
        if not ranks[name] or rank > ranks[name] then
            ranks[name] = rank
        end
    end

    local count = 0
    if GetNumSkillLines then
        local ok, n = pcall(GetNumSkillLines)
        if ok and type(n) == "number" then
            count = n
        end
    end
    if count == 0 and ExpandSkillHeader then
        pcall(ExpandSkillHeader, 0)
        if GetNumSkillLines then
            local ok, n = pcall(GetNumSkillLines)
            if ok and type(n) == "number" then
                count = n
            end
        end
    end
    if GetSkillLineInfo and count > 0 then
        for i = 1, count do
            local ok, name, _, _, rank = pcall(GetSkillLineInfo, i)
            if ok then
                note(name, rank)
            end
        end
    end

    -- The profession window on Forever does not fill the skill-line list.
    -- GetProfessions still has the rank shown there (Leatherworking 157/225).
    if GetProfessions and GetProfessionInfo then
        local ok, a, b, c, d, e, f = pcall(GetProfessions)
        if ok then
            scanned = true
            local indexes = { a, b, c, d, e, f }
            for i = 1, #indexes do
                local index = indexes[i]
                if index then
                    local got, name, _, skillLevel, _, _, _, skillLine = pcall(GetProfessionInfo, index)
                    if got then
                        local lineId = tonumber(skillLine)
                        local english = lineId and self.PROFESSION_SKILL_LINE[lineId]
                        if english then
                            name = english
                        end
                        note(name, skillLevel)
                    end
                end
            end
        end
    end

    if GetTradeSkillLine then
        local ok, name, rank = pcall(GetTradeSkillLine)
        if ok and type(name) == "string" and name ~= "" then
            note(name, rank)
            scanned = true
        end
    end
    if not scanned and count > 0 then
        scanned = true
    end

    return ranks, scanned
end

function GQ.Log:PlayerFactionStandings()
    if self._playerRep == nil then
        local ok, ranks = pcall(function()
            return self:ReadFactionStandings()
        end)
        if ok and type(ranks) == "table" then
            self._playerRep = ranks
        end
    end
    if type(self._playerRep) ~= "table" then
        return nil
    end
    return self._playerRep
end

function GQ.Log:PlayerProfessionRanks()
    local cached = self._playerProf
    if type(cached) == "table" and next(cached) then
        return cached
    end
    local ranks = self:ReadProfessionRanks()
    if type(ranks) == "table" and next(ranks) then
        self._playerProf = ranks
    end
    return ranks or {}
end

function GQ.Log:SameRankMap(previous, current)
    if not previous or not current then
        return false
    end
    for key, value in pairs(previous) do
        if current[key] ~= value then
            return false
        end
    end
    for key, value in pairs(current) do
        if previous[key] ~= value then
            return false
        end
    end
    return true
end

function GQ.Log:NoteObtainabilityChanged()
    if not self:PlayStyleWatchesProfessions() then
        self._repSnapshot = nil
        self._profSnapshot = nil
        return
    end
    self._playerRep = nil
    self._playerProf = nil
    local rep = self:PlayerFactionStandings()
    local prof = self:PlayerProfessionRanks()
    if not rep then
        return
    end
    local changed = false
    if self._repSnapshot and next(rep) then
        if not next(self._repSnapshot) or not self:SameRankMap(self._repSnapshot, rep) then
            changed = true
        end
    end
    if self._profSnapshot and next(prof) then
        if not next(self._profSnapshot) or not self:SameRankMap(self._profSnapshot, prof) then
            changed = true
        end
    end
    self._repSnapshot = rep
    self._profSnapshot = prof
    self._playerRep = rep
    self._playerProf = prof
    if not changed then
        return
    end
    self:InvalidateSourceFilterCache()
    self:ScheduleListRefresh()
    if GQ.Indicator and GQ.Indicator.ScheduleRebuildCache then
        GQ.Indicator:ScheduleRebuildCache()
    end
end

function GQ.Log:HuntTooltipText(entry)
    local audit = GQ.Data and GQ.Data.foreverAudit
    local row = audit and entry and entry.itemId and audit[entry.itemId]
    return row and row.tip or nil
end

function GQ.Log:CraftBindsOnPickup(entry)
    local tip = self:HuntTooltipText(entry)
    if tip and string.find(tip, "Binds when picked up", 1, true) then
        return true
    end
    if tip and string.find(tip, "Binds when equipped", 1, true) then
        return false
    end
    return GQ.Equip and GQ.Equip.IsBindOnPickup and GQ.Equip:IsBindOnPickup(entry.itemId) == true
end

-- A "Requires Engineering (100)" line before the set block is a wear
-- requirement. The same words inside a set are the recipe.
function GQ.Log:ProfessionWearSkill(entry)
    local tip = self:HuntTooltipText(entry)
    if not tip or tip == "" then
        return nil, nil
    end
    local prof, need
    for line in string.gmatch(tip, "[^\n]+") do
        if string.find(line, "%(%d+/%d+%)") then
            break
        end
        local wearProf, wearNeed = string.match(line, "^Requires (%a+) %((%d+)%)")
        if wearProf and wearProf ~= "Level" then
            prof = wearProf
            need = tonumber(wearNeed)
        end
    end
    return prof, need
end

function GQ.Log:EntryBlockedToday(entry)
    if not entry then
        return false
    end
    local reps = entry.reqRep
    if reps then
        local standings = self:PlayerFactionStandings()
        if standings then
            for i = 1, #reps do
                local row = reps[i]
                local faction = row[1] or row.faction
                if self:ReputationRowApplies(reps, faction) then
                    local need = self:RepRank(row[2] or row.standing)
                    local have = self:FactionStandingId(standings, faction)
                    if need and (not have or have < need) then
                        return true
                    end
                end
            end
        end
    end
    local src = GQ.NormalizeSourceType and GQ:NormalizeSourceType(entry.sourceType or "") or (entry.sourceType or "")
    -- reqSkills is the "Requires Engineering (100)" line. That is the skill
    -- to wear the item. The recipe skill is separate, and a bind-on-equip
    -- craft stays unless this line is set. Flying Tiger Goggles are that
    -- case: Engineering 100 to equip, and the same number happens to be the
    -- recipe.
    local skills = entry.reqSkills
    if skills then
        local ranks = self:PlayerProfessionRanks()
        for i = 1, #skills do
            local row = skills[i]
            local prof = row and row[1]
            local need = row and (row[2] or 1) or 1
            if prof and (ranks[self:EnglishProfession(prof)] or 0) < need then
                return true
            end
        end
    end
    if src ~= "profession" then
        return false
    end
    if self:CraftBindsOnPickup(entry) then
        local prof = entry.profession
        local need = 1
        if GQ.Data and GQ.Data.ProfessionCraftRequirement then
            local craftProf, craftSkill = GQ.Data:ProfessionCraftRequirement(entry)
            if craftSkill and craftSkill > 0 then
                need = craftSkill
                prof = craftProf or prof
            end
        end
        if need <= 1 then
            local stated = entry.instructions and entry.instructions:match("requires skill (%d+)")
            if stated then
                need = tonumber(stated) or 1
            end
        end
        local have = prof and (self:PlayerProfessionRanks()[prof] or 0) or 0
        if have < need then
            return true
        end
    else
        local wearProf, wearNeed = self:ProfessionWearSkill(entry)
        if wearProf and wearNeed and (self:PlayerProfessionRanks()[wearProf] or 0) < wearNeed then
            return true
        end
    end
    return false
end

GQ.Log.GATHERING_PROFESSIONS = { Fishing = true, Skinning = true, Mining = true, Herbalism = true }

-- A recipe can be bought, looted from a boss, or come from a quest, and the
-- hunt is filed under that source. CraftSkills knows the item is made.
function GQ.Log:CraftedProfession(entry)
    if not entry or not entry.itemId then
        return nil
    end
    local known = GQ.CraftSkills and GQ.CraftSkills[entry.itemId]
    local prof = known and known.profession
    if not prof then
        local src = GQ.NormalizeSourceType and GQ:NormalizeSourceType(entry.sourceType or "") or (entry.sourceType or "")
        if src ~= "profession" then
            return nil
        end
        prof = entry.profession or ""
    end
    prof = self:EnglishProfession(prof)
    if self.GATHERING_PROFESSIONS[prof] then
        return nil
    end
    return prof
end

function GQ.Log:CraftSkillNeeded(entry)
    local known = GQ.CraftSkills and entry.itemId and GQ.CraftSkills[entry.itemId]
    local need = known and known.skill
    if (not need or need <= 0) and GQ.Data and GQ.Data.ProfessionCraftRequirement then
        local _, craftSkill = GQ.Data:ProfessionCraftRequirement(entry)
        need = craftSkill
    end
    if not need or need <= 1 then
        local stated = entry.instructions and entry.instructions:match("requires skill (%d+)")
        need = stated and tonumber(stated) or need
    end
    return need or 1
end

-- The recipe can be bought or traded. The skill to make the piece cannot,
-- so a bind-on-pickup craft stays only once this character can make it.
function GQ.Log:EntryIsForeignBoPCraft(entry)
    local prof = self:CraftedProfession(entry)
    if not prof or not self:CraftBindsOnPickup(entry) then
        return false
    end
    if prof == "" then
        return true
    end
    return (self:PlayerProfessionRanks()[prof] or 0) < self:CraftSkillNeeded(entry)
end

function GQ.Log:EntryMatchesPlayStyle(entry)
    if self:NoDungeonsEnabled() and self:EntryRequiresInstance(entry) then
        return false
    end
    if self:DungeonEnjoyerEnabled() and not self:EntryRequiresInstance(entry) then
        return false
    end
    if self:GetItTodayEnabled() and self:EntryBlockedToday(entry) then
        return false
    end
    if self:ManageableDungeonsEnabled() and self:DungeonDropTooSoon(entry) then
        return false
    end
    if self:ManageableQuestsEnabled() and self:QuestRewardTooHard(entry) then
        return false
    end
    if self:BuyItEnabled() and not self:EntryCanBeBought(entry) then
        return false
    end
    -- Crafts stay on the list. The zone test is for quests, rares, world
    -- drops, and the other hunts that have a place.
    if self:FocusZoneEnabled() and not self:EntryInPlayerZone(entry) and not self:CraftedProfession(entry) then
        return false
    end
    if self:TheirCitiesEnabled() and self:EntryInEnemyCityDungeon(entry) then
        return false
    end
    if self:NoZephrasEnabled() and self:EntryOnlyOnZephras(entry) then
        return false
    end
    if self:NoCraftedBoPEnabled() and self:EntryIsForeignBoPCraft(entry) then
        return false
    end
    return true
end

function GQ.Log:SourceFilterActive()
    local hidden = self:GetHiddenSources()
    for _, opt in ipairs(SOURCE_FILTERS) do
        if hidden[opt.id] then
            return true
        end
    end
    return self:ProfessionSubfilterActive() or self:DungeonSubfilterActive() or self:TrashSubfilterActive() or self:VendorSubfilterActive() or self:QuestSubfilterActive()
end

function GQ.Log:EntrySourceAllowed(entry)
    if not self:SourceFilterActive() then
        return true
    end
    local hidden = self:GetHiddenSources()
    local allHidden = true
    for _, opt in ipairs(SOURCE_FILTERS) do
        if not hidden[opt.id] then
            allHidden = false
            break
        end
    end
    if allHidden then
        return false
    end
    local src = GQ:NormalizeSourceType((entry and entry.sourceType) or "unknown")
    local known = false
    for _, opt in ipairs(SOURCE_FILTERS) do
        if opt.id == src then
            known = true
            break
        end
    end
    -- A source with no checkbox was treated as allowed, so fishing showed on a
    -- Boss drop list. Unlisted sources stay off a filtered list.
    if not known then
        return false
    end
    if hidden[src] then
        return false
    end
    if src == "profession" then
        local name = entry and entry.profession
        if (not name or name == "") and entry and entry.sourceType == "fishing" then
            name = "Fishing"
        end
        if name and name ~= "" and self:GetHiddenProfessions()[name] then
            return false
        end
    end
    -- A piece that requires the profession to wear leaves when that box is
    -- off, including a craft whose source line and the wear line differ.
    local wearSkills = entry and entry.reqSkills
    if wearSkills then
        local hiddenProfs = self:GetHiddenProfessions()
        for i = 1, #wearSkills do
            local row = wearSkills[i]
            local wearName = row and row[1]
            if wearName and wearName ~= "" and hiddenProfs[wearName] then
                return false
            end
        end
    end
    if src == "boss_drop" and self:GetHiddenDungeons()[self:BossDungeonKey(entry)] then
        return false
    end
    if src == "raid_trash" and self:GetHiddenTrashDungeons()[self:BossDungeonKey(entry)] then
        return false
    end
    if src == "vendor" then
        local rep, honor = self:VendorFlags(entry)
        local hiddenVendors = self:GetHiddenVendors()
        if rep and hiddenVendors.reputation then
            return false
        end
        if honor and hiddenVendors.honor then
            return false
        end
        if not rep and not honor and hiddenVendors.gold then
            return false
        end
    end
    if src == "quest_reward" then
        local hiddenQuests = self:GetHiddenQuests()
        if self:EntryRequiresInstance(entry) then
            if hiddenQuests.dungeon then
                return false
            end
        elseif hiddenQuests.regular then
            return false
        end
        local chainKind = self:QuestChainFilterKind(entry)
        if chainKind and hiddenQuests[chainKind] then
            return false
        end
    end
    return true
end

-- "chain" is a series of at least two quests. "single" is a series Wowhead
-- listed as only the reward quest. No stored series is neither, so those
-- hunts stay up when either box is cleared.
function GQ.Log:QuestChainFilterKind(entry)
    if GQ.Data and GQ.Data.QuestChainSteps and GQ.Data:QuestChainSteps(entry) then
        return "chain"
    end
    local row = GQ.Data and GQ.Data.questChain and entry and entry.itemId and GQ.Data.questChain[entry.itemId]
    if type(row) == "number" and row >= 2 then
        return "chain"
    end
    if type(row) == "number" and row == 1 then
        return "single"
    end
    return nil
end

function GQ.Log:GetBisProfessionNames()
    return PROFESSION_FILTERS
end

function GQ.Log:CopyFilterDraft()
    local sources = {}
    local hidden = self:GetHiddenSources()
    for _, opt in ipairs(SOURCE_FILTERS) do
        if hidden[opt.id] then
            sources[opt.id] = true
        end
    end
    local professions = {}
    local hiddenProfs = self:GetHiddenProfessions()
    for i = 1, #PROFESSION_FILTERS do
        local name = PROFESSION_FILTERS[i]
        if hiddenProfs[name] then
            professions[name] = true
        end
    end
    local dungeons = {}
    local hiddenDungeons = self:GetHiddenDungeons()
    local dungeonList = self.DUNGEON_FILTERS or {}
    for i = 1, #dungeonList do
        local name = dungeonList[i]
        if hiddenDungeons[name] then
            dungeons[name] = true
        end
    end
    local trash = {}
    local hiddenTrash = self:GetHiddenTrashDungeons()
    for i = 1, #dungeonList do
        local name = dungeonList[i]
        if hiddenTrash[name] then
            trash[name] = true
        end
    end
    local vendors = {}
    local hiddenVendors = self:GetHiddenVendors()
    local vendorKinds = self.VENDOR_KINDS or {}
    for i = 1, #vendorKinds do
        local kind = vendorKinds[i].id
        if hiddenVendors[kind] then
            vendors[kind] = true
        end
    end
    local quests = {}
    local hiddenQuests = self:GetHiddenQuests()
    local questKinds = self.QUEST_KINDS or {}
    for i = 1, #questKinds do
        local kind = questKinds[i].id
        if hiddenQuests[kind] then
            quests[kind] = true
        end
    end
    self._filterDraft = { sources = sources, professions = professions, dungeons = dungeons, trashDungeons = trash, vendors = vendors, quests = quests }
    return self._filterDraft
end

function GQ.Log:CommitSourceFilter()
    self:UpdateSourceFilterButton()
    self:InvalidateSourceFilterCache()
    self:ScheduleListRefresh()
    if GQ.Indicator and GQ.Indicator.ScheduleRebuildCache then
        GQ.Indicator:ScheduleRebuildCache()
    end
end

function GQ.Log:ApplyFilterDraft()
    local draft = self._filterDraft
    if not draft then
        return
    end
    local hidden = self:GetHiddenSources()
    for _, opt in ipairs(SOURCE_FILTERS) do
        if draft.sources[opt.id] then
            hidden[opt.id] = true
        else
            hidden[opt.id] = nil
        end
    end
    local hiddenProfs = self:GetHiddenProfessions()
    local clear = {}
    for name in pairs(hiddenProfs) do
        clear[#clear + 1] = name
    end
    for i = 1, #clear do
        hiddenProfs[clear[i]] = nil
    end
    for name, hiddenName in pairs(draft.professions) do
        if hiddenName then
            hiddenProfs[name] = true
        end
    end
    local hiddenDungeons = self:GetHiddenDungeons()
    local clearDungeons = {}
    for name in pairs(hiddenDungeons) do
        clearDungeons[#clearDungeons + 1] = name
    end
    for i = 1, #clearDungeons do
        hiddenDungeons[clearDungeons[i]] = nil
    end
    for name, hiddenName in pairs(draft.dungeons or {}) do
        if hiddenName then
            hiddenDungeons[name] = true
        end
    end
    local hiddenTrash = self:GetHiddenTrashDungeons()
    local clearTrash = {}
    for name in pairs(hiddenTrash) do
        clearTrash[#clearTrash + 1] = name
    end
    for i = 1, #clearTrash do
        hiddenTrash[clearTrash[i]] = nil
    end
    for name, hiddenName in pairs(draft.trashDungeons or {}) do
        if hiddenName then
            hiddenTrash[name] = true
        end
    end
    local hiddenVendors = self:GetHiddenVendors()
    local clearVendors = {}
    for name in pairs(hiddenVendors) do
        clearVendors[#clearVendors + 1] = name
    end
    for i = 1, #clearVendors do
        hiddenVendors[clearVendors[i]] = nil
    end
    for name, hiddenName in pairs(draft.vendors or {}) do
        if hiddenName then
            hiddenVendors[name] = true
        end
    end
    local hiddenQuests = self:GetHiddenQuests()
    local clearQuests = {}
    for name in pairs(hiddenQuests) do
        clearQuests[#clearQuests + 1] = name
    end
    for i = 1, #clearQuests do
        hiddenQuests[clearQuests[i]] = nil
    end
    for name, hiddenName in pairs(draft.quests or {}) do
        if hiddenName then
            hiddenQuests[name] = true
        end
    end
    self:CommitSourceFilter()
    self:RefreshApplyFilterButtons()
end

function GQ.Log:FlagsDiffer(draftMap, liveMap)
    draftMap = draftMap or {}
    liveMap = liveMap or {}
    for key, value in pairs(draftMap) do
        if value and not liveMap[key] then
            return true
        end
    end
    for key, value in pairs(liveMap) do
        if value and not draftMap[key] then
            return true
        end
    end
    return false
end

function GQ.Log:FilterDraftChanged()
    local draft = self._filterDraft
    if not draft then
        return false
    end
    if self:FlagsDiffer(draft.sources, self:GetHiddenSources()) then
        return true
    end
    if self:FlagsDiffer(draft.professions, self:GetHiddenProfessions()) then
        return true
    end
    if self:FlagsDiffer(draft.dungeons, self:GetHiddenDungeons()) then
        return true
    end
    if self:FlagsDiffer(draft.trashDungeons, self:GetHiddenTrashDungeons()) then
        return true
    end
    if self:FlagsDiffer(draft.vendors, self:GetHiddenVendors()) then
        return true
    end
    if self:FlagsDiffer(draft.quests, self:GetHiddenQuests()) then
        return true
    end
    return false
end

function GQ.Log:RefreshApplyFilterButtons()
    local changed = self:FilterDraftChanged()
    local menu = self.frame and self.frame.sourceFilterMenu
    if menu and menu.applyBtn then
        menu.applyBtn:SetEnabled(changed)
    end
    if not menu then
        return
    end
    local branches = { menu.profBranch, menu.dungeonBranch, menu.trashBranch, menu.vendorBranch, menu.questBranch }
    for i = 1, #branches do
        local btn = branches[i] and branches[i].applyBtn
        if btn then
            btn:SetEnabled(changed)
        end
    end
end

function GQ.Log:InvalidateActiveListCaches()
    self._activeListCachesReady = false
    self._activeListCacheContext = nil
    self._completedBySlot = nil
    self._completedItemKeysBySlot = nil
    self._obtainedItemIdSet = nil
    self._ownedItemIdSet = nil
    self._heldOffHand = nil
    self._heldOffBand = nil
    self._weaponPool = nil
    self._weaponPoolBand = nil
    self._weaponStyles = nil
    self._weaponStylesBand = nil
    self._weaponTrueList = nil
    self._weaponTrueBand = nil
    self:InvalidateSourceFilterCache()
end

function GQ.Log:GetActiveListCacheContextKey()
    local spec = GQ.GetEffectiveSpec and GQ:GetEffectiveSpec() or ""
    return table.concat({
        tostring(GQ:GetEffectiveClass()),
        tostring(GQ:GetEffectiveLevel()),
        tostring(spec),
        tostring(GQ:GetEffectiveFaction()),
        self:NoDungeonsEnabled() and "nodung" or "",
        self:DungeonEnjoyerEnabled() and "enjoy" or "",
        self:GetItTodayEnabled() and "today" or "",
        self:ManageableDungeonsEnabled() and "mdung" or "",
        self:ManageableQuestsEnabled() and "manage" or "",
        self:BuyItEnabled() and "buy" or "",
        self:FocusZoneEnabled() and ("zone:" .. self:PlayerZoneName()) or "",
        self:TheirCitiesEnabled() and "theircities" or "",
        self:NoZephrasEnabled() and "nozephras" or "",
        self:NoCraftedBoPEnabled() and "nocraftbop" or "",
    }, "|")
end

-- Rank lists and the weapon pool are the unfiltered order. A play style only
-- hides rows, so a toggle must not build a second copy of that pool. Only
-- Guide Gear replaces the order, and that is the one flag in this key.
function GQ.Log:GetRankCacheKey()
    local spec = GQ.GetEffectiveSpec and GQ:GetEffectiveSpec() or ""
    return table.concat({
        tostring(GQ:GetEffectiveClass()),
        tostring(GQ:GetEffectiveLevel()),
        tostring(spec),
        tostring(GQ:GetEffectiveFaction()),
        self:OnlyGuideGearEnabled() and "guide" or "",
    }, "|")
end

function GQ.Log:ForEachOwnedItemLink(callback)
    if not callback then
        return
    end
    pcall(function()
        for invSlot = 1, 19 do
            local link = GetInventoryItemLink("player", invSlot)
            if link then
                callback(link)
            end
        end
        local numBags = NUM_BAG_SLOTS or 4
        for bag = 0, numBags do
            local numSlots = GetBagSlotCount(bag)
            for slot = 1, numSlots do
                local link = GetBagItemLink(bag, slot)
                if link then
                    callback(link)
                end
            end
        end
    end)
end

function GQ.Log:ForEachOwnedItemId(callback)
    if not callback then
        return
    end
    self:ForEachOwnedItemLink(function(link)
        callback(ItemLinkToId(link))
    end)
end

function GQ.Log:EntrySuffixOwned(entry, links)
    if not entry or not entry.suffix or entry.suffix == "" then
        return false
    end
    if GQ.Data.EnrichEntrySuffix then
        GQ.Data:EnrichEntrySuffix(entry)
    end
    for i = 1, #links do
        if GQ.Data:EntrySuffixMatchesLink(entry, links[i]) then
            return true
        end
    end
    return false
end

function GQ.Log:InvalidateSourceFilterCache()
    self._filteredTopBySlot = nil
    -- The weapon hunt list is the source filter and the weapon filter together.
    -- Drop the saved rows. The rank list stays. The hand and type boxes are
    -- rebuilt from what that filter still leaves.
    self._weaponFiltered = nil
    self._weaponStyleNow = nil
    self._weaponMenuStyles = nil
    self._weaponMenuStylesBand = nil
    -- Which hands exist is read from the weapon pool. Only Guide Gear swaps
    -- that pool for the page, and this cache used to keep the page's hands
    -- after the card was turned off, so a one-hander on the rank list had
    -- no checkbox that would stay on.
    self._weaponStyles = nil
    self._weaponStylesBand = nil
    -- Shields and held items keep their own hunt rows. That list is filtered
    -- when it is built, then saved for the level and spec. The source filter
    -- is not part of that key, so a Boss drop list was still the old world
    -- drops until the level changed. Drop it with the other filtered rows.
    self._heldOffHand = nil
    self._heldOffBand = nil
end

function GQ.Log:EnsureActiveListCaches()
    local ctx = self:GetActiveListCacheContextKey()
    if self._activeListCachesReady and self._activeListCacheContext == ctx then
        return
    end
    self._activeListCacheContext = ctx
    -- The filtered slot list is keyed only by slot. A new level, class, or
    -- spec must not keep the previous character's rows.
    self._filteredTopBySlot = nil
    self._completedBySlot = nil

    self:CollectCompletedBySlot()

    local keysBySlot = {}
    for slotName, entries in pairs(self._completedBySlot or {}) do
        local keys = {}
        for i = 1, #entries do
            local key = GQ.Data:EntryListKey(entries[i])
            if key then
                keys[key] = true
            end
        end
        keysBySlot[slotName] = keys
    end
    self._completedItemKeysBySlot = keysBySlot

    local obtained = {}
    local function markItemId(itemId)
        if itemId then
            obtained[tostring(itemId)] = true
        end
    end

    local progress = CharProgress()
    for itemKey in pairs(progress.obtainedItems or {}) do
        markItemId(tonumber(itemKey) or itemKey)
    end
    -- A saved id of the faction that is not expanded has no entry. Its item
    -- id is the third field of the hunt id.
    local function markHuntId(id)
        local entry = GQ.Data:GetEntryById(id)
        if entry then
            markItemId(entry.itemId)
        elseif type(id) == "string" and GQ.Data.IsUnexpandedHuntId and GQ.Data:IsUnexpandedHuntId(id) then
            markItemId(id:match("^gen:%a+:(%d+):"))
        end
    end
    for id in pairs(progress.obtained or {}) do
        markHuntId(id)
    end
    for id, record in pairs(progress.hunts or {}) do
        if NormalizeHuntStatus(record.status) == "completed" then
            markHuntId(id)
        end
    end
    self._obtainedItemIdSet = obtained
    self:EnsureOwnedItemSets()

    self._activeListCachesReady = true
end

-- Worn and bagged items, read once per bag or equipment change. The active
-- list checks every candidate against these instead of walking the bags.
function GQ.Log:EnsureOwnedItemSets()
    if self._ownedItemIdSet and not self._ownedItemsDirty then
        return
    end
    self._ownedItemsDirty = nil
    local owned, links = {}, {}
    self:ForEachOwnedItemLink(function(link)
        local itemId = ItemLinkToId(link)
        if itemId then
            owned[tostring(itemId)] = true
            links[#links + 1] = link
        end
    end)
    self._ownedItemIdSet = owned
    self._ownedItemLinks = links
end

function GQ.Log:MarkOwnedItemsDirty()
    self._ownedItemsDirty = true
end

function GQ.Log:EntryOwnedOrObtainedFast(entry)
    if GetObtainedTimestamp(entry.id) then
        return true
    end
    local record = GetHuntRecord(entry.id)
    if record and NormalizeHuntStatus(record.status) == "completed" then
        return true
    end
    if PlayerHasProducedProfessionItem(entry) then
        return true
    end
    self:EnsureOwnedItemSets()
    if entry.suffix and entry.suffix ~= "" then
        return self:EntrySuffixOwned(entry, self._ownedItemLinks or {})
    end
    local key = entry.itemId and tostring(entry.itemId)
    return key ~= nil and ((self._obtainedItemIdSet and self._obtainedItemIdSet[key])
        or (self._ownedItemIdSet and self._ownedItemIdSet[key])) and true or false
end

function GQ.Log:EntryHiddenFromActiveFast(entry, slotName)
    if not entry then
        return true
    end
    self:EnsureActiveListCaches()

    slotName = GQ.Data:NormalizeSlotName(slotName or entry.slot)
    local itemKey = GQ.Data:EntryListKey(entry)
    local completedKeys = self._completedItemKeysBySlot and self._completedItemKeysBySlot[slotName]
    if itemKey and completedKeys and completedKeys[itemKey] then
        return true
    end
    if entry.itemId then
        self:EnsureOwnedItemSets()
        local key = tostring(entry.itemId)
        if (self._obtainedItemIdSet and self._obtainedItemIdSet[key])
            or (self._ownedItemIdSet and self._ownedItemIdSet[key]) then
            return true
        end
    end
    if self:IsHuntRemoved(entry) then
        return true
    end
    return false
end

function GQ.Log:GetFilteredTopForSlot(slotName)
    -- A filter can use an earlier level band, so a slot still shows the best
    -- allowed piece the character can equip when this level's band has none.
    slotName = GQ.Data:NormalizeSlotName(slotName)
    if slotName == "MainHand" or (slotName == "SecondaryHand" and GQ.Data:CanDualWield() and self:WeaponStyleEnabled("off")) then
        local list = self:FilteredWeaponEntries()
        local out = {}
        local claimed = {}
        local function entryStyle(entry)
            if GQ.Data:EntryIsTwoHand(entry) then
                return "two"
            end
            return "one"
        end
        if slotName == "SecondaryHand" then
            -- A unique weapon stays on the main hand. It is not also rank 1 off hand.
            for i = 1, #list do
                if GQ.Data:WeaponFitsPaperSlot(list[i], "MainHand", entryStyle(list[i])) and list[i].itemId then
                    claimed[list[i].itemId] = true
                end
            end
        end
        for i = 1, #list do
            local entry = list[i]
            if GQ.Data:WeaponFitsPaperSlot(entry, slotName, entryStyle(entry)) and not claimed[entry.itemId] then
                out[#out + 1] = entry
            end
        end
        if slotName == "SecondaryHand" and #out < 3 then
            local pool = self:CollectWeaponPool()
            local seenName = {}
            for i = 1, #out do
                local name = (GQ.Data.GetEntryDisplayName and GQ.Data:GetEntryDisplayName(out[i])) or ""
                if name ~= "" then
                    seenName[name] = true
                end
            end
            for i = 1, #pool do
                if #out >= 3 then
                    break
                end
                local entry = pool[i]
                local name = (GQ.Data.GetEntryDisplayName and GQ.Data:GetEntryDisplayName(entry)) or ""
                if self:WeaponShownInHunt(entry)
                    and GQ.Data:WeaponFitsPaperSlot(entry, "SecondaryHand", entryStyle(entry))
                    and not claimed[entry.itemId]
                    and (name == "" or not seenName[name]) then
                    if name ~= "" then
                        seenName[name] = true
                    end
                    if entry.itemId then
                        claimed[entry.itemId] = true
                    end
                    out[#out + 1] = entry
                end
            end
        end
        return out
    end
    self:EnsureActiveListCaches()

    self._filteredTopBySlot = self._filteredTopBySlot or {}
    local cached = self._filteredTopBySlot[slotName]
    if cached then
        return cached
    end

    local pool = {}
    local seen = {}
    local playerLevel = GQ:GetEffectiveLevel()
    local equip = GQ.Equip

    for _, key in ipairs(GQ.Data:GetCandidateSlotKeys(slotName)) do
        for _, entry in ipairs(GQ.Data:GetClassSlotEntryList(key, true) or {}) do
            if entry and entry.id and not seen[entry.id]
                and not entry.healOnly
                and playerLevel >= (entry.minLevel or 1)
                and self:EntrySourceAllowed(entry)
                and self:EntryMatchesPlayStyle(entry)
                and not self:EntryHiddenFromActiveFast(entry, slotName)
                and GQ.Data:ShouldShowEntry(entry)
                and GQ.Data:EntryMatchesPlayer(entry)
                and GQ.Data:EntryFitsPaperDollSlot(entry, slotName)
                and (not equip or not equip.EntryArmorIsWearable or equip:EntryArmorIsWearable(entry, slotName))
                and (not equip or not equip.EntryMatchesSpec or equip:EntryMatchesSpec(entry))
                and (not equip or not equip.MeetsRequiredLevel or equip:MeetsRequiredLevel(entry.itemId, playerLevel))
            then
                seen[entry.id] = true
                pool[#pool + 1] = entry
            end
        end
    end

    local guided = self:GuideOrderedEntries(pool)
    if guided ~= pool then
        pool = guided
    else
        table.sort(pool, function(a, b)
            local levelA = a.minLevel or 0
            local levelB = b.minLevel or 0
            if levelA ~= levelB then
                return levelA > levelB
            end
            local scoreA = a.pipelineScore or 0
            local scoreB = b.pipelineScore or 0
            if scoreA ~= scoreB then
                return scoreA > scoreB
            end
            return (a.curatedRank or 99) < (b.curatedRank or 99)
        end)
    end

    local results = {}
    local seenName = {}
    for i = 1, #pool do
        if #results >= 3 then
            break
        end
        local entry = pool[i]
        local name = GQ.Data.GetItemDisplayName and GQ.Data:GetItemDisplayName(entry.itemId)
        if not (name and name ~= "" and seenName[name]) then
            if name and name ~= "" then
                seenName[name] = true
            end
            results[#results + 1] = entry
        end
    end
    self._filteredTopBySlot[slotName] = results
    return results
end

function GQ.Log:GetCompletedItemKeysForSlot(slotName)
    self:EnsureActiveListCaches()
    slotName = GQ.Data:NormalizeSlotName(slotName)
    return (self._completedItemKeysBySlot and self._completedItemKeysBySlot[slotName]) or {}
end

function GQ.Log:ShouldHideFromActiveList(entry, slotName, completedItemKeys)
    if self:EntryHiddenFromActiveFast(entry, slotName) then
        return true
    end

    if not completedItemKeys and slotName then
        completedItemKeys = self:GetCompletedItemKeysForSlot(slotName)
    end

    local itemKey = GQ.Data:EntryListKey(entry)
    if itemKey and completedItemKeys and completedItemKeys[itemKey] then
        return true
    end

    if self:EntryOwnedOrObtainedFast(entry) then
        return true
    end

    if self:IsHuntRemoved(entry) then
        return true
    end

    return false
end

function GQ.Log:HuntsPerSlot()
    local settings = GearQuestForeverDB and GearQuestForeverDB.settings
    local count = settings and tonumber(settings.huntsPerSlot) or 3
    count = math.floor(count + 0.5)
    if count < 3 then
        count = 3
    elseif count > 10 then
        count = 10
    end
    return count
end

function GQ.Log:SetHuntsPerSlot(count)
    count = math.floor((tonumber(count) or 3) + 0.5)
    if count < 3 then
        count = 3
    elseif count > 10 then
        count = 10
    end
    GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
    if GearQuestForeverDB.settings.huntsPerSlot == count then
        return
    end
    GearQuestForeverDB.settings.huntsPerSlot = count
    self._weaponFiltered = nil
    self._heldOffHand = nil
    self._heldOffBand = nil
    self:ScheduleListRefresh()
    if GQ.Indicator and GQ.Indicator.ScheduleRebuildCache then
        GQ.Indicator:ScheduleRebuildCache()
    end
end

function GQ.Log:ArmorTypeButtonWidth()
    return math.floor((LEFT_COLUMN_WIDTH - GQ.Log.HuntsFooterGap) / 4)
end

function GQ.Log:ArmorTypesOffered()
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    if classFile and GQ.Log.ClothOnlyClasses[classFile] then
        return false
    end
    return true
end

function GQ.Log:HuntsFooterWidth()
    if not self:ArmorTypesOffered() then
        return LEFT_COLUMN_WIDTH
    end
    return LEFT_COLUMN_WIDTH - GQ.Log.HuntsFooterGap - self:ArmorTypeButtonWidth()
end

-- Cloth, leather, mail, or plate from the stored item fact. The client
-- subclass id is the fallback, and it does not ask for an uncached tooltip.
function GQ.Log:EntryArmorType(entry)
    if not entry or not entry.itemId or not GQ.Equip or not GQ.Equip.SlotUsesArmorSubclass then
        return nil
    end
    local slotName = entry.slot and GQ.Data and GQ.Data.NormalizeSlotName and GQ.Data:NormalizeSlotName(entry.slot)
    if not GQ.Equip:SlotUsesArmorSubclass(slotName) then
        return nil
    end
    local fact = GQ.Data.GetItemFact and GQ.Data:GetItemFact(entry.itemId)
    local kind = fact and fact.kind
    if GQ.Log.ArmorTypeSet[kind] then
        return kind
    end
    if not GetItemInfoInstant then
        return nil
    end
    local ok, _, _, _, _, _, classID, subClassID = pcall(GetItemInfoInstant, entry.itemId)
    if ok and classID == 4 then
        return GQ.Log.ArmorSubclassById[subClassID]
    end
    return nil
end

function GQ.Log:ArmorFilterRecord()
    if not GearQuestForeverDB then
        return nil
    end
    GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
    GearQuestForeverDB.settings.armorFilter = GearQuestForeverDB.settings.armorFilter or {}
    local store = GearQuestForeverDB.settings.armorFilter
    local classFile = (GQ.GetEffectiveClass and GQ:GetEffectiveClass()) or "?"
    local spec = (GQ.GetEffectiveSpec and GQ:GetEffectiveSpec()) or "?"
    local simulating = GQ.IsPreviewEnabled and GQ:IsPreviewEnabled()
    local key = (simulating and "sim:" or "play:") .. classFile .. ":" .. spec
    local rec = store[key]
    if not rec then
        rec = {}
        store[key] = rec
    end
    return rec
end

function GQ.Log:ArmorTypeChecked(kind)
    local rec = self:ArmorFilterRecord()
    if not rec or rec[kind] == nil then
        return true
    end
    return rec[kind] and true or false
end

-- Types on the hunt list before this filter. An unchecked type stays listed.
-- Reads the rank lists already built for the open window. It does not walk
-- the hunt list again, which was closing the menu on the same click.
function GQ.Log:ArmorTypesOnList()
    if self._collectingArmorTypes then
        return self._armorTypes or {}
    end
    local key = (self.GetActiveListCacheContextKey and self:GetActiveListCacheContextKey() or "")
        .. "|" .. tostring(self:HuntsPerSlot())
    if self._armorTypesKey == key and self._armorTypes then
        return self._armorTypes
    end
    local found = {}
    local function note(entry)
        local kind = self:EntryArmorType(entry)
        if kind then
            found[kind] = true
        end
    end
    local rows = self.listRows
    if rows then
        for i = 1, #rows do
            local row = rows[i]
            if row and row.entry then
                note(row.entry)
            end
        end
    end
    local cache = self._slotRankCache
    if cache then
        for _, list in pairs(cache) do
            if type(list) == "table" then
                for i = 1, #list do
                    note(list[i])
                end
            end
        end
    end
    local order = {}
    for i = 1, #GQ.Log.ArmorTypeOrder do
        local kind = GQ.Log.ArmorTypeOrder[i]
        if found[kind] then
            order[#order + 1] = kind
        end
    end
    self._armorTypesKey = key
    self._armorTypes = order
    return order
end

function GQ.Log:ArmorFilterNarrowed()
    local types = self:ArmorTypesOnList()
    for i = 1, #types do
        if not self:ArmorTypeChecked(types[i]) then
            return true
        end
    end
    return false
end

function GQ.Log:ArmorPassesFilter(entry, slotName)
    if not self:ArmorTypesOffered() then
        return true
    end
    if self._collectingArmorTypes then
        return true
    end
    if not entry then
        return true
    end
    slotName = slotName or entry.slot
    if GQ.Data and GQ.Data.NormalizeSlotName then
        slotName = GQ.Data:NormalizeSlotName(slotName)
    end
    if not GQ.Equip or not GQ.Equip.SlotUsesArmorSubclass or not GQ.Equip:SlotUsesArmorSubclass(slotName) then
        return true
    end
    local kind = self:EntryArmorType(entry)
    if not kind then
        return not self:ArmorFilterNarrowed()
    end
    return self:ArmorTypeChecked(kind)
end

-- Stats the hunt list can hide. The label is an existing GQ.L key.
-- Fact names are the stored item row. Words are the suffix range.
GQ.Log.StatFilterOrder = {
    { key = "str", label = "Strength" },
    { key = "agi", label = "Agility" },
    { key = "sta", label = "Stamina" },
    { key = "int", label = "Intellect" },
    { key = "spi", label = "Spirit" },
    { key = "ap", label = "Attack power" },
    { key = "rap", label = "Ranged attack power" },
    { key = "feralAp", label = "Feral attack power" },
    { key = "sp", label = "Spell power" },
    { key = "heal", label = "Healing" },
    { key = "spHoly", label = "Holy spell power" },
    { key = "spFire", label = "Fire spell power" },
    { key = "spFrost", label = "Frost spell power" },
    { key = "spNature", label = "Nature spell power" },
    { key = "spArcane", label = "Arcane spell power" },
    { key = "spShadow", label = "Shadow spell power" },
    { key = "hit", label = "Hit" },
    { key = "crit", label = "Critical strike" },
    { key = "haste", label = "Haste" },
    { key = "expertise", label = "Expertise" },
    { key = "armor", label = "Armor" },
    { key = "health", label = "Health" },
    { key = "hp5", label = "Health per 5" },
    { key = "mana", label = "Mana" },
    { key = "mp5", label = "Mana per 5" },
    { key = "defense", label = "Defense" },
    { key = "dodge", label = "Dodge" },
    { key = "parry", label = "Parry" },
    { key = "blockRating", label = "Block" },
    { key = "blockValue", label = "Block value" },
    { key = "resist", label = "Resistance" },
}

GQ.Log.StatFilterFacts = {
    str = { "str" },
    agi = { "agi" },
    sta = { "sta" },
    int = { "int" },
    spi = { "spi" },
    ap = { "ap" },
    rap = { "rap" },
    feralAp = { "feralAp" },
    sp = { "sp", "damageDone", "spSchool" },
    heal = { "heal" },
    spHoly = { "spHoly" },
    spFire = { "spFire" },
    spFrost = { "spFrost" },
    spNature = { "spNature" },
    spArcane = { "spArcane" },
    spShadow = { "spShadow" },
    hit = { "hit", "spellHit", "hitRanged" },
    crit = { "crit", "spellCrit", "critRanged" },
    haste = { "haste", "spellHaste" },
    expertise = { "expertise" },
    armor = { "armor" },
    health = { "health" },
    hp5 = { "hp5" },
    mana = { "mana" },
    mp5 = { "mp5" },
    defense = { "defense" },
    dodge = { "dodge" },
    parry = { "parry" },
    blockRating = { "blockRating" },
    blockValue = { "blockValue" },
    resist = {
        "resist", "resistShadow", "resistFire", "resistFrost", "resistNature", "resistArcane",
        "shadowResist", "fireResist", "frostResist", "natureResist", "arcaneResist",
    },
}

GQ.Log.StatFilterPhrases = {
    { "ranged attack power", "rap" },
    { "feral attack power", "feralAp" },
    { "nature spell power", "spNature" },
    { "arcane spell power", "spArcane" },
    { "shadow spell power", "spShadow" },
    { "frost spell power", "spFrost" },
    { "fire spell power", "spFire" },
    { "holy spell power", "spHoly" },
    { "attack power", "ap" },
    { "spell power", "sp" },
    { "health per 5", "hp5" },
    { "mana per 5", "mp5" },
    { "block value", "blockValue" },
    { "critical strike", "crit" },
}

GQ.Log.StatFilterWords = {
    strength = "str", agility = "agi", stamina = "sta", intellect = "int", spirit = "spi",
    healing = "heal", hit = "hit", haste = "haste", expertise = "expertise", armor = "armor",
    defense = "defense", dodge = "dodge", parry = "parry", block = "blockRating",
    resistance = "resist", critical = "crit", crit = "crit",
    str = "str", agi = "agi", sta = "sta", int = "int", spi = "spi", ap = "ap", rap = "rap",
    heal = "heal", sp = "sp",
    spholy = "spHoly", spfire = "spFire", spfrost = "spFrost", spnature = "spNature",
    sparcane = "spArcane", spshadow = "spShadow",
    feralap = "feralAp", mp5 = "mp5", hp5 = "hp5",
}

function GQ.Log:StatFilterRecord()
    if not GearQuestForeverDB then
        return nil
    end
    GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
    GearQuestForeverDB.settings.statFilter = GearQuestForeverDB.settings.statFilter or {}
    local store = GearQuestForeverDB.settings.statFilter
    local classFile = (GQ.GetEffectiveClass and GQ:GetEffectiveClass()) or "?"
    local spec = (GQ.GetEffectiveSpec and GQ:GetEffectiveSpec()) or "?"
    local simulating = GQ.IsPreviewEnabled and GQ:IsPreviewEnabled()
    local key = (simulating and "sim:" or "play:") .. classFile .. ":" .. spec
    local rec = store[key]
    if not rec then
        rec = {}
        store[key] = rec
    end
    return rec
end

function GQ.Log:StatChecked(key)
    local rec = self:StatFilterRecord()
    if not rec or rec[key] == nil then
        return true
    end
    return rec[key] and true or false
end

function GQ.Log:EntryStatSet(entry)
    if not entry or not entry.itemId then
        return nil
    end
    local id = tostring(entry.itemId) .. "\0" .. tostring(entry.suffixId or entry.suffix or "")
    self._entryStatCache = self._entryStatCache or {}
    local cached = self._entryStatCache[id]
    if cached then
        return cached
    end
    local found = {}
    local facts = GQ.Log.StatFilterFacts
    local itemId = tonumber(entry.itemId) or entry.itemId
    local function absorbRow(row)
        if type(row) ~= "table" or not facts then
            return
        end
        for key, names in pairs(facts) do
            for i = 1, #names do
                local value = row[names[i]]
                if type(value) == "number" and value ~= 0 then
                    found[key] = true
                    break
                end
            end
        end
    end
    local function absorbText(text)
        if type(text) ~= "string" or text == "" then
            return
        end
        -- "Chance on hit: fires a cannonball" is a proc. "+1 hit" and
        -- "chance to hit" are the Hit stat.
        local lower = text:lower():gsub("on hit", "on proc")
        local phrases = GQ.Log.StatFilterPhrases
        for i = 1, #phrases do
            if lower:find(phrases[i][1], 1, true) then
                found[phrases[i][2]] = true
            end
        end
        local words = GQ.Log.StatFilterWords
        for token in lower:gmatch("[%a%d]+") do
            local key = words[token]
            if key then
                found[key] = true
            end
        end
    end
    local fact = GQ.Data and GQ.Data.GetItemFact and GQ.Data:GetItemFact(itemId)
    absorbRow(fact)
    if GQ.Data and GQ.Data.itemStats then
        absorbRow(GQ.Data.itemStats[itemId] or GQ.Data.itemStats[entry.itemId])
    end
    absorbText(entry.suffixRange)
    absorbText(entry.proc)
    absorbText(fact and fact.proc)
    -- An empty read from before the stat rows load must not stick.
    if next(found) or (GQ.Data and GQ.Data.itemStats) then
        self._entryStatCache[id] = found
    end
    return found
end

function GQ.Log:StatsOnList(force)
    if self._collectingStats then
        return self._statTypes or {}
    end
    -- Hunt rows store the equip line. The numbers live in the item-stats
    -- addon, which a normal spec does not load. Load it before the menu
    -- decides the list has no stats.
    if GQ.Data and GQ.Data.EnsureItemStats and not GQ.Data.itemStats then
        GQ.Data:EnsureItemStats()
        self._entryStatCache = nil
        self._statTypesKey = nil
    end
    local key = (self.GetActiveListCacheContextKey and self:GetActiveListCacheContextKey() or "")
        .. "|" .. tostring(self:HuntsPerSlot())
    -- An empty menu cached before the hunt rows existed stays empty. Opening
    -- the menu always reads the list again.
    if not force and self._statTypesKey == key and self._statTypes and self._statTypesExamined then
        return self._statTypes
    end
    self._collectingStats = true
    self._statTypes = {}
    local found = {}
    local examined = 0
    local function note(entry)
        if not entry or not entry.itemId then
            return
        end
        examined = examined + 1
        local stats = self:EntryStatSet(entry)
        if stats then
            for statKey in pairs(stats) do
                found[statKey] = true
            end
        end
    end
    local rows = self.listRows
    if rows then
        for i = 1, #rows do
            local row = rows[i]
            if row and row.entry then
                note(row.entry)
            end
        end
    end
    local cache = self._slotRankCache
    if cache then
        for _, list in pairs(cache) do
            if type(list) == "table" then
                for i = 1, #list do
                    note(list[i])
                end
            end
        end
    end
    if examined == 0 and GQ.Data and GQ.Data.GetSlotsForClass and GQ.GetEffectiveClass then
        local classFile = GQ:GetEffectiveClass()
        local slots = classFile and GQ.Data:GetSlotsForClass(classFile)
        if slots then
            for i = 1, #slots do
                local list = self.GetActiveSlotListEntries and self:GetActiveSlotListEntries(slots[i])
                if list then
                    for j = 1, #list do
                        note(list[j])
                    end
                end
            end
        end
    end
    local rec = self:StatFilterRecord()
    if rec then
        for statKey, value in pairs(rec) do
            if value == false then
                found[statKey] = true
            end
        end
    end
    local order = {}
    for i = 1, #GQ.Log.StatFilterOrder do
        local row = GQ.Log.StatFilterOrder[i]
        if found[row.key] then
            order[#order + 1] = row
        end
    end
    self._collectingStats = nil
    self._statTypes = order
    if examined > 0 then
        self._statTypesKey = key
        self._statTypesExamined = examined
    else
        self._statTypesKey = nil
        self._statTypesExamined = nil
    end
    return order
end

function GQ.Log:StatFilterNarrowed()
    local types = self:StatsOnList()
    for i = 1, #types do
        if not self:StatChecked(types[i].key) then
            return true
        end
    end
    return false
end

function GQ.Log:StatPassesFilter(entry)
    if self._collectingStats or not entry then
        return true
    end
    local stats = self:EntryStatSet(entry)
    if not stats then
        return true
    end
    for key in pairs(stats) do
        if not self:StatChecked(key) then
            return false
        end
    end
    return true
end

function GQ.Log:ToggleStat(key)
    local known
    for i = 1, #GQ.Log.StatFilterOrder do
        if GQ.Log.StatFilterOrder[i].key == key then
            known = true
            break
        end
    end
    if not known then
        return
    end
    local rec = self:StatFilterRecord()
    if not rec then
        return
    end
    if rec[key] == nil then
        rec[key] = true
    end
    rec[key] = not rec[key]
    self._statTypesKey = nil
    self._reopenStatMenu = true
    self:Refresh()
end

function GQ.Log:ToggleArmorType(kind)
    if not GQ.Log.ArmorTypeSet[kind] then
        return
    end
    local rec = self:ArmorFilterRecord()
    if not rec then
        return
    end
    if rec[kind] == nil then
        rec[kind] = true
    end
    rec[kind] = not rec[kind]
    self._armorTypesKey = nil
    self._reopenArmorMenu = true
    self:Refresh()
end

function GQ.Log:UpdateArmorTypeButton()
    local btn = self.frame and self.frame.armorTypeBtn
    if not btn then
        return
    end
    local text = L["Armor types"]
    if self:ArmorFilterNarrowed() then
        text = text .. "*"
    end
    btn:SetText(text)
end

-- A listed piece gets the green arrow only when it beats what is worn.
-- An empty slot counts. Simulation paints no upgrade arrows.
function GQ.Log:EntryIsListedUpgrade(entry, slotName)
    if GQ.IsPreviewEnabled and GQ:IsPreviewEnabled() then
        return false
    end
    if not entry or not GQ.Data or not GQ.Data.GearScoreUpgradeDelta then
        return true
    end
    local delta = GQ.Data:GearScoreUpgradeDelta(entry, slotName)
    if type(delta) ~= "number" then
        return true
    end
    return delta > 0
end

function GQ.Log:HideLowerRanksEnabled()
    -- Worn gear belongs to the class being played. A simulated class has
    -- different ranks, so this stays off until simulation is off.
    if GQ.IsPreviewEnabled and GQ:IsPreviewEnabled() then
        return false
    end
    local settings = GearQuestForeverDB and GearQuestForeverDB.settings
    return settings and settings.hideLowerRanks and true or false
end

function GQ.Log:RankOnList(list, link)
    if not list or not link or not GQ.Data or not GQ.Data.ItemLinkToId then
        return nil
    end
    local itemId = GQ.Data:ItemLinkToId(link)
    if not itemId then
        return nil
    end
    local plain
    for i = 1, #list do
        local row = list[i]
        if row and row.itemId == itemId then
            if row.suffix and row.suffix ~= "" then
                if GQ.Data.EntrySuffixMatchesLink and GQ.Data:EntrySuffixMatchesLink(row, link) then
                    return i
                end
            else
                plain = plain or i
            end
        end
    end
    return plain
end

-- The worst rank worn in this slot. Rings and trinkets use the weaker of
-- the two. An empty slot, or a worn piece that is not on the rank list,
-- has no cutoff, so the hunts stay.
function GQ.Log:WorstWornRank(slotName, weapons)
    if not self:HideLowerRanksEnabled() then
        return nil
    end
    local key = weapons and "Weapons" or (slotName or "")
    self._wornRankFloor = self._wornRankFloor or {}
    local cached = self._wornRankFloor[key]
    if cached ~= nil then
        return cached or nil
    end
    local function remember(rank)
        self._wornRankFloor[key] = rank or false
        return rank
    end
    if not GetInventoryItemLink or not GQ.Data then
        return remember(nil)
    end
    local invSlots
    if weapons then
        invSlots = { 16 }
        if GQ.Data.CanDualWield and GQ.Data:CanDualWield() then
            invSlots[2] = 17
        end
    elseif GQ.Data.GetInventorySlots then
        invSlots = GQ.Data:GetInventorySlots(slotName)
    end
    if not invSlots or #invSlots == 0 then
        return remember(nil)
    end
    local list
    if weapons then
        list = self:UnfilteredWeaponList()
    else
        list = self:GetSlotRankList(slotName)
    end
    local worst
    for i = 1, #invSlots do
        local link = GetInventoryItemLink("player", invSlots[i])
        if not link or link == "" then
            return remember(nil)
        end
        local rank = self:RankOnList(list, link)
        if not rank then
            return remember(nil)
        end
        if not worst or rank > worst then
            worst = rank
        end
    end
    return remember(worst)
end

function GQ.Log:EntryRankWorseThanWorn(entry, slotName)
    if not entry or not self:HideLowerRanksEnabled() then
        return false
    end
    local weapon = GQ.Data and GQ.Data.EntryIsDamagingWeapon and GQ.Data:EntryIsDamagingWeapon(entry)
    local worst = self:WorstWornRank(weapon and "MainHand" or slotName, weapon)
    if not worst then
        return false
    end
    local rank = weapon and self:WeaponTrueRank(entry) or self:VisibleSlotRank(entry)
    return rank and rank > worst or false
end

-- The hunt rows are the next ranked pieces this character does not already
-- have. Owning rank 2 at a count of 3 shows #1, #3, #4. A worn piece that
-- is not on the rank list does not take one of those places. The count is
-- Hunts per gear slot. Rank numbers stay the real ones.
function GQ.Log:RankedHuntEntries(slotName, applyFilters, limit)
    local results = {}
    local seenName = {}
    if not self.GetSlotRankList then
        return results
    end
    local list = self:GetSlotRankList(slotName)
    limit = limit or self:HuntsPerSlot()
    for i = 1, list and #list or 0 do
        if #results >= limit then
            break
        end
        local entry = list[i]
        if entry and self:EntryRankWorseThanWorn(entry, slotName) then
            break
        end
        if entry and not self:ShouldHideFromActiveList(entry, slotName)
            and (not applyFilters or (self:EntrySourceAllowed(entry) and self:EntryMatchesPlayStyle(entry) and self:RangedPassesFilter(entry, slotName) and self:ArmorPassesFilter(entry, slotName) and self:StatPassesFilter(entry))) then
            local name = (GQ.Data.GetEntryDisplayName and GQ.Data:GetEntryDisplayName(entry)) or ""
            if name == "" or not seenName[name] then
                if name ~= "" then
                    seenName[name] = true
                end
                results[#results + 1] = entry
            end
        end
    end
    return results
end

function GQ.Log:GetActiveSlotListEntries(slotName, plain)
    local results = {}
    local seenId = {}
    local seenItem = {}
    local completedItemKeys = self:GetCompletedItemKeysForSlot(slotName)

    local function addEntry(entry)
        if not entry or not entry.id or seenId[entry.id] then
            return false
        end
        if self:ShouldHideFromActiveList(entry, slotName, completedItemKeys) then
            return false
        end
        if self:EntryRankWorseThanWorn(entry, slotName) then
            return false
        end

        local itemKey = GQ.Data:EntryListKey(entry)
        if itemKey and seenItem[itemKey] then
            return false
        end

        seenId[entry.id] = true
        if itemKey then
            seenItem[itemKey] = true
        end
        results[#results + 1] = entry
        return true
    end

    if not plain and self:UsesWideHuntList() then
        for _, entry in ipairs(self:RankedHuntEntries(slotName, true)) do
            addEntry(entry)
        end

        for id, record in pairs(CharProgress().hunts) do
            if not seenId[id] and NormalizeHuntStatus(record.status) == "tracked" and not self:IsEntryObtained(id) then
                local entry = GQ.Data:GetEntryById(id)
                if entry and GQ.Data:EntryMatchesSlot(entry, slotName)
                    and GQ.Data:EntryMatchesPlayer(entry)
                    and self:EntryMatchesTrackedHunt(entry)
                    and self:EntrySourceAllowed(entry)
                    and self:EntryMatchesPlayStyle(entry)
                    and self:RangedPassesFilter(entry, slotName)
                    and self:ArmorPassesFilter(entry, slotName)
                    and self:StatPassesFilter(entry) then
                    addEntry(entry)
                end
            end
        end

        return results
    end

    for _, entry in ipairs(self:RankedHuntEntries(slotName, true)) do
        addEntry(entry)
    end

    for id, record in pairs(CharProgress().hunts) do
        if not seenId[id] and NormalizeHuntStatus(record.status) == "tracked" and not self:IsEntryObtained(id) then
            local entry = GQ.Data:GetEntryById(id)
            if entry and GQ.Data:EntryMatchesSlot(entry, slotName)
                and GQ.Data:EntryMatchesPlayer(entry)
                and self:EntryMatchesTrackedHunt(entry)
                and self:RangedPassesFilter(entry, slotName)
                and self:ArmorPassesFilter(entry, slotName)
                    and self:StatPassesFilter(entry) then
                addEntry(entry)
            end
        end
    end

    return results
end

function GQ.Log:DisplayEntryForObtainedItem(itemId, slotName)
    if not itemId or not GQ.Data or not GQ.Data.GetEntriesByItemId then
        return nil
    end

    local matches = {}
    for _, entry in ipairs(GQ.Data:GetEntriesByItemId(itemId)) do
        if entry and (not slotName or GQ.Data:EntryMatchesSlot(entry, slotName))
            and self:EntryMatchesTrackedHunt(entry)
            and not IsDismissedCompleted(entry.id) then
            matches[#matches + 1] = entry
        end
    end
    if #matches == 0 then
        return nil
    end

    local band = GQ.Data.FilterToActiveBand and GQ.Data:FilterToActiveBand(matches) or matches
    return band[1] or matches[1]
end

function GQ.Log:CollectCompletedBySlot()
    -- A failed text index cannot establish whether saved IDs are stale.
    if GQ.Data._textIndexErrors and next(GQ.Data._textIndexErrors) then return {} end
    if self._completedBySlot then
        return self._completedBySlot
    end

    local rowsBySlot = {}
    local seenId = {}

    local function consider(entry, completedAt, trustProgress)
        if not entry or not entry.id or seenId[entry.id] or IsDismissedCompleted(entry.id) then
            return
        end
        if not GQ.Data then
            return
        end
        if trustProgress then
            if not GQ.Data:EntryMatchesPlayerClass(entry) or not GQ.Data:EntryMatchesPlayerFaction(entry) then
                return
            end
        elseif not self:EntryMatchesTrackedHunt(entry) then
            return
        end
        local slotName = GQ.Data:NormalizeSlotName(entry.slot)
        if not slotName then
            return
        end
        seenId[entry.id] = true
        local bucket = rowsBySlot[slotName]
        if not bucket then
            bucket = {}
            rowsBySlot[slotName] = bucket
        end
        bucket[#bucket + 1] = {
            entry = entry,
            completedAt = completedAt or 0,
        }
    end

    local progress = CharProgress()
    -- A custom spec still scoring has no rows yet. Its saved ids are not stale.
    if not self._prunedStaleObtained and not (GQ.Custom and GQ.Custom._job) then
        self._prunedStaleObtained = true
        local dropObtained, dropHunts = {}, {}
        -- Only one faction is expanded. The other faction's saved ids still
        -- have rows, and simulating that faction shows them again.
        local function stale(id)
            return not GQ.Data:GetEntryById(id)
                and not (GQ.Data.IsUnexpandedHuntId and GQ.Data:IsUnexpandedHuntId(id))
        end
        for id in pairs(progress.obtained or {}) do
            if stale(id) then
                dropObtained[#dropObtained + 1] = id
            end
        end
        for id, record in pairs(progress.hunts or {}) do
            if NormalizeHuntStatus(record.status) == "completed" and stale(id) then
                dropHunts[#dropHunts + 1] = id
            end
        end
        for i = 1, #dropObtained do
            progress.obtained[dropObtained[i]] = nil
        end
        for i = 1, #dropHunts do
            progress.hunts[dropHunts[i]] = nil
        end
    end

    for id, obtainedAt in pairs(progress.obtained or {}) do
        consider(GQ.Data:GetEntryById(id), obtainedAt, true)
    end

    for id, record in pairs(progress.hunts or {}) do
        if NormalizeHuntStatus(record.status) == "completed" then
            consider(GQ.Data:GetEntryById(id), record.completedAt or record.trackedAt or 0, true)
        end
    end

    -- Item ids survive even when the per-hunt rows were cleared.
    local seenItem = {}
    for _, bucket in pairs(rowsBySlot) do
        for i = 1, #bucket do
            local itemId = bucket[i].entry and bucket[i].entry.itemId
            if itemId then
                seenItem[tostring(itemId)] = true
            end
        end
    end
    GearQuestForeverDB.dismissedItems = GearQuestForeverDB.dismissedItems or {}
    for itemKey, obtainedAt in pairs(progress.obtainedItems or {}) do
        if not seenItem[itemKey] and not GearQuestForeverDB.dismissedItems[itemKey] then
            local entry = self:DisplayEntryForObtainedItem(tonumber(itemKey))
            if entry then
                seenItem[itemKey] = true
                consider(entry, obtainedAt, true)
            end
        end
    end

    local bySlot = {}
    for slotName, results in pairs(rowsBySlot) do
        local equippedIlvl = GQ.Compare:GetEquippedItemLevel(slotName)
        table.sort(results, function(a, b)
            local scoreA = GQ.Compare:GetSortScore(a.entry, slotName, equippedIlvl, 0)
            local scoreB = GQ.Compare:GetSortScore(b.entry, slotName, equippedIlvl, 0)
            if scoreA ~= scoreB then
                return scoreA > scoreB
            end
            if a.completedAt ~= b.completedAt then
                return a.completedAt > b.completedAt
            end
            return a.entry.id < b.entry.id
        end)

        local entries = {}
        local seenKey = {}
        for i = 1, #results do
            local entry = results[i].entry
            local itemKey = GQ.Data:EntryListKey(entry)
            if not itemKey or not seenKey[itemKey] then
                if itemKey then
                    seenKey[itemKey] = true
                end
                entries[#entries + 1] = entry
            end
        end
        bySlot[slotName] = entries
    end

    self._completedBySlot = bySlot
    return bySlot
end

function GQ.Log:GetCompletedSlotListEntries(slotName)
    local bySlot = self:CollectCompletedBySlot()
    slotName = GQ.Data:NormalizeSlotName(slotName)
    return bySlot[slotName] or {}
end

function GQ.Log:GetRemovedScope()
    local classFile = GQ:GetEffectiveClass() or ""
    local spec = GQ.GetEffectiveSpec and GQ:GetEffectiveSpec() or ""
    return classFile .. ":" .. tostring(spec)
end

-- A restore used to clear the item key and leave the row key. The hunt
-- stayed hidden, and the Removed tab could not see a key that does not
-- start with the item id. Drop a row key when its item is no longer removed.
function GQ.Log:DropStuckRemovedKeys(map)
    if not map then
        return
    end
    local kept = {}
    for key in pairs(map) do
        local itemId = tonumber(tostring(key):match("^(%d+)"))
        if itemId then
            kept[itemId] = true
        end
    end
    for key in pairs(map) do
        local itemId = tonumber(tostring(key):match("^id:[^:]+:[^:]+:(%d+):"))
        if itemId and not kept[itemId] then
            map[key] = nil
        end
    end
end

function GQ.Log:GetRemovedMap(create)
    local progress = CharProgress()
    local all = progress.removedItems
    if not all then
        if not create then
            return nil
        end
        all = {}
        progress.removedItems = all
    end
    local scope = self:GetRemovedScope()
    local map = all[scope]
    if not map then
        if not create then
            return nil
        end
        map = {}
        all[scope] = map
    end
    for _, stored in pairs(all) do
        if type(stored) == "table" then
            self:DropStuckRemovedKeys(stored)
        end
    end
    return map
end

-- The list key changes when a random suffix learns its id. A remove has to
-- match the name, the id, and the row, or the Removed tab misses it until
-- the catalog is built again on reload.
function GQ.Log:RemovedEntryKeys(entry)
    local keys = {}
    if not entry or not entry.itemId then
        return keys
    end
    local itemId = tostring(entry.itemId)
    if entry.suffix and entry.suffix ~= "" then
        keys[#keys + 1] = itemId .. "\0" .. entry.suffix
    else
        keys[#keys + 1] = itemId
    end
    if entry.suffixId and entry.suffixId ~= 0 then
        keys[#keys + 1] = itemId .. "\0" .. tostring(entry.suffixId)
    end
    if GQ.Data and GQ.Data.EntryListKey then
        local listKey = GQ.Data:EntryListKey(entry)
        if listKey then
            keys[#keys + 1] = listKey
        end
    end
    if entry.id then
        keys[#keys + 1] = "id:" .. tostring(entry.id)
    end
    return keys
end

function GQ.Log:IsHuntRemoved(entry)
    if not entry then
        return false
    end
    local map = self:GetRemovedMap(false)
    if not map then
        return false
    end
    local keys = self:RemovedEntryKeys(entry)
    for i = 1, #keys do
        if map[keys[i]] then
            return true
        end
    end
    return false
end

function GQ.Log:GetRemovedSlotListEntries(slotName)
    local results = {}
    local seen = {}
    local map = self:GetRemovedMap(false)
    if not map or not GQ.Data or not GQ.Data.GetEntriesByItemId then
        return results
    end
    if GQ.Data.EnsureClassLoaded and GQ.GetEffectiveClass then
        GQ.Data:EnsureClassLoaded(GQ:GetEffectiveClass())
    end
    slotName = GQ.Data.NormalizeSlotName and GQ.Data:NormalizeSlotName(slotName) or slotName
    local wanted = {}
    for key in pairs(map) do
        local itemId = tonumber(tostring(key):match("^(%d+)"))
            or tonumber(tostring(key):match("^id:[^:]+:[^:]+:(%d+):"))
        if itemId then
            wanted[itemId] = true
        end
    end

    local function consider(entry)
        if not entry or GQ.Data:NormalizeSlotName(entry.slot) ~= slotName or not self:IsHuntRemoved(entry) then
            return
        end
        if GQ.Data.EntryMatchesPlayerFaction and not GQ.Data:EntryMatchesPlayerFaction(entry) then
            return
        end
        local dedupe = tostring(entry.itemId) .. "\0" .. tostring(entry.suffix or "")
        local prev = seen[dedupe]
        if not prev then
            seen[dedupe] = entry
            return
        end
        if GQ.Data.EntryMatchesPlayerBand
            and GQ.Data:EntryMatchesPlayerBand(entry)
            and not GQ.Data:EntryMatchesPlayerBand(prev) then
            seen[dedupe] = entry
        end
    end

    for itemId in pairs(wanted) do
        local entries = GQ.Data:GetEntriesByItemId(itemId) or {}
        for j = 1, #entries do
            consider(entries[j])
        end
    end

    for _, entry in pairs(seen) do
        results[#results + 1] = entry
    end
    table.sort(results, function(a, b)
        return (a.curatedRank or 99) < (b.curatedRank or 99)
    end)
    return results
end

function GQ.Log:RemoveHunt(entry)
    if not entry or not GQ.Data or not GQ.Data.EntryListKey then
        return
    end
    local keys = self:RemovedEntryKeys(entry)
    if #keys == 0 then
        return
    end

    local map = self:GetRemovedMap(true)
    for i = 1, #keys do
        map[keys[i]] = true
    end
    if entry.id then
        CharProgress().hunts[entry.id] = nil
    end

    self.selectedHuntId = nil
    self.selectedEntry = nil
    self:ClearDetail()
    if GQ.Data.InvalidateQueryCache then
        GQ.Data:InvalidateQueryCache()
    end
    self:InvalidateActiveListCaches()
    self:Refresh()
    if GQ.Indicator and GQ.Indicator.ScheduleRebuildCache then
        GQ.Indicator:ScheduleRebuildCache()
    end
    if GQ.Tracker then
        GQ.Tracker:Refresh()
    end
end

function GQ.Log:RestoreHunt(entry)
    if not entry or not GQ.Data or not GQ.Data.EntryListKey then
        return
    end
    local keys = self:RemovedEntryKeys(entry)
    local map = self:GetRemovedMap(false)
    if #keys == 0 or not map then
        return
    end

    local itemId = tostring(entry.itemId)
    for key in pairs(map) do
        local text = tostring(key)
        if text == itemId
            or text:match("^" .. itemId .. "%z")
            or text:match("^id:[^:]+:[^:]+:" .. itemId .. ":") then
            map[key] = nil
        end
    end
    self.selectedHuntId = nil
    self.selectedEntry = nil
    self:ClearDetail()
    if GQ.Data.InvalidateQueryCache then
        GQ.Data:InvalidateQueryCache()
    end
    self:InvalidateActiveListCaches()
    self:Refresh()
    if GQ.Indicator and GQ.Indicator.ScheduleRebuildCache then
        GQ.Indicator:ScheduleRebuildCache()
    end
end

-- Backwards-compatible alias
function GQ.Log:GetSlotListEntries(slotName)
    local tab = self:GetListTab()
    if tab == "completed" then
        return self:GetCompletedSlotListEntries(slotName)
    end
    if tab == "removed" then
        return self:GetRemovedSlotListEntries(slotName)
    end
    if tab == "tracked" then
        return self:GetTrackedSlotListEntries(slotName)
    end
    return self:GetActiveSlotListEntries(slotName)
end

function GQ.Log:GetTrackedSlotListEntries(slotName)
    local results = {}
    if not GQ.Tracker or not GQ.Tracker.GetTrackedEntries then
        return results
    end
    local tracked = GQ.Tracker:GetTrackedEntries() or {}
    for i = 1, #tracked do
        local entry = tracked[i]
        if GQ.Data:EntryMatchesSlot(entry, slotName) then
            results[#results + 1] = entry
        end
    end
    return results
end

function GQ.Log:TrackHunt(id)
    local entry = GQ.Data:GetEntryById(id)
    if not entry then
        return
    end

    local record = EnsureHuntRecord(id)
    record.status = "tracked"
    record.trackedAt = time()
    self:CheckAutoCompletion()
    self:Refresh()
    if GQ.Tracker then
        GQ.Tracker:Refresh()
    end
    if GQ.Orders and GQ.Orders.ShowNotice then
        GQ.Orders:ShowNotice(L["Pin added to your world map"])
    end
end

function GQ.Log:ActivateHunt(id)
    self:TrackHunt(id)
end

function GQ.Log:RecordCraftedItem(itemId)
    if not itemId then
        return false
    end

    local crafted = CharProgress().crafted
    if crafted[itemId] or crafted[tostring(itemId)] then
        return false
    end

    crafted[itemId] = time()
    return true
end

function GQ.Log:HandleCraftChatMessage(msg)
    local itemId = ExtractItemIdFromChatMessage(msg)
    if not itemId then
        return
    end

    if self:RecordCraftedItem(itemId) then
        self:ScheduleAutoCompletionCheck()
    end
end

function GQ.Log:HasObtainedItemId(itemId)
    if not itemId then
        return false
    end
    -- This character only. Another character's obtain must not hide the hunt.
    local items = CharProgress().obtainedItems
    local numId = tonumber(itemId)
    if items[itemId] or items[tostring(itemId)] or (numId and items[numId]) then
        return true
    end
    return false
end

function GQ.Log:IsEntryObtained(id)
    if not id then
        return false
    end
    if GetObtainedTimestamp(id) then
        return true
    end
    local record = GetHuntRecord(id)
    if record and NormalizeHuntStatus(record.status) == "completed" then
        return true
    end
    local entry = GQ.Data and GQ.Data.GetEntryById and GQ.Data:GetEntryById(id)
    if entry and entry.suffix and entry.suffix ~= "" then
        return false
    end
    if entry and entry.itemId and self:IsItemIdObtained(entry.itemId) then
        return true
    end
    if entry and entry.itemId and GQ.Data.QuestGaveAllRewards and GQ.Data.QuestGaveAllRewards[entry.itemId] then
        if GQ.Data:QuestRewardClosed(entry) then
            return true
        end
    end
    return false
end

-- Changes whenever a hunt is obtained, completed, restored, or removed, or the
-- catalog index is rebuilt. The obtained timestamps and completion times enter
-- the sum, so swapping one record for another of the same count still changes it.
function GQ.Log:ItemObtainedSignature()
    local progress = CharProgress()
    local count, sum = 0, 0
    for _, stamp in pairs(progress.obtained or {}) do
        count = count + 1
        sum = sum + (tonumber(stamp) or 1)
    end
    for _, record in pairs(progress.hunts or {}) do
        count = count + 1
        if NormalizeHuntStatus(record.status) == "completed" then
            sum = sum + (tonumber(record.completedAt) or 1) + 0.5
        end
    end
    local data = GQ.Data
    return count .. ":" .. sum .. ":" .. tostring(data and data._entryGeneration)
        .. ":" .. tostring(data and data.byItemId)
end

-- A bag change asks this for every candidate on the hunt list. Answering it
-- walks every catalog row of the item, and those rows are rebuilt from the
-- packed catalog once its 64-item cache has cycled: about 200 ms for a full
-- list. The answer only changes with progress or the index, so keep it until
-- the signature changes.
function GQ.Log:IsItemIdObtained(itemId)
    if not itemId then
        return false
    end
    if self:HasObtainedItemId(itemId) then
        return true
    end

    local signature = self:ItemObtainedSignature()
    if self._itemObtainedSignature ~= signature then
        self._itemObtainedSignature = signature
        self._itemObtainedMemo = {}
    end
    local key = tostring(itemId)
    local cached = self._itemObtainedMemo[key]
    if cached == nil then
        cached = self:ComputeItemIdObtained(itemId)
        self._itemObtainedMemo[key] = cached
    end
    return cached
end

function GQ.Log:ComputeItemIdObtained(itemId)
    local needle = tostring(itemId)
    local progress = CharProgress()

    -- A saved id of the faction that is not expanded has no entry. Its item
    -- id is the third field of the hunt id.
    local function idItemMatches(id)
        local entry = GQ.Data:GetEntryById(id)
        if entry then
            return entry.itemId and tostring(entry.itemId) == needle
        end
        if GQ.Data.IsUnexpandedHuntId and GQ.Data:IsUnexpandedHuntId(id) then
            return id:match("^gen:%a+:(%d+):") == needle
        end
        return false
    end

    for id, _ in pairs(progress.obtained or {}) do
        if idItemMatches(id) then
            return true
        end
    end

    for id, record in pairs(progress.hunts or {}) do
        if NormalizeHuntStatus(record.status) == "completed"
            and idItemMatches(id) then
            return true
        end
    end

    -- Same item can appear under several generated hunt ids (level band, filter pool).
    local numId = tonumber(itemId)
    local lists = { GQ.Data:GetEntriesByItemId(itemId) }
    if numId and numId ~= itemId then
        lists[#lists + 1] = GQ.Data:GetEntriesByItemId(numId)
    end

    for li = 1, #lists do
        for _, entry in ipairs(lists[li]) do
            if GetObtainedTimestamp(entry.id) then
                return true
            end
            local record = GetHuntRecord(entry.id)
            if record and NormalizeHuntStatus(record.status) == "completed" then
                return true
            end
        end
    end

    return false
end

function GQ.Log:ObtainToastTitle(entry)
    local rank = self.HuntDisplayRank and self:HuntDisplayRank(entry)
    local upgrade = false
    if entry and GQ.Data and GQ.Data.GearScoreUpgradeDelta and self.RankListContext then
        local slotName, handKind = self:RankListContext(entry)
        local deltaHand = handKind == "both" and nil or handKind
        local delta = GQ.Data:GearScoreUpgradeDelta(entry, slotName, deltaHand)
        upgrade = type(delta) == "number" and delta > 0
    end
    if rank then
        if upgrade then
            return string.format(L["|cffffd200Rank #%d upgrade obtained!|r"], rank)
        end
        return string.format(L["|cffffd200Rank #%d obtained|r"], rank)
    end
    if upgrade then
        return L["|cffffd200Upgrade obtained!|r"]
    end
    return L["|cffffd200Hunt obtained|r"]
end

function GQ.Log:AnnounceObtained(entry)
    if not entry or not self.obtainToastsEnabled then
        return
    end
    local settings = GearQuestForeverDB and GearQuestForeverDB.settings
    if GQ.Toast and not (settings and settings.hideObtainToast) then
        GQ.Toast:ShowForEntry(entry)
    end
    local itemName = (GQ.Data and GQ.Data.ShownEntryName and GQ.Data:ShownEntryName(entry))
        or (GQ.Data and GQ.Data.GetEntryDisplayName and GQ.Data:GetEntryDisplayName(entry))
        or ("Item " .. tostring(entry.itemId))
    if entry.sourceType == "profession" then
        GQ:Chat("|cff66ccffGearQuest|r: " .. string.format(L["Completed — %s crafted."], itemName))
    else
        GQ:Chat("|cff66ccffGearQuest|r: " .. string.format(L["Completed — %s obtained."], itemName))
    end
end

function GQ.Log:EntryOnCurrentGearQuestList(entry, cacheOnly)
    -- The log's current list: the hunts for this level.
    -- Not the whole candidate pool, and not an earlier band (a level 9 cloak
    -- is not a level 20 hunt). cacheOnly never builds that list.
    if not entry or not entry.slot or not GQ.Data then
        return false
    end
    local slotName = GQ.Data:NormalizeSlotName(entry.slot)
    local itemKey = GQ.Data.EntryListKey and GQ.Data:EntryListKey(entry)
    local function listHasMatch(list)
        for _, row in ipairs(list or {}) do
            if row.id == entry.id then
                return true
            end
            if entry.itemId and row.itemId == entry.itemId then
                return true
            end
            if itemKey and GQ.Data:EntryListKey(row) == itemKey then
                return true
            end
        end
        return false
    end
    local top
    if cacheOnly and GQ.Data.PeekTopUpgradesForSlot then
        top = GQ.Data:PeekTopUpgradesForSlot(slotName)
    else
        top = GQ.Data:GetTopUpgradesForSlot(slotName)
    end
    if listHasMatch(top) then
        return true
    end
    return false
end

function GQ.Log:ShouldAutoCompleteOnObtain(entry, includeReached)
    if not entry or self:IsEntryObtained(entry.id) then
        return false
    end
    if entry.suffix and entry.suffix ~= "" then
        local suffixKey = GQ.Data.EntryListKey and GQ.Data:EntryListKey(entry)
        if suffixKey and self:HasObtainedItemId(suffixKey) then
            return false
        end
    elseif self:HasObtainedItemId(entry.itemId) then
        return false
    end

    if not self:EntryMatchesTrackedHunt(entry) or not GQ.Data:ShouldShowEntry(entry) then
        return false
    end

    -- Tracked hunts are already a match. Asking the slot list first builds
    -- the catalog when the cache is cold.
    if GetHuntStatus(entry.id) == "tracked" and GQ.Data:EntryMatchesPlayer(entry) then
        return true
    end

    -- Simulator jumps and /gq wipe data only. A live loot of an older piece
    -- (Calico Cloak at level 20) is not a current hunt and must not complete.
    -- Wait until the slot list exists so this pass does not scan the catalog.
    if includeReached then
        if GQ.Data.QueryCacheNeedsWarm and GQ.Data:QueryCacheNeedsWarm() then
            return false
        end
        local playerLevel = GQ:GetEffectiveLevel()
        return playerLevel >= (entry.minLevel or 1)
    end

    return self:EntryOnCurrentGearQuestList(entry, true)
end

function GQ.Log:RememberObtainedEntry(entry, now)
    if not entry or not entry.id then
        return
    end

    now = now or time()
    local progress = CharProgress()

    self:InvalidateActiveListCaches()
    progress.obtained[entry.id] = progress.obtained[entry.id] or now
    if entry.itemId then
        local itemKey = tostring(entry.itemId)
        if entry.suffix and entry.suffix ~= "" and GQ.Data.EntryListKey then
            itemKey = GQ.Data:EntryListKey(entry) or itemKey
        end
        progress.obtainedItems[itemKey] = progress.obtainedItems[itemKey] or now
    end

    local record = GetHuntRecord(entry.id) or {}
    record.status = "completed"
    record.completedAt = record.completedAt or now
    record.obtained = true
    progress.hunts[entry.id] = record
end

function GQ.Log:MarkEntryObtained(entry, options)
    if not entry or not entry.id or self:IsEntryObtained(entry.id) then
        return false
    end

    local now = time()
    local loginKey = entry.itemId
    if entry.suffix and entry.suffix ~= "" and GQ.Data.GetEntryDisplayName then
        local fullName = GQ.Data:GetEntryDisplayName(entry)
        if fullName then
            loginKey = fullName:lower()
        end
    end
    local alreadyHadItem = self:HasObtainedItemId(loginKey)
        or (entry.suffix and entry.suffix ~= "" and GQ.Data.EntryListKey and self:HasObtainedItemId(GQ.Data:EntryListKey(entry)))
        or (not entry.suffix or entry.suffix == "") and self:HasObtainedItemId(entry.itemId)
        or (loginKey and self.ownedAtLogin and self.ownedAtLogin[loginKey])
    self:RememberObtainedEntry(entry, now)

    -- Once per item, the first time it is in bags or on the character.
    -- Taking it off and putting it back on must not toast again.
    local announce = not options or (options.showToast ~= false and options.announce ~= false)
    if announce and not alreadyHadItem then
        self:AnnounceObtained(entry)
    end

    return true
end

function GQ.Log:CompleteHunt(id)
    local entry = GQ.Data:GetEntryById(id)
    if entry then
        self:MarkEntryObtained(entry, { showToast = false })
    else
        local record = GetHuntRecord(id)
        if record then
            self:InvalidateActiveListCaches()
            record.status = "completed"
            record.completedAt = time()
            CharProgress().obtained[id] = record.completedAt
        end
    end

    self:Refresh()
    if GQ.Tracker then
        GQ.Tracker:Refresh()
    end
end

function GQ.Log:WillHuntDisappearFromActiveList(id)
    if self:GetListTab() ~= "active" then
        return false
    end

    local record = GetHuntRecord(id)
    if not record or NormalizeHuntStatus(record.status) ~= "tracked" then
        return false
    end

    local entry = GQ.Data:GetEntryById(id)
    if not entry or not entry.slot then
        return false
    end

    local slotName = GQ.Data:NormalizeSlotName(entry.slot)
    for _, upgrade in ipairs(GQ.Data:GetTopUpgradesForSlot(slotName)) do
        if upgrade.id == id then
            return false
        end
    end

    return true
end

function GQ.Log:RequestUntrackHunt(id)
    if not id then
        return
    end
    self:UntrackHunt(id)
    if GQ.Orders and GQ.Orders.ShowNotice then
        GQ.Orders:ShowNotice(L["Pin removed from your world map"])
    end
end

function GQ.Log:UntrackHunt(id)
    local willDisappear = self:WillHuntDisappearFromActiveList(id)
    local onCompletedTab = self:GetListTab() == "completed"

    if self:IsEntryObtained(id) and onCompletedTab then
        GearQuestForeverDB.dismissedCompleted = GearQuestForeverDB.dismissedCompleted or {}
        local entry = GQ.Data:GetEntryById(id)
        local itemKey = entry and GQ.Data:EntryListKey(entry)
        local dismissedSibling = false
        if itemKey and entry.itemId and GQ.Data.GetEntriesByItemId then
            for _, sibling in ipairs(GQ.Data:GetEntriesByItemId(entry.itemId)) do
                if sibling and sibling.id and GQ.Data:EntryListKey(sibling) == itemKey then
                    GearQuestForeverDB.dismissedCompleted[sibling.id] = true
                    dismissedSibling = true
                end
            end
            -- The other faction's rows are not expanded. Their ids are dismissed too.
            if GQ.Data.UnexpandedItemEntries then
                for _, sibling in ipairs(GQ.Data:UnexpandedItemEntries(entry.itemId)) do
                    if sibling.id and GQ.Data:EntryListKey(sibling) == itemKey then
                        GearQuestForeverDB.dismissedCompleted[sibling.id] = true
                    end
                end
            end
        end
        if not dismissedSibling then
            GearQuestForeverDB.dismissedCompleted[id] = true
        end
        if entry and entry.itemId then
            local itemKey = tostring(entry.itemId)
            GearQuestForeverDB.dismissedItems = GearQuestForeverDB.dismissedItems or {}
            GearQuestForeverDB.dismissedItems[itemKey] = true
            CharProgress().obtainedItems[itemKey] = nil
            GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
            if GearQuestForeverDB.settings.completedItemBackup then
                GearQuestForeverDB.settings.completedItemBackup[itemKey] = nil
            end
        end
        self:InvalidateActiveListCaches()
    end

    CharProgress().hunts[id] = nil

    if self.selectedHuntId == id and (willDisappear or onCompletedTab or self:GetListTab() == "tracked") then
        self.selectedHuntId = nil
        self.selectedEntry = nil
        self:ClearDetail()
    end

    self:Refresh()
    if GQ.Tracker then
        GQ.Tracker:Refresh()
    end
end

function GQ.Log:AbandonHunt(id)
    self:RequestUntrackHunt(id)
end

function GQ.Log:WipeCharacterData()
    local progress = CharProgress()
    progress.hunts = {}
    progress.obtained = {}
    progress.obtainedItems = {}
    progress.crafted = {}
    GearQuestForeverCharDB.hunts = progress.hunts
    GearQuestForeverCharDB.obtained = progress.obtained
    GearQuestForeverCharDB.obtainedItems = progress.obtainedItems
    GearQuestForeverCharDB.crafted = progress.crafted
    GearQuestForeverDB.dismissedCompleted = {}
    GearQuestForeverDB.dismissedItems = {}
    GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
    GearQuestForeverDB.settings.completedItemBackup = {}
    GearQuestForeverDB.settings.completedWipeAt = time()
    progress.removedItems = {}
    GearQuestForeverCharDB.removedItems = progress.removedItems
    GearQuestForeverDB.obtainedItems = {}
    self.ownedAtLogin = {}
    self:InvalidateActiveListCaches()

    self.selectedHuntId = nil
    self.selectedEntry = nil
    self:ClearDetail()
    self:SetListTab("active")

    if GQ.Toast and GQ.Toast.ClearQueue then
        GQ.Toast:ClearQueue()
    end

    self:Refresh()
    if GQ.Tracker then
        GQ.Tracker:Refresh()
    end
    if GQ.RefreshUI then
        GQ:RefreshUI()
    end
    self:ScheduleAutoCompletionCheck(true)
end

function GQ.Log:CollectAutoCompletionCandidates()
    return GQ:WithContextSnapshot(self.BuildCollectAutoCompletionCandidates, self)
end

function GQ.Log:BuildCollectAutoCompletionCandidates()
    local seen = {}
    local candidates = {}

    local function add(entry)
        if entry and entry.id and not seen[entry.id]
            and not self:IsEntryObtained(entry.id)
            and not self:HasObtainedItemId(entry.itemId) then
            seen[entry.id] = true
            table.insert(candidates, entry)
        end
    end

    for id, record in pairs(CharProgress().hunts) do
        if NormalizeHuntStatus(record.status) == "tracked" then
            local entry = GQ.Data:GetEntryById(id)
            if entry and GQ.Data:EntryMatchesPlayer(entry) then
                add(entry)
            end
        end
    end

    -- The pinned list is already cached, so this compares bags to the list
    -- on screen. Do not build that list here. GetSlotsForClass walks every
    -- row for the class, and a loot event in a dungeon trips
    -- "script ran too long". A cold cache is filled one slot per frame.
    if GQ.Data.PeekTopUpgradesForSlot and GQ.Data.WarmSlotNames then
        local slots = GQ.Data:WarmSlotNames()
        for i = 1, #slots do
            local cached = GQ.Data:PeekTopUpgradesForSlot(slots[i])
            if cached then
                for j = 1, #cached do
                    add(cached[j])
                end
            end
        end
    end

    return candidates
end

function GQ.Log:CollectReachedOwnedHunts()
    -- Items already in bags after a sim jump or wipe. One row per item id.
    -- Never call this from a loot or bag event: walking the class catalog
    -- there trips "script ran too long" in a dungeon.
    local candidates = {}
    local seenItem = {}
    local playerLevel = GQ:GetEffectiveLevel()
    self:ForEachOwnedItemLink(function(link)
        local itemId = ItemLinkToId(link)
        if not itemId or seenItem[itemId] or self:HasObtainedItemId(itemId) then
            return
        end
        local entries = GQ.Data.GetEntriesByItemId and GQ.Data:GetEntriesByItemId(itemId) or {}
        local matched = false
        for i = 1, #entries do
            local entry = entries[i]
            if entry and entry.id
                and not entry.healOnly
                and playerLevel >= (entry.minLevel or 1)
                and GQ.Data:ShouldShowEntry(entry)
                and self:EntryMatchesTrackedHunt(entry)
                and (not entry.suffix or entry.suffix == "" or GQ.Data:EntrySuffixMatchesLink(entry, link)) then
                candidates[#candidates + 1] = entry
                matched = true
                break
            end
        end
        if matched and not (entries[1] and entries[1].suffix and entries[1].suffix ~= "") then
            seenItem[itemId] = true
        elseif matched then
            seenItem[link] = true
        end
    end)
    return candidates
end

function GQ.Log:CheckAutoCompletion(includeReached)
    local changed = false

    local ok, err = pcall(function()
        local owned = {}
        local ownedLinks = {}
        self:ForEachOwnedItemLink(function(link)
            local itemId = ItemLinkToId(link)
            if itemId then
                owned[itemId] = true
                ownedLinks[#ownedLinks + 1] = link
            end
        end)

        local function owns(entry)
            if not entry or not entry.itemId then
                return false
            end
            if entry.sourceType == "profession" and GetCraftedTimestamp(entry.itemId) then
                return true
            end
            if entry.suffix and entry.suffix ~= "" then
                return self:EntrySuffixOwned(entry, ownedLinks)
            end
            return owned[entry.itemId] == true
        end

        local seen = {}
        local list = self:CollectAutoCompletionCandidates()
        if includeReached then
            local extra = self:CollectReachedOwnedHunts()
            for i = 1, #extra do
                list[#list + 1] = extra[i]
            end
        end

        for _, entry in ipairs(list) do
            if entry and entry.id and not seen[entry.id] and owns(entry)
                and self:ShouldAutoCompleteOnObtain(entry, includeReached) then
                seen[entry.id] = true
                local tracked = GetHuntStatus(entry.id) == "tracked"
                    and GQ.Data:EntryMatchesPlayer(entry)
                local onList = tracked or self:EntryOnCurrentGearQuestList(entry, true)
                local options = nil
                if not onList then
                    options = { showToast = false, announce = false }
                end
                if self:MarkEntryObtained(entry, options) then
                    changed = true
                end
            end
        end
    end)

    if not ok then
        GQ:Chat(L["|cffff0000GearQuest auto-complete error:|r "] .. tostring(err))
        return
    end

    if changed then
        self:InvalidateActiveListCaches()
        if self.frame and self.frame:IsShown() then
            self:Refresh()
        end

        if GQ.Tracker then
            GQ.Tracker:Refresh()
        end

        if GQ and GQ.RefreshUI then
            GQ:RefreshUI()
        end
    end

    if GQ.Data and GQ.Data.QueryCacheNeedsWarm and GQ.Data:QueryCacheNeedsWarm()
        and not GQ.Data._warmUnfinished
        and GQ.Data.WarmQueryCacheAsync then
        local reached = includeReached
        GQ.Data:WarmQueryCacheAsync(function()
            if not (GQ.Log and GQ.Log.CheckAutoCompletion and GQ.Data) then
                return
            end
            -- A warm that finished and is still cold must not start another.
            -- That loop rebuilt the hunt list about once a second while idle.
            if GQ.Data:QueryCacheNeedsWarm() then
                GQ.Data._warmUnfinished = true
                return
            end
            GQ.Log:CheckAutoCompletion(reached)
        end)
    end
end

function GQ.Log:RankListCacheKey(slotName)
    local handKind = nil
    if slotName == "MainHand" and self.WeaponHeaderKind then
        handKind = self:WeaponHeaderKind()
    end
    return tostring(slotName) .. ":" .. tostring(handKind), handKind
end

function GQ.Log:RankListsReady()
    if not (GQ.Data and GQ.Data.GetSlotsForClass and GQ.Data.GetActiveBandCacheKey) then
        return true
    end
    local band = GQ.Data:GetActiveBandCacheKey()
    if self._slotRankBand ~= band or not self._slotRankCache then
        return false
    end
    local slots = GQ.Data:GetSlotsForClass(GQ:GetEffectiveClass()) or {}
    for i = 1, #slots do
        local cacheKey = self:RankListCacheKey(slots[i])
        if not self._slotRankCache[cacheKey] then
            return false
        end
    end
    return true
end

-- The hunt rows stay as they are until every slot for this level is built,
-- then the list swaps once. A cached level still refreshes on this frame.
function GQ.Log:ScheduleRankListWarm()
    if self._rankWarmRunning then
        self._rankWarmAgain = true
        return
    end
    if not (C_Timer and C_Timer.After) or not self.frame then
        self:Refresh()
        return
    end
    self._rankWarmRunning = true
    local band = GQ.Data:GetActiveBandCacheKey()
    local slots = GQ.Data:GetSlotsForClass(GQ:GetEffectiveClass()) or {}
    local index = 0
    local phase = "ranks"
    local function finish()
        self._rankWarmRunning = false
        local again = self._rankWarmAgain
        self._rankWarmAgain = nil
        local bandNow = GQ.Data.GetActiveBandCacheKey and GQ.Data:GetActiveBandCacheKey()
        if not self.frame then
            return
        end
        if again or bandNow ~= band then
            self:Refresh()
            return
        end
        self._refreshPainting = true
        self:Refresh()
    end
    local function step()
        if not self.frame then
            self._rankWarmRunning = false
            self._rankWarmAgain = nil
            return
        end
        if phase == "ranks" then
            index = index + 1
            local slotName = slots[index]
            if slotName then
                local cacheKey, handKind = self:RankListCacheKey(slotName)
                local cached = self._slotRankCache and self._slotRankBand == band and self._slotRankCache[cacheKey]
                if not cached then
                    self:GetSlotRankList(slotName, handKind)
                    C_Timer.After(0, step)
                    return
                end
                return step()
            end
            phase = "weapons"
        end
        if phase == "weapons" then
            phase = "held"
            local ctx = self.GetRankCacheKey and self:GetRankCacheKey() or ""
            if not (self._weaponPool and self._weaponPoolBand == ctx) then
                self:CollectWeaponPool()
                C_Timer.After(0, step)
                return
            end
        end
        if phase == "held" then
            phase = "done"
            local ctx = self.GetRankCacheKey and self:GetRankCacheKey() or ""
            if not (self._heldOffHand and self._heldOffBand == ctx) then
                self:HeldOffHandEntries()
                C_Timer.After(0, step)
                return
            end
        end
        C_Timer.After(0, finish)
    end
    C_Timer.After(0, step)
end

function GQ.Log:RefreshAfterRankWarm()
    if not (self.frame and self.frame:IsShown()) or not (C_Timer and C_Timer.After) then
        if self.frame and self.frame:IsShown() then
            self:Refresh()
        end
        return
    end

    local slots = {}
    if GQ.Data and GQ.Data.GetSlotsForClass then
        slots = GQ.Data:GetSlotsForClass(GQ:GetEffectiveClass()) or {}
    end
    local index = 0
    local gapLeft = 0
    local function step()
        if not (self.frame and self.frame:IsShown()) then
            return
        end
        if gapLeft > 0 then
            gapLeft = gapLeft - 1
            C_Timer.After(0, step)
            return
        end
        index = index + 1
        local slotName = slots[index]
        if not slotName then
            C_Timer.After(0, function()
                if self.frame and self.frame:IsShown() then
                    self:Refresh()
                end
            end)
            return
        end
        local handKind = nil
        if slotName == "MainHand" and self.WeaponHeaderKind then
            handKind = self:WeaponHeaderKind()
        end
        local cacheKey = tostring(slotName) .. ":" .. tostring(handKind)
        local band = GQ.Data.GetActiveBandCacheKey and GQ.Data:GetActiveBandCacheKey()
        local cached = self._slotRankCache and self._slotRankBand == band and self._slotRankCache[cacheKey]
        if not cached then
            self:GetSlotRankList(slotName, handKind)
            gapLeft = 1
            C_Timer.After(0, step)
            return
        end
        step()
    end
    C_Timer.After(0, step)
end

function GQ.Log:ScheduleListRefresh(paced)
    if paced then
        self._listRefreshPaced = true
    end
    if not C_Timer or not C_Timer.After then
        if self.frame and self.frame:IsShown() then
            self:Refresh()
        end
        return
    end

    if self._listRefreshScheduled then
        return
    end
    self._listRefreshScheduled = true
    C_Timer.After(0.15, function()
        self._listRefreshScheduled = false
        local spread = self._listRefreshPaced
        self._listRefreshPaced = nil
        if self.frame and self.frame:IsShown() then
            if spread then
                self:RefreshAfterRankWarm()
            else
                self:Refresh()
            end
        end
    end)
end

function GQ.Log:UnionOwnedAtLogin()
    self.ownedAtLogin = self.ownedAtLogin or {}

    local function add(link)
        local id = ItemLinkToId(link)
        if not id then
            return
        end
        local fullName = GQ.Data and GQ.Data.ItemLinkFullName and GQ.Data:ItemLinkFullName(link)
        if fullName and fullName:lower():find(" of ", 1, true) then
            self.ownedAtLogin[fullName:lower()] = true
        else
            self.ownedAtLogin[id] = true
        end
    end

    pcall(function()
        for invSlot = 1, 19 do
            add(GetInventoryItemLink("player", invSlot))
        end

        local numBags = NUM_BAG_SLOTS or 4
        for bag = 0, numBags do
            local numSlots = GetBagSlotCount(bag)
            for slot = 1, numSlots do
                add(GetBagItemLink(bag, slot))
            end
        end
    end)
end

function GQ.Log:BeginLoginObtainScan()
    -- Later zone loads must not turn toasts off. The first scan is the only
    -- window where bags are recorded as already owned.
    if self.obtainToastsEnabled then
        return
    end
    self.obtainToastsEnabled = false
    self:UnionOwnedAtLogin()
    self:ScheduleAutoCompletionCheck()

    if self.loginObtainScanTimer then
        return
    end
    self.loginObtainScanTimer = true
    if C_Timer and C_Timer.After then
        C_Timer.After(2.5, function()
            local log = GQ.Log
            if not log then
                return
            end
            log:UnionOwnedAtLogin()
            log.completionPending = false
            log:CheckAutoCompletion()
            log.obtainToastsEnabled = true
        end)
    else
        self.obtainToastsEnabled = true
    end
end

function GQ.Log:ScheduleAutoCompletionCheck(includeReached)
    if includeReached then
        self.completionIncludeReached = true
    end
    if self.completionPending then
        return
    end
    self.completionPending = true
    if C_Timer and C_Timer.After then
        C_Timer.After(0.25, function()
            -- Bag and skill events land on the ding too. Wait for the sliced
            -- cache build rather than walking every slot here in one frame.
            local function run()
                local reached = GQ.Log.completionIncludeReached
                GQ.Log.completionPending = false
                GQ.Log.completionIncludeReached = nil
                GQ.Log:CheckAutoCompletion(reached)
            end
            if GQ.Data and GQ.Data.WarmQueryCacheAsync then
                GQ.Data:WarmQueryCacheAsync(run)
            else
                run()
            end
        end)
    else
        local reached = self.completionIncludeReached
        self.completionPending = false
        self.completionIncludeReached = nil
        self:CheckAutoCompletion(reached)
    end
end

function GQ.Log:EnsureDetailLore(frame)
    if not frame or not frame.detailChild or frame.detailLore then
        return
    end

    frame.detailLore = CreateFontStringWithFallback(frame.detailChild, QUEST_DETAIL_BODY_FONTS)
    frame.detailLore:SetPoint("TOPLEFT", frame.detailTitle, "BOTTOMLEFT", 0, -8)
    frame.detailLore:SetPoint("RIGHT", frame.detailChild, "RIGHT", -8, 0)
    frame.detailLore:SetJustifyH("LEFT")
    frame.detailLore:SetWordWrap(true)
    frame.detailLore:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
    frame.detailLore:Hide()
end

function GQ.Log:EnsureDetailReward(frame)
    if not frame or not frame.detailChild then
        return
    end

    if frame.detailRewardIcon and frame.detailRewardIcon.name then
        return
    end

    if frame.detailRewardIcon then
        frame.detailRewardIcon:Hide()
        frame.detailRewardIcon:SetParent(nil)
        frame.detailRewardIcon = nil
    end

    if not frame.detailRewardHeader then
        frame.detailRewardHeader = CreateFontStringWithFallback(frame.detailChild, QUEST_DETAIL_HEADER_FONTS)
        frame.detailRewardHeader:SetPoint("TOPLEFT", frame.detailBody, "BOTTOMLEFT", 0, -16)
        frame.detailRewardHeader:SetText(L["REWARD"])
        frame.detailRewardHeader:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
        frame.detailRewardHeader:Hide()
    end

    frame.detailRewardIcon = CreateRewardItemButton(frame.detailChild, frame:GetName() .. "RewardItem")
    frame.detailRewardIcon:SetPoint("TOPLEFT", frame.detailRewardHeader, "BOTTOMLEFT", 0, -8)
    frame.detailRewardIcon:Hide()
end

function GQ.Log:UpdateDetailReward(entryOrItemId)
    if not self.frame then
        return
    end

    self:EnsureDetailReward(self.frame)

    local header = self.frame.detailRewardHeader
    local icon = self.frame.detailRewardIcon
    if not header or not icon then
        return
    end

    if entryOrItemId == nil then
        header:Hide()
        icon:Hide()
        icon.itemId = nil
        icon.entry = nil
        return
    end

    local entry = type(entryOrItemId) == "table" and entryOrItemId or nil
    local itemId = type(entryOrItemId) == "number" and entryOrItemId
        or (entry and entry.itemId)

    if not itemId then
        header:Hide()
        icon:Hide()
        icon.itemId = nil
        icon.entry = nil
        return
    end

    if GQ.Data and GQ.Data.RequestItemInfo then
        GQ.Data:RequestItemInfo(itemId)
    end

    header:Show()
    icon:Show()
    icon.itemId = itemId
    icon.entry = entry

    local itemName = (entry and GQ.Data.ShownEntryName and GQ.Data:ShownEntryName(entry))
        or (entry and GQ.Data:GetEntryDisplayName(entry))
        or (GQ.Data and GQ.Data.LocaleItemName and GQ.Data:LocaleItemName(itemId))
        or (GQ.Data and GQ.Data.GetItemDisplayName and GQ.Data:GetItemDisplayName(itemId))
        or ("Item " .. itemId)
    icon.name:SetTextColor(1, 1, 1)
    local quality = GQ.Data and GQ.Data.GetItemQualityForDisplay and GQ.Data:GetItemQualityForDisplay(itemId)
    if icon.iconBorder then
        if quality then
            local borderR, borderG, borderB = GetListItemQualityColor(itemId)
            icon.iconBorder:SetVertexColor(borderR, borderG, borderB)
            icon.iconBorder:Show()
        else
            icon.iconBorder:Hide()
        end
    end
    if icon.foreverMark then
        local foreverNew = GQ.Data and GQ.Data.foreverNew and GQ.Data.foreverNew[itemId]
        icon.foreverMark:SetShown(not not foreverNew)
    end
    local child = icon:GetParent()
    local childWidth = child and child:GetWidth() or 0
    if childWidth < 80 then
        childWidth = RIGHT_COLUMN_WIDTH - (PANEL_INSET * 2) - SCROLLBAR_INSET - 8
    end
    local reserve = 0
    if icon.foreverMark and icon.foreverMark:IsShown() then
        reserve = REWARD_ICON_SIZE + 12
    end
    local budget = childWidth - REWARD_ICON_SIZE - reserve - 4
    if budget < REWARD_NAME_MIN_WIDTH then
        budget = REWARD_NAME_MIN_WIDTH
    end
    icon.name:ClearAllPoints()
    icon.name:SetWordWrap(false)
    icon.name:SetWidth(1000)
    icon.name:SetText(itemName)
    local natural = icon.name:GetStringWidth() or 0
    local nameWidth = natural + REWARD_NAME_TEXT_PAD
    if nameWidth < REWARD_NAME_MIN_WIDTH then
        nameWidth = REWARD_NAME_MIN_WIDTH
    end
    local wrap = nameWidth > budget
    if wrap then
        nameWidth = budget
    end
    icon:SetWidth(REWARD_ICON_SIZE + nameWidth)
    icon.name:SetWordWrap(wrap)
    icon.name:SetWidth(nameWidth - REWARD_NAME_TEXT_PAD)
    icon.name:SetPoint("LEFT", icon.nameBg, "LEFT", 8, 0)
    icon.name:SetJustifyH("LEFT")
    icon.name:SetJustifyV("MIDDLE")
    local textH = icon.name:GetStringHeight() or 14
    if textH < 8 then
        textH = 14
    end
    local boxH = textH + 16
    if boxH < REWARD_ICON_SIZE then
        boxH = REWARD_ICON_SIZE
    end
    icon:SetHeight(boxH)

    local texture = SafeGetItemIcon(itemId)
    if texture then
        icon.icon:SetTexture(texture)
    else
        icon.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    end
end

function GQ.Log:MeasureDetailContentHeight()
    if not self.frame then
        return 0
    end

    local height = 8

    if self.frame.detailTitle and self.frame.detailTitle:IsShown() then
        height = height + (self.frame.detailTitle:GetStringHeight() or 0) + 16
    end
    if self.frame.detailRankBox and self.frame.detailRankBox:IsShown() then
        height = height + (self.frame.detailRankBox:GetHeight() or 0) + 8
    elseif self.frame.orderBtn and self.frame.orderBtn:IsShown() then
        local btnH = self.frame.orderBtn:GetHeight() or 22
        local noteH = 0
        if self.frame.detailRankClosed and self.frame.detailRankClosed:IsShown() then
            noteH = self.frame.detailRankClosed:GetStringHeight() or 0
        end
        if btnH > noteH then
            height = height + (btnH - noteH)
        end
        if noteH == 0 then
            height = height + 8
        end
    end
    if self.frame.detailRankClosed and self.frame.detailRankClosed:IsShown() then
        local noteH = self.frame.detailRankClosed:GetStringHeight() or 0
        local boxH = 0
        if self.frame.detailRankBox and self.frame.detailRankBox:IsShown() then
            boxH = self.frame.detailRankBox:GetHeight() or 0
        end
        if noteH > boxH then
            height = height + (noteH - boxH)
        end
        if boxH == 0 then
            height = height + 8
        end
    end
    if self.frame.detailLore and self.frame.detailLore:IsShown() then
        height = height + (self.frame.detailLore:GetStringHeight() or 0) + 12
    end
    if self.frame.detailHeader and self.frame.detailHeader:IsShown() then
        height = height + (self.frame.detailHeader:GetStringHeight() or 0) + 8
    end
    if self.frame.detailBody and self.frame.detailBody:IsShown() then
        height = height + (self.frame.detailBody:GetStringHeight() or 0) + 4
    end
    if self.frame.detailRecipe and self.frame.detailRecipe:IsShown() then
        height = height + (self.frame.detailRecipe:GetHeight() or 22) + 8
    end
    if self.frame.detailBodyTail and self.frame.detailBodyTail:IsShown() then
        height = height + (self.frame.detailBodyTail:GetStringHeight() or 0) + 8
    end
    if self.frame.detailMats and self.frame.detailMats:IsShown() then
        height = height + (self.frame.detailMats:GetHeight() or 18) + 6
    end
    if self.frame.detailMatsTail and self.frame.detailMatsTail:IsShown() then
        height = height + (self.frame.detailMatsTail:GetStringHeight() or 0) + 8
    end
    if self.frame.detailCurrency and self.frame.detailCurrency:IsShown() then
        height = height + (self.frame.detailCurrency:GetHeight() or 16) + 4
    end
    if self.frame.detailCurrencyTail and self.frame.detailCurrencyTail:IsShown() then
        height = height + (self.frame.detailCurrencyTail:GetStringHeight() or 0) + 8
    end
    if self.frame.detailCoords and self.frame.detailCoords:IsShown() then
        height = height + (self.frame.detailCoords:GetStringHeight() or 0) + 16
    end
    if self.frame.detailCoordsTail and self.frame.detailCoordsTail:IsShown() then
        height = height + (self.frame.detailCoordsTail:GetStringHeight() or 0)
    end
    if self.frame.detailDone and self.frame.detailDone:IsShown() then
        height = height + (self.frame.detailDone:GetStringHeight() or 0) + 8
    end
    if self.frame.detailRewardHeader and self.frame.detailRewardHeader:IsShown() then
        local rewardH = REWARD_ICON_SIZE
        if self.frame.detailRewardIcon and self.frame.detailRewardIcon:IsShown() then
            rewardH = self.frame.detailRewardIcon:GetHeight() or REWARD_ICON_SIZE
        end
        if rewardH < REWARD_ICON_SIZE then
            rewardH = REWARD_ICON_SIZE
        end
        height = height + (self.frame.detailRewardHeader:GetStringHeight() or 0) + 8 + rewardH + 16
    end

    return height
end

function GQ.Log:UpdateDetailScrollHeight()
    if not self.frame or not self.frame.detailScroll or not self.frame.detailChild then
        return
    end

    local contentHeight = self:MeasureDetailContentHeight()
    local visibleHeight = self.frame.detailScroll:GetHeight() or 120
    if contentHeight > visibleHeight then
        self.frame.detailChild:SetHeight(contentHeight)
    else
        self.frame.detailChild:SetHeight(visibleHeight)
        self.frame.detailScroll:SetVerticalScroll(0)
    end
    UpdateScrollChildRect(self.frame.detailScroll)
    ApplyScrollBarVisibility(self.frame.detailScroll)
end

function GQ.Log:CreateListRow(index)
    local row = CreateFrame("Button", "GearQuestLogRow" .. index, self.frame.scrollChild)
    row:SetHeight(ROW_HEIGHT)
    row:Hide()
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(16, 16)
    row.icon:SetPoint("LEFT", row, "LEFT", 4, 0)

    row.itemIcon = row:CreateTexture(nil, "ARTWORK")
    row.itemIcon:Hide()

    row.rankMark = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.rankMark:SetSize(16, 16)
    row.rankMark:SetPoint("LEFT", row, "LEFT", 4, 0)
    row.rankMark:SetJustifyH("CENTER")
    row.rankMark:SetJustifyV("MIDDLE")
    row.rankMark:SetWordWrap(false)
    row.rankMark:SetTextColor(0.55, 0.55, 0.55)
    row.rankMark:Hide()

    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.text:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
    row.text:SetPoint("RIGHT", row, "RIGHT", -LIST_ROW_RIGHT_PAD, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    if row.text.SetMaxLines then
        row.text:SetMaxLines(1)
    end

    row.meta = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.meta:SetJustifyH("LEFT")
    row.meta:SetJustifyV("MIDDLE")
    row.meta:SetWordWrap(false)
    if row.meta.SetMaxLines then
        row.meta:SetMaxLines(1)
    end
    row.meta:Hide()

    row.sourceMark = CreateFrame("Button", nil, row)
    row.sourceMark:SetSize(14, 14)
    row.sourceMark:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    row.sourceMark:SetFrameLevel(row:GetFrameLevel() + 4)
    row.sourceMark:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.sourceMark:EnableMouseWheel(true)
    row.sourceMark.icon = row.sourceMark:CreateTexture(nil, "OVERLAY")
    row.sourceMark.icon:SetAllPoints()
    row.sourceMark:SetAlpha(0.7)
    row.sourceMark:SetScript("OnEnter", function(self)
        HideItemTooltip()
        local label = self.sourceLabel or (GQ.GetSourceLabel and GQ:GetSourceLabel(self.kind)) or self.kind
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(label or "")
        GameTooltip:Show()
    end)
    row.sourceMark:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    row.sourceMark:SetScript("OnMouseWheel", function(_, delta)
        local log = _G.GearQuest and _G.GearQuest.Log
        if log and log.frame and log.frame.scroll then
            ScrollFrameOnMouseWheel(log.frame.scroll, delta)
        end
    end)
    row.sourceMark:SetScript("OnClick", function(self, button)
        local parent = self:GetParent()
        local click = parent and parent:GetScript("OnClick")
        if click then
            click(parent, button or "LeftButton")
        end
    end)
    row.sourceMark:Hide()

    row.highlight = row:CreateTexture(nil, "BACKGROUND")
    row.highlight:SetAllPoints()
    ApplyHuntRowHighlight(row.highlight)
    row.highlight:Hide()

    row.info = CreateFrame("Button", nil, row)
    row.info:SetSize(13, 13)
    row.info:SetFrameLevel(row:GetFrameLevel() + 5)
    row.info.icon = row.info:CreateTexture(nil, "OVERLAY")
    row.info.icon:SetAllPoints()
    row.info.icon:SetTexture("Interface\\FriendsFrame\\InformationIcon")
    row.info:Hide()
    row.info:SetScript("OnEnter", function(self)
        local parent = self:GetParent()
        if parent and parent.rowType == "header" then
            GQ.Log:ShowSlotRankTooltip(parent)
        end
    end)
    row.info:SetScript("OnClick", function(self)
        local parent = self:GetParent()
        if parent and parent.rowType == "header" then
            GQ.Log:OpenSlotRankInLookup(parent)
        end
    end)
    row.info:EnableMouseWheel(true)
    row.info:SetScript("OnMouseWheel", function(_, delta)
        local log = _G.GearQuest and _G.GearQuest.Log
        if log and log.frame and log.frame.scroll then
            ScrollFrameOnMouseWheel(log.frame.scroll, delta)
        end
    end)

    row.weaponArrow = CreateFrame("Button", nil, row)
    row.weaponArrow:SetSize(16, 16)
    row.weaponArrow:SetFrameLevel(row:GetFrameLevel() + 6)
    row.weaponArrow.icon = row.weaponArrow:CreateTexture(nil, "ARTWORK")
    row.weaponArrow.icon:SetAllPoints()
    row.weaponArrow.icon:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
    row.weaponArrow:Hide()
    row.weaponArrow:SetScript("OnClick", function(self)
        local log = _G.GearQuest and _G.GearQuest.Log
        local row = self:GetParent()
        if not log then
            return
        end
        if row and row.slotName == "Ranged" then
            log:ToggleRangedMenu(self)
        else
            log:ToggleWeaponMenu(self)
        end
    end)

    row.trackCheck = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    row.trackCheck:SetSize(22, 22)
    row.trackCheck:SetFrameLevel(row:GetFrameLevel() + 6)
    row.trackCheck:SetHitRectInsets(0, 0, -4, -4)
    row.trackCheck:EnableMouseWheel(true)
    row.trackCheck:SetScript("OnEnter", function(self)
        HideItemTooltip()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["Untrack"])
        GameTooltip:Show()
    end)
    row.trackCheck:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    row.trackCheck:SetScript("OnMouseWheel", function(_, delta)
        local log = _G.GearQuest and _G.GearQuest.Log
        if log and log.frame and log.frame.scroll then
            ScrollFrameOnMouseWheel(log.frame.scroll, delta)
        end
    end)
    row.trackCheck:SetScript("OnClick", function(self)
        if self:GetChecked() then
            return
        end
        local id = self.huntId
        local log = _G.GearQuest and _G.GearQuest.Log
        if log and id then
            log:RequestUntrackHunt(id)
        end
    end)
    row.trackCheck:Hide()

    row:SetScript("OnEnter", function(self)
        if self.rowType == "header" then
            return
        end
        ShowItemTooltipForRow(self)
        UpdateListRowHighlight(self)
    end)

    row:SetScript("OnLeave", function(self)
        if self.recommendInfo and self.recommendInfo:IsMouseOver() then
            UpdateListRowHighlight(self)
            return
        end
        HideItemTooltip()
        UpdateListRowHighlight(self)
    end)
    row:EnableMouseWheel(true)
    row:SetScript("OnMouseWheel", function(_, delta)
        local log = _G.GearQuest and _G.GearQuest.Log
        if log and log.frame and log.frame.scroll then
            ScrollFrameOnMouseWheel(log.frame.scroll, delta)
        end
    end)

    return row
end

function GQ.Log:EnsureTrackerEvents()
    if self.trackerFrame then
        return
    end

    local tracker = CreateFrame("Frame")
    local events = {
        "BAG_UPDATE",
        "PLAYER_EQUIPMENT_CHANGED",
        "PLAYER_ENTERING_WORLD",
        "MERCHANT_CLOSED",
        "CHAT_MSG_SKILL",
        "CHAT_MSG_LOOT",
        "UPDATE_FACTION",
        "SKILL_LINES_CHANGED",
        "TRADE_SKILL_SHOW",
        "TRADE_SKILL_UPDATE",
    }
    for i = 1, #events do
        GQ.RegisterEvent(tracker, events[i])
    end
    tracker:SetScript("OnEvent", function(_, event, msg)
        local log = _G.GearQuest and _G.GearQuest.Log
        if not log then
            return
        end

        if event == "PLAYER_ENTERING_WORLD" then
            log:BeginLoginObtainScan()
            return
        end

        if event == "CHAT_MSG_SKILL" or event == "CHAT_MSG_LOOT" then
            log:HandleCraftChatMessage(msg)
            if event == "CHAT_MSG_SKILL" then
                log:NoteObtainabilityChanged()
            end
            return
        end

        if event == "UPDATE_FACTION" or event == "SKILL_LINES_CHANGED"
            or event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_UPDATE" then
            log._playerRep = nil
            log._playerProf = nil
            log:NoteObtainabilityChanged()
            local entry = log.DetailEntry and log:DetailEntry() or log.selectedEntry
            local src = entry and ((GQ.NormalizeSourceType and GQ:NormalizeSourceType(entry.sourceType or "")) or entry.sourceType)
            if entry and log.frame and log.frame:IsShown()
                and (src == "profession" or (src == "vendor" and entry.reqRep)) then
                log:ApplyEntryDetail(entry)
            end
            return
        end

        if event == "PLAYER_EQUIPMENT_CHANGED" then
            if GQ.Data then
                GQ.Data._gearScoreCache = nil
            end
            log._wornRankFloor = nil
            log._weaponFiltered = nil
            log._heldOffHand = nil
            log._heldOffBand = nil
            log:MarkOwnedItemsDirty()
            local function refreshWorn()
                log._wornRefreshPending = nil
                if log.UpdateGearScoreBar then
                    log:UpdateGearScoreBar()
                end
            end
            if C_Timer and C_Timer.After then
                if not log._wornRefreshPending then
                    log._wornRefreshPending = true
                    C_Timer.After(0.05, refreshWorn)
                end
            else
                refreshWorn()
            end
            if log.frame and log.frame:IsShown() and log.ScheduleListRefresh then
                log:ScheduleListRefresh()
            end
        end

        if event == "BAG_UPDATE" then
            log:MarkOwnedItemsDirty()
            -- One bag event per bag, often several in one frame while looting.
            local function cacheBags()
                log._bagCachePending = nil
                if GQ.Data and GQ.Data.CacheContainerItemLinks then
                    GQ.Data:CacheContainerItemLinks()
                end
            end
            if C_Timer and C_Timer.After then
                if not log._bagCachePending then
                    log._bagCachePending = true
                    C_Timer.After(0, cacheBags)
                end
            else
                cacheBags()
            end
            if not log.obtainToastsEnabled then
                log:UnionOwnedAtLogin()
            end
        end

        log:ScheduleAutoCompletionCheck()
    end)
    self.trackerFrame = tracker
end

local function ApplySpecPickerChrome(picker)
    if not picker then
        return
    end

    ApplyBlackBackground(picker)
    ApplyMetalEdge(picker, 12)
end

function GQ.Log:HideSpecPicker()
    if self.frame and self.frame.specPicker then
        self.frame.specPicker:Hide()
    end
    if self._specPickerCatcher then
        self._specPickerCatcher:Hide()
    end
    -- Legacy catcher was parented to UIParent and could block the whole UI if left shown.
    local orphan = _G.GearQuestSpecPickerCatcher
    if orphan and orphan ~= self._specPickerCatcher and orphan:IsShown() then
        orphan:Hide()
    end
end

function GQ.Log:EnsureSpecPicker(frame)
    if frame.specPicker then
        ApplySpecPickerChrome(frame.specPicker)
        return frame.specPicker
    end

    local parent = frame.tabBar or frame
    local picker
    local ok, framed = pcall(CreateFrame, "Frame", "GearQuestSpecPicker", parent, "BackdropTemplate")
    if ok and framed then
        picker = framed
    else
        picker = CreateFrame("Frame", "GearQuestSpecPicker", parent)
    end

    picker:SetFrameStrata("FULLSCREEN_DIALOG")
    picker:SetSize(SPEC_PICKER_WIDTH, SPEC_PICKER_PAD * 2)
    picker:Hide()
    ApplySpecPickerChrome(picker)
    picker.rows = {}

    if not picker.gqHideHooked then
        picker.gqHideHooked = true
        picker:HookScript("OnHide", function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log and log._specPickerCatcher then
                log._specPickerCatcher:Hide()
            end
        end)
    end

    frame.specPicker = picker
    return picker
end

function GQ.Log:RefreshSpecPickerRows()
    local frame = self.frame
    if not frame or not frame.specPicker or not GQ.Spec then
        return
    end

    local picker = frame.specPicker
    local classFile = GQ:GetEffectiveClass()
    local options = GQ.Spec:GetOptions(classFile) or {}
    local current = GQ.Spec:GetDisplaySpec(classFile)
    local lines = {}
    for i = 1, #options do
        lines[#lines + 1] = { kind = "spec", opt = options[i] }
    end
    lines[#lines + 1] = { kind = "divider" }
    local customs = (GQ.Custom and GQ.Custom.List and GQ.Custom:List(classFile)) or {}
    for i = 1, #customs do
        lines[#lines + 1] = { kind = "custom", record = customs[i] }
    end
    lines[#lines + 1] = { kind = "add" }

    for i, row in ipairs(picker.rows) do
        row:Hide()
    end

    local y = SPEC_PICKER_PAD
    for i = 1, #lines do
        local line = lines[i]
        local row = picker.rows[i]
        if not row then
            row = CreateFrame("Button", nil, picker)
            row:SetSize(SPEC_PICKER_WIDTH - (SPEC_PICKER_PAD * 2), SPEC_PICKER_ROW_HEIGHT)
            SafeRegisterForClicks(row, "LeftButtonUp", "RightButtonUp")
            row.icon = row:CreateTexture(nil, "ARTWORK")
            row.icon:SetSize(16, 16)
            row.icon:SetPoint("LEFT", row, "LEFT", 2, 0)
            row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            row.label:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
            row.label:SetJustifyH("LEFT")
            row.highlight = row:CreateTexture(nil, "BACKGROUND")
            row.highlight:SetAllPoints()
            row.highlight:SetColorTexture(0.28, 0.22, 0.08, 0.55)
            row.highlight:Hide()
            row:SetScript("OnEnter", function(self)
                if self.highlight and self:IsEnabled() then
                    self.highlight:Show()
                end
                if self.tip then
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:SetText(self.tip, 1, 0.82, 0)
                    GameTooltip:Show()
                end
            end)
            row:SetScript("OnLeave", function(self)
                if self.highlight then
                    self.highlight:Hide()
                end
                GameTooltip:Hide()
            end)
            row.rule = row:CreateTexture(nil, "ARTWORK")
            row.rule:SetColorTexture(0.78, 0.7, 0.48, 0.95)
            row.rule:SetHeight(1)
            row.rule:SetPoint("LEFT", row, "LEFT", 6, 0)
            row.rule:SetPoint("RIGHT", row, "RIGHT", -6, 0)
            row.rule:Hide()
            row.remove = CreateFrame("Button", nil, row)
            row.remove:SetSize(16, 16)
            row.remove:SetPoint("RIGHT", row, "RIGHT", -1, 0)
            row.remove.label = row.remove:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            row.remove.label:SetPoint("CENTER", row.remove, "CENTER", 0, 0)
            row.remove.label:SetText("|cffff6666X|r")
            row.remove:SetScript("OnClick", function(self)
                local parent = self:GetParent()
                if parent.customId and GQ.Custom and GQ.Custom.DeleteSpec then
                    GQ.Custom:DeleteSpec(parent.classFile, parent.customId)
                end
            end)
            row.remove:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(L["Delete this custom spec"], 1, 0.82, 0)
                GameTooltip:Show()
            end)
            row.remove:SetScript("OnLeave", function()
                GameTooltip:Hide()
            end)
            row.remove:Hide()
            picker.rows[i] = row
        end

        local height = line.kind == "divider" and 10 or SPEC_PICKER_ROW_HEIGHT
        row:SetHeight(height)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", picker, "TOPLEFT", SPEC_PICKER_PAD, -y)
        row:Show()
        row.tip = nil
        row.specId = nil
        row.customId = nil
        row.classFile = classFile
        row.icon:Show()
        if row.rule then
            row.rule:Hide()
        end
        if row.remove then
            row.remove:Hide()
        end
        row.label:ClearAllPoints()
        row.label:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
        row.label:SetText("")
        y = y + height

        if line.kind == "divider" then
            row:Disable()
            row.icon:Hide()
            if row.rule then
                row.rule:Show()
            end
            row:SetScript("OnClick", nil)
        elseif line.kind == "add" then
            row:Enable()
            row.icon:Hide()
            row.label:ClearAllPoints()
            row.label:SetPoint("LEFT", row, "LEFT", 4, 0)
            row.label:SetText(L["|cffFFD200+ custom stat weights|r"])
            row:SetScript("OnClick", function()
                if GQ.Custom and GQ.Custom.ShowEditor then
                    GQ.Custom:ShowEditor(classFile)
                end
            end)
        else
            local specId, specLabel, icon
            if line.kind == "custom" then
                specId = line.record.id
                specLabel = line.record.name
                icon = GQ.Spec:GetSpecIcon(line.record.base, classFile)
                row.customId = specId
                row.tip = L["Right-click to edit these weights."]
                if row.remove then
                    row.remove:Show()
                    row.label:SetPoint("RIGHT", row.remove, "LEFT", -2, 0)
                end
            else
                specId = line.opt.id
                specLabel = line.opt.label
                icon = GQ.Spec:GetSpecIcon(specId, classFile)
            end
            row.specId = specId
            local selectable = GQ.Spec:IsSpecSelectable(specId, classFile)
            row.icon:SetTexture(icon)
            if selectable then
                row.icon:SetVertexColor(1, 1, 1)
            else
                row.icon:SetVertexColor(0.45, 0.45, 0.45)
            end
            if not selectable then
                row:Disable()
                row.label:SetText("|cff888888" .. string.format(L["%s (coming later)"], specLabel) .. "|r")
                row:SetScript("OnClick", nil)
            else
                row:Enable()
                if current == specId then
                    row.label:SetText("|cffFFD200> |r" .. specLabel)
                else
                    row.label:SetText(specLabel)
                end
                row:SetScript("OnClick", function(self, button)
                    if button == "RightButton" and self.customId and GQ.Custom and GQ.Custom.ShowEditor then
                        GQ.Custom:ShowEditor(classFile, self.customId)
                        return
                    end
                    local picked = self.specId
                    local ok, err = GQ.Spec:SetSelectedSpec(picked, classFile)
                    if not ok then
                        GQ:Chat("|cff66ccffGearQuest|r: " .. (err or L["Could not change specialization."]))
                        return
                    end
                    GQ:Chat(string.format(
                        L["|cff66ccffGearQuest|r: Now viewing |cff00ff00%s|r upgrades."],
                        GQ.Spec:GetSpecLabel(picked, classFile) or specLabel
                    ))
                    GQ.Log:HideSpecPicker()
                    GQ.Log:UpdateSpecButton()
                end)
            end
        end
    end

    local pickerWidth = SPEC_PICKER_WIDTH
    for i = 1, #lines do
        local row = picker.rows[i]
        local textWidth = row and row.label and row.label:GetStringWidth()
        if textWidth and textWidth > 0 then
            local extra = SPEC_PICKER_PAD * 2 + 16
            if row.icon and row.icon:IsShown() then
                extra = extra + 24
            end
            if row.remove and row.remove:IsShown() then
                extra = extra + 20
            end
            pickerWidth = math.max(pickerWidth, math.ceil(textWidth + extra))
        end
    end
    if pickerWidth > 420 then
        pickerWidth = 420
    end
    picker:SetWidth(pickerWidth)
    for i = 1, #picker.rows do
        local row = picker.rows[i]
        if row then
            row:SetWidth(pickerWidth - (SPEC_PICKER_PAD * 2))
        end
    end

    picker:SetHeight(y + SPEC_PICKER_PAD)
end

function GQ.Log:ToggleSpecPicker(anchorBtn)
    local frame = self.frame
    if not frame or not anchorBtn then
        return
    end

    self:EnsureSpecPicker(frame)
    local picker = frame.specPicker

    if picker:IsShown() then
        self:HideSpecPicker()
        return
    end

    self:RefreshSpecPickerRows()
    picker:ClearAllPoints()
    picker:SetPoint("TOPRIGHT", anchorBtn, "BOTTOMRIGHT", 0, -2)
    local anchorLevel = anchorBtn:GetFrameLevel() or 1
    local logLevel = (frame.GetFrameLevel and frame:GetFrameLevel()) or LOG_FRAME_LEVEL
    local pickerLevel = math.max(anchorLevel, logLevel) + 30
    picker:SetFrameLevel(pickerLevel)
    picker:Show()

    if not self._specPickerCatcher then
        local catcher = CreateFrame("Frame", "GearQuestSpecPickerCatcher", frame)
        catcher:SetAllPoints(frame)
        catcher:EnableMouse(true)
        catcher:Hide()
        catcher:SetScript("OnMouseDown", function()
            GQ.Log:HideSpecPicker()
        end)
        self._specPickerCatcher = catcher
    elseif self._specPickerCatcher:GetParent() ~= frame then
        self._specPickerCatcher:SetParent(frame)
        self._specPickerCatcher:SetAllPoints(frame)
    end

    self._specPickerCatcher:SetFrameLevel(pickerLevel - 5)
    self._specPickerCatcher:Show()
end

function GQ.Log:WireSpecArrow(arrowFrame)
    if not arrowFrame or arrowFrame.gqArrowWired then
        return
    end

    arrowFrame.gqArrowWired = true
    arrowFrame:EnableMouse(true)
    SafeRegisterForClicks(arrowFrame, "LeftButtonUp")

    arrowFrame:SetScript("OnEnter", function(self)
        if self.gqHighlight then
            self.gqHighlight:Show()
        end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["Change specialization"], 1, 1, 1)
        GameTooltip:Show()
    end)
    arrowFrame:SetScript("OnLeave", function(self)
        if self.gqHighlight then
            self.gqHighlight:Hide()
        end
        GameTooltip:Hide()
    end)
    arrowFrame:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then
            local log = _G.GearQuest and _G.GearQuest.Log
            if log then
                log:ToggleSpecPicker(self)
            end
        end
    end)
end

function GQ.Log:ApplySpecArrowStyle(arrowFrame, iconFrame)
    if not arrowFrame then
        return
    end

    arrowFrame:SetSize(SPEC_ARROW_SIZE, SPEC_ARROW_SIZE)

    if arrowFrame.bg then
        arrowFrame.bg:Hide()
    end

    if arrowFrame.border then
        arrowFrame.border:Hide()
    end

    if arrowFrame.text then
        arrowFrame.text:Hide()
    end

    if arrowFrame.GetNormalTexture then
        HideRegion(arrowFrame:GetNormalTexture())
        HideRegion(arrowFrame.GetPushedTexture and arrowFrame:GetPushedTexture())
        HideRegion(arrowFrame.GetDisabledTexture and arrowFrame:GetDisabledTexture())
        HideRegion(arrowFrame.GetHighlightTexture and arrowFrame:GetHighlightTexture())
    end

    if not arrowFrame.arrow then
        arrowFrame.arrow = arrowFrame:CreateTexture(nil, "ARTWORK")
        arrowFrame.arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
    end

    arrowFrame.arrow:ClearAllPoints()
    arrowFrame.arrow:SetAllPoints(arrowFrame)
    arrowFrame.arrow:Show()

    if not arrowFrame.gqHighlight then
        arrowFrame.gqHighlight = arrowFrame:CreateTexture(nil, "HIGHLIGHT")
        arrowFrame.gqHighlight:SetAllPoints()
        arrowFrame.gqHighlight:SetColorTexture(1, 1, 1, 0.15)
        arrowFrame.gqHighlight:Hide()
    end

    if iconFrame then
        arrowFrame:ClearAllPoints()
        arrowFrame:SetPoint("CENTER", iconFrame, "RIGHT", SPEC_CONTROL_GAP + (SPEC_ARROW_SIZE / 2), 0)
    end
end

function GQ.Log:EnsureSpecArrow(frame)
    if frame.tabSpecArrow and frame.tabSpecArrow:GetObjectType() == "Button" then
        frame.tabSpecArrow:Hide()
        frame.tabSpecArrow = nil
    end

    if not frame.tabSpecArrow and frame.tabSpecControl then
        local arrowFrame = CreateFrame("Frame", nil, frame.tabSpecControl)
        frame.tabSpecArrow = arrowFrame
        self:WireSpecArrow(arrowFrame)
    end

    self:ApplySpecArrowStyle(frame.tabSpecArrow, frame.tabSpecIcon)
end

function GQ.Log:EnsureSpecControl(frame)
    if frame.tabSpecControl then
        frame.tabSpecControl:SetSize(SPEC_CONTROL_WIDTH, SPEC_CONTROL_HEIGHT)
        self:EnsureSpecArrow(frame)
        if frame.tabSpecIcon and not frame.tabSpecIcon.label then
            frame.tabSpecIcon.label = frame.tabSpecControl:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            frame.tabSpecIcon.label:SetPoint("LEFT", frame.tabSpecControl, "LEFT", 0, 0)
            frame.tabSpecIcon.label:SetPoint("RIGHT", frame.tabSpecIcon, "LEFT", -SPEC_CONTROL_GAP, 0)
            frame.tabSpecIcon.label:SetJustifyH("RIGHT")
            frame.tabSpecIcon.label:SetTextColor(1, 0.82, 0)
        end
        return frame.tabSpecControl
    end

    if frame.tabSpec then
        frame.tabSpec:Hide()
        frame.tabSpec:SetScript("OnClick", nil)
    end

    local tabBar = frame.pageBar or frame.tabBar or frame
    local control = CreateFrame("Frame", "GearQuestLogSpecControl", tabBar)
    control:SetSize(SPEC_CONTROL_WIDTH, SPEC_CONTROL_HEIGHT)
    control:Hide()

    local iconFrame = CreateFrame("Frame", nil, control)
    iconFrame:SetSize(SPEC_ICON_SIZE, SPEC_ICON_SIZE)
    iconFrame:SetPoint("LEFT", control, "LEFT", SPEC_LABEL_WIDTH + SPEC_CONTROL_GAP, 0)
    iconFrame:EnableMouse(true)
    SafeRegisterForClicks(iconFrame, "LeftButtonUp")

    iconFrame.label = control:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    iconFrame.label:SetPoint("LEFT", control, "LEFT", 0, 0)
    iconFrame.label:SetPoint("RIGHT", iconFrame, "LEFT", -SPEC_CONTROL_GAP, 0)
    iconFrame.label:SetJustifyH("RIGHT")
    iconFrame.label:SetTextColor(1, 0.82, 0)

    iconFrame.border = iconFrame:CreateTexture(nil, "OVERLAY")
    iconFrame.border:SetAllPoints()
    iconFrame.border:SetTexture("Interface\\Common\\WhiteIconFrame")

    iconFrame.icon = iconFrame:CreateTexture(nil, "ARTWORK")
    iconFrame.icon:SetPoint("TOPLEFT", iconFrame, "TOPLEFT", 1, -1)
    iconFrame.icon:SetPoint("BOTTOMRIGHT", iconFrame, "BOTTOMRIGHT", -1, 1)

    iconFrame:SetScript("OnEnter", function(self)
        if GQ.Compare and GQ.Compare.ShowScoringWeightTooltip then
            GQ.Compare:ShowScoringWeightTooltip(self)
            return
        end
        if not GQ.Spec then
            return
        end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(GQ.Spec:GetSelectedSpecLabel(), 1, 1, 1)
        GameTooltip:Show()
    end)
    iconFrame:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    local nameHit = CreateFrame("Button", nil, control)
    nameHit.gqPadFilter = true
    nameHit:SetPoint("LEFT", control, "LEFT", 0, 0)
    nameHit:SetPoint("RIGHT", iconFrame, "LEFT", -SPEC_CONTROL_GAP, 0)
    nameHit:SetHeight(SPEC_CONTROL_HEIGHT)
    nameHit:SetScript("OnEnter", function(self)
        if GQ.Compare and GQ.Compare.ShowScoringWeightTooltip then
            GQ.Compare:ShowScoringWeightTooltip(self)
        end
    end)
    nameHit:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    nameHit:SetScript("OnClick", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log:ToggleSpecPicker(iconFrame)
        end
    end)
    iconFrame:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then
            local log = _G.GearQuest and _G.GearQuest.Log
            if log then
                log:ToggleSpecPicker(self)
            end
        end
    end)

    local arrowFrame = CreateFrame("Frame", nil, control)
    frame.tabSpecArrow = arrowFrame
    self:ApplySpecArrowStyle(arrowFrame, iconFrame)
    self:WireSpecArrow(arrowFrame)

    frame.tabSpecControl = control
    frame.tabSpecIcon = iconFrame
    return control
end

function GQ.Log:RepositionSpecButton(frame)
    if not frame then
        return
    end

    self:EnsureLogPages(frame)
    local logPage = frame.logPage
    if not logPage then
        return
    end

    self:EnsureSpecControl(frame)
    local control = frame.tabSpecControl
    if not control then
        return
    end

    if control:GetParent() ~= logPage then
        control:SetParent(logPage)
    end
    control:ClearAllPoints()
    if frame.detailBg then
        control:SetPoint("BOTTOMRIGHT", frame.detailBg, "TOPRIGHT", -2, 4)
    else
        control:SetPoint("TOPRIGHT", logPage, "TOPRIGHT", 0, 0)
    end
    if control.SetFrameLevel then
        control:SetFrameLevel(logPage:GetFrameLevel() + 8)
    end

    if frame.collapseAllBtn then
        if frame.collapseAllBtn:GetParent() ~= logPage then
            frame.collapseAllBtn:SetParent(logPage)
        end
        frame.collapseAllBtn:ClearAllPoints()
        -- Own row above the hunt tabs, flush with the list's left edge.
        frame.collapseAllBtn:SetPoint("TOPLEFT", logPage, "TOPLEFT", FILTER_TAB_LEFT, -2)
        frame.collapseAllBtn:SetFrameLevel(logPage:GetFrameLevel() + 12)
    end
    if frame.sourceFilterBtn and frame.collapseAllBtn then
        if frame.sourceFilterBtn:GetParent() ~= logPage then
            frame.sourceFilterBtn:SetParent(logPage)
        end
        frame.sourceFilterBtn:ClearAllPoints()
        frame.sourceFilterBtn:SetPoint("LEFT", frame.collapseAllBtn, "RIGHT", 4, 0)
        frame.sourceFilterBtn:SetFrameLevel(frame.collapseAllBtn:GetFrameLevel() or 1)
    end
    self:EnsureStatFilter(frame)
    self:PlacePlayStyleButton(frame)
end

function GQ.Log:LayoutListTopOpening()
    local frame = self.frame
    local list = frame and frame.listInset
    local top = list and list.TopEdge
    if not list or not top then
        return
    end

    if not list.gqTopLeft then
        list.gqTopLeft = list:CreateTexture(nil, "BORDER")
        list.gqTopRight = list:CreateTexture(nil, "BORDER")
    end
    local leftTex = list.gqTopLeft
    local rightTex = list.gqTopRight

    local function copyEdge(from, to)
        local path = from.GetTexture and from:GetTexture()
        if path then
            to:SetTexture(path)
        end
        if from.GetTexCoord and to.SetTexCoord then
            local u1, v1, u2, v2, u3, v3, u4, v4 = from:GetTexCoord()
            if u3 then
                to:SetTexCoord(u1, v1, u2, v2, u3, v3, u4, v4)
            elseif u2 then
                to:SetTexCoord(u1, v1, u2, v2)
            end
        end
        if from.GetVertexColor and to.SetVertexColor then
            local r, g, b, a = from:GetVertexColor()
            if r then
                to:SetVertexColor(r, g, b, a or 1)
            end
        end
        if from.GetDrawLayer and to.SetDrawLayer then
            local layer, sub = from:GetDrawLayer()
            if layer then
                to:SetDrawLayer(layer, sub)
            end
        end
    end

    local function restore()
        top:Show()
        leftTex:Hide()
        rightTex:Hide()
    end

    local page = self.GetPageTab and self:GetPageTab()
    local which = self.GetListTab and self:GetListTab()
    local tab = which == "completed" and frame.tabCompleted
        or which == "removed" and frame.tabRemoved
        or which == "tracked" and frame.tabTracked
        or frame.tabActive
    if page ~= "log" or not tab or not tab:IsShown() or not list:IsShown() then
        restore()
        return
    end

    local listLeft, listRight = list:GetLeft(), list:GetRight()
    local tabLeft, tabRight = tab:GetLeft(), tab:GetRight()
    if not listLeft or not listRight or not tabLeft or not tabRight then
        if C_Timer and C_Timer.After and not self.gqTopOpeningQueued then
            self.gqTopOpeningQueued = true
            C_Timer.After(0, function()
                self.gqTopOpeningQueued = nil
                if self.LayoutListTopOpening then
                    self:LayoutListTopOpening()
                end
            end)
        end
        return
    end

    copyEdge(top, leftTex)
    copyEdge(top, rightTex)
    top:Hide()

    local height = top:GetHeight()
    if not height or height < 1 then
        height = 16
    end
    local corner = height
    local leftW = (tabLeft - listLeft) - corner
    local rightW = (listRight - tabRight) - corner

    leftTex:ClearAllPoints()
    leftTex:SetPoint("TOPLEFT", list, "TOPLEFT", corner, 0)
    leftTex:SetHeight(height)
    if leftW > 1 then
        leftTex:SetWidth(leftW)
        leftTex:Show()
    else
        leftTex:Hide()
    end

    rightTex:ClearAllPoints()
    rightTex:SetPoint("TOPRIGHT", list, "TOPRIGHT", -corner, 0)
    rightTex:SetHeight(height)
    if rightW > 1 then
        rightTex:SetWidth(rightW)
        rightTex:Show()
    else
        rightTex:Hide()
    end
end

function GQ.Log:UpdateTabVisuals()
    if not self.frame or not self.frame.tabActive then
        return
    end

    local tab = self:GetListTab()
    StyleGoldTab(self.frame.tabActive, tab == "active")
    StyleGoldTab(self.frame.tabCompleted, tab == "completed")
    if self.frame.tabRemoved then
        StyleGoldTab(self.frame.tabRemoved, tab == "removed")
    end
    if self.frame.tabTracked then
        StyleGoldTab(self.frame.tabTracked, tab == "tracked")
    end
    local listLevel = (self.frame.listInset and self.frame.listInset:GetFrameLevel()) or (self.frame:GetFrameLevel() + 2)
    self.frame.tabActive:SetFrameLevel(tab == "active" and (listLevel + 8) or math.max(1, listLevel - 1))
    self.frame.tabCompleted:SetFrameLevel(tab == "completed" and (listLevel + 8) or math.max(1, listLevel - 1))
    if self.frame.tabRemoved then
        self.frame.tabRemoved:SetFrameLevel(tab == "removed" and (listLevel + 8) or math.max(1, listLevel - 1))
    end
    if self.frame.tabTracked then
        self.frame.tabTracked:SetFrameLevel(tab == "tracked" and (listLevel + 8) or math.max(1, listLevel - 1))
    end
    self:LayoutListTopOpening()
    self:UpdatePageTabVisuals()
    self:UpdateSpecButton()
end

function GQ.Log:UpdatePageTabVisuals()
    if not self.frame or not self.frame.tabLog then
        return
    end

    local page = self:GetPageTab()
    self:LayoutSideTabs(self.frame)
    if self.frame.tabBar then
        if page == "log" then
            self.frame.tabBar:Show()
        else
            self.frame.tabBar:Hide()
        end
    end
end

function GQ.Log:UpdateSpecButton()
    if not self.frame then
        return
    end

    self:EnsureSpecControl(self.frame)
    local control = self.frame.tabSpecControl
    if not control then
        return
    end

    if GQ.Spec and GQ.Spec.HasSpecs and GQ.Spec:HasSpecs() then
        control:Show()
        local classFile = GQ:GetEffectiveClass()
        local specId = GQ.Spec:GetDisplaySpec(classFile)
        if self.frame.tabSpecIcon and self.frame.tabSpecIcon.icon then
            self.frame.tabSpecIcon.icon:SetTexture(GQ.Spec:GetSpecIcon(specId, classFile))
        end
        if self.frame.tabSpecIcon and self.frame.tabSpecIcon.label then
            self.frame.tabSpecIcon.label:SetText(GQ.Spec:GetSpecLabel(specId, classFile) or "")
        end
    else
        control:Hide()
    end
    self:RepositionSpecButton(self.frame)
end

function GQ.Log:UpdateContextStatus()
    if not self.frame or not self.frame.contextStatus then
        return
    end

    local text
    if self:GetPageTab() == "settings" then
        text = L["Settings"]
    elseif GQ.IsPreviewEnabled and GQ:IsPreviewEnabled() then
        local level = GQ:GetEffectiveLevel() or UnitLevel("player") or 1
        local spec = (GQ.Spec and GQ.Spec.GetSelectedSpecLabel and GQ.Spec:GetSelectedSpecLabel()) or L["Specialization"]
        local classFile = GQ:GetEffectiveClass()
        local className = classFile
        if GQ.Preview and GQ.Preview.FormatClassName then
            className = GQ.Preview:FormatClassName(classFile)
        elseif classFile then
            className = classFile:sub(1, 1) .. classFile:sub(2):lower()
        end
        local faction = (GQ.GetEffectiveFaction and GQ:GetEffectiveFaction())
            or UnitFactionGroup("player")
            or "Alliance"
        text = string.format(
            L["|cffe6bf47Simulation mode:|r Level %d %s %s of the %s Faction."],
            level,
            spec,
            className,
            faction
        )
    else
        local spec = (GQ.Spec and GQ.Spec.GetSelectedSpecLabel and GQ.Spec:GetSelectedSpecLabel()) or L["your spec"]
        text = string.format(L["Viewing upgrades for your current level, class and faction — %s."], spec)
    end

    self.frame.contextStatus:SetText(text)
    self:LayoutContextHeading()
    self:UpdateGearScoreBar()
end

function GQ.Log:GearScoreBarShown()
    if not self.frame or self:GetPageTab() ~= "log" then
        return false
    end
    if GQ.IsPreviewEnabled and GQ:IsPreviewEnabled() then
        return false
    end
    local settings = GearQuestForeverDB and GearQuestForeverDB.settings
    if settings and settings.showGearScoreBar == false then
        return false
    end
    return true
end

function GQ.Log:GearScoreFillColor(score)
    local quality = 2
    if score > 75 then
        quality = 5
    elseif score > 50 then
        quality = 4
    elseif score > 25 then
        quality = 3
    end
    local row = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    if row then
        return row.r, row.g, row.b
    end
    if quality == 5 then
        return 1, 0.5, 0
    end
    if quality == 4 then
        return 0.64, 0.21, 0.93
    end
    if quality == 3 then
        return 0, 0.44, 0.87
    end
    return 0.12, 1, 0
end

function GQ.Log:GearScoreBarWords(score)
    local n = math.floor((score or 0) + 0.5)
    if n > 100 then
        n = 100
    elseif n < 0 then
        n = 0
    end
    local word = L["Below average"]
    if n >= 76 then
        word = L["Legend"]
    elseif n >= 51 then
        word = L["Great"]
    elseif n >= 26 then
        word = L["Fair"]
    end
    return n, word
end

function GQ.Log:EnsureGearScoreBar(frame)
    if frame.gearScoreBar then
        return frame.gearScoreBar
    end
    local shell = CreateFrame("Frame", nil, frame.contextStatusBar, "BackdropTemplate")
    shell:SetHeight(16)
    shell:SetPoint("BOTTOMLEFT", frame.contextStatusBar, "BOTTOMLEFT", 36, 2)
    shell:SetPoint("BOTTOMRIGHT", frame.contextStatusBar, "BOTTOMRIGHT", -36, 2)
    local title = shell:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("BOTTOM", shell, "TOP", 0, 5)
    title:SetTextColor(1, 1, 1)
    shell.title = title
    shell:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = METAL_EDGE,
        tile = true,
        tileSize = 16,
        edgeSize = 10,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    shell:SetBackdropColor(0.04, 0.03, 0.02, 0.95)
    shell:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 1)
    shell:EnableMouse(true)
    shell:SetScript("OnEnter", function(self)
        local shown, word = GQ.Log:GearScoreBarWords(self.score)
        local r, g, b = GQ.Log:GearScoreFillColor(shown)
        local hex = string.format("%02x%02x%02x", (r or 1) * 255, (g or 1) * 255, (b or 1) * 255)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L["GearQuest Score"], 1, 0.82, 0)
        GameTooltip:AddLine(string.format(L["%d / 100 · |cff%s%s|r"], shown, hex, word), 1, 1, 1)
        GameTooltip:AddLine(L["The average GearQuest index of the gear you are wearing."], 0.9, 0.9, 0.9, true)
        local worn = self.rows
        if worn and #worn > 0 then
            GameTooltip:AddLine(" ")
            for i = 1, #worn do
                local row = worn[i]
                local n = math.floor((row.index or 0) + 0.5)
                local scoreText = string.format("|cffffffff%d|r", n)
                if row.empty or not row.name then
                    GameTooltip:AddLine(string.format(L["|cffffd100%s|r  |cff999999Empty|r  %s |cff999999(empty slot)|r"], row.slot or "", scoreText))
                else
                    local qr, qg, qb = GetListItemQualityColor(row.itemId)
                    local qhex = string.format("%02x%02x%02x", math.floor((qr or 1) * 255 + 0.5), math.floor((qg or 1) * 255 + 0.5), math.floor((qb or 1) * 255 + 0.5))
                    GameTooltip:AddLine(string.format("|cffffd100%s|r  |cff%s%s|r  %s", row.slot or "", qhex, row.name, scoreText))
                end
            end
        end
        GameTooltip:Show()
    end)
    shell:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    local status = CreateFrame("StatusBar", nil, shell)
    status:SetPoint("TOPLEFT", shell, "TOPLEFT", 4, -4)
    status:SetPoint("BOTTOMRIGHT", shell, "BOTTOMRIGHT", -4, 4)
    status:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    status:SetMinMaxValues(0, 100)
    status:SetValue(0)
    shell.status = status

    local divs = {}
    for i = 1, 3 do
        local div = status:CreateTexture(nil, "OVERLAY")
        div:SetWidth(3)
        div:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
        divs[i] = div
    end
    shell.divs = divs
    status:SetScript("OnSizeChanged", function(self, width)
        width = width or self:GetWidth() or 0
        for i = 1, 3 do
            local div = divs[i]
            div:ClearAllPoints()
            div:SetPoint("TOP", self, "TOPLEFT", width * i / 4, 0)
            div:SetPoint("BOTTOM", self, "BOTTOMLEFT", width * i / 4, 0)
        end
    end)

    shell:Hide()
    frame.gearScoreBar = shell
    return shell
end

function GQ.Log:UpdateGearScoreBar()
    local frame = self.frame
    if not frame or not frame.contextStatusBar then
        return
    end
    local shell = self:EnsureGearScoreBar(frame)
    if not self:GearScoreBarShown() then
        shell:Hide()
        if frame.contextStatus then
            frame.contextStatus:Show()
        end
        return
    end
    local score = 0
    local rows
    if GQ.Data and GQ.Data.GearScoreWornRows then
        rows = GQ.Data:GearScoreWornRows()
        local sum, count = 0, #rows
        for i = 1, count do
            local index = rows[i].index or 0
            if index < 0 then
                index = 0
            end
            sum = sum + index
        end
        if count > 0 then
            score = sum / count
        end
        if score < 0 then
            score = 0
        elseif score > 100 then
            score = 100
        end
        for i = 1, count do
            rows[i].order = i
        end
        table.sort(rows, function(a, b)
            local ai = a.index or 0
            local bi = b.index or 0
            if ai ~= bi then
                return ai > bi
            end
            return (a.order or 0) < (b.order or 0)
        end)
    elseif GQ.Data and GQ.Data.GearScoreBarAverage then
        score = GQ.Data:GearScoreBarAverage() or 0
    end
    shell.rows = rows
    shell.score = score
    local n, word = self:GearScoreBarWords(score)
    local r, g, b = self:GearScoreFillColor(n)
    local hex = string.format(
        "%02x%02x%02x",
        math.floor((r or 1) * 255 + 0.5),
        math.floor((g or 1) * 255 + 0.5),
        math.floor((b or 1) * 255 + 0.5)
    )
    if shell.title then
        shell.title:SetText(string.format(L["Your GearQuest Index Score is |cff%s%d %s|r"], hex, n, word))
    end
    shell.status:SetStatusBarColor(r, g, b)
    shell.status:SetValue(score)
    shell:Show()
    if frame.contextStatus then
        frame.contextStatus:Hide()
    end
    local owner = GameTooltip.GetOwner and GameTooltip:GetOwner()
    if owner == shell then
        shell:GetScript("OnEnter")(shell)
    end
end

function GQ.Log:LayoutContextHeading()
    local frame = self.frame
    local fs = frame and frame.contextStatus
    if not fs then
        return
    end
    local simulated = GQ.IsPreviewEnabled and GQ:IsPreviewEnabled() and self:GetPageTab() ~= "settings"
    fs:ClearAllPoints()
    fs:SetJustifyH("CENTER")
    fs:SetJustifyV("MIDDLE")
    if self:GetPageTab() == "settings" then
        local mid = (CONTEXT_BAND_TOP - TAB_TOP_OFFSET) / 2
        fs:SetPoint("CENTER", frame, "TOP", 0, mid)
    elseif simulated then
        local bar = frame.contextStatusBar
        fs:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, -1)
        fs:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, -1)
        fs:SetHeight(18)
    else
        local bar = frame.contextStatusBar
        fs:SetPoint("LEFT", bar, "LEFT", 0, 0)
        fs:SetPoint("RIGHT", bar, "RIGHT", 0, 0)
        fs:SetPoint("TOP", bar, "TOP", 0, 0)
        fs:SetPoint("BOTTOM", bar, "BOTTOM", 0, 0)
    end
    local offBtn = frame.simHeaderOffBtn
    if offBtn then
        if simulated then
            offBtn:ClearAllPoints()
            offBtn:SetPoint("TOP", fs, "BOTTOM", 0, -1)
            offBtn:Show()
        else
            offBtn:Hide()
        end
    end
end

function GQ.Log:EnsureContextStatus(frame)
    if not frame.contextStatusBar then
        frame.contextStatusBar = CreateFrame("Frame", nil, frame)
        frame.contextStatusBar:SetHeight(CONTEXT_BAND_HEIGHT)
    end
    frame.contextStatusBar:ClearAllPoints()
    frame.contextStatusBar:SetPoint("TOPLEFT", frame, "TOPLEFT", 58, CONTEXT_BAND_TOP)
    frame.contextStatusBar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -36, CONTEXT_BAND_TOP)
    frame.contextStatusBar:Show()

    if not frame.contextStatus then
        frame.contextStatus = CreateFontStringWithFallback(frame.contextStatusBar, {
            "GameFontNormalLarge",
            "GameFontHighlight",
            "QuestFont",
        })
        frame.contextStatus:SetJustifyH("CENTER")
        frame.contextStatus:SetJustifyV("MIDDLE")
        frame.contextStatus:SetTextColor(1, 0.97, 0.88, 1)
        frame.contextStatus:SetAlpha(1)
        if frame.contextStatus.SetShadowColor then
            frame.contextStatus:SetShadowColor(0, 0, 0, 1)
        end
        if frame.contextStatus.SetShadowOffset then
            frame.contextStatus:SetShadowOffset(1, -1)
        end
    end
    frame.contextStatus:ClearAllPoints()
    frame.contextStatus:SetPoint("LEFT", frame.contextStatusBar, "LEFT", 0, 0)
    frame.contextStatus:SetPoint("RIGHT", frame.contextStatusBar, "RIGHT", 0, 0)
    frame.contextStatus:SetPoint("TOP", frame.contextStatusBar, "TOP", 0, 0)
    frame.contextStatus:SetPoint("BOTTOM", frame.contextStatusBar, "BOTTOM", 0, 0)
    frame.contextStatus:Show()
    if not frame.simHeaderOffBtn then
        local offBtn = CreateFrame("Button", "GearQuestSimHeaderOffButton", frame.contextStatusBar, "UIPanelButtonTemplate")
        offBtn:SetSize(168, 22)
        offBtn:SetText(L["Turn off simulation"])
        GQ:FitButton(offBtn, 168, 280)
        offBtn:SetScript("OnClick", function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log and GQ.IsPreviewEnabled and GQ:IsPreviewEnabled() then
                log:ResetSimulator()
            end
        end)
        offBtn:Hide()
        frame.simHeaderOffBtn = offBtn
    end
    self:UpdateContextStatus()
end

function GQ.Log:UpdateFooterButtons()
    if not self.frame then
        return
    end

    local track = self.frame.trackBtn
    local mapBtn = self.frame.mapBtn
    if self.frame.untrackBtn then
        self.frame.untrackBtn:Hide()
    end

    if self.frame.exitBtn then
        self.frame.exitBtn:Show()
    end

    if self:GetPageTab() ~= "log" and self:GetPageTab() ~= "lookup" then
        if track then
            track:Hide()
        end
        if mapBtn then
            mapBtn:Hide()
        end
        if self.frame.removeBtn then
            self.frame.removeBtn:Hide()
        end
        if self.frame.restoreBtn then
            self.frame.restoreBtn:Hide()
        end
        self:UpdateOrderButton()
        self:StartTrackIntro(track)
        return
    end

    local onLookup = self:GetPageTab() == "lookup"
    local tab = onLookup and "active" or self:GetListTab()
    local lookupEntry = onLookup and self.lookupEntry or nil
    local selectedId = lookupEntry and lookupEntry.id or (not onLookup and self.selectedHuntId or nil)
    local status = selectedId and GetHuntStatus(selectedId) or nil
    local isTracked = status == "tracked"

    if track then
        track:Show()
        if tab == "completed" then
            track:SetText(L["Remove"])
            track:SetEnabled(selectedId ~= nil)
        elseif isTracked then
            track:SetText(L["Untrack"])
            track:SetEnabled(selectedId ~= nil)
        else
            track:SetText(L["Track"])
            track:SetEnabled(selectedId ~= nil)
        end
    end
    local onRemovedTab = tab == "removed"
    if mapBtn then
        if onRemovedTab then
            mapBtn:Hide()
        else
            mapBtn:Show()
            local entry = onLookup and lookupEntry or self.selectedEntry
            if not entry and selectedId and GQ.Data and GQ.Data.GetEntryById then
                entry = GQ.Data:GetEntryById(selectedId)
            end
            local hasSpot = entry and GQ.Map and GQ.Map.HasSpot and GQ.Map:HasSpot(entry)
            mapBtn:SetEnabled(hasSpot and true or false)
            mapBtn.missingCoords = entry and not hasSpot and true or false
        end
    end
    if track and onRemovedTab then
        track:Hide()
    end
    if self.frame.removeBtn then
        if tab == "active" and selectedId and self:GetPageTab() ~= "lookup" then
            self.frame.removeBtn:Show()
            self.frame.removeBtn:SetEnabled(true)
        else
            self.frame.removeBtn:Hide()
        end
    end
    if self.frame.restoreBtn then
        if onRemovedTab and selectedId then
            self.frame.restoreBtn:Show()
            self.frame.restoreBtn:SetEnabled(true)
        else
            self.frame.restoreBtn:Hide()
        end
    end
    self:UpdateOrderButton()
    self:StartTrackIntro(track)
end

function GQ.Log:AddCraftingOrder(entry)
    if GQ.Orders and GQ.Orders.Add then
        return GQ.Orders:Add(entry)
    end
end

function GQ.Log:CraftingOrderIndex(entry)
    if not entry or not entry.itemId or not GQ.Orders or not GQ.Orders.Find then
        return nil
    end
    local _, index = GQ.Orders:Find(entry.itemId, GQ.Orders:PlayerName())
    return index
end

function GQ.Log:ToggleCraftingOrder(entry)
    local index = self:CraftingOrderIndex(entry)
    if index and GQ.Orders and GQ.Orders.RemoveAt then
        GQ.Orders:RemoveAt(index)
        if GQ.Chat then
            GQ:Chat("|cff00ccffGearQuest|r", L["Removed from your crafting orders."])
        end
        return
    end
    self:AddCraftingOrder(entry)
end

function GQ.Log:EntryForCraftingOrder(itemId, entryId)
    local data = GQ.Data
    if not data or not itemId then
        return nil
    end
    if entryId and data.GetEntryById then
        local stored = data:GetEntryById(entryId)
        if stored and stored.itemId == itemId and data.EntryMatchesPlayer and data:EntryMatchesPlayer(stored) then
            return stored
        end
    end
    local rows = data.GetEntriesByItemId and data:GetEntriesByItemId(itemId) or {}
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    local faction = GQ.GetEffectiveFaction and GQ:GetEffectiveFaction()
    local level = (GQ.GetEffectiveLevel and GQ:GetEffectiveLevel()) or 1
    local best, bestScore
    local near, nearDist, nearScore
    for i = 1, #rows do
        local entry = rows[i]
        local skip = false
        if entry.classes and classFile and not entry.classes[classFile] then
            skip = true
        elseif entry.factions and faction and not entry.factions[faction] then
            skip = true
        elseif GQ.Equip and GQ.Equip.EntryMatchesSpec and not GQ.Equip:EntryMatchesSpec(entry) then
            skip = true
        end
        if not skip and data.EntryMatchesPlayer and data:EntryMatchesPlayer(entry) then
            local score = entry.pipelineScore or 0
            if not best or score > bestScore then
                best = entry
                bestScore = score
            end
        elseif not skip then
            local minL = entry.minLevel or 1
            local maxL = entry.maxLevel or minL
            local dist = 0
            if level < minL then
                dist = minL - level
            elseif level > maxL then
                dist = level - maxL
            end
            local score = entry.pipelineScore or 0
            if not near or dist < nearDist or (dist == nearDist and score > nearScore) then
                near = entry
                nearDist = dist
                nearScore = score
            end
        end
    end
    if best then
        return best
    end
    if near then
        return near
    end
    if entryId and data.GetEntryById then
        local stored = data:GetEntryById(entryId)
        if stored and stored.itemId == itemId then
            return stored
        end
    end
    return nil
end

function GQ.Log:OpenCraftingOrder(itemId, entryId)
    local entry = self:EntryForCraftingOrder(itemId, entryId)
    if not entry then
        if GQ.Chat then
            GQ:Chat("|cff00ccffGearQuest|r", L["This hunt is not on the list for the class you are viewing."])
        end
        return
    end
    if self.frame and not self.frame:IsShown() then
        self:Show()
    end
    self:SelectHunt(entry.id, true, entry)
    if self.selectedHuntId ~= entry.id then
        self.selectedHuntId = entry.id
        self.selectedEntry = entry
        if self:GetPageTab() ~= "log" then
            GearQuestForeverDB.ui = GearQuestForeverDB.ui or {}
            GearQuestForeverDB.ui.pageTab = "log"
            if self.ApplyPageTab then
                self:ApplyPageTab()
            end
        end
        self:ApplyEntryDetail(entry)
        self:UpdateFooterButtons()
    end
end

function GQ.Log:UpdateOrderButton()
    local frame = self.frame
    if not frame or not frame.detailChild then
        return
    end
    if not frame.orderBtn then
        local btn = CreateFrame("Button", "GearQuestAddOrderButton", frame.detailChild, "UIPanelButtonTemplate")
        btn:SetHeight(22)
        btn:SetText(L["Add order"])
        btn:SetScript("OnClick", function()
            local log = GQ.Log
            local page = log:GetPageTab()
            local entry = page == "lookup" and log.lookupEntry or log.selectedEntry
            if not entry and log.DetailEntry then
                entry = log:DetailEntry()
            end
            log:ToggleCraftingOrder(entry)
        end)
        btn:SetScript("OnEnter", function(self)
            local log = GQ.Log
            local page = log:GetPageTab()
            local entry = page == "lookup" and log.lookupEntry or log.selectedEntry
            if not entry and log.DetailEntry then
                entry = log:DetailEntry()
            end
            local ordered = log:CraftingOrderIndex(entry) and true or false
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if ordered then
                GameTooltip:SetText(L["Remove order"], 1, 1, 1)
                GameTooltip:AddLine(L["Takes this craft off your orders."], 1, 0.82, 0, true)
            else
                GameTooltip:SetText(L["Add order"], 1, 1, 1)
                GameTooltip:AddLine(L["Saves this craft for any character on the account. Alt-click a crafted hunt does the same."], 1, 0.82, 0, true)
            end
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        frame.orderBtn = btn
    end
    local page = self:GetPageTab()
    local entry
    if page == "lookup" then
        entry = self.lookupEntry
    elseif page == "log" then
        entry = self.selectedEntry
        if not entry and self.DetailEntry then
            entry = self:DetailEntry()
        end
    end
    local prof = entry and self.CraftedProfession and self:CraftedProfession(entry)
    local show = prof and true or false
    local btn = frame.orderBtn
    local box = frame.detailRankBox
    if show then
        btn:SetParent(frame.detailChild)
        btn:ClearAllPoints()
        local ordered = self:CraftingOrderIndex(entry) and true or false
        btn:SetText(ordered and L["Remove order"] or L["Add order"])
        local label = btn:GetFontString()
        local width = (label and label:GetStringWidth() or 70) + 24
        if width < 88 then
            width = 88
        end
        if width > 200 then
            width = 200
        end
        btn:SetWidth(width)
        if box and box:IsShown() then
            local boxH = box:GetHeight() or 22
            if boxH < 20 then
                boxH = 20
            end
            btn:SetHeight(boxH)
            btn:SetPoint("TOPLEFT", box, "TOPRIGHT", 8, 0)
        else
            btn:SetHeight(22)
            btn:SetPoint("TOPLEFT", frame.detailChild, "TOPLEFT", 8, -8)
        end
        btn:SetFrameLevel((frame.detailChild:GetFrameLevel() or 1) + 8)
        btn:Show()
        local note = frame.detailRankClosed
        if note and note:IsShown() then
            local used = btn:GetWidth() + 24
            if box and box:IsShown() then
                used = used + (box:GetWidth() or 0)
            end
            local noteW = (frame.detailChild:GetWidth() or 0) - used
            if noteW < 40 then
                noteW = 40
            end
            note:SetWidth(noteW)
            note:ClearAllPoints()
            note:SetPoint("TOPLEFT", btn, "TOPRIGHT", 8, 0)
            note:SetPoint("RIGHT", frame.detailChild, "RIGHT", -8, 0)
            if box and box:IsShown() and frame.detailTitle then
                local noteH = note:GetStringHeight() or 0
                local boxH = box:GetHeight() or 0
                if noteH > boxH + 1 then
                    frame.detailTitle:ClearAllPoints()
                    frame.detailTitle:SetPoint("TOPLEFT", box, "BOTTOMLEFT", self:DetailTitleIconPad(entry), -(8 + noteH - boxH))
                    frame.detailTitle:SetPoint("RIGHT", frame.detailChild, "RIGHT", -8, 0)
                    self:PlaceDetailTitleIcon(entry)
                end
            end
        end
        if not (box and box:IsShown()) and frame.detailTitle then
            frame.detailTitle:ClearAllPoints()
            frame.detailTitle:SetPoint("TOPLEFT", btn, "BOTTOMLEFT", self:DetailTitleIconPad(entry), -8)
            frame.detailTitle:SetPoint("RIGHT", frame.detailChild, "RIGHT", -8, 0)
            self:PlaceDetailTitleIcon(entry)
        end
    else
        btn:Hide()
    end
    if frame.detailScroll and frame._orderBand ~= DETAIL_BUTTON_BAND then
        frame._orderBand = DETAIL_BUTTON_BAND
        LayoutColumnScroll(frame.detailScroll, frame.detailBg, DETAIL_BUTTON_BAND)
    end
end

function GQ.Log:EnsurePageBar(frame)
    if not frame.pageBar then
        local pageBar = CreateFrame("Frame", nil, frame)
        pageBar:SetHeight(math.max(TAB_HEIGHT, SPEC_CONTROL_HEIGHT))
        frame.pageBar = pageBar
    end
    if frame.pageBar.tabGroup then
        frame.pageBar.tabGroup:Hide()
    end
    return frame.pageBar
end

local function SideTabStride()
    return SIDE_TAB_HEIGHT + SIDE_TAB_GAP
end

local function SideTabRailHeight()
    -- Log, Orders, Lookup, Simulator, Settings. The guide highlights each
    -- handle by the button itself, so this order does not move those marks.
    return (SIDE_TAB_HEIGHT * 5) + (SIDE_TAB_GAP * 4)
end

function GQ.Log:EnsureSideTabs(frame)
    if not frame.sideTabRail then
        frame.sideTabRail = CreateFrame("Frame", nil, frame)
        frame.sideTabRail:SetSize(SIDE_TAB_WIDTH, SideTabRailHeight())
    end
    local rail = frame.sideTabRail

    if not frame.tabLog then
        frame.tabLog = CreateHandleTab(rail, "GearQuestPageTabLog", L["GearQuest Log"], HANDLE_ART.log)
        frame.tabLog:SetScript("OnClick", function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log then
                log:SetPageTab("log")
            end
        end)
    else
        frame.tabLog:SetParent(rail)
        frame.tabLog.gqLabel = frame.tabLog.gqLabel or L["GearQuest Log"]
        frame.tabLog.gqIconPath = HANDLE_ART.log
        frame.tabLog:SetSize(SIDE_TAB_WIDTH, SIDE_TAB_HEIGHT)
        if not frame.tabLog:GetScript("OnClick") then
            frame.tabLog:SetScript("OnClick", function()
                local log = _G.GearQuest and _G.GearQuest.Log
                if log then
                    log:SetPageTab("log")
                end
            end)
        end
    end


    if not frame.tabLookup then
        frame.tabLookup = CreateHandleTab(rail, "GearQuestPageTabLookup", L["Lookup"], HANDLE_ART.lookup)
        frame.tabLookup:SetScript("OnClick", function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log then
                log:SetPageTab("lookup")
            end
        end)
    else
        frame.tabLookup:SetParent(rail)
        frame.tabLookup.gqLabel = frame.tabLookup.gqLabel or L["Lookup"]
        frame.tabLookup.gqIconPath = HANDLE_ART.lookup
        frame.tabLookup:SetSize(SIDE_TAB_WIDTH, SIDE_TAB_HEIGHT)
        if not frame.tabLookup:GetScript("OnClick") then
            frame.tabLookup:SetScript("OnClick", function()
                local log = _G.GearQuest and _G.GearQuest.Log
                if log then
                    log:SetPageTab("lookup")
                end
            end)
        end
    end

    if not frame.tabSimulator then
        frame.tabSimulator = CreateHandleTab(rail, "GearQuestPageTabSimulator", L["Simulator"], HANDLE_ART.simulator)
        frame.tabSimulator:SetScript("OnClick", function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log then
                log:SetPageTab("simulator")
            end
        end)
    else
        frame.tabSimulator:SetParent(rail)
        frame.tabSimulator.gqLabel = frame.tabSimulator.gqLabel or L["Simulator"]
        frame.tabSimulator.gqIconPath = HANDLE_ART.simulator
        frame.tabSimulator:SetSize(SIDE_TAB_WIDTH, SIDE_TAB_HEIGHT)
        if not frame.tabSimulator:GetScript("OnClick") then
            frame.tabSimulator:SetScript("OnClick", function()
                local log = _G.GearQuest and _G.GearQuest.Log
                if log then
                    log:SetPageTab("simulator")
                end
            end)
        end
    end

    if not frame.tabSettings then
        frame.tabSettings = CreateHandleTab(rail, "GearQuestPageTabSettings", L["Settings"], HANDLE_ART.settings)
        frame.tabSettings:SetScript("OnClick", function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log then
                log:SetPageTab("settings")
            end
        end)
    else
        frame.tabSettings:SetParent(rail)
        frame.tabSettings.gqLabel = frame.tabSettings.gqLabel or L["Settings"]
        frame.tabSettings.gqIconPath = HANDLE_ART.settings
        frame.tabSettings:SetSize(SIDE_TAB_WIDTH, SIDE_TAB_HEIGHT)
        if not frame.tabSettings:GetScript("OnClick") then
            frame.tabSettings:SetScript("OnClick", function()
                local log = _G.GearQuest and _G.GearQuest.Log
                if log then
                    log:SetPageTab("settings")
                end
            end)
        end
    end

    if not frame.tabOrders then
        frame.tabOrders = CreateHandleTab(rail, "GearQuestPageTabOrders", L["Orders"], HANDLE_ART.orders)
        frame.tabOrders:SetScript("OnClick", function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log then
                log:SetPageTab("orders")
            end
        end)
    else
        frame.tabOrders:SetParent(rail)
        frame.tabOrders.gqLabel = frame.tabOrders.gqLabel or L["Orders"]
        frame.tabOrders.gqIconPath = HANDLE_ART.orders
        frame.tabOrders:SetSize(SIDE_TAB_WIDTH, SIDE_TAB_HEIGHT)
        if not frame.tabOrders:GetScript("OnClick") then
            frame.tabOrders:SetScript("OnClick", function()
                local log = _G.GearQuest and _G.GearQuest.Log
                if log then
                    log:SetPageTab("orders")
                end
            end)
        end
    end

    return rail
end

function GQ.Log:LayoutSideTabs(frame)
    if not frame then
        return
    end

    local rail = self:EnsureSideTabs(frame)
    if rail:GetParent() ~= UIParent then
        rail:SetParent(UIParent)
    end
    if rail.SetFrameStrata then
        rail:SetFrameStrata(LOG_FRAME_STRATA)
    end

    local frameLevel = frame:GetFrameLevel() or LOG_FRAME_LEVEL
    local railLevel = frameLevel + 5
    local frontLevel = frameLevel + 12
    local backLevel = frameLevel + 6
    rail:SetFrameLevel(railLevel)
    rail:ClearAllPoints()
    rail:SetPoint("TOPLEFT", frame, "TOPRIGHT", -SIDE_TAB_OVERLAP, SIDE_TAB_TOP)
    rail:SetSize(SIDE_TAB_WIDTH, SideTabRailHeight())
    if frame:IsShown() then
        rail:Show()
    else
        rail:Hide()
    end

    if not frame.gqRailHideWired then
        frame.gqRailHideWired = true
        local prevHide = frame:GetScript("OnHide")
        frame:SetScript("OnHide", function(self, ...)
            if self.sideTabRail then
                self.sideTabRail:Hide()
            end
            if GQ.Log and GQ.Log.weaponMenu then
                GQ.Log.weaponMenu:Hide()
            end
            if GQ.Log and GQ.Log.armorMenu then
                GQ.Log.armorMenu:Hide()
            end
            if prevHide then
                prevHide(self, ...)
            end
        end)
    end

    local page = self:GetPageTab()
    frame.tabLog:ClearAllPoints()
    frame.tabLog:SetPoint("TOPLEFT", rail, "TOPLEFT", 0, 0)
    if frame.tabOrders then
        frame.tabOrders:ClearAllPoints()
        frame.tabOrders:SetPoint("TOPLEFT", rail, "TOPLEFT", 0, -SideTabStride())
        frame.tabOrders:Show()
    end
    frame.tabLookup:ClearAllPoints()
    frame.tabLookup:SetPoint("TOPLEFT", rail, "TOPLEFT", 0, -(SideTabStride() * 2))
    frame.tabSimulator:ClearAllPoints()
    frame.tabSimulator:SetPoint("TOPLEFT", rail, "TOPLEFT", 0, -(SideTabStride() * 3))
    frame.tabSettings:ClearAllPoints()
    frame.tabSettings:SetPoint("TOPLEFT", rail, "TOPLEFT", 0, -(SideTabStride() * 4))
    frame.tabLog:Show()
    frame.tabLookup:Show()
    frame.tabSimulator:Show()
    frame.tabSettings:Show()
    frame.tabLog:SetFrameLevel(page == "log" and frontLevel or backLevel)
    frame.tabLookup:SetFrameLevel(page == "lookup" and frontLevel or backLevel)
    frame.tabSimulator:SetFrameLevel(page == "simulator" and frontLevel or backLevel)
    frame.tabSettings:SetFrameLevel(page == "settings" and frontLevel or backLevel)
    if frame.tabOrders then
        frame.tabOrders:SetFrameLevel(page == "orders" and frontLevel or backLevel)
    end
    StyleHandleTab(frame.tabLog, page == "log")
    StyleHandleTab(frame.tabLookup, page == "lookup")
    StyleHandleTab(frame.tabSimulator, page == "simulator")
    StyleHandleTab(frame.tabSettings, page == "settings")
    if frame.tabOrders then
        StyleHandleTab(frame.tabOrders, page == "orders")
    end
end

function GQ.Log:EnsureLogPages(frame)
    if not frame.logPage then
        frame.logPage = CreateFrame("Frame", nil, frame)
    end
    if not frame.simPage then
        frame.simPage = CreateFrame("Frame", nil, frame)
    end
    if not frame.settingsPage then
        frame.settingsPage = CreateFrame("Frame", nil, frame)
    end
    if not frame.lookupPage then
        frame.lookupPage = CreateFrame("Frame", nil, frame)
    end
    return frame.logPage, frame.simPage
end

function GQ.Log:LayoutMainWindow(frame)
    if not frame then
        return
    end

    local pageBar = self:EnsurePageBar(frame)
    local logPage, simPage = self:EnsureLogPages(frame)
    self:EnsureSideTabs(frame)

    logPage:ClearAllPoints()
    logPage:SetPoint("TOPLEFT", frame, "TOPLEFT", CONTENT_LEFT, -TAB_TOP_OFFSET)
    logPage:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -CONTENT_RIGHT_GUTTER, 0)

    simPage:ClearAllPoints()
    simPage:SetPoint("TOPLEFT", logPage, "TOPLEFT", 0, 0)
    simPage:SetPoint("BOTTOMRIGHT", logPage, "BOTTOMRIGHT", 0, 0)

    if frame.lookupPage then
        frame.lookupPage:ClearAllPoints()
        frame.lookupPage:SetPoint("TOPLEFT", logPage, "TOPLEFT", 0, 0)
        frame.lookupPage:SetPoint("BOTTOMRIGHT", logPage, "BOTTOMRIGHT", 0, 0)
    end

    local settingsPage = frame.settingsPage
    if settingsPage then
        settingsPage:ClearAllPoints()
        settingsPage:SetPoint("TOPLEFT", logPage, "TOPLEFT", 0, 0)
        settingsPage:SetPoint("BOTTOMRIGHT", logPage, "BOTTOMRIGHT", 0, 0)
    end

    if pageBar:GetParent() ~= logPage then
        pageBar:SetParent(logPage)
    end
    pageBar:SetHeight(TAB_HEIGHT)
    pageBar:ClearAllPoints()
    pageBar:SetPoint("TOPLEFT", logPage, "TOPLEFT", 0, -FILTER_ROW_HEIGHT)
    pageBar:SetWidth(LEFT_COLUMN_WIDTH)
    pageBar:Show()

    self:EnsureContextStatus(frame)

    self:LayoutSideTabs(frame)
    self:EnsureLookupWidgets(frame)
    self:LayoutLookupPage(frame)
    self:LayoutLogColumns(frame)
    self:RepositionSpecButton(frame)
    self:LayoutSimulatorPage(frame)
    self:LayoutSettingsPage(frame)
    self:LayoutFooterButtons(frame)
    self:ApplyPageTab()
end

function GQ.Log:LayoutLogColumns(frame)
    local logPage = frame.logPage
    if not logPage then
        return
    end

    local listTop = LOG_SECTION_TOP - FILTER_ROW_HEIGHT

    if frame.listInset then
        if frame.listInset:GetParent() ~= logPage then
            frame.listInset:SetParent(logPage)
        end
        frame.listInset:ClearAllPoints()
        frame.listInset:SetPoint("TOPLEFT", logPage, "TOPLEFT", 0, listTop)
        frame.listInset:SetPoint("BOTTOMLEFT", logPage, "BOTTOMLEFT", 0, FOOTER_OFFSET)
        frame.listInset:SetWidth(LEFT_COLUMN_WIDTH)
        if not self:LogSceneTexture() then
            ApplyBlackBackground(frame.listInset)
        end
        ApplyMetalEdge(frame.listInset, 16)
        if self.LayoutListTopOpening then
            self:LayoutListTopOpening()
        end
    end

    if frame.scroll and frame.listInset then
        LayoutColumnScroll(frame.scroll, frame.listInset)
    end

    if frame.scrollChild then
        frame.scrollChild:SetWidth(LEFT_COLUMN_WIDTH - (PANEL_INSET * 2) - SCROLLBAR_INSET)
    end

    if frame.sectionDivider then
        frame.sectionDivider:Hide()
    end

    if frame.listGutter then
        frame.listGutter:Hide()
    end
    if frame.detailGutter then
        frame.detailGutter:Hide()
    end

    self:PlaceDetailPanel(frame)

    if self.UpdateLogScene then
        self:UpdateLogScene()
    end

    if frame.detailChild then
        frame.detailChild:SetWidth(RIGHT_COLUMN_WIDTH - (PANEL_INSET * 2) - SCROLLBAR_INSET - 8)
    end

    LayoutDetailScroll(frame)
end

local function WireHuntButtonTooltip(btn, text)
    if not btn or btn.gqTipWired then
        return
    end
    btn.gqTipWired = true
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(text, nil, nil, nil, nil, true)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

function GQ.Log:EnsureOmitButtons(frame)
    if not frame or not frame.detailBg then
        return
    end

    if not frame.removeBtn then
        local btn = CreateFrame("Button", "GearQuestLogRemoveButton", frame.detailBg, "UIPanelButtonTemplate")
        btn:SetSize(78, 22)
        btn:SetText(L["Remove"])
        GQ:FitButton(btn, 78)
        btn:Hide()
        btn:SetScript("OnClick", function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if not log or not log.selectedEntry then
                return
            end
            log:RemoveHunt(log.selectedEntry)
        end)
        WireHuntButtonTooltip(btn, L["The hunt will be removed."])
        frame.removeBtn = btn
    end

    if not frame.restoreBtn then
        local btn = CreateFrame("Button", "GearQuestLogRestoreButton", frame.detailBg, "UIPanelButtonTemplate")
        btn:SetSize(84, 22)
        btn:SetText(L["Restore"])
        GQ:FitButton(btn, 84)
        btn:Hide()
        btn:SetScript("OnClick", function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if not log or not log.selectedEntry then
                return
            end
            log:RestoreHunt(log.selectedEntry)
        end)
        WireHuntButtonTooltip(btn, L["Puts the hunt back into its rightful place."])
        frame.restoreBtn = btn
    end
end

function GQ.Log:EnsureHuntsPerSlot(frame)
    frame = frame or self.frame
    if not frame or frame.huntsPerSlot then
        return
    end

    local host = CreateFrame("Frame", nil, frame, BackdropFrameTemplate())
    host:SetHeight(22)
    host:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", CONTENT_LEFT, FOOTER_BUTTON_Y)
    local windowLevel = (frame.gqOuterBorder and frame.gqOuterBorder.GetFrameLevel and frame.gqOuterBorder:GetFrameLevel() or (frame:GetFrameLevel() or 1)) + 3
    host:SetFrameLevel(windowLevel)
    if host.SetBackdrop then
        host:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            tile = true,
            tileSize = 8,
        })
        -- Same fill as the side handle bars.
        host:SetBackdropColor(PANEL_BG[1], PANEL_BG[2], PANEL_BG[3], PANEL_BG[4] or 1)
    else
        local fill = host:CreateTexture(nil, "BACKGROUND")
        fill:SetAllPoints()
        fill:SetColorTexture(PANEL_BG[1], PANEL_BG[2], PANEL_BG[3], PANEL_BG[4] or 1)
    end

    local info = CreateFrame("Button", nil, host)
    info:SetSize(16, 16)
    info:SetPoint("LEFT", host, "LEFT", 4, 0)
    info:SetFrameLevel((host:GetFrameLevel() or 1) + 5)
    info.icon = info:CreateTexture(nil, "OVERLAY")
    info.icon:SetAllPoints()
    info.icon:SetTexture("Interface\\FriendsFrame\\InformationIcon")
    host.info = info

    local function ShowHuntsTip(owner)
        GameTooltip:SetOwner(owner, "ANCHOR_TOP")
        GameTooltip:SetText(L["Hunts per gear slot"])
        GameTooltip:AddLine(L["The list updates when you let go. Rank 1, 2, and 3 stay the best in slot."], 1, 1, 1, true)
        GameTooltip:Show()
    end
    info:SetScript("OnEnter", function(self)
        ShowHuntsTip(self)
    end)
    info:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    local slider
    local createdOk, created = pcall(CreateFrame, "Slider", "GearQuestHuntsPerSlotSlider", host, "OptionsSliderTemplate")
    if createdOk and created then
        slider = created
    else
        slider = CreateFrame("Slider", "GearQuestHuntsPerSlotSlider", host)
        slider:SetOrientation("HORIZONTAL")
        local thumb = slider:CreateTexture(nil, "ARTWORK")
        thumb:SetTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
        thumb:SetSize(32, 32)
        slider:SetThumbTexture(thumb)
    end
    slider:SetMinMaxValues(3, 10)
    slider:SetValueStep(1)
    if slider.SetObeyStepOnDrag then
        slider:SetObeyStepOnDrag(true)
    end
    local sliderName = slider:GetName()
    local lowText = slider.Low or (sliderName and _G[sliderName .. "Low"])
    local highText = slider.High or (sliderName and _G[sliderName .. "High"])
    local titleText = slider.Text or (sliderName and _G[sliderName .. "Text"])
    if lowText then
        lowText:SetText("")
    end
    if highText then
        highText:SetText("")
    end
    if titleText then
        titleText:SetText("")
        titleText:Hide()
    end

    local valueText = host:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    valueText:SetPoint("RIGHT", host, "RIGHT", -8, 0)
    valueText:SetWidth(22)
    valueText:SetJustifyH("RIGHT")
    valueText:SetTextColor(1, 0.82, 0)
    slider:ClearAllPoints()
    slider:SetHeight(17)
    host.slider = slider
    local function Reflow()
        local width = host:GetWidth() or 0
        local sliderW = width - 4 - 16 - 6 - 6 - 22 - 8
        if sliderW < 36 then
            sliderW = 36
        end
        slider:ClearAllPoints()
        slider:SetPoint("LEFT", info, "RIGHT", 6, 0)
        slider:SetWidth(sliderW)
    end
    host:SetScript("OnSizeChanged", Reflow)
    Reflow()

    local function ShowCount(raw)
        local count = math.floor((tonumber(raw) or 3) + 0.5)
        if count < 3 then
            count = 3
        elseif count > 10 then
            count = 10
        end
        valueText:SetText(tostring(count))
        return count
    end

    slider:SetScript("OnValueChanged", function(self, raw)
        ShowCount(raw)
        if self._gqQuiet then
            return
        end
        if IsMouseButtonDown and IsMouseButtonDown("LeftButton") then
            return
        end
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log:SetHuntsPerSlot(raw)
        end
    end)
    slider:SetScript("OnMouseUp", function(self)
        if self._gqQuiet then
            return
        end
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log:SetHuntsPerSlot(self:GetValue())
        end
    end)
    slider:HookScript("OnEnter", function(self)
        ShowHuntsTip(self)
    end)
    slider:HookScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    slider._gqQuiet = true
    slider:SetValue(self:HuntsPerSlot())
    slider._gqQuiet = nil
    ShowCount(self:HuntsPerSlot())

    host:EnableMouse(false)
    if host.SetClipsChildren then
        host:SetClipsChildren(true)
    end
    host:SetWidth(self:HuntsFooterWidth())
    frame.huntsPerSlot = host
    frame.huntsPerSlotSlider = slider
    frame.huntsPerSlotInfo = info
end

function GQ.Log:EnsureArmorTypeButton(frame)
    frame = frame or self.frame
    if not frame or frame.armorTypeBtn then
        return
    end
    local btn = CreateFrame("Button", "GearQuestArmorTypeButton", frame, "UIPanelButtonTemplate")
    btn:SetHeight(22)
    btn:SetText(L["Armor types"])
    btn:SetScript("OnClick", function(self)
        GQ.Log:ToggleArmorMenu(self)
    end)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["Armor types"])
        GameTooltip:AddLine(L["Choose which armor types stay on the hunt list."], 1, 1, 1, true)
        GameTooltip:AddLine(L["Weapons, shields, cloaks, and jewelry stay."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    local windowLevel = (frame.gqOuterBorder and frame.gqOuterBorder.GetFrameLevel and frame.gqOuterBorder:GetFrameLevel() or (frame:GetFrameLevel() or 1)) + 20
    btn:SetFrameLevel(windowLevel)
    btn:RegisterForClicks("AnyUp")
    btn:EnableMouse(true)
    frame.armorTypeBtn = btn
    self:UpdateArmorTypeButton()
end

function GQ.Log:EnsureArmorMenu()
    if self.armorMenu then
        return self.armorMenu
    end
    local parent = self.frame or UIParent
    local menu = CreateFrame("Frame", "GearQuestArmorMenu", parent, "BackdropTemplate")
    -- Same layer as Play style, which paints over the portrait log.
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:SetFrameLevel(400)
    menu:EnableMouse(true)
    menu:SetClampedToScreen(true)
    menu:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    if menu.SetBackdropColor then
        menu:SetBackdropColor(0.07, 0.06, 0.05, 1)
    end
    if menu.SetBackdropBorderColor then
        menu:SetBackdropBorderColor(0.78, 0.72, 0.58, 1)
    end
    menu.checks = {}
    menu.empty = menu:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    menu.empty:SetPoint("TOPLEFT", menu, "TOPLEFT", 12, -12)
    menu.empty:SetJustifyH("LEFT")
    menu.empty:SetText(L["No armor on this list."])
    menu.empty:Hide()
    local catcher = CreateFrame("Frame", nil, parent)
    catcher:SetAllPoints(parent)
    catcher:SetFrameStrata("FULLSCREEN_DIALOG")
    catcher:SetFrameLevel(300)
    catcher:EnableMouse(true)
    catcher:Hide()
    catcher:SetScript("OnMouseDown", function()
        menu:Hide()
    end)
    menu.catcher = catcher
    menu:SetScript("OnShow", function(self)
        self:SetFrameStrata("FULLSCREEN_DIALOG")
        self:SetFrameLevel(400)
        if self.Raise then
            self:Raise()
        end
        local catcherFrame = self.catcher
        if catcherFrame and C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                if self:IsShown() then
                    catcherFrame:SetFrameStrata("FULLSCREEN_DIALOG")
                    catcherFrame:SetFrameLevel(300)
                    catcherFrame:Show()
                    self:SetFrameLevel(400)
                    if self.Raise then
                        self:Raise()
                    end
                end
            end)
        end
    end)
    menu:SetScript("OnHide", function(self)
        if self.catcher then
            self.catcher:Hide()
        end
    end)
    menu:Hide()
    self.armorMenu = menu
    return menu
end

function GQ.Log:FillArmorMenu()
    local menu = self:EnsureArmorMenu()
    local types = self:ArmorTypesOnList()
    local width = 140
    for i = 1, #types do
        local check = menu.checks[i]
        if not check then
            check = CreateFrame("CheckButton", nil, menu, "UICheckButtonTemplate")
            check:SetSize(22, 22)
            check.label = check:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            check.label:SetPoint("LEFT", check, "RIGHT", 2, 0)
            check.label:SetJustifyH("LEFT")
            check:SetScript("OnClick", function(self)
                if self._gqQuiet then
                    return
                end
                local log = _G.GearQuest and _G.GearQuest.Log
                if log then
                    log:ToggleArmorType(self.choiceId)
                end
            end)
            menu.checks[i] = check
        end
        local kind = types[i]
        check.choiceId = kind
        check.label:SetText(L[kind])
        check.label:SetTextColor(1, 1, 1)
        check._gqQuiet = true
        check:SetChecked(self:ArmorTypeChecked(kind))
        check._gqQuiet = nil
        check:ClearAllPoints()
        check:SetPoint("TOPLEFT", menu, "TOPLEFT", 8, -8 - ((i - 1) * 20))
        local rowWidth = 36 + (check.label:GetStringWidth() or 60)
        if rowWidth > width then
            width = rowWidth
        end
        check:SetHitRectInsets(0, -((check.label:GetStringWidth() or 60) + 12), -1, -1)
        check:Show()
    end
    for i = #types + 1, #menu.checks do
        menu.checks[i]:Hide()
    end
    if #types == 0 then
        menu.empty:Show()
        width = math.max(width, 24 + (menu.empty:GetStringWidth() or 80))
        menu:SetSize(width + 12, 36)
    else
        menu.empty:Hide()
        menu:SetSize(width + 12, 16 + (#types * 20))
    end
end

function GQ.Log:ShowArmorMenu(anchor)
    if not anchor then
        return
    end
    if self.weaponMenu and self.weaponMenu.Hide then
        self.weaponMenu:Hide()
    end
    local menu = self:EnsureArmorMenu()
    local parent = self.frame or UIParent
    if menu:GetParent() ~= parent then
        menu:SetParent(parent)
    end
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:SetFrameLevel(400)
    menu:SetSize(180, 16 + (#GQ.Log.ArmorTypeOrder * 22))
    menu:ClearAllPoints()
    menu:SetPoint("BOTTOMRIGHT", anchor, "TOPRIGHT", 0, 6)
    self:FillArmorMenu()
    menu:Show()
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:SetFrameLevel(400)
    if menu.Raise then
        menu:Raise()
    end
end

function GQ.Log:ToggleArmorMenu(anchor)
    local menu = self:EnsureArmorMenu()
    if menu:IsShown() then
        menu:Hide()
        return
    end
    if self.statMenu then
        self.statMenu:Hide()
    end
    self:ShowArmorMenu(anchor)
end

function GQ.Log:EnsureStatMenu()
    if self.statMenu then
        return self.statMenu
    end
    local parent = self.frame or UIParent
    local menu = CreateFrame("Frame", "GearQuestStatMenu", parent, "BackdropTemplate")
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:SetFrameLevel(400)
    menu:EnableMouse(true)
    menu:EnableMouseWheel(true)
    menu:SetClampedToScreen(true)
    menu:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    if menu.SetBackdropColor then
        menu:SetBackdropColor(0.07, 0.06, 0.05, 1)
    end
    if menu.SetBackdropBorderColor then
        menu:SetBackdropBorderColor(0.78, 0.72, 0.58, 1)
    end
    menu.checks = {}
    menu.scroll = 0
    menu.empty = menu:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    menu.empty:SetPoint("TOPLEFT", menu, "TOPLEFT", 12, -12)
    menu.empty:SetJustifyH("LEFT")
    menu.empty:SetText(L["No stats on this list."])
    menu.empty:Hide()
    menu.more = menu:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    menu.more:SetJustifyH("LEFT")
    menu.more:SetText(L["Scroll for more stats."])
    menu.more:Hide()
    menu:SetScript("OnMouseWheel", function(self, delta)
        local log = _G.GearQuest and _G.GearQuest.Log
        if not log then
            return
        end
        local count = #(log:StatsOnList() or {})
        local window = GQ.Log.StatMenuRows or 16
        local maxScroll = math.max(0, count - window)
        local nextScroll = (self.scroll or 0) - delta
        if nextScroll < 0 then
            nextScroll = 0
        elseif nextScroll > maxScroll then
            nextScroll = maxScroll
        end
        if nextScroll ~= self.scroll then
            self.scroll = nextScroll
            log:FillStatMenu()
        end
    end)
    local catcher = CreateFrame("Frame", nil, parent)
    catcher:SetAllPoints(parent)
    catcher:SetFrameStrata("FULLSCREEN_DIALOG")
    catcher:SetFrameLevel(300)
    catcher:EnableMouse(true)
    catcher:Hide()
    catcher:SetScript("OnMouseDown", function()
        menu:Hide()
    end)
    menu.catcher = catcher
    menu:SetScript("OnShow", function(self)
        self:SetFrameStrata("FULLSCREEN_DIALOG")
        self:SetFrameLevel(400)
        if self.Raise then
            self:Raise()
        end
        local catcherFrame = self.catcher
        if catcherFrame and C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                if self:IsShown() then
                    catcherFrame:SetFrameStrata("FULLSCREEN_DIALOG")
                    catcherFrame:SetFrameLevel(300)
                    catcherFrame:Show()
                    self:SetFrameLevel(400)
                    if self.Raise then
                        self:Raise()
                    end
                end
            end)
        end
    end)
    menu:SetScript("OnHide", function(self)
        if self.catcher then
            self.catcher:Hide()
        end
    end)
    menu:Hide()
    self.statMenu = menu
    return menu
end

function GQ.Log:FillStatMenu()
    local menu = self:EnsureStatMenu()
    local types = self:StatsOnList(true)
    local window = GQ.Log.StatMenuRows or 16
    local scroll = menu.scroll or 0
    local maxScroll = math.max(0, #types - window)
    if scroll > maxScroll then
        scroll = maxScroll
        menu.scroll = scroll
    end
    local shown = #types
    if shown > window then
        shown = window
    end
    local width = 180
    for i = 1, shown do
        local spec = types[scroll + i]
        local check = menu.checks[i]
        if not check then
            check = CreateFrame("CheckButton", nil, menu, "UICheckButtonTemplate")
            check:SetSize(22, 22)
            check.label = check:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            check.label:SetPoint("LEFT", check, "RIGHT", 2, 0)
            check.label:SetJustifyH("LEFT")
            check:SetScript("OnClick", function(self)
                if self._gqQuiet then
                    return
                end
                local log = _G.GearQuest and _G.GearQuest.Log
                if log then
                    log:ToggleStat(self.choiceId)
                end
            end)
            menu.checks[i] = check
        end
        check.choiceId = spec.key
        check.label:SetText(L[spec.label] or spec.label)
        check.label:SetTextColor(1, 1, 1)
        check._gqQuiet = true
        check:SetChecked(self:StatChecked(spec.key))
        check._gqQuiet = nil
        check:ClearAllPoints()
        check:SetPoint("TOPLEFT", menu, "TOPLEFT", 8, -8 - ((i - 1) * 20))
        local rowWidth = 36 + (check.label:GetStringWidth() or 80)
        if rowWidth > width then
            width = rowWidth
        end
        check:SetHitRectInsets(0, -((check.label:GetStringWidth() or 80) + 12), -1, -1)
        check:Show()
    end
    for i = shown + 1, #menu.checks do
        menu.checks[i]:Hide()
    end
    if #types == 0 then
        menu.empty:Show()
        menu.more:Hide()
        width = math.max(width, 24 + (menu.empty:GetStringWidth() or 80))
        menu:SetSize(width + 16, 36)
        return
    end
    menu.empty:Hide()
    local height = 16 + (shown * 20)
    if maxScroll > 0 then
        menu.more:ClearAllPoints()
        menu.more:SetPoint("BOTTOMLEFT", menu, "BOTTOMLEFT", 12, 8)
        menu.more:Show()
        local moreWidth = 24 + (menu.more:GetStringWidth() or 80)
        if moreWidth > width then
            width = moreWidth
        end
        height = height + 16
    else
        menu.more:Hide()
    end
    menu:SetSize(width + 16, height)
end

function GQ.Log:ShowStatMenu(anchor)
    if not anchor then
        return
    end
    if self.weaponMenu and self.weaponMenu.Hide then
        self.weaponMenu:Hide()
    end
    if self.armorMenu then
        self.armorMenu:Hide()
    end
    if self.frame and self.frame.playStylePanel then
        self.frame.playStylePanel:Hide()
    end
    if self.frame and self.frame.sourceFilterMenu then
        self.frame.sourceFilterMenu:Hide()
    end
    local menu = self:EnsureStatMenu()
    local parent = self.frame or UIParent
    if menu:GetParent() ~= parent then
        menu:SetParent(parent)
    end
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:SetFrameLevel(400)
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    self:FillStatMenu()
    menu:Show()
    if menu.Raise then
        menu:Raise()
    end
end

function GQ.Log:ToggleStatMenu(anchor)
    local menu = self:EnsureStatMenu()
    if menu:IsShown() then
        menu:Hide()
        return
    end
    self:ShowStatMenu(anchor)
end

function GQ.Log:EnsureStatFilter(frame)
    frame = frame or self.frame
    if not frame or frame.statFilterBtn then
        self:UpdateStatFilterButton()
        return
    end
    local btn = CreateFrame("Button", "GearQuestStatFilterButton", frame.logPage or frame, "UIPanelButtonTemplate")
    btn:SetHeight(22)
    btn:SetText(L["Stats"])
    if GQ.FitButton then
        GQ:FitButton(btn, 64)
    else
        btn:SetWidth(64)
    end
    btn:SetScript("OnClick", function(self)
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log:ToggleStatMenu(self)
        end
    end)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["Stats"])
        GameTooltip:AddLine(L["Choose which stats stay on the hunt list."], 1, 1, 1, true)
        GameTooltip:AddLine(L["Turning a stat off hides hunts that have it. Rank numbers stay."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    btn:RegisterForClicks("AnyUp")
    btn:EnableMouse(true)
    frame.statFilterBtn = btn
    self:UpdateStatFilterButton()
end

function GQ.Log:UpdateStatFilterButton()
    local btn = self.frame and self.frame.statFilterBtn
    if not btn then
        return
    end
    local text = L["Stats"]
    if self:StatFilterNarrowed() then
        text = text .. "*"
    end
    btn:SetText(text)
    if GQ.FitButton then
        GQ:FitButton(btn, 64)
    end
end

function GQ.Log:PlacePlayStyleButton(frame)
    frame = frame or self.frame
    local btn = frame and frame.playStyleBtn
    local filter = frame and frame.sourceFilterBtn
    if not btn or not filter then
        return
    end
    local anchor = filter
    local statBtn = frame.statFilterBtn
    if statBtn and statBtn:IsShown() then
        anchor = statBtn
    end
    local parent = filter:GetParent() or frame
    if btn:GetParent() ~= parent then
        btn:SetParent(parent)
    end
    if statBtn and statBtn:GetParent() ~= parent then
        statBtn:SetParent(parent)
    end
    if statBtn then
        statBtn:ClearAllPoints()
        statBtn:SetPoint("LEFT", filter, "RIGHT", 4, 0)
        statBtn:SetFrameLevel(filter:GetFrameLevel() or 1)
    end
    btn:ClearAllPoints()
    btn:SetPoint("LEFT", anchor, "RIGHT", 4, 0)
    btn:SetFrameLevel(filter:GetFrameLevel() or 1)
end

function GQ.Log:EnsurePlayStyle(frame)
    frame = frame or self.frame
    if GearQuestForeverDB and GearQuestForeverDB.ui then
        GearQuestForeverDB.ui.playDontLookBack = nil
    end
    if not frame or frame.playStyleBtn then
        return
    end

    local btn = CreateFrame("Button", "GearQuestPlayStyleButton", frame, "UIPanelButtonTemplate")
    btn:SetSize(118, 22)
    btn:SetText(L["Play style"])
    GQ:FitButton(btn, 118)
    btn:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", CONTENT_LEFT + LEFT_COLUMN_WIDTH + COLUMN_GAP, FOOTER_BUTTON_Y)
    btn:SetScript("OnClick", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log:DismissPlayStyleIntro()
            log:TogglePlayStylePanel()
        end
    end)
    local windowLevel = (frame.gqOuterBorder and frame.gqOuterBorder.GetFrameLevel and frame.gqOuterBorder:GetFrameLevel() or (frame:GetFrameLevel() or 1)) + 3
    btn:SetFrameLevel(windowLevel)
    frame.playStyleBtn = btn
    self:UpdatePlayStyleButton()

    local panel = CreateFrame("Frame", "GearQuestPlayStylePanel", frame, "BackdropTemplate")
    -- The log title is drawn on the portrait frame above a DIALOG child.
    panel:SetFrameStrata("FULLSCREEN_DIALOG")
    panel:SetFrameLevel(300)
    panel:EnableMouse(true)
    panel:SetSize(640, 600)
    if panel.SetClampedToScreen then
        panel:SetClampedToScreen(true)
    end
    panel:SetPoint("CENTER", frame, "CENTER", 0, 20)
    panel:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    if panel.SetBackdropColor then
        panel:SetBackdropColor(0.07, 0.06, 0.05, 1)
    end
    if panel.SetBackdropBorderColor then
        panel:SetBackdropBorderColor(0.78, 0.72, 0.58, 1)
    end
    panel:Hide()

    local heading = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    heading:SetPoint("TOP", panel, "TOP", 0, -14)
    heading:SetJustifyH("CENTER")
    heading:SetText(L["Play Style"])
    heading:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    local headingFont = heading:GetFont()
    if headingFont then
        heading:SetFont(headingFont, 18, "")
        GQ:CalmFont(heading)
    end
    panel.heading = heading

    -- GameFontHighlight is the Latin face. SetFont locks the line to that
    -- file, so Russian, Korean, and Chinese draw as boxes. GameFontNormal
    -- is the face that already draws the title in those languages.
    local intro = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    intro:SetPoint("TOPLEFT", panel, "TOPLEFT", 18, -40)
    intro:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -18, -40)
    intro:SetJustifyH("CENTER")
    intro:SetJustifyV("TOP")
    intro:SetWordWrap(true)
    intro:SetTextColor(1, 0.95, 0.85)
    local introFont = intro:GetFont()
    if introFont then
        intro:SetFont(introFont, 15, "")
        GQ:CalmFont(intro)
    end
    intro:SetText(L["A play style hides hunts that do not fit how you want to play. You can turn several on at once. Each one can cover several sources. The filter still only chooses a source."])
    panel.intro = intro

    local function cardTip(owner, heading, body)
        GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
        GameTooltip:SetText(heading, 1, 0.82, 0)
        GameTooltip:AddLine(body, 1, 1, 1, true)
        GameTooltip:SetFrameStrata("TOOLTIP")
        GameTooltip:Show()
        GameTooltip:SetFrameLevel(400)
    end

    local function makeCard(titleText, iconPath, anchor, dx, dy, tip, onClick)
        local card = CreateFrame("Button", nil, panel, "BackdropTemplate")
        card:SetSize(88, 88)
        card:SetPoint("TOP", anchor, "BOTTOM", dx, dy)
        card:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true,
            tileSize = 16,
            edgeSize = 14,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        card:SetBackdropColor(0, 0, 0, 0.9)
        card:SetBackdropBorderColor(1, 0.82, 0.2, 1)
        local icon = card:CreateTexture(nil, "ARTWORK")
        icon:SetSize(76, 76)
        icon:SetPoint("CENTER", card, "CENTER", 0, 0)
        icon:SetTexCoord(0, 1, 0, 1)
        icon:SetTexture(iconPath)
        card.icon = icon
        local titleFs = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        titleFs:SetPoint("TOP", card, "BOTTOM", 0, -6)
        titleFs:SetWidth(160)
        titleFs:SetJustifyH("CENTER")
        titleFs:SetText(titleText)
        titleFs:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
        card.title = titleFs
        card:SetScript("OnClick", onClick)
        card:SetScript("OnEnter", function(self)
            cardTip(self, titleText, tip)
        end)
        card:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        return card
    end

    local art = "Interface\\AddOns\\" .. tostring(ADDON_NAME) .. "\\Art\\"
    panel.noDungeonsCard = makeCard(
        L["No Dungeons!"],
        art .. "GQ-Play-NoDungeon.png",
        intro, -190, -32,
        L["Hides hunts that send you into a dungeon or raid: boss drops, trash, and quests that enter an instance at any step. World bosses stay. Crafts you can buy stay. Turns off Dungeon Enjoyer."],
        function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log then
                log:SetNoDungeons(not log:NoDungeonsEnabled())
            end
        end
    )
    panel.dungeonEnjoyerCard = makeCard(
        L["Dungeon Enjoyer"],
        art .. "GQ-Play-Dungeon.png",
        intro, 0, -32,
        L["Shows only hunts from a dungeon or raid: boss drops, trash, and quests that enter an instance at any step. World bosses, crafts, vendors, and outdoor hunts stay hidden. Turns off No Dungeons!"],
        function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log then
                log:SetDungeonEnjoyer(not log:DungeonEnjoyerEnabled())
            end
        end
    )
    panel.getItTodayCard = makeCard(
        L["Get it now!"],
        art .. "GQ-Play-GetItNow.png",
        intro, 190, -32,
        L["Hides a hunt you cannot get yet. A vendor piece waits until you reach the standing stored on that item. A bind-on-pickup craft waits until you have that profession and the skill on the hunt. A bind-on-equip craft stays, unless the item itself requires the profession to wear. When you reach the standing or the skill, the hunt shows up on its own."],
        function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log then
                log:SetGetItToday(not log:GetItTodayEnabled())
            end
        end
    )
    panel.manageableDungeonsCard = makeCard(
        L["Manageable Dungeons"],
        art .. "GQ-Play-ManageableDungeons.png",
        panel.dungeonEnjoyerCard, -190, -36,
        L["Hides a boss drop, and dungeon and raid trash, until the level you are viewing is 4 under that item's level. An item of level 49 can show from 45. The wait stops at 60, so a raid drop with a higher item level still shows at 60. Other sources stay."],
        function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log then
                log:SetManageableDungeons(not log:ManageableDungeonsEnabled())
            end
        end
    )
    panel.manageableCard = makeCard(
        L["Manageable Quests"],
        art .. "GQ-Play-Manageable.png",
        panel.dungeonEnjoyerCard, 0, -36,
        L["Hides a quest reward until the level you are viewing is 4 under that item's level. An item of level 49 can show from 45. The wait stops at 60, so a raid reward with a higher item level still shows at 60. Other sources stay."],
        function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log then
                log:SetManageableQuests(not log:ManageableQuestsEnabled())
            end
        end
    )
    panel.buyItCard = makeCard(
        L["Buy it"],
        art .. "GQ-Play-BuyIt.png",
        panel.dungeonEnjoyerCard, 190, -36,
        L["Keeps hunts you can buy. Vendor pieces stay. So does anything that binds when equipped, binds when used, or does not bind. Bind on pickup stays hidden, unless a vendor sells it. Get it now still waits on the standing."],
        function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log then
                log:SetBuyIt(not log:BuyItEnabled())
            end
        end
    )
    panel.focusZoneCard = makeCard(
        L["Focus Zone"],
        art .. "GQ-Play-FocusZone.png",
        panel.manageableDungeonsCard, 0, -36,
        L["Shows only hunts with a spot in the zone you are standing in. Quests, vendors, crafts, world drops, and dungeon drops all follow that zone. A drop with a camp here stays, even when it also drops somewhere else. A hunt with no place stays hidden. Walk into another zone and the list changes."],
        function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log then
                log:SetFocusZone(not log:FocusZoneEnabled())
            end
        end
    )
    panel.theirCitiesCard = makeCard(
        L["Their Cities"],
        art .. "GQ-Play-TheirCities.png",
        panel.manageableCard, 0, -36,
        L["Hides hunts from dungeons inside the other faction's cities. Alliance hides Ragefire Chasm and Ruins of Lordaeron. Horde hides Hall of Thanes and The Stockade. Boss drops, trash, rares, and quest rewards filed in those dungeons go. A piece filed in another dungeon stays."],
        function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log then
                log:SetTheirCities(not log:TheirCitiesEnabled())
            end
        end
    )
    panel.noZephrasCard = makeCard(
        L["No Zephras!"],
        art .. "GQ-Play-NoZephras.png",
        panel.buyItCard, 0, -36,
        L["Hides hunts you can only get on Zephras Isle, the Skyborne island. Quests, vendors, crafts, and drops that are only there go. A piece you can also get somewhere else stays."],
        function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log then
                log:SetNoZephras(not log:NoZephrasEnabled())
            end
        end
    )
    panel.onlyGuideGearCard = makeCard(
        L["Only Guide Gear!"],
        art .. "GQ-Play-OnlyGuideGear.png",
        intro, 0, -32,
        L["At level 60, the hunts and the rank list for a slot are the Wowhead Forever guide, in the guide's order. Score does not reorder them. A slot with nothing on that guide keeps the scored list. Below 60 this does nothing."],
        function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log then
                log:SetOnlyGuideGear(not log:OnlyGuideGearEnabled())
            end
        end
    )
    panel.noCraftedBoPCard = makeCard(
        L["No crafted BoP!"],
        art .. "GQ-Play-NoCraftedBoP.png",
        intro, -190, -32,
        L["Hides crafted gear that binds when picked up until you can make it yourself, with that profession and the skill the recipe needs. That covers a craft whose recipe is bought from a vendor or drops from a boss. Crafted gear that binds when equipped stays, because you can buy it from another player."],
        function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log then
                log:SetNoCraftedBoP(not log:NoCraftedBoPEnabled())
            end
        end
    )

    -- Nine cards fit on a page: three rows of three.
    panel.cardPages = {
        {
            panel.noDungeonsCard, panel.dungeonEnjoyerCard, panel.getItTodayCard,
            panel.manageableDungeonsCard, panel.manageableCard, panel.buyItCard,
            panel.focusZoneCard, panel.theirCitiesCard, panel.noZephrasCard,
        },
        {
            panel.noCraftedBoPCard, panel.onlyGuideGearCard,
        },
    }

    local closeBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    closeBtn:SetSize(100, 22)
    closeBtn:SetPoint("BOTTOM", panel, "BOTTOM", 0, 14)
    closeBtn:SetText(L["Close"])
    closeBtn:SetScript("OnClick", function()
        panel:Hide()
    end)

    local pageText = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    pageText:SetPoint("BOTTOM", closeBtn, "TOP", 0, 14)
    pageText:SetWidth(120)
    pageText:SetJustifyH("CENTER")
    pageText:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    panel.pageText = pageText

    local function makePageButton(prefix, point, dx, step)
        local pageBtn = CreateFrame("Button", nil, panel)
        pageBtn:SetSize(28, 28)
        pageBtn:SetPoint(point, pageText, point == "RIGHT" and "LEFT" or "RIGHT", dx, 0)
        pageBtn:SetNormalTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. prefix .. "Page-Up")
        pageBtn:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. prefix .. "Page-Down")
        pageBtn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
        pageBtn:SetScript("OnClick", function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log then
                GameTooltip:Hide()
                log:ShowPlayStylePage((panel.cardPage or 1) + step)
            end
        end)
        return pageBtn
    end
    panel.prevPageBtn = makePageButton("Prev", "RIGHT", -4, -1)
    panel.nextPageBtn = makePageButton("Next", "LEFT", 4, 1)

    frame.playStylePanel = panel
    self:ShowPlayStylePage(1)
    self:SetSimulatorChoiceHighlight(panel.noDungeonsCard, false, 0.35)
    self:SetSimulatorChoiceHighlight(panel.dungeonEnjoyerCard, false, 0.35)
    self:SetSimulatorChoiceHighlight(panel.getItTodayCard, false, 0.35)
    self:SetSimulatorChoiceHighlight(panel.manageableDungeonsCard, false, 0.35)
    self:SetSimulatorChoiceHighlight(panel.manageableCard, false, 0.35)
    self:SetSimulatorChoiceHighlight(panel.buyItCard, false, 0.35)
    self:SetSimulatorChoiceHighlight(panel.focusZoneCard, false, 0.35)
    self:SetSimulatorChoiceHighlight(panel.theirCitiesCard, false, 0.35)
    self:SetSimulatorChoiceHighlight(panel.noZephrasCard, false, 0.35)
    self:SetSimulatorChoiceHighlight(panel.noCraftedBoPCard, false, 0.35)
    self:StartPlayStyleIntro(btn)
end

-- The arrows wrap, so the gamepad never lands on a disabled button.
-- At level 60, Only Guide Gear is the first card. Below 60 it stays off the pages.
function GQ.Log:ShowPlayStylePage(page)
    local panel = self.frame and self.frame.playStylePanel
    if not panel or not panel.intro then
        return
    end
    local cards = {
        panel.noDungeonsCard, panel.dungeonEnjoyerCard, panel.getItTodayCard,
        panel.manageableDungeonsCard, panel.manageableCard, panel.buyItCard,
        panel.focusZoneCard, panel.theirCitiesCard, panel.noZephrasCard,
        panel.noCraftedBoPCard,
    }
    local guideCard = panel.onlyGuideGearCard
    if guideCard and (GQ:GetEffectiveLevel() or 1) >= 60 then
        table.insert(cards, 1, guideCard)
    elseif guideCard then
        guideCard:Hide()
        if guideCard.title then
            guideCard.title:Hide()
        end
    end
    local pages = {}
    local bucket
    for i = 1, #cards do
        if (i - 1) % 9 == 0 then
            bucket = {}
            pages[#pages + 1] = bucket
        end
        bucket[#bucket + 1] = cards[i]
        local slot = (i - 1) % 9
        local col = slot % 3
        local row = math.floor(slot / 3)
        local card = cards[i]
        card:ClearAllPoints()
        card:SetPoint("TOP", panel.intro, "BOTTOM", (col - 1) * 190, -32 - row * 124)
    end
    panel.cardPages = pages
    local count = #pages
    if count < 1 then
        return
    end
    page = ((math.floor(tonumber(page) or 1) - 1) % count) + 1
    panel.cardPage = page
    for i = 1, count do
        local shown = pages[i]
        for j = 1, #shown do
            local card = shown[j]
            card:SetShown(i == page)
            if card.title then
                card.title:SetShown(i == page)
            end
        end
    end
    if panel.pageText then
        panel.pageText:SetText(string.format(L["Page %d / %d"], page, count))
    end
end

function GQ.Log:StartPlayStyleIntro(btn)
    local ui = GearQuestForeverDB and GearQuestForeverDB.ui
    if not btn or (ui and ui.playStyleSeen) or btn.introWash then
        return
    end

    local wash = btn:CreateTexture(nil, "OVERLAY")
    wash:SetPoint("TOPLEFT", btn, "TOPLEFT", 5, -4)
    wash:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -5, 4)
    wash:SetColorTexture(1, 0.82, 0.28, 1)
    wash:SetBlendMode("ADD")
    wash:SetAlpha(0)
    btn.introWash = wash
    btn._pulseT = 0
    btn:SetScript("OnUpdate", function(self, elapsed)
        self._pulseT = (self._pulseT or 0) + (elapsed or 0)
        local wave = 0.5 - 0.5 * math.cos(self._pulseT * 1.4)
        wash:SetAlpha(wave * 0.28)
    end)
end

function GQ.Log:DismissPlayStyleIntro()
    GearQuestForeverDB.ui = GearQuestForeverDB.ui or {}
    GearQuestForeverDB.ui.playStyleSeen = true
    local btn = self.frame and self.frame.playStyleBtn
    if not btn then
        return
    end
    btn:SetScript("OnUpdate", nil)
    if btn.introWash then
        btn.introWash:Hide()
    end
end

function GQ.Log:StartTooltipsIntro(btn)
    local ui = GearQuestForeverDB and GearQuestForeverDB.ui
    if not btn or (ui and ui.tooltipsBtnSeen) or btn.introWash then
        return
    end

    local wash = btn:CreateTexture(nil, "OVERLAY")
    wash:SetPoint("TOPLEFT", btn, "TOPLEFT", 5, -4)
    wash:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -5, 4)
    wash:SetColorTexture(1, 0.82, 0.28, 1)
    wash:SetBlendMode("ADD")
    wash:SetAlpha(0)
    btn.introWash = wash
    btn._pulseT = 0
    btn:SetScript("OnUpdate", function(self, elapsed)
        self._pulseT = (self._pulseT or 0) + (elapsed or 0)
        local wave = 0.5 - 0.5 * math.cos(self._pulseT * 1.4)
        wash:SetAlpha(wave * 0.28)
    end)
end

function GQ.Log:DismissTooltipsIntro()
    if GearQuestForeverDB then
        GearQuestForeverDB.ui = GearQuestForeverDB.ui or {}
        GearQuestForeverDB.ui.tooltipsBtnSeen = true
    end
    local btn = self.frame and self.frame.tooltipsBtn
    if not btn then
        return
    end
    btn:SetScript("OnUpdate", nil)
    if btn.introWash then
        btn.introWash:Hide()
    end
end

function GQ.Log:StartTrackIntro(btn)
    local ui = GearQuestForeverDB and GearQuestForeverDB.ui
    if not btn or (ui and ui.trackSeen) then
        if btn and btn.introWash then
            btn.introWash:Hide()
        end
        if btn and btn._trackIntro then
            btn:SetScript("OnUpdate", nil)
            btn._trackIntro = nil
        end
        return
    end
    if not btn.introWash then
        local wash = btn:CreateTexture(nil, "OVERLAY")
        wash:SetPoint("TOPLEFT", btn, "TOPLEFT", 5, -4)
        wash:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -5, 4)
        wash:SetColorTexture(1, 0.82, 0.28, 1)
        wash:SetBlendMode("ADD")
        wash:SetAlpha(0)
        wash:Hide()
        btn.introWash = wash
    end
    -- Greyed-out and hidden buttons still draw child textures. Pulse only
    -- while this button can take a click.
    local active = btn:IsVisible() and btn:IsEnabled()
    if not active then
        btn.introWash:Hide()
        if btn._trackIntro then
            btn:SetScript("OnUpdate", nil)
            btn._trackIntro = nil
        end
        return
    end
    btn.introWash:Show()
    if btn._trackIntro then
        return
    end
    btn._pulseT = btn._pulseT or 0
    btn._trackIntro = true
    local wash = btn.introWash
    btn:SetScript("OnUpdate", function(self, elapsed)
        self._pulseT = (self._pulseT or 0) + (elapsed or 0)
        local wave = 0.5 - 0.5 * math.cos(self._pulseT * 1.4)
        wash:SetAlpha(wave * 0.28)
    end)
end

function GQ.Log:DismissTrackIntro()
    GearQuestForeverDB.ui = GearQuestForeverDB.ui or {}
    GearQuestForeverDB.ui.trackSeen = true
    local btn = self.frame and self.frame.trackBtn
    if not btn then
        return
    end
    btn:SetScript("OnUpdate", nil)
    if btn.introWash then
        btn.introWash:Hide()
    end
end

function GQ.Log:SetPlayStyleFlag(key, enabled)
    GearQuestForeverDB.ui = GearQuestForeverDB.ui or {}
    if enabled then
        GearQuestForeverDB.ui[key] = true
    else
        GearQuestForeverDB.ui[key] = nil
    end
    self._playerRep = nil
    self._playerProf = nil
    self:RefreshPlayStylePanel()
    self:CommitSourceFilter()
    if GQ.CollectGarbageSoon then
        GQ:CollectGarbageSoon()
    end
end

function GQ.Log:SetNoDungeons(enabled)
    if enabled then
        GearQuestForeverDB.ui = GearQuestForeverDB.ui or {}
        GearQuestForeverDB.ui.playDungeonEnjoyer = nil
    end
    self:SetPlayStyleFlag("playNoDungeons", enabled)
end

function GQ.Log:SetDungeonEnjoyer(enabled)
    if enabled then
        GearQuestForeverDB.ui = GearQuestForeverDB.ui or {}
        GearQuestForeverDB.ui.playNoDungeons = nil
    end
    self:SetPlayStyleFlag("playDungeonEnjoyer", enabled)
end

function GQ.Log:SetGetItToday(enabled)
    self._repSnapshot = nil
    self._profSnapshot = nil
    self:SetPlayStyleFlag("playGetItToday", enabled)
    if enabled then
        self:NoteObtainabilityChanged()
    end
end

function GQ.Log:SetManageableDungeons(enabled)
    self:SetPlayStyleFlag("playManageableDungeons", enabled)
end

function GQ.Log:SetBuyIt(enabled)
    self:SetPlayStyleFlag("playBuyIt", enabled)
end

function GQ.Log:SetManageableQuests(enabled)
    self:SetPlayStyleFlag("playManageableQuests", enabled)
end

function GQ.Log:SetTheirCities(enabled)
    self:SetPlayStyleFlag("playTheirCities", enabled)
end

function GQ.Log:SetNoZephras(enabled)
    self:SetPlayStyleFlag("playNoZephras", enabled)
end

function GQ.Log:SetOnlyGuideGear(enabled)
    if GQ.Data and GQ.Data.ClearTopUpgradeCache then
        GQ.Data:ClearTopUpgradeCache()
    end
    self._slotRankCache = nil
    if GQ.Data then
        GQ.Data._gearScoreCache = nil
    end
    self._weaponPool = nil
    self._weaponPoolBand = nil
    self._weaponTrueList = nil
    self._weaponTrueBand = nil
    self:SetPlayStyleFlag("playOnlyGuideGear", enabled)
end

function GQ.Log:SetNoCraftedBoP(enabled)
    self._profSnapshot = nil
    self:SetPlayStyleFlag("playNoCraftedBoP", enabled)
    if enabled then
        self:NoteObtainabilityChanged()
    end
end

function GQ.Log:SetFocusZone(enabled)
    self._focusZoneSeen = self:PlayerZoneName()
    self._focusZoneMatch = nil
    self._focusZoneCacheName = nil
    GearQuestForeverDB.ui = GearQuestForeverDB.ui or {}
    if enabled then
        GearQuestForeverDB.ui.playFocusZone = true
    else
        GearQuestForeverDB.ui.playFocusZone = nil
    end
    self:RefreshPlayStylePanel()
    self:InvalidateSourceFilterCache()
    if GQ.Indicator and GQ.Indicator.ScheduleRebuildCache then
        GQ.Indicator:ScheduleRebuildCache()
    end
    if enabled then
        self:ScheduleFocusZoneRefresh()
    end
    if not enabled or not (self.frame and self.frame:IsShown()) then
        self:ScheduleListRefresh()
    end
    if GQ.CollectGarbageSoon then
        GQ:CollectGarbageSoon()
    end
end

function GQ.Log:UpdatePlayStyleButton()
    local btn = self.frame and self.frame.playStyleBtn
    if not btn then
        return
    end
    if self:PlayStyleActive() then
        btn:SetText(L["Play style*"])
    else
        btn:SetText(L["Play style"])
    end
    GQ:FitButton(btn, 118)
end

function GQ.Log:RefreshPlayStylePanel()
    local panel = self.frame and self.frame.playStylePanel
    if panel and panel.cardPage then
        self:ShowPlayStylePage(panel.cardPage)
    end
    local card = panel and panel.noDungeonsCard
    if card then
        self:SetSimulatorChoiceHighlight(card, self:NoDungeonsEnabled(), 0.35)
    end
    local enjoy = panel and panel.dungeonEnjoyerCard
    if enjoy then
        self:SetSimulatorChoiceHighlight(enjoy, self:DungeonEnjoyerEnabled(), 0.35)
    end
    local today = panel and panel.getItTodayCard
    if today then
        self:SetSimulatorChoiceHighlight(today, self:GetItTodayEnabled(), 0.35)
    end
    local dungeons = panel and panel.manageableDungeonsCard
    if dungeons then
        self:SetSimulatorChoiceHighlight(dungeons, self:ManageableDungeonsEnabled(), 0.35)
    end
    local manage = panel and panel.manageableCard
    if manage then
        self:SetSimulatorChoiceHighlight(manage, self:ManageableQuestsEnabled(), 0.35)
    end
    local buy = panel and panel.buyItCard
    if buy then
        self:SetSimulatorChoiceHighlight(buy, self:BuyItEnabled(), 0.35)
    end
    local focus = panel and panel.focusZoneCard
    if focus then
        self:SetSimulatorChoiceHighlight(focus, self:FocusZoneEnabled(), 0.35)
    end
    local cities = panel and panel.theirCitiesCard
    if cities then
        self:SetSimulatorChoiceHighlight(cities, self:TheirCitiesEnabled(), 0.35)
    end
    local zephras = panel and panel.noZephrasCard
    if zephras then
        self:SetSimulatorChoiceHighlight(zephras, self:NoZephrasEnabled(), 0.35)
    end
    local craftedBoP = panel and panel.noCraftedBoPCard
    if craftedBoP then
        self:SetSimulatorChoiceHighlight(craftedBoP, self:NoCraftedBoPEnabled(), 0.35)
    end
    local guideGear = panel and panel.onlyGuideGearCard
    if guideGear then
        self:SetSimulatorChoiceHighlight(guideGear, self:OnlyGuideGearEnabled(), 0.35)
    end
    self:UpdatePlayStyleButton()
end

function GQ.Log:TogglePlayStylePanel()
    local panel = self.frame and self.frame.playStylePanel
    if not panel then
        return
    end
    if panel:IsShown() then
        panel:Hide()
        return
    end
    if self.statMenu then
        self.statMenu:Hide()
    end
    self:RefreshPlayStylePanel()
    panel:SetFrameStrata("FULLSCREEN_DIALOG")
    panel:SetFrameLevel(300)
    panel:Show()
end

function GQ.Log:LayoutFooterButtons(frame)
    if not frame.trackBtn or not frame.detailBg then
        return
    end

    local chromeLevel = (frame.detailBg:GetFrameLevel() or 1) + 5
    frame.trackBtn:SetParent(frame.detailBg)
    frame.trackBtn:SetFrameLevel(chromeLevel)
    frame.trackBtn:ClearAllPoints()
    frame.trackBtn:SetPoint("BOTTOMLEFT", frame.detailBg, "BOTTOMLEFT", 8, 8)

    if frame.untrackBtn then
        frame.untrackBtn:Hide()
    end

    if frame.mapBtn then
        frame.mapBtn:SetParent(frame.detailBg)
        frame.mapBtn:SetFrameLevel(chromeLevel)
        frame.mapBtn:ClearAllPoints()
        frame.mapBtn:SetPoint("LEFT", frame.trackBtn, "RIGHT", 4, 0)
    end

    self:EnsureOmitButtons(frame)
    if frame.removeBtn then
        frame.removeBtn:SetParent(frame.detailBg)
        frame.removeBtn:SetFrameLevel(chromeLevel)
        frame.removeBtn:ClearAllPoints()
        if frame.mapBtn then
            frame.removeBtn:SetPoint("LEFT", frame.mapBtn, "RIGHT", 4, 0)
        else
            frame.removeBtn:SetPoint("LEFT", frame.trackBtn, "RIGHT", 4, 0)
        end
    end
    if frame.restoreBtn then
        frame.restoreBtn:SetParent(frame.detailBg)
        frame.restoreBtn:SetFrameLevel(chromeLevel)
        frame.restoreBtn:ClearAllPoints()
        frame.restoreBtn:SetPoint("BOTTOMLEFT", frame.detailBg, "BOTTOMLEFT", 8, 8)
    end

    if frame.exitBtn then
        local windowLevel = (frame.gqOuterBorder and frame.gqOuterBorder.GetFrameLevel and frame.gqOuterBorder:GetFrameLevel() or (frame:GetFrameLevel() or 1)) + 2
        frame.exitBtn:SetFrameLevel(windowLevel)
        frame.exitBtn:ClearAllPoints()
        frame.exitBtn:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -CONTENT_RIGHT_GUTTER, FOOTER_BUTTON_Y)
    end

    self:EnsurePlayStyle(frame)
    self:EnsureStatFilter(frame)
    self:PlacePlayStyleButton(frame)
    self:EnsureTooltipsPanel(frame)
    if frame.tooltipsBtn then
        frame.tooltipsBtn:ClearAllPoints()
        frame.tooltipsBtn:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", CONTENT_LEFT + LEFT_COLUMN_WIDTH + COLUMN_GAP, FOOTER_BUTTON_Y)
    end
    self:EnsureHuntsPerSlot(frame)
    self:EnsureArmorTypeButton(frame)
    local offered = self:ArmorTypesOffered()
    local huntsWidth = LEFT_COLUMN_WIDTH
    if frame.huntsPerSlot then
        frame.huntsPerSlot:ClearAllPoints()
        frame.huntsPerSlot:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", CONTENT_LEFT, FOOTER_BUTTON_Y)
    end
    if frame.armorTypeBtn then
        local btn = frame.armorTypeBtn
        if offered then
            btn:Show()
            btn:SetText(self:ArmorFilterNarrowed() and (L["Armor types"] .. "*") or L["Armor types"])
            GQ:FitButton(btn, 108, math.floor(LEFT_COLUMN_WIDTH * 0.42))
            local buttonWidth = btn:GetWidth()
            if buttonWidth < 108 then
                buttonWidth = 108
                btn:SetWidth(buttonWidth)
            end
            huntsWidth = LEFT_COLUMN_WIDTH - GQ.Log.HuntsFooterGap - buttonWidth
            btn:ClearAllPoints()
            btn:SetHeight(22)
            btn:SetFrameStrata(LOG_FRAME_STRATA)
            btn:SetFrameLevel((frame:GetFrameLevel() or 1) + 40)
            btn:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", CONTENT_LEFT + LEFT_COLUMN_WIDTH, FOOTER_BUTTON_Y)
            local textW = btn.GetFontString and btn:GetFontString() and btn:GetFontString():GetStringWidth() or buttonWidth
            local extra = math.ceil(math.max(0, textW - buttonWidth) / 2) + 8
            btn:SetHitRectInsets(-extra, -extra, -8, -8)
        else
            btn:Hide()
            if self.armorMenu then
                self.armorMenu:Hide()
            end
        end
    end
    if frame.huntsPerSlot then
        frame.huntsPerSlot:SetWidth(huntsWidth)
    end
end

function GQ.Log:ApplyPageTab()
    if not self.frame then
        return
    end

    local page = self:GetPageTab()
    if self.frame.logPage then
        if page == "log" then
            self.frame.logPage:Show()
        else
            self.frame.logPage:Hide()
        end
    end
    if self.frame.lookupPage then
        if page == "lookup" then
            self.frame.lookupPage:Show()
        else
            self.frame.lookupPage:Hide()
            if self.frame.lookupBox then
                self.frame.lookupBox:ClearFocus()
            end
        end
    end
    if self.frame.detailEmpty and page ~= "lookup" then
        self.frame.detailEmpty:SetText(L["Select an upgrade to see how to get it."])
    end
    self:PlaceDetailPanel(self.frame)
    if self.frame.detailScroll then
        if page == "log" or page == "lookup" then
            self.frame.detailScroll:Show()
        else
            self.frame.detailScroll:Hide()
        end
        local detailBar = self.frame.detailScroll.GetName and _G[self.frame.detailScroll:GetName() .. "ScrollBar"]
        if page == "log" or page == "lookup" then
            ApplyScrollBarVisibility(self.frame.detailScroll)
        elseif detailBar then
            detailBar:Hide()
        end
    end
    if self.frame.scroll then
        local listBar = self.frame.scroll.GetName and _G[self.frame.scroll:GetName() .. "ScrollBar"]
        if page == "log" then
            self.frame.scroll:Show()
            ApplyScrollBarVisibility(self.frame.scroll)
        else
            if listBar then
                listBar:Hide()
            end
        end
    end
    if self.frame.simPage then
        if page == "simulator" then
            self.frame.simPage:Show()
        else
            self.frame.simPage:Hide()
        end
    end
    if self.frame.settingsPage then
        if page == "settings" then
            self.frame.settingsPage:Show()
            self:RefreshSettings()
            self:LayoutSettingsGeneral(self.frame)
            self:LayoutSettingsCommands(self.frame)
            self:LayoutSettingsCredits(self.frame)
        else
            self.frame.settingsPage:Hide()
        end
    end
    if GQ.Orders and GQ.Orders.ApplyPage then
        GQ.Orders:ApplyPage(self.frame, page)
    end

    if self.frame.playStyleBtn then
        if page == "log" then
            self.frame.playStyleBtn:Show()
        else
            self.frame.playStyleBtn:Hide()
            if self.frame.playStylePanel then
                self.frame.playStylePanel:Hide()
            end
        end
    end
    if self.frame.statFilterBtn then
        if page == "log" then
            self.frame.statFilterBtn:Show()
            self:UpdateStatFilterButton()
        else
            self.frame.statFilterBtn:Hide()
            if self.statMenu then
                self.statMenu:Hide()
            end
        end
        self:PlacePlayStyleButton(self.frame)
    end
    if self.frame.tooltipsBtn then
        if page == "log" then
            self.frame.tooltipsBtn:Show()
        else
            self.frame.tooltipsBtn:Hide()
            if self.frame.tooltipsPanel then
                self.frame.tooltipsPanel:Hide()
            end
        end
    end
    -- Simulation changes the class without opening the window again.
    -- The hunts bar and Armor types button follow that class here.
    self:LayoutFooterButtons(self.frame)
    if self.frame.huntsPerSlot then
        if page == "log" then
            self.frame.huntsPerSlot:Show()
        else
            self.frame.huntsPerSlot:Hide()
        end
    end
    if self.frame.armorTypeBtn then
        if page == "log" and self:ArmorTypesOffered() then
            self.frame.armorTypeBtn:Show()
            self:UpdateArmorTypeButton()
        else
            self.frame.armorTypeBtn:Hide()
            if self.armorMenu then
                self.armorMenu:Hide()
            end
        end
    end

    self:UpdatePageTabVisuals()
    self:UpdateFooterButtons()
    self:UpdateContextStatus()
    if page == "log" then
        self:UpdateSpecButton()
    elseif self.frame.tabSpecControl then
        self.frame.tabSpecControl:Hide()
    end
    if self.UpdateSimClassRowArt then
        self:UpdateSimClassRowArt()
    end
end

function GQ.Log:LayoutListTabs(frame)
    local tabBar = frame and frame.tabBar
    if not tabBar then
        return
    end
    local specs = {
        { "tabActive", "GearQuestLogTabActive", L["Active"], "active" },
        { "tabCompleted", "GearQuestLogTabCompleted", L["Completed"], "completed" },
        { "tabRemoved", "GearQuestLogTabRemoved", L["Removed"], "removed" },
        { "tabTracked", "GearQuestLogTabTracked", L["Tracked"], "tracked" },
    }
    tabBar:SetWidth(FILTER_TAB_WIDTH * #specs + LIST_TAB_GAP * (#specs - 1))
    local current = self:GetListTab()
    local prev
    for i = 1, #specs do
        local key, name, label, tab = specs[i][1], specs[i][2], specs[i][3], specs[i][4]
        local btn = frame[key]
        if not btn then
            btn = CreateGoldTab(tabBar, name, label, FILTER_TAB_WIDTH)
            btn:SetScript("OnClick", function()
                local log = _G.GearQuest and _G.GearQuest.Log
                if log then
                    log:HideSpecPicker()
                    log:SetListTab(tab)
                end
            end)
            frame[key] = btn
        else
            btn:SetWidth(FILTER_TAB_WIDTH)
            local fs = btn:GetFontString()
            if fs then
                fs:SetText(label)
            end
        end
        btn:ClearAllPoints()
        if prev then
            btn:SetPoint("TOPLEFT", prev, "TOPRIGHT", LIST_TAB_GAP, 0)
        else
            btn:SetPoint("TOPLEFT", tabBar, "TOPLEFT", 0, 0)
        end
        StyleGoldTab(btn, current == tab)
        prev = btn
    end
end

function GQ.Log:EnsureTabBar(frame)
    local pageBar = self:EnsurePageBar(frame)
    self:EnsureLogPages(frame)

    if not frame.tabBar then
        local tabBar = CreateFrame("Frame", nil, pageBar)
        tabBar:SetHeight(TAB_HEIGHT)
        tabBar:SetPoint("TOPLEFT", pageBar, "TOPLEFT", FILTER_TAB_LEFT, 0)
        frame.tabBar = tabBar
        tabBar.tabGroup = tabBar
    else
        if frame.tabBar:GetParent() ~= pageBar then
            frame.tabBar:SetParent(pageBar)
        end
        frame.tabBar:ClearAllPoints()
        frame.tabBar:SetPoint("TOPLEFT", pageBar, "TOPLEFT", FILTER_TAB_LEFT, 0)
    end
    self:LayoutListTabs(frame)

    self:EnsureSourceFilter(frame)
    self:EnsureSimulatorPage(frame)
    self:EnsureSettingsPage(frame)
    self:LayoutMainWindow(frame)
    self:UpdateTabVisuals()
end

function GQ.Log.ApplyFilterButtonFont(fs)
    if not fs then
        return
    end
    local btn = GQ.Log.frame and GQ.Log.frame.sourceFilterBtn
    local buttonText = btn and btn.GetFontString and btn:GetFontString()
    local font, size, flags
    if buttonText then
        font, size, flags = buttonText:GetFont()
    end
    if (not font or not size) and _G.GameFontHighlight then
        font, size, flags = _G.GameFontHighlight:GetFont()
    end
    if font and size then
        GQ:SetLocaleFont(fs, font, size, flags)
    end
end

-- The pad does not move the mouse. While it owns the log, its focus on a
-- filter row or inside that row's flyout counts as hovering there.
function GQ.Log:PadFocusWithin(row, flyout)
    local focus = self._padNavOwned and self._padFocus
    if not focus then
        return false
    end
    if focus == row then
        return true
    end
    local node = focus
    while node do
        if node == flyout then
            return true
        end
        node = node.GetParent and node:GetParent()
    end
    return false
end

function GQ.Log.MouseOverFilterRow(check)
    if not check or not check.IsShown or not check:IsShown() or not check.IsMouseOver then
        return false
    end
    local right = 12
    if check.label and check.label.GetStringWidth then
        right = (check.label:GetStringWidth() or 0) + 20
        if check.sourceIcon then
            right = right + (check.sourceIcon:GetWidth() or 18) + 4
        end
    end
    local ok, over = pcall(function()
        return check:IsMouseOver(3, 3, 4, right)
    end)
    if ok then
        return over and true or false
    end
    return check:IsMouseOver() and true or false
end

function GQ.Log:AnySlotExpanded()
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    local slots = classFile and GQ.Data and GQ.Data.GetSlotsForClass and GQ.Data:GetSlotsForClass(classFile)
    if not slots then
        return false
    end
    for _, slotName in ipairs(slots) do
        if not self:IsSlotCollapsed(slotName) then
            return true
        end
    end
    return false
end

function GQ.Log:UpdateCollapseAllButton()
    local btn = self.frame and self.frame.collapseAllBtn
    if not btn then
        return
    end
    if self:AnySlotExpanded() then
        btn:SetText(L["Collapse"])
    else
        btn:SetText(L["Expand"])
    end
    local label = btn.GetFontString and btn:GetFontString()
    local textWidth = label and label.GetStringWidth and label:GetStringWidth() or 0
    local width = math.ceil(textWidth + 24)
    if width < 58 then
        width = 58
    end
    btn:SetWidth(width)
end

function GQ.Log:ToggleAllSlotsCollapsed()
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    local slots = classFile and GQ.Data and GQ.Data.GetSlotsForClass and GQ.Data:GetSlotsForClass(classFile)
    if not slots then
        return
    end
    local collapse = self:AnySlotExpanded()
    for _, slotName in ipairs(slots) do
        self:SetSlotCollapsed(slotName, collapse)
    end
    self:Refresh()
end

function GQ.Log:UpdateSourceFilterButton()
    local btn = self.frame and self.frame.sourceFilterBtn
    if not btn then
        return
    end
    if self:SourceFilterActive() then
        btn:SetText(L["Filter*"])
    else
        btn:SetText(L["Filter"])
    end
end

function GQ.Log:EnsureSourceFilter(frame)
    local pageBar = frame.pageBar or frame.tabBar and frame.tabBar:GetParent()
    if not pageBar then
        return
    end

    if not frame.sourceFilterBtn then
        local btn = CreateFrame("Button", "GearQuestSourceFilterButton", frame.logPage or pageBar, "UIPanelButtonTemplate")
        btn:SetSize(FILTER_BUTTON_WIDTH, 22)
        btn:SetText(L["Filter"])
        btn:SetScript("OnClick", function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log then
                log:ToggleSourceFilterMenu()
            end
        end)
        frame.sourceFilterBtn = btn
    else
        self:RepositionSpecButton(frame)
    end

    if not frame.collapseAllBtn then
        local collapse = CreateFrame("Button", "GearQuestCollapseAllButton", frame.logPage or pageBar, "UIPanelButtonTemplate")
        collapse:SetSize(78, 22)
        collapse:SetText(L["Collapse"])
        collapse:SetScript("OnClick", function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log then
                log:ToggleAllSlotsCollapsed()
            end
        end)
        frame.collapseAllBtn = collapse
        self:RepositionSpecButton(frame)
    end

    if frame.sourceFilterMenu then
        self:UpdateSourceFilterButton()
        return
    end

    local menu = CreateFrame("Frame", "GearQuestSourceFilterMenu", frame, "BackdropTemplate")
    menu:SetFrameStrata("TOOLTIP")
    menu:SetFrameLevel(50)
    menu:EnableMouse(true)
    menu:EnableMouseWheel(true)
    -- Unsourced sits under a divider, so the menu is one gap taller.
    menu:SetSize(200, 12 + (#SOURCE_FILTERS * 20) + 16 + 66)
    menu:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    if menu.SetBackdropColor then
        menu:SetBackdropColor(0.07, 0.06, 0.05, 1)
    end
    if menu.SetBackdropBorderColor then
        menu:SetBackdropBorderColor(0.78, 0.72, 0.58, 1)
    end
    menu:SetPoint("TOPRIGHT", frame.sourceFilterBtn, "BOTTOMRIGHT", 0, -2)
    menu:Hide()
    menu:SetScript("OnEnter", HideItemTooltip)
    local catcher = CreateFrame("Frame", "GearQuestSourceFilterCatcher", UIParent)
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("FULLSCREEN_DIALOG")
    catcher:EnableMouse(true)
    catcher:Hide()
    catcher:SetScript("OnMouseDown", function()
        menu:Hide()
    end)
    menu.catcher = catcher

    menu:SetScript("OnShow", function(self)
        HideItemTooltip()
        self:SetFrameStrata("TOOLTIP")
        self:SetFrameLevel(50)
        if self.catcher then
            self.catcher:Show()
        end
    end)
    menu:SetScript("OnHide", function(self)
        if self.profBranch then
            self.profBranch:Hide()
        end
        if self.dungeonBranch then
            self.dungeonBranch:Hide()
        end
        if self.trashBranch then
            self.trashBranch:Hide()
        end
        if self.vendorBranch then
            self.vendorBranch:Hide()
        end
        if self.catcher then
            self.catcher:Hide()
        end
    end)
    frame.sourceFilterMenu = menu

    local branch = CreateFrame("Frame", "GearQuestProfessionFilterBranch", menu, "BackdropTemplate")
    branch:SetFrameStrata("TOOLTIP")
    branch:SetFrameLevel(60)
    branch:EnableMouse(true)
    branch:SetSize(168, 28)
    branch:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    if branch.SetBackdropColor then
        branch:SetBackdropColor(0.07, 0.06, 0.05, 1)
    end
    if branch.SetBackdropBorderColor then
        branch:SetBackdropBorderColor(0.78, 0.72, 0.58, 1)
    end
    if branch.SetClampedToScreen then
        branch:SetClampedToScreen(true)
    end
    branch:Hide()
    branch.rows = {}
    branch.empty = branch:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    GQ.Log.ApplyFilterButtonFont(branch.empty)
    branch.empty:SetPoint("LEFT", branch, "LEFT", 12, 0)
    branch.empty:SetText(L["No profession hunts"])
    branch:SetScript("OnEnter", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log._profBranchHot = true
            log._profHideGen = (log._profHideGen or 0) + 1
        end
        HideItemTooltip()
    end)
    branch:SetScript("OnLeave", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log._profBranchHot = false
            log:ScheduleHideProfessionBranch()
        end
    end)
    menu.profBranch = branch
    self:CreateDungeonFilterBranch(menu)
    self:CreateTrashFilterBranch(menu)
    self:CreateVendorFilterBranch(menu)
    self:CreateQuestFilterBranch(menu)

    local function draftSources()
        local log = _G.GearQuest and _G.GearQuest.Log
        if not log then
            return nil
        end
        return log._filterDraft or log:CopyFilterDraft()
    end

    local selectBtn = CreateFrame("Button", nil, menu, "UIPanelButtonTemplate")
    selectBtn:SetHeight(22)
    selectBtn:SetText(L["Deselect all"])
    selectBtn:SetPoint("TOPLEFT", menu, "TOPLEFT", 10, -8)
    selectBtn:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -10, -8)
    selectBtn:SetScript("OnClick", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if not log then
            return
        end
        local draft = log._filterDraft or log:CopyFilterDraft()
        local allOn = log:FilterDraftAllOn(draft)
        log:SetFilterDraftAll(draft, allOn)
        if allOn then
            if menu.profBranch then
                menu.profBranch:Hide()
            end
            if menu.dungeonBranch then
                menu.dungeonBranch:Hide()
            end
            if menu.trashBranch then
                menu.trashBranch:Hide()
            end
            if menu.vendorBranch then
                menu.vendorBranch:Hide()
            end
            if menu.questBranch then
                menu.questBranch:Hide()
            end
        end
        if menu.sync then
            menu.sync()
        end
        if not allOn then
            if menu.profBranch and menu.profBranch:IsShown() then
                log:PopulateProfessionBranch(menu)
            end
            if menu.dungeonBranch and menu.dungeonBranch:IsShown() then
                log:PopulateDungeonBranch(menu)
            end
            if menu.trashBranch and menu.trashBranch:IsShown() then
                log:PopulateTrashBranch(menu)
            end
            if menu.vendorBranch and menu.vendorBranch:IsShown() then
                log:PopulateVendorBranch(menu)
            end
            if menu.questBranch and menu.questBranch:IsShown() then
                log:PopulateQuestBranch(menu)
            end
        end
    end)
    menu.selectBtn = selectBtn

    local previous
    local menuWidth = 200
    for _, opt in ipairs(SOURCE_FILTERS) do
        local check = CreateFrame("CheckButton", nil, menu, "UICheckButtonTemplate")
        check:SetSize(22, 22)
        if opt.id == "unsourced" and previous then
            menu._unsourcedAbove = previous
            check:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -14)
        elseif previous then
            check:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, 2)
        else
            check:SetPoint("TOPLEFT", menu, "TOPLEFT", 8, -36)
        end
        check.sourceId = opt.id
        local icon = check:CreateTexture(nil, "ARTWORK")
        icon:SetSize(18, 18)
        icon:SetPoint("LEFT", check, "RIGHT", 1, 0)
        check.sourceIcon = icon
        if GQ.Pins and GQ.Pins.ApplyIcon then
            GQ.Pins:ApplyIcon(icon, opt.id)
        end
        local label = check:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        GQ.Log.ApplyFilterButtonFont(label)
        label:SetPoint("LEFT", icon, "RIGHT", 3, 0)
        label:SetText(L[opt.label] or opt.label)
        check.label = label
        local iconPad = (icon:GetWidth() or 18) + 4
        local rowWidth = 40 + iconPad + (label:GetStringWidth() or 90)
        if rowWidth > menuWidth then
            menuWidth = rowWidth
        end
        check:SetHitRectInsets(0, -((label:GetStringWidth() or 90) + iconPad + 8), -2, -2)
        check:SetScript("OnEnter", function(self)
            HideItemTooltip()
            local log = _G.GearQuest and _G.GearQuest.Log
            if not log then
                return
            end
            if self.sourceId == "profession" then
                log:ShowProfessionBranch(self)
                log:DismissQuestBranch()
                log._vendorRowHot = false
                log._vendorBranchHot = false
                log._vendorLeaveAt = nil
                if menu.dungeonBranch then
                    menu.dungeonBranch:Hide()
                end
                if menu.trashBranch then
                    menu.trashBranch:Hide()
                end
                if menu.vendorBranch then
                    menu.vendorBranch:Hide()
                end
            elseif self.sourceId == "boss_drop" then
                log:ShowDungeonBranch(self)
                log:DismissQuestBranch()
                log._profRowHot = false
                log._profBranchHot = false
                log._profLeaveAt = nil
                log._trashRowHot = false
                log._trashBranchHot = false
                log._trashLeaveAt = nil
                log._vendorRowHot = false
                log._vendorBranchHot = false
                log._vendorLeaveAt = nil
                if menu.profBranch then
                    menu.profBranch:Hide()
                end
                if menu.trashBranch then
                    menu.trashBranch:Hide()
                end
                if menu.vendorBranch then
                    menu.vendorBranch:Hide()
                end
            elseif self.sourceId == "raid_trash" then
                log:ShowTrashBranch(self)
                log:DismissQuestBranch()
                log._profRowHot = false
                log._profBranchHot = false
                log._profLeaveAt = nil
                log._dungeonRowHot = false
                log._dungeonBranchHot = false
                log._dungeonLeaveAt = nil
                log._vendorRowHot = false
                log._vendorBranchHot = false
                log._vendorLeaveAt = nil
                if menu.profBranch then
                    menu.profBranch:Hide()
                end
                if menu.dungeonBranch then
                    menu.dungeonBranch:Hide()
                end
                if menu.vendorBranch then
                    menu.vendorBranch:Hide()
                end
            elseif self.sourceId == "vendor" then
                log:ShowVendorBranch(self)
                log:DismissQuestBranch()
                log._profRowHot = false
                log._profBranchHot = false
                log._profLeaveAt = nil
                log._dungeonRowHot = false
                log._dungeonBranchHot = false
                log._dungeonLeaveAt = nil
                log._trashRowHot = false
                log._trashBranchHot = false
                log._trashLeaveAt = nil
                if menu.profBranch then
                    menu.profBranch:Hide()
                end
                if menu.dungeonBranch then
                    menu.dungeonBranch:Hide()
                end
                if menu.trashBranch then
                    menu.trashBranch:Hide()
                end
            elseif self.sourceId == "quest_reward" then
                log:ShowQuestBranch(self)
                log._profRowHot = false
                log._profBranchHot = false
                log._profLeaveAt = nil
                log._dungeonRowHot = false
                log._dungeonBranchHot = false
                log._dungeonLeaveAt = nil
                log._trashRowHot = false
                log._trashBranchHot = false
                log._trashLeaveAt = nil
                log._vendorRowHot = false
                log._vendorBranchHot = false
                log._vendorLeaveAt = nil
                if menu.profBranch then
                    menu.profBranch:Hide()
                end
                if menu.dungeonBranch then
                    menu.dungeonBranch:Hide()
                end
                if menu.trashBranch then
                    menu.trashBranch:Hide()
                end
                if menu.vendorBranch then
                    menu.vendorBranch:Hide()
                end
            else
                log:DismissQuestBranch()
                log._profRowHot = false
                log._profBranchHot = false
                log._profLeaveAt = nil
                log._dungeonRowHot = false
                log._dungeonBranchHot = false
                log._dungeonLeaveAt = nil
                log._trashRowHot = false
                log._trashBranchHot = false
                log._trashLeaveAt = nil
                log._vendorRowHot = false
                log._vendorBranchHot = false
                log._vendorLeaveAt = nil
                if menu.profBranch then
                    menu.profBranch:Hide()
                end
                if menu.dungeonBranch then
                    menu.dungeonBranch:Hide()
                end
                if menu.trashBranch then
                    menu.trashBranch:Hide()
                end
                if menu.vendorBranch then
                    menu.vendorBranch:Hide()
                end
            end
        end)
        check:SetScript("OnLeave", function(self)
            local log = _G.GearQuest and _G.GearQuest.Log
            if log and self.sourceId == "profession" then
                log._profRowHot = false
                log:ScheduleHideProfessionBranch()
            elseif log and self.sourceId == "boss_drop" then
                log._dungeonRowHot = false
                log:ScheduleHideDungeonBranch()
            elseif log and self.sourceId == "raid_trash" then
                log._trashRowHot = false
                log:ScheduleHideTrashBranch()
            elseif log and self.sourceId == "vendor" then
                log._vendorRowHot = false
                log:ScheduleHideVendorBranch()
            elseif log and self.sourceId == "quest_reward" then
                log._questRowHot = false
                log:ScheduleHideQuestBranch()
            end
        end)
        check:SetScript("OnClick", function(self)
            local log = _G.GearQuest and _G.GearQuest.Log
            local draft = draftSources()
            if not log or not draft then
                return
            end
            if self:GetChecked() then
                draft.sources[self.sourceId] = nil
            else
                draft.sources[self.sourceId] = true
            end
            if self.sourceId == "profession" then
                log:SyncProfessionRowLabel(self)
                log:ShowProfessionBranch(self)
            elseif self.sourceId == "boss_drop" then
                log:SyncBossDropRowLabel(self)
                log:ShowDungeonBranch(self)
            elseif self.sourceId == "raid_trash" then
                log:SyncTrashRowLabel(self)
                log:ShowTrashBranch(self)
            elseif self.sourceId == "vendor" then
                log:SyncVendorRowLabel(self)
                log:ShowVendorBranch(self)
            elseif self.sourceId == "quest_reward" then
                log:SyncQuestRowLabel(self)
                log:ShowQuestBranch(self)
            end
            log:SyncSourceSelectButton(menu)
        end)
        if opt.id == "profession" then
            menu.profRow = check
        elseif opt.id == "boss_drop" then
            menu.bossRow = check
        elseif opt.id == "raid_trash" then
            menu.trashRow = check
        elseif opt.id == "vendor" then
            menu.vendorRow = check
        elseif opt.id == "quest_reward" then
            menu.questRow = check
        end
        previous = check
    end
    menu:SetWidth(menuWidth + 32)
    if menu._unsourcedAbove then
        local rule = menu.unsourcedRule
        if not rule then
            rule = menu:CreateTexture(nil, "ARTWORK")
            rule:SetHeight(1)
            rule:SetColorTexture(0.62, 0.54, 0.36, 1)
            menu.unsourcedRule = rule
        end
        rule:ClearAllPoints()
        rule:SetPoint("TOPLEFT", menu._unsourcedAbove, "BOTTOMLEFT", 2, -6)
        rule:SetPoint("TOPRIGHT", menu._unsourcedAbove, "BOTTOMLEFT", (menu:GetWidth() or menuWidth) - 28, -6)
    end

    local applyBtn = CreateFrame("Button", nil, menu, "UIPanelButtonTemplate")
    applyBtn:SetHeight(22)
    applyBtn:SetText(L["Apply filter"])
    applyBtn:SetPoint("BOTTOMLEFT", menu, "BOTTOMLEFT", 10, 10)
    applyBtn:SetPoint("BOTTOMRIGHT", menu, "BOTTOMRIGHT", -10, 10)
    applyBtn:SetScript("OnClick", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log:ApplyFilterDraft()
        end
    end)
    menu.applyBtn = applyBtn
    applyBtn:SetEnabled(false)

    menu:SetScript("OnUpdate", function(self)
        local log = _G.GearQuest and _G.GearQuest.Log
        if not log then
            return
        end
        local function watch(flyout, row, leaveKey, rowHotKey, branchHotKey)
            if not flyout or not flyout:IsShown() then
                return
            end
            local overBranch = flyout.IsMouseOver and flyout:IsMouseOver(10, 10, 10, 10)
            if GQ.Log.MouseOverFilterRow(row) or overBranch or log:PadFocusWithin(row, flyout) then
                log[leaveKey] = nil
                log[rowHotKey] = true
                return
            end
            if not log[leaveKey] then
                log[leaveKey] = GetTime()
                return
            end
            if GetTime() - log[leaveKey] > 0.2 then
                log[rowHotKey] = false
                log[branchHotKey] = false
                log[leaveKey] = nil
                flyout:Hide()
            end
        end
        watch(self.profBranch, self.profRow, "_profLeaveAt", "_profRowHot", "_profBranchHot")
        watch(self.dungeonBranch, self.bossRow, "_dungeonLeaveAt", "_dungeonRowHot", "_dungeonBranchHot")
        watch(self.trashBranch, self.trashRow, "_trashLeaveAt", "_trashRowHot", "_trashBranchHot")
        watch(self.vendorBranch, self.vendorRow, "_vendorLeaveAt", "_vendorRowHot", "_vendorBranchHot")
        watch(self.questBranch, self.questRow, "_questLeaveAt", "_questRowHot", "_questBranchHot")
    end)

    menu.sync = function()
        local log = GQ.Log
        local draft = log._filterDraft or log:CopyFilterDraft()
        local kids = { menu:GetChildren() }
        for _, childBtn in ipairs(kids) do
            if childBtn.sourceId then
                childBtn:SetChecked(not draft.sources[childBtn.sourceId])
                if childBtn.sourceId == "profession" then
                    GQ.Log:SyncProfessionRowLabel(childBtn)
                elseif childBtn.sourceId == "boss_drop" then
                    GQ.Log:SyncBossDropRowLabel(childBtn)
                elseif childBtn.sourceId == "raid_trash" then
                    GQ.Log:SyncTrashRowLabel(childBtn)
                elseif childBtn.sourceId == "vendor" then
                    GQ.Log:SyncVendorRowLabel(childBtn)
                elseif childBtn.sourceId == "quest_reward" then
                    GQ.Log:SyncQuestRowLabel(childBtn)
                end
            end
        end
        GQ.Log:SyncSourceSelectButton(menu)
    end
    self:UpdateSourceFilterButton()
end

function GQ.Log:FilterDraftAllOn(draft)
    draft = draft or self._filterDraft or self:CopyFilterDraft()
    local sources = draft.sources or {}
    for _, opt in ipairs(SOURCE_FILTERS) do
        if sources[opt.id] then
            return false
        end
    end
    local profs = draft.professions or {}
    for i = 1, #PROFESSION_FILTERS do
        if profs[PROFESSION_FILTERS[i]] then
            return false
        end
    end
    local dungeons = draft.dungeons or {}
    local catalog = self.DUNGEON_FILTERS or {}
    for i = 1, #catalog do
        if dungeons[catalog[i]] then
            return false
        end
    end
    local trash = draft.trashDungeons or {}
    for i = 1, #catalog do
        if trash[catalog[i]] then
            return false
        end
    end
    local vendors = draft.vendors or {}
    local vendorKinds = self.VENDOR_KINDS or {}
    for i = 1, #vendorKinds do
        if vendors[vendorKinds[i].id] then
            return false
        end
    end
    local quests = draft.quests or {}
    local questKinds = self.QUEST_KINDS or {}
    for i = 1, #questKinds do
        if quests[questKinds[i].id] then
            return false
        end
    end
    return true
end

function GQ.Log:SetFilterDraftAll(draft, hidden)
    draft.sources = draft.sources or {}
    for _, opt in ipairs(SOURCE_FILTERS) do
        if hidden then
            draft.sources[opt.id] = true
        else
            draft.sources[opt.id] = nil
        end
    end
    draft.professions = draft.professions or {}
    for i = 1, #PROFESSION_FILTERS do
        local name = PROFESSION_FILTERS[i]
        if hidden then
            draft.professions[name] = true
        else
            draft.professions[name] = nil
        end
    end
    draft.dungeons = draft.dungeons or {}
    local catalog = self.DUNGEON_FILTERS or {}
    for i = 1, #catalog do
        local name = catalog[i]
        if hidden then
            draft.dungeons[name] = true
        else
            draft.dungeons[name] = nil
        end
    end
    draft.trashDungeons = draft.trashDungeons or {}
    for i = 1, #catalog do
        local trashName = catalog[i]
        if hidden then
            draft.trashDungeons[trashName] = true
        else
            draft.trashDungeons[trashName] = nil
        end
    end
    draft.vendors = draft.vendors or {}
    local vendorKinds = self.VENDOR_KINDS or {}
    for i = 1, #vendorKinds do
        local kind = vendorKinds[i].id
        if hidden then
            draft.vendors[kind] = true
        else
            draft.vendors[kind] = nil
        end
    end
    draft.quests = draft.quests or {}
    local questKinds = self.QUEST_KINDS or {}
    for i = 1, #questKinds do
        local questKind = questKinds[i].id
        if hidden then
            draft.quests[questKind] = true
        else
            draft.quests[questKind] = nil
        end
    end
end

function GQ.Log:SyncSourceSelectButton(menu)
    local btn = menu and menu.selectBtn
    if not btn then
        self:RefreshApplyFilterButtons()
        return
    end
    local allOn = self:FilterDraftAllOn()
    btn:SetText(allOn and L["Deselect all"] or L["Select all"])
    self:RefreshApplyFilterButtons()
end

function GQ.Log:FilterBranchAnchor(check)
    if check and check.branchArrow and check.branchArrow:IsShown() then
        return check.branchArrow
    end
    if check and check.label then
        return check.label
    end
    return check
end

function GQ.Log:SyncFilterBranchMark(check, name)
    if not check or not check.label or not name then
        return
    end
    local text = GQ.TX(name)
    if check.sourceId and self:SourceBranchNarrowed(check.sourceId) then
        text = text .. "*"
    end
    check.label:SetText(text)
    if not check.branchArrow then
        local arrow = check:CreateTexture(nil, "OVERLAY")
        arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
        arrow:SetSize(12, 15)
        arrow:SetBlendMode("ADD")
        -- The gold chevron sits in the middle of that button. Crop to it and
        -- turn the downward tip to the right. Black around the chevron adds nothing.
        local left, right = 8 / 32, 23 / 32
        local top, bottom = 10 / 32, 22 / 32
        arrow:SetTexCoord(right, top, left, top, right, bottom, left, bottom)
        arrow:SetPoint("LEFT", check.label, "RIGHT", 2, 0)
        check.branchArrow = arrow
    end
    if check:GetChecked() then
        check.branchArrow:Show()
    else
        check.branchArrow:Hide()
    end
    local iconPad = check.sourceIcon and ((check.sourceIcon:GetWidth() or 18) + 4) or 0
    local arrowPad = check.branchArrow:IsShown() and 16 or 0
    local textW = check.label:GetStringWidth() or 90
    check:SetHitRectInsets(0, -(textW + iconPad + arrowPad + 8), -2, -2)
    local menu = self.frame and self.frame.sourceFilterMenu
    if menu then
        local needed = 40 + iconPad + textW + arrowPad
        if needed > (menu:GetWidth() or 0) then
            menu:SetWidth(needed)
        end
    end
end

function GQ.Log:SyncProfessionRowLabel(check)
    self:SyncFilterBranchMark(check, L["Profession"])
end

function GQ.Log:EnsureBranchSelectButton(branch)
    if not branch then
        return nil
    end
    if branch.selectBtn then
        return branch.selectBtn
    end
    local btn = CreateFrame("Button", nil, branch, "UIPanelButtonTemplate")
    btn:SetHeight(22)
    btn:SetPoint("TOPLEFT", branch, "TOPLEFT", 8, -6)
    btn:SetPoint("TOPRIGHT", branch, "TOPRIGHT", -8, -6)
    btn:SetScript("OnEnter", function()
        HideItemTooltip()
    end)
    btn:SetScript("OnClick", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log:ToggleBranchSelectAll(branch)
        end
    end)
    branch.selectBtn = btn
    if not branch.applyBtn then
        local apply = CreateFrame("Button", nil, branch, "UIPanelButtonTemplate")
        apply:SetHeight(22)
        apply:SetPoint("BOTTOMLEFT", branch, "BOTTOMLEFT", 8, 8)
        apply:SetPoint("BOTTOMRIGHT", branch, "BOTTOMRIGHT", -8, 8)
        apply:SetText(L["Apply filter"])
        apply:SetEnabled(false)
        apply:SetScript("OnEnter", function()
            HideItemTooltip()
        end)
        apply:SetScript("OnClick", function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log then
                log:ApplyFilterDraft()
            end
        end)
        branch.applyBtn = apply
    end
    return btn
end

function GQ.Log:AnchorBranchCheck(branch, row, index)
    row:ClearAllPoints()
    if index == 1 and branch.selectBtn then
        row:SetPoint("TOPLEFT", branch.selectBtn, "BOTTOMLEFT", 0, -2)
    elseif index == 1 then
        row:SetPoint("TOPLEFT", branch, "TOPLEFT", 8, -6)
    else
        row:SetPoint("TOPLEFT", branch.rows[index - 1], "BOTTOMLEFT", 0, 2)
    end
end

function GQ.Log:SyncBranchSelectLabel(branch, hidden, keys)
    local btn = self:EnsureBranchSelectButton(branch)
    if not btn then
        return
    end
    if not keys or #keys == 0 then
        btn:Hide()
        return
    end
    btn:Show()
    hidden = hidden or {}
    local allOn = true
    for i = 1, #keys do
        if hidden[keys[i]] then
            allOn = false
            break
        end
    end
    btn:SetText(allOn and L["Deselect all"] or L["Select all"])
    self:RefreshBranchParentStar(branch)
end

function GQ.Log:SourceBranchNarrowed(sourceId)
    local draft = self._filterDraft
    if sourceId == "profession" then
        local hidden = (draft and draft.professions) or self:GetHiddenProfessions()
        for _ in pairs(hidden) do
            return true
        end
    elseif sourceId == "boss_drop" then
        local hidden = (draft and draft.dungeons) or self:GetHiddenDungeons()
        local reachable = self:ReachableBossDungeons()
        for i = 1, #reachable do
            if hidden[reachable[i]] then
                return true
            end
        end
    elseif sourceId == "raid_trash" then
        local hidden = (draft and draft.trashDungeons) or self:GetHiddenTrashDungeons()
        local reachable = self:ReachableTrashDungeons()
        for i = 1, #reachable do
            if hidden[reachable[i]] then
                return true
            end
        end
    elseif sourceId == "vendor" then
        local hidden = (draft and draft.vendors) or self:GetHiddenVendors()
        local kinds = self.VENDOR_KINDS or {}
        for i = 1, #kinds do
            if hidden[kinds[i].id] then
                return true
            end
        end
    elseif sourceId == "quest_reward" then
        local hidden = (draft and draft.quests) or self:GetHiddenQuests()
        local kinds = self.QUEST_KINDS or {}
        for i = 1, #kinds do
            if hidden[kinds[i].id] then
                return true
            end
        end
    end
    return false
end

function GQ.Log:RefreshBranchParentStar(branch)
    local menu = self.frame and self.frame.sourceFilterMenu
    if not menu or not branch then
        return
    end
    if branch == menu.profBranch then
        self:SyncProfessionRowLabel(menu.profRow)
    elseif branch == menu.dungeonBranch then
        self:SyncBossDropRowLabel(menu.bossRow)
    elseif branch == menu.trashBranch then
        self:SyncTrashRowLabel(menu.trashRow)
    elseif branch == menu.vendorBranch then
        self:SyncVendorRowLabel(menu.vendorRow)
    elseif branch == menu.questBranch then
        self:SyncQuestRowLabel(menu.questRow)
    end
end

function GQ.Log:ToggleBranchSelectAll(branch)
    local keys = branch and branch._selectKeys
    local bucketName = branch and branch._selectBucket
    local refill = branch and branch._selectRefill
    if not keys or not bucketName or not refill then
        return
    end
    local draft = self._filterDraft or self:CopyFilterDraft()
    draft[bucketName] = draft[bucketName] or {}
    local bucket = draft[bucketName]
    local allOn = true
    for i = 1, #keys do
        if bucket[keys[i]] then
            allOn = false
            break
        end
    end
    for i = 1, #keys do
        if allOn then
            bucket[keys[i]] = true
        else
            bucket[keys[i]] = nil
        end
    end
    local menu = self.frame and self.frame.sourceFilterMenu
    refill(self, menu)
    self:SyncSourceSelectButton(menu)
end

function GQ.Log:RememberBranchSelection(branch, bucketName, refill, keys, hidden)
    branch._selectBucket = bucketName
    branch._selectRefill = refill
    branch._selectKeys = keys
    self:SyncBranchSelectLabel(branch, hidden, keys)
    self:RefreshApplyFilterButtons()
end

function GQ.Log:PopulateProfessionBranch(menu)
    local branch = menu and menu.profBranch
    if not branch then
        return
    end
    self:EnsureBranchSelectButton(branch)
    local names = self:GetBisProfessionNames()
    local draft = self._filterDraft or self:CopyFilterDraft()
    local hidden = draft.professions
    local width = 168
    for i, name in ipairs(names) do
        local row = branch.rows[i]
        if not row then
            row = CreateFrame("CheckButton", nil, branch, "UICheckButtonTemplate")
            row:SetSize(22, 22)
            local icon = row:CreateTexture(nil, "ARTWORK")
            icon:SetSize(16, 16)
            icon:SetPoint("LEFT", row, "RIGHT", 2, 0)
            row.kindIcon = icon
            local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            GQ.Log.ApplyFilterButtonFont(label)
            label:SetPoint("LEFT", icon, "RIGHT", 2, 0)
            row.label = label
            row:SetScript("OnEnter", function()
                HideItemTooltip()
                local log = _G.GearQuest and _G.GearQuest.Log
                if log then
                    log._profBranchHot = true
                    log._profHideGen = (log._profHideGen or 0) + 1
                end
            end)
            row:SetScript("OnClick", function(self)
                local log = _G.GearQuest and _G.GearQuest.Log
                if not log or not self.professionName then
                    return
                end
                local pending = log._filterDraft or log:CopyFilterDraft()
                if self:GetChecked() then
                    pending.professions[self.professionName] = nil
                else
                    pending.professions[self.professionName] = true
                end
                local menu = log.frame and log.frame.sourceFilterMenu
                log:SyncSourceSelectButton(menu)
                log:SyncBranchSelectLabel(branch, pending.professions, branch._selectKeys)
            end)
            branch.rows[i] = row
        end
        self:AnchorBranchCheck(branch, row, i)
        row.professionName = name
        row.label:SetText(GQ.TX(name))
        if row.kindIcon and GQ.Pins and GQ.Pins.ApplyIcon then
            GQ.Pins:ApplyIcon(row.kindIcon, "profession:" .. name)
        end
        row:SetChecked(not hidden[name])
        row:SetHitRectInsets(0, -((row.label:GetStringWidth() or 90) + 28), -2, -2)
        row:Show()
        local rowWidth = (row.label:GetStringWidth() or 80) + 68
        if rowWidth > width then
            width = rowWidth
        end
    end
    for i = #names + 1, #branch.rows do
        branch.rows[i]:Hide()
    end
    if #names == 0 then
        branch.empty:Show()
        branch._selectKeys = nil
        if branch.selectBtn then
            branch.selectBtn:Hide()
        end
        if branch.applyBtn then
            branch.applyBtn:Hide()
        end
        branch:SetSize(168, 32)
    else
        branch.empty:Hide()
        local keys = {}
        for i = 1, #names do
            keys[i] = names[i]
        end
        self:RememberBranchSelection(branch, "professions", self.PopulateProfessionBranch, keys, hidden)
        if branch.applyBtn then
            branch.applyBtn:Show()
        end
        branch:SetSize(width, 68 + (#names * 20))
    end
end

function GQ.Log:ShowProfessionBranch(check)
    local menu = self.frame and self.frame.sourceFilterMenu
    local branch = menu and menu.profBranch
    if not branch or not check then
        return
    end
    self._profHideGen = (self._profHideGen or 0) + 1
    if not check:GetChecked() then
        self._profRowHot = false
        branch:Hide()
        return
    end
    self._profRowHot = true
    branch:ClearAllPoints()
    branch:SetPoint("TOPLEFT", self:FilterBranchAnchor(check), "TOPRIGHT", 2, 6)
    self:PopulateProfessionBranch(menu)
    branch:Show()
end

function GQ.Log:ScheduleHideProfessionBranch()
    local gen = (self._profHideGen or 0) + 1
    self._profHideGen = gen
    local function hide()
        if self._profHideGen ~= gen then
            return
        end
        if self._profRowHot or self._profBranchHot then
            return
        end
        local menu = self.frame and self.frame.sourceFilterMenu
        local branch = menu and menu.profBranch
        if branch then
            branch:Hide()
        end
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0.2, hide)
    else
        hide()
    end
end

function GQ.Log:RefreshProfessionBranch()
    local menu = self.frame and self.frame.sourceFilterMenu
    local branch = menu and menu.profBranch
    if not branch or not branch:IsShown() then
        return
    end
    local row = menu.profRow
    if not row or not row:GetChecked() then
        branch:Hide()
        return
    end
    self:PopulateProfessionBranch(menu)
end

function GQ.Log:SyncVendorRowLabel(check)
    self:SyncFilterBranchMark(check, L["Vendor"])
end

function GQ.Log:CreateVendorFilterBranch(menu)
    if not menu or menu.vendorBranch then
        return
    end
    local branch = CreateFrame("Frame", "GearQuestVendorFilterBranch", menu, "BackdropTemplate")
    branch:SetFrameStrata("TOOLTIP")
    branch:SetFrameLevel(60)
    branch:EnableMouse(true)
    branch:SetSize(168, 28)
    branch:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    if branch.SetBackdropColor then
        branch:SetBackdropColor(0.07, 0.06, 0.05, 1)
    end
    if branch.SetBackdropBorderColor then
        branch:SetBackdropBorderColor(0.78, 0.72, 0.58, 1)
    end
    if branch.SetClampedToScreen then
        branch:SetClampedToScreen(true)
    end
    branch:Hide()
    branch.rows = {}
    branch:SetScript("OnEnter", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log._vendorBranchHot = true
            log._vendorHideGen = (log._vendorHideGen or 0) + 1
        end
        HideItemTooltip()
    end)
    branch:SetScript("OnLeave", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log._vendorBranchHot = false
            log:ScheduleHideVendorBranch()
        end
    end)
    menu.vendorBranch = branch
end

function GQ.Log:PopulateVendorBranch(menu)
    local branch = menu and menu.vendorBranch
    if not branch then
        return
    end
    self:EnsureBranchSelectButton(branch)
    local kinds = self.VENDOR_KINDS or {}
    local draft = self._filterDraft or self:CopyFilterDraft()
    draft.vendors = draft.vendors or {}
    local hidden = draft.vendors
    local width = 168
    for i = 1, #kinds do
        local kind = kinds[i]
        local row = branch.rows[i]
        if not row then
            row = CreateFrame("CheckButton", nil, branch, "UICheckButtonTemplate")
            row:SetSize(22, 22)
            local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            GQ.Log.ApplyFilterButtonFont(label)
            label:SetPoint("LEFT", row, "RIGHT", 2, 0)
            row.label = label
            row:SetScript("OnEnter", function()
                HideItemTooltip()
                local log = _G.GearQuest and _G.GearQuest.Log
                if log then
                    log._vendorBranchHot = true
                    log._vendorHideGen = (log._vendorHideGen or 0) + 1
                end
            end)
            row:SetScript("OnClick", function(self)
                local log = _G.GearQuest and _G.GearQuest.Log
                if not log or not self.vendorKind then
                    return
                end
                local pending = log._filterDraft or log:CopyFilterDraft()
                pending.vendors = pending.vendors or {}
                if self:GetChecked() then
                    pending.vendors[self.vendorKind] = nil
                else
                    pending.vendors[self.vendorKind] = true
                end
                local filterMenu = log.frame and log.frame.sourceFilterMenu
                log:SyncSourceSelectButton(filterMenu)
                log:SyncBranchSelectLabel(branch, pending.vendors, branch._selectKeys)
            end)
            branch.rows[i] = row
        end
        self:AnchorBranchCheck(branch, row, i)
        row.vendorKind = kind.id
        row.label:SetText(kind.label)
        row:SetChecked(not hidden[kind.id])
        row:SetHitRectInsets(0, -((row.label:GetStringWidth() or 90) + 8), -2, -2)
        row:Show()
        local rowWidth = (row.label:GetStringWidth() or 80) + 46
        if rowWidth > width then
            width = rowWidth
        end
    end
    for i = #kinds + 1, #branch.rows do
        branch.rows[i]:Hide()
    end
    local keys = {}
    for i = 1, #kinds do
        keys[i] = kinds[i].id
    end
    self:RememberBranchSelection(branch, "vendors", self.PopulateVendorBranch, keys, hidden)
    if branch.applyBtn then
        branch.applyBtn:Show()
    end
    branch:SetSize(width, 68 + (#kinds * 20))
end

function GQ.Log:ShowVendorBranch(check)
    local menu = self.frame and self.frame.sourceFilterMenu
    local branch = menu and menu.vendorBranch
    if not branch or not check then
        return
    end
    self._vendorHideGen = (self._vendorHideGen or 0) + 1
    if not check:GetChecked() then
        self._vendorRowHot = false
        branch:Hide()
        return
    end
    self._vendorRowHot = true
    branch:ClearAllPoints()
    branch:SetPoint("TOPLEFT", self:FilterBranchAnchor(check), "TOPRIGHT", 2, 6)
    self:PopulateVendorBranch(menu)
    branch:Show()
end

function GQ.Log:ScheduleHideVendorBranch()
    local gen = (self._vendorHideGen or 0) + 1
    self._vendorHideGen = gen
    local function hide()
        if self._vendorHideGen ~= gen then
            return
        end
        if self._vendorRowHot or self._vendorBranchHot then
            return
        end
        local menu = self.frame and self.frame.sourceFilterMenu
        local branch = menu and menu.vendorBranch
        if branch then
            branch:Hide()
        end
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0.2, hide)
    else
        hide()
    end
end

function GQ.Log:DismissQuestBranch()
    self._questRowHot = false
    self._questBranchHot = false
    self._questLeaveAt = nil
    local menu = self.frame and self.frame.sourceFilterMenu
    if menu and menu.questBranch then
        menu.questBranch:Hide()
    end
end

function GQ.Log:SyncQuestRowLabel(check)
    self:SyncFilterBranchMark(check, L["Quest reward"])
end

function GQ.Log:CreateQuestFilterBranch(menu)
    if not menu or menu.questBranch then
        return
    end
    local branch = CreateFrame("Frame", "GearQuestQuestFilterBranch", menu, "BackdropTemplate")
    branch:SetFrameStrata("TOOLTIP")
    branch:SetFrameLevel(60)
    branch:EnableMouse(true)
    branch:SetSize(190, 28)
    branch:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    if branch.SetBackdropColor then
        branch:SetBackdropColor(0.07, 0.06, 0.05, 1)
    end
    if branch.SetBackdropBorderColor then
        branch:SetBackdropBorderColor(0.78, 0.72, 0.58, 1)
    end
    if branch.SetClampedToScreen then
        branch:SetClampedToScreen(true)
    end
    branch:Hide()
    branch.rows = {}
    branch:SetScript("OnEnter", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log._questBranchHot = true
            log._questHideGen = (log._questHideGen or 0) + 1
        end
        HideItemTooltip()
    end)
    branch:SetScript("OnLeave", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log._questBranchHot = false
            log:ScheduleHideQuestBranch()
        end
    end)
    menu.questBranch = branch
end

function GQ.Log:PopulateQuestBranch(menu)
    local branch = menu and menu.questBranch
    if not branch then
        return
    end
    self:EnsureBranchSelectButton(branch)
    local kinds = self.QUEST_KINDS or {}
    local draft = self._filterDraft or self:CopyFilterDraft()
    draft.quests = draft.quests or {}
    local hidden = draft.quests
    local width = 190
    for i = 1, #kinds do
        local kind = kinds[i]
        local row = branch.rows[i]
        if not row then
            row = CreateFrame("CheckButton", nil, branch, "UICheckButtonTemplate")
            row:SetSize(22, 22)
            local icon = row:CreateTexture(nil, "ARTWORK")
            icon:SetSize(16, 16)
            icon:SetPoint("LEFT", row, "RIGHT", 2, 0)
            row.kindIcon = icon
            local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            GQ.Log.ApplyFilterButtonFont(label)
            label:SetPoint("LEFT", icon, "RIGHT", 2, 0)
            row.label = label
            row:SetScript("OnEnter", function()
                HideItemTooltip()
                local log = _G.GearQuest and _G.GearQuest.Log
                if log then
                    log._questBranchHot = true
                    log._questHideGen = (log._questHideGen or 0) + 1
                end
            end)
            row:SetScript("OnClick", function(self)
                local log = _G.GearQuest and _G.GearQuest.Log
                if not log or not self.questKind then
                    return
                end
                local pending = log._filterDraft or log:CopyFilterDraft()
                pending.quests = pending.quests or {}
                if self:GetChecked() then
                    pending.quests[self.questKind] = nil
                else
                    pending.quests[self.questKind] = true
                end
                local filterMenu = log.frame and log.frame.sourceFilterMenu
                log:SyncSourceSelectButton(filterMenu)
                log:SyncBranchSelectLabel(branch, pending.quests, branch._selectKeys)
            end)
            branch.rows[i] = row
        end
        self:AnchorBranchCheck(branch, row, i)
        row.questKind = kind.id
        row.label:SetText(GQ.TX(kind.label))
        if GQ.Pins and GQ.Pins.ApplyIcon then
            GQ.Pins:ApplyIcon(row.kindIcon, kind.id == "dungeon" and "quest_dungeon" or "quest_reward")
        end
        row:SetChecked(not hidden[kind.id])
        row:SetHitRectInsets(0, -((row.label:GetStringWidth() or 90) + 28), -2, -2)
        row:Show()
        local rowWidth = (row.label:GetStringWidth() or 80) + 68
        if rowWidth > width then
            width = rowWidth
        end
    end
    for i = #kinds + 1, #branch.rows do
        branch.rows[i]:Hide()
    end
    local keys = {}
    for i = 1, #kinds do
        keys[i] = kinds[i].id
    end
    self:RememberBranchSelection(branch, "quests", self.PopulateQuestBranch, keys, hidden)
    if branch.applyBtn then
        branch.applyBtn:Show()
    end
    branch:SetSize(width, 68 + (#kinds * 20))
end

function GQ.Log:ShowQuestBranch(check)
    local menu = self.frame and self.frame.sourceFilterMenu
    local branch = menu and menu.questBranch
    if not branch or not check then
        return
    end
    self._questHideGen = (self._questHideGen or 0) + 1
    if not check:GetChecked() then
        self._questRowHot = false
        branch:Hide()
        return
    end
    self._questRowHot = true
    branch:ClearAllPoints()
    branch:SetPoint("TOPLEFT", self:FilterBranchAnchor(check), "TOPRIGHT", 2, 6)
    self:PopulateQuestBranch(menu)
    branch:Show()
end

function GQ.Log:ScheduleHideQuestBranch()
    local gen = (self._questHideGen or 0) + 1
    self._questHideGen = gen
    local function hide()
        if self._questHideGen ~= gen then
            return
        end
        if self._questRowHot or self._questBranchHot then
            return
        end
        local menu = self.frame and self.frame.sourceFilterMenu
        local branch = menu and menu.questBranch
        if branch then
            branch:Hide()
        end
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0.2, hide)
    else
        hide()
    end
end

function GQ.Log:SyncBossDropRowLabel(check)
    self:SyncFilterBranchMark(check, L["Boss drop"])
end

function GQ.Log:CreateDungeonFilterBranch(menu)
    if not menu or menu.dungeonBranch then
        return
    end
    local branch = CreateFrame("Frame", "GearQuestDungeonFilterBranch", menu, "BackdropTemplate")
    branch:SetFrameStrata("TOOLTIP")
    branch:SetFrameLevel(60)
    branch:EnableMouse(true)
    branch:SetSize(236, 28)
    branch:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    if branch.SetBackdropColor then
        branch:SetBackdropColor(0.07, 0.06, 0.05, 1)
    end
    if branch.SetBackdropBorderColor then
        branch:SetBackdropBorderColor(0.78, 0.72, 0.58, 1)
    end
    if branch.SetClampedToScreen then
        branch:SetClampedToScreen(true)
    end
    branch:Hide()
    branch.rows = {}
    branch.empty = branch:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    GQ.Log.ApplyFilterButtonFont(branch.empty)
    branch.empty:SetPoint("LEFT", branch, "LEFT", 12, 0)
    branch.empty:SetText(L["No boss hunts at this level"])
    branch.empty:Hide()
    branch:SetScript("OnEnter", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log._dungeonBranchHot = true
            log._dungeonHideGen = (log._dungeonHideGen or 0) + 1
        end
        HideItemTooltip()
    end)
    branch:SetScript("OnLeave", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log._dungeonBranchHot = false
            log:ScheduleHideDungeonBranch()
        end
    end)
    menu.dungeonBranch = branch
end

function GQ.Log:LayoutComingRaids(branch, lastRow, width)
    local level = GQ.GetEffectiveLevel and GQ:GetEffectiveLevel() or 1
    local show = level >= 60
    local block = branch.coming
    if not block then
        block = CreateFrame("Frame", nil, branch)
        block:SetHeight(76)
        local line = block:CreateTexture(nil, "ARTWORK")
        line:SetHeight(1)
        line:SetPoint("TOPLEFT", block, "TOPLEFT", 0, 0)
        line:SetPoint("TOPRIGHT", block, "TOPRIGHT", 0, 0)
        line:SetColorTexture(0.45, 0.4, 0.32, 0.95)
        local header = block:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        header:SetPoint("TOPLEFT", line, "BOTTOMLEFT", 0, -6)
        header:SetJustifyH("LEFT")
        header:SetText(L["Coming soon"])
        header:SetTextColor(0.62, 0.58, 0.5)
        local prev = header
        local names = self.COMING_RAIDS or {}
        for i = 1, #names do
            local label = block:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            label:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -2)
            label:SetJustifyH("LEFT")
            label:SetText(L[names[i]])
            label:SetTextColor(0.55, 0.55, 0.55)
            prev = label
        end
        branch.coming = block
    end
    if not show then
        block:Hide()
        return 0
    end
    block:SetWidth(math.max(180, (width or 220) - 28))
    block:ClearAllPoints()
    if lastRow then
        block:SetPoint("TOPLEFT", lastRow, "BOTTOMLEFT", 2, -8)
    else
        block:SetPoint("TOPLEFT", branch, "TOPLEFT", 14, -12)
    end
    block:Show()
    return 84
end

function GQ.Log:PopulateDungeonBranch(menu)
    local branch = menu and menu.dungeonBranch
    if not branch then
        return
    end
    self:EnsureBranchSelectButton(branch)
    local names = self:ReachableBossDungeons()
    local draft = self._filterDraft or self:CopyFilterDraft()
    local hidden = draft.dungeons or {}
    local width = 200
    for i, name in ipairs(names) do
        local row = branch.rows[i]
        if not row then
            row = CreateFrame("CheckButton", nil, branch, "UICheckButtonTemplate")
            row:SetSize(22, 22)
            local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            GQ.Log.ApplyFilterButtonFont(label)
            label:SetPoint("LEFT", row, "RIGHT", 2, 0)
            row.label = label
            row:SetScript("OnEnter", function()
                HideItemTooltip()
                local log = _G.GearQuest and _G.GearQuest.Log
                if log then
                    log._dungeonBranchHot = true
                    log._dungeonHideGen = (log._dungeonHideGen or 0) + 1
                end
            end)
            row:SetScript("OnClick", function(self)
                local log = _G.GearQuest and _G.GearQuest.Log
                if not log or not self.dungeonName then
                    return
                end
                local pending = log._filterDraft or log:CopyFilterDraft()
                pending.dungeons = pending.dungeons or {}
                if self:GetChecked() then
                    pending.dungeons[self.dungeonName] = nil
                else
                    pending.dungeons[self.dungeonName] = true
                end
                log:SyncSourceSelectButton(menu)
                log:SyncBranchSelectLabel(branch, pending.dungeons, branch._selectKeys)
            end)
            branch.rows[i] = row
        end
        self:AnchorBranchCheck(branch, row, i)
        row.dungeonName = name
        row.label:SetText(GQ.TX(name))
        row:SetChecked(not hidden[name])
        row:SetHitRectInsets(0, -((row.label:GetStringWidth() or 90) + 8), -2, -2)
        row:Show()
        local rowWidth = (row.label:GetStringWidth() or 80) + 46
        if rowWidth > width then
            width = rowWidth
        end
    end
    for i = #names + 1, #branch.rows do
        branch.rows[i]:Hide()
    end
    if #names == 0 then
        local extra = self:LayoutComingRaids(branch, nil, 236)
        if branch.empty then
            if extra > 0 then
                branch.empty:Hide()
            else
                branch.empty:Show()
            end
        end
        branch._selectKeys = nil
        if branch.selectBtn then
            branch.selectBtn:Hide()
        end
        if branch.applyBtn then
            branch.applyBtn:Hide()
        end
        branch:SetSize(236, extra > 0 and (20 + extra) or 32)
        return
    end
    if branch.empty then
        branch.empty:Hide()
    end
    if width < 200 then
        width = 200
    end
    width = width + 36
    local keys = {}
    for i = 1, #names do
        keys[i] = names[i]
    end
    self:RememberBranchSelection(branch, "dungeons", self.PopulateDungeonBranch, keys, hidden)
    if branch.applyBtn then
        branch.applyBtn:Show()
    end
    local extra = self:LayoutComingRaids(branch, branch.rows[#names], width)
    branch:SetSize(width, 68 + (#names * 20) + extra)
end

function GQ.Log:ShowDungeonBranch(check)
    local menu = self.frame and self.frame.sourceFilterMenu
    local branch = menu and menu.dungeonBranch
    if not branch or not check then
        return
    end
    self._dungeonHideGen = (self._dungeonHideGen or 0) + 1
    if not check:GetChecked() then
        self._dungeonRowHot = false
        branch:Hide()
        return
    end
    self._dungeonRowHot = true
    branch:ClearAllPoints()
    branch:SetPoint("TOPLEFT", self:FilterBranchAnchor(check), "TOPRIGHT", 2, 6)
    self:PopulateDungeonBranch(menu)
    branch:Show()
end

function GQ.Log:ScheduleHideDungeonBranch()
    local gen = (self._dungeonHideGen or 0) + 1
    self._dungeonHideGen = gen
    local function hide()
        if self._dungeonHideGen ~= gen then
            return
        end
        if self._dungeonRowHot or self._dungeonBranchHot then
            return
        end
        local menu = self.frame and self.frame.sourceFilterMenu
        local branch = menu and menu.dungeonBranch
        if branch then
            branch:Hide()
        end
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0.2, hide)
    else
        hide()
    end
end

function GQ.Log:SyncTrashRowLabel(check)
    self:SyncFilterBranchMark(check, L["Dungeon & Raid trash"])
end

function GQ.Log:CreateTrashFilterBranch(menu)
    if not menu or menu.trashBranch then
        return
    end
    local branch = CreateFrame("Frame", "GearQuestTrashFilterBranch", menu, "BackdropTemplate")
    branch:SetFrameStrata("TOOLTIP")
    branch:SetFrameLevel(60)
    branch:EnableMouse(true)
    branch:SetSize(236, 28)
    branch:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    if branch.SetBackdropColor then
        branch:SetBackdropColor(0.07, 0.06, 0.05, 1)
    end
    if branch.SetBackdropBorderColor then
        branch:SetBackdropBorderColor(0.78, 0.72, 0.58, 1)
    end
    if branch.SetClampedToScreen then
        branch:SetClampedToScreen(true)
    end
    branch:Hide()
    branch.rows = {}
    branch.empty = branch:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    GQ.Log.ApplyFilterButtonFont(branch.empty)
    branch.empty:SetPoint("LEFT", branch, "LEFT", 12, 0)
    branch.empty:SetText(L["No trash hunts at this level"])
    branch.empty:Hide()
    branch:SetScript("OnEnter", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log._trashBranchHot = true
            log._trashHideGen = (log._trashHideGen or 0) + 1
        end
        HideItemTooltip()
    end)
    branch:SetScript("OnLeave", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log._trashBranchHot = false
            log:ScheduleHideTrashBranch()
        end
    end)
    menu.trashBranch = branch
end

function GQ.Log:PopulateTrashBranch(menu)
    local branch = menu and menu.trashBranch
    if not branch then
        return
    end
    self:EnsureBranchSelectButton(branch)
    local names = self:ReachableTrashDungeons()
    local draft = self._filterDraft or self:CopyFilterDraft()
    local hidden = draft.trashDungeons or {}
    local width = 200
    for i, name in ipairs(names) do
        local row = branch.rows[i]
        if not row then
            row = CreateFrame("CheckButton", nil, branch, "UICheckButtonTemplate")
            row:SetSize(22, 22)
            local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            GQ.Log.ApplyFilterButtonFont(label)
            label:SetPoint("LEFT", row, "RIGHT", 2, 0)
            row.label = label
            row:SetScript("OnEnter", function()
                HideItemTooltip()
                local log = _G.GearQuest and _G.GearQuest.Log
                if log then
                    log._trashBranchHot = true
                    log._trashHideGen = (log._trashHideGen or 0) + 1
                end
            end)
            row:SetScript("OnClick", function(self)
                local log = _G.GearQuest and _G.GearQuest.Log
                if not log or not self.dungeonName then
                    return
                end
                local pending = log._filterDraft or log:CopyFilterDraft()
                pending.trashDungeons = pending.trashDungeons or {}
                if self:GetChecked() then
                    pending.trashDungeons[self.dungeonName] = nil
                else
                    pending.trashDungeons[self.dungeonName] = true
                end
                log:SyncSourceSelectButton(menu)
                log:SyncBranchSelectLabel(branch, pending.trashDungeons, branch._selectKeys)
            end)
            branch.rows[i] = row
        end
        self:AnchorBranchCheck(branch, row, i)
        row.dungeonName = name
        row.label:SetText(GQ.TX(name))
        row:SetChecked(not hidden[name])
        row:SetHitRectInsets(0, -((row.label:GetStringWidth() or 90) + 8), -2, -2)
        row:Show()
        local rowWidth = (row.label:GetStringWidth() or 80) + 46
        if rowWidth > width then
            width = rowWidth
        end
    end
    for i = #names + 1, #branch.rows do
        branch.rows[i]:Hide()
    end
    if #names == 0 then
        local extra = self:LayoutComingRaids(branch, nil, 236)
        if branch.empty then
            if extra > 0 then
                branch.empty:Hide()
            else
                branch.empty:Show()
            end
        end
        branch._selectKeys = nil
        if branch.selectBtn then
            branch.selectBtn:Hide()
        end
        if branch.applyBtn then
            branch.applyBtn:Hide()
        end
        branch:SetSize(236, extra > 0 and (20 + extra) or 32)
        return
    end
    if branch.empty then
        branch.empty:Hide()
    end
    if width < 200 then
        width = 200
    end
    width = width + 36
    local keys = {}
    for i = 1, #names do
        keys[i] = names[i]
    end
    self:RememberBranchSelection(branch, "trashDungeons", self.PopulateTrashBranch, keys, hidden)
    if branch.applyBtn then
        branch.applyBtn:Show()
    end
    local extra = self:LayoutComingRaids(branch, branch.rows[#names], width)
    branch:SetSize(width, 68 + (#names * 20) + extra)
end

function GQ.Log:ShowTrashBranch(check)
    local menu = self.frame and self.frame.sourceFilterMenu
    local branch = menu and menu.trashBranch
    if not branch or not check then
        return
    end
    self._trashHideGen = (self._trashHideGen or 0) + 1
    if not check:GetChecked() then
        self._trashRowHot = false
        branch:Hide()
        return
    end
    self._trashRowHot = true
    branch:ClearAllPoints()
    branch:SetPoint("TOPLEFT", self:FilterBranchAnchor(check), "TOPRIGHT", 2, 6)
    self:PopulateTrashBranch(menu)
    branch:Show()
end

function GQ.Log:ScheduleHideTrashBranch()
    local gen = (self._trashHideGen or 0) + 1
    self._trashHideGen = gen
    local function hide()
        if self._trashHideGen ~= gen then
            return
        end
        if self._trashRowHot or self._trashBranchHot then
            return
        end
        local menu = self.frame and self.frame.sourceFilterMenu
        local branch = menu and menu.trashBranch
        if branch then
            branch:Hide()
        end
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0.2, hide)
    else
        hide()
    end
end

function GQ.Log:ToggleSourceFilterMenu()
    local menu = self.frame and self.frame.sourceFilterMenu
    if not menu then
        return
    end
    if menu:IsShown() then
        menu:Hide()
        return
    end
    if self.statMenu then
        self.statMenu:Hide()
    end
    self:CopyFilterDraft()
    if menu.sync then
        menu.sync()
    end
    menu:Show()
end

function GQ.Log:EnsureSimulatorPage(frame)
    self:EnsureLogPages(frame)
    local simPage = frame.simPage
    if simPage.simReady then
        return simPage
    end
    simPage.simReady = true

    local classInset = CreateFrame("Frame", nil, simPage)
    ApplyBlackBackground(classInset)
    ApplyMetalEdge(classInset, 12)
    frame.simClassInset = classInset

    local classTitle = classInset:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    classTitle:SetPoint("TOPLEFT", classInset, "TOPLEFT", 10, -8)
    classTitle:SetText(L["Classes"])
    frame.simClassTitle = classTitle

    frame.simClassButtons = {}
    local classOrder = (GQ.Preview and GQ.Preview.CLASS_ORDER) or {
        "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID",
    }
    for i, classFile in ipairs(classOrder) do
        local btn = CreateFrame("Button", "GearQuestSimClass" .. classFile, classInset)
        btn:SetHeight(22)

        btn.scene = btn:CreateTexture(nil, "BACKGROUND", nil, 0)
        btn.scene:SetAllPoints()
        btn.scene:Hide()

        btn.shade = btn:CreateTexture(nil, "BACKGROUND", nil, 1)
        btn.shade:SetAllPoints()
        btn.shade:Hide()

        btn.highlight = btn:CreateTexture(nil, "ARTWORK")
        btn.highlight:SetAllPoints()
        btn.highlight:SetColorTexture(0.90, 0.75, 0.28, 1)
        btn.highlight:SetAlpha(0.22)
        btn.highlight:Hide()

        btn.text = CreateFontStringWithFallback(btn, SIM_CLASS_FONTS)
        btn.text:SetDrawLayer("OVERLAY")
        btn.text:SetPoint("LEFT", btn, "LEFT", 14, 0)
        btn.text:SetJustifyH("LEFT")
        btn.text:SetShadowColor(0, 0, 0, 0.85)
        btn.text:SetShadowOffset(1, -1)
        local label = (GQ.Preview and GQ.Preview.FormatClassName and GQ.Preview:FormatClassName(classFile)) or classFile
        btn.text:SetText(label)
        local colors = _G.RAID_CLASS_COLORS and _G.RAID_CLASS_COLORS[classFile]
        if colors then
            btn.text:SetTextColor(colors.r, colors.g, colors.b)
        end

        btn.classFile = classFile
        btn:SetScript("OnClick", function(self)
            local log = _G.GearQuest and _G.GearQuest.Log
            if log then
                log:SelectSimulatorClass(self.classFile)
            end
        end)
        btn:SetScript("OnEnter", function(self)
            if not self.selected then
                local art = self.scene and self.scene:IsShown()
                self.highlight:SetAlpha(art and 0.12 or 0.35)
                self.highlight:Show()
            end
        end)
        btn:SetScript("OnLeave", function(self)
            if not self.selected then
                self.highlight:Hide()
            end
        end)

        frame.simClassButtons[i] = btn
    end

    local simDetail = CreateFrame("Frame", nil, simPage)
    EnableClipping(simDetail)
    ApplyParchmentBackground(simDetail)
    ApplyMetalEdge(simDetail, 12)
    frame.simDetail = simDetail

    local simScroll = CreatePanelScrollFrame("GearQuestSimScroll", simDetail)
    local simChild = CreateFrame("Frame", "GearQuestSimScrollChild", simScroll)
    simChild:SetSize(300, 420)
    simScroll:SetScrollChild(simChild)
    frame.simScroll = simScroll
    frame.simScrollChild = simChild

    local title = CreateFontStringWithFallback(simChild, QUEST_DETAIL_TITLE_FONTS)
    title:SetPoint("TOPLEFT", simChild, "TOPLEFT", 8, -8)
    title:SetPoint("RIGHT", simChild, "RIGHT", -8, 0)
    title:SetJustifyH("LEFT")
    title:SetText("SIMULATOR")
    title:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    frame.simTitle = title

    local body = CreateFontStringWithFallback(simChild, QUEST_DETAIL_BODY_FONTS)
    body:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
    body:SetPoint("RIGHT", simChild, "RIGHT", -8, 0)
    body:SetJustifyH("LEFT")
    body:SetWordWrap(true)
    body:SetText(L["Pick a class on the left, then set faction, specialization, and level. Simulate to browse that character's upgrades in the log."])
    body:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
    frame.simBody = body

    local factionHeader = CreateFontStringWithFallback(simChild, QUEST_DETAIL_HEADER_FONTS)
    factionHeader:SetPoint("TOPLEFT", body, "BOTTOMLEFT", 0, -16)
    factionHeader:SetText("FACTION")
    factionHeader:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    frame.simFactionHeader = factionHeader

    local allianceBtn = CreateFrame("Button", "GearQuestSimFactionAlliance", simChild, "UIPanelButtonTemplate")
    allianceBtn:SetSize(96, 22)
    allianceBtn:SetPoint("TOPLEFT", factionHeader, "BOTTOMLEFT", 0, -6)
    allianceBtn:SetText("Alliance")
    frame.simAllianceBtn = allianceBtn

    local hordeBtn = CreateFrame("Button", "GearQuestSimFactionHorde", simChild, "UIPanelButtonTemplate")
    hordeBtn:SetSize(96, 22)
    hordeBtn:SetPoint("LEFT", allianceBtn, "RIGHT", 6, 0)
    hordeBtn:SetText("Horde")
    frame.simHordeBtn = hordeBtn

    allianceBtn:SetScript("OnClick", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log.simFaction = "Alliance"
            log:RefreshSimulator()
        end
    end)
    hordeBtn:SetScript("OnClick", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log.simFaction = "Horde"
            log:RefreshSimulator()
        end
    end)

    local specHeader = CreateFontStringWithFallback(simChild, QUEST_DETAIL_HEADER_FONTS)
    specHeader:SetPoint("TOPLEFT", allianceBtn, "BOTTOMLEFT", 0, -16)
    specHeader:SetText("SPECIALIZATION")
    specHeader:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    frame.simSpecHeader = specHeader

    frame.simSpecButtons = {}
    -- Mage has six specs. The rest have four or fewer. Layout wraps them.
    for i = 1, 6 do
        local specBtn = CreateFrame("Button", "GearQuestSimSpec" .. i, simChild, "UIPanelButtonTemplate")
        specBtn:SetSize(150, 22)
        specBtn:SetPoint("TOPLEFT", specHeader, "BOTTOMLEFT", 0, -6)
        specBtn:Hide()
        specBtn:SetScript("OnEnter", function(self)
            local label = self.specLabel
            if not label or label == "" or not GameTooltip then
                return
            end
            local shown = self:GetText() or ""
            local text = self.GetFontString and self:GetFontString()
            if text and text.GetText then
                shown = text:GetText() or shown
            end
            if shown == label then
                return
            end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(label, 1, 1, 1)
            GameTooltip:Show()
        end)
        specBtn:SetScript("OnLeave", function()
            if GameTooltip then
                GameTooltip:Hide()
            end
        end)
        specBtn:SetScript("OnClick", function(self)
            local log = _G.GearQuest and _G.GearQuest.Log
            if not log then
                return
            end
            log.simSpec = self.specId
            if GQ.Spec and self.specId then
                GQ.Spec:SetSelectedSpec(self.specId, log.simClass)
            end
            log:RefreshSimulator()
        end)
        frame.simSpecButtons[i] = specBtn
    end

    local levelHeader = CreateFontStringWithFallback(simChild, QUEST_DETAIL_HEADER_FONTS)
    levelHeader:SetPoint("TOPLEFT", specHeader, "BOTTOMLEFT", 0, -72)
    levelHeader:SetText("LEVEL")
    levelHeader:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    frame.simLevelHeader = levelHeader

    local levelEdit = CreateFrame("EditBox", "GearQuestSimLevelEdit", simChild, "InputBoxTemplate")
    levelEdit:SetSize(64, 20)
    levelEdit:SetPoint("LEFT", levelHeader, "RIGHT", 12, 0)
    levelEdit:SetAutoFocus(false)
    levelEdit:SetMaxLetters(2)
    frame.simLevelEdit = levelEdit
    levelEdit:SetScript("OnTextChanged", function(self)
        if GQ.Preview and GQ.Preview.SanitizeLevelEdit then
            GQ.Preview:SanitizeLevelEdit(self)
        end
        local log = _G.GearQuest and _G.GearQuest.Log
        if log and log.RefreshSimulator then
            log:RefreshSimulator()
        end
    end)
    levelEdit:SetScript("OnEnterPressed", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log:ApplySimulator()
        end
    end)
    levelEdit:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)

    for _, header in ipairs({ factionHeader, specHeader, levelHeader }) do
        local font, size = header:GetFont()
        if font and size and size > 14 then
            header:SetFont(font, 14, "")
            GQ:CalmFont(header)
        end
    end

    local status = CreateFontStringWithFallback(simChild, QUEST_DETAIL_BODY_FONTS)
    status:SetPoint("TOPLEFT", levelHeader, "BOTTOMLEFT", 0, -18)
    status:SetPoint("RIGHT", simChild, "RIGHT", -8, 0)
    status:SetJustifyH("LEFT")
    status:SetWordWrap(true)
    status:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
    frame.simStatus = status

    local simulateBtn = CreateFrame("Button", "GearQuestSimApplyButton", simDetail, "UIPanelButtonTemplate")
    simulateBtn:SetSize(106, 22)
    simulateBtn:SetPoint("BOTTOMLEFT", simDetail, "BOTTOMLEFT", 16, 14)
    simulateBtn:SetText(L["Simulate"])
    GQ:FitButton(simulateBtn, 106, 160)
    frame.simApplyBtn = simulateBtn
    simulateBtn:SetScript("OnClick", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log:ApplySimulator()
        end
    end)

    local resetBtn = CreateFrame("Button", "GearQuestSimResetButton", simDetail, "UIPanelButtonTemplate")
    resetBtn:SetSize(148, 22)
    resetBtn:SetPoint("LEFT", simulateBtn, "RIGHT", 6, 0)
    resetBtn:SetText(L["Turn off simulation"])
    GQ:FitButton(resetBtn, 148, 210)
    frame.simResetBtn = resetBtn
    resetBtn:SetScript("OnClick", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if log and GQ.IsPreviewEnabled and GQ:IsPreviewEnabled() then
            log:ResetSimulator()
        end
    end)

    -- A disabled button does not receive mouse events, so the hover tip sits on this frame.
    local resetHover = CreateFrame("Frame", nil, simDetail)
    resetHover:SetAllPoints(resetBtn)
    resetHover:EnableMouse(true)
    resetHover:SetFrameLevel((resetBtn:GetFrameLevel() or 1) + 5)
    resetHover:Hide()
    frame.simResetHover = resetHover
    resetHover:SetScript("OnEnter", function(self)
        if not GameTooltip then
            return
        end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["You are already seeing your character unsimulated."], 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    resetHover:SetScript("OnLeave", function()
        if GameTooltip then
            GameTooltip:Hide()
        end
    end)

    return simPage
end

function GQ.Log:LayoutSimulatorSpecs(frame)
    local header = frame and frame.simSpecHeader
    local levelHeader = frame and frame.simLevelHeader
    local child = frame and frame.simScrollChild
    if not header or not levelHeader or not child then
        return
    end

    local inner = child:GetWidth() or 0
    if inner < 80 then
        inner = RIGHT_COLUMN_WIDTH - 56
    end
    inner = inner - 16
    if inner < 80 then
        inner = 80
    end

    local shown = {}
    local buttons = frame.simSpecButtons or {}
    for i = 1, #buttons do
        if buttons[i]:IsShown() then
            shown[#shown + 1] = buttons[i]
        end
    end

    local gap = 6
    local half = math.floor((inner - gap) / 2)
    local columns = 2
    if half < 110 then
        columns = 1
    else
        for i = 1, #shown do
            local fs = shown[i]:GetFontString()
            local label = shown[i].specLabel or ""
            if fs and label ~= "" then
                fs:SetText(label)
                if (fs:GetStringWidth() or 0) > (half - 16) then
                    columns = 1
                    break
                end
            end
        end
    end

    local btnW = columns == 2 and half or inner
    for i = 1, #shown do
        local btn = shown[i]
        btn:ClearAllPoints()
        btn:SetSize(btnW, 22)
        local col = (i - 1) % columns
        local row = math.floor((i - 1) / columns)
        btn:SetPoint("TOPLEFT", header, "BOTTOMLEFT", col * (btnW + gap), -6 - (row * 26))
        local fs = btn:GetFontString()
        if fs then
            TruncateFontStringToWidth(fs, btn.specLabel or btn:GetText() or "", btnW - 16)
        end
    end

    local rows = 0
    if #shown > 0 then
        rows = math.floor((#shown - 1) / columns) + 1
    end
    local drop = 16
    if rows > 0 then
        drop = 6 + (rows * 26) + 12
    end
    levelHeader:ClearAllPoints()
    if header:IsShown() then
        levelHeader:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -drop)
    elseif frame.simAllianceBtn then
        levelHeader:SetPoint("TOPLEFT", frame.simAllianceBtn, "BOTTOMLEFT", 0, -16)
    end
end

function GQ.Log:LayoutSimulatorContent(frame)
    local scroll = frame and frame.simScroll
    local child = frame and frame.simScrollChild
    local detail = frame and frame.simDetail
    if not scroll or not child or not detail then
        return
    end

    -- Simulate and Turn off simulation stay pinned under the scrolling text.
    LayoutColumnScroll(scroll, detail, 46)
    local width = scroll:GetWidth()
    if not width or width < 40 then
        width = RIGHT_COLUMN_WIDTH - 56
    end
    child:SetWidth(math.max(width, 40))
    self:LayoutSimulatorSpecs(frame)

    local top = child:GetTop()
    local status = frame.simStatus
    local bottom = status and status.GetBottom and status:GetBottom()
    if not top or not bottom or top <= bottom then
        local pageShown = frame.simPage and frame.simPage.IsShown and frame.simPage:IsShown()
        if pageShown and not frame._simScrollWait and C_Timer and C_Timer.After then
            frame._simScrollWait = true
            C_Timer.After(0, function()
                frame._simScrollWait = nil
                local log = _G.GearQuest and _G.GearQuest.Log
                if log and log.frame and log.LayoutSimulatorContent then
                    log:LayoutSimulatorContent(log.frame)
                end
            end)
        end
        return
    end

    local kept = 0
    if scroll.GetVerticalScroll then
        kept = scroll:GetVerticalScroll() or 0
    end
    child:SetHeight((top - bottom) + 14)
    UpdateScrollChildRect(scroll)
    local range = 0
    if scroll.GetVerticalScrollRange then
        range = scroll:GetVerticalScrollRange() or 0
    end
    if kept > range then
        kept = range
    end
    if kept < 0 then
        kept = 0
    end
    if scroll.SetVerticalScroll then
        scroll:SetVerticalScroll(kept)
    end
    ApplyScrollBarVisibility(scroll)
end

function GQ.Log:LayoutSimulatorPage(frame)
    if not frame.simPage or not frame.simClassInset or not frame.simDetail then
        return
    end

    frame.simClassInset:ClearAllPoints()
    frame.simClassInset:SetPoint("TOPLEFT", frame.simPage, "TOPLEFT", 0, LOG_SECTION_TOP)
    frame.simClassInset:SetPoint("BOTTOMLEFT", frame.simPage, "BOTTOMLEFT", 0, FOOTER_OFFSET)
    frame.simClassInset:SetWidth(LEFT_COLUMN_WIDTH)
    ApplyBlackBackground(frame.simClassInset)
    ApplyMetalEdge(frame.simClassInset, 16)

    if frame.simClassTitle then
        frame.simClassTitle:Hide()
    end
    local buttons = frame.simClassButtons
    if buttons and #buttons > 0 then
        local n = #buttons
        local innerH = SimulatorClassInsetHeight(frame.simClassInset) - (SIM_CLASS_ROW_PAD * 2)
        local rowH = math.floor((innerH - (SIM_CLASS_ROW_GAP * (n - 1))) / n)
        if rowH < 16 then
            rowH = 16
        end
        local rowW = LEFT_COLUMN_WIDTH - (SIM_CLASS_ROW_PAD * 2)
        for i, btn in ipairs(buttons) do
            local y = -SIM_CLASS_ROW_PAD - ((i - 1) * (rowH + SIM_CLASS_ROW_GAP))
            btn:ClearAllPoints()
            btn:SetPoint("TOPLEFT", frame.simClassInset, "TOPLEFT", SIM_CLASS_ROW_PAD, y)
            btn:SetSize(rowW, rowH)
            btn.rowW = rowW
            btn.rowH = rowH
        end
    end
    if self.UpdateSimClassRowArt then
        self:UpdateSimClassRowArt()
    end

    frame.simDetail:ClearAllPoints()
    frame.simDetail:SetPoint("TOPLEFT", frame.simPage, "TOPLEFT", LEFT_COLUMN_WIDTH + COLUMN_GAP, LOG_SECTION_TOP)
    frame.simDetail:SetPoint("BOTTOMRIGHT", frame.simPage, "BOTTOMRIGHT", 0, FOOTER_OFFSET)
    ApplyMetalEdge(frame.simDetail, 16)
    self:LayoutSimulatorContent(frame)
end

-- English is always available. The other languages live in one addon.
-- Until the client has seen that addon, every language is listed so the
-- choice can be saved, and a restart loads it. A disabled pack leaves
-- the menu on English.
function GQ.Log:LanguageChoices()
    local options = { { value = "enUS", text = "English" } }
    local packs = GQ.LocalePacks
    if not packs then
        return options
    end
    local seen = GQ.LocalePackSeen and GQ:LocalePackSeen()
    local available = GQ.LocalePackAvailable and GQ:LocalePackAvailable()
    if available or not seen then
        for i = 1, #packs do
            options[#options + 1] = { value = packs[i].id, text = packs[i].name }
        end
    end
    return options
end

function GQ.Log:CreateLanguageDropdown(frame, detail)
    if frame.settingsLanguageDrop then
        return
    end
    local options = self:LanguageChoices()
    if #options < 2 then
        return
    end
    local function Current()
        local id = GQ.ActiveLocale
        if id and id ~= "enGB" then
            return id
        end
        return "enUS"
    end
    local function TextFor(value)
        for i = 1, #options do
            if options[i].value == value then
                return options[i].text
            end
        end
        return "English"
    end

    StaticPopupDialogs.GEARQUEST_RELOAD_LANGUAGE = {
        text = L["Language saved. Reload the interface now to apply it?"],
        button1 = YES or "Yes",
        button2 = NO or "No",
        OnAccept = function()
            ReloadUI()
        end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3,
    }

    local function ShowLanguagePrompt(needsRestart)
        local dialog = StaticPopupDialogs.GEARQUEST_RELOAD_LANGUAGE
        if needsRestart then
            dialog.text = "World of Warcraft has to restart once before it can see GearQuest Forever: Languages. The choice is saved and loads after that restart."
            dialog.button1 = OKAY or "Okay"
            dialog.button2 = nil
            dialog.OnAccept = function() end
        else
            dialog.text = L["Language saved. Reload the interface now to apply it?"]
            dialog.button1 = YES or "Yes"
            dialog.button2 = NO or "No"
            dialog.OnAccept = function()
                ReloadUI()
            end
        end
        local popup = StaticPopup_Show("GEARQUEST_RELOAD_LANGUAGE")
        if popup then
            popup:SetFrameStrata("TOOLTIP")
            popup:SetFrameLevel(500)
            if popup.Raise then
                popup:Raise()
            end
        end
        if needsRestart and GQ.Chat then
            GQ:Chat("|cffb36b3bGearQuest:|r Restart World of Warcraft once so it can see GearQuest Forever: Languages. The language is saved and loads after that restart.")
        end
    end

    local btn = CreateFrame("Button", "GearQuestLanguageButton", detail, "UIPanelButtonTemplate")
    btn:SetHeight(22)
    btn:SetText(TextFor(Current()))
    frame.settingsLanguageDrop = btn

    local label = CreateFontStringWithFallback(detail, QUEST_DETAIL_TITLE_FONTS)
    label:SetJustifyH("LEFT")
    label:SetText(L["Language"])
    label:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    frame.settingsLanguageLabel = label

    -- First line under the heading. The title stays full width.
    local row = CreateFrame("Frame", nil, detail)
    row:SetHeight(28)
    if frame.settingsPageTitle then
        row:SetPoint("TOPLEFT", frame.settingsPageTitle, "BOTTOMLEFT", 32, -12)
        row:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    end
    label:SetParent(row)
    label:ClearAllPoints()
    label:SetPoint("LEFT", row, "LEFT", 0, 0)
    btn:SetParent(row)
    btn:ClearAllPoints()
    btn:SetPoint("LEFT", label, "RIGHT", 12, 0)
    frame.settingsLanguageRow = row

    -- Parent is UIParent, above the click catcher. A menu parented to this
    -- window stays under that catcher, so the row looks open and never clicks.
    local menu = CreateFrame("Frame", "GearQuestLanguageMenu", UIParent, "BackdropTemplate")
    menu:SetFrameStrata("TOOLTIP")
    menu:SetFrameLevel(400)
    menu:EnableMouse(true)
    menu:SetClampedToScreen(true)
    menu:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    if menu.SetBackdropColor then
        menu:SetBackdropColor(0.07, 0.06, 0.05, 1)
    end
    if menu.SetBackdropBorderColor then
        menu:SetBackdropBorderColor(0.78, 0.72, 0.58, 1)
    end
    menu:SetPoint("TOPRIGHT", btn, "BOTTOMRIGHT", 4, -2)
    frame.settingsLanguageMenu = menu
    local catcher = CreateFrame("Frame", nil, UIParent)
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("FULLSCREEN_DIALOG")
    catcher:EnableMouse(true)
    catcher:Hide()
    catcher:SetScript("OnMouseDown", function()
        menu:Hide()
    end)
    menu:SetScript("OnShow", function(self)
        self:SetFrameStrata("TOOLTIP")
        self:SetFrameLevel(400)
        catcher:Show()
    end)
    menu:SetScript("OnHide", function()
        catcher:Hide()
    end)

    local width = 120
    menu.rows = {}
    for i = 1, #options do
        local option = options[i]
        local row = CreateFrame("Button", nil, menu)
        row:SetHeight(22)
        row:SetPoint("TOPLEFT", menu, "TOPLEFT", 8, -6 - ((i - 1) * 22))
        row:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -8, -6 - ((i - 1) * 22))
        row.check = row:CreateTexture(nil, "ARTWORK")
        row.check:SetSize(16, 16)
        row.check:SetPoint("LEFT", row, "LEFT", 2, 0)
        row.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.label:SetPoint("LEFT", row.check, "RIGHT", 4, 0)
        row.label:SetText(option.text)
        row.label:SetTextColor(1, 0.82, 0)
        row.highlight = row:CreateTexture(nil, "BACKGROUND")
        row.highlight:SetAllPoints()
        row.highlight:SetColorTexture(0.72, 0.58, 0.22, 0.35)
        row.highlight:Hide()
        row:SetScript("OnEnter", function(self)
            self.highlight:Show()
            self.label:SetTextColor(1, 0.95, 0.75)
        end)
        row:SetScript("OnLeave", function(self)
            self.highlight:Hide()
            self.label:SetTextColor(1, 0.82, 0)
        end)
        local labelWidth = row.label:GetStringWidth() or 60
        width = math.max(width, 40 + labelWidth)
        row:SetScript("OnClick", function()
            menu:Hide()
            btn:SetText(option.text)
            if Current() == option.value then
                return
            end
            local db = _G.GearQuestForeverDB
            if type(db) ~= "table" then
                db = {}
                _G.GearQuestForeverDB = db
            end
            db.settings = db.settings or {}
            db.settings.locale = option.value
            db.settings.englishInterface = nil
            local needsRestart = option.value ~= "enUS" and GQ.LocalePackAvailable and not GQ:LocalePackAvailable()
            ShowLanguagePrompt(needsRestart)
        end)
        row.value = option.value
        menu.rows[i] = row
    end
    local buttonWidth = 96
    local buttonText = btn:GetFontString()
    local shownLanguage = btn:GetText()
    if buttonText then
        for i = 1, #options do
            btn:SetText(options[i].text)
            buttonWidth = math.max(buttonWidth, math.ceil((buttonText:GetStringWidth() or 0) + 40))
        end
        btn:SetText(shownLanguage)
    end
    btn:SetWidth(buttonWidth)
    menu:SetSize(width + 16, 14 + #options * 22)
    menu:Hide()

    btn:SetScript("OnClick", function()
        if menu:IsShown() then
            menu:Hide()
            return
        end
        local current = Current()
        for i = 1, #menu.rows do
            menu.rows[i].check:SetShown(menu.rows[i].value == current)
        end
        menu:Show()
    end)
    btn:SetScript("OnHide", function()
        menu:Hide()
    end)
end

function GQ.Log.CreateSettingsCheck(parent, label, frameName)
    local ok, btn = pcall(CreateFrame, "CheckButton", frameName, parent, "UICheckButtonTemplate")
    if not ok or not btn then
        btn = CreateFrame("CheckButton", nil, parent)
        btn:SetSize(24, 24)
        btn:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
        btn:SetPushedTexture("Interface\\Buttons\\UI-CheckBox-Down")
        btn:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight")
        btn:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
    end
    btn:SetSize(24, 24)
    local text = btn.Text
    if not text and btn.GetName and btn:GetName() then
        text = _G[btn:GetName() .. "Text"]
    end
    if not text then
        text = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        text:SetPoint("LEFT", btn, "RIGHT", 2, 0)
    end
    text:SetText(label)
    text:SetTextColor(0, 0, 0)
    btn.text = text
    return btn
end

function GQ.Log:CreateGearScoreTooltipSettings(frame, detail, anchor)
    anchor = anchor or detail
    local scoreHit = frame.settingsScoreLabelHit
    local scoreReady = scoreHit and scoreHit.GetParent and scoreHit:GetParent() == detail

    if not scoreReady then
        local label = CreateSettingTitle(detail, detail)
        label:SetText(L["GearQuest score on tooltips"])
        frame.settingsScoreLabel = label

        local hit = CreateFrame("Button", nil, detail)
        hit:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -16)
        hit:SetSize(math.max(label:GetStringWidth() or 0, 1) + 4, math.max(label:GetStringHeight() or 0, 18))
        label:SetParent(hit)
        label:ClearAllPoints()
        label:SetPoint("LEFT", hit, "LEFT", 0, 0)
        frame.settingsScoreLabelHit = hit

        local function ApplyScoreCheck(checked)
            GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
            GearQuestForeverDB.settings.showGearScore = checked and true or false
            GQ.Log:NotifyTooltipsPreview()
        end

        local check = GQ.Log.CreateSettingsCheck(detail, "")
        check:SetPoint("RIGHT", hit, "LEFT", -6, 0)
        check:SetChecked(true)
        if check.text then
            check.text:SetText("")
            check.text:Hide()
        end
        check:SetScript("OnClick", function(self)
            ApplyScoreCheck(self:GetChecked())
        end)
        hit:SetScript("OnClick", function()
            local checked = not check:GetChecked()
            check:SetChecked(checked)
            ApplyScoreCheck(checked)
        end)
        frame.settingsScoreCheck = check

        local hint = CreateSettingHint(detail, detail)
        hint:SetPoint("TOPLEFT", hit, "BOTTOMLEFT", 0, -4)
        hint:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
        hint:SetText(L["Shows the rank, score, and comparison to your equipped gear on gear tooltips."])
        frame.settingsScoreHint = hint
    end

    local specHitExisting = frame.settingsOtherSpecLabelHit
    if specHitExisting and specHitExisting.GetParent and specHitExisting:GetParent() == detail then
        return
    end

    local specAnchor = frame.settingsScoreHint
    if not specAnchor or specAnchor.GetParent and specAnchor:GetParent() ~= detail then
        specAnchor = anchor
    end

    local specLabel = CreateSettingTitle(detail, detail)
    specLabel:SetText(L["Ranks for your other specs"])
    frame.settingsOtherSpecLabel = specLabel

    local specHit = CreateFrame("Button", nil, detail)
    specHit:SetPoint("TOPLEFT", specAnchor, "BOTTOMLEFT", 0, -16)
    specHit:SetSize(math.max(specLabel:GetStringWidth() or 0, 1) + 4, math.max(specLabel:GetStringHeight() or 0, 18))
    specLabel:SetParent(specHit)
    specLabel:ClearAllPoints()
    specLabel:SetPoint("LEFT", specHit, "LEFT", 0, 0)
    frame.settingsOtherSpecLabelHit = specHit

    local function ApplySpecCheck(checked)
        GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
        GearQuestForeverDB.settings.showOtherSpecRanks = checked and true or false
        GQ.Log:NotifyTooltipsPreview()
    end

    local specCheck = GQ.Log.CreateSettingsCheck(detail, "")
    specCheck:SetPoint("RIGHT", specHit, "LEFT", -6, 0)
    specCheck:SetChecked(true)
    if specCheck.text then
        specCheck.text:SetText("")
        specCheck.text:Hide()
    end
    specCheck:SetScript("OnClick", function(self)
        ApplySpecCheck(self:GetChecked())
    end)
    specHit:SetScript("OnClick", function()
        local checked = not specCheck:GetChecked()
        specCheck:SetChecked(checked)
        ApplySpecCheck(checked)
    end)
    frame.settingsOtherSpecCheck = specCheck

    local specHint = CreateSettingHint(detail, detail)
    specHint:SetPoint("TOPLEFT", specHit, "BOTTOMLEFT", 0, -4)
    specHint:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    specHint:SetText(L["Adds the rank each of your class's other specs gives the item at your level, for gearing two specs at once. Off shows only the spec you are playing or simulating."])
    frame.settingsOtherSpecHint = specHint

    local missHitExisting = frame.settingsScoreMissLabelHit
    if missHitExisting and missHitExisting.GetParent and missHitExisting:GetParent() == detail then
        return
    end

    local missLabel = CreateSettingTitle(detail, detail)
    missLabel:SetText(L["Show when GearQuest is not scoring this item"])
    frame.settingsScoreMissLabel = missLabel

    local missHit = CreateFrame("Button", nil, detail)
    missHit:SetPoint("TOPLEFT", specHint, "BOTTOMLEFT", 0, -16)
    missHit:SetSize(math.max(missLabel:GetStringWidth() or 0, 1) + 4, math.max(missLabel:GetStringHeight() or 0, 18))
    missLabel:SetParent(missHit)
    missLabel:ClearAllPoints()
    missLabel:SetPoint("LEFT", missHit, "LEFT", 0, 0)
    frame.settingsScoreMissLabelHit = missHit

    local function ApplyMissCheck(checked)
        GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
        GearQuestForeverDB.settings.showGearScoreMiss = checked and true or false
        if GQ.Data then
            GQ.Data._scoreMissCache = nil
        end
        GQ.Log:NotifyTooltipsPreview()
    end

    local missCheck = GQ.Log.CreateSettingsCheck(detail, "")
    missCheck:SetPoint("RIGHT", missHit, "LEFT", -6, 0)
    missCheck:SetChecked(true)
    if missCheck.text then
        missCheck.text:SetText("")
        missCheck.text:Hide()
    end
    missCheck:SetScript("OnClick", function(self)
        ApplyMissCheck(self:GetChecked())
    end)
    missHit:SetScript("OnClick", function()
        local checked = not missCheck:GetChecked()
        missCheck:SetChecked(checked)
        ApplyMissCheck(checked)
    end)
    frame.settingsScoreMissCheck = missCheck

    local missHint = CreateSettingHint(detail, detail)
    missHint:SetPoint("TOPLEFT", missHit, "BOTTOMLEFT", 0, -4)
    missHint:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    missHint:SetText(L["Uncheck to hide the line that says GearQuest is not scoring this item for your class."])
    frame.settingsScoreMissHint = missHint
end

function GQ.Log:CreateGearScoreBarSetting(frame, detail, anchor)
    local barLabel = CreateFontStringWithFallback(detail, QUEST_DETAIL_TITLE_FONTS)
    barLabel:SetJustifyH("LEFT")
    barLabel:SetText(L["GearQuest score bar"])
    barLabel:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    frame.settingsScoreBarLabel = barLabel

    local barHit = CreateFrame("Button", nil, detail)
    barHit:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -16)
    barHit:SetSize(math.max(barLabel:GetStringWidth() or 0, 1) + 4, math.max(barLabel:GetStringHeight() or 0, 18))
    barLabel:SetParent(barHit)
    barLabel:ClearAllPoints()
    barLabel:SetPoint("LEFT", barHit, "LEFT", 0, 0)
    frame.settingsScoreBarLabelHit = barHit

    local function ApplyBarCheck(checked)
        GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
        GearQuestForeverDB.settings.showGearScoreBar = checked and true or false
        local log = _G.GearQuest and _G.GearQuest.Log
        if log and log.UpdateContextStatus then
            log:UpdateContextStatus()
        end
    end

    local barCheck = GQ.Log.CreateSettingsCheck(detail, "")
    barCheck:SetPoint("RIGHT", barHit, "LEFT", -6, 0)
    barCheck:SetChecked(true)
    if barCheck.text then
        barCheck.text:SetText("")
        barCheck.text:Hide()
    end
    barCheck:SetScript("OnClick", function(self)
        ApplyBarCheck(self:GetChecked())
    end)
    barHit:SetScript("OnClick", function()
        local checked = not barCheck:GetChecked()
        barCheck:SetChecked(checked)
        ApplyBarCheck(checked)
    end)
    frame.settingsScoreBarCheck = barCheck

    local barHint = CreateFontStringWithFallback(detail, {
        "QuestFontNormalSmall",
        "SystemFont_Small",
        "SystemFont_Shadow_Small",
        "QuestFont",
    })
    barHint:SetPoint("TOPLEFT", barHit, "BOTTOMLEFT", 0, -4)
    barHint:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    barHint:SetJustifyH("LEFT")
    barHint:SetWordWrap(true)
    barHint:SetText(L["Shows the score bar in the log header. Off restores the viewing-upgrades line."])
    barHint:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
    frame.settingsScoreBarHint = barHint
end

-- One heading per group. Each row is { top, bottom }: the widget that starts
-- the setting and the one it ends with. Rows sit 28 pixels in from the heading.
function GQ.Log:StackSettingsSections(child, sections)
    child.gqSectionHeaders = child.gqSectionHeaders or {}
    local prev
    for s = 1, #sections do
        local section = sections[s]
        local header = child.gqSectionHeaders[s]
        if not header then
            header = CreateFontStringWithFallback(child, QUEST_DETAIL_HEADER_FONTS)
            header:SetJustifyH("LEFT")
            header:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
            local rule = child:CreateTexture(nil, "ARTWORK")
            rule:SetColorTexture(0, 0, 0, 0.3)
            rule:SetHeight(1)
            rule:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -3)
            rule:SetPoint("RIGHT", child, "RIGHT", -8, 0)
            header.rule = rule
            child.gqSectionHeaders[s] = header
        end
        header:SetText(section.title)
        header:ClearAllPoints()
        if prev then
            header:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", -28, -26)
        else
            header:SetPoint("TOPLEFT", child, "TOPLEFT", 4, -4)
        end
        local anchor, dx, dy = header.rule, 28, -12
        for r = 1, #section.rows do
            local row = section.rows[r]
            if row[1] and row[2] then
                row[1]:ClearAllPoints()
                row[1]:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", dx, dy)
                if row.stretch then
                    row[1]:SetPoint("RIGHT", child, "RIGHT", -8, 0)
                end
                anchor, dx, dy = row[2], 0, -16
                prev = row[2]
            end
        end
    end
    return prev
end

function GQ.Log:CreateChatSetting(frame, detail, anchor)
    local label = CreateFontStringWithFallback(detail, QUEST_DETAIL_TITLE_FONTS)
    label:SetJustifyH("LEFT")
    label:SetText(L["Hide chat messages"])
    label:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    frame.settingsChatLabel = label

    local hit = CreateFrame("Button", nil, detail)
    hit:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -16)
    hit:SetSize(math.max(label:GetStringWidth() or 0, 1) + 4, math.max(label:GetStringHeight() or 0, 18))
    label:SetParent(hit)
    label:ClearAllPoints()
    label:SetPoint("LEFT", hit, "LEFT", 0, 0)
    frame.settingsChatLabelHit = hit

    local function ApplyChatCheck(checked)
        GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
        GearQuestForeverDB.settings.hideChat = checked and true or false
    end

    local check = GQ.Log.CreateSettingsCheck(detail, "", "GearQuestHideChatCheck")
    check:SetPoint("RIGHT", hit, "LEFT", -6, 0)
    local saved = GearQuestForeverDB and GearQuestForeverDB.settings
    check:SetChecked(saved and saved.hideChat and true or false)
    if check.text then
        check.text:SetText("")
        check.text:Hide()
    end
    check:SetScript("OnClick", function(self)
        local box = self
        local function save()
            ApplyChatCheck(box:GetChecked() and true or false)
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(0, save)
        else
            save()
        end
    end)
    hit:SetScript("OnClick", function()
        local checked = not check:GetChecked()
        check:SetChecked(checked)
        ApplyChatCheck(checked)
    end)
    frame.settingsChatCheck = check

    local hint = CreateFontStringWithFallback(detail, {
        "QuestFontNormalSmall",
        "SystemFont_Small",
        "SystemFont_Shadow_Small",
        "QuestFont",
    })
    hint:SetPoint("TOPLEFT", hit, "BOTTOMLEFT", 0, -4)
    hint:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(true)
    hint:SetText(L["Stops GearQuest lines in chat, including login, obtain notices, and /gq replies. A notice that a newer version is available still shows. The log stays."])
    hint:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
    frame.settingsChatHint = hint
end

function GQ.Log:CreateEnchantSetting(frame, detail, anchor)
    local existingHit = frame.settingsEnchantLabelHit
    if existingHit and existingHit.GetParent and existingHit:GetParent() == detail then
        return
    end

    local enchantLabel = CreateSettingTitle(detail, detail)
    enchantLabel:SetText(L["Recommended gear enchantment"])
    frame.settingsEnchantLabel = enchantLabel

    local enchantHit = CreateFrame("Button", nil, detail)
    enchantHit:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -16)
    enchantHit:SetSize(math.max(enchantLabel:GetStringWidth() or 0, 1) + 4, math.max(enchantLabel:GetStringHeight() or 0, 18))
    enchantLabel:SetParent(enchantHit)
    enchantLabel:ClearAllPoints()
    enchantLabel:SetPoint("LEFT", enchantHit, "LEFT", 0, 0)
    frame.settingsEnchantLabelHit = enchantHit

    local function ApplyEnchantCheck(checked)
        GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
        GearQuestForeverDB.settings.showGearEnchant = checked and true or false
        GQ.Log:NotifyTooltipsPreview()
    end

    local enchantCheck = GQ.Log.CreateSettingsCheck(detail, "")
    enchantCheck:SetPoint("RIGHT", enchantHit, "LEFT", -6, 0)
    if enchantCheck.text then
        enchantCheck.text:SetText("")
        enchantCheck.text:Hide()
    end
    enchantCheck:SetScript("OnClick", function(self)
        ApplyEnchantCheck(self:GetChecked())
    end)
    enchantHit:SetScript("OnClick", function()
        local checked = not enchantCheck:GetChecked()
        enchantCheck:SetChecked(checked)
        ApplyEnchantCheck(checked)
    end)
    frame.settingsEnchantCheck = enchantCheck
    do
        local settings = GearQuestForeverDB and GearQuestForeverDB.settings
        enchantCheck:SetChecked(settings and settings.showGearEnchant and true or false)
    end

    local enchantHint = CreateSettingHint(detail, detail)
    enchantHint:SetPoint("TOPLEFT", enchantHit, "BOTTOMLEFT", 0, -4)
    enchantHint:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    enchantHint:SetText(L["Enable the recommended enchantment line on gear tooltips"])
    frame.settingsEnchantHint = enchantHint
end

function GQ.Log.RefreshUnitGearTooltipSetting()
    if GQ.Data and GQ.Data.RefreshUnitGearTips then
        GQ.Data:RefreshUnitGearTips()
    end
end

function GQ.Log:CreateUnitGearSetting(frame, detail, anchor)
    local existingHit = frame.settingsUnitGearLabelHit
    if existingHit and existingHit.GetParent and existingHit:GetParent() == detail then
        return
    end

    local label = CreateSettingTitle(detail, detail)
    label:SetText(L["Hide unit gear tips"])
    frame.settingsUnitGearLabel = label

    local hit = CreateFrame("Button", nil, detail)
    hit:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -16)
    hit:SetSize(math.max(label:GetStringWidth() or 0, 1) + 4, math.max(label:GetStringHeight() or 0, 18))
    label:SetParent(hit)
    label:ClearAllPoints()
    label:SetPoint("LEFT", hit, "LEFT", 0, 0)
    frame.settingsUnitGearLabelHit = hit

    local function ApplyUnitGearCheck(checked)
        GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
        GearQuestForeverDB.settings.hideUnitGearTips = checked and true or false
        if checked and GQ.Data and GQ.Data.ReleaseUnitGearTipData then
            GQ.Data:ReleaseUnitGearTipData()
        end
        GQ.Log.RefreshUnitGearTooltipSetting()
        GQ.Log:NotifyTooltipsPreview()
    end

    local check = GQ.Log.CreateSettingsCheck(detail, "")
    check:SetPoint("RIGHT", hit, "LEFT", -6, 0)
    local saved = GearQuestForeverDB and GearQuestForeverDB.settings
    check:SetChecked(saved and saved.hideUnitGearTips and true or false)
    if check.text then
        check.text:SetText("")
        check.text:Hide()
    end
    check:SetScript("OnClick", function(self)
        ApplyUnitGearCheck(self:GetChecked())
    end)
    hit:SetScript("OnClick", function()
        local checked = not check:GetChecked()
        check:SetChecked(checked)
        ApplyUnitGearCheck(checked)
    end)
    frame.settingsUnitGearCheck = check

    local hint = CreateSettingHint(detail, detail)
    hint:SetPoint("TOPLEFT", hit, "BOTTOMLEFT", 0, -4)
    hint:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    hint:SetText(L["Hides the hunt pieces GearQuest adds when you mouse over a creature, a vendor, a profession trainer, or a quest giver."])
    frame.settingsUnitGearHint = hint
end

function GQ.Log:UnitGearTooltipOptionsComplete(frame, detail)
    if not frame or not detail then
        return false
    end
    local slider = frame.settingsUnitGearMinDropSlider
    if not slider or slider:GetParent() ~= detail then
        return false
    end
    local row = frame.settingsUnitGearSourcesRow
    if not row or row:GetParent() ~= detail then
        return false
    end
    local btn = frame.settingsUnitGearSourcesBtn
    if not btn or btn:GetParent() ~= row then
        return false
    end
    local alwaysHit = frame.settingsUnitGearAlwaysLabelHit
    if not alwaysHit or alwaysHit:GetParent() ~= detail then
        return false
    end
    return true
end

function GQ.Log:ShowUnitGearSourceNote(owner, text, menu)
    if not owner or not text or not GameTooltip then
        return
    end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    if GameTooltip.ClearLines then
        GameTooltip:ClearLines()
    end
    if GameTooltip.SetMaximumWidth then
        GameTooltip:SetMaximumWidth(380)
    end
    GameTooltip:SetText(text, 1, 0.82, 0, 1, true)
    GameTooltip:SetFrameStrata("TOOLTIP")
    local level = 560
    if menu and menu.GetFrameLevel then
        level = math.max(level, menu:GetFrameLevel() + 40)
    end
    GameTooltip:SetFrameLevel(level)
    GameTooltip:Show()
end

function GQ.Log:LayoutUnitGearSourcesMenu(menu, instanceNote)
    if not menu or not menu.checks or not instanceNote then
        return
    end
    local optById = {}
    for i = 1, #GQ.Log.UNIT_GEAR_SOURCE_FILTERS do
        local opt = GQ.Log.UNIT_GEAR_SOURCE_FILTERS[i]
        optById[opt.id] = opt
    end

    local maxW = 180
    for i = 1, #menu.checks do
        local check = menu.checks[i]
        local label = check.label
        if label then
            local opt = optById[check.sourceId]
            if opt then
                label:SetText(L[opt.label] or opt.label)
            end
            local w = label:GetStringWidth() or 0
            if w > maxW then
                maxW = w
            end
            if check.disabled then
                label:EnableMouse(true)
                label:SetScript("OnEnter", function(self)
                    GQ.Log:ShowUnitGearSourceNote(self, instanceNote, menu)
                end)
                label:SetScript("OnLeave", function()
                    GameTooltip:Hide()
                end)
            end
        end
    end

    local menuW = math.min(math.max(maxW + 44, 248), 368)
    local yOff = -10
    local totalH = 14
    for i = 1, #menu.checks do
        local check = menu.checks[i]
        local label = check.label
        check:ClearAllPoints()
        check:SetPoint("TOPLEFT", menu, "TOPLEFT", 8, yOff)
        if label then
            label:ClearAllPoints()
            label:SetPoint("TOPLEFT", check, "TOPRIGHT", 2, 0)
            label:SetWidth(menuW - 38)
            label:SetWordWrap(true)
            label:SetJustifyH("LEFT")
            local rowH = math.max(label:GetStringHeight() or 18, 18)
            yOff = yOff - rowH - 4
            totalH = totalH + rowH + 4
        else
            yOff = yOff - 22
            totalH = totalH + 22
        end
    end
    menu:SetSize(menuW, totalH)
end

function GQ.Log:CreateUnitGearTooltipOptions(frame, detail, anchor)
    if self:UnitGearTooltipOptionsComplete(frame, detail) then
        return
    end

    local function MinDropSliderValue()
        local settings = GearQuestForeverDB and GearQuestForeverDB.settings
        local pct = tonumber(settings and settings.unitGearMinDropPercent) or 0
        if pct < 0 then
            pct = 0
        elseif pct > 5 then
            pct = 5
        end
        return math.floor(pct * 20 + 0.5)
    end

    local function MinDropPercentText(sliderValue)
        local pct = (tonumber(sliderValue) or 0) / 20
        if pct <= 0 then
            return "0"
        end
        if math.abs(pct - math.floor(pct + 0.0001)) < 0.001 then
            return string.format("%.0f", pct)
        end
        return string.format("%.2f", pct)
    end

    local function UnitGearSourceShown(id)
        local settings = GearQuestForeverDB and GearQuestForeverDB.settings
        local hidden = settings and settings.unitGearHiddenSources
        return not (hidden and hidden[id])
    end

    local function SetUnitGearSourceShown(id, shown)
        GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
        local hidden = GearQuestForeverDB.settings.unitGearHiddenSources
        if not hidden then
            hidden = {}
            GearQuestForeverDB.settings.unitGearHiddenSources = hidden
        end
        if shown then
            hidden[id] = nil
        else
            hidden[id] = true
        end
        GQ.Log.RefreshUnitGearTooltipSetting()
        GQ.Log:NotifyTooltipsPreview()
    end

    local alwaysLabel = CreateSettingTitle(detail, detail)
    alwaysLabel:SetText(L["Show unit gear without holding Shift"])
    frame.settingsUnitGearAlwaysLabel = alwaysLabel

    local alwaysHit = CreateFrame("Button", nil, detail)
    alwaysHit:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -16)
    alwaysHit:SetSize(math.max(alwaysLabel:GetStringWidth() or 0, 1) + 4, math.max(alwaysLabel:GetStringHeight() or 0, 18))
    alwaysLabel:SetParent(alwaysHit)
    alwaysLabel:ClearAllPoints()
    alwaysLabel:SetPoint("LEFT", alwaysHit, "LEFT", 0, 0)
    frame.settingsUnitGearAlwaysLabelHit = alwaysHit

    local function ApplyAlwaysShow(checked)
        GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
        GearQuestForeverDB.settings.unitGearAlwaysShow = checked and true or false
        GQ.Log.RefreshUnitGearTooltipSetting()
        GQ.Log:NotifyTooltipsPreview()
    end

    local alwaysCheck = GQ.Log.CreateSettingsCheck(detail, "")
    alwaysCheck:SetPoint("RIGHT", alwaysHit, "LEFT", -6, 0)
    local saved = GearQuestForeverDB and GearQuestForeverDB.settings
    alwaysCheck:SetChecked(saved and saved.unitGearAlwaysShow and true or false)
    if alwaysCheck.text then
        alwaysCheck.text:SetText("")
        alwaysCheck.text:Hide()
    end
    alwaysCheck:SetScript("OnClick", function(self)
        ApplyAlwaysShow(self:GetChecked())
    end)
    alwaysHit:SetScript("OnClick", function()
        local checked = not alwaysCheck:GetChecked()
        alwaysCheck:SetChecked(checked)
        ApplyAlwaysShow(checked)
    end)
    frame.settingsUnitGearAlwaysCheck = alwaysCheck

    local alwaysHint = CreateSettingHint(detail, detail)
    alwaysHint:SetPoint("TOPLEFT", alwaysHit, "BOTTOMLEFT", 0, -4)
    alwaysHint:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    alwaysHint:SetText(L["Lists upgrades on creature, vendor, trainer, and quest giver tooltips without pressing Shift."])
    frame.settingsUnitGearAlwaysHint = alwaysHint

    local chanceLabel = CreateSettingTitle(detail, detail)
    chanceLabel:SetText(L["Show drop chance on unit gear lines"])
    frame.settingsUnitGearChanceLabel = chanceLabel

    local chanceHit = CreateFrame("Button", nil, detail)
    chanceHit:SetPoint("TOPLEFT", alwaysHint, "BOTTOMLEFT", 0, -16)
    chanceHit:SetSize(math.max(chanceLabel:GetStringWidth() or 0, 1) + 4, math.max(chanceLabel:GetStringHeight() or 0, 18))
    chanceLabel:SetParent(chanceHit)
    chanceLabel:ClearAllPoints()
    chanceLabel:SetPoint("LEFT", chanceHit, "LEFT", 0, 0)
    frame.settingsUnitGearChanceLabelHit = chanceHit

    local function ApplyDropChance(checked)
        GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
        GearQuestForeverDB.settings.unitGearShowDropChance = checked and true or false
        GQ.Log.RefreshUnitGearTooltipSetting()
        GQ.Log:NotifyTooltipsPreview()
    end

    local chanceCheck = GQ.Log.CreateSettingsCheck(detail, "")
    chanceCheck:SetPoint("RIGHT", chanceHit, "LEFT", -6, 0)
    chanceCheck:SetChecked(not saved or saved.unitGearShowDropChance ~= false)
    if chanceCheck.text then
        chanceCheck.text:SetText("")
        chanceCheck.text:Hide()
    end
    chanceCheck:SetScript("OnClick", function(self)
        ApplyDropChance(self:GetChecked())
    end)
    chanceHit:SetScript("OnClick", function()
        local checked = not chanceCheck:GetChecked()
        chanceCheck:SetChecked(checked)
        ApplyDropChance(checked)
    end)
    frame.settingsUnitGearChanceCheck = chanceCheck

    local chanceHint = CreateSettingHint(detail, detail)
    chanceHint:SetPoint("TOPLEFT", chanceHit, "BOTTOMLEFT", 0, -4)
    chanceHint:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    chanceHint:SetText(L["Adds the loot chance in grey when GearQuest knows it, for mob drops and rare loot."])
    frame.settingsUnitGearChanceHint = chanceHint

    local sourcesLabel = CreateSettingTitle(detail, detail)
    sourcesLabel:SetText(L["Unit gear sources on tooltips"])
    frame.settingsUnitGearSourcesLabel = sourcesLabel

    local sourcesRow = CreateFrame("Frame", nil, detail)
    sourcesRow:SetPoint("TOPLEFT", chanceHint, "BOTTOMLEFT", 0, -16)
    sourcesRow:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    sourcesRow:SetHeight(20)
    sourcesLabel:SetParent(sourcesRow)
    sourcesLabel:ClearAllPoints()
    sourcesLabel:SetPoint("TOPLEFT", sourcesRow, "TOPLEFT", 0, 0)
    sourcesLabel:SetPoint("RIGHT", sourcesRow, "RIGHT", 0, 0)
    frame.settingsUnitGearSourcesRow = sourcesRow

    local sourcesHint = CreateSettingHint(detail, detail)
    sourcesHint:SetPoint("TOPLEFT", sourcesRow, "BOTTOMLEFT", 0, -4)
    sourcesHint:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    sourcesHint:SetText(L["Choose which sources can appear in unit tooltip upgrade lines."])
    frame.settingsUnitGearSourcesHint = sourcesHint

    local sourcesBtn = CreateFrame("Button", nil, detail, "UIPanelButtonTemplate")
    sourcesBtn:SetHeight(22)
    sourcesBtn:SetPoint("TOPLEFT", sourcesHint, "BOTTOMLEFT", 0, -8)
    sourcesBtn:SetText(L["Choose sources…"])
    frame.settingsUnitGearSourcesBtn = sourcesBtn

    local instanceNote = L["Inside dungeons and raids, Blizzard hides the creature's name and unit on the tooltip from addons. GearQuest cannot tell which mob you are targeting, so it cannot add boss or trash loot lines there. These filters only affect tooltips outside instances."]

    local menu = frame.settingsUnitGearSourcesMenu
    if not menu then
        menu = CreateFrame("Frame", "GearQuestUnitGearSourcesMenu", UIParent, "BackdropTemplate")
        menu:SetFrameStrata("TOOLTIP")
        menu:SetFrameLevel(400)
        menu:EnableMouse(true)
        menu:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 16, edgeSize = 16,
            insets = { left = 4, right = 4, top = 4, bottom = 4 },
        })
        if menu.SetBackdropColor then
            menu:SetBackdropColor(0.07, 0.06, 0.05, 1)
        end
        if menu.SetBackdropBorderColor then
            menu:SetBackdropBorderColor(0.78, 0.72, 0.58, 1)
        end
        menu:Hide()
        frame.settingsUnitGearSourcesMenu = menu
        local menuCatcher = CreateFrame("Frame", nil, UIParent)
        menuCatcher:SetAllPoints(UIParent)
        menuCatcher:SetFrameStrata("FULLSCREEN_DIALOG")
        menuCatcher:SetFrameLevel(348)
        menuCatcher:EnableMouse(true)
        menuCatcher:Hide()
        menuCatcher:SetScript("OnMouseDown", function()
            menu:Hide()
        end)
        menu.catcher = menuCatcher
        menu:SetScript("OnShow", function(self)
            self:SetFrameStrata("TOOLTIP")
            self:SetFrameLevel(500)
            if self.catcher then
                self.catcher:SetFrameLevel(348)
                self.catcher:Show()
            end
            if self.sync then
                self.sync()
            end
            if GQ.Log.LayoutUnitGearSourcesMenu then
                GQ.Log:LayoutUnitGearSourcesMenu(self, instanceNote)
            end
        end)
        menu:SetScript("OnHide", function(self)
            if self.catcher then
                self.catcher:Hide()
            end
            GameTooltip:Hide()
        end)

        menu.checks = {}
        for i = 1, #GQ.Log.UNIT_GEAR_SOURCE_FILTERS do
            local opt = GQ.Log.UNIT_GEAR_SOURCE_FILTERS[i]
            local check = CreateFrame("CheckButton", nil, menu, "UICheckButtonTemplate")
            check:SetSize(22, 22)
            check.sourceId = opt.id
            check.disabled = opt.disabled and true or false
            local label = check:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            label:SetText(L[opt.label] or opt.label)
            check.label = label
            if opt.disabled then
                check:Disable()
                check:SetChecked(false)
                label:SetTextColor(0.45, 0.45, 0.45)
            else
                check:SetScript("OnClick", function(self)
                    SetUnitGearSourceShown(self.sourceId, self:GetChecked() and true or false)
                end)
            end
            menu.checks[#menu.checks + 1] = check
        end

        function menu.sync()
            for j = 1, #menu.checks do
                local check = menu.checks[j]
                if not check.disabled then
                    check:SetChecked(UnitGearSourceShown(check.sourceId))
                end
            end
        end
    end

    self:LayoutUnitGearSourcesMenu(menu, instanceNote)

    sourcesBtn:SetScript("OnClick", function(self)
        if menu:IsShown() then
            menu:Hide()
            return
        end
        menu:ClearAllPoints()
        menu:SetPoint("TOPLEFT", self, "BOTTOMLEFT", -4, -4)
        menu:Show()
    end)

    local minLabel = CreateSettingTitle(detail, detail)
    minLabel:SetText(L["Minimum drop chance on unit gear"])
    frame.settingsUnitGearMinDropLabel = minLabel

    local minHit = CreateFrame("Button", nil, detail)
    minHit:SetPoint("TOPLEFT", sourcesBtn, "BOTTOMLEFT", 0, -14)
    minHit:SetSize(math.max(minLabel:GetStringWidth() or 0, 1) + 4, math.max(minLabel:GetStringHeight() or 0, 18))
    minLabel:SetParent(minHit)
    minLabel:ClearAllPoints()
    minLabel:SetPoint("LEFT", minHit, "LEFT", 0, 0)
    frame.settingsUnitGearMinDropLabelHit = minHit

    local minValue = CreateSettingTitle(detail, detail)
    minValue:SetPoint("LEFT", minHit, "RIGHT", 8, 0)
    frame.settingsUnitGearMinDropValue = minValue

    local minSlider
    local createdOk, created = pcall(CreateFrame, "Slider", "GearQuestUnitGearMinDropSlider", detail, "OptionsSliderTemplate")
    if createdOk and created then
        minSlider = created
    else
        minSlider = CreateFrame("Slider", "GearQuestUnitGearMinDropSlider", detail)
        minSlider:SetOrientation("HORIZONTAL")
        local thumb = minSlider:CreateTexture(nil, "ARTWORK")
        thumb:SetTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
        thumb:SetSize(32, 32)
        minSlider:SetThumbTexture(thumb)
    end
    if minSlider and minSlider.SetParent then
        minSlider:SetParent(detail)
    end
    if minSlider and minSlider.Show then
        minSlider:Show()
    end
    minSlider:SetPoint("TOPLEFT", minHit, "BOTTOMLEFT", 0, -6)
    minSlider:SetWidth(220)
    minSlider:SetHeight(17)
    minSlider:SetMinMaxValues(0, 100)
    minSlider:SetValueStep(1)
    if minSlider.SetObeyStepOnDrag then
        minSlider:SetObeyStepOnDrag(true)
    end
    local sliderName = minSlider:GetName()
    local lowText = minSlider.Low or (sliderName and _G[sliderName .. "Low"])
    local highText = minSlider.High or (sliderName and _G[sliderName .. "High"])
    local titleText = minSlider.Text or (sliderName and _G[sliderName .. "Text"])
    local tooltipsPanel = detail._gqTooltipsPanel
    local lowColor = tooltipsPanel and { 1, 0.95, 0.85 } or DETAIL_TEXT_COLOR
    if lowText then
        lowText:SetText("0")
        lowText:SetTextColor(lowColor[1], lowColor[2], lowColor[3])
    end
    if highText then
        highText:SetText("5%")
        highText:SetTextColor(lowColor[1], lowColor[2], lowColor[3])
    end
    if titleText then
        titleText:SetText("")
        titleText:Hide()
    end
    if tooltipsPanel and GQ.Log and GQ.Log.StyleTooltipsPanelMinDropSlider then
        GQ.Log:StyleTooltipsPanelMinDropSlider(minSlider)
    end

    local function ApplyMinDrop(sliderValue)
        local pct = (tonumber(sliderValue) or 0) / 20
        GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
        GearQuestForeverDB.settings.unitGearMinDropPercent = pct
        GQ.Log.RefreshUnitGearTooltipSetting()
        GQ.Log:NotifyTooltipsPreview()
    end

    minSlider:SetScript("OnValueChanged", function(self, value)
        local text = MinDropPercentText(value)
        if tonumber(text) and tonumber(text) > 0 then
            minValue:SetText(text .. "%")
        else
            minValue:SetText("0")
        end
        if self._gqQuiet then
            return
        end
        if IsMouseButtonDown and IsMouseButtonDown("LeftButton") then
            return
        end
        ApplyMinDrop(value)
    end)
    minSlider:SetScript("OnMouseUp", function(self)
        if self._gqQuiet then
            return
        end
        ApplyMinDrop(self:GetValue())
    end)
    minSlider._gqQuiet = true
    minSlider:SetValue(MinDropSliderValue())
    minSlider._gqQuiet = nil
    if MinDropSliderValue() <= 0 then
        minValue:SetText("0")
    else
        minValue:SetText(MinDropPercentText(minSlider:GetValue()) .. "%")
    end
    frame.settingsUnitGearMinDropSlider = minSlider

    local minHint = CreateSettingHint(detail, detail)
    minHint:SetPoint("TOPLEFT", minSlider, "BOTTOMLEFT", 0, -16)
    minHint:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    minHint:SetText(L["Only lines with a known drop chance are filtered. 0 shows every upgrade."])
    frame.settingsUnitGearMinDropHint = minHint

end

function GQ.Log:CreateTrackerSetting(frame, detail, anchor)
    local label = CreateFontStringWithFallback(detail, QUEST_DETAIL_TITLE_FONTS)
    label:SetJustifyH("LEFT")
    label:SetText(L["Hide tracker"])
    label:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    frame.settingsTrackerLabel = label

    local hit = CreateFrame("Button", nil, detail)
    hit:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -16)
    hit:SetSize(math.max(label:GetStringWidth() or 0, 1) + 4, math.max(label:GetStringHeight() or 0, 18))
    label:SetParent(hit)
    label:ClearAllPoints()
    label:SetPoint("LEFT", hit, "LEFT", 0, 0)
    frame.settingsTrackerLabelHit = hit

    local function ApplyTrackerCheck(checked)
        GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
        GearQuestForeverDB.settings.hideTracker = checked and true or false
        if GQ.Tracker and GQ.Tracker.Refresh then
            GQ.Tracker:Refresh()
        end
    end

    local check = GQ.Log.CreateSettingsCheck(detail, "")
    check:SetPoint("RIGHT", hit, "LEFT", -6, 0)
    local saved = GearQuestForeverDB and GearQuestForeverDB.settings
    check:SetChecked(saved and saved.hideTracker and true or false)
    if check.text then
        check.text:SetText("")
        check.text:Hide()
    end
    check:SetScript("OnClick", function(self)
        ApplyTrackerCheck(self:GetChecked())
    end)
    hit:SetScript("OnClick", function()
        local checked = not check:GetChecked()
        check:SetChecked(checked)
        ApplyTrackerCheck(checked)
    end)
    frame.settingsTrackerCheck = check

    local hint = CreateFontStringWithFallback(detail, {
        "QuestFontNormalSmall",
        "SystemFont_Small",
        "SystemFont_Shadow_Small",
        "QuestFont",
    })
    hint:SetPoint("TOPLEFT", hit, "BOTTOMLEFT", 0, -4)
    hint:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(true)
    hint:SetText(L["Hides the GearQuest tracker. Tracked hunts stay tracked. Turn this off to show the tracker again."])
    hint:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
    frame.settingsTrackerHint = hint
end

function GQ.Log:CreatePaperDollSetting(frame, detail, anchor)
    local label = CreateFontStringWithFallback(detail, QUEST_DETAIL_TITLE_FONTS)
    label:SetJustifyH("LEFT")
    label:SetText(L["Hide character panel list"])
    label:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    frame.settingsPaperDollLabel = label

    local hit = CreateFrame("Button", nil, detail)
    hit:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -16)
    hit:SetSize(math.max(label:GetStringWidth() or 0, 1) + 4, math.max(label:GetStringHeight() or 0, 18))
    label:SetParent(hit)
    label:ClearAllPoints()
    label:SetPoint("LEFT", hit, "LEFT", 0, 0)
    frame.settingsPaperDollLabelHit = hit

    local function ApplyPaperDollCheck(checked)
        GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
        GearQuestForeverDB.settings.hidePaperDollList = checked and true or false
        if checked and GQ.Popup and GQ.Popup.Hide then
            GQ.Popup:Hide()
        end
    end

    local check = GQ.Log.CreateSettingsCheck(detail, "")
    check:SetPoint("RIGHT", hit, "LEFT", -6, 0)
    local saved = GearQuestForeverDB and GearQuestForeverDB.settings
    check:SetChecked(saved and saved.hidePaperDollList and true or false)
    if check.text then
        check.text:SetText("")
        check.text:Hide()
    end
    check:SetScript("OnClick", function(self)
        ApplyPaperDollCheck(self:GetChecked())
    end)
    hit:SetScript("OnClick", function()
        local checked = not check:GetChecked()
        check:SetChecked(checked)
        ApplyPaperDollCheck(checked)
    end)
    frame.settingsPaperDollCheck = check

    local hint = CreateFontStringWithFallback(detail, {
        "QuestFontNormalSmall",
        "SystemFont_Small",
        "SystemFont_Shadow_Small",
        "QuestFont",
    })
    hint:SetPoint("TOPLEFT", hit, "BOTTOMLEFT", 0, -4)
    hint:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(true)
    hint:SetText(L["Right-click on the character panel no longer opens the upgrade list."])
    hint:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
    frame.settingsPaperDollHint = hint
end

function GQ.Log:CreateMapPinSetting(frame, detail, anchor)
    local label = CreateFontStringWithFallback(detail, QUEST_DETAIL_TITLE_FONTS)
    label:SetJustifyH("LEFT")
    label:SetText(L["Hide map pins"])
    label:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    frame.settingsMapPinLabel = label

    local hit = CreateFrame("Button", nil, detail)
    hit:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -16)
    hit:SetSize(math.max(label:GetStringWidth() or 0, 1) + 4, math.max(label:GetStringHeight() or 0, 18))
    label:SetParent(hit)
    label:ClearAllPoints()
    label:SetPoint("LEFT", hit, "LEFT", 0, 0)
    frame.settingsMapPinLabelHit = hit

    local function ApplyMapPinCheck(checked)
        GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
        GearQuestForeverDB.settings.hideMapPins = checked and true or false
        if GQ.Pins and GQ.Pins.Sync then
            GQ.Pins:Sync()
        end
    end

    local check = GQ.Log.CreateSettingsCheck(detail, "")
    check:SetPoint("RIGHT", hit, "LEFT", -6, 0)
    local saved = GearQuestForeverDB and GearQuestForeverDB.settings
    check:SetChecked(saved and saved.hideMapPins and true or false)
    if check.text then
        check.text:SetText("")
        check.text:Hide()
    end
    check:SetScript("OnClick", function(self)
        ApplyMapPinCheck(self:GetChecked())
    end)
    hit:SetScript("OnClick", function()
        local checked = not check:GetChecked()
        check:SetChecked(checked)
        ApplyMapPinCheck(checked)
    end)
    frame.settingsMapPinCheck = check

    local hint = CreateFontStringWithFallback(detail, {
        "QuestFontNormalSmall",
        "SystemFont_Small",
        "SystemFont_Shadow_Small",
        "QuestFont",
    })
    hint:SetPoint("TOPLEFT", hit, "BOTTOMLEFT", 0, -4)
    hint:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(true)
    hint:SetText(L["Hides the icons GearQuest puts on the world map. Show on map and the guide still place the normal map marker."])
    hint:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
    frame.settingsMapPinHint = hint

    local sizeLabel = CreateFontStringWithFallback(detail, QUEST_DETAIL_TITLE_FONTS)
    sizeLabel:SetJustifyH("LEFT")
    sizeLabel:SetText(L["Map pin size"])
    sizeLabel:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    frame.settingsMapPinSizeLabel = sizeLabel

    local sizeHit = CreateFrame("Button", nil, detail)
    sizeHit:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -16)
    sizeHit:SetSize(math.max(sizeLabel:GetStringWidth() or 0, 1) + 4, math.max(sizeLabel:GetStringHeight() or 0, 18))
    sizeLabel:SetParent(sizeHit)
    sizeLabel:ClearAllPoints()
    sizeLabel:SetPoint("LEFT", sizeHit, "LEFT", 0, 0)
    frame.settingsMapPinSizeHit = sizeHit

    local sizeValue = CreateFontStringWithFallback(detail, QUEST_DETAIL_TITLE_FONTS)
    sizeValue:SetPoint("LEFT", sizeHit, "RIGHT", 8, 0)
    sizeValue:SetJustifyH("LEFT")
    sizeValue:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    frame.settingsMapPinSizeValue = sizeValue

    local function PinPercent()
        local settings = GearQuestForeverDB and GearQuestForeverDB.settings
        local percent = math.floor((tonumber(settings and settings.mapPinScalePercent) or 100) + 0.5)
        if percent < 50 then
            percent = 50
        elseif percent > 150 then
            percent = 150
        end
        return percent
    end

    local slider
    local createdOk, created = pcall(CreateFrame, "Slider", "GearQuestMapPinScaleSlider", detail, "OptionsSliderTemplate")
    if createdOk and created then
        slider = created
    else
        slider = CreateFrame("Slider", "GearQuestMapPinScaleSlider", detail)
        slider:SetOrientation("HORIZONTAL")
        local thumb = slider:CreateTexture(nil, "ARTWORK")
        thumb:SetTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
        thumb:SetSize(32, 32)
        slider:SetThumbTexture(thumb)
    end
    slider:SetPoint("TOPLEFT", sizeHit, "BOTTOMLEFT", 0, -6)
    slider:SetWidth(220)
    slider:SetHeight(17)
    slider:SetMinMaxValues(50, 150)
    slider:SetValueStep(1)
    if slider.SetObeyStepOnDrag then
        slider:SetObeyStepOnDrag(true)
    end
    local sliderName = slider:GetName()
    local lowText = slider.Low or (sliderName and _G[sliderName .. "Low"])
    local highText = slider.High or (sliderName and _G[sliderName .. "High"])
    local titleText = slider.Text or (sliderName and _G[sliderName .. "Text"])
    if lowText then
        lowText:SetText("50%")
        lowText:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    end
    if highText then
        highText:SetText("150%")
        highText:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    end
    if titleText then
        titleText:SetText("")
        titleText:Hide()
    end
    local function ApplyPinPercent(percent)
        percent = math.floor((tonumber(percent) or 100) + 0.5)
        if percent < 50 then
            percent = 50
        elseif percent > 150 then
            percent = 150
        end
        GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
        GearQuestForeverDB.settings.mapPinScalePercent = percent
        if GQ.Pins and GQ.Pins.Rescale then
            GQ.Pins:Rescale()
        end
    end
    slider:SetScript("OnValueChanged", function(self, value)
        local percent = math.floor((tonumber(value) or 100) + 0.5)
        if percent < 50 then
            percent = 50
        elseif percent > 150 then
            percent = 150
        end
        sizeValue:SetText(tostring(percent) .. "%")
        if self._gqQuiet then
            return
        end
        if IsMouseButtonDown and IsMouseButtonDown("LeftButton") then
            return
        end
        ApplyPinPercent(percent)
    end)
    slider:SetScript("OnMouseUp", function(self)
        if self._gqQuiet then
            return
        end
        ApplyPinPercent(self:GetValue())
    end)
    slider._gqQuiet = true
    slider:SetValue(PinPercent())
    slider._gqQuiet = nil
    sizeValue:SetText(tostring(PinPercent()) .. "%")
    frame.settingsMapPinSizeSlider = slider

    local sizeHint = CreateFontStringWithFallback(detail, {
        "QuestFontNormalSmall",
        "SystemFont_Small",
        "SystemFont_Shadow_Small",
        "QuestFont",
    })
    sizeHint:SetPoint("TOPLEFT", slider, "BOTTOMLEFT", 0, -16)
    sizeHint:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    sizeHint:SetJustifyH("LEFT")
    sizeHint:SetWordWrap(true)
    sizeHint:SetText(L["100% is the normal icon. It keeps this size when the map zooms, including OpenMap."])
    sizeHint:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
    frame.settingsMapPinSizeHint = sizeHint
end


function GQ.Log:EnsureSettingsPage(frame)
    self:EnsureLogPages(frame)
    local page = frame.settingsPage
    if page.settingsReady then
        return page
    end
    page.settingsReady = true

    local list = CreateFrame("Frame", nil, page)
    ApplyBlackBackground(list)
    ApplyMetalEdge(list, 16)
    frame.settingsList = list

    local function WireSettingsListHover(btn)
        if not btn or btn.gqHover then
            return
        end
        local hover = btn:CreateTexture(nil, "HIGHLIGHT")
        hover:SetAllPoints()
        hover:SetColorTexture(0.62, 0.50, 0.18, 0.55)
        btn:SetHighlightTexture(hover)
        btn.gqHover = hover
    end

    local general = CreateFrame("Button", "GearQuestSettingsGeneral", list)
    general:SetHeight(22)
    general:SetPoint("TOPLEFT", list, "TOPLEFT", 6, -8)
    general:SetPoint("TOPRIGHT", list, "TOPRIGHT", -8, -8)
    general.highlight = general:CreateTexture(nil, "BACKGROUND")
    general.highlight:SetAllPoints()
    general.highlight:SetColorTexture(0.28, 0.22, 0.08, 0.85)
    general.highlight:Show()
    general.text = general:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    general.text:SetPoint("LEFT", general, "LEFT", 8, 0)
    general.text:SetJustifyH("LEFT")
    general.text:SetPoint("RIGHT", general, "RIGHT", -8, 0)
    general.text:SetText(L["General settings"])
    general.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    general:SetScript("OnClick", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log:SetSettingsSection("general")
        end
    end)
    WireSettingsListHover(general)
    frame.settingsGeneralBtn = general

    local hunts = CreateFrame("Button", "GearQuestSettingsHunts", list)
    hunts:SetHeight(22)
    hunts:SetPoint("TOPLEFT", general, "BOTTOMLEFT", 0, -2)
    hunts:SetPoint("TOPRIGHT", general, "BOTTOMRIGHT", 0, -2)
    hunts.highlight = hunts:CreateTexture(nil, "BACKGROUND")
    hunts.highlight:SetAllPoints()
    hunts.highlight:SetColorTexture(0.28, 0.22, 0.08, 0.85)
    hunts.highlight:Hide()
    hunts.text = hunts:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    hunts.text:SetPoint("LEFT", hunts, "LEFT", 8, 0)
    hunts.text:SetJustifyH("LEFT")
    hunts.text:SetPoint("RIGHT", hunts, "RIGHT", -8, 0)
    hunts.text:SetText(L["Hunt settings"])
    hunts.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    hunts:SetScript("OnClick", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log:SetSettingsSection("hunts")
        end
    end)
    WireSettingsListHover(hunts)
    frame.settingsHuntsBtn = hunts

    local commands = CreateFrame("Button", "GearQuestSettingsCommands", list)
    commands:SetHeight(22)
    commands:SetPoint("TOPLEFT", hunts, "BOTTOMLEFT", 0, -2)
    commands:SetPoint("TOPRIGHT", hunts, "BOTTOMRIGHT", 0, -2)
    commands.highlight = commands:CreateTexture(nil, "BACKGROUND")
    commands.highlight:SetAllPoints()
    commands.highlight:SetColorTexture(0.28, 0.22, 0.08, 0.85)
    commands.highlight:Hide()
    commands.text = commands:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    commands.text:SetPoint("LEFT", commands, "LEFT", 8, 0)
    commands.text:SetPoint("RIGHT", commands, "RIGHT", -8, 0)
    commands.text:SetJustifyH("LEFT")
    commands.text:SetText(L["GearQuest Commands"])
    commands.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    commands:SetScript("OnClick", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log:SetSettingsSection("commands")
        end
    end)
    WireSettingsListHover(commands)
    frame.settingsCommandsBtn = commands

    local credits = CreateFrame("Button", "GearQuestSettingsCredits", list)
    credits:SetHeight(22)
    credits:SetPoint("TOPLEFT", commands, "BOTTOMLEFT", 0, -2)
    credits:SetPoint("TOPRIGHT", commands, "BOTTOMRIGHT", 0, -2)
    credits.highlight = credits:CreateTexture(nil, "BACKGROUND")
    credits.highlight:SetAllPoints()
    credits.highlight:SetColorTexture(0.28, 0.22, 0.08, 0.85)
    credits.highlight:Hide()
    credits.text = credits:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    credits.text:SetPoint("LEFT", credits, "LEFT", 8, 0)
    credits.text:SetPoint("RIGHT", credits, "RIGHT", -8, 0)
    credits.text:SetJustifyH("LEFT")
    credits.text:SetText(L["The GearQuest Community"])
    credits.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    credits:SetScript("OnClick", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log:SetSettingsSection("credits")
        end
    end)
    WireSettingsListHover(credits)
    frame.settingsCreditsBtn = credits

    local donations = CreateFrame("Button", "GearQuestSettingsDonations", list)
    donations:SetHeight(22)
    donations:SetPoint("TOPLEFT", credits, "BOTTOMLEFT", 0, -2)
    donations:SetPoint("TOPRIGHT", credits, "BOTTOMRIGHT", 0, -2)
    donations.highlight = donations:CreateTexture(nil, "BACKGROUND")
    donations.highlight:SetAllPoints()
    donations.highlight:SetColorTexture(0.28, 0.22, 0.08, 0.85)
    donations.highlight:Hide()
    donations.text = donations:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    donations.text:SetPoint("LEFT", donations, "LEFT", 8, 0)
    donations.text:SetPoint("RIGHT", donations, "RIGHT", -8, 0)
    donations.text:SetJustifyH("LEFT")
    donations.text:SetText(L["Donations"])
    donations.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    donations:SetScript("OnClick", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log:SetSettingsSection("donations")
        end
    end)
    WireSettingsListHover(donations)
    frame.settingsDonationsBtn = donations

    local detail = CreateFrame("Frame", nil, page)
    EnableClipping(detail)
    ApplyParchmentBackground(detail)
    ApplyMetalEdge(detail, 16)
    frame.settingsDetail = detail

    local pageTitle = CreateFontStringWithFallback(detail, QUEST_DETAIL_TITLE_FONTS)
    pageTitle:SetPoint("TOPLEFT", detail, "TOPLEFT", 16, -16)
    pageTitle:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    pageTitle:SetJustifyH("LEFT")
    pageTitle:SetWordWrap(true)
    pageTitle:SetText(L["General settings"])
    pageTitle:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    frame.settingsPageTitle = pageTitle
    self:CreateLanguageDropdown(frame, detail)

    local SETTINGS_NOTE_FONTS = {
        "QuestFontNormalSmall",
        "SystemFont_Small",
        "SystemFont_Shadow_Small",
        "QuestFont",
    }

    local label = CreateFontStringWithFallback(detail, QUEST_DETAIL_TITLE_FONTS)
    label:SetJustifyH("LEFT")
    label:SetText(L["Hide minimap icon"])
    label:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    frame.settingsMinimapLabel = label

    local labelHit = CreateFrame("Button", nil, detail)
    local languageRow = frame.settingsLanguageRow
    if languageRow then
        labelHit:SetPoint("TOPLEFT", languageRow, "BOTTOMLEFT", 0, -14)
    else
        labelHit:SetPoint("TOPLEFT", pageTitle, "BOTTOMLEFT", 32, -14)
    end
    labelHit:SetSize(math.max(label:GetStringWidth() or 0, 1) + 4, math.max(label:GetStringHeight() or 0, 18))
    label:SetParent(labelHit)
    label:ClearAllPoints()
    label:SetPoint("LEFT", labelHit, "LEFT", 0, 0)
    frame.settingsMinimapLabelHit = labelHit

    local function ApplyMinimapCheck(checked)
        if GQ.Minimap and GQ.Minimap.SetHidden then
            GQ.Minimap:SetHidden(checked)
        end
    end

    local check = GQ.Log.CreateSettingsCheck(detail, "")
    check:SetPoint("RIGHT", labelHit, "LEFT", -6, 0)
    if check.text then
        check.text:SetText("")
        check.text:Hide()
    end
    check:SetScript("OnClick", function(self)
        ApplyMinimapCheck(self:GetChecked())
    end)
    labelHit:SetScript("OnClick", function()
        local checked = not check:GetChecked()
        check:SetChecked(checked)
        ApplyMinimapCheck(checked)
    end)
    frame.settingsMinimapCheck = check

    local hint = CreateFontStringWithFallback(detail, SETTINGS_NOTE_FONTS)
    hint:SetPoint("TOPLEFT", labelHit, "BOTTOMLEFT", 0, -4)
    hint:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(true)
    hint:SetText(L["You can still open GearQuest with /gq while the icon is hidden."])
    hint:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
    frame.settingsHint = hint

    local largeLabel = CreateFontStringWithFallback(detail, QUEST_DETAIL_TITLE_FONTS)
    largeLabel:SetJustifyH("LEFT")
    largeLabel:SetText(L["Window size"])
    largeLabel:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    frame.settingsLargeLabel = largeLabel

    local largeHit = CreateFrame("Button", nil, detail)
    largeHit:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -16)
    largeHit:SetSize(math.max(largeLabel:GetStringWidth() or 0, 1) + 4, math.max(largeLabel:GetStringHeight() or 0, 18))
    largeLabel:SetParent(largeHit)
    largeLabel:ClearAllPoints()
    largeLabel:SetPoint("LEFT", largeHit, "LEFT", 0, 0)
    frame.settingsLargeLabelHit = largeHit

    local largeValue = CreateFontStringWithFallback(detail, QUEST_DETAIL_TITLE_FONTS)
    largeValue:SetPoint("LEFT", largeHit, "RIGHT", 8, 0)
    largeValue:SetJustifyH("LEFT")
    largeValue:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    frame.settingsLargeValue = largeValue

    local function WindowPercent()
        local settings = GearQuestForeverDB and GearQuestForeverDB.settings
        local percent = settings and tonumber(settings.windowScalePercent)
        if not percent and settings and settings.largeWindow then
            percent = 150
        end
        percent = math.floor((tonumber(percent) or 100) + 0.5)
        if percent < 100 then
            percent = 100
        elseif percent > 150 then
            percent = 150
        end
        return percent
    end

    local slider
    local createdOk, created = pcall(CreateFrame, "Slider", "GearQuestWindowScaleSlider", detail, "OptionsSliderTemplate")
    if createdOk and created then
        slider = created
    else
        slider = CreateFrame("Slider", "GearQuestWindowScaleSlider", detail)
        slider:SetOrientation("HORIZONTAL")
        local thumb = slider:CreateTexture(nil, "ARTWORK")
        thumb:SetTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
        thumb:SetSize(32, 32)
        slider:SetThumbTexture(thumb)
    end
    slider:SetPoint("TOPLEFT", largeHit, "BOTTOMLEFT", 0, -6)
    slider:SetWidth(220)
    slider:SetHeight(17)
    slider:SetMinMaxValues(100, 150)
    slider:SetValueStep(1)
    if slider.SetObeyStepOnDrag then
        slider:SetObeyStepOnDrag(true)
    end
    local sliderName = slider:GetName()
    local lowText = slider.Low or (sliderName and _G[sliderName .. "Low"])
    local highText = slider.High or (sliderName and _G[sliderName .. "High"])
    local titleText = slider.Text or (sliderName and _G[sliderName .. "Text"])
    if lowText then
        lowText:SetText("100%")
        lowText:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    end
    if highText then
        highText:SetText("150%")
        highText:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    end
    if titleText then
        titleText:SetText("")
        titleText:Hide()
    end
    local function ApplyWindowPercent(percent)
        percent = math.floor((tonumber(percent) or 100) + 0.5)
        if percent < 100 then
            percent = 100
        elseif percent > 150 then
            percent = 150
        end
        GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
        GearQuestForeverDB.settings.windowScalePercent = percent
        GearQuestForeverDB.settings.largeWindow = nil
        local log = _G.GearQuest and _G.GearQuest.Log
        if log and log.ApplyWindowScale then
            log:ApplyWindowScale()
        end
    end

    slider:SetScript("OnValueChanged", function(self, value)
        local percent = math.floor((tonumber(value) or 100) + 0.5)
        if percent < 100 then
            percent = 100
        elseif percent > 150 then
            percent = 150
        end
        largeValue:SetText(tostring(percent) .. "%")
        if self._gqQuiet then
            return
        end
        -- Resizing while the thumb is held moves the slider under the cursor.
        if IsMouseButtonDown and IsMouseButtonDown("LeftButton") then
            return
        end
        ApplyWindowPercent(percent)
    end)
    slider:SetScript("OnMouseUp", function(self)
        if self._gqQuiet then
            return
        end
        ApplyWindowPercent(self:GetValue())
    end)
    slider._gqQuiet = true
    slider:SetValue(WindowPercent())
    slider._gqQuiet = nil
    largeValue:SetText(tostring(WindowPercent()) .. "%")
    frame.settingsLargeSlider = slider

    local largeHint = CreateFontStringWithFallback(detail, SETTINGS_NOTE_FONTS)
    largeHint:SetPoint("TOPLEFT", slider, "BOTTOMLEFT", 0, -16)
    largeHint:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    largeHint:SetJustifyH("LEFT")
    largeHint:SetWordWrap(true)
    largeHint:SetText(L["100% is the normal window. 150% is half again as tall and wide. Each step is one percent. The filter and the spec menu follow this size."])
    largeHint:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
    frame.settingsLargeHint = largeHint

    local artLabel = CreateFontStringWithFallback(detail, QUEST_DETAIL_TITLE_FONTS)
    artLabel:SetJustifyH("LEFT")
    artLabel:SetText(L["Remove background art"])
    artLabel:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    frame.settingsArtLabel = artLabel

    local artHit = CreateFrame("Button", nil, detail)
    artHit:SetPoint("TOPLEFT", frame.settingsLargeHint, "BOTTOMLEFT", 0, -16)
    artHit:SetSize(math.max(artLabel:GetStringWidth() or 0, 1) + 4, math.max(artLabel:GetStringHeight() or 0, 18))
    artLabel:SetParent(artHit)
    artLabel:ClearAllPoints()
    artLabel:SetPoint("LEFT", artHit, "LEFT", 0, 0)
    frame.settingsArtLabelHit = artHit

    local function ApplyArtCheck(checked)
        GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
        GearQuestForeverDB.settings.hideLogArt = checked and true or false
        local log = _G.GearQuest and _G.GearQuest.Log
        if log and log.UpdateLogScene then
            log:UpdateLogScene()
        end
    end

    local artCheck = GQ.Log.CreateSettingsCheck(detail, "")
    artCheck:SetPoint("RIGHT", artHit, "LEFT", -6, 0)
    if artCheck.text then
        artCheck.text:SetText("")
        artCheck.text:Hide()
    end
    artCheck:SetScript("OnClick", function(self)
        ApplyArtCheck(self:GetChecked())
    end)
    artHit:SetScript("OnClick", function()
        local checked = not artCheck:GetChecked()
        artCheck:SetChecked(checked)
        ApplyArtCheck(checked)
    end)
    frame.settingsArtCheck = artCheck

    local artHint = CreateFontStringWithFallback(detail, SETTINGS_NOTE_FONTS)
    artHint:SetPoint("TOPLEFT", artHit, "BOTTOMLEFT", 0, -4)
    artHint:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    artHint:SetJustifyH("LEFT")
    artHint:SetWordWrap(true)
    artHint:SetText(L["Shows the plain brown log background instead of the class art."])
    artHint:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
    frame.settingsArtHint = artHint

    self:CreateGearScoreBarSetting(frame, detail, artHint)
    self:CreateChatSetting(frame, detail, frame.settingsScoreBarHint)

    local lowerLabel = CreateFontStringWithFallback(detail, QUEST_DETAIL_TITLE_FONTS)
    lowerLabel:SetJustifyH("LEFT")
    lowerLabel:SetText(L["Hide lower ranks"])
    lowerLabel:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    frame.settingsLowerLabel = lowerLabel

    local lowerHit = CreateFrame("Button", nil, detail)
    lowerHit:SetPoint("TOPLEFT", pageTitle, "BOTTOMLEFT", 32, -14)
    lowerHit:SetSize(math.max(lowerLabel:GetStringWidth() or 0, 1) + 4, math.max(lowerLabel:GetStringHeight() or 0, 18))
    lowerLabel:SetParent(lowerHit)
    lowerLabel:ClearAllPoints()
    lowerLabel:SetPoint("LEFT", lowerHit, "LEFT", 0, 0)
    lowerHit:Hide()
    frame.settingsLowerLabelHit = lowerHit

    local function ApplyLowerCheck(checked)
        GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
        GearQuestForeverDB.settings.hideLowerRanks = checked and true or false
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log._wornRankFloor = nil
            log._weaponFiltered = nil
            log._heldOffHand = nil
            log._heldOffBand = nil
            if log.ScheduleListRefresh then
                log:ScheduleListRefresh()
            end
        end
    end

    local lowerCheck = GQ.Log.CreateSettingsCheck(detail, "")
    lowerCheck:SetPoint("RIGHT", lowerHit, "LEFT", -6, 0)
    if lowerCheck.text then
        lowerCheck.text:SetText("")
        lowerCheck.text:Hide()
    end
    lowerCheck:SetScript("OnClick", function(self)
        ApplyLowerCheck(self:GetChecked())
    end)
    lowerHit:SetScript("OnClick", function()
        local checked = not lowerCheck:GetChecked()
        lowerCheck:SetChecked(checked)
        ApplyLowerCheck(checked)
    end)
    lowerCheck:Hide()
    frame.settingsLowerCheck = lowerCheck

    local lowerHint = CreateFontStringWithFallback(detail, SETTINGS_NOTE_FONTS)
    lowerHint:SetPoint("TOPLEFT", lowerHit, "BOTTOMLEFT", 0, -4)
    lowerHint:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    lowerHint:SetJustifyH("LEFT")
    lowerHint:SetWordWrap(true)
    lowerHint:SetText(L["Hides a hunt ranked worse than the piece you are wearing in that slot. An empty slot still shows its hunts. Rings and trinkets use the weaker piece. The (i) list still shows every rank."])
    lowerHint:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
    lowerHint:Hide()
    frame.settingsLowerHint = lowerHint

    local toastLabel = CreateFontStringWithFallback(detail, QUEST_DETAIL_TITLE_FONTS)
    toastLabel:SetJustifyH("LEFT")
    toastLabel:SetText(L["Hide obtain popup"])
    toastLabel:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    frame.settingsToastLabel = toastLabel

    local toastHit = CreateFrame("Button", nil, detail)
    toastHit:SetPoint("TOPLEFT", frame.settingsLowerHint, "BOTTOMLEFT", 0, -16)
    toastHit:SetSize(math.max(toastLabel:GetStringWidth() or 0, 1) + 4, math.max(toastLabel:GetStringHeight() or 0, 18))
    toastLabel:SetParent(toastHit)
    toastLabel:ClearAllPoints()
    toastLabel:SetPoint("LEFT", toastHit, "LEFT", 0, 0)
    toastHit:Hide()
    frame.settingsToastLabelHit = toastHit

    local function ApplyToastCheck(checked)
        GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
        GearQuestForeverDB.settings.hideObtainToast = checked and true or false
        if checked and GQ.Toast and GQ.Toast.ClearQueue then
            GQ.Toast:ClearQueue()
        end
    end

    local toastCheck = GQ.Log.CreateSettingsCheck(detail, "")
    toastCheck:SetPoint("RIGHT", toastHit, "LEFT", -6, 0)
    if toastCheck.text then
        toastCheck.text:SetText("")
        toastCheck.text:Hide()
    end
    toastCheck:SetScript("OnClick", function(self)
        ApplyToastCheck(self:GetChecked())
    end)
    toastHit:SetScript("OnClick", function()
        local checked = not toastCheck:GetChecked()
        toastCheck:SetChecked(checked)
        ApplyToastCheck(checked)
    end)
    toastCheck:Hide()
    frame.settingsToastCheck = toastCheck

    local toastHint = CreateFontStringWithFallback(detail, SETTINGS_NOTE_FONTS)
    toastHint:SetPoint("TOPLEFT", toastHit, "BOTTOMLEFT", 0, -4)
    toastHint:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    toastHint:SetJustifyH("LEFT")
    toastHint:SetWordWrap(true)
    toastHint:SetText(L["Stops the popup when you obtain a piece from the hunt list."])
    toastHint:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
    toastHint:Hide()
    frame.settingsToastHint = toastHint

    local arrowLabel = CreateFontStringWithFallback(detail, QUEST_DETAIL_TITLE_FONTS)
    arrowLabel:SetJustifyH("LEFT")
    arrowLabel:SetText(L["Hide upgrade arrows"])
    arrowLabel:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    frame.settingsArrowLabel = arrowLabel

    local arrowHit = CreateFrame("Button", nil, detail)
    arrowHit:SetPoint("TOPLEFT", toastHint, "BOTTOMLEFT", 0, -16)
    arrowHit:SetSize(math.max(arrowLabel:GetStringWidth() or 0, 1) + 4, math.max(arrowLabel:GetStringHeight() or 0, 18))
    arrowLabel:SetParent(arrowHit)
    arrowLabel:ClearAllPoints()
    arrowLabel:SetPoint("LEFT", arrowHit, "LEFT", 0, 0)
    arrowHit:Hide()
    frame.settingsArrowLabelHit = arrowHit

    local function ApplyArrowCheck(checked)
        GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
        GearQuestForeverDB.settings.hideUpgradeArrows = checked and true or false
        if GQ.Indicator and GQ.Indicator.ApplyArrowVisibility then
            GQ.Indicator:ApplyArrowVisibility()
        end
    end

    local arrowCheck = GQ.Log.CreateSettingsCheck(detail, "")
    arrowCheck:SetPoint("RIGHT", arrowHit, "LEFT", -6, 0)
    if arrowCheck.text then
        arrowCheck.text:SetText("")
        arrowCheck.text:Hide()
    end
    arrowCheck:SetScript("OnClick", function(self)
        ApplyArrowCheck(self:GetChecked())
    end)
    arrowHit:SetScript("OnClick", function()
        local checked = not arrowCheck:GetChecked()
        arrowCheck:SetChecked(checked)
        ApplyArrowCheck(checked)
    end)
    arrowCheck:Hide()
    frame.settingsArrowCheck = arrowCheck

    local arrowHint = CreateFontStringWithFallback(detail, SETTINGS_NOTE_FONTS)
    arrowHint:SetPoint("TOPLEFT", arrowHit, "BOTTOMLEFT", 0, -4)
    arrowHint:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    arrowHint:SetJustifyH("LEFT")
    arrowHint:SetWordWrap(true)
    arrowHint:SetText(L["Removes the green arrow from the quest log, quest giver, loot window, and vendors."])
    arrowHint:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
    arrowHint:Hide()
    frame.settingsArrowHint = arrowHint

    local guideLabel = CreateFontStringWithFallback(detail, QUEST_DETAIL_TITLE_FONTS)
    guideLabel:SetJustifyH("LEFT")
    guideLabel:SetText(L["Hide guide arrow"])
    guideLabel:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    frame.settingsGuideLabel = guideLabel

    local guideHit = CreateFrame("Button", nil, detail)
    guideHit:SetPoint("TOPLEFT", arrowHint, "BOTTOMLEFT", 0, -16)
    guideHit:SetSize(math.max(guideLabel:GetStringWidth() or 0, 1) + 4, math.max(guideLabel:GetStringHeight() or 0, 18))
    guideLabel:SetParent(guideHit)
    guideLabel:ClearAllPoints()
    guideLabel:SetPoint("LEFT", guideHit, "LEFT", 0, 0)
    guideHit:Hide()
    frame.settingsGuideLabelHit = guideHit

    local function ApplyGuideCheck(checked)
        GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
        GearQuestForeverDB.settings.hideGuideArrow = checked and true or false
        if GQ.Guide and GQ.Guide.Apply then
            GQ.Guide:Apply()
        end
    end

    local guideCheck = GQ.Log.CreateSettingsCheck(detail, "")
    guideCheck:SetPoint("RIGHT", guideHit, "LEFT", -6, 0)
    if guideCheck.text then
        guideCheck.text:SetText("")
        guideCheck.text:Hide()
    end
    guideCheck:SetScript("OnClick", function(self)
        ApplyGuideCheck(self:GetChecked())
    end)
    guideHit:SetScript("OnClick", function()
        local checked = not guideCheck:GetChecked()
        guideCheck:SetChecked(checked)
        ApplyGuideCheck(checked)
    end)
    guideCheck:Hide()
    frame.settingsGuideCheck = guideCheck

    local guideHint = CreateFontStringWithFallback(detail, SETTINGS_NOTE_FONTS)
    guideHint:SetPoint("TOPLEFT", guideHit, "BOTTOMLEFT", 0, -4)
    guideHint:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    guideHint:SetJustifyH("LEFT")
    guideHint:SetWordWrap(true)
    guideHint:SetText(L["Removes the arrow that points you toward a hunt. It stays hidden until this is off."])
    guideHint:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
    guideHint:Hide()
    frame.settingsGuideHint = guideHint

    self:CreateMapPinSetting(frame, detail, guideHint)
    self:CreatePaperDollSetting(
        frame,
        detail,
        frame.settingsMapPinSizeHint or frame.settingsMapPinHint or guideHint
    )
    self:CreateTrackerSetting(
        frame,
        detail,
        frame.settingsPaperDollHint or frame.settingsMapPinSizeHint or frame.settingsMapPinHint or guideHint
    )
    if frame.settingsMapPinLabelHit then
        frame.settingsMapPinLabelHit:Hide()
    end
    if frame.settingsMapPinCheck then
        frame.settingsMapPinCheck:Hide()
    end
    if frame.settingsMapPinHint then
        frame.settingsMapPinHint:Hide()
    end
    if frame.settingsMapPinSizeHit then
        frame.settingsMapPinSizeHit:Hide()
    end
    if frame.settingsMapPinSizeValue then
        frame.settingsMapPinSizeValue:Hide()
    end
    if frame.settingsMapPinSizeSlider then
        frame.settingsMapPinSizeSlider:Hide()
    end
    if frame.settingsMapPinSizeHint then
        frame.settingsMapPinSizeHint:Hide()
    end
    if frame.settingsPaperDollLabelHit then
        frame.settingsPaperDollLabelHit:Hide()
    end
    if frame.settingsPaperDollCheck then
        frame.settingsPaperDollCheck:Hide()
    end
    if frame.settingsPaperDollHint then
        frame.settingsPaperDollHint:Hide()
    end
    if frame.settingsTrackerLabelHit then
        frame.settingsTrackerLabelHit:Hide()
    end
    if frame.settingsTrackerCheck then
        frame.settingsTrackerCheck:Hide()
    end
    if frame.settingsTrackerHint then
        frame.settingsTrackerHint:Hide()
    end

    local creditsTitle = CreateFontStringWithFallback(detail, QUEST_DETAIL_TITLE_FONTS)
    creditsTitle:SetPoint("TOPLEFT", pageTitle, "BOTTOMLEFT", 0, -12)
    creditsTitle:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    creditsTitle:SetJustifyH("LEFT")
    creditsTitle:SetWordWrap(true)
    creditsTitle:SetText(
        "Collaborators from the community |cffffffff|TInterface\\AddOns\\"
            .. ADDON_NAME
            .. "\\Art\\GQ-Heart.png:16:16|t|r"
    )
    creditsTitle:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    creditsTitle:Hide()
    frame.settingsCreditsTitle = creditsTitle

    local creditsBody = CreateFontStringWithFallback(detail, QUEST_DETAIL_BODY_FONTS)
    creditsBody:SetPoint("TOPLEFT", creditsTitle, "BOTTOMLEFT", 0, -6)
    creditsBody:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    creditsBody:SetJustifyH("LEFT")
    creditsBody:SetText("Eao\nMainWon\nStikmyre\nClick\nVaniron\nThrayne\nAlteredigor\nDeadlybrew\nTheWawan\nBart2137\nmoosetraxftw\nkaeldrin\nCookiesShorts\nGoadah\nShengjie")
    creditsBody:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    creditsBody:Hide()
    frame.settingsCreditsBody = creditsBody

    local discordInvite = "https://discord.gg/Rx36kzD4YZ"

    local discordHeader = CreateFontStringWithFallback(detail, QUEST_DETAIL_TITLE_FONTS)
    discordHeader:SetPoint("TOPLEFT", creditsBody, "BOTTOMLEFT", 0, -22)
    discordHeader:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    discordHeader:SetJustifyH("LEFT")
    discordHeader:SetText("Discord")
    discordHeader:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    discordHeader:Hide()
    frame.settingsDiscordHeader = discordHeader

    local discordBody = CreateFontStringWithFallback(detail, QUEST_DETAIL_BODY_FONTS)
    discordBody:SetPoint("TOPLEFT", discordHeader, "BOTTOMLEFT", 0, -6)
    discordBody:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
    discordBody:SetJustifyH("LEFT")
    discordBody:SetWordWrap(true)
    discordBody:SetText(L["Join the GearQuest community to talk about class specs, stat weights, and what to hunt next. Share how GearQuest is going for you. Bug reports and feature ideas are welcome there too. Get the latest news and insights, and comment on upcoming features before they are released."])
    discordBody:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    discordBody:Hide()
    frame.settingsDiscordBody = discordBody

    local discordCopy = CreateFrame("Button", "GearQuestDiscordCopy", detail, "UIPanelButtonTemplate")
    discordCopy:SetSize(72, 22)
    discordCopy:SetPoint("TOPRIGHT", discordBody, "BOTTOMRIGHT", 0, -12)
    discordCopy:SetText(L["Copy"])
    GQ:FitButton(discordCopy, 72, 140)
    discordCopy:Hide()
    frame.settingsDiscordCopy = discordCopy

    local discordBox = CreateFrame("EditBox", "GearQuestDiscordInvite", detail, "InputBoxTemplate")
    discordBox:SetAutoFocus(false)
    discordBox:SetHeight(22)
    discordBox:SetPoint("TOPLEFT", discordBody, "BOTTOMLEFT", 8, -12)
    discordBox:SetPoint("RIGHT", discordCopy, "LEFT", -8, 0)
    discordBox:SetText(discordInvite)
    discordBox:SetCursorPosition(0)
    GQ:CalmFont(discordBox)
    discordBox:HookScript("OnShow", function(self)
        GQ:CalmFont(self)
    end)
    discordBox:Hide()
    frame.settingsDiscordBox = discordBox

    local function KeepDiscordInvite(box)
        if box._gqLock then
            return
        end
        if box:GetText() ~= discordInvite then
            box._gqLock = true
            box:SetText(discordInvite)
            box._gqLock = false
        end
    end
    discordBox:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    discordBox:SetScript("OnEditFocusGained", function(self)
        KeepDiscordInvite(self)
        self:HighlightText()
    end)
    discordBox:SetScript("OnTextChanged", function(self)
        KeepDiscordInvite(self)
    end)
    discordBox:SetScript("OnChar", function(self)
        KeepDiscordInvite(self)
        self:HighlightText()
    end)
    discordCopy:SetScript("OnClick", function(self)
        discordBox:Show()
        KeepDiscordInvite(discordBox)
        discordBox:SetFocus()
        discordBox:HighlightText()
        self:SetText("Ctrl+C")
        if C_Timer and C_Timer.After then
            C_Timer.After(1.6, function()
                if self:GetText() == "Ctrl+C" then
                    self:SetText(L["Copy"])
                end
            end)
        end
    end)

    local creditsScroll = CreatePanelScrollFrame("GearQuestSettingsCreditsScroll", detail)
    creditsScroll:Hide()
    frame.settingsCreditsScroll = creditsScroll
    local creditsChild = CreateFrame("Frame", nil, creditsScroll)
    creditsChild:SetSize(20, 20)
    creditsScroll:SetScrollChild(creditsChild)
    frame.settingsCreditsChild = creditsChild
    local creditsWidgets = {
        discordHeader, discordBody, discordBox, discordCopy, creditsTitle, creditsBody,
    }
    for i = 1, #creditsWidgets do
        creditsWidgets[i]:SetParent(creditsChild)
        creditsWidgets[i]:ClearAllPoints()
    end
    discordHeader:SetPoint("TOPLEFT", creditsChild, "TOPLEFT", 4, -2)
    discordHeader:SetJustifyH("LEFT")
    discordBody:SetPoint("TOPLEFT", discordHeader, "BOTTOMLEFT", 0, -6)
    discordBody:SetJustifyH("LEFT")
    discordCopy:SetPoint("TOPRIGHT", discordBody, "BOTTOMRIGHT", 0, -12)
    discordBox:SetPoint("TOPLEFT", discordBody, "BOTTOMLEFT", 8, -12)
    discordBox:SetPoint("RIGHT", discordCopy, "LEFT", -8, 0)
    creditsTitle:SetPoint("TOPLEFT", discordBox, "BOTTOMLEFT", -8, -18)
    creditsTitle:SetJustifyH("LEFT")
    creditsBody:SetPoint("TOPLEFT", creditsTitle, "BOTTOMLEFT", 0, -6)
    creditsBody:SetJustifyH("LEFT")
    WireMouseWheel(creditsScroll, creditsScroll)
    WireMouseWheel(creditsChild, creditsScroll)

    local donationUrl = "https://buymeacoffee.com/weber8210"
    local donationText = "Building GearQuest might be easier than it would have been 5 years ago, but code is expensive and I appreciate any support I can get, and donations enable me to do even more including implementing new cool features that hopefully make your Forever experience smoother :)\n\nAny donations are very much appreciated, thanks!"

    local donationScroll = CreatePanelScrollFrame("GearQuestSettingsDonationsScroll", detail)
    donationScroll:Hide()
    frame.settingsDonationsScroll = donationScroll
    local donationChild = CreateFrame("Frame", nil, donationScroll)
    donationChild:SetSize(20, 20)
    donationScroll:SetScrollChild(donationChild)
    frame.settingsDonationsChild = donationChild

    local donationBody = CreateFontStringWithFallback(donationChild, QUEST_DETAIL_BODY_FONTS)
    donationBody:SetPoint("TOPLEFT", donationChild, "TOPLEFT", 4, -2)
    donationBody:SetJustifyH("LEFT")
    donationBody:SetWordWrap(true)
    donationBody:SetText(L[donationText])
    donationBody:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    donationBody:Hide()
    frame.settingsDonationBody = donationBody

    local donationCopy = CreateFrame("Button", "GearQuestDonationCopy", donationChild, "UIPanelButtonTemplate")
    donationCopy:SetSize(72, 22)
    donationCopy:SetPoint("TOPRIGHT", donationBody, "BOTTOMRIGHT", 0, -12)
    donationCopy:SetText(L["Copy"])
    GQ:FitButton(donationCopy, 72, 140)
    donationCopy:Hide()
    frame.settingsDonationCopy = donationCopy

    local donationBox = CreateFrame("EditBox", "GearQuestDonationLink", donationChild, "InputBoxTemplate")
    donationBox:SetAutoFocus(false)
    donationBox:SetHeight(22)
    donationBox:SetPoint("TOPLEFT", donationBody, "BOTTOMLEFT", 8, -12)
    donationBox:SetPoint("RIGHT", donationCopy, "LEFT", -8, 0)
    donationBox:SetText(donationUrl)
    donationBox:SetCursorPosition(0)
    GQ:CalmFont(donationBox)
    donationBox:HookScript("OnShow", function(self)
        GQ:CalmFont(self)
    end)
    donationBox:Hide()
    frame.settingsDonationBox = donationBox

    local function KeepDonationUrl(box)
        if box._gqLock then
            return
        end
        if box:GetText() ~= donationUrl then
            box._gqLock = true
            box:SetText(donationUrl)
            box._gqLock = false
        end
    end
    donationBox:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    donationBox:SetScript("OnEditFocusGained", function(self)
        KeepDonationUrl(self)
        self:HighlightText()
    end)
    donationBox:SetScript("OnTextChanged", function(self)
        KeepDonationUrl(self)
    end)
    donationBox:SetScript("OnChar", function(self)
        KeepDonationUrl(self)
        self:HighlightText()
    end)
    donationCopy:SetScript("OnClick", function(self)
        donationBox:Show()
        KeepDonationUrl(donationBox)
        donationBox:SetFocus()
        donationBox:HighlightText()
        self:SetText("Ctrl+C")
        if C_Timer and C_Timer.After then
            C_Timer.After(1.6, function()
                if self:GetText() == "Ctrl+C" then
                    self:SetText(L["Copy"])
                end
            end)
        end
    end)

    local donationTitle = CreateFontStringWithFallback(donationChild, QUEST_DETAIL_TITLE_FONTS)
    donationTitle:SetPoint("TOPLEFT", donationBox, "BOTTOMLEFT", -8, -18)
    donationTitle:SetPoint("RIGHT", donationChild, "RIGHT", -8, 0)
    donationTitle:SetJustifyH("LEFT")
    donationTitle:SetWordWrap(true)
    donationTitle:SetText(L["Top donators"])
    donationTitle:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    donationTitle:Hide()
    frame.settingsDonationTitle = donationTitle

    local donationNames = CreateFontStringWithFallback(donationChild, QUEST_DETAIL_BODY_FONTS)
    donationNames:SetPoint("TOPLEFT", donationTitle, "BOTTOMLEFT", 0, -6)
    donationNames:SetPoint("RIGHT", donationChild, "RIGHT", -8, 0)
    donationNames:SetJustifyH("LEFT")
    donationNames:SetWordWrap(true)
    donationNames:SetText("Rodeaschmi\nHugefan\nFucnred\nKamujin\nGuiggiani\nTony\nGarrett\nKestyn\nBonnie\nHendrik\nKrazedKlow\nGabriyel\nBugri\nJerome\nEhmantel")
    donationNames:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    donationNames:Hide()
    frame.settingsDonationNames = donationNames

    WireMouseWheel(donationScroll, donationScroll)
    WireMouseWheel(donationChild, donationScroll)

    local commandScroll = CreatePanelScrollFrame("GearQuestSettingsCommandsScroll", detail)
    commandScroll:Hide()
    frame.settingsCommandsScroll = commandScroll

    local commandChild = CreateFrame("Frame", nil, commandScroll)
    commandChild:SetSize(20, 20)
    commandScroll:SetScrollChild(commandChild)
    frame.settingsCommandsChild = commandChild

    local commandEntries = {
        { "/gq", L["Opens or closes the GearQuest window. /gearquest does the same."] },
        { "/gq log", L["Opens or closes the log. Same as /gq."] },
        { "/gq help", L["Prints the command list in chat."] },
        { "/gq track", L["Tracks the upgrade you have selected in the log."] },
        { "/gq untrack", L["Stops tracking the selected upgrade."] },
        { "/gq set", L["Shows the preview class, level, faction, and spec."] },
        { "/gq set on", L["Shows upgrades for the preview character instead of yours."] },
        { "/gq set off", L["Returns the lists to your own character."] },
        { "/gq set me", L["Copies your class, level, and faction into the preview. /gq me does the same."] },
        { "/gq class hunter", L["Sets the preview class. Use a class name, such as mage or shaman."] },
        { "/gq level 37", L["Sets the preview level from 1 to 60. /gq lvl 37 does the same."] },
        { "/gq faction alliance", L["Sets the preview faction to Alliance or Horde."] },
        { "/gq spec enhancement", L["Sets the specialization. Available from level 10."] },
        { "/gq wipe data", L["Clears tracked, completed, and obtained hunts for this character. Preview and these settings stay."] },
    }
    local commandRows = {}
    local commandAnchor = nil
    for i = 1, #commandEntries do
        local entry = commandEntries[i]
        local cmd = CreateFontStringWithFallback(commandChild, QUEST_DETAIL_BODY_FONTS)
        if commandAnchor then
            cmd:SetPoint("TOPLEFT", commandAnchor, "BOTTOMLEFT", 0, -10)
        else
            cmd:SetPoint("TOPLEFT", commandChild, "TOPLEFT", 4, -2)
        end
        cmd:SetJustifyH("LEFT")
        cmd:SetWordWrap(true)
        cmd:SetText(entry[1])
        cmd:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
        if cmd.SetShadowColor then
            cmd:SetShadowColor(0, 0, 0, 1)
        end
        if cmd.SetShadowOffset then
            cmd:SetShadowOffset(1, -1)
        end
        local expl = CreateFontStringWithFallback(commandChild, QUEST_DETAIL_BODY_FONTS)
        expl:SetPoint("TOPLEFT", cmd, "BOTTOMLEFT", 0, -1)
        expl:SetJustifyH("LEFT")
        expl:SetWordWrap(true)
        expl:SetText(entry[2])
        expl:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
        if expl.SetShadowOffset then
            expl:SetShadowOffset(0, 0)
        end
        commandRows[#commandRows + 1] = { cmd = cmd, expl = expl }
        commandAnchor = expl
    end
    frame.settingsCommandRows = commandRows

    WireMouseWheel(commandScroll, commandScroll)
    WireMouseWheel(commandChild, commandScroll)
    self:MountSettingsGeneral(frame, detail)
    self:MountSettingsHunts(frame, detail)
    self:RefreshSettings()

    return page
end

function GQ.Log:MountSettingsGeneral(frame, detail)
    if not frame or not detail or frame.settingsGeneralScroll then
        return
    end
    local scroll = CreatePanelScrollFrame("GearQuestSettingsGeneralScroll", detail)
    scroll:Hide()
    frame.settingsGeneralScroll = scroll
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(20, 20)
    scroll:SetScrollChild(child)
    frame.settingsGeneralChild = child

    local widgets = {
        frame.settingsLanguageRow,
        frame.settingsMinimapLabelHit, frame.settingsMinimapCheck, frame.settingsHint,
        frame.settingsLargeLabelHit, frame.settingsLargeValue, frame.settingsLargeSlider, frame.settingsLargeHint,
        frame.settingsArtLabelHit, frame.settingsArtCheck, frame.settingsArtHint,
        frame.settingsScoreBarLabelHit, frame.settingsScoreBarCheck, frame.settingsScoreBarHint,
        frame.settingsChatLabelHit, frame.settingsChatCheck, frame.settingsChatHint,
    }
    for i = 1, #widgets do
        if widgets[i] then
            widgets[i]:SetParent(child)
        end
    end
    frame.settingsGeneralLast = self:StackSettingsSections(child, {
        {
            title = L["INTERFACE"],
            rows = {
                { frame.settingsLanguageRow, frame.settingsLanguageRow, stretch = true },
                { frame.settingsMinimapLabelHit, frame.settingsHint },
                { frame.settingsLargeLabelHit, frame.settingsLargeHint },
                { frame.settingsArtLabelHit, frame.settingsArtHint },
                { frame.settingsChatLabelHit, frame.settingsChatHint },
            },
        },
        {
            title = L["TOOLTIPS AND SCORE"],
            rows = {
                { frame.settingsScoreBarLabelHit, frame.settingsScoreBarHint },
            },
        },
    })
    local hints = {
        frame.settingsHint, frame.settingsLargeHint, frame.settingsArtHint,
        frame.settingsScoreBarHint, frame.settingsChatHint,
    }
    for i = 1, #hints do
        if hints[i] then
            hints[i]:SetPoint("RIGHT", child, "RIGHT", -8, 0)
        end
    end
    WireMouseWheel(scroll, scroll)
    WireMouseWheel(child, scroll)
    if detail.EnableMouseWheel then
        detail:EnableMouseWheel(true)
        detail:SetScript("OnMouseWheel", function(_, delta)
            local target = scroll
            if self.settingsSection == "commands" then
                target = frame.settingsCommandsScroll or scroll
            elseif self.settingsSection == "credits" then
                target = frame.settingsCreditsScroll or scroll
            elseif self.settingsSection == "donations" then
                target = frame.settingsDonationsScroll or scroll
            elseif self.settingsSection == "hunts" then
                target = frame.settingsHuntsScroll or scroll
            end
            ScrollFrameOnMouseWheel(target, delta)
        end)
    end
end

function GQ.Log:MountSettingsHunts(frame, detail)
    if not frame or not detail or frame.settingsHuntsScroll then
        return
    end
    local scroll = CreatePanelScrollFrame("GearQuestSettingsHuntsScroll", detail)
    scroll:Hide()
    frame.settingsHuntsScroll = scroll
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(20, 20)
    scroll:SetScrollChild(child)
    frame.settingsHuntsChild = child

    local widgets = {
        frame.settingsLowerLabelHit, frame.settingsLowerCheck, frame.settingsLowerHint,
        frame.settingsToastLabelHit, frame.settingsToastCheck, frame.settingsToastHint,
        frame.settingsArrowLabelHit, frame.settingsArrowCheck, frame.settingsArrowHint,
        frame.settingsGuideLabelHit, frame.settingsGuideCheck, frame.settingsGuideHint,
        frame.settingsMapPinLabelHit, frame.settingsMapPinCheck, frame.settingsMapPinHint,
        frame.settingsMapPinSizeHit, frame.settingsMapPinSizeValue, frame.settingsMapPinSizeSlider, frame.settingsMapPinSizeHint,
        frame.settingsPaperDollLabelHit, frame.settingsPaperDollCheck, frame.settingsPaperDollHint,
        frame.settingsTrackerLabelHit, frame.settingsTrackerCheck, frame.settingsTrackerHint,
    }
    for i = 1, #widgets do
        if widgets[i] then
            widgets[i]:SetParent(child)
        end
    end
    frame.settingsHuntsLast = self:StackSettingsSections(child, {
        {
            title = L["HUNT LIST"],
            rows = {
                { frame.settingsLowerLabelHit, frame.settingsLowerHint },
                { frame.settingsToastLabelHit, frame.settingsToastHint },
            },
        },
        {
            title = L["ARROWS, MAP AND TRACKER"],
            rows = {
                { frame.settingsArrowLabelHit, frame.settingsArrowHint },
                { frame.settingsGuideLabelHit, frame.settingsGuideHint },
                { frame.settingsMapPinLabelHit, frame.settingsMapPinHint },
                { frame.settingsMapPinSizeHit, frame.settingsMapPinSizeHint },
                { frame.settingsPaperDollLabelHit, frame.settingsPaperDollHint },
                { frame.settingsTrackerLabelHit, frame.settingsTrackerHint },
            },
        },
    })
    local hints = {
        frame.settingsLowerHint, frame.settingsToastHint, frame.settingsArrowHint,
        frame.settingsGuideHint, frame.settingsMapPinHint,
        frame.settingsMapPinSizeHint, frame.settingsPaperDollHint, frame.settingsTrackerHint,
    }
    for i = 1, #hints do
        if hints[i] then
            hints[i]:SetPoint("RIGHT", child, "RIGHT", -8, 0)
        end
    end
    WireMouseWheel(scroll, scroll)
    WireMouseWheel(child, scroll)
end

function GQ.Log:LayoutSettingsHunts(frame)
    local scroll = frame and frame.settingsHuntsScroll
    local child = frame and frame.settingsHuntsChild
    local detail = frame and frame.settingsDetail
    if not scroll or not child or not detail then
        return
    end

    scroll:ClearAllPoints()
    local pageTitle = frame.settingsPageTitle
    if pageTitle then
        scroll:SetPoint("TOPLEFT", pageTitle, "BOTTOMLEFT", -2, -8)
    else
        scroll:SetPoint("TOPLEFT", detail, "TOPLEFT", 14, -40)
    end
    scroll:SetPoint("BOTTOMRIGHT", detail, "BOTTOMRIGHT", -(14 + SCROLLBAR_WIDTH), 12)

    local width = scroll:GetWidth()
    if not width or width < 40 then
        width = RIGHT_COLUMN_WIDTH - 56
    end
    child:SetWidth(math.max(width, 40))

    local top = child:GetTop()
    local hint = frame.settingsHuntsLast or frame.settingsTrackerHint
    local bottom = hint and hint.GetBottom and hint:GetBottom()
    local height = 640
    if top and bottom and top > bottom then
        height = (top - bottom) + 24
    end
    child:SetHeight(height)
    UpdateScrollChildRect(scroll)

    local show = self.settingsSection == "hunts"
    local barName = scroll.GetName and scroll:GetName()
    local bar = barName and _G[barName .. "ScrollBar"]
    if show then
        scroll:Show()
        ApplyScrollBarVisibility(scroll)
        if bar and bar.SetFrameLevel and scroll.GetFrameLevel then
            bar:SetFrameLevel(scroll:GetFrameLevel() + 5)
        end
    else
        scroll:Hide()
        if scroll.SetVerticalScroll then
            scroll:SetVerticalScroll(0)
        end
        if bar then
            bar:Hide()
        end
    end

    if show and not frame.settingsHuntsMeasured and C_Timer and C_Timer.After then
        frame.settingsHuntsMeasured = true
        C_Timer.After(0, function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log and log.frame then
                log:LayoutSettingsHunts(log.frame)
            end
        end)
    end
end

function GQ.Log:LayoutSettingsGeneral(frame)
    local scroll = frame and frame.settingsGeneralScroll
    local child = frame and frame.settingsGeneralChild
    local detail = frame and frame.settingsDetail
    if not scroll or not child or not detail then
        return
    end

    scroll:ClearAllPoints()
    local pageTitle = frame.settingsPageTitle
    if pageTitle then
        scroll:SetPoint("TOPLEFT", pageTitle, "BOTTOMLEFT", -2, -8)
    else
        scroll:SetPoint("TOPLEFT", detail, "TOPLEFT", 14, -40)
    end
    scroll:SetPoint("BOTTOMRIGHT", detail, "BOTTOMRIGHT", -(14 + SCROLLBAR_WIDTH), 12)

    local width = scroll:GetWidth()
    if not width or width < 40 then
        width = RIGHT_COLUMN_WIDTH - 56
    end
    child:SetWidth(math.max(width, 40))

    local top = child:GetTop()
    local hint = frame.settingsGeneralLast or frame.settingsChatHint
    local bottom = hint and hint.GetBottom and hint:GetBottom()
    local height = 520
    if top and bottom and top > bottom then
        height = (top - bottom) + 24
    end
    child:SetHeight(height)
    UpdateScrollChildRect(scroll)

    local show = self.settingsSection == nil or self.settingsSection == "general"
    local barName = scroll.GetName and scroll:GetName()
    local bar = barName and _G[barName .. "ScrollBar"]
    if show then
        scroll:Show()
        ApplyScrollBarVisibility(scroll)
        if bar and bar.SetFrameLevel and scroll.GetFrameLevel then
            bar:SetFrameLevel(scroll:GetFrameLevel() + 5)
        end
    else
        scroll:Hide()
        if scroll.SetVerticalScroll then
            scroll:SetVerticalScroll(0)
        end
        if bar then
            bar:Hide()
        end
    end

    if not frame.settingsGeneralMeasured and C_Timer and C_Timer.After then
        frame.settingsGeneralMeasured = true
        C_Timer.After(0, function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log and log.frame then
                log:LayoutSettingsGeneral(log.frame)
            end
        end)
    end
end

function GQ.Log:LayoutSettingsCommands(frame)
    local scroll = frame and frame.settingsCommandsScroll
    local detail = frame and frame.settingsDetail
    if not scroll or not detail then
        return
    end

    scroll:ClearAllPoints()
    local pageTitle = frame.settingsPageTitle
    if pageTitle then
        scroll:SetPoint("TOPLEFT", pageTitle, "BOTTOMLEFT", -2, -8)
    else
        scroll:SetPoint("TOPLEFT", detail, "TOPLEFT", 14, -14)
    end
    scroll:SetPoint("BOTTOMRIGHT", detail, "BOTTOMRIGHT", -(14 + SCROLLBAR_WIDTH), 12)

    local width = scroll:GetWidth()
    if not width or width < 40 then
        width = RIGHT_COLUMN_WIDTH - 56
    end
    local rows = frame.settingsCommandRows
    local child = frame.settingsCommandsChild
    local textWidth = math.max(width - 8, 40)
    if rows then
        for i = 1, #rows do
            rows[i].cmd:SetWidth(textWidth)
            rows[i].expl:SetWidth(textWidth)
        end
    end
    if child then
        local function lineHeight(fs, fallback)
            local h = fs and fs.GetStringHeight and fs:GetStringHeight() or 0
            if not h or h < 1 then
                return fallback
            end
            return h
        end
        local height = 4
        if rows then
            for i = 1, #rows do
                height = height + lineHeight(rows[i].cmd, 14) + 1 + lineHeight(rows[i].expl, 14)
                if i < #rows then
                    height = height + 10
                end
            end
        end
        child:SetWidth(math.max(width, 40))
        child:SetHeight(height + 16)
    end
    UpdateScrollChildRect(scroll)

    local barName = scroll.GetName and scroll:GetName()
    local bar = barName and _G[barName .. "ScrollBar"]
    if self.settingsSection == "commands" then
        scroll:Show()
        ApplyScrollBarVisibility(scroll)
        if bar and bar.SetFrameLevel and scroll.GetFrameLevel then
            bar:SetFrameLevel(scroll:GetFrameLevel() + 5)
        end
    else
        scroll:Hide()
        if bar then
            bar:Hide()
        end
    end

    if not frame.settingsCommandsMeasured and C_Timer and C_Timer.After then
        frame.settingsCommandsMeasured = true
        C_Timer.After(0, function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log and log.frame then
                log:LayoutSettingsCommands(log.frame)
            end
        end)
    end
end

function GQ.Log:SetSettingsSection(section)
    if section ~= "hunts" and section ~= "credits" and section ~= "commands" and section ~= "donations" then
        section = "general"
    end
    self.settingsSection = section
    local frame = self.frame
    if not frame then
        return
    end

    local pageTitle = frame.settingsPageTitle
    local detail = frame.settingsDetail
    if pageTitle and detail then
        local titleText = L["General settings"]
        if section == "hunts" then
            titleText = L["Hunt settings"]
        elseif section == "commands" then
            titleText = L["GearQuest Commands"]
        elseif section == "credits" then
            titleText = L["The GearQuest Community"]
        elseif section == "donations" then
            titleText = L["Donations"]
        end
        pageTitle:ClearAllPoints()
        pageTitle:SetPoint("TOPLEFT", detail, "TOPLEFT", 16, -16)
        pageTitle:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
        pageTitle:SetJustifyH("LEFT")
        pageTitle:SetWordWrap(true)
        pageTitle:SetText(titleText)
    end

    local function setHighlight(btn, on)
        if btn and btn.highlight then
            if on then
                btn.highlight:Show()
            else
                btn.highlight:Hide()
            end
        end
    end

    setHighlight(frame.settingsGeneralBtn, section == "general")
    setHighlight(frame.settingsHuntsBtn, section == "hunts")
    setHighlight(frame.settingsCommandsBtn, section == "commands")
    setHighlight(frame.settingsCreditsBtn, section == "credits")
    setHighlight(frame.settingsDonationsBtn, section == "donations")

    local function setShown(widgets, on)
        for i = 1, #widgets do
            local widget = widgets[i]
            if widget then
                if on then
                    widget:Show()
                else
                    widget:Hide()
                end
            end
        end
    end

    setShown({
        frame.settingsMinimapLabelHit,
        frame.settingsMinimapCheck,
        frame.settingsHint,
        frame.settingsLargeLabelHit,
        frame.settingsLargeValue,
        frame.settingsLargeSlider,
        frame.settingsLargeHint,
        frame.settingsArtLabelHit,
        frame.settingsArtCheck,
        frame.settingsArtHint,
        frame.settingsScoreBarLabelHit,
        frame.settingsScoreBarCheck,
        frame.settingsScoreBarHint,
        frame.settingsChatLabelHit,
        frame.settingsChatCheck,
        frame.settingsChatHint,
        frame.settingsLanguageDrop,
        frame.settingsLanguageLabel,
        frame.settingsLanguageRow,
    }, section == "general")
    setShown({
        frame.settingsLowerLabelHit,
        frame.settingsLowerCheck,
        frame.settingsLowerHint,
        frame.settingsToastLabelHit,
        frame.settingsToastCheck,
        frame.settingsToastHint,
        frame.settingsArrowLabelHit,
        frame.settingsArrowCheck,
        frame.settingsArrowHint,
        frame.settingsGuideLabelHit,
        frame.settingsGuideCheck,
        frame.settingsGuideHint,
        frame.settingsMapPinLabelHit,
        frame.settingsMapPinCheck,
        frame.settingsMapPinHint,
        frame.settingsMapPinSizeHit,
        frame.settingsMapPinSizeValue,
        frame.settingsMapPinSizeSlider,
        frame.settingsMapPinSizeHint,
        frame.settingsPaperDollLabelHit,
        frame.settingsPaperDollCheck,
        frame.settingsPaperDollHint,
        frame.settingsTrackerLabelHit,
        frame.settingsTrackerCheck,
        frame.settingsTrackerHint,
    }, section == "hunts")
    local showCredits = section == "credits"
    setShown({
        frame.settingsCreditsTitle,
        frame.settingsCreditsBody,
        frame.settingsDiscordHeader,
        frame.settingsDiscordBody,
        frame.settingsDiscordBox,
        frame.settingsDiscordCopy,
    }, showCredits)
    if frame.settingsDiscordBox and not showCredits then
        frame.settingsDiscordBox:ClearFocus()
    end
    if frame.settingsDiscordCopy and showCredits then
        frame.settingsDiscordCopy:SetText(L["Copy"])
    end
    local showDonations = section == "donations"
    setShown({
        frame.settingsDonationBody,
        frame.settingsDonationBox,
        frame.settingsDonationCopy,
        frame.settingsDonationTitle,
        frame.settingsDonationNames,
    }, showDonations)
    if frame.settingsDonationBox and not showDonations then
        frame.settingsDonationBox:ClearFocus()
    end
    if frame.settingsDonationCopy and showDonations then
        frame.settingsDonationCopy:SetText(L["Copy"])
    end
    self:LayoutSettingsCommands(frame)
    self:LayoutSettingsGeneral(frame)
    self:LayoutSettingsHunts(frame)
    self:LayoutSettingsCredits(frame)
    self:LayoutSettingsDonations(frame)
end

function GQ.Log:LayoutSettingsPage(frame)
    if not frame.settingsPage or not frame.settingsList or not frame.settingsDetail then
        return
    end

    frame.settingsList:ClearAllPoints()
    frame.settingsList:SetPoint("TOPLEFT", frame.settingsPage, "TOPLEFT", 0, LOG_SECTION_TOP)
    frame.settingsList:SetPoint("BOTTOMLEFT", frame.settingsPage, "BOTTOMLEFT", 0, FOOTER_OFFSET)
    frame.settingsList:SetWidth(LEFT_COLUMN_WIDTH)
    ApplyBlackBackground(frame.settingsList)
    ApplyMetalEdge(frame.settingsList, 16)

    frame.settingsDetail:ClearAllPoints()
    frame.settingsDetail:SetPoint("TOPLEFT", frame.settingsPage, "TOPLEFT", LEFT_COLUMN_WIDTH + COLUMN_GAP, LOG_SECTION_TOP)
    frame.settingsDetail:SetPoint("BOTTOMRIGHT", frame.settingsPage, "BOTTOMRIGHT", 0, FOOTER_OFFSET)
    ApplyMetalEdge(frame.settingsDetail, 16)
    self:LayoutSettingsCommands(frame)
    self:LayoutSettingsGeneral(frame)
    self:LayoutSettingsHunts(frame)
    self:LayoutSettingsCredits(frame)
    self:LayoutSettingsDonations(frame)
end

function GQ.Log:LayoutSettingsCredits(frame)
    local scroll = frame and frame.settingsCreditsScroll
    local child = frame and frame.settingsCreditsChild
    local detail = frame and frame.settingsDetail
    if not scroll or not child or not detail then
        return
    end

    scroll:ClearAllPoints()
    local pageTitle = frame.settingsPageTitle
    if pageTitle then
        scroll:SetPoint("TOPLEFT", pageTitle, "BOTTOMLEFT", -2, -8)
    else
        scroll:SetPoint("TOPLEFT", detail, "TOPLEFT", 14, -40)
    end
    scroll:SetPoint("BOTTOMRIGHT", detail, "BOTTOMRIGHT", -(14 + SCROLLBAR_WIDTH), 12)

    local width = scroll:GetWidth()
    if not width or width < 40 then
        width = RIGHT_COLUMN_WIDTH - 56
    end
    child:SetWidth(math.max(width, 40))
    local textWidth = math.max(width - 12, 40)
    local wrapping = {
        frame.settingsDiscordHeader,
        frame.settingsDiscordBody,
        frame.settingsCreditsTitle,
        frame.settingsCreditsBody,
    }
    for i = 1, #wrapping do
        if wrapping[i] then
            wrapping[i]:SetWidth(textWidth)
        end
    end

    local function lineHeight(fs, fallback)
        local h = fs and fs.GetStringHeight and fs:GetStringHeight() or 0
        if not h or h < 1 then
            return fallback
        end
        return h
    end
    local height = 8
    height = height + lineHeight(frame.settingsDiscordHeader, 18) + 6
    height = height + lineHeight(frame.settingsDiscordBody, 72) + 12
    height = height + 22 + 18
    height = height + lineHeight(frame.settingsCreditsTitle, 18) + 6
    height = height + lineHeight(frame.settingsCreditsBody, 140) + 16
    child:SetHeight(height)
    UpdateScrollChildRect(scroll)

    local barName = scroll.GetName and scroll:GetName()
    local bar = barName and _G[barName .. "ScrollBar"]
    if self.settingsSection == "credits" then
        scroll:Show()
        ApplyScrollBarVisibility(scroll)
        if bar and bar.SetFrameLevel and scroll.GetFrameLevel then
            bar:SetFrameLevel(scroll:GetFrameLevel() + 5)
        end
    else
        scroll:Hide()
        if scroll.SetVerticalScroll then
            scroll:SetVerticalScroll(0)
        end
        if bar then
            bar:Hide()
        end
    end

    if self.settingsSection == "credits" and not frame.settingsCreditsMeasured and C_Timer and C_Timer.After then
        frame.settingsCreditsMeasured = true
        C_Timer.After(0, function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log and log.frame then
                log:LayoutSettingsCredits(log.frame)
            end
        end)
    end
end

function GQ.Log:LayoutSettingsDonations(frame)
    local scroll = frame and frame.settingsDonationsScroll
    local child = frame and frame.settingsDonationsChild
    local detail = frame and frame.settingsDetail
    if not scroll or not child or not detail then
        return
    end

    scroll:ClearAllPoints()
    local pageTitle = frame.settingsPageTitle
    if pageTitle then
        scroll:SetPoint("TOPLEFT", pageTitle, "BOTTOMLEFT", -2, -8)
    else
        scroll:SetPoint("TOPLEFT", detail, "TOPLEFT", 14, -40)
    end
    scroll:SetPoint("BOTTOMRIGHT", detail, "BOTTOMRIGHT", -(14 + SCROLLBAR_WIDTH), 12)

    local width = scroll:GetWidth()
    if not width or width < 40 then
        width = RIGHT_COLUMN_WIDTH - 56
    end
    child:SetWidth(math.max(width, 40))
    local textWidth = math.max(width - 12, 40)
    local wrapping = {
        frame.settingsDonationBody,
        frame.settingsDonationTitle,
        frame.settingsDonationNames,
    }
    for i = 1, #wrapping do
        if wrapping[i] then
            wrapping[i]:SetWidth(textWidth)
        end
    end

    local function lineHeight(fs, fallback)
        local h = fs and fs.GetStringHeight and fs:GetStringHeight() or 0
        if not h or h < 1 then
            return fallback
        end
        return h
    end
    local height = 8
    height = height + lineHeight(frame.settingsDonationBody, 96) + 12
    height = height + 22 + 18
    height = height + lineHeight(frame.settingsDonationTitle, 18) + 6
    height = height + lineHeight(frame.settingsDonationNames, 160) + 16
    child:SetHeight(height)
    UpdateScrollChildRect(scroll)

    local barName = scroll.GetName and scroll:GetName()
    local bar = barName and _G[barName .. "ScrollBar"]
    if self.settingsSection == "donations" then
        scroll:Show()
        ApplyScrollBarVisibility(scroll)
        if bar and bar.SetFrameLevel and scroll.GetFrameLevel then
            bar:SetFrameLevel(scroll:GetFrameLevel() + 5)
        end
    else
        scroll:Hide()
        if scroll.SetVerticalScroll then
            scroll:SetVerticalScroll(0)
        end
        if bar then
            bar:Hide()
        end
    end

    if self.settingsSection == "donations" and not frame.settingsDonationsMeasured and C_Timer and C_Timer.After then
        frame.settingsDonationsMeasured = true
        C_Timer.After(0, function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log and log.frame then
                log:LayoutSettingsDonations(log.frame)
            end
        end)
    end
end

function GQ.Log:RefreshSettings()
    local frame = self.frame
    local check = frame and frame.settingsMinimapCheck
    if not check then
        return
    end
    local hidden = GQ.Minimap and GQ.Minimap.IsHidden and GQ.Minimap:IsHidden()
    check:SetChecked(hidden and true or false)
    local largeSlider = frame.settingsLargeSlider
    if largeSlider and largeSlider.SetValue then
        local settings = GearQuestForeverDB and GearQuestForeverDB.settings
        local percent = settings and tonumber(settings.windowScalePercent)
        if not percent and settings and settings.largeWindow then
            percent = 150
        end
        percent = math.floor((tonumber(percent) or 100) + 0.5)
        if percent < 100 then
            percent = 100
        elseif percent > 150 then
            percent = 150
        end
        largeSlider._gqQuiet = true
        largeSlider:SetValue(percent)
        largeSlider._gqQuiet = nil
        if frame.settingsLargeValue then
            frame.settingsLargeValue:SetText(tostring(percent) .. "%")
        end
    end
    local label = frame.settingsMinimapLabel
    local hit = frame.settingsMinimapLabelHit
    if label and hit and label.GetStringWidth then
        local width = label:GetStringWidth()
        local height = label.GetStringHeight and label:GetStringHeight()
        if width and width > 1 then
            hit:SetWidth(width + 4)
        end
        if height and height > 1 then
            hit:SetHeight(height)
        end
    end

    local artCheck = frame.settingsArtCheck
    if artCheck then
        local settings = GearQuestForeverDB and GearQuestForeverDB.settings
        artCheck:SetChecked(settings and settings.hideLogArt and true or false)
    end
    local scoreCheck = frame.settingsScoreCheck
    if scoreCheck then
        local settings = GearQuestForeverDB and GearQuestForeverDB.settings
        scoreCheck:SetChecked(not settings or settings.showGearScore ~= false)
    end
    local barCheck = frame.settingsScoreBarCheck
    if barCheck then
        local settings = GearQuestForeverDB and GearQuestForeverDB.settings
        barCheck:SetChecked(not settings or settings.showGearScoreBar ~= false)
    end
    local specCheck = frame.settingsOtherSpecCheck
    if specCheck then
        local settings = GearQuestForeverDB and GearQuestForeverDB.settings
        specCheck:SetChecked(not settings or settings.showOtherSpecRanks ~= false)
    end
    local missCheck = frame.settingsScoreMissCheck
    if missCheck then
        local settings = GearQuestForeverDB and GearQuestForeverDB.settings
        missCheck:SetChecked(not settings or settings.showGearScoreMiss ~= false)
    end
    local chatCheck = frame.settingsChatCheck
    if chatCheck then
        local settings = GearQuestForeverDB and GearQuestForeverDB.settings
        chatCheck:SetChecked(settings and settings.hideChat and true or false)
    end
    local trackerCheck = frame.settingsTrackerCheck
    if trackerCheck then
        local settings = GearQuestForeverDB and GearQuestForeverDB.settings
        trackerCheck:SetChecked(settings and settings.hideTracker and true or false)
    end
    local mapPinCheck = frame.settingsMapPinCheck
    if mapPinCheck then
        local settings = GearQuestForeverDB and GearQuestForeverDB.settings
        mapPinCheck:SetChecked(settings and settings.hideMapPins and true or false)
    end
    local paperDollCheck = frame.settingsPaperDollCheck
    if paperDollCheck then
        local settings = GearQuestForeverDB and GearQuestForeverDB.settings
        paperDollCheck:SetChecked(settings and settings.hidePaperDollList and true or false)
    end
    local unitGearCheck = frame.settingsUnitGearCheck
    if unitGearCheck then
        local settings = GearQuestForeverDB and GearQuestForeverDB.settings
        unitGearCheck:SetChecked(settings and settings.hideUnitGearTips and true or false)
    end
    local unitAlways = frame.settingsUnitGearAlwaysCheck
    if unitAlways then
        local settings = GearQuestForeverDB and GearQuestForeverDB.settings
        unitAlways:SetChecked(settings and settings.unitGearAlwaysShow and true or false)
    end
    local unitChance = frame.settingsUnitGearChanceCheck
    if unitChance then
        local settings = GearQuestForeverDB and GearQuestForeverDB.settings
        unitChance:SetChecked(not settings or settings.unitGearShowDropChance ~= false)
    end
    local unitMinSlider = frame.settingsUnitGearMinDropSlider
    if unitMinSlider and not unitMinSlider._gqQuiet then
        local settings = GearQuestForeverDB and GearQuestForeverDB.settings
        local pct = tonumber(settings and settings.unitGearMinDropPercent) or 0
        if pct < 0 then
            pct = 0
        elseif pct > 5 then
            pct = 5
        end
        local sliderVal = math.floor(pct * 20 + 0.5)
        unitMinSlider._gqQuiet = true
        unitMinSlider:SetValue(sliderVal)
        unitMinSlider._gqQuiet = nil
        if frame.settingsUnitGearMinDropValue then
            if sliderVal <= 0 then
                frame.settingsUnitGearMinDropValue:SetText("0")
            else
                local text = string.format("%.2f", pct)
                text = string.gsub(text, "0+$", "")
                text = string.gsub(text, "%.$", "")
                frame.settingsUnitGearMinDropValue:SetText(text .. "%")
            end
        end
    end
    local unitSourcesMenu = frame.settingsUnitGearSourcesMenu
    if unitSourcesMenu and unitSourcesMenu.sync then
        unitSourcesMenu:sync()
    end
    local mapPinSlider = frame.settingsMapPinSizeSlider
    if mapPinSlider and not mapPinSlider._gqQuiet then
        local settings = GearQuestForeverDB and GearQuestForeverDB.settings
        local percent = math.floor((tonumber(settings and settings.mapPinScalePercent) or 100) + 0.5)
        if percent < 50 then
            percent = 50
        elseif percent > 150 then
            percent = 150
        end
        mapPinSlider._gqQuiet = true
        mapPinSlider:SetValue(percent)
        mapPinSlider._gqQuiet = nil
        if frame.settingsMapPinSizeValue then
            frame.settingsMapPinSizeValue:SetText(tostring(percent) .. "%")
        end
    end
    local mapPinLabel = frame.settingsMapPinLabel
    local mapPinHit = frame.settingsMapPinLabelHit
    if mapPinLabel and mapPinHit and mapPinLabel.GetStringWidth then
        local width = mapPinLabel:GetStringWidth()
        local height = mapPinLabel.GetStringHeight and mapPinLabel:GetStringHeight()
        if width and width > 1 then
            mapPinHit:SetWidth(width + 4)
        end
        if height and height > 1 then
            mapPinHit:SetHeight(height)
        end
    end
    local trackerLabel = frame.settingsTrackerLabel
    local trackerHit = frame.settingsTrackerLabelHit
    if trackerLabel and trackerHit and trackerLabel.GetStringWidth then
        local width = trackerLabel:GetStringWidth()
        local height = trackerLabel.GetStringHeight and trackerLabel:GetStringHeight()
        if width and width > 1 then
            trackerHit:SetWidth(width + 4)
        end
        if height and height > 1 then
            trackerHit:SetHeight(height)
        end
    end
    local chatLabel = frame.settingsChatLabel
    local chatHit = frame.settingsChatLabelHit
    if chatLabel and chatHit and chatLabel.GetStringWidth then
        local width = chatLabel:GetStringWidth()
        local height = chatLabel.GetStringHeight and chatLabel:GetStringHeight()
        if width and width > 1 then
            chatHit:SetWidth(width + 4)
        end
        if height and height > 1 then
            chatHit:SetHeight(height)
        end
    end
    local barLabel = frame.settingsScoreBarLabel
    local barHit = frame.settingsScoreBarLabelHit
    if barLabel and barHit and barLabel.GetStringWidth then
        local width = barLabel:GetStringWidth()
        local height = barLabel.GetStringHeight and barLabel:GetStringHeight()
        if width and width > 1 then
            barHit:SetWidth(width + 4)
        end
        if height and height > 1 then
            barHit:SetHeight(height)
        end
    end
    local specLabel = frame.settingsOtherSpecLabel
    local specHit = frame.settingsOtherSpecLabelHit
    if specLabel and specHit and specLabel.GetStringWidth then
        local width = specLabel:GetStringWidth()
        local height = specLabel.GetStringHeight and specLabel:GetStringHeight()
        if width and width > 1 then
            specHit:SetWidth(width + 4)
        end
        if height and height > 1 then
            specHit:SetHeight(height)
        end
    end
    local scoreLabel = frame.settingsScoreLabel
    local scoreHit = frame.settingsScoreLabelHit
    if scoreLabel and scoreHit and scoreLabel.GetStringWidth then
        local width = scoreLabel:GetStringWidth()
        local height = scoreLabel.GetStringHeight and scoreLabel:GetStringHeight()
        if width and width > 1 then
            scoreHit:SetWidth(width + 4)
        end
        if height and height > 1 then
            scoreHit:SetHeight(height)
        end
    end
    local artLabel = frame.settingsArtLabel
    local artHit = frame.settingsArtLabelHit
    if artLabel and artHit and artLabel.GetStringWidth then
        local width = artLabel:GetStringWidth()
        local height = artLabel.GetStringHeight and artLabel:GetStringHeight()
        if width and width > 1 then
            artHit:SetWidth(width + 4)
        end
        if height and height > 1 then
            artHit:SetHeight(height)
        end
    end

    local arrowCheck = frame.settingsArrowCheck
    if arrowCheck then
        local settings = GearQuestForeverDB and GearQuestForeverDB.settings
        arrowCheck:SetChecked(settings and settings.hideUpgradeArrows and true or false)
    end
    local arrowLabel = frame.settingsArrowLabel
    local arrowHit = frame.settingsArrowLabelHit
    if arrowLabel and arrowHit and arrowLabel.GetStringWidth then
        local width = arrowLabel:GetStringWidth()
        local height = arrowLabel.GetStringHeight and arrowLabel:GetStringHeight()
        if width and width > 1 then
            arrowHit:SetWidth(width + 4)
        end
        if height and height > 1 then
            arrowHit:SetHeight(height)
        end
    end

    local guideCheck = frame.settingsGuideCheck
    if guideCheck then
        local settings = GearQuestForeverDB and GearQuestForeverDB.settings
        guideCheck:SetChecked(settings and settings.hideGuideArrow and true or false)
    end
    local guideLabel = frame.settingsGuideLabel
    local guideHit = frame.settingsGuideLabelHit
    if guideLabel and guideHit and guideLabel.GetStringWidth then
        local width = guideLabel:GetStringWidth()
        local height = guideLabel.GetStringHeight and guideLabel:GetStringHeight()
        if width and width > 1 then
            guideHit:SetWidth(width + 4)
        end
        if height and height > 1 then
            guideHit:SetHeight(height)
        end
    end

    local lowerCheck = frame.settingsLowerCheck
    if lowerCheck then
        local settings = GearQuestForeverDB and GearQuestForeverDB.settings
        lowerCheck:SetChecked(settings and settings.hideLowerRanks and true or false)
    end
    local lowerLabel = frame.settingsLowerLabel
    local lowerHit = frame.settingsLowerLabelHit
    if lowerLabel and lowerHit and lowerLabel.GetStringWidth then
        local width = lowerLabel:GetStringWidth()
        local height = lowerLabel.GetStringHeight and lowerLabel:GetStringHeight()
        if width and width > 1 then
            lowerHit:SetWidth(width + 4)
        end
        if height and height > 1 then
            lowerHit:SetHeight(height)
        end
    end

    local toastCheck = frame.settingsToastCheck
    if toastCheck then
        local settings = GearQuestForeverDB and GearQuestForeverDB.settings
        toastCheck:SetChecked(settings and settings.hideObtainToast and true or false)
    end
    local toastLabel = frame.settingsToastLabel
    local toastHit = frame.settingsToastLabelHit
    if toastLabel and toastHit and toastLabel.GetStringWidth then
        local width = toastLabel:GetStringWidth()
        local height = toastLabel.GetStringHeight and toastLabel:GetStringHeight()
        if width and width > 1 then
            toastHit:SetWidth(width + 4)
        end
        if height and height > 1 then
            toastHit:SetHeight(height)
        end
    end

    local enchantCheck = frame.settingsEnchantCheck
    if enchantCheck then
        local settings = GearQuestForeverDB and GearQuestForeverDB.settings
        enchantCheck:SetChecked(settings and settings.showGearEnchant and true or false)
    end
    local enchantLabel = frame.settingsEnchantLabel
    local enchantHit = frame.settingsEnchantLabelHit
    if enchantLabel and enchantHit and enchantLabel.GetStringWidth then
        local width = enchantLabel:GetStringWidth()
        local height = enchantLabel.GetStringHeight and enchantLabel:GetStringHeight()
        if width and width > 1 then
            enchantHit:SetWidth(width + 4)
        end
        if height and height > 1 then
            enchantHit:SetHeight(height)
        end
    end
end

function GQ.Log:SeedSimulatorFromCharacter()
    if GQ.IsPreviewEnabled and GQ:IsPreviewEnabled() then
        return
    end
    self.simClass = GQ:GetEffectiveClass()
    self.simFaction = GQ:GetEffectiveFaction() or "Alliance"
    if GQ.Spec and GQ.Spec.GetDisplaySpec then
        self.simSpec = GQ.Spec:GetDisplaySpec(self.simClass)
    end
    if self.frame and self.frame.simLevelEdit and not (self.frame.simLevelEdit.HasFocus and self.frame.simLevelEdit:HasFocus()) then
        self.frame.simLevelEdit:SetText(tostring(GQ:GetEffectiveLevel() or 1))
    end
end

function GQ.Log:SelectSimulatorClass(classFile)
    self.simClass = classFile
    if GQ.Spec then
        local options = GQ.Spec:GetOptions(classFile) or {}
        local stillValid = false
        for _, opt in ipairs(options) do
            if opt.id == self.simSpec and GQ.Spec:IsSpecSelectable(opt.id, classFile) then
                stillValid = true
                break
            end
        end
        if not stillValid then
            local ownClass = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
            local previewOn = GQ.IsPreviewEnabled and GQ:IsPreviewEnabled()
            if not previewOn and classFile == ownClass and GQ.Spec.GetDisplaySpec then
                self.simSpec = GQ.Spec:GetDisplaySpec(classFile)
            else
                self.simSpec = GQ.Spec:GetSavedSpec(classFile) or GQ.Spec:GetDefaultSpec(classFile)
            end
        end
    end
    self:RefreshSimulator()
end

function GQ.Log:SetSimulatorChoiceHighlight(btn, selected, moteScale)
    if not btn then
        return
    end
    btn:SetEnabled(true)
    local border = btn.gqChoiceBorder
    if not border then
        border = CreateFrame("Frame", nil, btn)
        border:SetPoint("TOPLEFT", btn, "TOPLEFT", -4, 4)
        border:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 4, -4)
        border:EnableMouse(false)
        border:SetFrameLevel((btn:GetFrameLevel() or 1) + 6)

        local function rim(r, g, b, a1, a2, thickness, horizontal)
            local tex = border:CreateTexture(nil, "ARTWORK", nil, 1)
            tex:SetColorTexture(r, g, b, 1)
            tex:SetPoint(a1, border, a1, 0, 0)
            tex:SetPoint(a2, border, a2, 0, 0)
            if horizontal then
                tex:SetHeight(thickness)
            else
                tex:SetWidth(thickness)
            end
        end
        rim(1, 0.84, 0.1, "TOPLEFT", "TOPRIGHT", 3, true)
        rim(1, 0.7, 0.05, "BOTTOMLEFT", "BOTTOMRIGHT", 3, true)
        rim(1, 0.8, 0.08, "TOPLEFT", "BOTTOMLEFT", 3, false)
        rim(1, 0.74, 0.06, "TOPRIGHT", "BOTTOMRIGHT", 3, false)

        local motes = {}
        local moteCount = 28
        local scale = moteScale or 1
        for i = 1, moteCount do
            local mote = border:CreateTexture(nil, "OVERLAY", nil, 7)
            mote:SetTexture("Interface\\Minimap\\Ping\\ping4")
            mote:SetBlendMode("ADD")
            local size = (4 + (i % 3)) * scale
            if i % 7 == 0 then
                size = size + scale
            end
            if size < 1 then
                size = 1
            end
            mote:SetSize(size, size)
            mote:SetVertexColor(1, 0.9, 0.35)
            mote.gqOffset = (i - 1) / moteCount
            mote.gqRadius = (i % 2 == 0) and 1 or 0.9
            mote.gqSpeed = (i % 2 == 0) and (1 / 9) or (1 / 13)
            mote.gqAlpha = 0.85 + ((i % 4) * 0.05)
            motes[i] = mote
        end
        border.gqSparks = motes

        border:SetScript("OnUpdate", function(self, elapsed)
            elapsed = elapsed or 0
            self.gqPhase = (self.gqPhase or 0) + elapsed
            local w = self:GetWidth()
            local h = self:GetHeight()
            if not w or not h or w < 4 or h < 4 then
                return
            end
            local cx = w * 0.5
            local cy = h * 0.5
            local rx = w * 0.5
            local ry = h * 0.5
            for i = 1, #self.gqSparks do
                local mote = self.gqSparks[i]
                local travel = (mote.gqOffset + (self.gqPhase * mote.gqSpeed)) % 1
                local turn = travel * math.pi * 2
                local breathe = 1 + (0.06 * math.sin((self.gqPhase * 1.3) + (i * 0.7)))
                local reach = mote.gqRadius * breathe
                local x = cx + (rx * reach * math.sin(turn))
                local y = cy + (ry * reach * math.cos(turn))
                mote:ClearAllPoints()
                mote:SetPoint("CENTER", self, "BOTTOMLEFT", x, y)
                mote:SetAlpha(mote.gqAlpha * (0.92 + (0.08 * math.sin((self.gqPhase * 0.8) + i))))
            end
        end)
        btn.gqChoiceBorder = border
    end
    if selected then
        border:Show()
    else
        border:Hide()
    end
end

function GQ.Log:RefreshSimulator()
    if not self.frame or not self.frame.simClassButtons then
        return
    end

    if not self.simClass then
        self.simClass = GQ:GetEffectiveClass()
    end
    if not self.simFaction then
        self.simFaction = GQ:GetEffectiveFaction() or "Alliance"
    end
    if self.frame.simLevelEdit then
        local focused = false
        if self.frame.simLevelEdit.HasFocus then
            focused = self.frame.simLevelEdit:HasFocus()
        end
        local text = self.frame.simLevelEdit:GetText() or ""
        if not focused and text == "" then
            self.frame.simLevelEdit:SetText(tostring(GQ:GetEffectiveLevel() or 1))
        end
    end

    for _, btn in ipairs(self.frame.simClassButtons) do
        local selected = btn.classFile == self.simClass
        btn.selected = selected
        if selected then
            local art = btn.scene and btn.scene:IsShown()
            btn.highlight:SetAlpha(art and 0.22 or 0.55)
            btn.highlight:Show()
        else
            btn.highlight:Hide()
        end
    end

    if self.frame.simAllianceBtn then
        self:SetSimulatorChoiceHighlight(self.frame.simAllianceBtn, self.simFaction == "Alliance")
        self:SetSimulatorChoiceHighlight(self.frame.simHordeBtn, self.simFaction == "Horde")
    end

    local level = tonumber(self.frame.simLevelEdit and self.frame.simLevelEdit:GetText()) or GQ:GetEffectiveLevel() or 1
    local specOptions = {}
    if GQ.Spec and GQ.Spec.GetOptions then
        for _, opt in ipairs(GQ.Spec:GetOptions(self.simClass) or {}) do
            if GQ.Spec:IsSpecSelectable(opt.id, self.simClass) then
                specOptions[#specOptions + 1] = opt
            end
        end
    end

    local specValid = false
    for _, opt in ipairs(specOptions) do
        if opt.id == self.simSpec then
            specValid = true
            break
        end
    end
    if not specValid then
        local ownClass = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
        local previewOn = GQ.IsPreviewEnabled and GQ:IsPreviewEnabled()
        local picked = nil
        if not previewOn and self.simClass == ownClass and GQ.Spec.GetDisplaySpec then
            picked = GQ.Spec:GetDisplaySpec(self.simClass)
        elseif GQ.Spec.GetSavedSpec then
            picked = GQ.Spec:GetSavedSpec(self.simClass)
        end
        local pickedOk = false
        if picked then
            for _, opt in ipairs(specOptions) do
                if opt.id == picked then
                    pickedOk = true
                    break
                end
            end
        end
        self.simSpec = pickedOk and picked or (specOptions[1] and specOptions[1].id or nil)
    end

    if self.frame.simSpecHeader then
        if #specOptions > 0 then
            self.frame.simSpecHeader:Show()
        else
            self.frame.simSpecHeader:Hide()
        end
    end

    for i, specBtn in ipairs(self.frame.simSpecButtons) do
        local opt = specOptions[i]
        if opt then
            specBtn:Show()
            specBtn.specLabel = opt.label
            specBtn:SetText(opt.label)
            specBtn.specId = opt.id
            self:SetSimulatorChoiceHighlight(specBtn, self.simSpec == opt.id)
        else
            specBtn:Hide()
            specBtn.specLabel = nil
            specBtn.specId = nil
        end
    end

    local className = (GQ.Preview and GQ.Preview.FormatClassName and GQ.Preview:FormatClassName(self.simClass)) or self.simClass
    local specLabel = ""
    if self.simSpec and GQ.Spec then
        for _, opt in ipairs(specOptions) do
            if opt.id == self.simSpec then
                specLabel = ", " .. opt.label
                break
            end
        end
    end

    local viewing = string.format(
        L["Simulate a level %s %s %s%s, then click Simulate to apply and open the log."],
        tostring(level),
        self.simFaction or "Alliance",
        className,
        specLabel
    )
    if self.frame.simStatus then
        self.frame.simStatus:SetText(viewing)
    end

    self:UpdateSimulatorResetButton()
    self:LayoutSimulatorContent(self.frame)
end

function GQ.Log:UpdateSimulatorResetButton()
    local frame = self.frame
    local btn = frame and frame.simResetBtn
    if not btn then
        return
    end
    local simulated = GQ.IsPreviewEnabled and GQ:IsPreviewEnabled()
    btn:SetEnabled(simulated and true or false)
    local hover = frame.simResetHover
    if not hover then
        return
    end
    if simulated then
        hover:Hide()
        if GameTooltip and GameTooltip.GetOwner and GameTooltip:GetOwner() == hover then
            GameTooltip:Hide()
        end
    else
        hover:Show()
    end
end

function GQ.Log:ApplySimulator()
    if not GQ.Preview then
        return
    end

    local levelText = ""
    if self.frame.simLevelEdit and GQ.Preview.SanitizeLevelEdit then
        levelText = GQ.Preview:SanitizeLevelEdit(self.frame.simLevelEdit)
    elseif self.frame.simLevelEdit then
        levelText = tostring(self.frame.simLevelEdit:GetText() or ""):gsub("%D", "")
    end
    if levelText == "" then
        GQ:Chat(string.format(L["|cff66ccffGearQuest|r: Enter a level between 1 and %d."], GQ.MAX_PLAYER_LEVEL or 60))
        return
    end
    if self._simApplyPending then
        return
    end

    local classFile = self.simClass
    local specId = self.simSpec
    local faction = self.simFaction
    self._simApplyPending = true
    if GQ.Custom and GQ.Custom.ShowWorking then
        GQ.Custom:ShowWorking()
        if not GQ.Custom._job then
            GQ.Custom._awaitList = true
        end
    end

    local function run()
        local called, ok, err = pcall(GQ.Preview.ApplySimulation, GQ.Preview, classFile, levelText, specId, faction)
        self._simApplyPending = nil
        local thrown = not called and ok
        if thrown then
            ok, err = false, nil
        end
        if not ok then
            if GQ.Custom then
                if not GQ.Custom._job then
                    GQ.Custom._awaitList = nil
                end
                if GQ.Custom.HideWorking and not GQ.Custom._job then
                    GQ.Custom:HideWorking()
                end
            end
            GQ:Chat("|cff66ccffGearQuest|r: " .. (err or L["Could not simulate."]))
            if thrown then
                error(thrown, 0)
            end
            return
        end
        self:SetPageTab("log")
    end

    if C_Timer and C_Timer.After then
        C_Timer.After(0, run)
    else
        run()
    end
end

function GQ.Log:ResetSimulator()
    if not GQ.Preview then
        return
    end
    GQ.Preview:ApplyCurrentCharacter()
    GQ.Preview:SetEnabled(false)
    GQ.Preview:PrintNowViewing()
    self.simClass = GQ:GetEffectiveClass()
    self.simFaction = GQ:GetEffectiveFaction()
    self.simSpec = (GQ.Spec and GQ.Spec.GetDisplaySpec and GQ.Spec:GetDisplaySpec())
        or (GQ.Spec and GQ.Spec:GetEffectiveSpec())
        or nil
    if self.frame and self.frame.simLevelEdit then
        self.frame.simLevelEdit:SetText(tostring(GQ:GetEffectiveLevel() or 1))
    end
    if GQ.RefreshUI then
        GQ:RefreshUI()
    end
    self:RefreshSimulator()
    self:SetPageTab("log")
end

function GQ.Log:WireControls(frame)
    frame.trackBtn:SetScript("OnClick", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log:DismissTrackIntro()
        end
        if not log or not log.selectedHuntId and log:GetPageTab() ~= "lookup" then
            return
        end
        local huntId = log.selectedHuntId
        if log:GetPageTab() == "lookup" then
            huntId = log.lookupEntry and log.lookupEntry.id
        end
        if not huntId then
            return
        end
        local status = GetHuntStatus(huntId)
        local onLookup = log:GetPageTab() == "lookup"
        if (not onLookup and log:GetListTab() == "completed") or status == "tracked" then
            log:RequestUntrackHunt(huntId)
        else
            log:TrackHunt(huntId)
        end
    end)
    frame.trackBtn:SetScript("OnEnter", function(self)
        if self:GetText() ~= L["Track"] then
            return
        end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["Click to track this hunt. The Guide feature can be enabled."], 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    frame.trackBtn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    frame.untrackBtn:SetScript("OnClick", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if log and log.selectedHuntId then
            log:RequestUntrackHunt(log.selectedHuntId)
        end
    end)

    if frame.mapBtn then
        frame.mapBtn:SetScript("OnClick", function()
            local log = _G.GearQuest and _G.GearQuest.Log
            if not log or not GQ.Map or not GQ.Map.Show then
                return
            end
            local entry = log:GetPageTab() == "lookup" and log.lookupEntry or log.selectedEntry
            if not entry and log:GetPageTab() ~= "lookup" and log.selectedHuntId and GQ.Data and GQ.Data.GetEntryById then
                entry = GQ.Data:GetEntryById(log.selectedHuntId)
            end
            if entry then
                GQ.Map:Show(entry)
            end
        end)
    end

    frame.exitBtn:SetScript("OnClick", function()
        local log = _G.GearQuest and _G.GearQuest.Log
        if log then
            log:Hide()
        end
    end)
    self:StartTrackIntro(frame.trackBtn)
end

function GQ.Log:BindExistingFrame(frame)
    self.frame = frame
    ApplyLogWindowLayer(frame)
    ApplyModernChrome(frame)
    WireLogWindowMouseWheel(frame)
    self.listRows = {}
    self.selectedHuntId = nil
    self.selectedEntry = nil
    frame.scroll = frame.scroll or _G.GearQuestLogListScrollFrame
    frame.scrollChild = frame.scrollChild or _G.GearQuestLogListScrollChild
    frame.detailScroll = frame.detailScroll or _G.GearQuestLogDetailScrollFrame
    frame.detailChild = frame.detailChild or _G.GearQuestLogDetailScrollChild
    frame.listInset = frame.listInset or frame
    self:EnsureTabBar(frame)
    self:EnsureDetailLore(frame)
    self:EnsureDetailReward(frame)
    LayoutDetailScroll(frame)
    if frame.trackBtn and frame.untrackBtn and frame.exitBtn then
        self:WireControls(frame)
    end
    self:EnsureTrackerEvents()
end

function GQ.Log:SyncCompletedItemBackup()
    GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
    GearQuestForeverDB.obtainedItems = GearQuestForeverDB.obtainedItems or {}
    local settings = GearQuestForeverDB.settings
    local backup = settings.completedItemBackup or {}
    local wipedAt = settings.completedWipeAt or 0

    for itemId, when in pairs(backup) do
        if (when or 0) > wipedAt and not GearQuestForeverDB.obtainedItems[itemId]
            and not (GearQuestForeverDB.dismissedItems and GearQuestForeverDB.dismissedItems[itemId]) then
            GearQuestForeverDB.obtainedItems[itemId] = when
        end
    end

    for itemId, when in pairs(GearQuestForeverDB.obtainedItems) do
        if (when or 0) > wipedAt then
            local prev = backup[itemId]
            if not prev or prev < when then
                backup[itemId] = when
            end
        end
    end

    settings.completedItemBackup = backup
end

function GQ.Log:RestoreLostCompletedProgress()
    -- This character's completed hunts were cleared while settings were kept.
    -- Put the two pieces back once. Other characters are left alone.
    local guid = UnitGUID and UnitGUID("player")
    if guid ~= "Player-4613-00530DE6" then
        local saved = GearQuestForeverDB.settings and GearQuestForeverDB.settings.preview
        guid = saved and saved.loginCharacterKey
    end
    if guid ~= "Player-4613-00530DE6" then
        return
    end

    GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
    if GearQuestForeverDB.settings.restoredLostCompleted then
        return
    end
    GearQuestForeverDB.settings.restoredLostCompleted = true

    GearQuestForeverDB.obtainedItems = GearQuestForeverDB.obtainedItems or {}
    GearQuestForeverDB.crafted = GearQuestForeverDB.crafted or {}
    local lost = {
        ["252495"] = 1790113531,
        ["263412"] = 1790106509,
    }
    for itemId, when in pairs(lost) do
        if not GearQuestForeverDB.obtainedItems[itemId] then
            GearQuestForeverDB.obtainedItems[itemId] = when
        end
    end

    local crafted = {
        [2287] = 1790107045, [5030] = 1790106679, [2319] = 1790113806,
        [253710] = 1790108331, [11227] = 1790109830, [2934] = 1790106984,
        [1499] = 1790107078, [1503] = 1790109472, [858] = 1790106679,
        [276070] = 1790107809, [2313] = 1790114014, [2455] = 1790109493,
        [2589] = 1790106679, [5115] = 1790110140, [2881] = 1790106809,
        [17056] = 1790109771, [5574] = 1790109472, [5023] = 1790106914,
        [248706] = 1790109494, [5025] = 1790109422, [2592] = 1790110202,
        [3301] = 1790109988, [4239] = 1790112772, [252495] = 1790113512,
        [4233] = 1790114076, [3299] = 1790106809, [4246] = 1790112894,
        [2778] = 1790106774, [2318] = 1790106814, [14119] = 1790110285,
        [5065] = 1790110140, [1502] = 1790107045, [248687] = 1790107738,
    }
    for itemId, when in pairs(crafted) do
        if not GearQuestForeverDB.crafted[itemId] then
            GearQuestForeverDB.crafted[itemId] = when
        end
    end
end

function GQ.Log:MigrateObtainedRecords()
    GearQuestForeverDB.obtained = GearQuestForeverDB.obtained or {}
    GearQuestForeverDB.obtainedItems = GearQuestForeverDB.obtainedItems or {}
    GearQuestForeverDB.crafted = GearQuestForeverDB.crafted or {}
    GearQuestForeverDB.dismissedCompleted = GearQuestForeverDB.dismissedCompleted or {}
    GearQuestForeverDB.dismissedItems = GearQuestForeverDB.dismissedItems or {}

    self:RestoreLostCompletedProgress()
    self:SyncCompletedItemBackup()

    for id, record in pairs(GearQuestForeverDB.hunts or {}) do
        if NormalizeHuntStatus(record.status) == "completed" and not GearQuestForeverDB.obtained[id] then
            GearQuestForeverDB.obtained[id] = record.completedAt or record.trackedAt or time()
        end
    end

    for id, obtainedAt in pairs(GearQuestForeverDB.obtained) do
        local entry = GQ.Data:GetEntryById(id)
        if entry and entry.itemId then
            local key = tostring(entry.itemId)
            if not GearQuestForeverDB.obtainedItems[key] then
                GearQuestForeverDB.obtainedItems[key] = obtainedAt
            end
        end
        if entry and entry.sourceType == "profession" and entry.itemId and not GearQuestForeverDB.crafted[entry.itemId] then
            GearQuestForeverDB.crafted[entry.itemId] = obtainedAt
        end
    end
end

function GQ.Log:Init()
    self.obtainToastsEnabled = false
    self:MigrateObtainedRecords()
    self:BeginLoginObtainScan()

    if self.frame then
        return
    end

    self:EnsureItemInfoListener()

    if _G.GearQuestLogFrame then
        self:BindExistingFrame(_G.GearQuestLogFrame)
        return
    end

    local ok, frame = pcall(CreateFrame, "Frame", "GearQuestLogFrame", UIParent, "PortraitFrameTemplate")
    if not ok or not frame then
        frame = CreateFrame("Frame", "GearQuestLogFrame", UIParent)
        if frame.SetBackdrop then
            frame:SetBackdrop({
                bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
                edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
                tile = true,
                tileSize = 32,
                edgeSize = 32,
                insets = { left = 11, right = 12, top = 12, bottom = 11 },
            })
        end
        CreateFrame("Button", nil, frame, "UIPanelCloseButton"):SetPoint("TOPRIGHT", frame, "TOPRIGHT", -6, 1)
    end

    frame:SetSize(FRAME_WIDTH, FRAME_HEIGHT)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    if frame.SetClampedToScreen then
        frame:SetClampedToScreen(true)
    end
    self.frame = frame
    self:ApplyWindowScale()
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self)
        BringLogWindowToFront(self)
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:SetScript("OnShow", function(self)
        BringLogWindowToFront(self)
    end)
    frame:HookScript("OnMouseDown", function(self)
        BringLogWindowToFront(self)
    end)
    WireLogWindowMouseWheel(frame)
    ApplyLogWindowLayer(frame)
    frame:Hide()
    tinsert(UISpecialFrames, frame:GetName())

    SetFrameTitle(frame, GearQuestWindowTitle())
    ApplyModernChrome(frame)
    self.frame = frame
    self:EnsureLogPages(frame)

    frame.listInset = CreateFrame("Frame", nil, frame.logPage)
    frame.listInset:SetSize(LEFT_COLUMN_WIDTH, 200)
    ApplyBlackBackground(frame.listInset)
    ApplyMetalEdge(frame.listInset, 12)

    frame.scroll = CreatePanelScrollFrame("GearQuestLogListScrollFrame", frame.listInset)
    frame.scroll:SetPoint("TOPLEFT", frame.listInset, "TOPLEFT", PANEL_INSET, -PANEL_INSET)
    frame.scroll:SetPoint("BOTTOMRIGHT", frame.listInset, "BOTTOMRIGHT", -PANEL_INSET, PANEL_INSET)

    frame.scrollChild = CreateFrame("Frame", "GearQuestLogListScrollChild", frame.scroll)
    frame.scrollChild:SetWidth(LEFT_COLUMN_WIDTH - (PANEL_INSET * 2) - SCROLLBAR_INSET)
    frame.scrollChild:SetHeight(1)
    frame.scroll:SetScrollChild(frame.scrollChild)
    -- Do not clip this frame. The scrollbar is a child drawn just outside
    -- the scroll rect, and SetClipsChildren hides it. The scroll child is
    -- already clipped by the ScrollFrame.
    frame.scrollChild:EnableMouse(false)

    frame.listGutter = CreateFrame("Frame", nil, frame)
    frame.listGutter:Hide()

    frame.sectionDivider = CreateSectionDivider(frame)
    frame.sectionDivider:Hide()

    frame.detailBg = CreateFrame("Frame", nil, frame.logPage)
    EnableClipping(frame.detailBg)
    ApplyParchmentBackground(frame.detailBg)
    ApplyMetalEdge(frame.detailBg, 12)

    frame.detailScroll = CreatePanelScrollFrame("GearQuestLogDetailScrollFrame", frame)
    LayoutDetailScroll(frame)

    frame.detailChild = CreateFrame("Frame", "GearQuestLogDetailScrollChild", frame.detailScroll)
    frame.detailChild:SetWidth(RIGHT_COLUMN_WIDTH - (PANEL_INSET * 2) - SCROLLBAR_INSET - 8)
    frame.detailScroll:SetScrollChild(frame.detailChild)
    frame.detailChild:EnableMouse(false)

    frame.detailGutter = CreateFrame("Frame", nil, frame)
    frame.detailGutter:Hide()

    ConfigurePanelScrollBar(frame.scroll)
    local listBar = _G[frame.scroll:GetName() .. "ScrollBar"]
    if listBar and listBar.HookScript then
        listBar:HookScript("OnValueChanged", function()
            if GQ.Log and GQ.Log.ClampListRowMouse then
                GQ.Log:ClampListRowMouse()
            end
        end)
    end

    frame.detailTitle = CreateFontStringWithFallback(frame.detailChild, QUEST_DETAIL_TITLE_FONTS)
    frame.detailTitle:SetPoint("TOPLEFT", frame.detailChild, "TOPLEFT", 8, -8)
    frame.detailTitle:SetPoint("RIGHT", frame.detailChild, "RIGHT", -8, 0)
    frame.detailTitle:SetJustifyH("LEFT")
    frame.detailTitle:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    frame.detailTitle:Hide()

    frame.detailRankBox = CreateFrame("Frame", nil, frame.detailChild)
    frame.detailRankBox:SetPoint("TOPLEFT", frame.detailChild, "TOPLEFT", 8, -8)
    frame.detailRankBox:SetFrameLevel((frame.detailChild:GetFrameLevel() or 1) + 2)
    frame.detailRankBox:Hide()
    local rankBg = frame.detailRankBox:CreateTexture(nil, "BACKGROUND")
    rankBg:SetAllPoints()
    rankBg:SetColorTexture(0, 0, 0, 1)
    frame.detailRankBox.bg = rankBg
    frame.detailRankBox.text = CreateFontStringWithFallback(frame.detailRankBox, {
        "GameFontHighlight", "GameFontNormal", "QuestFont",
    })
    frame.detailRankBox.text:SetPoint("LEFT", frame.detailRankBox, "LEFT", 8, 0)
    frame.detailRankBox.text:SetJustifyH("LEFT")
    frame.detailRankBox.text:SetJustifyV("MIDDLE")
    frame.detailRankBox.text:SetTextColor(1, 1, 1)
    frame.detailRankBox.text:SetWordWrap(false)
    frame.detailRankBox:EnableMouse(true)
    frame.detailRankBox:SetScript("OnEnter", function(self)
        self.gqTipShown = true
        GQ.Log:ShowRankBoxTooltip(self)
    end)
    frame.detailRankBox:SetScript("OnLeave", function(self)
        self.gqTipShown = false
        GameTooltip:Hide()
    end)
    -- The parchment sits in a scroll child, which often never sends OnEnter.
    frame.detailRankBox:SetScript("OnUpdate", function(self)
        if not self:IsShown() then
            return
        end
        if self:IsMouseOver() then
            if not self.gqTipShown then
                self.gqTipShown = true
                GQ.Log:ShowRankBoxTooltip(self)
            end
        elseif self.gqTipShown then
            self.gqTipShown = false
            local owner = GameTooltip.GetOwner and GameTooltip:GetOwner()
            if owner == self then
                GameTooltip:Hide()
            end
        end
    end)

    frame.detailLore = CreateFontStringWithFallback(frame.detailChild, QUEST_DETAIL_BODY_FONTS)
    frame.detailLore:SetPoint("TOPLEFT", frame.detailTitle, "BOTTOMLEFT", 0, -8)
    frame.detailLore:SetPoint("RIGHT", frame.detailChild, "RIGHT", -8, 0)
    frame.detailLore:SetJustifyH("LEFT")
    frame.detailLore:SetWordWrap(true)
    frame.detailLore:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
    frame.detailLore:Hide()

    frame.detailHeader = CreateFontStringWithFallback(frame.detailChild, QUEST_DETAIL_HEADER_FONTS)
    frame.detailHeader:SetPoint("TOPLEFT", frame.detailTitle, "BOTTOMLEFT", 0, -16)
    frame.detailHeader:SetText(L["DESCRIPTION"])
    frame.detailHeader:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    frame.detailHeader:Hide()

    frame.detailBody = CreateFontStringWithFallback(frame.detailChild, QUEST_DETAIL_BODY_FONTS)
    frame.detailBody:SetPoint("TOPLEFT", frame.detailHeader, "BOTTOMLEFT", 0, -8)
    frame.detailBody:SetPoint("RIGHT", frame.detailChild, "RIGHT", -8, 0)
    frame.detailBody:SetJustifyH("LEFT")
    frame.detailBody:SetWordWrap(true)
    frame.detailBody:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
    frame.detailBody:Hide()

    frame.detailCoords = CreateFontStringWithFallback(frame.detailChild, QUEST_DETAIL_BODY_FONTS)
    frame.detailCoords:SetPoint("TOPLEFT", frame.detailBody, "BOTTOMLEFT", 0, -16)
    frame.detailCoords:SetJustifyH("LEFT")
    frame.detailCoords:SetWordWrap(true)
    frame.detailCoords:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
    frame.detailCoords:Hide()

    frame.detailCoordsProbe = CreateFontStringWithFallback(frame.detailChild, QUEST_DETAIL_BODY_FONTS)
    frame.detailCoordsProbe:SetWordWrap(false)
    frame.detailCoordsProbe:SetWidth(0)
    frame.detailCoordsProbe:Hide()

    frame.detailCoordsInfo = CreateFrame("Button", nil, frame.detailChild)
    frame.detailCoordsInfo:SetSize(17, 17)
    frame.detailCoordsInfo:Hide()
    local coordInfoShade = frame.detailCoordsInfo:CreateTexture(nil, "BACKGROUND")
    coordInfoShade:SetSize(17, 17)
    coordInfoShade:SetPoint("CENTER", 0, -1)
    coordInfoShade:SetTexture("Interface\\FriendsFrame\\InformationIcon")
    coordInfoShade:SetVertexColor(0.08, 0.05, 0.02, 0.92)
    local coordInfoTex = frame.detailCoordsInfo:CreateTexture(nil, "OVERLAY")
    coordInfoTex:SetSize(13, 13)
    coordInfoTex:SetPoint("CENTER")
    coordInfoTex:SetTexture("Interface\\FriendsFrame\\InformationIcon")
    frame.detailCoordsInfo:SetScript("OnUpdate", function(self)
        if not self:IsShown() then
            return
        end
        if self:IsMouseOver() then
            if not self.gqTipShown then
                self.gqTipShown = true
                GQ.Log:ShowCoordinateTooltip(self)
            end
        elseif self.gqTipShown then
            self.gqTipShown = false
            local owner = GameTooltip.GetOwner and GameTooltip:GetOwner()
            if owner == self then
                GameTooltip:Hide()
            end
        end
    end)

    frame.detailDone = CreateFontStringWithFallback(frame.detailChild, QUEST_DETAIL_BODY_FONTS)
    frame.detailDone:SetJustifyH("LEFT")
    frame.detailDone:SetWordWrap(true)
    frame.detailDone:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
    frame.detailDone:Hide()

    self:EnsureDetailLore(frame)
    self:EnsureDetailReward(frame)

    frame.detailEmpty = CreateFontStringWithFallback(frame.detailChild, QUEST_DETAIL_BODY_FONTS)
    frame.detailEmpty:SetPoint("TOPLEFT", frame.detailChild, "TOPLEFT", 8, -8)
    frame.detailEmpty:SetText(L["Select an upgrade to see how to get it."])
    frame.detailEmpty:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
    frame.detailEmpty:Show()

    frame.trackBtn = CreateFrame("Button", "GearQuestLogTrackButton", frame.detailBg, "UIPanelButtonTemplate")
    frame.trackBtn:SetSize(106, 22)
    frame.trackBtn:SetText(L["Track"])
    GQ:FitButton(frame.trackBtn, 106)

    frame.untrackBtn = CreateFrame("Button", "GearQuestLogUntrackButton", frame, "UIPanelButtonTemplate")
    frame.untrackBtn:SetSize(106, 22)
    frame.untrackBtn:SetText(L["Untrack"])
    GQ:FitButton(frame.untrackBtn, 106)
    frame.untrackBtn:Hide()

    frame.mapBtn = CreateFrame("Button", "GearQuestLogMapButton", frame.detailBg, "UIPanelButtonTemplate")
    frame.mapBtn:SetSize(120, 22)
    frame.mapBtn:SetText(L["Show on map"])
    GQ:FitButton(frame.mapBtn, 120)
    if frame.mapBtn.SetMotionScriptsWhileDisabled then
        frame.mapBtn:SetMotionScriptsWhileDisabled(true)
    end
    frame.mapBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        if self.missingCoords then
            GameTooltip:SetText(L["We are missing exact coordinates for this item."], 1, 1, 1, 1, true)
        else
            GameTooltip:SetText(L["See where you can find this on the world map, and let the guide show directions."], 1, 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    frame.mapBtn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    frame.exitBtn = CreateFrame("Button", "GearQuestLogExitButton", frame, "UIPanelButtonTemplate")
    frame.exitBtn:SetSize(106, 22)
    frame.exitBtn:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -CONTENT_RIGHT_GUTTER, FOOTER_BUTTON_Y)
    frame.exitBtn:SetText(L["Exit"])
    GQ:FitButton(frame.exitBtn, 106)

    self:EnsurePlayStyle(frame)

    self:WireControls(frame)
    self:EnsureTrackerEvents()
    self:EnsureTabBar(frame)

    self.listRows = {}
    self.selectedHuntId = nil
    self.selectedEntry = nil
    self:ClearDetail()
end

function GQ.Log:SetDetailEmpty(empty)
    if not self.frame then
        return
    end

    if empty then
        self.frame.detailEmpty:Show()
        self.frame.detailHeader:Hide()
        self.frame.detailTitle:Hide()
        if self.frame.detailTitleIcon then
            self.frame.detailTitleIcon:Hide()
        end
        if self.frame.detailRankBox then
            self.frame.detailRankBox:Hide()
        end
        if self.frame.detailRankClosed then
            self.frame.detailRankClosed:Hide()
        end
        if self.frame.detailLore then
            self.frame.detailLore:Hide()
        end
        self.frame.detailBody:Hide()
        if self.frame.detailRecipe then
            self.frame.detailRecipe:Hide()
        end
        if self.frame.detailBodyTail then
            self.frame.detailBodyTail:Hide()
        end
        if self.frame.detailMats then
            self.frame.detailMats:Hide()
        end
        if self.frame.detailMatsTail then
            self.frame.detailMatsTail:Hide()
        end
        if self.frame.detailCoords then
            self.frame.detailCoords:Hide()
        end
        if self.frame.detailCurrency then
            self.frame.detailCurrency:Hide()
        end
        if self.frame.detailCurrencyTail then
            self.frame.detailCurrencyTail:Hide()
        end
        if self.frame.detailCoordsInfo then
            self.frame.detailCoordsInfo:Hide()
        end
        if self.frame.detailDone then
            self.frame.detailDone:Hide()
        end
        if self.frame.detailRewardHeader then
            self.frame.detailRewardHeader:Hide()
        end
        if self.frame.detailRewardIcon then
            self.frame.detailRewardIcon:Hide()
        end
    else
        self.frame.detailEmpty:Hide()
        self.frame.detailHeader:Show()
        self.frame.detailTitle:Show()
        self.frame.detailBody:Show()
    end
end

function GQ.Log:ClearDetail()
    if not self.frame then
        return
    end
    self.frame.detailTitle:SetText("")
    if self.frame.detailTitleIcon then
        self.frame.detailTitleIcon:Hide()
    end
    if self.frame.detailRankBox then
        self.frame.detailRankBox:Hide()
    end
    if self.frame.detailRankClosed then
        self.frame.detailRankClosed:SetText("")
        self.frame.detailRankClosed:Hide()
    end
    self.frame.detailBody:SetText("")
    self:LayoutDetailCurrency(nil)
    self:LayoutDetailRecipe(nil)
    if self.frame.detailCoords then
        self.frame.detailCoords:SetText("")
        self.frame.detailCoords:Hide()
    end
    if self.frame.detailCoordsTail then
        self.frame.detailCoordsTail:SetText("")
        self.frame.detailCoordsTail:Hide()
    end
    if self.frame.detailCoordsInfo then
        self.frame.detailCoordsInfo:Hide()
        self.frame.detailCoordsInfo.spots = nil
    end
    if self.frame.detailDone then
        self.frame.detailDone:SetText("")
        self.frame.detailDone:Hide()
    end
    if self.frame.detailLore then
        self.frame.detailLore:SetText("")
        self.frame.detailLore:Hide()
    end
    self:UpdateDetailReward(nil)
    self:SetDetailEmpty(true)
end

function GQ.Log:RankOneEntry(slotName, handKind)
    -- First piece this character can see. A rank stored for the other
    -- faction is already absent, so the list's first row is rank 1.
    -- A weapon filter hides rows. It does not give the next weapon that number.
    if slotName == "MainHand" and self:IsWeaponHandKind(handKind) then
        local weapons = self:UnfilteredWeaponList()
        return weapons and weapons[1] or nil
    end
    local list = self:GetSlotRankList(slotName, handKind)
    return list and list[1] or nil
end

function GQ.Log:PlayerOwnsRankOne(entry)
    if not entry then
        return false
    end
    if self:IsEntryObtained(entry.id) then
        return true
    end
    if not entry.itemId or not GetInventoryItemLink or not GQ.Data or not GQ.Data.GetInventorySlots then
        return false
    end
    local slotName = entry.slot
    local slots = GQ.Data:GetInventorySlots(slotName) or {}
    for i = 1, #slots do
        local link = GetInventoryItemLink("player", slots[i])
        if link and GQ.Data:ItemLinkToId(link) == entry.itemId then
            if not entry.suffix or entry.suffix == "" or GQ.Data:EntrySuffixMatchesLink(entry, link) then
                return true
            end
        end
    end
    return false
end

function GQ.Log:UpdateHuntAdvice(layoutRows, tab)
    self._rankOneOwned = {}
    self._recommendKeys = nil
    if not layoutRows then
        return
    end
    -- Simulation still names a rank #1 this character already has. The
    -- recommendation compares against worn gear, so it stays off.
    local simulating = GQ.IsPreviewEnabled and GQ:IsPreviewEnabled()
    local wantRecommend = not simulating and tab == "active"
        and GQ.Data and GQ.Data.GearScoreTooltipEnabled and GQ.Data:GearScoreTooltipEnabled()
    local picks = {}
    for i = 1, #layoutRows do
        local spec = layoutRows[i]
        if spec.type == "header" and spec.slotName then
            local rankOne = self:RankOneEntry(spec.slotName, spec.handKind)
            if rankOne then
                local key = tostring(spec.slotName) .. ":" .. tostring(spec.handKind)
                local weaponHeader = self:IsWeaponHandKind(spec.handKind)
                local rankOneVisible = true
                if weaponHeader then
                    rankOneVisible = self:WeaponPassesFilter(rankOne)
                end
                if rankOneVisible and self:PlayerOwnsRankOne(rankOne) then
                    self._rankOneOwned[key] = true
                elseif wantRecommend then
                    local dataSlot = spec.slotName == "WeaponPair" and "MainHand" or spec.slotName
                    local shown
                    if weaponHeader then
                        shown = self:WeaponShownInHunt(rankOne)
                    else
                        shown = self:EntryShownOnActiveList(rankOne, dataSlot)
                    end
                    if shown
                        and (not spec.handKind or self:EntryInWeaponHand(rankOne, dataSlot, spec.handKind)) then
                        local delta, filled = nil, false
                        if GQ.Data.GearScoreUpgradeDelta then
                            -- The upgrade is raw score versus what is worn. The weapon
                            -- filter does not shrink that comparison.
                            local deltaHand = weaponHeader and nil or spec.handKind
                            delta, filled = GQ.Data:GearScoreUpgradeDelta(rankOne, spec.slotName, deltaHand)
                        end
                        if delta and delta > 0 then
                            picks[#picks + 1] = { entry = rankOne, delta = delta, order = #picks, filled = filled }
                        end
                    end
                end
            end
        end
    end
    if #picks == 0 then
        return
    end
    local bestFilled
    for i = 1, #picks do
        local pick = picks[i]
        if pick.filled and (not bestFilled or pick.delta > bestFilled) then
            bestFilled = pick.delta
        end
    end
    if bestFilled then
        local kept = {}
        for i = 1, #picks do
            local pick = picks[i]
            if pick.filled or pick.delta > bestFilled then
                kept[#kept + 1] = pick
            end
        end
        picks = kept
    end
    if #picks == 0 then
        return
    end
    table.sort(picks, function(a, b)
        if a.delta ~= b.delta then
            return a.delta > b.delta
        end
        return a.order < b.order
    end)
    local keys = {}
    local limit = #picks
    if limit > 3 then
        limit = 3
    end
    for i = 1, limit do
        local entry = picks[i].entry
        if entry.id then
            keys[entry.id] = true
        end
        keys[tostring(entry.itemId or 0) .. "\0" .. (entry.suffix or "")] = true
    end
    self._recommendKeys = keys
end

function GQ.Log:EntryIsRecommended(entry)
    local keys = self._recommendKeys
    if not entry or not keys then
        return false
    end
    if entry.id and keys[entry.id] then
        return true
    end
    return keys[tostring(entry.itemId or 0) .. "\0" .. (entry.suffix or "")] == true
end

function GQ.Log:EnsureAcquiredLabel(row)
    if row.acquired then
        return row.acquired
    end
    local label = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetJustifyH("LEFT")
    label:SetText(L["- Rank #1 BiS acquired"])
    label:SetTextColor(1, 1, 1)
    label:Hide()
    row.acquired = label
    return label
end

function GQ.Log:EnsureRecommendWidgets(row)
    if row.recommend then
        return
    end
    local info = CreateFrame("Button", nil, row)
    info:SetSize(13, 13)
    info:SetFrameLevel(row:GetFrameLevel() + 6)
    info.icon = info:CreateTexture(nil, "OVERLAY")
    info.icon:SetAllPoints()
    info.icon:SetTexture("Interface\\FriendsFrame\\InformationIcon")
    info:SetScript("OnEnter", function(self)
        HideItemTooltip()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["GearQuest Recommends"], 1, 0.82, 0)
        GameTooltip:AddLine(L["One of the best upgrades for your level. GearQuest marks up to three rank #1 pieces, the ones that improve what you are wearing the most."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    info:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    info:SetScript("OnClick", function() end)
    info:EnableMouseWheel(true)
    info:SetScript("OnMouseWheel", function(_, delta)
        local log = _G.GearQuest and _G.GearQuest.Log
        if log and log.frame and log.frame.scroll then
            ScrollFrameOnMouseWheel(log.frame.scroll, delta)
        end
    end)
    info:Hide()
    row.recommendInfo = info

    local label = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetJustifyH("LEFT")
    label:SetText(L["Recommended"])
    label:SetTextColor(1, 0.82, 0)
    label:Hide()
    row.recommend = label
end

function GQ.Log:HideHuntAdvice(row)
    if row.acquired then
        row.acquired:Hide()
    end
    if row.recommend then
        row.recommend:Hide()
    end
    if row.recommendInfo then
        row.recommendInfo:Hide()
    end
    if row.questClosed then
        local owner = GameTooltip.GetOwner and GameTooltip:GetOwner()
        if owner == row.questClosed then
            GameTooltip:Hide()
        end
        row.questClosed:Hide()
    end
    if row.closedShade then
        row.closedShade:Hide()
    end
end

function GQ.Log:QuestRewardMissed(entry)
    if not entry or not GQ.Data or not GQ.Data.QuestRewardClosed or not GQ.Data:QuestRewardClosed(entry) then
        return false
    end
    if entry.id and self:IsEntryObtained(entry.id) then
        return false
    end
    if PlayerHasObtainedEntryItem(entry) then
        return false
    end
    return true
end

function GQ.Log:QuestClosedTailWidth(entry)
    if not self:QuestRewardMissed(entry) then
        return 0
    end
    return 18
end

function GQ.Log:EnsureQuestClosedShade(row)
    if row.closedShade then
        return
    end
    local shade = row:CreateTexture(nil, "BACKGROUND", nil, 0)
    shade:SetAllPoints()
    shade:SetTexture("Interface\\Buttons\\WHITE8X8")
    shade:SetVertexColor(1, 1, 1, 1)
    local r, g, b, a = 0.72, 0.16, 0.12, 0.55
    local applied = false
    if shade.SetGradient and CreateColor then
        applied = pcall(shade.SetGradient, shade, "HORIZONTAL",
            CreateColor(r, g, b, a),
            CreateColor(r, g, b, 0))
    end
    if not applied and shade.SetGradientAlpha then
        applied = pcall(shade.SetGradientAlpha, shade, "HORIZONTAL", r, g, b, a, r, g, b, 0)
    end
    if not applied then
        shade:SetColorTexture(r, g, b, 0.34)
    end
    shade:Hide()
    row.closedShade = shade
    if row.highlight and row.highlight.SetDrawLayer then
        row.highlight:SetDrawLayer("BACKGROUND", 1)
    end
end

function GQ.Log:PlaceQuestClosedShade(row)
    self:EnsureQuestClosedShade(row)
    row.closedShade:Show()
end

function GQ.Log:EnsureQuestClosed(row)
    if row.questClosed then
        return
    end
    local mark = CreateFrame("Button", nil, row)
    mark:SetSize(14, 14)
    mark:SetFrameLevel(row:GetFrameLevel() + 6)
    if mark.SetPropagateMouseClicks then
        mark:SetPropagateMouseClicks(true)
    else
        mark:SetScript("OnClick", function(self, button)
            local parent = self:GetParent()
            local handler = parent and parent:GetScript("OnClick")
            if handler then
                handler(parent, button)
            end
        end)
    end
    mark.icon = mark:CreateTexture(nil, "OVERLAY")
    mark.icon:SetAllPoints()
    mark.icon:SetTexture("Interface\\RaidFrame\\ReadyCheck-NotReady")
    mark:SetScript("OnEnter", function(self)
        HideItemTooltip()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["No longer obtainable, you completed this quest already!"], 110 / 255, 18 / 255, 18 / 255, 1, true)
        GameTooltip:Show()
    end)
    mark:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    mark:EnableMouseWheel(true)
    mark:SetScript("OnMouseWheel", function(_, delta)
        local log = _G.GearQuest and _G.GearQuest.Log
        if log and log.frame and log.frame.scroll then
            ScrollFrameOnMouseWheel(log.frame.scroll, delta)
        end
    end)
    mark:Hide()
    row.questClosed = mark
end

function GQ.Log:PlaceQuestClosed(row)
    self:EnsureQuestClosed(row)
    local mark = row.questClosed
    local textWidth = row.text:GetStringWidth() or 0
    local nameLeft = row._huntNameLeft or 0
    mark:ClearAllPoints()
    mark:SetPoint("TOPLEFT", row, "TOPLEFT", nameLeft + textWidth + 4, -1)
    mark:Show()
end

function GQ.Log:RecommendTailWidth(row, entry)
    if not self:EntryIsRecommended(entry) then
        return 0
    end
    self:EnsureRecommendWidgets(row)
    local label = row.recommend
    label:SetText(L["Recommended"])
    label:SetJustifyH("LEFT")
    local labelWidth = label:GetStringWidth() or 0
    if labelWidth < 20 then
        labelWidth = 100
    end
    return labelWidth + 13 + 10
end

function GQ.Log:PlaceRecommend(row)
    local label = row.recommend
    local info = row.recommendInfo
    if not label or not info then
        return
    end
    local textWidth = row.text:GetStringWidth() or 0
    local nameLeft = row._huntNameLeft or 0
    local extra = 0
    if row.questClosed and row.questClosed:IsShown() then
        extra = 18
    end
    label:ClearAllPoints()
    label:SetPoint("TOPLEFT", row, "TOPLEFT", nameLeft + textWidth + 6 + extra, -1)
    info:ClearAllPoints()
    info:SetPoint("LEFT", label, "RIGHT", 2, 0)
    label:Show()
    info:Show()
end

function GQ.Log:RankMarkWidth()
    if self._rankMarkWidth then
        return self._rankMarkWidth
    end
    local probe = self._rankProbe
    if not probe then
        probe = UIParent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        probe:SetWordWrap(false)
        probe:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 0, -40)
        probe:Hide()
        self._rankProbe = probe
    end
    probe:Show()
    probe:SetWidth(0)
    probe:SetText("#99")
    local width = probe:GetStringWidth() or 0
    if width < 8 then
        probe:SetWidth(64)
        width = probe:GetStringWidth() or 0
    end
    probe:Hide()
    probe:SetText("")
    width = math.ceil(width + 1)
    if width < 24 then
        width = 24
    end
    self._rankMarkWidth = width
    return width
end

function GQ.Log:PlaceHuntSourceMark(row, entry)
    local mark = row and row.sourceMark
    row._huntRightPad = nil
    if not mark then
        return
    end
    if not entry then
        mark:Hide()
        return
    end
    local kind = self:SourceMarkKind(entry)
    mark.kind = kind
    mark.sourceLabel = self:SourceMarkLabel(entry)
    if mark.icon and GQ.Pins and GQ.Pins.ApplyIcon then
        GQ.Pins:ApplyIcon(mark.icon, kind)
    end
    mark:SetAlpha(0.7)
    mark:Show()
    -- 4px from the edge, the 14px mark, and 4px before the words.
    row._huntRightPad = 22
end

function GQ.Log:PlaceHuntItemIcon(row, itemId, left)
    local icon = row and row.itemIcon
    left = left or LIST_ROW_ITEM_LEFT
    if not icon then
        return left
    end
    local iconSize = self.HUNT_ICON_SIZE or 28
    local gap = 4
    icon:ClearAllPoints()
    icon:SetSize(iconSize, iconSize)
    icon:SetPoint("LEFT", row, "LEFT", left, 0)
    icon:SetVertexColor(1, 1, 1)
    local texture = SafeGetItemIcon(itemId)
    if texture then
        icon:SetTexture(texture)
    else
        icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    end
    icon:Show()
    return left + iconSize + gap
end

function GQ.Log:HuntListRank(entry, slotName, handKind)
    if not entry then
        return nil
    end
    -- Only Guide Gear keeps page order. The number is this faction's place
    -- in that order. The other faction's page piece is not on the list, so
    -- it does not hold a rank.
    local dataSlot = slotName == "WeaponPair" and "MainHand" or slotName
    if dataSlot == "MainHand" and self:IsWeaponHandKind(handKind) then
        return self:WeaponTrueRank(entry)
    end
    local list = self:GetSlotRankList(dataSlot or slotName, handKind)
    local suffix = entry.suffix or ""
    for i = 1, list and #list or 0 do
        local row = list[i]
        if row == entry or row.id == entry.id
            or (row.itemId == entry.itemId and (row.suffix or "") == suffix) then
            return i
        end
    end
    local display = self:HuntDisplayRank(entry)
    if type(display) == "number" and display >= 1 then
        return display
    end
    if type(entry.curatedRank) == "number" and entry.curatedRank >= 1 then
        return entry.curatedRank
    end
    return nil
end

function GQ.Log:SetHuntNameLine(row, nameLeft, name, r, g, b, reserveRight)
    row._huntNameLeft = nameLeft
    row.text:ClearAllPoints()
    row.text:SetPoint("TOPLEFT", row, "TOPLEFT", nameLeft, -1)
    row.text:SetPoint("TOPRIGHT", row, "TOPRIGHT", -(row._huntRightPad or LIST_ROW_RIGHT_PAD), -1)
    row.text:SetJustifyH("LEFT")
    row.text:SetJustifyV("MIDDLE")
    row.text:SetWordWrap(false)
    local maxWidth = GetListRowTextMaxWidth(row, nameLeft) - (reserveRight or 0)
    if maxWidth < 20 then
        maxWidth = 20
    end
    TruncateFontStringToWidth(row.text, name, maxWidth)
    row.text:SetTextColor(r, g, b)
end

function GQ.Log:PlaceHuntName(row, nameLeft, name, entry, r, g, b)
    local closed = self:QuestClosedTailWidth(entry)
    if closed > 0 then
        r, g, b = 110 / 255, 18 / 255, 18 / 255
    end
    local tail = self:RecommendTailWidth(row, entry) + closed
    self:SetHuntNameLine(row, nameLeft, name, r, g, b, 0)
    if tail > 0 then
        local rowWidth = row:GetWidth()
        if not rowWidth or rowWidth <= 0 then
            rowWidth = LEFT_COLUMN_WIDTH - (PANEL_INSET * 2)
        end
        local textWidth = row.text:GetStringWidth() or 0
        if nameLeft + textWidth + tail + (row._huntRightPad or LIST_ROW_RIGHT_PAD) > rowWidth then
            self:SetHuntNameLine(row, nameLeft, name, r, g, b, tail)
        end
    end
    if closed > 0 then
        self:PlaceQuestClosedShade(row)
        self:PlaceQuestClosed(row)
    end
    if tail > closed then
        self:PlaceRecommend(row)
    end
end

function GQ.Log:PlaceHuntNotes(row, nameLeft, entry, status, showNewLabel)
    local meta = row.meta
    if not meta then
        return
    end
    local notes = {}
    local viewedLevel = GQ.GetEffectiveLevel and GQ:GetEffectiveLevel() or 1
    if showNewLabel and entry and GQ.Data:IsEntryNewForPlayer(entry) then
        notes[#notes + 1] = L["|cffFFD200New at this level|r"]
    elseif entry and GQ.Data.EntryListSinceLevel then
        local since = GQ.Data:EntryListSinceLevel(entry)
        if since and since < viewedLevel then
            notes[#notes + 1] = "|cffd0d0d0" .. string.format(L["Since level %s"], since) .. "|r"
        end
    end
    if entry and entry.setPiece then
        notes[#notes + 1] = L["|cff88ccff(Set piece)|r"]
    end
    if self:EntryIsPvp(entry) then
        notes[#notes + 1] = L["|cff88ccff(PvP)|r"]
    end
    if entry and entry.origin == "guide" then
        notes[#notes + 1] = L["|cff88ccff(Guide)|r"]
    end
    if status == "tracked" then
        notes[#notes + 1] = L["|cff00ff00(Tracked)|r"]
    end
    meta:SetFontObject("GameFontHighlightSmall")
    meta:SetJustifyH("LEFT")
    meta:SetJustifyV("MIDDLE")
    meta:SetWordWrap(false)
    meta:SetText(table.concat(notes, "  "))
    if self:QuestRewardMissed(entry) then
        meta:SetText((meta:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
        meta:SetTextColor(110 / 255, 18 / 255, 18 / 255)
    else
        meta:SetTextColor(1, 1, 1)
    end
    local nameH = row.text:GetStringHeight() or 12
    local noteH = meta:GetStringHeight() or 10
    if nameH < 8 then
        nameH = 12
    end
    if noteH < 8 then
        noteH = 10
    end
    local rowH = row:GetHeight() or 32
    local tightTop = 1 + nameH - 2
    local lowTop = rowH - 1 - noteH
    local midTop = math.floor((tightTop + lowTop) / 2 + 0.5)
    meta:ClearAllPoints()
    meta:SetPoint("TOPLEFT", row, "TOPLEFT", nameLeft, -midTop)
    meta:SetPoint("TOPRIGHT", row, "TOPRIGHT", -(row._huntRightPad or LIST_ROW_RIGHT_PAD), -midTop)
    meta:Show()
end

function GQ.Log:ConfigureRow(row, yOffset, rowType, slotName, entry, label, handKind)
    row:Show()
    local scrollChild = self.frame.scrollChild
    local scroll = self.frame.scroll
    AnchorListRow(row, scrollChild, scroll, yOffset)
    local rowHeight = ROW_HEIGHT
    if rowType == "item" then
        rowHeight = self.ITEM_ROW_HEIGHT or (ROW_HEIGHT * 2)
    end
    row:SetHeight(rowHeight)
    row._listTop = yOffset
    row._listHeight = rowHeight
    row.rowType = rowType
    row.slotName = slotName
    row.handKind = handKind
    row.entry = entry
    row.huntId = entry and entry.id or nil
    if row.info then
        row.info:Hide()
    end
    self:HideHuntAdvice(row)
    if row.meta then
        row.meta:Hide()
        row.meta:SetText("")
    end
    if row.itemIcon then
        row.itemIcon:Hide()
        row.itemIcon:SetTexture(nil)
    end
    if row.rankMark then
        row.rankMark:Hide()
        row.rankMark:SetText("")
    end
    if row.weaponArrow then
        row.weaponArrow:Hide()
    end
    row._huntRightPad = nil
    if row.sourceMark then
        row.sourceMark:Hide()
    end
    if row.trackCheck then
        row.trackCheck:Hide()
        row.trackCheck.huntId = nil
    end

    if rowType == "header" then
        row.icon:Show()
        row.icon:SetSize(16, 16)
        local collapsed = self:IsSlotCollapsed(slotName)
        row.icon:SetTexture(collapsed and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
        row.text:ClearAllPoints()
        row.text:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
        row.text:SetPoint("RIGHT", row, "RIGHT", -24, 0)
        local header = label and L[label] or GQ.Data:SlotHeaderLabel(slotName)
        if label == "Weapons" and self:WeaponFilterNarrowed() then
            header = L["Weapons"] .. "*"
        elseif slotName == "Ranged" and self:HunterRangedFilter() and self:RangedFilterNarrowed() then
            header = header .. "*"
        end
        local rankCount = self.CachedRankListCount and self:CachedRankListCount(slotName, handKind)
        local filteredCount = rankCount and self.FilteredRankCount and self:FilteredRankCount(slotName, handKind)
        if rankCount and filteredCount and filteredCount < rankCount then
            header = header .. " (" .. filteredCount .. "/" .. rankCount .. ")"
        elseif rankCount then
            header = header .. " (" .. rankCount .. ")"
        end
        row.text:SetText(header)
        row.text:SetTextColor(1, 0.82, 0)
        if row.info then
            local titleWidth = row.text:GetStringWidth() or 0
            if titleWidth < 8 then
                titleWidth = 8 * #(row.text:GetText() or "")
            end
            local infoAnchor = row.text
            local infoPoint = "LEFT"
            local infoX = titleWidth + 4
            if row.weaponArrow and (label == "Weapons" or (slotName == "Ranged" and self:HunterRangedFilter())) then
                row.weaponArrow:ClearAllPoints()
                row.weaponArrow:SetPoint("LEFT", row.text, "LEFT", titleWidth + 2, 0)
                row.weaponArrow:Show()
                infoAnchor = row.weaponArrow
                infoPoint = "RIGHT"
                infoX = 2
            end
            row.info:ClearAllPoints()
            row.info:SetPoint("LEFT", infoAnchor, infoPoint, infoX, 0)
            row.info:Show()
            local owned = self._rankOneOwned
            local key = tostring(slotName) .. ":" .. tostring(handKind)
            if owned and owned[key] then
                local acquired = self:EnsureAcquiredLabel(row)
                acquired:SetTextColor(1, 1, 1)
                acquired:ClearAllPoints()
                acquired:SetPoint("LEFT", row.info, "RIGHT", 4, 0)
                acquired:Show()
            end
        end
        row.highlight:Hide()
        row:SetScript("OnClick", function(self)
            HideItemTooltip()
            local log = _G.GearQuest and _G.GearQuest.Log
            if log then
                log:ToggleSlotCollapsed(slotName)
                if log.GamepadFollowClick then
                    log:GamepadFollowClick(self)
                end
            end
        end)
    elseif rowType == "empty" then
        row.icon:Hide()
        row.icon:SetTexture(nil)
        row.text:ClearAllPoints()
        row.text:SetPoint("LEFT", row, "LEFT", 20, 0)
        row.text:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        local listTab = self:GetListTab()
        if listTab == "completed" then
            row.text:SetText(L["No completed hunts in this slot."])
        elseif listTab == "removed" then
            row.text:SetText(L["No removed hunts in this slot."])
        elseif listTab == "tracked" then
            row.text:SetText(L["No tracked hunts in this slot."])
        else
            row.text:SetText(L["No upgrades for your level yet."])
        end
        row.text:SetTextColor(0.6, 0.6, 0.6)
        row.highlight:Hide()
        row:SetScript("OnClick", nil)
    elseif rowType == "empty_all" then
        row.icon:Hide()
        row.icon:SetTexture(nil)
        row.text:ClearAllPoints()
        row.text:SetPoint("LEFT", row, "LEFT", 8, 0)
        row.text:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        if self:GetListTab() == "removed" then
            row.text:SetText(L["No removed hunts."])
        elseif self:GetListTab() == "tracked" then
            row.text:SetText(L["No tracked hunts."])
        else
            row.text:SetText(L["No completed hunts yet."])
        end
        row.text:SetTextColor(0.6, 0.6, 0.6)
        row.highlight:Hide()
        row:SetScript("OnClick", nil)
    elseif rowType == "subheader" then
        row.icon:Hide()
        row.icon:SetTexture(nil)
        row.text:ClearAllPoints()
        row.text:SetPoint("LEFT", row, "LEFT", 20, 0)
        row.text:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row.text:SetText(label or "")
        row.text:SetTextColor(0.85, 0.75, 0.45)
        row.highlight:Hide()
        row:SetScript("OnClick", nil)
    else
        local name = tostring((GQ.Data.ShownEntryName and GQ.Data:ShownEntryName(entry))
            or GQ.Data:GetEntryDisplayName(entry) or ("Item " .. tostring(entry.itemId)))
        PrimeListEntryItemInfo(entry)
        local r, g, b = GetListItemQualityColor(entry.itemId)
        local status = GetHuntStatus(entry.id)
        local listTab = self:GetListTab()
        local isObtained = entry.id and self:IsEntryObtained(entry.id)

        row.icon:Hide()
        row.icon:SetTexture(nil)
        local trackShift = 0
        if listTab == "tracked" and entry.id and row.trackCheck then
            row.trackCheck.huntId = entry.id
            row.trackCheck:SetChecked(true)
            row.trackCheck:ClearAllPoints()
            row.trackCheck:SetPoint("LEFT", row, "LEFT", 0, 0)
            row.trackCheck:Show()
            trackShift = 22
        end
        local iconLeft = LIST_ROW_ITEM_LEFT + trackShift
        local rank = self:HuntListRank(entry, slotName, handKind)
        if row.rankMark and type(rank) == "number" and rank >= 1 then
            local markWidth = self:RankMarkWidth()
            row.rankMark:ClearAllPoints()
            row.rankMark:SetPoint("LEFT", row, "LEFT", 4 + trackShift, 0)
            row.rankMark:SetWidth(markWidth)
            row.rankMark:SetText("#" .. rank)
            if self:QuestRewardMissed(entry) then
                row.rankMark:SetTextColor(110 / 255, 18 / 255, 18 / 255)
            else
                row.rankMark:SetTextColor(0.55, 0.55, 0.55)
            end
            row.rankMark:Show()
            local markRight = 4 + trackShift + markWidth + 1
            if markRight > iconLeft then
                iconLeft = markRight
            end
        end
        local nameLeft = self:PlaceHuntItemIcon(row, entry.itemId, iconLeft)
        local showNewLabel = listTab == "active" and not isObtained and status ~= "completed"
        self:PlaceHuntSourceMark(row, entry)
        self:PlaceHuntName(row, nameLeft, name, entry, r, g, b)
        self:PlaceHuntNotes(row, nameLeft, entry, status, showNewLabel)

        UpdateListRowHighlight(row)
        row:SetScript("OnClick", function(self, button)
            local log = _G.GearQuest and _G.GearQuest.Log
            if button == "RightButton" then
                HideItemTooltip()
                if log and log.ShowHuntRowMenu then
                    log:ShowHuntRowMenu(entry)
                end
                return
            end
            OnListRowItemClick(entry)
            if log and log.GamepadFollowClick then
                log:GamepadFollowClick(self)
            end
        end)
    end
end

function GQ.Log:ScrollListToRow(layoutIndex)
    if not layoutIndex or not self.frame or not self.frame.scroll then
        return
    end

    local scroll = self.frame.scroll
    local scrollChild = self.frame.scrollChild
    if not scrollChild then
        return
    end

    local visibleHeight = scroll:GetHeight() or 200
    local contentHeight = scrollChild:GetHeight() or 0
    local maxScroll = math.max(0, contentHeight - visibleHeight)
    if maxScroll <= 0 then
        scroll:SetVerticalScroll(0)
        return
    end

    local row = self.listRows and self.listRows[layoutIndex]
    local rowTop = row and row._listTop or ((layoutIndex - 1) * ROW_HEIGHT)
    local rowHeight = row and row._listHeight or ROW_HEIGHT
    local target = rowTop - math.floor((visibleHeight - rowHeight) / 2)
    target = math.max(0, math.min(target, maxScroll))
    scroll:SetVerticalScroll(target)

    local scrollBar = _G[scroll:GetName() .. "ScrollBar"]
    if scrollBar then
        scrollBar:SetValue(target)
    end
end

function GQ.Log:ProfessionSkillLine(profession, skill)
    if not profession or not skill then
        return nil
    end
    local yours = ""
    local ranks, scanned = self:ReadProfessionRanks()
    local have = ranks and ranks[profession]
    local shown = L[profession] or profession
    if have and have > 0 then
        local color = have >= skill and "|cff0c4a1c" or "|cff6e1212"
        yours = string.format(L[" %sYour %s is %d.|r"], color, shown, have)
    elseif scanned then
        yours = string.format(L[" |cff6e1212You don't have %s.|r"], shown)
    end
    return string.format(L["Requires %s (%d) to craft.%s"], shown, skill, yours)
end

GQ.Log.REP_STANDING_WORDS = {
    Neutral = true, Friendly = true, Honored = true, Revered = true, Exalted = true,
}
GQ.Log.BARE_SOURCE_INTROS = { ["Quest reward."] = true, ["Bought from a vendor."] = true }

-- The stored how-to text repeats lines the parchment or the item tooltip
-- already shows: the Source line, the reputation line, and the set bonuses.
function GQ.Log:CleanDetailIntro(entry, intro)
    if type(intro) ~= "string" or intro == "" then
        return intro
    end
    intro = intro:gsub("%s*Pick it over the other reward choices%.", "")
    intro = intro:gsub("%s*Indexed from Wowhead Forever%.", "")
    intro = intro:gsub("%s*Source not listed yet%.", "")
    if entry and type(entry.reqRep) == "table" and #entry.reqRep > 0 then
        intro = intro:gsub("%s*Requires ([^.]-) %- (%a+)%.", function(_, standing)
            if self.REP_STANDING_WORDS[standing] then
                return ""
            end
        end)
    end
    if intro:find("Set piece of ", 1, true) then
        intro = intro:gsub("%s*%(%d%) [^.]*%.", "")
        intro = intro:gsub("%s*Twice as much mana in Haunted and Wasteland%.", "")
        intro = intro:gsub("%s*A druid in all five turns into a serpent%.[^.]*%.", "")
    end
    intro = intro:gsub("  +", " ")
    intro = intro:gsub("%s+$", ""):gsub("^%s+", "")
    if self.BARE_SOURCE_INTROS[intro] then
        return ""
    end
    return intro
end

function GQ.Log:BuildDetailLines(entry)
    if entry and entry.sourceType == "profession" and GQ.Data and GQ.Data.EnrichProfessionEntry then
        GQ.Data:EnrichProfessionEntry(entry)
    end

    local intro
    local vendorLine
    local recipe = entry and entry.itemId and GQ.CraftRecipes and GQ.CraftRecipes[entry.itemId]
    if entry and entry.sourceType == "profession" and GQ.Data and GQ.Data.GetProfessionInstructions then
        intro = GQ.Data:GetProfessionInstructions(entry, recipe and true) or ""
    else
        vendorLine = GQ.Data and GQ.Data.VendorBoughtLine and GQ.Data:VendorBoughtLine(entry)
        if vendorLine and vendorLine ~= "" then
            intro = vendorLine
        else
            intro = (GQ.Data and GQ.Data.GetEntryInstructions and GQ.Data:GetEntryInstructions(entry))
                or (entry and entry.instructions)
        end
    end
    local patternProf, patternSkill = nil, nil
    if entry and GQ.Data and GQ.Data.PatternDropCraft then
        patternProf, patternSkill = GQ.Data:PatternDropCraft(entry)
    end
    if patternProf and intro and intro ~= ""
        and not intro:find("pattern drops", 1, true)
        and not intro:find("pattern is dropped", 1, true) then
        if intro:sub(1, 11) == "Drops from " then
            intro = "The " .. patternProf .. " pattern drops from " .. intro:sub(12)
        elseif intro:sub(1, 11) == "Dropped by " then
            intro = "The " .. patternProf .. " pattern is dropped by " .. intro:sub(12)
        else
            intro = "The " .. patternProf .. " pattern is the drop. " .. intro
        end
    end
    if intro and intro ~= "" then
        intro = intro:gsub(" ?Provided item:%.", "")
        intro = self:CleanDetailIntro(entry, intro)
    end
    local lines = {}
    if intro and intro ~= "" then
        lines[1] = intro
    end

    local audit = GQ.Data and GQ.Data.GetForeverAudit and GQ.Data:GetForeverAudit(entry.itemId)
    if audit and audit.status == "missing" then
        table.insert(lines, L["\nNot found on Wowhead Forever - it may not exist in this game."])
    elseif GQ.Data and GQ.Data.NeedsDatamineNotice and GQ.Data:NeedsDatamineNotice(entry) then
        table.insert(lines, L["\nHas not been datamined yet"])
    end

    if entry.itemId and GQ.Data and GQ.Data.IsClientItemMissing and GQ.Data:IsClientItemMissing(entry.itemId) then
        table.insert(lines, L["\nWowhead Forever lists this item. This game client does not have it yet."])
    end
    if entry.itemId and GQ.Data and GQ.Data.unconfirmed and GQ.Data.unconfirmed[entry.itemId] then
        table.insert(lines, L["\nWowhead Forever marks this item as unconfirmed. It may not be in WoW: Forever yet."])
    end

    local suffixHint = GQ.Data:GetSuffixHint(entry)
    if suffixHint then
        table.insert(lines, L["\nRandom enchant: "] .. suffixHint)
    end

    if entry.proc then
        local proc = entry.proc
        if string.find(string.lower(proc), "decreases your chance", 1, true) then
            table.insert(lines, L["\nDrawback: "] .. GQ.TL(proc))
        else
            table.insert(lines, L["\nWhy it's good: "] .. GQ.TL(proc))
        end
    end

    if entry.origin == "guide" then
        table.insert(lines, L["\nRanked from the Wowhead Forever Best in Slot list."])
    end

    local how = string.lower(lines[1] or "")

    local function alreadySays(needle)
        return needle and needle ~= "" and how:find(string.lower(needle), 1, true)
    end

    if GQ.Equip and GQ.Equip.IsBindOnEquip and GQ.Equip:IsBindOnEquip(entry.itemId)
        and GQ.Orders and GQ.Orders.ShownItemPrice then
        local price = GQ.Orders:ShownItemPrice(entry.itemId)
        if price then
            lines.auctionCopper = price
        end
    end

    local zoneName = entry.zone
    if (entry.sourceType == "world_drop" or entry.sourceType == "vendor")
        and entry.itemId and GQ.Data and GQ.Data.NearestCoordinateSpot then
        local spot = GQ.Data:NearestCoordinateSpot(entry.itemId)
        if spot and spot.map and spot.map ~= "" then
            zoneName = spot.map
        end
    end
    if zoneName and not alreadySays(zoneName) then
        local instructions = entry.instructions or ""
        local genericDrop = entry.sourceType == "world_drop"
            and (not entry.npc or entry.npc == "")
            and instructions:sub(1, 10) == "World drop"
            and zoneName == entry.zone
        local hideCatalogZone = false
        if genericDrop then
            local faction = GQ.GetEffectiveFaction and GQ:GetEffectiveFaction()
            local deny = faction and GQ.Data.FACTION_ZONE_DENY and GQ.Data.FACTION_ZONE_DENY[faction]
            if deny and deny[entry.zone] then
                hideCatalogZone = true
            end
        end
        if not hideCatalogZone then
            table.insert(lines, L["\nZone: "] .. GQ.TN("zone", zoneName))
        end
    end
    if entry.questName and not alreadySays(entry.questName) then
        local questTitle = GQ.Data and GQ.Data.RewardQuestTitle and GQ.Data:RewardQuestTitle(entry)
        if not questTitle then
            questTitle = GQ.TN and GQ.TN("quest", entry.questName) or entry.questName
        end
        table.insert(lines, L["Quest: "] .. questTitle)
    end
    if entry.npc and not vendorLine and not alreadySays(entry.npc) then
        table.insert(lines, L["NPC: "] .. GQ.TN("npc", entry.npc))
    end

    -- The tooltip stays the Wowhead tip. How an imbued weapon is made lives
    -- here in the description, since Wowhead does not say it.
    local imbue = GQ.Data and GQ.Data.ImbueInfo and GQ.Data:ImbueInfo(entry.itemId)
    local combine = imbue and GQ.Data:ImbueCombineLine(imbue)
    if combine then
        table.insert(lines, "\n" .. combine)
    end

    local craftProf, craftSkill = patternProf, patternSkill
    if entry and entry.sourceType == "profession" and GQ.Data.ProfessionCraftRequirement then
        craftProf, craftSkill = GQ.Data:ProfessionCraftRequirement(entry)
    elseif not craftProf and entry and entry.profession and entry.itemId and GQ.CraftSkills then
        -- A quest can award the pattern. The row still names the profession,
        -- and the recipe skill stays on the line before Source.
        local known = GQ.CraftSkills[entry.itemId]
        if known and known.skill and known.skill > 0 then
            craftProf = known.profession or entry.profession
            craftSkill = known.skill
        end
    end
    if craftProf and entry and entry.sourceType ~= "profession" and not patternProf and not recipe
        and GQ.Data.ProfessionMaterialsLine then
        local materials = GQ.Data:ProfessionMaterialsLine(entry)
        if materials and materials ~= "" then
            table.insert(lines, "\n" .. materials)
        end
    end
    if recipe then
        lines.recipeAt = #lines + 1
    end
    local skillLine = self:ProfessionSkillLine(craftProf, craftSkill)
    if skillLine then
        table.insert(lines, "\n" .. skillLine)
        local cost = GQ.Orders and GQ.Orders.ShownCraftCost and GQ.Orders:ShownCraftCost(entry.itemId)
        if cost then
            lines.matsAt = #lines + 1
            lines.matsCost = cost
        end
    end

    local src = GQ.NormalizeSourceType and GQ:NormalizeSourceType(entry.sourceType or "") or (entry.sourceType or "")
    if src == "quest_reward" and GQ.Data and GQ.Data.QuestChainSteps then
        local chainSteps = GQ.Data:QuestChainSteps(entry)
        if chainSteps then
            table.insert(lines, L["\nPart of a quest chain."])
            local useFlag = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
            local completedMap
            if not useFlag and GetQuestsCompleted then
                local ok, map = pcall(GetQuestsCompleted)
                if ok and type(map) == "table" then
                    completedMap = map
                end
            end
            for i = 1, #chainSteps do
                local step = chainSteps[i]
                local questId = step and tonumber(step[1])
                local questName = step and step[2]
                if type(questName) == "string" and questName ~= "" then
                    if GQ.Data and GQ.Data.QuestStepTitle then
                        questName = GQ.Data:QuestStepTitle(questId, questName)
                    elseif GQ.TN then
                        questName = GQ.TN("quest", questName)
                    end
                    local known, done = false, false
                    if useFlag and questId then
                        local ok, flagged = pcall(C_QuestLog.IsQuestFlaggedCompleted, questId)
                        if ok then
                            known = true
                            done = flagged and true or false
                        end
                    elseif completedMap and questId then
                        known = true
                        done = completedMap[questId] and true or false
                    end
                    if known and done then
                        table.insert(lines, questName .. L[" - |cff0c4a1ccompleted|r"])
                    elseif known then
                        table.insert(lines, questName .. L[" - not completed yet"])
                    else
                        table.insert(lines, questName)
                    end
                end
            end
            for i = 1, #chainSteps do
                local stepName = chainSteps[i] and chainSteps[i][2]
                if stepName == "Winter Frontier Fishery" then
                    table.insert(lines, L["Requires Fishing. Apprentice is enough, and the squid can be bought."])
                    break
                end
            end
        elseif GQ.Data.QuestChainLines then
            local chainLead, chainCount = GQ.Data:QuestChainLines(entry)
            if chainLead then
                table.insert(lines, chainLead)
            end
            if chainCount then
                table.insert(lines, "\n" .. chainCount)
            end
        end
    end

    if entry.reqRep then
        for i = 1, #entry.reqRep do
            local row = entry.reqRep[i]
            local faction = row[1] or row.faction
            local standing = row[2] or row.standing
            if faction and standing and self:ReputationRowApplies(entry.reqRep, faction) then
                table.insert(lines, self:ReputationRequirementLine(faction, standing))
            end
        end
    end

    local weaponSkill = GQ.Data and GQ.Data.WeaponSkillLine and GQ.Data:WeaponSkillLine(entry)
    if weaponSkill then
        table.insert(lines, "\n" .. weaponSkill)
    end

    if src == "quest_reward" and entry.itemId and GQ.Data and GQ.Data.GetItemFact then
        local fact = GQ.Data:GetItemFact(entry.itemId)
        local pickup = fact and fact.reqLevel
        if type(pickup) == "number" and pickup >= 1 then
            local level = GQ.GetEffectiveLevel and GQ:GetEffectiveLevel() or 1
            local color = level >= pickup and "|cff0c4a1c" or "|cff6e1212"
            table.insert(lines, string.format(
                L["\n%sThis quest can be picked up at level %d.|r"],
                color,
                math.floor(pickup)
            ))
        end
        local recommended = self.QuestRewardRecommendedLevel and self:QuestRewardRecommendedLevel(entry)
        if type(recommended) == "number" and recommended >= 1 then
            local level = GQ.GetEffectiveLevel and GQ:GetEffectiveLevel() or 1
            local color = level >= recommended and "|cff0c4a1c" or "|cff6e1212"
            table.insert(lines, string.format(
                L["\n%sRecommended to pick this quest up at level %d.|r"],
                color,
                math.floor(recommended)
            ))
        end
    end

    if (src == "boss_drop" or src == "raid_trash") and self.AppendDungeonEntryLine then
        self:AppendDungeonEntryLine(lines, entry)
    end

    if src == "vendor" and GQ.Data and GQ.Data.VendorCostLine then
        local costLine, currency = GQ.Data:VendorCostLine(entry)
        if costLine or currency then
            if lines[1] and GQ.Data.StripGenericVendorCost then
                local stripped = GQ.Data:StripGenericVendorCost(lines[1])
                if stripped then
                    lines[1] = stripped
                else
                    table.remove(lines, 1)
                end
            end
            if currency then
                -- The coin is a button under this line, not a texture in the text.
                lines.currencyAt = #lines + 1
                lines.currency = currency
            else
                table.insert(lines, costLine)
            end
        end
    end

    if entry.itemId and GQ.Data and GQ.Data.GetItemFact then
        local fact = GQ.Data:GetItemFact(entry.itemId)
        local pvpRank = fact and fact.pvpRank
        if (type(pvpRank) ~= "string" or pvpRank == "") and src == "vendor" and GQ.Data.PvpRankLabel
            and not (GQ.Data.RarePvpSetBoughtWithHonor and GQ.Data:RarePvpSetBoughtWithHonor(entry.name)) then
            pvpRank = GQ.Data:PvpRankLabel(entry.name)
        end
        if type(pvpRank) == "string" and pvpRank ~= "" then
            table.insert(lines, string.format(L["\nRequires %s."], L[pvpRank]))
        end
    end

    if GQ.Data and GQ.Data.AccessLine then
        local access = GQ.Data:AccessLine(entry)
        if access then
            table.insert(lines, "\n" .. access)
        end
    end

    table.insert(lines, L["\nSource: "] .. GQ:GetSourceLabel(self:SourceIconKind(entry)))

    local record = GetHuntRecord(entry.id)
    local completed = record and NormalizeHuntStatus(record.status) == "completed"
    if not completed and entry.itemId and GQ.Log and GQ.Log.HasObtainedItemId then
        completed = GQ.Log:HasObtainedItemId(entry.itemId) and true or false
    end
    if not completed then
        completed = GetObtainedTimestamp(entry.id) and true or false
    end
    if completed then
        local when = record and record.completedAt
        if type(when) ~= "number" or when <= 0 then
            when = GetObtainedTimestamp(entry.id)
        end
        if (type(when) ~= "number" or when <= 0) and entry.itemId and GQ.Log and GQ.Log.HasObtainedItemId then
            when = GQ.Log:HasObtainedItemId(entry.itemId)
        end
        if (type(when) ~= "number" or when <= 0) and entry.itemId then
            when = GetCraftedTimestamp(entry.itemId)
        end
        local completedText = type(when) == "number" and when > 0 and FormatCompletedDate(when)
        if completedText then
            return lines, L["Completed: "] .. completedText
        end
        return lines, L["Completed"]
    end

    return lines
end

-- A search row waiting on the client's name for this item: paint it again.
function GQ.Log:RefreshLookupRowName(itemId)
    if not itemId or self:GetPageTab() ~= "lookup" then
        return
    end
    local results = self._lookupResults or {}
    for i = 1, #results do
        if results[i].itemId == itemId and not results[i].clientNamed then
            self:PaintLookupRows()
            return
        end
    end
end

function GQ.Log:EnsureItemInfoListener()
    if self.itemInfoListener then
        return
    end

    local frame = CreateFrame("Frame")
    GQ.RegisterEvent(frame, "GET_ITEM_INFO_RECEIVED")
    frame:SetScript("OnEvent", function(_, _, itemId, success)
        local log = _G.GearQuest and _G.GearQuest.Log
        if not log or not log.frame or not log.frame:IsShown() then
            return
        end

        itemId = tonumber(itemId)
        if success == false and itemId and GQ.Data and GQ.Data.NoteClientItemMissing then
            GQ.Data:NoteClientItemMissing(itemId)
        end
        log:RefreshLookupRowName(itemId)
        log:RefreshDetailRecipeName(itemId)
        if success ~= false and itemId and GetInventoryItemLink and log.UpdateGearScoreBar then
            for slot = 1, 19 do
                local worn = GetInventoryItemLink("player", slot)
                local wornId = worn and tonumber(string.match(worn, "item:(%d+)"))
                if wornId == itemId then
                    log:UpdateGearScoreBar()
                    break
                end
            end
        end
        local entry
        if log:GetPageTab() == "lookup" then
            entry = log.lookupEntry
        else
            entry = log.selectedEntry or GQ.Data:GetEntryById(log.selectedHuntId)
        end
        if not entry or not itemId or entry.itemId ~= itemId then
            return
        end

        if success == false then
            log:ApplyEntryDetail(entry)
        end
        log:UpdateDetailReward(entry)
    end)
    self.itemInfoListener = frame
end

function GQ.Log:VisibleSlotRank(entry)
    if not entry or not entry.itemId then
        return nil
    end
    if GQ.Data and GQ.Data.EntryIsDamagingWeapon and GQ.Data:EntryIsDamagingWeapon(entry) then
        return self:WeaponTrueRank(entry)
    end
    local slotName, handKind = self:RankListContext(entry)
    if not slotName then
        return nil
    end
    local list = self:GetSlotRankList(slotName, handKind)
    local suffix = entry.suffix or ""
    for i = 1, #list do
        local row = list[i]
        if row == entry or row.id == entry.id
            or (row.itemId == entry.itemId and (row.suffix or "") == suffix and row.minLevel == entry.minLevel) then
            return i
        end
    end
    return nil
end

GQ.Log.SPEC_PROBE_LOG_FIELDS = {
    "_slotRankBand", "_slotRankCache", "_weaponPool", "_weaponPoolBand",
    "_weaponTrueList", "_weaponTrueBand", "_casterOffBand", "_casterOffHand",
    "_heldOffHand", "_heldOffBand",
}
GQ.Log.SPEC_PROBE_DATA_FIELDS = {
    "_queryCache", "_activeBandCache", "_linkEntryCache",
    "_offPartnerBand", "_offPartnerKind", "_offPartnerEntry",
    "_onePartnerBand", "_onePartnerEntry", "_loadoutBand", "_loadoutBest",
}

-- Runs fn as if this character were in another spec of the same class.
-- Those caches hold one spec at a time, so the active spec's set is put
-- aside and each probed spec keeps its own between hovers.
function GQ.Log:WithSpecProbe(spec, fn)
    local store = self._specProbeStore
    if not store then
        store = {}
        self._specProbeStore = store
    end
    local mine = store[spec]
    if not mine then
        mine = { log = {}, data = {} }
        store[spec] = mine
    end
    local data = GQ.Data
    local logFields, dataFields = self.SPEC_PROBE_LOG_FIELDS, self.SPEC_PROBE_DATA_FIELDS
    local savedLog, savedData = {}, {}
    for i = 1, #logFields do
        local k = logFields[i]
        savedLog[k] = self[k]
        self[k] = mine.log[k]
    end
    for i = 1, #dataFields do
        local k = dataFields[i]
        savedData[k] = data[k]
        data[k] = mine.data[k]
    end
    local savedCtx = GQ._ctx
    GQ._ctx = { spec = spec }
    local ok, result = pcall(fn)
    GQ._ctx = savedCtx
    for i = 1, #logFields do
        local k = logFields[i]
        mine.log[k] = self[k]
        self[k] = savedLog[k]
    end
    for i = 1, #dataFields do
        local k = dataFields[i]
        mine.data[k] = data[k]
        data[k] = savedData[k]
    end
    if ok then
        return result
    end
    return nil
end

function GQ.Log:ItemHasSpecRow(itemId, classFile, spec)
    local rows = GQ.Data:GetEntriesByItemId(itemId)
    for i = 1, #rows do
        local entry = rows[i]
        if (not entry.classes or entry.classes[classFile])
            and entry.specs and entry.specs[spec]
            and type(entry.pipelineScore) == "number" then
            return true
        end
    end
    return false
end

-- The other spec's row of a random green on the band for this level. With a
-- suffix only that roll counts, without one any roll. Called inside
-- WithSpecProbe, so the spec is the probed one.
function GQ.Log:SuffixEntryForSpec(itemId, suffix)
    local data = GQ.Data
    local want = suffix and suffix:lower()
    local pool = {}
    for _, row in ipairs(data:GetEntriesByItemId(itemId)) do
        if type(row.pipelineScore) == "number" and row.suffix
            and (not want or row.suffix:lower() == want)
            and data:EntryMatchesPlayerBand(row) then
            pool[#pool + 1] = row
        end
    end
    local active = data:FilterToActiveBand(pool)
    if active and #active > 0 then
        pool = active
    end
    local best
    for i = 1, #pool do
        local row = pool[i]
        local rankA = best and (best.curatedRank or 99)
        local rankB = row.curatedRank or 99
        if not best or rankB < rankA
            or (rankB == rankA and (row.pipelineScore or 0) > (best.pipelineScore or 0)) then
            best = row
        end
    end
    return best
end

-- "Restoration: Rank #3 for your level" for every other spec of this class
-- that ranks the linked piece at this level, and a grey "not ranked" line for
-- the rest. Nil when no spec of this class ranks the piece at any level. A hunt
-- entry with a suffix is matched on that suffix, not on the link. Each spec
-- ranks its own jackpot roll, so a spec without that roll shows the rank of
-- the roll it does rank, named in the line.
function GQ.Log:CurrentSpecRankLine(link, baseEntry)
    -- Same sentence as the other specs. A rank is already on the score line,
    -- so this is only the grey line that stays when the spec on screen has
    -- no rank. The Tooltips checkbox does not hide it.
    if not GQ.Spec or not GQ.Spec.IsActive or not GQ.Spec:IsActive() then
        return nil
    end
    local data = GQ.Data
    local itemId = (baseEntry and baseEntry.itemId) or (link and data and data.ItemLinkToId and data:ItemLinkToId(link))
    if not itemId or not data or not data.GetEntriesByItemId then
        return nil
    end
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    local spec = GQ.GetEffectiveSpec and GQ:GetEffectiveSpec()
    if not classFile or not spec then
        return nil
    end
    local label
    local anySpec = false
    for _, opt in ipairs(GQ.Spec:GetOptions(classFile) or {}) do
        if self:ItemHasSpecRow(itemId, classFile, opt.id) then
            anySpec = true
        end
        if opt.id == spec then
            label = L[opt.label] or opt.label
        end
    end
    if not anySpec or not label or label == "" then
        return nil
    end
    local level = GQ.GetEffectiveLevel and GQ:GetEffectiveLevel() or 1
    local faction = GQ.GetEffectiveFaction and GQ:GetEffectiveFaction()
    for _, row in ipairs(data:GetEntriesByItemId(itemId)) do
        if type(row.pipelineScore) == "number"
            and (not row.classes or row.classes[classFile])
            and row.specs and row.specs[spec]
            and (not row.factions or not faction or row.factions[faction])
            and level >= (row.minLevel or 1) and level <= (row.maxLevel or level) then
            return nil
        end
    end
    return "|cff9d9d9d" .. string.format(L["%s: Not ranked for your level"], label) .. "|r"
end

function GQ.Log:OtherSpecRankLines(link, baseEntry)
    if not GQ.Spec or not GQ.Spec.IsActive or not GQ.Spec:IsActive() then
        return nil
    end
    local data = GQ.Data
    local itemId = (baseEntry and baseEntry.itemId) or (link and data:ItemLinkToId(link))
    if not itemId or #data:GetEntriesByItemId(itemId) == 0 then
        return nil
    end
    local suffix = baseEntry and baseEntry.suffix
    if suffix == "" then
        suffix = nil
    end
    if not suffix and not link then
        return nil
    end
    local classFile = GQ:GetEffectiveClass()
    local options = classFile and GQ.Spec:GetOptions(classFile)
    if not options then
        return nil
    end
    local band = data:GetActiveBandCacheKey()
    local cache = self._otherSpecRankCache
    if not cache or cache.band ~= band then
        cache = { band = band, lines = {} }
        self._otherSpecRankCache = cache
    end
    local linkKey
    if suffix then
        linkKey = itemId .. ":sfx:" .. suffix:lower()
    else
        local fullName = data:ItemLinkFullName(link)
        linkKey = itemId .. ":" .. (data:SuffixIdFromLink(link) or 0) .. ":" .. (fullName and fullName:lower() or "")
    end
    local hit = cache.lines[linkKey]
    if hit ~= nil then
        return hit or nil
    end
    local current = GQ:GetEffectiveSpec()
    local currentRule = GQ.Spec.GetRuleSpec and GQ.Spec:GetRuleSpec(current) or current
    local level = GQ:GetEffectiveLevel() or 1
    local lines = {}
    local classRanks = self:ItemHasSpecRow(itemId, classFile, current)
        or (currentRule ~= current and self:ItemHasSpecRow(itemId, classFile, currentRule))
    for i = 1, #options do
        local spec = options[i].id
        local label = L[options[i].label] or options[i].label
        local hasRow = spec ~= current and spec ~= currentRule and self:ItemHasSpecRow(itemId, classFile, spec)
        if hasRow then
            classRanks = true
        end
        local rank, rolled
        if hasRow then
            rank = self:WithSpecProbe(spec, function()
                local entry
                if suffix then
                    entry = self:SuffixEntryForSpec(itemId, suffix) or self:SuffixEntryForSpec(itemId, nil)
                else
                    entry = data:EntryForItemLink(link)
                end
                if not entry then
                    return nil
                end
                rolled = entry.suffix
                local visible = self:VisibleSlotRank(entry)
                if visible then
                    return visible
                end
                if level >= (entry.minLevel or 1) and level <= (entry.maxLevel or level) then
                    return entry.curatedRank
                end
                return nil
            end)
        end
        if rank then
            if suffix and rolled and rolled:lower() ~= suffix:lower() then
                lines[#lines + 1] = string.format(L["%s: Rank #%d for your level (%s)"], label, rank, L[rolled] or rolled)
            else
                lines[#lines + 1] = string.format(L["%s: Rank #%d for your level"], label, rank)
            end
        elseif spec ~= current and spec ~= currentRule then
            lines[#lines + 1] = "|cff9d9d9d" .. string.format(L["%s: Not ranked for your level"], label) .. "|r"
        end
    end
    if not classRanks then
        lines = {}
    end
    local result = #lines > 0 and lines or false
    cache.lines[linkKey] = result
    return result or nil
end

-- After the active spec is warm, build the other specs' rank lists one slot
-- at a time with an idle frame between, so the first hover finds them built.
function GQ.Log:WarmOtherSpecRanksAsync()
    local data = GQ.Data
    if self._otherSpecWarmRunning or not (C_Timer and C_Timer.After)
        or not (data and data.OtherSpecRanksEnabled and data:OtherSpecRanksEnabled())
        or not (GQ.Spec and GQ.Spec.IsActive and GQ.Spec:IsActive()) then
        return
    end
    local band = data:GetActiveBandCacheKey()
    if self._otherSpecWarmBand == band then
        return
    end
    local classFile = GQ:GetEffectiveClass()
    local options = classFile and GQ.Spec:GetOptions(classFile)
    if not options then
        return
    end
    local function hasRows(slotName, spec)
        for _, key in ipairs(data:GetCandidateSlotKeys(slotName) or {}) do
            if data:HasCatalogSlotSpec(classFile,key,spec) then
                return true
            end
        end
        return false
    end
    local current = GQ:GetEffectiveSpec()
    local currentRule = GQ.Spec.GetRuleSpec and GQ.Spec:GetRuleSpec(current) or current
    local slots = {}
    for _, slotName in ipairs(data.BASE_SLOTS) do
        slots[#slots + 1] = data:NormalizeSlotName(slotName)
    end
    if data.CLASS_RANGED and data.CLASS_RANGED[classFile] then
        slots[#slots + 1] = "Ranged"
    end
    local jobs = {}
    for i = 1, #options do
        local spec = options[i].id
        if spec ~= current and spec ~= currentRule then
            if hasRows("MainHand", spec) or hasRows("SecondaryHand", spec) then
                jobs[#jobs + 1] = { spec = spec, weapons = true }
            end
            for s = 1, #slots do
                if slots[s] ~= "MainHand" and hasRows(slots[s], spec) then
                    jobs[#jobs + 1] = { spec = spec, slot = slots[s] }
                end
            end
        end
    end
    self._otherSpecWarmRunning = true
    local gen = self._otherSpecWarmGen
    local index = 0
    local idle = false
    local function step()
        if data:GetActiveBandCacheKey() ~= band or self._otherSpecWarmGen ~= gen then
            self._otherSpecWarmRunning = nil
            return
        end
        if idle then
            idle = false
            C_Timer.After(0, step)
            return
        end
        index = index + 1
        local job = jobs[index]
        if not job then
            self._otherSpecWarmRunning = nil
            self._otherSpecWarmBand = band
            return
        end
        self:WithSpecProbe(job.spec, function()
            if job.weapons then
                self:UnfilteredWeaponList()
            else
                self:GetSlotRankList(job.slot, nil)
            end
        end)
        idle = true
        C_Timer.After(0, step)
    end
    C_Timer.After(0, step)
end

function GQ.Log:HuntDisplayRank(entry)
    if not entry then
        return nil
    end
    -- Place on the list this level can see. A curated rank from a band the
    -- character has left is not that place, and it disagrees with the score.
    local visible = self:VisibleSlotRank(entry)
    if visible then
        return visible
    end
    if type(entry.pipelineScore) ~= "number" or not entry.slot then
        return nil
    end
    local slotName = entry.slot
    if GQ.Data and GQ.Data.NormalizeSlotName then
        slotName = GQ.Data:NormalizeSlotName(slotName) or slotName
    end
    local _, handKind = self:RankListContext(entry)
    local list = self:GetSlotRankList(slotName, handKind)
    if not list then
        return nil
    end
    local better = 0
    for i = 1, #list do
        local row = list[i]
        if row.itemId ~= entry.itemId and (row.pipelineScore or 0) > entry.pipelineScore then
            better = better + 1
        end
    end
    return better + 1
end

function GQ.Log:RankListContext(entry)
    local slotName = entry and entry.slot
    if GQ.Data and GQ.Data.NormalizeSlotName then
        slotName = GQ.Data:NormalizeSlotName(slotName) or slotName
    end
    local handKind
    local label
    if entry and GQ.Data and GQ.Data.EntryIsDamagingWeapon and GQ.Data:EntryIsDamagingWeapon(entry) then
        -- One scale for the merged weapon list. The filter does not change it.
        return "MainHand", "both", "Weapons"
    end
    if not label and GQ.Data and GQ.Data.SlotLabel then
        label = GQ.Data:SlotLabel(slotName)
    end
    return slotName, handKind, label or slotName or "slot"
end

function GQ.Log:EntryOnPlainList(entry, slotName)
    if not entry then
        return false
    end
    if self:ShouldHideFromActiveList(entry, slotName) then
        return false
    end
    return true
end

function GQ.Log:PlainWeaponList(slotName, handKind)
    local pool = {}
    for _, row in ipairs(GQ.Data:GetCandidatesForSlot(slotName) or {}) do
        if self:EntryOnPlainList(row, slotName) and self:EntryInWeaponHand(row, slotName, handKind) then
            pool[#pool + 1] = row
        end
    end
    return GQ.Data:TopUniqueEntries(pool, 3)
end

function GQ.Log:PlainListPlace(entry)
    if not entry or not GQ.Data then
        return nil
    end
    if GQ.Data.EntryIsDamagingWeapon and GQ.Data:EntryIsDamagingWeapon(entry) then
        return self:WeaponTrueRank(entry)
    end
    local slotName, handKind = self:RankListContext(entry)
    if not slotName then
        return nil
    end
    local list
    if handKind then
        list = self:PlainWeaponList(slotName, handKind)
    else
        list = self:GetActiveSlotListEntries(slotName, true)
    end
    list = list or {}
    for i = 1, #list do
        local row = list[i]
        if row == entry or row.id == entry.id or (row.itemId == entry.itemId and row.minLevel == entry.minLevel) then
            return i
        end
    end
    return nil
end

function GQ.Log:BestInSlotLine(place, slotLabel)
    if place == 1 then
        return string.format(L["This is the best in slot %s for you."], L[slotLabel])
    end
    local teen = place % 100
    local suffix = L["th"]
    if teen < 11 or teen > 13 then
        local last = place % 10
        if last == 1 then
            suffix = L["st"]
        elseif last == 2 then
            suffix = L["nd"]
        elseif last == 3 then
            suffix = L["rd"]
        end
    end
    return string.format(L["This is the %d%s best in slot %s for you."], place, suffix, L[slotLabel])
end

-- Only Guide Gear keeps the Wowhead page, in page order, when this pool has
-- any page piece. A pool with none keeps the scored list.
function GQ.Log:GuideOrderedEntries(pool)
    if not pool or not self:OnlyGuideGearEnabled() then
        return pool
    end
    local guided = false
    for i = 1, #pool do
        if pool[i].guidePlace then
            guided = true
            break
        end
    end
    if not guided then
        return pool
    end
    local only = {}
    for i = 1, #pool do
        if pool[i].guidePlace then
            only[#only + 1] = pool[i]
        end
    end
    table.sort(only, function(a, b)
        local placeA = a.guidePlace or 99
        local placeB = b.guidePlace or 99
        if placeA ~= placeB then
            return placeA < placeB
        end
        return (a.itemId or 0) < (b.itemId or 0)
    end)
    return only
end

function GQ.Log:RankListSeenKey(entry)
    -- Two rolls of one item share an id. That id is the item, the slot, and
    -- the band. The suffix is not in it, so the (i) list kept the first roll
    -- and dropped the one the character is wearing. The rank then sat between
    -- two rows, and Equipped never appeared.
    if not entry or not entry.id then
        return nil
    end
    if entry.suffix and entry.suffix ~= "" then
        return entry.id .. "\0" .. tostring(entry.suffixId or entry.suffix)
    end
    return entry.id
end

function GQ.Log:GetSlotRankList(slotName, handKind, scoredOnly)
    local dataSlot = slotName == "WeaponPair" and "MainHand" or slotName
    if not dataSlot or not GQ.Data or not GQ.Data.GetClassSlotEntryList then
        return {}
    end
    -- Reused by the (i) list and by every item hover. One build per slot
    -- until level, spec, class, or faction changes.
    local band = GQ.Data:GetActiveBandCacheKey()
    if self._slotRankBand ~= band or not self._slotRankCache then
        self._slotRankBand = band
        self._slotRankCache = {}
    end
    local cacheKey = tostring(slotName) .. ":" .. tostring(handKind)
        .. ((not scoredOnly and self:OnlyGuideGearEnabled()) and ":guide" or "")
    local cached = self._slotRankCache and self._slotRankCache[cacheKey]
    if cached then
        return cached
    end
    -- The stored band for this level, spec, and faction. A simulated hunter
    -- is not limited to what the logged-in character can equip today.
    -- Required level comes from the stored fact. Asking the client for every
    -- item in the slot loads those tooltips and is what dropped FPS on hover.
    local level = GQ:GetEffectiveLevel() or 1
    local pool = {}
    local seen = {}
    local equip = GQ.Equip
    local loadSlots = { dataSlot }
    if handKind == "both" and dataSlot == "MainHand" then
        -- The weapons (i) list is both hands. The index uses that same list.
        loadSlots[2] = "SecondaryHand"
    end
    local function collect()
        for s = 1, #loadSlots do
            local loadSlot = loadSlots[s]
            local slotPool = {}
            for _, key in ipairs(GQ.Data:GetCandidateSlotKeys(loadSlot)) do
                for _, entry in ipairs(GQ.Data:GetClassSlotEntryList(key, true) or {}) do
                    if entry and entry.id
                        and GQ.Data:ShouldShowEntry(entry)
                        and GQ.Data:EntryMatchesPlayerBand(entry)
                        and (not equip or not equip.EntryArmorIsWearable or equip:EntryArmorIsWearable(entry, loadSlot))
                        and not (GQ.Data.DropsTwoHandWeapon and GQ.Data:DropsTwoHandWeapon(entry))
                        and not (GQ.Data.DropsNonDagger and GQ.Data:DropsNonDagger(entry))
                        and (not handKind or self:EntryInWeaponHand(entry, loadSlot, handKind)) then
                        local fact = GQ.Data:GetItemFact(entry.itemId)
                        local req = fact and fact.reqLevel
                        if not (type(req) == "number" and req > 1 and req > level) then
                            slotPool[#slotPool + 1] = entry
                        end
                    end
                end
            end
            slotPool = GQ.Data:FilterToActiveBand(slotPool) or slotPool
            for i = 1, #slotPool do
                local entry = slotPool[i]
                local seenKey = self:RankListSeenKey(entry)
                if seenKey and not seen[seenKey] then
                    seen[seenKey] = true
                    pool[#pool + 1] = entry
                end
            end
        end
    end
    if equip then
        equip:WithoutItemPrime(collect)
    else
        collect()
    end
    pool = GQ.Data:DeduplicateEntriesByItem(pool)
    -- Only Guide Gear, at 60, shows the Wowhead page in page order. The
    -- score rank stays on the row. A slot with no guide piece keeps the
    -- scored list. Below 60 the saved check hides nothing.
    -- The score bar and the tooltip index pass scoredOnly. That span is the
    -- full scored list. A play style or a filter does not move it.
    local guided = scoredOnly and pool or self:GuideOrderedEntries(pool)
    if guided ~= pool then
        self._slotRankCache[cacheKey] = guided
        return guided
    end
    local scores = self:WeaponCompareScoreMap(pool)
    table.sort(pool, function(a, b)
        -- A later band start is not a better weapon. The off hand can be on
        -- 44-44 while the two-handers are on 43-46. Score order is the rank.
        -- One-handers that pair with an off hand use that combined score.
        if handKind == "both" then
            local scoreA = scores[a]
            local scoreB = scores[b]
            if scoreA ~= scoreB then
                return scoreA > scoreB
            end
            return (a.itemId or 0) < (b.itemId or 0)
        end
        local rankA = a.curatedRank or 99
        local rankB = b.curatedRank or 99
        if rankA ~= rankB then
            return rankA < rankB
        end
        local scoreA = scores[a]
        local scoreB = scores[b]
        if scoreA ~= scoreB then
            return scoreA > scoreB
        end
        return (a.curatedRank or 99) < (b.curatedRank or 99)
    end)
    self._slotRankCache[cacheKey] = pool
    return pool
end

function GQ.Log:EnsureSlotRankPanel()
    if self.slotRankPanel then
        return self.slotRankPanel
    end
    local panel = CreateFrame("Frame", "GearQuestSlotRankPanel", UIParent)
    panel:SetFrameStrata("TOOLTIP")
    panel:SetFrameLevel(400)
    panel:SetClampedToScreen(true)
    panel:EnableMouse(true)
    panel:EnableMouseWheel(true)
    ApplyFill(panel, { 0.05, 0.04, 0.02, 0.96 })
    ApplyMetalEdge(panel, 12)

    panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    panel.title:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -10)
    panel.title:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -12, -10)
    panel.title:SetJustifyH("LEFT")
    panel.title:SetTextColor(1, 0.82, 0)

    panel.sub = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    panel.sub:SetPoint("TOPLEFT", panel.title, "BOTTOMLEFT", 0, -2)
    panel.sub:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -12, -10)
    panel.sub:SetJustifyH("LEFT")
    panel.sub:SetTextColor(0.75, 0.75, 0.75)

    local scroll = CreateFrame("ScrollFrame", nil, panel)
    scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -40)
    scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -14, 8)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(1, 1)
    scroll:SetScrollChild(child)
    panel.scroll = scroll
    panel.child = child
    panel.lines = {}
    panel.scrollTop = 40

    panel.probe = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    panel.probe:Hide()

    panel.bar = panel:CreateTexture(nil, "OVERLAY")
    panel.bar:SetWidth(3)
    panel.bar:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.9)
    panel.bar:Hide()

    function panel:UpdateBar()
        local view = self.scroll:GetHeight() or 1
        local content = self.child:GetHeight() or 1
        if content <= view + 1 then
            self.bar:Hide()
            return
        end
        local barH = math.max(18, view * view / content)
        local maxScroll = content - view
        local travel = math.max(0, view - barH)
        local offset = maxScroll > 0 and (self.scroll:GetVerticalScroll() / maxScroll) * travel or 0
        self.bar:SetHeight(barH)
        self.bar:ClearAllPoints()
        self.bar:SetPoint("TOPRIGHT", self, "TOPRIGHT", -6, -self.scrollTop - offset)
        self.bar:Show()
    end

    panel:SetScript("OnMouseWheel", function(self, delta)
        local view = self.scroll:GetHeight() or 0
        local maxScroll = math.max(0, (self.child:GetHeight() or 0) - view)
        local nextScroll = self.scroll:GetVerticalScroll() - delta * 24
        if nextScroll < 0 then
            nextScroll = 0
        elseif nextScroll > maxScroll then
            nextScroll = maxScroll
        end
        self.scroll:SetVerticalScroll(nextScroll)
        self:UpdateBar()
    end)
    panel.bisBody = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    panel.bisBody:SetJustifyH("LEFT")
    panel.bisBody:SetWordWrap(true)
    panel.bisBody:SetTextColor(0.95, 0.9, 0.78)
    panel.bisBody:Hide()

    panel.urlBox = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    panel.urlBox:SetAutoFocus(false)
    panel.urlBox:SetHeight(22)
    panel.urlBox:Hide()
    panel.urlBox:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    panel.urlBox:SetScript("OnEditFocusGained", function(self)
        self:HighlightText()
    end)
    panel.urlBox:SetScript("OnTextChanged", function(self)
        local url = self.keepUrl
        if url and self:GetText() ~= url then
            self:SetText(url)
            self:HighlightText()
        end
    end)

    panel:SetScript("OnMouseUp", function(self, button)
        if self.bisUrl then
            if self.urlBox then
                self.urlBox:SetFocus()
                self.urlBox:HighlightText()
            end
            return
        end
        local owner = self.owner
        if button == "LeftButton" and owner and owner.rowType == "header" and GQ.Log then
            GQ.Log:OpenSlotRankInLookup(owner)
        end
    end)

    panel.watch = CreateFrame("Frame", nil, panel)
    panel.watch:Hide()
    panel.watch:SetScript("OnUpdate", function(watch)
        local owner = panel.owner
        if owner and owner:IsShown() and (owner:IsMouseOver() or panel:IsMouseOver()) then
            return
        end
        panel:Hide()
        watch:Hide()
    end)
    panel:SetScript("OnShow", function(self)
        self.watch:Show()
    end)
    panel:SetScript("OnHide", function(self)
        self.watch:Hide()
    end)

    panel:Hide()
    self.slotRankPanel = panel
    panel:SetScale(self:WindowScale())
    return panel
end

function GQ.Log:HideSlotRankPanel()
    if self.slotRankPanel then
        self.slotRankPanel:Hide()
    end
end

function GQ.Log:SlotRankEquipSlots(slotName, weaponList)
    if weaponList then
        return { 16, 17 }
    end
    if GQ.Data and GQ.Data.GetInventorySlots then
        return GQ.Data:GetInventorySlots(slotName) or {}
    end
    return {}
end

function GQ.Log:EntryIsEquippedInSlots(entry, invSlots)
    if not entry or not entry.itemId or not GetInventoryItemLink or not invSlots or not GQ.Data then
        return false
    end
    for i = 1, #invSlots do
        local link = GetInventoryItemLink("player", invSlots[i])
        if link and GQ.Data:EntrySuffixMatchesLink(entry, link) then
            return true
        end
    end
    return false
end

-- The (i) list's length, read from the cache the (i) itself uses.
-- Nil until that list has been built, so a header never flashes (0).
function GQ.Log:CachedRankListCount(slotName, handKind)
    local weaponList = (slotName == "MainHand" or slotName == "WeaponPair") and self:IsWeaponHandKind(handKind)
    if weaponList then
        local ctx = self.GetRankCacheKey and self:GetRankCacheKey() or ""
        if self._weaponTrueList and self._weaponTrueBand == ctx then
            return #self._weaponTrueList
        end
        -- The pool is already built by the rank warm. The (i) list is that
        -- pool with duplicate names removed, so count it without scoring again.
        if self._weaponPool and self._weaponPoolBand == ctx and self.UnfilteredWeaponList then
            return #(self:UnfilteredWeaponList() or {})
        end
        return nil
    end
    if not (GQ.Data and GQ.Data.GetActiveBandCacheKey) then
        return nil
    end
    local band = GQ.Data:GetActiveBandCacheKey()
    if self._slotRankBand ~= band or not self._slotRankCache then
        return nil
    end
    local cached = self._slotRankCache[tostring(slotName) .. ":" .. tostring(handKind)]
    if not cached then
        return nil
    end
    return #cached
end

-- How many of that (i) list still pass the source filter and the play style.
-- The header shows this over the full count when a filter is hiding rows.
function GQ.Log:FilteredRankCount(slotName, handKind)
    local weaponList = (slotName == "MainHand" or slotName == "WeaponPair") and self:IsWeaponHandKind(handKind)
    if weaponList then
        local pool = self:CollectWeaponPool()
        local count = 0
        for i = 1, #pool do
            if self:WeaponShownInHunt(pool[i]) then
                count = count + 1
            end
        end
        return count
    end
    local list = self:GetSlotRankList(slotName, handKind)
    if not list then
        return nil
    end
    local count = 0
    for i = 1, #list do
        local entry = list[i]
        if entry and self:EntrySourceAllowed(entry) and self:EntryMatchesPlayStyle(entry)
            and self:ArmorPassesFilter(entry, slotName) and self:StatPassesFilter(entry) then
            count = count + 1
        end
    end
    return count
end

function GQ.Log:SlotRankListEntries(row)
    local slotName = row.slotName
    local handKind = row.handKind
    local weaponList = (slotName == "MainHand" or slotName == "WeaponPair") and self:IsWeaponHandKind(handKind)
    local entries
    if weaponList then
        -- The weapon filter only hides hunt rows. This list is every ranked weapon.
        entries = self:UnfilteredWeaponList()
    else
        entries = self:GetSlotRankList(slotName, handKind)
    end
    local title = row.text and row.text:GetText()
    if title and title ~= "" then
        title = title:gsub("%s*%(%d+/%d+%)%s*$", "")
        title = title:gsub("%s*%(%d+%)%s*$", "")
    end
    if not title or title == "" then
        title = (GQ.Data.SlotHeaderLabel and GQ.Data:SlotHeaderLabel(slotName)) or slotName or L["Slot"]
    end
    return entries or {}, weaponList, title
end

function GQ.Log:ForeverBisUrl()
    -- The level on screen, including a simulated level. 1-59 keeps the scored list.
    local level = GQ.GetEffectiveLevel and GQ:GetEffectiveLevel() or 0
    if level ~= 60 then
        return nil
    end
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    local spec = GQ.Spec and GQ.Spec.GetDisplaySpec and classFile and GQ.Spec:GetDisplaySpec(classFile)
    local pages = GQ.Data and GQ.Data.ForeverBisUrl
    local page = pages and classFile and pages[classFile]
    local url = page and spec and page[spec]
    if type(url) == "string" and url ~= "" then
        return url
    end
    return nil
end

function GQ.Log:ShowForeverBisPanel(row, url, title)
    if not title then
        local _, _, found = self:SlotRankListEntries(row)
        title = found
    end
    local panel = self:EnsureSlotRankPanel()
    panel.owner = row
    panel.bisUrl = url
    panel.title:SetText(title or "")
    panel.sub:SetWordWrap(true)
    panel.sub:SetText(L["This is the level 60 Best in Slot list. It is entered by hand from this spec's Wowhead Forever Best in Slot list. Select the link and press Ctrl+C."])
    if panel.scroll then
        panel.scroll:Hide()
    end
    for i = 1, #panel.lines do
        panel.lines[i]:Hide()
    end
    if panel.bar then
        panel.bar:Hide()
    end
    panel.bisBody:Hide()
    panel.urlBox.keepUrl = url
    panel.urlBox:SetText(url)
    panel.urlBox:Show()
    local width = 420
    panel:SetSize(width, 40)
    panel.sub:SetWidth(width - 24)
    local subH = panel.sub:GetStringHeight() or 36
    if subH < 28 then
        subH = 28
    end
    local header = 16 + subH
    panel.urlBox:ClearAllPoints()
    panel.urlBox:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -(header + 8))
    panel.urlBox:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    panel:SetHeight(header + 40)
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", row, "TOPRIGHT", -2, 0)
    panel:Show()
    panel.urlBox:SetFocus()
    panel.urlBox:HighlightText()
end

function GQ.Log:ShowSlotRankTooltip(row)
    if not row or not GQ.Data then
        return
    end
    local slotName = row.slotName
    local handKind = row.handKind
    local entries, weaponList, title = self:SlotRankListEntries(row)
    local scoreOn = GQ.Data.GearScoreTooltipEnabled and GQ.Data:GearScoreTooltipEnabled()
    local scoreSim = scoreOn and GQ.IsPreviewEnabled and GQ:IsPreviewEnabled()
    local scoreCtx
    if scoreOn and not scoreSim and GQ.Data.GearScoreContext then
        -- Weapon rank numbers ignore the filter. The index spans both hands.
        local scoreHand = handKind
        local scoreSlot = slotName
        if weaponList then
            scoreHand = "both"
            scoreSlot = "MainHand"
        end
        scoreCtx = GQ.Data:GearScoreContext(scoreSlot, scoreHand)
    end
    local function scoreTrail(entry)
        if scoreSim or not scoreCtx or not GQ.Data.GearScoreTrail then
            return ""
        end
        local text = GQ.Data:GearScoreTrail(entry, scoreCtx)
        if not text or text == "" then
            return ""
        end
        if type(entry.pipelineScore) == "number" then
            local raw = string.format(" |cffffffff(%.2f)|r", entry.pipelineScore)
            local head, tail = text:match("^(|c%x+%d+|r)(.*)$")
            if head then
                text = head .. raw .. (tail or "")
            else
                text = text .. raw
            end
        end
        return "  " .. text
    end

    local lines = {}
    local equipSlots = self:SlotRankEquipSlots(slotName, weaponList)
    local function add(text, gap)
        lines[#lines + 1] = { text = text, gap = gap or 0 }
    end
    if #entries == 0 then
        add(L["|cff999999Nothing ranked for this slot.|r"])
    else
        for i = 1, #entries do
            local entry = entries[i]
            local name = (GQ.Data.ShownEntryName and GQ.Data:ShownEntryName(entry))
                or GQ.Data:GetEntryDisplayName(entry) or ("Item " .. tostring(entry.itemId))
            local r, g, b = GetListItemQualityColor(entry.itemId)
            local color = string.format("|cff%02x%02x%02x", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
            local place = i
            if weaponList and self.WeaponTrueRank then
                place = self:WeaponTrueRank(entry) or i
            end
            local equipped = ""
            if self:EntryIsEquippedInSlots(entry, equipSlots) then
                equipped = "  |cffffd100" .. L["Equipped"] .. "|r"
            end
            local guide = ""
            if entry.guidePlace then
                if self:OnlyGuideGearEnabled() then
                    guide = "  " .. L["|cff88ccff(Guide)|r"]
                else
                    guide = "  " .. string.format(L["|cff88ccff(Guide #%s)|r"], entry.guidePlace)
                end
            end
            local pvp = ""
            if self:EntryIsPvp(entry) then
                pvp = "  " .. L["|cff88ccff(PvP)|r"]
            end
            add(string.format("|cffffd100#%d|r %s%s|r%s%s%s%s", place, color, name, equipped, guide, pvp, scoreTrail(entry)))
        end
    end

    if GameTooltip then
        GameTooltip:Hide()
    end

    local panel = self:EnsureSlotRankPanel()
    panel.owner = row
    panel.bisUrl = nil
    if panel.bisBody then
        panel.bisBody:Hide()
    end
    if panel.urlBox then
        panel.urlBox.keepUrl = nil
        panel.urlBox:Hide()
    end
    if panel.scroll then
        panel.scroll:Show()
    end
    panel.title:SetText(title)
    panel.sub:SetWordWrap(true)
    local sub = scoreSim and L["Turn off simulation mode to see your GearQuest Score for this item"] or L["Ranked for your level."]
    if #entries > 0 then
        sub = sub .. "\n" .. L["Click to open this list in Lookup."]
    end
    panel.sub:SetText(sub)
    panel.probe:SetText(title)
    local width = panel.probe:GetStringWidth() or 160
    panel.probe:SetText(L["Ranked for your level."])
    width = math.max(width, panel.probe:GetStringWidth() or 0)
    for i = 1, #lines do
        panel.probe:SetText(lines[i].text)
        width = math.max(width, panel.probe:GetStringWidth() or 0)
    end
    width = math.min(560, math.max(200, width + 36))
    local yMeasure = 0
    for i = 1, #lines do
        yMeasure = yMeasure + lines[i].gap + 16
    end
    local screen = UIParent and UIParent:GetHeight() or 600
    local panelH = math.min(screen - 24, 52 + yMeasure)
    if panelH < 52 then
        panelH = 52
    end
    panel:SetSize(width, panelH)
    local subH = panel.sub:GetStringHeight() or 14
    if subH < 12 then
        subH = 14
    end
    local header = 28 + subH
    if panel.scroll then
        panel.scroll:ClearAllPoints()
        panel.scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -header)
        panel.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -14, 8)
    end
    panelH = math.min(screen - 24, header + 8 + yMeasure)
    if panelH < header + 16 then
        panelH = header + 16
    end
    panel:SetHeight(panelH)
    panel.child:SetWidth(width - 28)

    local y = 0
    for i = 1, #lines do
        y = y + lines[i].gap
        local fs = panel.lines[i]
        if not fs then
            fs = panel.child:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            fs:SetJustifyH("LEFT")
            fs:SetWordWrap(false)
            panel.lines[i] = fs
        end
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", panel.child, "TOPLEFT", 0, -y)
        fs:SetPoint("TOPRIGHT", panel.child, "TOPRIGHT", 0, -y)
        fs:SetText(lines[i].text)
        fs:Show()
        y = y + 16
    end
    for i = #lines + 1, #panel.lines do
        panel.lines[i]:Hide()
    end

    panel.child:SetHeight(math.max(y, 1))
    panel.scroll:SetVerticalScroll(0)
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", row, "TOPRIGHT", -2, 0)
    panel:Show()
    panel:UpdateBar()
end

function GQ.Log:ShowRankBoxTooltip(box)
    local entry = box and box.entry
    local rank = box and box.rank
    if not entry then
        return
    end
    local _, _, slotLabel = self:RankListContext(entry)
    local place = self:PlainListPlace(entry)
    local onPlainList = place ~= nil
    if not place then
        place = rank
    end
    if type(place) ~= "number" or place <= 0 then
        return
    end
    local statement = self:BestInSlotLine(place, slotLabel)
    local extra
    if not onPlainList then
        local filterOn = self:SourceFilterActive()
        local playOn = self:PlayStyleActive()
        if filterOn and playOn then
            extra = L["You are seeing it in the list because a filter and a play style are both on."]
        elseif filterOn then
            extra = L["You are seeing it in the list because a filter is on."]
        elseif playOn then
            extra = L["You are seeing it in the list because a play style is on."]
        end
    end
    GameTooltip:SetOwner(box, "ANCHOR_RIGHT")
    GameTooltip:SetText(statement, 1, 1, 1, 1, true)
    local pairNote = self:OffHandPairNote(entry)
    if pairNote then
        GameTooltip:AddLine(pairNote, 1, 1, 1, true)
    end
    if extra then
        GameTooltip:AddLine(extra, 1, 1, 1, true)
    end
    GameTooltip:SetFrameStrata("TOOLTIP")
    GameTooltip:Show()
    GameTooltip:SetFrameLevel(400)
end

function GQ.Log:DetailTitleIconPad(entry)
    if entry then
        return 26
    end
    return 0
end

-- The source mark beside the reward name. A profession uses its own picture.
-- Anything without one uses the filter icon, such as the boss skull.
function GQ.Log:PlaceDetailTitleIcon(entry)
    local frame = self.frame
    local title = frame and frame.detailTitle
    if not title then
        return
    end
    local pad = self:DetailTitleIconPad(entry)
    local button = frame.detailTitleIcon
    if not button and frame.detailChild then
        button = CreateFrame("Button", nil, frame.detailChild)
        button:SetSize(20, 20)
        button.icon = button:CreateTexture(nil, "ARTWORK")
        button.icon:SetAllPoints()
        button:SetScript("OnEnter", function(self)
            HideItemTooltip()
            if not self.sourceLabel or self.sourceLabel == "" then
                return
            end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.sourceLabel)
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        frame.detailTitleIcon = button
    end
    local kind = entry and self:SourceMarkKind(entry)
    if pad > 0 and button and kind and GQ.Pins and GQ.Pins.ApplyIcon then
        GQ.Pins:ApplyIcon(button.icon, kind)
        button.sourceLabel = self:SourceMarkLabel(entry)
        button:ClearAllPoints()
        button:SetPoint("RIGHT", title, "LEFT", -6, 0)
        button:Show()
    elseif button then
        local owner = GameTooltip.GetOwner and GameTooltip:GetOwner()
        if owner == button then
            GameTooltip:Hide()
        end
        button:Hide()
    end
    if frame.detailLore then
        frame.detailLore:ClearAllPoints()
        frame.detailLore:SetPoint("TOPLEFT", title, "BOTTOMLEFT", -pad, -8)
        frame.detailLore:SetPoint("RIGHT", frame.detailChild, "RIGHT", -8, 0)
    end
end

function GQ.Log:PlaceQuestClosedHeader(entry)
    local frame = self.frame
    if not frame or not frame.detailChild then
        return
    end
    local note = frame.detailRankClosed
    if not note then
        note = frame.detailChild:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        note:SetJustifyH("LEFT")
        note:SetJustifyV("TOP")
        note:SetWordWrap(true)
        frame.detailRankClosed = note
    end
    local closed = entry and self:QuestRewardMissed(entry)
    if not closed then
        note:SetText("")
        note:Hide()
        return
    end
    note:SetText(L["No longer obtainable, you completed this quest already!"])
    note:SetTextColor(110 / 255, 18 / 255, 18 / 255)
    note:Show()
end

function GQ.Log:LayoutDetailRank(rank, entry)
    local frame = self.frame
    if not frame or not frame.detailRankBox or not frame.detailTitle or not frame.detailChild then
        return
    end
    local box = frame.detailRankBox
    if type(rank) ~= "number" or rank <= 0 then
        box.rank = nil
        box.entry = nil
        local owner = GameTooltip.GetOwner and GameTooltip:GetOwner()
        if owner == box then
            GameTooltip:Hide()
        end
        box:Hide()
        self:PlaceQuestClosedHeader(entry)
        local note = frame.detailRankClosed
        frame.detailTitle:ClearAllPoints()
        if note and note:IsShown() then
            local noteW = (frame.detailChild:GetWidth() or 0) - 16
            if noteW < 40 then
                noteW = RIGHT_COLUMN_WIDTH - 28
            end
            note:SetWidth(noteW)
            note:ClearAllPoints()
            note:SetPoint("TOPLEFT", frame.detailChild, "TOPLEFT", 8, -8)
            note:SetPoint("RIGHT", frame.detailChild, "RIGHT", -8, 0)
            frame.detailTitle:SetPoint("TOPLEFT", note, "BOTTOMLEFT", self:DetailTitleIconPad(entry), -8)
        else
            frame.detailTitle:SetPoint("TOPLEFT", frame.detailChild, "TOPLEFT", 8 + self:DetailTitleIconPad(entry), -8)
        end
        frame.detailTitle:SetPoint("RIGHT", frame.detailChild, "RIGHT", -8, 0)
        self:PlaceDetailTitleIcon(entry)
        self:UpdateOrderButton()
        return
    end
    box.rank = rank
    box.entry = entry
    box.text:SetText(string.format(L["Rank #%d"], rank))
    local width = box.text:GetStringWidth() or 0
    if width < 8 then
        width = 7 * #box.text:GetText()
    end
    local height = box.text:GetStringHeight() or 0
    if height < 10 then
        height = 14
    end
    box:SetSize(width + 16, height + 10)
    box:Show()
    self:PlaceQuestClosedHeader(entry)
    local note = frame.detailRankClosed
    local titleDrop = -8
    if note and note:IsShown() then
        local noteW = (frame.detailChild:GetWidth() or 0) - (box:GetWidth() or 0) - 24
        if noteW < 40 then
            noteW = 40
        end
        note:SetWidth(noteW)
        note:ClearAllPoints()
        note:SetPoint("TOPLEFT", box, "TOPRIGHT", 8, 0)
        note:SetPoint("RIGHT", frame.detailChild, "RIGHT", -8, 0)
        local noteH = note:GetStringHeight() or 0
        local boxH = box:GetHeight() or 0
        if noteH > boxH + 1 then
            titleDrop = -(8 + noteH - boxH)
        end
    end
    frame.detailTitle:ClearAllPoints()
    frame.detailTitle:SetPoint("TOPLEFT", box, "BOTTOMLEFT", self:DetailTitleIconPad(entry), titleDrop)
    frame.detailTitle:SetPoint("RIGHT", frame.detailChild, "RIGHT", -8, 0)
    self:PlaceDetailTitleIcon(entry)
    local owner = GameTooltip.GetOwner and GameTooltip:GetOwner()
    if owner == box then
        self:ShowRankBoxTooltip(box)
    end
    self:UpdateOrderButton()
end

function GQ.Log:ShowCoordinateTooltip(button)
    local spots = button and button.spots
    if not spots or #spots == 0 then
        return
    end
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:ClearLines()
    GameTooltip:SetText(L["Coordinates"], 1, 0.82, 0, 1, true)
    local limit = #spots
    if limit > 10 then
        limit = 10
    end
    for i = 1, limit do
        local spot = spots[i]
        GameTooltip:AddLine(string.format("%s %.1f, %.1f", GQ.TN("zone", spot.map or ""), spot.x or 0, spot.y or 0), 1, 1, 1, true)
    end
    if #spots > 10 then
        GameTooltip:AddLine(string.format(L["And %d more."], #spots - 10), 0.75, 0.75, 0.75, true)
    end
    GameTooltip:SetFrameStrata("TOOLTIP")
    GameTooltip:Show()
    GameTooltip:SetFrameLevel(400)
end

function GQ.Log:WrapCoordLines(text, width)
    local probe = self.frame and self.frame.detailCoordsProbe
    if not probe or not text or text == "" or not width or width < 20 then
        return { text }
    end
    local drawn = self.frame.detailCoords
    if drawn and drawn.GetFont and probe.SetFont then
        local font, size, flags = drawn:GetFont()
        if font and size then
            GQ:SetLocaleFont(probe, font, size, flags)
        end
    end
    probe:SetWordWrap(false)
    probe:SetWidth(0)
    probe:Show()
    local function widthOf(sample)
        probe:SetText(sample)
        local measured = probe:GetStringWidth() or 0
        if measured < 1 then
            probe:SetWidth(800)
            measured = probe:GetStringWidth() or 0
            probe:SetWidth(0)
        end
        return measured
    end
    local gap = widthOf(" ")
    if gap < 1 then
        gap = 4
    end
    local lines = {}
    local current, currentW = "", 0
    local i = 1
    while i <= #text do
        local startAt, endAt = text:find("%S+", i)
        if not startAt then
            break
        end
        local word = text:sub(startAt, endAt)
        local wordWidth = widthOf(word)
        if wordWidth < 1 then
            wordWidth = 6 * #word
        end
        if current ~= "" and (currentW + gap + wordWidth) > width then
            lines[#lines + 1] = current
            current = word
            currentW = wordWidth
        elseif current == "" then
            current = word
            currentW = wordWidth
        else
            current = current .. " " .. word
            currentW = currentW + gap + wordWidth
        end
        i = endAt + 1
    end
    if current ~= "" then
        lines[#lines + 1] = current
    end
    probe:SetText("")
    probe:Hide()
    if #lines == 0 then
        lines[1] = text
    end
    return lines
end

function GQ.Log:FitCoordLine(fs, text)
    fs:SetWordWrap(false)
    fs:SetWidth(1000)
    fs:SetText(text)
    fs:Show()
    local width = fs:GetStringWidth() or 0
    if width < 1 or width >= 900 then
        width = math.max(20, 6 * #text)
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                if fs:GetText() ~= text then
                    return
                end
                local measured = fs:GetStringWidth() or 0
                if measured > 1 and measured < 900 then
                    fs:SetWidth(math.ceil(measured))
                end
            end)
        end
    end
    fs:SetWidth(math.ceil(width))
end

-- The client names the recipe and answers the hover. The stored English
-- name stands in until the client has the item, or when English is chosen
-- on a client in another language.
function GQ.Log:DetailRecipeName(recipe)
    local recipeId = recipe[1]
    local active = GQ.ActiveLocale
    local english = active ~= GQ.LOCALE and (not active or active == "enUS" or active == "enGB")
    local name, quality
    if not english and GetItemInfo and (not (GQ.Equip and GQ.Equip.IsItemDataCached) or GQ.Equip:IsItemDataCached(recipeId)) then
        local clientName, _, clientQuality = GetItemInfo(recipeId)
        if type(clientName) == "string" and clientName ~= "" then
            name, quality = clientName, clientQuality
        end
    end
    if not name and not english and C_Item and C_Item.RequestLoadItemDataByID then
        pcall(C_Item.RequestLoadItemDataByID, recipeId)
    end
    return name or recipe[2], quality or recipe[4]
end

function GQ.Log:PaintDetailRecipe()
    local button = self.frame and self.frame.detailRecipe
    local recipe = button and button.recipe
    if not recipe then
        return
    end
    local name, quality = self:DetailRecipeName(recipe)
    local icon = GetItemInfoInstant and select(5, GetItemInfoInstant(recipe[1]))
    button.icon:SetTexture(icon or recipe[3] or "Interface\\Icons\\INV_Misc_QuestionMark")
    button.name:SetText(name or "")
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 1]
    if c then
        button.name:SetTextColor(c.r, c.g, c.b)
    else
        button.name:SetTextColor(1, 1, 1)
    end
    local maxWidth = self.frame.detailBody:GetWidth() or 0
    if maxWidth < 80 then
        maxWidth = RIGHT_COLUMN_WIDTH - 28
    end
    local width = 22 + 8 + (button.name.GetUnboundedStringWidth and button.name:GetUnboundedStringWidth() or button.name:GetStringWidth() or 120) + 10
    button:SetWidth(math.min(maxWidth, width))
end

function GQ.Log:RefreshDetailRecipeName(itemId)
    local button = self.frame and self.frame.detailRecipe
    if button and button:IsShown() and button.recipe and button.recipe[1] == itemId then
        self:PaintDetailRecipe()
    end
end

function GQ.Log:LayoutDetailRecipe(recipe, tailBody)
    local frame = self.frame
    if not frame or not frame.detailBody then
        return
    end
    local button = frame.detailRecipe
    if recipe and not button then
        button = CreateFrame("Button", nil, frame.detailChild)
        button:SetHeight(22)
        button:RegisterForClicks("LeftButtonUp")
        button.icon = button:CreateTexture(nil, "ARTWORK")
        button.icon:SetSize(22, 22)
        button.icon:SetPoint("LEFT", button, "LEFT", 0, 0)
        button.nameBg = button:CreateTexture(nil, "BACKGROUND")
        button.nameBg:SetPoint("TOPLEFT", button.icon, "TOPRIGHT", 0, 0)
        button.nameBg:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 0, 0)
        button.nameBg:SetColorTexture(0, 0, 0, 0.68)
        button.name = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        button.name:SetPoint("LEFT", button.icon, "RIGHT", 8, 0)
        button.name:SetPoint("RIGHT", button, "RIGHT", -6, 0)
        button.name:SetJustifyH("LEFT")
        button.name:SetWordWrap(false)
        button:SetScript("OnEnter", function(self)
            local id = self.recipe and self.recipe[1]
            if not id then
                return
            end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip.gqSkipScoreHook = true
            if GetItemInfoInstant and GetItemInfoInstant(id) then
                GameTooltip:SetItemByID(id)
            else
                local name, quality = GQ.Log:DetailRecipeName(self.recipe)
                local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 1]
                GameTooltip:SetText(name or "", c and c.r or 1, c and c.g or 1, c and c.b or 1)
            end
            GameTooltip:Show()
            GameTooltip.gqSkipScoreHook = nil
        end)
        button:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        button:SetScript("OnClick", function(self)
            local id = self.recipe and self.recipe[1]
            if id and TryHandleModifiedItemClick({ itemId = id }) then
                GameTooltip:Hide()
            end
        end)
        frame.detailRecipe = button
    end
    local tailFs = frame.detailBodyTail
    if recipe and not tailFs then
        tailFs = CreateFontStringWithFallback(frame.detailChild, QUEST_DETAIL_BODY_FONTS)
        tailFs:SetJustifyH("LEFT")
        tailFs:SetWordWrap(true)
        tailFs:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
        frame.detailBodyTail = tailFs
    end
    frame.detailBodyEnd = nil
    if not recipe then
        if button then
            button.recipe = nil
            button:Hide()
        end
        if tailFs then
            tailFs:SetText("")
            tailFs:Hide()
        end
        return
    end
    button.recipe = recipe
    button:ClearAllPoints()
    button:SetPoint("TOPLEFT", frame.detailBody, "BOTTOMLEFT", 0, -8)
    button:Show()
    self:PaintDetailRecipe()
    frame.detailBodyEnd = button
    if tailBody and tailBody ~= "" then
        tailFs:ClearAllPoints()
        tailFs:SetPoint("TOPLEFT", button, "BOTTOMLEFT", 0, -8)
        tailFs:SetPoint("RIGHT", frame.detailChild, "RIGHT", -8, 0)
        tailFs:SetText(tailBody)
        tailFs:Show()
        frame.detailBodyEnd = tailFs
    else
        tailFs:SetText("")
        tailFs:Hide()
    end
end

function GQ.Log:LayoutDetailAuction(copper, restBody)
    local frame = self.frame
    if not frame or not frame.detailBody then
        return
    end
    if GQ.Orders and GQ.Orders.WatchAuctionator then
        GQ.Orders:WatchAuctionator()
    end
    local button = frame.detailAuction
    if copper and not button then
        button = CreateFrame("Button", nil, frame.detailChild)
        button.text = CreateFontStringWithFallback(button, QUEST_DETAIL_BODY_FONTS)
        button.text:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
        button.text:SetPoint("RIGHT", button, "RIGHT", 0, 0)
        button.text:SetJustifyH("LEFT")
        button.text:SetWordWrap(true)
        button.text:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
        button:SetScript("OnEnter", function()
            GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
            GameTooltip:SetText("Auctionator", 1, 0.82, 0)
            GameTooltip:AddLine(L["Scan the auction house with Auctionator before a price can be shown."], 1, 1, 1, true)
            if GQ.Orders and GQ.Orders.AddScanLine then
                GQ.Orders:AddScanLine()
            end
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        frame.detailAuction = button
    end
    local restFs = frame.detailAuctionTail
    if copper and not restFs then
        restFs = CreateFontStringWithFallback(frame.detailChild, QUEST_DETAIL_BODY_FONTS)
        restFs:SetJustifyH("LEFT")
        restFs:SetWordWrap(true)
        restFs:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
        frame.detailAuctionTail = restFs
    end
    if not copper then
        if button then
            button:Hide()
        end
        if restFs then
            restFs:SetText("")
            restFs:Hide()
        end
        return
    end
    local anchor = frame.detailBodyEnd or frame.detailBody
    local coins = GQ.Orders and GQ.Orders.CoinText and GQ.Orders:CoinText(copper) or ""
    button:ClearAllPoints()
    button:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -6)
    button:SetPoint("RIGHT", frame.detailChild, "RIGHT", -8, 0)
    button.text:SetText(string.format(L["Cost of the item at the auction house: %s"], coins))
    button:SetHeight(math.max(18, button.text:GetStringHeight() or 18))
    button:Show()
    frame.detailBodyEnd = button
    if restBody and restBody ~= "" and restFs then
        restFs:ClearAllPoints()
        restFs:SetPoint("TOPLEFT", button, "BOTTOMLEFT", 0, -8)
        restFs:SetPoint("RIGHT", frame.detailChild, "RIGHT", -8, 0)
        restFs:SetText(restBody)
        restFs:Show()
        frame.detailBodyEnd = restFs
    elseif restFs then
        restFs:SetText("")
        restFs:Hide()
    end
end

function GQ.Log:LayoutDetailMats(cost, restBody)
    local frame = self.frame
    if not frame or not frame.detailBody then
        return
    end
    if GQ.Orders and GQ.Orders.WatchAuctionator then
        GQ.Orders:WatchAuctionator()
    end
    local button = frame.detailMats
    if cost and not button then
        button = CreateFrame("Button", nil, frame.detailChild)
        button.text = CreateFontStringWithFallback(button, QUEST_DETAIL_BODY_FONTS)
        button.text:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
        button.text:SetPoint("RIGHT", button, "RIGHT", 0, 0)
        button.text:SetJustifyH("LEFT")
        button.text:SetWordWrap(true)
        button.text:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
        button:SetScript("OnEnter", function(self)
            if GQ.Orders and GQ.Orders.ShowPriceTip then
                GQ.Orders:ShowPriceTip(self, true)
            end
        end)
        button:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        frame.detailMats = button
    end
    local restFs = frame.detailMatsTail
    if cost and not restFs then
        restFs = CreateFontStringWithFallback(frame.detailChild, QUEST_DETAIL_BODY_FONTS)
        restFs:SetJustifyH("LEFT")
        restFs:SetWordWrap(true)
        restFs:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
        frame.detailMatsTail = restFs
    end
    if not cost then
        if button then
            button.cost = nil
            button:Hide()
        end
        if restFs then
            restFs:SetText("")
            restFs:Hide()
        end
        return
    end
    local anchor = frame.detailBodyEnd or frame.detailBody
    local coins = GQ.Orders and GQ.Orders.CoinText and GQ.Orders:CoinText(cost.total) or ""
    button.cost = cost
    button:ClearAllPoints()
    button:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -6)
    button:SetPoint("RIGHT", frame.detailChild, "RIGHT", -8, 0)
    button.text:SetText(string.format(L["Materials cost: %s"], coins))
    button:SetHeight(math.max(18, button.text:GetStringHeight() or 18))
    button:Show()
    frame.detailBodyEnd = button
    if restBody and restBody ~= "" and restFs then
        restFs:ClearAllPoints()
        restFs:SetPoint("TOPLEFT", button, "BOTTOMLEFT", 0, -8)
        restFs:SetPoint("RIGHT", frame.detailChild, "RIGHT", -8, 0)
        restFs:SetText(restBody)
        restFs:Show()
        frame.detailBodyEnd = restFs
    elseif restFs then
        restFs:SetText("")
        restFs:Hide()
    end
end

function GQ.Log:LayoutDetailCoords(entry, completedLine)
    local frame = self.frame
    if not frame or not frame.detailCoords or not frame.detailBody then
        return
    end
    local line, spots
    if entry and entry.itemId and GQ.Data and GQ.Data.CoordinateLine then
        line, spots = GQ.Data:CoordinateLine(entry.itemId)
    end
    local done = frame.detailDone
    local reward = frame.detailRewardHeader
    local bodyEnd = frame.detailBodyEnd or frame.detailBody
    local anchor = bodyEnd
    if not line or line == "" then
        frame.detailCoords:Hide()
        if frame.detailCoordsTail then
            frame.detailCoordsTail:SetText("")
            frame.detailCoordsTail:Hide()
        end
        if frame.detailCoordsInfo then
            frame.detailCoordsInfo:Hide()
            frame.detailCoordsInfo.spots = nil
        end
        self._nearestSpotKey = nil
    else
        frame.detailCoords:ClearAllPoints()
        frame.detailCoords:SetPoint("TOPLEFT", bodyEnd, "BOTTOMLEFT", 0, -16)
        local maxWidth = frame.detailBody:GetWidth() or 0
        if maxWidth < 40 then
            maxWidth = (frame.detailChild and frame.detailChild:GetWidth() or 0) - 16
        end
        if maxWidth < 40 then
            maxWidth = RIGHT_COLUMN_WIDTH - 28
        end
        local info = frame.detailCoordsInfo
        local showInfo = spots and #spots > 1
        if not frame.detailCoordsTail then
            local tail = CreateFontStringWithFallback(frame.detailChild, QUEST_DETAIL_BODY_FONTS)
            tail:SetJustifyH("LEFT")
            tail:SetWordWrap(false)
            tail:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
            tail:Hide()
            frame.detailCoordsTail = tail
        end
        local tail = frame.detailCoordsTail
        tail:Hide()
        tail:SetText("")
        if showInfo and info then
            -- The last line is its own text. The (i) hangs on that line's
            -- right edge, so a wrap cannot leave it in the blank space.
            local textWidth = maxWidth - 22
            if textWidth < 40 then
                textWidth = maxWidth
            end
            local lines = self:WrapCoordLines(line, textWidth)
            local last = lines[#lines]
            local host
            if #lines > 1 then
                local head = {}
                for i = 1, #lines - 1 do
                    head[i] = lines[i]
                end
                frame.detailCoords:SetWordWrap(true)
                frame.detailCoords:SetWidth(textWidth)
                frame.detailCoords:SetText(table.concat(head, "\n"))
                frame.detailCoords:Show()
                tail:ClearAllPoints()
                tail:SetPoint("TOPLEFT", frame.detailCoords, "BOTTOMLEFT", 0, -2)
                self:FitCoordLine(tail, last)
                host = tail
            else
                self:FitCoordLine(frame.detailCoords, last)
                host = frame.detailCoords
            end
            info.spots = spots
            info:ClearAllPoints()
            info:SetPoint("LEFT", host, "RIGHT", 4, 0)
            if frame.detailChild and frame.detailChild.GetFrameLevel and info.SetFrameLevel then
                info:SetFrameLevel(frame.detailChild:GetFrameLevel() + 20)
            end
            info:Show()
            anchor = host
        else
            if info then
                info.spots = nil
                info:Hide()
            end
            frame.detailCoords:SetWordWrap(true)
            frame.detailCoords:SetWidth(maxWidth)
            frame.detailCoords:SetText(line)
            frame.detailCoords:Show()
            anchor = frame.detailCoords
        end
        local spot = spots and spots[1]
        self._nearestSpotKey = spot and string.format("%s|%.1f|%.1f", spot.map or "", spot.x or 0, spot.y or 0) or nil
    end
    if done then
        if completedLine and completedLine ~= "" then
            done:ClearAllPoints()
            done:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
            done:SetPoint("RIGHT", frame.detailChild, "RIGHT", -8, 0)
            done:SetText(completedLine)
            done:Show()
            anchor = done
        else
            done:Hide()
            done:SetText("")
        end
    end
    if reward then
        reward:ClearAllPoints()
        reward:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -16)
    end
end

function GQ.Log:DetailEntry()
    if self:GetPageTab() == "lookup" then
        return self.lookupEntry
    end
    return self.selectedEntry
end

function GQ.Log:RefreshNearestCoordinates()
    if not GQ.Data or not GQ.Data.NearestCoordinateSpot then
        return
    end
    -- Called when you change zone. A tracked pin is placed once; asking the
    -- map again every second was what climbed memory with the guide off.
    if GQ.Data then
        GQ.Data._playerWorldAt = nil
    end
    local frame = self.frame
    local entry = self:DetailEntry()
    if entry and frame and frame:IsShown() and frame.detailBody and frame.detailBody:IsShown() then
        local spot = GQ.Data:NearestCoordinateSpot(entry.itemId)
        local key = spot and string.format("%s|%.1f|%.1f", spot.map or "", spot.x or 0, spot.y or 0) or ""
        if key ~= (self._nearestSpotKey or "") then
            self._nearestSpotKey = key
            self:ApplyEntryDetail(entry)
        end
    end
    if not (GQ.Pins and GQ.Pins.Sync and GQ.Tracker and GQ.Tracker.GetTrackedEntries) then
        return
    end
    local entries = GQ.Tracker:GetTrackedEntries() or {}
    local parts = {}
    for i = 1, #entries do
        local tracked = entries[i]
        local spot = tracked and tracked.itemId and GQ.Data:NearestCoordinateSpot(tracked.itemId)
        parts[i] = spot and string.format("%s|%.1f|%.1f", spot.map or "", spot.x or 0, spot.y or 0) or ""
    end
    local sig = table.concat(parts, ";")
    if sig ~= self._trackedSpotSig then
        self._trackedSpotSig = sig
        if GQ.Tracker.Refresh then
            GQ.Tracker:Refresh()
        else
            GQ.Pins:Sync()
        end
    end
end

function GQ.Log:EnsureCoordinateWatch()
    if self._coordWatch then
        return
    end
    local watch = CreateFrame("Frame")
    watch:RegisterEvent("ZONE_CHANGED")
    watch:RegisterEvent("ZONE_CHANGED_INDOORS")
    watch:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    watch:RegisterEvent("QUEST_TURNED_IN")
    watch:RegisterEvent("QUEST_LOG_UPDATE")
    watch.gqWait = 0
    watch:SetScript("OnUpdate", function(self, elapsed)
        self.gqWait = (self.gqWait or 0) + (elapsed or 0)
        if self.gqWait < 5 then
            return
        end
        self.gqWait = 0
        local log = _G.GearQuest and _G.GearQuest.Log
        if log and log.RefreshNearestCoordinates then
            log:RefreshNearestCoordinates()
        end
    end)
    watch:SetScript("OnEvent", function(_, event)
        local log = _G.GearQuest and _G.GearQuest.Log
        if event == "QUEST_TURNED_IN" or event == "QUEST_LOG_UPDATE" then
            -- QUEST_LOG_UPDATE fires on every objective tick, and the completed
            -- list is thousands of ids. Only a turn-in changes that count, and
            -- the client can finish writing it a few updates later.
            local data = GQ.Data
            if data and data.NoteCompletedQuestChange then
                local now = GetTime and GetTime() or 0
                if event == "QUEST_TURNED_IN" then
                    data._questCountArmedUntil = now + 10
                    data:NoteCompletedQuestChange(log)
                elseif data._doneQuestTitlesWeak or data._doneQuestCount == nil
                    or (data._questCountArmedUntil and now <= data._questCountArmedUntil) then
                    data:NoteCompletedQuestChange(log)
                end
            end
            return
        end
        if log and log.RefreshNearestCoordinates then
            log:RefreshNearestCoordinates()
        end
        if log and log.FocusZoneEnabled and log:FocusZoneEnabled() then
            local zone = log:PlayerZoneName()
            if zone ~= "" and zone ~= log._focusZoneSeen then
                log:ScheduleFocusZoneRefresh()
            end
        end
    end)
    self._coordWatch = watch
end

function GQ.Log:ShowCostIconTooltip(icon)
    if not icon or not GameTooltip then
        return
    end
    if icon.itemId then
        GameTooltip:SetOwner(icon, "ANCHOR_RIGHT")
        GameTooltip.gqSkipScoreHook = true
        local shown = false
        if GameTooltip.SetItemByID then
            local ok = pcall(GameTooltip.SetItemByID, GameTooltip, icon.itemId)
            shown = ok and true or false
        end
        GameTooltip.gqSkipScoreHook = nil
        if shown then
            GameTooltip:Show()
        else
            GameTooltip:Hide()
        end
        if GQ.Data and GQ.Data.RequestItemInfo then
            GQ.Data:RequestItemInfo(icon.itemId, true)
        end
        return
    end
    self:ShowCurrencyTooltip(icon)
end

function GQ.Log:ShowCurrencyTooltip(icon)
    local id = icon and icon.currencyId
    if not id or not GameTooltip then
        return
    end
    GameTooltip:SetOwner(icon, "ANCHOR_RIGHT")
    local shown = false
    if C_CurrencyInfo and C_CurrencyInfo.GetCurrencyLink then
        local ok, link = pcall(C_CurrencyInfo.GetCurrencyLink, id)
        if ok and type(link) == "string" and link ~= "" then
            ok = pcall(GameTooltip.SetHyperlink, GameTooltip, link)
            shown = ok and true or false
        end
    end
    if not shown and GameTooltip.SetCurrencyByID then
        local ok, result = pcall(GameTooltip.SetCurrencyByID, GameTooltip, id)
        shown = ok and result ~= false
    end
    if not shown and GameTooltip.SetCurrencyTokenByID then
        local ok = pcall(GameTooltip.SetCurrencyTokenByID, GameTooltip, id)
        shown = ok and true or false
    end
    if not shown then
        local ok = pcall(GameTooltip.SetHyperlink, GameTooltip, "currency:" .. tostring(id))
        shown = ok and true or false
    end
    if shown then
        GameTooltip:Show()
    else
        GameTooltip:Hide()
    end
end

-- The cost line's currency icon is a real button. A |T inside the body
-- text never receives the mouse, and this scroll child often skips OnEnter.
function GQ.Log.HideCostIconTip(icon)
    if not icon or not icon.gqTipShown then
        return
    end
    icon.gqTipShown = false
    local owner = GameTooltip.GetOwner and GameTooltip:GetOwner()
    if owner == icon then
        GameTooltip:Hide()
    end
end

function GQ.Log:AcquireCostText(row, index)
    row.costTexts = row.costTexts or {}
    local widget = row.costTexts[index]
    if not widget then
        widget = CreateFontStringWithFallback(row, QUEST_DETAIL_BODY_FONTS)
        widget:SetJustifyH("LEFT")
        widget:SetJustifyV("MIDDLE")
        widget:SetWordWrap(false)
        widget:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
        row.costTexts[index] = widget
    end
    return widget
end

function GQ.Log:AcquireCostIcon(row, index)
    row.costIcons = row.costIcons or {}
    local widget = row.costIcons[index]
    if not widget then
        widget = CreateFrame("Button", nil, row)
        widget:SetSize(16, 16)
        widget:EnableMouse(true)
        widget:SetFrameLevel((row:GetFrameLevel() or 1) + 5)
        widget.texture = widget:CreateTexture(nil, "ARTWORK")
        widget.texture:SetAllPoints()
        widget:SetScript("OnEnter", function(self)
            self.gqTipShown = true
            GQ.Log:ShowCostIconTooltip(self)
        end)
        widget:SetScript("OnLeave", function(self)
            GQ.Log.HideCostIconTip(self)
        end)
        widget:SetScript("OnUpdate", function(self)
            if not self:IsShown() then
                return
            end
            if self:IsMouseOver() then
                if not self.gqTipShown then
                    self.gqTipShown = true
                    GQ.Log:ShowCostIconTooltip(self)
                end
            elseif self.gqTipShown then
                GQ.Log.HideCostIconTip(self)
            end
        end)
        row.costIcons[index] = widget
    end
    return widget
end

function GQ.Log:HideCostSegments(row)
    if not row then
        return
    end
    if row.costTexts then
        for i = 1, #row.costTexts do
            row.costTexts[i]:Hide()
        end
    end
    if row.costIcons then
        for i = 1, #row.costIcons do
            GQ.Log.HideCostIconTip(row.costIcons[i])
            row.costIcons[i]:Hide()
        end
    end
end

function GQ.Log:ReflowCostLine(row)
    local segments = row and row.segments
    if not segments then
        return
    end
    local x = 0
    local textSig = 0
    local textN, iconN = 0, 0
    for i = 1, #segments do
        local seg = segments[i]
        if seg.text then
            textN = textN + 1
            local widget = self:AcquireCostText(row, textN)
            widget:ClearAllPoints()
            widget:SetPoint("LEFT", row, "LEFT", x, 0)
            local width = widget:GetStringWidth() or 0
            textSig = textSig + width
            if width < 1 then
                width = 8
            end
            x = x + width
        else
            iconN = iconN + 1
            local widget = self:AcquireCostIcon(row, iconN)
            widget:ClearAllPoints()
            widget:SetPoint("LEFT", row, "LEFT", x, 0)
            x = x + 18
        end
    end
    row:SetWidth(math.max(18, x))
    row.gqTextSig = textSig
end

function GQ.Log:LayoutDetailCurrency(currency, afterText)
    local frame = self.frame
    if not frame or not frame.detailBody then
        return
    end
    local row = frame.detailCurrency
    if currency and not row then
        row = CreateFrame("Frame", nil, frame.detailChild)
        row:SetHeight(16)
        row.label = CreateFontStringWithFallback(row, QUEST_DETAIL_BODY_FONTS)
        row.label:SetPoint("LEFT", row, "LEFT", 0, 0)
        row.label:SetJustifyH("LEFT")
        row.label:SetJustifyV("MIDDLE")
        row.label:SetWordWrap(false)
        row.label:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
        row.icon = CreateFrame("Button", nil, row)
        row.icon:SetSize(18, 18)
        row.icon:SetFrameLevel((frame.detailChild:GetFrameLevel() or 1) + 3)
        row.icon:EnableMouse(true)
        row.icon.texture = row.icon:CreateTexture(nil, "ARTWORK")
        row.icon.texture:SetPoint("CENTER")
        row.icon.texture:SetSize(16, 16)
        row.dot = CreateFontStringWithFallback(row, QUEST_DETAIL_BODY_FONTS)
        row.dot:SetJustifyH("LEFT")
        row.dot:SetJustifyV("MIDDLE")
        row.dot:SetText(".")
        row.dot:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
        row.icon:SetScript("OnEnter", function(self)
            self.gqTipShown = true
            GQ.Log:ShowCurrencyTooltip(self)
        end)
        row.icon:SetScript("OnLeave", function(self)
            self.gqTipShown = false
            local owner = GameTooltip.GetOwner and GameTooltip:GetOwner()
            if owner == self then
                GameTooltip:Hide()
            end
        end)
        row.icon:SetScript("OnUpdate", function(self)
            if not self:IsShown() then
                return
            end
            local label = row.label
            local width = label and label:GetStringWidth() or 0
            if width >= 8 and self.gqTextWidth ~= width then
                self.gqTextWidth = width
                self:ClearAllPoints()
                self:SetPoint("LEFT", row, "LEFT", width + 2, 0)
            end
            if self:IsMouseOver() then
                if not self.gqTipShown then
                    self.gqTipShown = true
                    GQ.Log:ShowCurrencyTooltip(self)
                end
            elseif self.gqTipShown then
                self.gqTipShown = false
                local owner = GameTooltip.GetOwner and GameTooltip:GetOwner()
                if owner == self then
                    GameTooltip:Hide()
                end
            end
        end)
        row:SetScript("OnUpdate", function(self)
            if not self.segments or not self:IsShown() then
                return
            end
            local sig = 0
            local textN = 0
            for i = 1, #self.segments do
                if self.segments[i].text then
                    textN = textN + 1
                    local widget = self.costTexts and self.costTexts[textN]
                    sig = sig + (widget and widget:GetStringWidth() or 0)
                end
            end
            if sig > 0 and sig ~= self.gqTextSig then
                GQ.Log:ReflowCostLine(self)
            end
        end)
        frame.detailCurrency = row
    end
    local tail = frame.detailCurrencyTail
    if currency and not tail then
        tail = CreateFontStringWithFallback(frame.detailChild, QUEST_DETAIL_BODY_FONTS)
        tail:SetJustifyH("LEFT")
        tail:SetWordWrap(true)
        tail:SetTextColor(LORE_TEXT_COLOR[1], LORE_TEXT_COLOR[2], LORE_TEXT_COLOR[3])
        tail:Hide()
        frame.detailCurrencyTail = tail
    end
    if not currency then
        if row then
            row.segments = nil
            row:Hide()
            self:HideCostSegments(row)
            if row.icon and row.icon.gqTipShown then
                row.icon.gqTipShown = false
                local owner = GameTooltip.GetOwner and GameTooltip:GetOwner()
                if owner == row.icon then
                    GameTooltip:Hide()
                end
            end
        end
        if tail then
            tail:SetText("")
            tail:Hide()
        end
        return
    end
    local anchor = frame.detailBodyEnd or frame.detailBody
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    row:SetSize(260, 18)
    row:Show()
    self:HideCostSegments(row)
    if currency.segments then
        row.segments = currency.segments
        row.label:SetText("")
        row.label:Hide()
        row.icon:Hide()
        row.dot:Hide()
        local textN, iconN = 0, 0
        for i = 1, #currency.segments do
            local seg = currency.segments[i]
            if seg.text then
                textN = textN + 1
                local widget = self:AcquireCostText(row, textN)
                widget:SetText(seg.text)
                widget:Show()
            else
                iconN = iconN + 1
                local widget = self:AcquireCostIcon(row, iconN)
                widget.texture:SetTexture(seg.icon)
                widget.currencyId = seg.currencyId
                widget.itemId = seg.itemId
                widget:Show()
            end
        end
        self:ReflowCostLine(row)
    else
        row.segments = nil
        row.label:Show()
        row.icon:Show()
        row.dot:Show()
        row.label:SetText(currency.lead or "")
        local textWidth = row.label:GetStringWidth() or 0
        if textWidth < 8 then
            textWidth = 52
        end
        row.icon:ClearAllPoints()
        row.icon:SetPoint("LEFT", row, "LEFT", textWidth + 2, 0)
        row.icon.texture:SetTexture(currency.icon)
        row.icon.currencyId = currency.id
        row.icon.itemId = nil
        row.dot:ClearAllPoints()
        row.dot:SetPoint("LEFT", row.icon, "RIGHT", 0, 0)
    end
    frame.detailBodyEnd = row
    if afterText and afterText ~= "" and tail then
        tail:ClearAllPoints()
        tail:SetPoint("TOPLEFT", row, "BOTTOMLEFT", 0, -12)
        tail:SetPoint("RIGHT", frame.detailChild, "RIGHT", -8, 0)
        tail:SetText(afterText)
        tail:Show()
        frame.detailBodyEnd = tail
    elseif tail then
        tail:SetText("")
        tail:Hide()
    end
end

function GQ.Log:ApplyEntryDetail(entry)
    if not self.frame or not entry then
        return
    end
    -- Lookup shares this parchment. A refresh of the log's hunt must not
    -- paint it here before a result is chosen.
    if self:GetPageTab() == "lookup" and entry ~= self.lookupEntry then
        return
    end

    self:EnsureDetailLore(self.frame)

    local itemName = (GQ.Data.ShownEntryName and GQ.Data:ShownEntryName(entry))
        or GQ.Data:GetEntryDisplayName(entry) or ("Item " .. entry.itemId)

    self:SetDetailEmpty(false)
    if entry.itemId and GQ.Data and GQ.Data.RequestItemInfo and GQ.Data.IsClientItemMissing
        and not GQ.Data:IsClientItemMissing(entry.itemId)
        and GQ.Data.ItemInfoIsReady and not GQ.Data:ItemInfoIsReady(entry.itemId) then
        GQ.Data:RequestItemInfo(entry.itemId, true)
    end
    local title = itemName:upper()
    if GQ.Data and GQ.Data.SanitizeText then
        title = GQ.Data:SanitizeText(title) or title
    end
    self.frame.detailTitle:SetText(title)
    self.frame.detailTitle:SetTextColor(DETAIL_TEXT_COLOR[1], DETAIL_TEXT_COLOR[2], DETAIL_TEXT_COLOR[3])
    self:LayoutDetailRank(self:HuntDisplayRank(entry), entry)

    local lore = entry.lore
    if self.frame.detailLore then
        if lore and lore ~= "" then
            self.frame.detailLore:SetText(GQ.Data:SanitizeText(GQ.TL(lore)) or lore)
            self.frame.detailLore:Show()
            self.frame.detailHeader:ClearAllPoints()
            self.frame.detailHeader:SetPoint("TOPLEFT", self.frame.detailLore, "BOTTOMLEFT", 0, -12)
        else
            self.frame.detailLore:SetText("")
            self.frame.detailLore:Hide()
            self.frame.detailHeader:ClearAllPoints()
            self.frame.detailHeader:SetPoint("TOPLEFT", self.frame.detailTitle, "BOTTOMLEFT", -self:DetailTitleIconPad(entry), -16)
        end
    end

    local lines, completedLine = self:BuildDetailLines(entry)
    -- The how-to line stays English inside BuildDetailLines (it is searched there).
    if lines[1] then
        lines[1] = GQ.TL(lines[1])
    end
    -- The recipe row sits between the text before the craft skill line and
    -- the text from that line on. The material cost sits under that skill line.
    local function joinLines(list, first, last)
        if not first or not last or last < first then
            return ""
        end
        local parts = {}
        for i = first, last do
            parts[#parts + 1] = list[i]
        end
        local text = table.concat(parts, "\n"):gsub("^\n+", "")
        if GQ.Data and GQ.Data.SanitizeText then
            text = GQ.Data:SanitizeText(text) or text
        end
        return text
    end
    local recipeAt = lines.recipeAt
    local matsAt = lines.matsAt
    local currencyAt = lines.currencyAt
    local last = #lines
    local bodyEnd = last
    if recipeAt then
        bodyEnd = recipeAt - 1
    elseif matsAt then
        bodyEnd = matsAt - 1
    end
    local afterCurrency = ""
    if currencyAt and currencyAt <= bodyEnd then
        local previousEnd = bodyEnd
        bodyEnd = currencyAt - 1
        afterCurrency = joinLines(lines, currencyAt, previousEnd)
    elseif currencyAt and lines.currency and lines.currency.segments then
        -- Honor, marks, and Tarnished Undermine Real are buttons on the cost row.
    elseif currencyAt and lines.currency and lines.currency.lead then
        -- A craft row already splits the body. Keep the price in that text.
        local currency = lines.currency
        local fallback = currency.lead .. " |T" .. (currency.icon or "") .. ":0:0:2:0|t."
        if currencyAt <= last then
            table.insert(lines, currencyAt, fallback)
            if recipeAt and currencyAt <= recipeAt then
                recipeAt = recipeAt + 1
            end
            if matsAt and currencyAt <= matsAt then
                matsAt = matsAt + 1
            end
        else
            lines[#lines + 1] = fallback
        end
        lines.currency = nil
        last = #lines
    end
    local mid, rest = "", ""
    if recipeAt and matsAt then
        mid = joinLines(lines, recipeAt, matsAt - 1)
        rest = joinLines(lines, matsAt, last)
    elseif recipeAt then
        mid = joinLines(lines, recipeAt, last)
    elseif matsAt then
        rest = joinLines(lines, matsAt, last)
    end
    self.frame.detailBody:SetText(joinLines(lines, 1, bodyEnd))
    self:LayoutDetailRecipe(recipeAt and entry.itemId and GQ.CraftRecipes[entry.itemId], mid)
    if lines.auctionCopper then
        self:LayoutDetailMats(lines.matsCost, nil)
        self:LayoutDetailAuction(lines.auctionCopper, rest)
    else
        self:LayoutDetailAuction(nil)
        self:LayoutDetailMats(lines.matsCost, rest)
    end
    self:LayoutDetailCurrency(lines.currency, afterCurrency)

    self:UpdateDetailReward(entry)
    self:LayoutDetailCoords(entry, completedLine)
    self:UpdateDetailScrollHeight()
end

function GQ.Log:SelectHunt(id, scrollToSelection, entryOverride)
    local entry = entryOverride or GQ.Data:GetEntryById(id)
    if not entry then
        return
    end

    local targetTab = "active"
    if self:IsHuntRemoved(entry) then
        targetTab = "removed"
    elseif self:IsEntryObtained(id) then
        targetTab = "completed"
    elseif self:GetListTab() == "tracked" then
        local record = GetHuntRecord(id)
        if record and NormalizeHuntStatus(record.status) == "tracked" then
            targetTab = "tracked"
        end
    end
    if self:GetListTab() ~= targetTab then
        GearQuestForeverDB.ui = GearQuestForeverDB.ui or {}
        GearQuestForeverDB.ui.listTab = targetTab
    end
    if self:GetPageTab() ~= "log" then
        GearQuestForeverDB.ui = GearQuestForeverDB.ui or {}
        GearQuestForeverDB.ui.pageTab = "log"
        self:HideSpecPicker()
        self:ApplyPageTab()
    end

    self.selectedHuntId = id
    self.selectedEntry = entry
    self.scrollListToSelected = scrollToSelection == true

    if entry.slot then
        self:SetSlotCollapsed(GQ.Data:NormalizeSlotName(entry.slot), false)
    end

    self:ApplyEntryDetail(entry)
    self:Refresh()
end

function GQ.Log:EntryShownOnActiveList(entry, slotName)
    if not entry then
        return false
    end
    if self:ShouldHideFromActiveList(entry, slotName) then
        return false
    end
    if self.SourceFilterActive and self:SourceFilterActive() and not self:EntrySourceAllowed(entry) then
        return false
    end
    if not self:EntryMatchesPlayStyle(entry) then
        return false
    end
    if not self:RangedPassesFilter(entry, slotName) then
        return false
    end
    return true
end

function GQ.Log:EntryInWeaponHand(entry, slotName, handKind)
    if self:IsWeaponHandKind(handKind) and handKind ~= "both" then
        return GQ.Data:WeaponFitsStyle(entry, handKind)
    end
    if handKind == "both" then
        return GQ.Data:EntryIsDamagingWeapon(entry)
    end
    if handKind == "main" then
        return GQ.Data:EntryIsMainHandOnly(entry)
    end
    if slotName == "SecondaryHand" then
        return GQ.Data:EntryIsEitherHand(entry)
    end
    return true
end

function GQ.Log:CollectWeaponCategory(slotName, handKind)
    local pool = {}
    for _, entry in ipairs(GQ.Data:GetCandidatesForSlot(slotName) or {}) do
        if self:EntryShownOnActiveList(entry, slotName) and self:EntryInWeaponHand(entry, slotName, handKind) then
            pool[#pool + 1] = entry
        end
    end
    return GQ.Data:TopUniqueEntries(pool, 3)
end

function GQ.Log:ClearWeaponFilterCache()
    -- Style and type only. The weapon pool and every other slot's rank list stay.
    self._weaponFiltered = nil
    self._weaponStyleNow = nil
end

function GQ.Log:WeaponFilterRecord()
    if not GearQuestForeverDB then
        return nil
    end
    GearQuestForeverDB.settings = GearQuestForeverDB.settings or {}
    GearQuestForeverDB.settings.weaponFilter = GearQuestForeverDB.settings.weaponFilter or {}
    local store = GearQuestForeverDB.settings.weaponFilter
    local classFile = (GQ.GetEffectiveClass and GQ:GetEffectiveClass()) or "?"
    local spec = (GQ.GetEffectiveSpec and GQ:GetEffectiveSpec()) or "?"
    -- Simulation keeps its own checks. A warrior filter set while simulating
    -- does not apply to another simulated spec, or after simulation is off.
    local simulating = GQ.IsPreviewEnabled and GQ:IsPreviewEnabled()
    local key = (simulating and "sim:" or "play:") .. classFile .. ":" .. spec
    local rec = store[key]
    if not rec and not simulating then
        local old = store[classFile .. ":" .. spec]
        if type(old) == "table" then
            rec = old
            store[key] = rec
        end
    end
    if not rec then
        rec = {}
        store[key] = rec
    end
    return rec
end

function GQ.Log:CasterBisOffHand()
    if not (GQ.Data and GQ.Data.PairsWeaponWithOffHand and GQ.Data:PairsWeaponWithOffHand()) then
        return nil
    end
    local ctx = self.GetRankCacheKey and self:GetRankCacheKey() or ""
    if self._casterOffBand == ctx then
        return self._casterOffHand
    end
    local pool = {}
    local seen = {}
    local playerLevel = GQ:GetEffectiveLevel() or 1
    for _, key in ipairs(GQ.Data:GetCandidateSlotKeys("SecondaryHand") or {}) do
        for _, entry in ipairs(GQ.Data:GetClassSlotEntryList(key, true) or {}) do
            if entry and entry.id and not seen[entry.id]
                and not entry.healOnly
                and playerLevel >= (entry.minLevel or 1)
                and GQ.Data:ShouldShowEntry(entry)
                and GQ.Data:EntryMatchesPlayer(entry)
                and not GQ.Data:EntryIsDamagingWeapon(entry)
            then
                seen[entry.id] = true
                pool[#pool + 1] = entry
            end
        end
    end
    pool = GQ.Data:FilterToActiveBand(pool) or pool
    local guided = self:GuideOrderedEntries(pool)
    if guided ~= pool then
        local best = guided[1]
        local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
        if classFile and GQ.Data.IsClassExpanded and not GQ.Data:IsClassExpanded(classFile) then
            return best
        end
        self._casterOffBand = ctx
        self._casterOffHand = best
        return best
    end
    -- The one-hand rank adds this off hand. The best score is the partner,
    -- including when a later band stored a weaker piece at rank 1.
    local best
    for i = 1, #pool do
        local entry = pool[i]
        local score = entry.pipelineScore or 0
        local bestScore = best and (best.pipelineScore or 0) or -1
        if not best or score > bestScore then
            best = entry
        end
    end
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    if classFile and GQ.Data.IsClassExpanded and not GQ.Data:IsClassExpanded(classFile) then
        return best
    end
    self._casterOffBand = ctx
    self._casterOffHand = best
    return best
end

-- off is the partner already looked up for a whole pool; false means none.
function GQ.Log:WeaponCompareScore(entry, off)
    local score = entry and entry.pipelineScore or 0
    if not entry or not GQ.Data then
        return score
    end
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    if classFile == "HUNTER" and GQ.Data.DualWieldReady and GQ.Data:DualWieldReady()
        and GQ.Data:EntryIsDamagingWeapon(entry) and not GQ.Data:EntryIsTwoHand(entry)
    then
        local partner = GQ.Data.BestDualWieldPartnerFor and GQ.Data:BestDualWieldPartnerFor(entry)
        if partner and partner.itemId ~= entry.itemId then
            return score + (partner.pipelineScore or 0)
        end
        return score
    end
    if not GQ.Data.PairsWeaponWithOffHand or not GQ.Data:PairsWeaponWithOffHand() then
        return score
    end
    if not GQ.Data:EntryIsDamagingWeapon(entry) or GQ.Data:EntryIsTwoHand(entry) or GQ.Data:EntryIsOffHandOnly(entry) then
        return score
    end
    if off == nil then
        off = self:CasterBisOffHand()
    end
    if not off or off.itemId == entry.itemId then
        return score
    end
    return score + (off.pipelineScore or 0)
end

-- A sort compares each weapon many times. Score each one once.
function GQ.Log:WeaponCompareScoreMap(pool)
    local scores = {}
    local paired = GQ.Data and GQ.Data.PairsWeaponWithOffHand and GQ.Data:PairsWeaponWithOffHand()
    local off = paired and self:CasterBisOffHand() or false
    for i = 1, #pool do
        local entry = pool[i]
        scores[entry] = self:WeaponCompareScore(entry, off)
    end
    return scores
end

function GQ.Log:OffHandPairNote(entry)
    if not entry or not self.WeaponCompareScore then
        return nil
    end
    -- While a two-hander is worn, the arrow on a one-hand piece includes the
    -- other hand it would be worn with. Name that piece.
    if GQ.Data and GQ.Data.ItemCountsAsTwoHand and GQ.Data.EntryIsTwoHand
        and not GQ.Data:EntryIsTwoHand(entry)
        and GQ.Data:ItemCountsAsTwoHand(GQ.Data:EquippedItemId(16)) then
        local slot = GQ.Data:NormalizeSlotName(entry.slot)
        if slot == "MainHand" or slot == "SecondaryHand" then
            local partner
            if slot == "SecondaryHand" and GQ.Data.BestOneHandPartner then
                partner = GQ.Data:BestOneHandPartner()
            elseif GQ.Data.BestOffHandPartner then
                partner = GQ.Data:BestOffHandPartner()
            end
            if partner and partner.itemId ~= entry.itemId then
                local name = (GQ.Data.ShownEntryName and GQ.Data:ShownEntryName(partner))
                    or (GQ.Data.GetEntryDisplayName and GQ.Data:GetEntryDisplayName(partner))
                    or L["the best off-hand"]
                return string.format(L["(only when combined with %s)"], name)
            end
        end
    end
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    if classFile == "HUNTER" and GQ.Data.DualWieldReady and GQ.Data:DualWieldReady()
        and GQ.Data:EntryIsDamagingWeapon(entry) and not GQ.Data:EntryIsTwoHand(entry)
    then
        local partner = GQ.Data:BestDualWieldPartnerFor(entry)
        if partner and partner.itemId ~= entry.itemId then
            local name = (GQ.Data.ShownEntryName and GQ.Data:ShownEntryName(partner))
                or (GQ.Data.GetEntryDisplayName and GQ.Data:GetEntryDisplayName(partner))
                or L["the best off-hand"]
            return string.format(L["(only when combined with %s)"], name)
        end
    end
    if not GQ.Data or not GQ.Data.PairsWeaponWithOffHand or not GQ.Data:PairsWeaponWithOffHand() then
        return nil
    end
    if not GQ.Data:EntryIsDamagingWeapon(entry) or GQ.Data:EntryIsTwoHand(entry) or GQ.Data:EntryIsOffHandOnly(entry) then
        return nil
    end
    local off = self:CasterBisOffHand()
    if not off then
        return nil
    end
    local name = (GQ.Data.ShownEntryName and GQ.Data:ShownEntryName(off))
        or (GQ.Data.GetEntryDisplayName and GQ.Data:GetEntryDisplayName(off))
        or L["the best off-hand"]
    return string.format(L["(only when combined with %s)"], name)
end

function GQ.Log:CollectWeaponPool()
    return GQ:WithContextSnapshot(self.BuildCollectWeaponPool, self)
end

function GQ.Log:BuildCollectWeaponPool()
    local ctx = self.GetRankCacheKey and self:GetRankCacheKey() or ""
    if self._weaponPool and self._weaponPoolBand == ctx then
        return self._weaponPool
    end
    local pool = {}
    local seen = {}
    local playerLevel = GQ:GetEffectiveLevel() or 1
    local equip = GQ.Equip
    local slots = { "MainHand", "SecondaryHand" }
    local function collect()
        for s = 1, #slots do
            local slotName = slots[s]
            -- Each hand keeps the band that contains this level. The off hand
            -- often spans fewer levels than the two-handers. Filtering the two
            -- hands together kept the shorter band and dropped Two-hand.
            local slotPool = {}
            for _, key in ipairs(GQ.Data:GetCandidateSlotKeys(slotName) or {}) do
                for _, entry in ipairs(GQ.Data:GetClassSlotEntryList(key, true) or {}) do
                    if entry and entry.id
                        and not entry.healOnly
                        and GQ.Data:ShouldShowEntry(entry)
                        and GQ.Data:EntryMatchesPlayer(entry)
                        and GQ.Data:EntryIsDamagingWeapon(entry)
                        and not (GQ.Data.DropsTwoHandWeapon and GQ.Data:DropsTwoHandWeapon(entry))
                        and not (GQ.Data.DropsNonDagger and GQ.Data:DropsNonDagger(entry))
                        and (not equip or not equip.EntryMatchesSpec or equip:EntryMatchesSpec(entry))
                        and (not equip or not equip.MeetsRequiredLevel or equip:MeetsRequiredLevel(entry.itemId, playerLevel))
                    then
                        slotPool[#slotPool + 1] = entry
                    end
                end
            end
            slotPool = GQ.Data:FilterToActiveBand(slotPool) or slotPool
            for i = 1, #slotPool do
                local entry = slotPool[i]
                local seenKey = self:RankListSeenKey(entry)
                if seenKey and not seen[seenKey] then
                    seen[seenKey] = true
                    pool[#pool + 1] = entry
                end
            end
        end
    end
    if equip then
        equip:WithoutItemPrime(collect)
    else
        collect()
    end
    -- Both hands are already on the band that contains this level. A band
    -- that starts one level later does not outrank a higher score.
    -- Only Guide Gear replaces that order with the page, for every spec.
    local guided = self:GuideOrderedEntries(pool)
    if guided ~= pool then
        self._weaponPoolBand = ctx
        self._weaponPool = guided
        return guided
    end
    local scores = self:WeaponCompareScoreMap(pool)
    table.sort(pool, function(a, b)
        local scoreA = scores[a]
        local scoreB = scores[b]
        if scoreA ~= scoreB then
            return scoreA > scoreB
        end
        return (a.itemId or 0) < (b.itemId or 0)
    end)
    self._weaponPoolBand = ctx
    self._weaponPool = pool
    return pool
end

function GQ.Log:BestOpenWeaponStyle(pool, hasTwo, hasOne)
    if hasTwo and not hasOne then
        return "two"
    end
    if hasOne and not hasTwo then
        return "one"
    end
    if not hasTwo and not hasOne then
        return GQ.Data:DefaultWeaponStyle()
    end
    local bestTwo, bestOne
    for i = 1, #pool do
        local entry = pool[i]
        local score = self:WeaponCompareScore(entry)
        local two = GQ.Data:WeaponFitsStyle(entry, "two")
        local best = two and bestTwo or nil
        if not two then
            best = bestOne
        end
        if not best or score > best.score then
            best = { score = score }
            if two then
                bestTwo = best
            else
                bestOne = best
            end
        end
    end
    if bestTwo and not bestOne then
        return "two"
    end
    if bestOne and not bestTwo then
        return "one"
    end
    if bestTwo.score >= bestOne.score then
        return "two"
    end
    return "one"
end

function GQ.Log:PreferredWeaponStyle(pool, hasTwo, hasOne)
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    local spec = GQ.Data and GQ.Data.RuleSpec and GQ.Data:RuleSpec()
        or (GQ.GetEffectiveSpec and GQ:GetEffectiveSpec())
    if classFile == "MAGE" or classFile == "PRIEST" or classFile == "WARLOCK" or (classFile == "DRUID" and spec ~= "feral") then
        return self:BestOpenWeaponStyle(pool, hasTwo, hasOne)
    end
    local style = GQ.Data:DefaultWeaponStyle()
    if style == "two" and not hasTwo and hasOne then
        return "one"
    end
    if style == "one" and not hasOne and hasTwo then
        return "two"
    end
    return style
end

function GQ.Log:WeaponStyle()
    if self._weaponStyleNow then
        return self._weaponStyleNow
    end
    local pool = self:CollectWeaponPool()
    local hasTwo, hasOne = false, false
    for i = 1, #pool do
        if GQ.Data:WeaponFitsStyle(pool[i], "two") then
            hasTwo = true
        else
            hasOne = true
        end
    end
    if GQ.Data:UsesTwoHandOnlyWeapons() then
        hasOne = false
    end
    local rec = self:WeaponFilterRecord()
    local style = rec and rec.style
    if style == "two" and not hasTwo and hasOne then
        style = nil
    end
    if style == "one" and (not hasOne or GQ.Data:UsesTwoHandOnlyWeapons()) then
        style = nil
    end
    if style ~= "two" and style ~= "one" then
        style = self:PreferredWeaponStyle(pool, hasTwo, hasOne)
    end
    if style ~= "two" and style ~= "one" then
        style = "two"
    end
    self._weaponStyleNow = style
    return style
end

function GQ.Log:IsWeaponHandKind(handKind)
    return handKind == "two" or handKind == "one" or handKind == "both"
end

function GQ.Log:IsWeaponFilterStyle(style)
    return style == "two" or style == "main" or style == "off"
end

-- A saved "one" checkbox is both hands for a dual-wield spec, and Main Hand
-- only when the off hand is a shield or held item.
function GQ.Log:LegacyOneHandEnables(style)
    if style == "main" then
        return true
    end
    if style == "off" then
        return GQ.Data:CanDualWield() and true or false
    end
    return false
end

function GQ.Log:WeaponStyleEnabled(style)
    if not self:IsWeaponFilterStyle(style) then
        return false
    end
    if GQ.Data.UsesOneHandAndShield and GQ.Data:UsesOneHandAndShield() then
        if style == "two" then
            return false
        end
        -- A saved Two-hand-only filter would leave the weapon list empty.
        if style == "main" then
            local saved = self:WeaponFilterRecord()
            local styles = saved and saved.styles
            if styles and styles.two and not styles.main then
                return true
            end
        end
    end
    local available = self:WeaponStylesAvailable()
    local exists = false
    for i = 1, #available do
        if available[i] == style then
            exists = true
            break
        end
    end
    if not exists then
        return false
    end
    if GQ.Data:UsesTwoHandOnlyWeapons() then
        return style == "two"
    end
    local rec = self:WeaponFilterRecord()
    if rec and rec.styles then
        if rec.styles[style] ~= nil then
            return rec.styles[style] and true or false
        end
        if rec.styles.one ~= nil and rec.styles.main == nil and rec.styles.off == nil and style ~= "two" then
            return rec.styles.one and self:LegacyOneHandEnables(style)
        end
    end
    if GQ.Data.UsesBothWeaponStyles and GQ.Data:UsesBothWeaponStyles() then
        return true
    end
    local saved = rec and rec.style
    if saved == "one" and style ~= "two" then
        return self:LegacyOneHandEnables(style)
    end
    if saved == "two" then
        return style == "two"
    end
    if self:WeaponStyle() == "one" then
        return style ~= "two" and self:LegacyOneHandEnables(style)
    end
    return style == "two"
end

function GQ.Log:WeaponHeaderKind()
    local two = self:WeaponStyleEnabled("two")
    local one = self:WeaponStyleEnabled("main") or self:WeaponStyleEnabled("off")
    if two and one then
        return "both"
    end
    if one then
        return "one"
    end
    return "two"
end

function GQ.Log:WeaponTypeChecked(style, typeId)
    local rec = self:WeaponFilterRecord()
    local byStyle = rec and rec.typesByStyle
    local by = byStyle and byStyle[style]
    if by and by[typeId] ~= nil then
        return by[typeId] and true or false
    end
    -- Types saved under the old combined One-hand box apply to a hand that
    -- has not been changed yet.
    if not by and (style == "main" or style == "off") and byStyle and byStyle.one and byStyle.one[typeId] ~= nil then
        return byStyle.one[typeId] and true or false
    end
    if rec and rec.types and rec.types[typeId] ~= nil then
        local legacy = rec.style
        if legacy ~= "two" and legacy ~= "one" then
            legacy = self:WeaponStyle()
        end
        if legacy == style or (legacy == "one" and (style == "main" or style == "off")) then
            return rec.types[typeId] and true or false
        end
    end
    return true
end

function GQ.Log:WeaponFilterNarrowed()
    local available = self:WeaponStylesForMenu()
    for i = 1, #available do
        local style = available[i]
        if not self:WeaponStyleEnabled(style) then
            return true
        end
        if self:WeaponTypeFilterNarrowed(style) then
            return true
        end
    end
    return false
end

function GQ.Log:WeaponTypeFilterNarrowed(style)
    local available = self:WeaponTypesForStyle(style)
    for i = 1, #available do
        if not self:WeaponTypeChecked(style, available[i]) then
            return true
        end
    end
    return false
end

function GQ.Log:WeaponTypeAllowed(entry, style)
    if not entry then
        return false
    end
    if not style then
        style = GQ.Data:EntryIsTwoHand(entry) and "two" or "main"
    end
    local kind = GQ.Data:WeaponTypeOf(entry)
    if not kind then
        -- An unread type is not a selected type. It stays out once any box is off.
        return not self:WeaponTypeFilterNarrowed(style)
    end
    return self:WeaponTypeChecked(style, kind)
end

function GQ.Log:WeaponPassesFilter(entry)
    if not entry or not GQ.Data:EntryIsDamagingWeapon(entry) then
        return false
    end
    if GQ.Data.DropsTwoHandWeapon and GQ.Data:DropsTwoHandWeapon(entry) then
        return false
    end
    if GQ.Data.DropsNonDagger and GQ.Data:DropsNonDagger(entry) then
        return false
    end
    if GQ.Data:EntryIsTwoHand(entry) then
        if not self:WeaponStyleEnabled("two") then
            return false
        end
        return self:WeaponTypeAllowed(entry, "two")
    end
    -- A One-Hand weapon stays while either hand still allows that type.
    -- Main-hand-only leaves when Main Hand is off. Off-hand-only leaves
    -- when Off Hand is off.
    local hands = { "main", "off" }
    for i = 1, #hands do
        local hand = hands[i]
        if GQ.Data:WeaponCanEquipHand(entry, hand) and self:WeaponStyleEnabled(hand) and self:WeaponTypeAllowed(entry, hand) then
            return true
        end
    end
    return false
end

-- A hand or a type is listed only when a weapon of that kind still passes
-- the source filter and the play style. The weapon filter's own boxes do
-- not hide themselves. Rank numbers stay the full band.
function GQ.Log:WeaponMenuEntryVisible(entry)
    if not entry then
        return false
    end
    if self.EntrySourceAllowed and not self:EntrySourceAllowed(entry) then
        return false
    end
    if self.EntryMatchesPlayStyle and not self:EntryMatchesPlayStyle(entry) then
        return false
    end
    return true
end

function GQ.Log:WeaponTypesForStyle(style)
    local order = { "Dagger", "Sword", "Mace", "Axe", "Fist", "Polearm", "Staff" }
    local seen = {}
    local pool = self:CollectWeaponPool()
    for i = 1, #pool do
        if self:WeaponMenuEntryVisible(pool[i]) and GQ.Data:WeaponCanEquipHand(pool[i], style) then
            local kind = GQ.Data:WeaponTypeOf(pool[i])
            if kind then
                seen[kind] = true
            end
        end
    end
    local out = {}
    for i = 1, #order do
        if seen[order[i]] then
            out[#out + 1] = order[i]
        end
    end
    return out
end

function GQ.Log:WeaponStylesAvailable()
    local ctx = self.GetActiveListCacheContextKey and self:GetActiveListCacheContextKey() or ""
    if self.OnlyGuideGearEnabled and self:OnlyGuideGearEnabled() then
        ctx = ctx .. "|guide"
    end
    if self._weaponStyles and self._weaponStylesBand == ctx then
        return self._weaponStyles
    end
    local pool = self:CollectWeaponPool()
    local hasTwo, hasMain, hasOff = false, false, false
    for i = 1, #pool do
        local entry = pool[i]
        if GQ.Data:WeaponCanEquipHand(entry, "two") then
            hasTwo = true
        end
        if GQ.Data:WeaponCanEquipHand(entry, "main") then
            hasMain = true
        end
        if GQ.Data:WeaponCanEquipHand(entry, "off") then
            hasOff = true
        end
    end
    if GQ.Data.UsesOneHandAndShield and GQ.Data:UsesOneHandAndShield() then
        hasTwo = false
    end
    local out = {}
    if hasTwo then
        out[#out + 1] = "two"
    end
    if hasMain then
        out[#out + 1] = "main"
    end
    if hasOff then
        out[#out + 1] = "off"
    end
    self._weaponStylesBand = ctx
    self._weaponStyles = out
    return out
end

-- Hands shown in the menu. A hand with nothing left after the source filter
-- and the play style is left out. The saved check stays, so the hand comes
-- back the way the player left it. Rank checks still use the full band.
function GQ.Log:WeaponStylesForMenu()
    local ctx = self.GetActiveListCacheContextKey and self:GetActiveListCacheContextKey() or ""
    if self.OnlyGuideGearEnabled and self:OnlyGuideGearEnabled() then
        ctx = ctx .. "|guide"
    end
    if self._weaponMenuStyles and self._weaponMenuStylesBand == ctx then
        return self._weaponMenuStyles
    end
    local pool = self:CollectWeaponPool()
    local hasTwo, hasMain, hasOff = false, false, false
    for i = 1, #pool do
        local entry = pool[i]
        if self:WeaponMenuEntryVisible(entry) then
            if GQ.Data:WeaponCanEquipHand(entry, "two") then
                hasTwo = true
            end
            if GQ.Data:WeaponCanEquipHand(entry, "main") then
                hasMain = true
            end
            if GQ.Data:WeaponCanEquipHand(entry, "off") then
                hasOff = true
            end
        end
    end
    if GQ.Data.UsesOneHandAndShield and GQ.Data:UsesOneHandAndShield() then
        hasTwo = false
    end
    local out = {}
    if hasTwo then
        out[#out + 1] = "two"
    end
    if hasMain then
        out[#out + 1] = "main"
    end
    if hasOff then
        out[#out + 1] = "off"
    end
    self._weaponMenuStylesBand = ctx
    self._weaponMenuStyles = out
    return out
end

function GQ.Log:UnfilteredWeaponList()
    local ctx = self.GetRankCacheKey and self:GetRankCacheKey() or ""
    if self._weaponTrueList and self._weaponTrueBand == ctx then
        return self._weaponTrueList
    end
    local pool = self:CollectWeaponPool()
    local list = {}
    local seenName = {}
    for i = 1, #pool do
        local entry = pool[i]
        local name = (GQ.Data.GetEntryDisplayName and GQ.Data:GetEntryDisplayName(entry)) or ""
        if name == "" or not seenName[name] then
            if name ~= "" then
                seenName[name] = true
            end
            list[#list + 1] = entry
        end
    end
    self._weaponTrueBand = ctx
    self._weaponTrueList = list
    return list
end

function GQ.Log:WeaponTrueRank(entry)
    if not entry then
        return nil
    end
    local list = self:UnfilteredWeaponList()
    local suffix = entry.suffix or ""
    for i = 1, #list do
        local row = list[i]
        if row == entry or row.id == entry.id
            or (row.itemId == entry.itemId and (row.suffix or "") == suffix and row.minLevel == entry.minLevel) then
            return i
        end
    end
    return nil
end

function GQ.Log:WeaponShownInHunt(entry)
    if not self:WeaponPassesFilter(entry) then
        return false
    end
    if self.EntrySourceAllowed and not self:EntrySourceAllowed(entry) then
        return false
    end
    if self.EntryMatchesPlayStyle and not self:EntryMatchesPlayStyle(entry) then
        return false
    end
    local slotName = (GQ.Data.NormalizeSlotName and GQ.Data:NormalizeSlotName(entry.slot)) or "MainHand"
    if self:EntryHiddenFromActiveFast(entry, slotName) then
        return false
    end
    return true
end

function GQ.Log:FilteredWeaponEntries()
    if self._weaponFiltered then
        return self._weaponFiltered
    end
    local pool = self:CollectWeaponPool()
    local picked = {}
    local seenName = {}
    local limit = self:HuntsPerSlot()
    for i = 1, #pool do
        if #picked >= limit then
            break
        end
        local entry = pool[i]
        if self:WeaponShownInHunt(entry) and not self:EntryRankWorseThanWorn(entry, "MainHand") then
            local name = (GQ.Data.GetEntryDisplayName and GQ.Data:GetEntryDisplayName(entry)) or ""
            if name == "" or not seenName[name] then
                if name ~= "" then
                    seenName[name] = true
                end
                picked[#picked + 1] = entry
            end
        end
    end
    self._weaponFiltered = picked
    return picked
end

function GQ.Log:HeldOffHandEntries()
    -- Fury, a rogue, and a hunter wear a weapon in the off hand. That weapon
    -- is on the Weapons list. The shield section stays for a shield spec.
    if GQ.Data and GQ.Data.CanDualWield and GQ.Data:CanDualWield() then
        return {}
    end
    local ctx = self.GetRankCacheKey and self:GetRankCacheKey() or ""
    if self._heldOffHand and self._heldOffBand == ctx then
        return self._heldOffHand
    end
    local pool = {}
    local seen = {}
    local playerLevel = GQ:GetEffectiveLevel() or 1
    for _, key in ipairs(GQ.Data:GetCandidateSlotKeys("SecondaryHand") or {}) do
        for _, entry in ipairs(GQ.Data:GetClassSlotEntryList(key, true) or {}) do
            if entry and entry.id and not seen[entry.id]
                and not entry.healOnly
                and playerLevel >= (entry.minLevel or 1)
                and not GQ.Data:EntryIsDamagingWeapon(entry)
                and self:EntrySourceAllowed(entry)
                and self:EntryMatchesPlayStyle(entry)
                and not self:EntryHiddenFromActiveFast(entry, "SecondaryHand")
                and GQ.Data:ShouldShowEntry(entry)
                and GQ.Data:EntryMatchesPlayer(entry)
            then
                seen[entry.id] = true
                pool[#pool + 1] = entry
            end
        end
    end
    pool = GQ.Data:FilterToActiveBand(pool) or pool
    local guided = self:GuideOrderedEntries(pool)
    if guided == pool then
        table.sort(pool, function(a, b)
            local scoreA = a.pipelineScore or 0
            local scoreB = b.pipelineScore or 0
            if scoreA ~= scoreB then
                return scoreA > scoreB
            end
            return (a.itemId or 0) < (b.itemId or 0)
        end)
    else
        pool = guided
    end
    local picked = {}
    local seenName = {}
    local limit = self:HuntsPerSlot()
    for i = 1, #pool do
        if #picked >= limit then
            break
        end
        local entry = pool[i]
        if not self:EntryRankWorseThanWorn(entry, "SecondaryHand") then
            local name = (GQ.Data.GetEntryDisplayName and GQ.Data:GetEntryDisplayName(entry)) or ""
            if name == "" or not seenName[name] then
                if name ~= "" then
                    seenName[name] = true
                end
                picked[#picked + 1] = entry
            end
        end
    end
    -- A class that is still loading has an empty slot list. Caching that
    -- empty list kept the Off Hand section blank after the data arrived.
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    if classFile and GQ.Data.IsClassExpanded and not GQ.Data:IsClassExpanded(classFile) then
        return picked
    end
    self._heldOffBand = ctx
    self._heldOffHand = picked
    return picked
end

function GQ.Log:ToggleWeaponStyle(style)
    local rec = self:WeaponFilterRecord()
    if not rec or not self:IsWeaponFilterStyle(style) then
        return
    end
    local now = {
        two = self:WeaponStyleEnabled("two"),
        main = self:WeaponStyleEnabled("main"),
        off = self:WeaponStyleEnabled("off"),
    }
    now[style] = not now[style]
    rec.styles = now
    rec.style = nil
    self:ClearWeaponFilterCache()
    if GQ.Data.ClearTopUpgradeCache then
        GQ.Data:ClearTopUpgradeCache()
    end
    self._reopenWeaponMenu = true
    self:Refresh()
    if GQ.Indicator and GQ.Indicator.ScheduleRebuildCache then
        GQ.Indicator:ScheduleRebuildCache()
    end
end

function GQ.Log:ToggleWeaponType(typeId, style)
    local rec = self:WeaponFilterRecord()
    if not rec or not self:IsWeaponFilterStyle(style) then
        return
    end
    rec.typesByStyle = rec.typesByStyle or {}
    local map = rec.typesByStyle[style]
    if not map then
        map = {}
        local available = self:WeaponTypesForStyle(style)
        for i = 1, #available do
            map[available[i]] = self:WeaponTypeChecked(style, available[i])
        end
        rec.typesByStyle[style] = map
    end
    if map[typeId] == nil then
        map[typeId] = true
    end
    map[typeId] = not map[typeId]
    self:ClearWeaponFilterCache()
    if GQ.Data.ClearTopUpgradeCache then
        GQ.Data:ClearTopUpgradeCache()
    end
    self._reopenWeaponMenu = true
    self:Refresh()
    if GQ.Indicator and GQ.Indicator.ScheduleRebuildCache then
        GQ.Indicator:ScheduleRebuildCache()
    end
end

function GQ.Log:HunterRangedFilter()
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    return classFile == "HUNTER"
end

function GQ.Log:RangedTypesAvailable()
    local order = { "Bow", "Gun", "Crossbow" }
    local seen = {}
    local list = self:GetSlotRankList("Ranged")
    for i = 1, list and #list or 0 do
        if self:WeaponMenuEntryVisible(list[i]) then
            local kind = GQ.Data.RangedTypeOf and GQ.Data:RangedTypeOf(list[i])
            if kind then
                seen[kind] = true
            end
        end
    end
    local out = {}
    for i = 1, #order do
        if seen[order[i]] then
            out[#out + 1] = order[i]
        end
    end
    return out
end

function GQ.Log:RangedTypeChecked(typeId)
    local rec = self:WeaponFilterRecord()
    local map = rec and rec.ranged
    if map and map[typeId] ~= nil then
        return map[typeId] and true or false
    end
    return true
end

function GQ.Log:RangedFilterNarrowed()
    if not self:HunterRangedFilter() then
        return false
    end
    local available = self:RangedTypesAvailable()
    for i = 1, #available do
        if not self:RangedTypeChecked(available[i]) then
            return true
        end
    end
    return false
end

function GQ.Log:RangedPassesFilter(entry, slotName)
    if not self:HunterRangedFilter() then
        return true
    end
    local slot = slotName or (entry and GQ.Data.NormalizeSlotName and GQ.Data:NormalizeSlotName(entry.slot))
    if slot ~= "Ranged" then
        return true
    end
    if not self:RangedFilterNarrowed() then
        return true
    end
    local kind = GQ.Data.RangedTypeOf and GQ.Data:RangedTypeOf(entry)
    if not kind then
        return false
    end
    return self:RangedTypeChecked(kind)
end

function GQ.Log:ToggleRangedType(typeId)
    local rec = self:WeaponFilterRecord()
    if not rec or not self:HunterRangedFilter() then
        return
    end
    rec.ranged = rec.ranged or {}
    if rec.ranged[typeId] == nil then
        rec.ranged[typeId] = true
    end
    rec.ranged[typeId] = not rec.ranged[typeId]
    if GQ.Data.ClearTopUpgradeCache then
        GQ.Data:ClearTopUpgradeCache()
    end
    self._reopenRangedMenu = true
    self:Refresh()
    if GQ.Indicator and GQ.Indicator.ScheduleRebuildCache then
        GQ.Indicator:ScheduleRebuildCache()
    end
end

function GQ.Log:EnsureWeaponMenu()
    if self.weaponMenu then
        return self.weaponMenu
    end
    local menu = CreateFrame("Frame", "GearQuestWeaponMenu", self.frame or UIParent, "BackdropTemplate")
    menu:SetFrameStrata("TOOLTIP")
    menu:SetFrameLevel(50)
    menu:EnableMouse(true)
    menu:SetClampedToScreen(true)
    menu:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    if menu.SetBackdropColor then
        menu:SetBackdropColor(0.07, 0.06, 0.05, 1)
    end
    if menu.SetBackdropBorderColor then
        menu:SetBackdropBorderColor(0.78, 0.72, 0.58, 1)
    end
    menu.checks = {}
    local catcher = CreateFrame("Frame", nil, UIParent)
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("FULLSCREEN_DIALOG")
    catcher:EnableMouse(true)
    catcher:Hide()
    catcher:SetScript("OnMouseDown", function()
        menu:Hide()
    end)
    menu.catcher = catcher
    menu:SetScript("OnShow", function(self)
        self:SetFrameStrata("TOOLTIP")
        self:SetFrameLevel(80)
        if self.catcher then
            self.catcher:SetFrameLevel(self:GetFrameLevel() - 1)
            self.catcher:Show()
        end
    end)
    menu:SetScript("OnHide", function(self)
        if self.catcher then
            self.catcher:Hide()
        end
    end)
    menu:Hide()
    self.weaponMenu = menu
    return menu
end

function GQ.Log:FillWeaponMenu()
    local menu = self:EnsureWeaponMenu()
    local styles = self:WeaponStylesForMenu()
    local lines = {}
    for i = 1, #styles do
        local styleId = styles[i]
        lines[#lines + 1] = { kind = "style", id = styleId, style = styleId, indent = 0 }
        local types = self:WeaponTypesForStyle(styleId)
        for t = 1, #types do
            lines[#lines + 1] = { kind = "type", id = types[t], style = styleId, indent = 18 }
        end
    end
    local width = 168
    for i = 1, #lines do
        local check = menu.checks[i]
        if not check then
            check = CreateFrame("CheckButton", nil, menu, "UICheckButtonTemplate")
            check:SetSize(22, 22)
            check.label = check:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            check.label:SetPoint("LEFT", check, "RIGHT", 2, 0)
            check.label:SetJustifyH("LEFT")
            check:SetScript("OnClick", function(self)
                local log = _G.GearQuest and _G.GearQuest.Log
                if not log then
                    return
                end
                if self.kind == "style" then
                    log:ToggleWeaponStyle(self.choiceId)
                elseif self.kind == "ranged" then
                    log:ToggleRangedType(self.choiceId)
                else
                    log:ToggleWeaponType(self.choiceId, self.styleId)
                end
            end)
            menu.checks[i] = check
        end
        local line = lines[i]
        check.kind = line.kind
        check.choiceId = line.id
        check.styleId = line.style
        local indent = line.indent or 0
        local name
        local checked
        if line.kind == "style" then
            if line.id == "two" then
                name = L["Two-hand"]
            elseif line.id == "main" then
                name = L["Main Hand"]
            elseif line.id == "off" then
                name = L["Off Hand"]
            else
                name = line.id
            end
            checked = self:WeaponStyleEnabled(line.id)
            check.label:SetTextColor(1, 0.82, 0)
        else
            name = (line.id == "Fist") and L["Fist Weapon"] or line.id
            checked = self:WeaponTypeChecked(line.style, line.id)
            if self:WeaponStyleEnabled(line.style) then
                check.label:SetTextColor(1, 1, 1)
            else
                check.label:SetTextColor(0.55, 0.55, 0.55)
            end
        end
        check.label:SetText(L[name])
        check:SetChecked(checked)
        check:ClearAllPoints()
        check:SetPoint("TOPLEFT", menu, "TOPLEFT", 8 + indent, -8 - ((i - 1) * 20))
        local rowWidth = 36 + indent + (check.label:GetStringWidth() or 60)
        if rowWidth > width then
            width = rowWidth
        end
        check:SetHitRectInsets(0, -((check.label:GetStringWidth() or 60) + 12), -1, -1)
        check:Show()
    end
    for i = #lines + 1, #menu.checks do
        menu.checks[i]:Hide()
    end
    menu:SetSize(width + 12, 16 + (math.max(#lines, 1) * 20))
end

function GQ.Log:ShowWeaponMenu(anchor)
    if not anchor then
        return
    end
    local menu = self:EnsureWeaponMenu()
    self:FillWeaponMenu()
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", -4, -2)
    menu:Show()
end

function GQ.Log:FillRangedMenu()
    local menu = self:EnsureWeaponMenu()
    local types = self:RangedTypesAvailable()
    local width = 140
    for i = 1, #types do
        local check = menu.checks[i]
        if not check then
            check = CreateFrame("CheckButton", nil, menu, "UICheckButtonTemplate")
            check:SetSize(22, 22)
            check.label = check:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            check.label:SetPoint("LEFT", check, "RIGHT", 2, 0)
            check.label:SetJustifyH("LEFT")
            check:SetScript("OnClick", function(self)
                local log = _G.GearQuest and _G.GearQuest.Log
                if not log then
                    return
                end
                if self.kind == "style" then
                    log:ToggleWeaponStyle(self.choiceId)
                elseif self.kind == "ranged" then
                    log:ToggleRangedType(self.choiceId)
                else
                    log:ToggleWeaponType(self.choiceId, self.styleId)
                end
            end)
            menu.checks[i] = check
        end
        local typeId = types[i]
        check.kind = "ranged"
        check.choiceId = typeId
        check.styleId = nil
        check.label:SetText(L[typeId])
        check.label:SetTextColor(1, 1, 1)
        check:SetChecked(self:RangedTypeChecked(typeId))
        check:ClearAllPoints()
        check:SetPoint("TOPLEFT", menu, "TOPLEFT", 8, -8 - ((i - 1) * 20))
        local rowWidth = 36 + (check.label:GetStringWidth() or 60)
        if rowWidth > width then
            width = rowWidth
        end
        check:SetHitRectInsets(0, -((check.label:GetStringWidth() or 60) + 12), -1, -1)
        check:Show()
    end
    for i = #types + 1, #menu.checks do
        menu.checks[i]:Hide()
    end
    menu:SetSize(width + 12, 16 + (math.max(#types, 1) * 20))
end

function GQ.Log:ShowRangedMenu(anchor)
    if not anchor then
        return
    end
    local menu = self:EnsureWeaponMenu()
    self:FillRangedMenu()
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", -4, -2)
    menu:Show()
end

function GQ.Log:ToggleRangedMenu(anchor)
    local menu = self:EnsureWeaponMenu()
    if menu:IsShown() then
        menu:Hide()
        return
    end
    self:ShowRangedMenu(anchor)
end

function GQ.Log:ToggleWeaponMenu(anchor)
    local menu = self:EnsureWeaponMenu()
    if menu:IsShown() then
        menu:Hide()
        return
    end
    self:ShowWeaponMenu(anchor)
end

function GQ.Log:AppendListedEntries(layoutRows, entries, slotName)
    for _, entry in ipairs(entries) do
        layoutRows[#layoutRows + 1] = { type = "item", slotName = slotName, entry = entry }
    end
end

function GQ.Log:Refresh()
    self._wornRankFloor = nil
    self._armorTypesKey = nil
    self._statTypesKey = nil
    self._statTypesExamined = nil
    if self:HideLowerRanksEnabled() then
        self._weaponFiltered = nil
        self._heldOffHand = nil
        self._heldOffBand = nil
    end
    if self:GetPageTab() == "lookup" then
        self:RefreshLookup()
        if GQ.Custom and GQ.Custom.NoteListPainted then
            GQ.Custom:NoteListPainted()
        end
        return
    end
    local tab = self:GetListTab()
    if self._refreshPainting then
        self._refreshPainting = nil
    elseif tab == "active" and not self:RankListsReady() and C_Timer and C_Timer.After and self.frame then
        self:UpdateTabVisuals()
        self:UpdateFooterButtons()
        self:UpdateContextStatus()
        self:ScheduleRankListWarm()
        return
    end
    self:HideSpecPicker()
    self:UpdateLogScene()
    self:EnsureActiveListCaches()
    self:ClearWeaponFilterCache()

    local classFile = GQ:GetEffectiveClass()
    local slots = GQ.Data:GetSlotsForClass(classFile)
    local layoutRows = {}
    local rowIndex = 0
    local yOffset = 0
    local selectedLayoutIndex
    local tab = self:GetListTab()

    self:UpdateTabVisuals()
    self:UpdateFooterButtons()
    self:UpdateContextStatus()

    if tab == "completed" then
        local anyCompleted = false

        for _, slotName in ipairs(slots) do
            local completed = self:GetCompletedSlotListEntries(slotName)
            if #completed > 0 then
                anyCompleted = true
                table.insert(layoutRows, { type = "header", slotName = slotName })

                if not self:IsSlotCollapsed(slotName, completed) then
                    for _, entry in ipairs(completed) do
                        table.insert(layoutRows, { type = "item", slotName = slotName, entry = entry })
                    end
                end
            end
        end

        if not anyCompleted then
            table.insert(layoutRows, { type = "empty_all" })
        end
    elseif tab == "removed" then
        local anyRemoved = false

        for _, slotName in ipairs(slots) do
            local removed = self:GetRemovedSlotListEntries(slotName)
            if #removed > 0 then
                anyRemoved = true
                table.insert(layoutRows, { type = "header", slotName = slotName })

                if not self:IsSlotCollapsed(slotName, removed) then
                    for _, entry in ipairs(removed) do
                        table.insert(layoutRows, { type = "item", slotName = slotName, entry = entry })
                    end
                end
            end
        end

        if not anyRemoved then
            table.insert(layoutRows, { type = "empty_all" })
        end
    elseif tab == "tracked" then
        local bySlot = {}
        local tracked = (GQ.Tracker and GQ.Tracker.GetTrackedEntries and GQ.Tracker:GetTrackedEntries()) or {}
        for i = 1, #tracked do
            local entry = tracked[i]
            local slotName = entry.slot and GQ.Data:NormalizeSlotName(entry.slot)
            if slotName then
                local list = bySlot[slotName]
                if not list then
                    list = {}
                    bySlot[slotName] = list
                end
                list[#list + 1] = entry
            end
        end
        local seen = {}
        local anyTracked = false
        local function addSlot(slotName)
            local list = bySlot[slotName]
            if not list or #list == 0 or seen[slotName] then
                return
            end
            seen[slotName] = true
            anyTracked = true
            table.insert(layoutRows, { type = "header", slotName = slotName })
            if not self:IsSlotCollapsed(slotName, list) then
                for _, entry in ipairs(list) do
                    table.insert(layoutRows, { type = "item", slotName = slotName, entry = entry })
                end
            end
        end
        for _, slotName in ipairs(slots) do
            addSlot(slotName)
        end
        for slotName in pairs(bySlot) do
            addSlot(slotName)
        end
        if not anyTracked then
            table.insert(layoutRows, { type = "empty_all" })
        end
    else
        for _, slotName in ipairs(slots) do
            if slotName == "MainHand" then
                local handKind = self:WeaponHeaderKind()
                local weapons = self:FilteredWeaponEntries()
                table.insert(layoutRows, { type = "header", slotName = "MainHand", label = "Weapons", handKind = handKind })
                if #weapons > 0 and not self:IsSlotCollapsed("MainHand", weapons) then
                    for _, entry in ipairs(weapons) do
                        table.insert(layoutRows, { type = "item", slotName = "MainHand", entry = entry, handKind = handKind })
                    end
                end
            elseif slotName == "SecondaryHand" then
                if not GQ.Data:UsesTwoHandOnlyWeapons() then
                    local held = self:HeldOffHandEntries()
                    if #held > 0 or GQ.Data:OffHandShowsShieldOrHeld() then
                        table.insert(layoutRows, { type = "header", slotName = "SecondaryHand" })
                        if #held > 0 and not self:IsSlotCollapsed("SecondaryHand", held) then
                            self:AppendListedEntries(layoutRows, held, "SecondaryHand")
                        end
                    end
                end
            else
                local upgrades = self:GetActiveSlotListEntries(slotName)
                local armorSlot = GQ.Equip and GQ.Equip.SlotUsesArmorSubclass and GQ.Equip:SlotUsesArmorSubclass(slotName)
                if #upgrades > 0 or not armorSlot or not self:ArmorFilterNarrowed() then
                table.insert(layoutRows, { type = "header", slotName = slotName })

                if #upgrades > 0 and not self:IsSlotCollapsed(slotName, upgrades) then
                    for _, entry in ipairs(upgrades) do
                        table.insert(layoutRows, { type = "item", slotName = slotName, entry = entry })
                    end
                end
                end
            end
        end
    end

    self:UpdateHuntAdvice(layoutRows, tab)
    self:UpdateCollapseAllButton()

    for i, spec in ipairs(layoutRows) do
        if spec.entry then
            PrimeListEntryItemInfo(spec.entry)
        end
        if not self.listRows[i] then
            self.listRows[i] = self:CreateListRow(i)
        end
        local ok, err = pcall(self.ConfigureRow, self, self.listRows[i], yOffset, spec.type, spec.slotName, spec.entry, spec.label, spec.handKind)
        if not ok then
            GQ:Chat(L["|cffff0000GearQuest row error:|r "] .. tostring(err))
        end
        if self.selectedHuntId and spec.entry and spec.type == "item" then
            local selected = spec.entry.id == self.selectedHuntId
            if not selected and self.selectedEntry then
                local entryKey = GQ.Data:EntryListKey(spec.entry)
                local selectedKey = GQ.Data:EntryListKey(self.selectedEntry)
                selected = entryKey and selectedKey and entryKey == selectedKey
            end
            if selected then
                selectedLayoutIndex = i
            end
        end
        yOffset = yOffset + (self.listRows[i]._listHeight or ROW_HEIGHT)
        if spec.type == "item" then
            yOffset = yOffset + (self.HUNT_ROW_GAP or 4)
        end
        rowIndex = i
    end

    for i = rowIndex + 1, #self.listRows do
        self.listRows[i]:Hide()
    end

    if self._reopenRangedMenu then
        self._reopenRangedMenu = nil
        for i = 1, #self.listRows do
            local row = self.listRows[i]
            if row:IsShown() and row.slotName == "Ranged" and row.weaponArrow and row.weaponArrow:IsShown() then
                self:ShowRangedMenu(row.weaponArrow)
                break
            end
        end
    elseif self._reopenWeaponMenu then
        self._reopenWeaponMenu = nil
        for i = 1, #self.listRows do
            local row = self.listRows[i]
            if row:IsShown() and row.slotName ~= "Ranged" and row.weaponArrow and row.weaponArrow:IsShown() then
                self:ShowWeaponMenu(row.weaponArrow)
                break
            end
        end
    elseif self._reopenStatMenu then
        self._reopenStatMenu = nil
        if self.weaponMenu then
            self.weaponMenu:Hide()
        end
        if self.frame and self.frame.statFilterBtn then
            self:ShowStatMenu(self.frame.statFilterBtn)
        end
    elseif self._reopenArmorMenu then
        self._reopenArmorMenu = nil
        if self.weaponMenu then
            self.weaponMenu:Hide()
        end
        if self.frame and self.frame.armorTypeBtn then
            self:ShowArmorMenu(self.frame.armorTypeBtn)
        end
    elseif self.weaponMenu then
        self.weaponMenu:Hide()
    end
    if self.armorMenu and self.armorMenu:IsShown() then
        self.armorMenu:SetFrameStrata("FULLSCREEN_DIALOG")
        self.armorMenu:SetFrameLevel(400)
        if self.armorMenu.Raise then
            self.armorMenu:Raise()
        end
    end

    self.frame.scrollChild:SetHeight(math.max(yOffset, 1))
    UpdateScrollChildRect(self.frame.scroll)

    ConfigurePanelScrollBar(self.frame.scroll)
    self:UpdateDetailScrollHeight()
    LayoutDetailScroll(self.frame)
    self:ApplyPageTab()
    self:ClampListRowMouse()
    if GQ.Custom and GQ.Custom.NoteListPainted then
        GQ.Custom:NoteListPainted()
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0, function()
            if GQ.Log and GQ.Log.ClampListRowMouse then
                GQ.Log:ClampListRowMouse()
            end
        end)
    end

    if self.scrollListToSelected and selectedLayoutIndex then
        local layoutIndex = selectedLayoutIndex
        self.scrollListToSelected = false
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                if self.frame and self.frame:IsShown() then
                    self:ScrollListToRow(layoutIndex)
                end
            end)
        else
            self:ScrollListToRow(layoutIndex)
        end
    end

    if self.selectedHuntId then
        local record = GetHuntRecord(self.selectedHuntId)
        local entry = self.selectedEntry or GQ.Data:GetEntryById(self.selectedHuntId)
        local status = record and NormalizeHuntStatus(record.status)
        local clearSelection = false

        if not entry then
            clearSelection = true
        elseif tab == "completed" and status ~= "completed" and not self:IsEntryObtained(self.selectedHuntId) then
            clearSelection = true
        elseif tab == "removed" and not self:IsHuntRemoved(entry) then
            clearSelection = true
        elseif tab == "tracked" and status ~= "tracked" then
            clearSelection = true
        elseif tab == "active" and (status == "completed" or self:IsHuntRemoved(entry)) then
            clearSelection = true
        elseif tab == "active" and not self:EntrySourceAllowed(entry) then
            clearSelection = true
        elseif tab == "active" and not self:EntryMatchesPlayStyle(entry) then
            clearSelection = true
        elseif tab == "active" and not self:ArmorPassesFilter(entry) then
            clearSelection = true
        elseif tab == "active" and not self:StatPassesFilter(entry) then
            clearSelection = true
        end

        if clearSelection then
            self.selectedHuntId = nil
            self.selectedEntry = nil
            self:ClearDetail()
        end
    end
end

function GQ.Log:ClampListRowMouse()
    local scroll = self.frame and self.frame.scroll
    if not scroll or not self.listRows then
        return
    end
    local scrollTop = scroll:GetTop()
    local scrollBottom = scroll:GetBottom()
    if not scrollTop or not scrollBottom then
        return
    end
    for _, row in ipairs(self.listRows) do
        if row:IsShown() and row.EnableMouse then
            local rowTop = row:GetTop()
            local rowBottom = row:GetBottom()
            local overlaps = rowTop and rowBottom and rowBottom < scrollTop and rowTop > scrollBottom
            row:EnableMouse(overlaps and true or false)
            if overlaps and row.SetHitRectInsets then
                row:SetHitRectInsets(0, 0, math.max(0, rowTop - scrollTop), math.max(0, scrollBottom - rowBottom))
            end
        end
    end
end

-- The log sits on DIALOG, above the profession book. List rows also stick out
-- of the scroll and keep taking clicks. Drop both while that book is open.
function GQ.Log:ReleaseMouseForGameUI()
    if self._specPickerCatcher then
        self._specPickerCatcher:Hide()
    end
    local orphan = _G.GearQuestSpecPickerCatcher
    if orphan and orphan.IsShown and orphan:IsShown() then
        orphan:Hide()
    end
    local frame = self.frame
    if frame and frame:IsShown() then
        if frame.SetFrameStrata then
            frame:SetFrameStrata("MEDIUM")
        end
        if frame.SetFrameLevel then
            frame:SetFrameLevel(1)
        end
        local rail = frame.sideTabRail
        if rail and rail.SetFrameStrata then
            rail:SetFrameStrata("MEDIUM")
        end
    end
    self:ClampListRowMouse()
    self:RefreshProfessionBranch()
end

function GQ.Log:WindowScale()
    local settings = GearQuestForeverDB and GearQuestForeverDB.settings
    local percent = settings and tonumber(settings.windowScalePercent)
    if not percent and settings and settings.largeWindow then
        percent = 150
    end
    percent = math.floor((tonumber(percent) or 100) + 0.5)
    if percent < 100 then
        percent = 100
    elseif percent > 150 then
        percent = 150
    end
    return percent / 100
end

function GQ.Log:ApplyWindowScale()
    local scale = self:WindowScale()
    local frame = self.frame
    if frame and frame.SetScale then
        frame:SetScale(scale)
        if frame.SetClampedToScreen then
            frame:SetClampedToScreen(true)
        end
    end
    -- Filter, its flyouts, the weapon filter, the spec picker, and Play style
    -- are children of the log, so they use this scale. The (i) list is not.
    local rank = self.slotRankPanel
    if rank and rank.SetScale then
        rank:SetScale(scale)
    end
end

function GQ.Log:Show()
    if not self.frame then
        return
    end

    self:ApplyWindowScale()
    ApplyModernChrome(self.frame)
    ApplyParchmentBackground(self.frame.detailBg)
    self:LayoutMainWindow(self.frame)
    LayoutDetailScroll(self.frame)
    BringLogWindowToFront(self.frame)
    self.frame:Show()
    if self:GetPageTab() == "simulator" then
        self:SeedSimulatorFromCharacter()
        self:RefreshSimulator()
    end
    if GQ.Custom and GQ.Custom.EnsureBuilt and GQ.GetEffectiveClass and GQ.GetEffectiveSpec then
        local classFile = GQ:GetEffectiveClass()
        local specId = GQ:GetEffectiveSpec()
        if classFile and specId and GQ.Custom:Get(classFile, specId) then
            GQ.Custom:EnsureBuilt(classFile, specId)
        end
    end
    if GQ.Custom and GQ.Custom.ShowWorking and (GQ.Custom._job or GQ.Custom._awaitList) then
        GQ.Custom:ShowWorking()
    end
    self:LayoutSideTabs(self.frame)
    self:EnsureCoordinateWatch()

    local refreshOk, refreshErr = pcall(function()
        self:Refresh()
    end)
    if not refreshOk then
        GQ:Chat(L["|cffff0000GearQuest log error:|r "] .. tostring(refreshErr))
    end

    self:ScheduleAutoCompletionCheck()
    if self.GamepadAcquire then
        self:GamepadAcquire()
    end
    if GQ.PortraitGuide and GQ.PortraitGuide.OnLogShown then
        GQ.PortraitGuide:OnLogShown(self.frame)
    end
end

function GQ.Log:LookupClassName()
    local classFile = GQ.GetEffectiveClass and GQ:GetEffectiveClass()
    local name = classFile
    if GQ.Preview and GQ.Preview.FormatClassName and classFile then
        name = GQ.Preview:FormatClassName(classFile)
    elseif classFile then
        name = classFile:sub(1, 1) .. classFile:sub(2):lower()
    end
    return name or L["this class"], classFile
end

function GQ.Log:LookupSpecLabel(entry, classFile)
    local specId
    if entry and entry.specs then
        for id in pairs(entry.specs) do
            specId = id
            break
        end
    end
    if not specId then
        return L["All specs"]
    end
    local options = GQ.Spec and GQ.Spec.GetOptions and GQ.Spec:GetOptions(classFile)
    if options then
        for i = 1, #options do
            if options[i].id == specId then
                return options[i].label or specId
            end
        end
    end
    return specId
end

function GQ.Log:LookupFactionLabel(entry)
    local factions = entry and entry.factions
    if not factions then
        return "both"
    end
    local alliance = factions.Alliance
    local horde = factions.Horde
    if alliance and horde then
        return "both"
    end
    if alliance then
        return "Alliance"
    end
    if horde then
        return "Horde"
    end
    return "both"
end

function GQ.Log:LookupDisplayName(entry, useClient)
    local base = entry and entry.name
    if (not base or base == "") and entry and entry.itemId and GQ.Data and GQ.Data.GetItemFact then
        local fact = GQ.Data:GetItemFact(entry.itemId)
        base = fact and fact.name
    end
    -- A selected language wins over the client, so an English client still
    -- shows the pack's name. The index skips the client: asking it for every
    -- catalog item floods the server.
    local clientName = useClient and entry and entry.itemId and GQ.Data and GQ.Data.GetItemDisplayName
        and GQ.Data:GetItemDisplayName(entry.itemId)
    local localized = entry and GQ.Data and GQ.Data.LocaleItemName and entry.itemId
        and GQ.Data:LocaleItemName(entry.itemId)
    if not localized and entry and GQ.LocaleActive and GQ.LocaleItemNames then
        localized = GQ.LocaleItemNames[entry.itemId]
    end
    if localized and localized ~= "" then
        base = localized
    elseif clientName and clientName ~= "" then
        base = clientName
    elseif not base or base == "" then
        base = "Item " .. tostring(entry and entry.itemId or "?")
    else
        base = GQ.TN("item", base)
    end
    local suffix = entry and entry.suffix
    if suffix and suffix ~= "" then
        return base .. " " .. L[(tostring(suffix):gsub("^%s+", ""))]
    end
    return base
end

-- The data's own name, so an English search still finds the item.
function GQ.Log:LookupEnglishName(entry)
    local name = entry.name
    local data = GQ.Data
    if (not name or name == "") and data and entry.itemId then
        local fact = data.GetItemFact and data:GetItemFact(entry.itemId)
        local audit = data.GetForeverAudit and data:GetForeverAudit(entry.itemId)
        name = (fact and fact.name) or (audit and audit.name)
    end
    return name and name ~= "" and GQ.FoldText(name) or nil
end

-- The catalog is every level band for the class. Walking it on the search
-- click froze the frame. Two thousand rows a frame stays inside the budget.
function GQ.Log:EnsureLookupIndex(classFile, onReady)
    local data = GQ.Data
    local generation = data._entryGeneration or 0
    if
        self._lookupIndex
        and self._lookupIndexClass == classFile
        and not self._lookupBuild
        and self._lookupIndexGeneration == generation
    then
        if onReady then
            onReady()
        end
        return
    end
    self._lookupReady = self._lookupReady or {}
    if onReady then
        self._lookupReady[#self._lookupReady + 1] = onReady
    end
    if self._lookupBuild and self._lookupBuild.classFile == classFile then
        return
    end
    data:EnsureClassLoaded(classFile)
    data:ReleaseDetachedEntries()
    data:SetCatalogLookupClass(classFile)
    local own = data:NewCatalogCursor(classFile, nil, data._lookupHasSpan[classFile])
    local other = data:NewCatalogCursor(classFile, nil, true, true)
    self._lookupIndex = {}
    self._lookupIndexClass = classFile
    self._lookupIndexGeneration = data._entryGeneration or 0
    self._lookupBuild = {
        classFile = classFile,
        items = {},
        generation = self._lookupIndexGeneration,
        own = own,
        other = other,
        i = 1,
        j = 1,
    }
    self:StepLookupIndex()
end

function GQ.Log:AddLookupIndexEntry(build, entry, reference)
    if not (entry and entry.classes and entry.classes[build.classFile] and entry.itemId) then
        return
    end
    local key = tostring(entry.itemId) .. "\0" .. tostring(entry.suffix or "")
    local row = build.items[key]
    if not row then
        local name = self:LookupDisplayName(entry)
        row = {
            key = key,
            itemId = entry.itemId,
            name = name,
            nameLower = GQ.FoldText(name),
            englishLower = self:LookupEnglishName(entry),
            entries = {},
        }
        build.items[key] = row
        self._lookupIndex[#self._lookupIndex + 1] = row
    end
    row.entries[#row.entries + 1] = reference or entry
end

function GQ.Log:FinishLookupIndex()
    local other = self._lookupBuild and self._lookupBuild.other
    if other and other.rawEntries then
        GQ.Data:HoldDetachedEntries(other.rawEntries)
    end
    self._lookupBuild = nil
    local ready = self._lookupReady
    self._lookupReady = nil
    for _, fn in ipairs(ready or {}) do
        fn()
    end
    local again, againClass = self._lookupAgain, self._lookupAgainClass
    if again and againClass and not self._lookupBuild then
        self._lookupAgain, self._lookupAgainClass = nil, nil
        self:ApplyLookupHits(againClass, again)
    end
end

function GQ.Log:StepLookupIndex()
    local build = self._lookupBuild
    if not build then
        return
    end
    local data = GQ.Data
    if build.generation ~= (data._entryGeneration or 0) then
        local class = build.classFile
        self._lookupBuild, self._lookupIndex, self._lookupIndexClass = nil, nil, nil
        self:EnsureLookupIndex(class)
        return
    end
    local otherCursor = build.other
    if otherCursor.reader then
        local done = otherCursor.reader(2000, otherCursor.rawEntries)
        if done then
            otherCursor.reader = nil
            otherCursor.count = #otherCursor.rawEntries
            otherCursor.segments = { { regular = otherCursor.rawEntries, count = otherCursor.count } }
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                if GQ.Log then
                    GQ.Log:StepLookupIndex()
                end
            end)
        else
            self:StepLookupIndex()
        end
        return
    end
    for _ = 1, 2000 do
        local own, ownRef = data:GetCursorLookupEntry(build.own, build.i)
        local other, otherRef = data:GetCursorLookupEntry(build.other, build.j)
        if not own and not other then
            break
        end
        if own and (not other or data:FileBlockKey(own) <= data:FileBlockKey(other)) then
            self:AddLookupIndexEntry(build, own, ownRef)
            build.i = build.i + 1
        else
            self:AddLookupIndexEntry(build, other, otherRef)
            build.j = build.j + 1
        end
    end
    if build.i > build.own.count and build.j > build.other.count then
        self:FinishLookupIndex()
        return
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0, function()
            if GQ.Log then
                GQ.Log:StepLookupIndex()
            end
        end)
    else
        self:StepLookupIndex()
    end
end

function GQ.Log:LookupDetailEntry(item)
    local entries = item and item.entries
    if not entries or #entries == 0 then
        return nil
    end
    local faction = GQ.GetEffectiveFaction and GQ:GetEffectiveFaction()
    local best = GQ.Data:ResolveCatalogReference(entries[1])
    if not best then
        return nil
    end
    for i = 2, #entries do
        local entry = GQ.Data:ResolveCatalogReference(entries[i]) or best
        local bestSide = best.factions and faction and best.factions[faction]
        local side = entry.factions and faction and entry.factions[faction]
        local take = false
        if side and not bestSide then
            take = true
        elseif side == bestSide then
            local rank = entry.curatedRank or 99
            local bestRank = best.curatedRank or 99
            if rank < bestRank then
                take = true
            elseif rank == bestRank and (entry.minLevel or 0) < (best.minLevel or 0) then
                take = true
            end
        end
        if take then
            best = entry
        end
    end
    return best
end

-- One heading per spec and faction. The ranks sit on the line under it,
-- each with the levels where that rank holds.
function GQ.Log:LookupRankLines(item, classFile)
    local groups = {}
    local order = {}
    local entries = item.entries or {}
    for i = 1, #entries do
        local entry = GQ.Data:ResolveCatalogReference(entries[i])
        if entry then
            local spec = self:LookupSpecLabel(entry, classFile)
            local specId
            if entry.specs then
                for id in pairs(entry.specs) do
                    specId = id
                    break
                end
            end
            local faction = self:LookupFactionLabel(entry)
            local side
            if faction == "Horde" then
                side = "Horde"
            elseif faction == "Alliance" then
                side = "Alliance"
            else
                side = "both"
            end
            local key = spec .. "\0" .. side
            local group = groups[key]
            if not group then
                group = { spec = spec, specId = specId, side = side, ranges = {} }
                groups[key] = group
                order[#order + 1] = group
            end
            local minLevel = entry.minLevel or 0
            local maxLevel = entry.maxLevel or minLevel
            group.ranges[#group.ranges + 1] = { minLevel, maxLevel, entry.curatedRank or 0 }
        end
    end

    for i = 1, #order do
        local ranges = order[i].ranges
        table.sort(ranges, function(a, b)
            if a[1] ~= b[1] then
                return a[1] < b[1]
            end
            return a[3] < b[3]
        end)
        local merged = {}
        for r = 1, #ranges do
            local range = ranges[r]
            local last = merged[#merged]
            if last and last[3] == range[3] and range[1] <= last[2] + 1 then
                if range[2] > last[2] then
                    last[2] = range[2]
                end
            else
                merged[#merged + 1] = { range[1], range[2], range[3] }
            end
        end
        order[i].ranges = merged
    end

    local active = GQ.GetEffectiveSpec and GQ:GetEffectiveSpec() or nil
    local mine = GQ.GetEffectiveFaction and GQ:GetEffectiveFaction() or nil
    local sideOrder = { Alliance = 1, Horde = 2, both = 0 }
    if mine == "Horde" then
        sideOrder = { Horde = 1, Alliance = 2, both = 0 }
    end
    table.sort(order, function(a, b)
        local aOn = active ~= nil and a.specId == active
        local bOn = active ~= nil and b.specId == active
        if aOn ~= bOn then
            return aOn
        end
        if a.spec ~= b.spec then
            return a.spec < b.spec
        end
        return (sideOrder[a.side] or 9) < (sideOrder[b.side] or 9)
    end)

    local lines = {}
    for i = 1, #order do
        local row = order[i]
        local side
        if row.side == "Horde" then
            side = L["Horde"]
        elseif row.side == "Alliance" then
            side = L["Alliance"]
        else
            side = L["Alliance and Horde"]
        end
        local bits = {}
        for r = 1, #row.ranges do
            local minLevel = row.ranges[r][1]
            local maxLevel = row.ranges[r][2]
            local rank = row.ranges[r][3]
            local rankText = (type(rank) == "number" and rank > 0) and tostring(rank) or "?"
            if minLevel == maxLevel then
                bits[#bits + 1] = string.format(L["rank %s at level %s"], rankText, tostring(minLevel))
            else
                bits[#bits + 1] = string.format(
                    L["rank %s at levels %s-%s"],
                    rankText,
                    tostring(minLevel),
                    tostring(maxLevel)
                )
            end
        end
        lines[#lines + 1] = { header = row.spec .. " - " .. side, body = table.concat(bits, ", ") }
    end
    return lines
end

function GQ.Log:ShowLookupRankTooltip(button, item)
    if not item then
        return
    end
    local _, classFile = self:LookupClassName()
    local lines = self:LookupRankLines(item, classFile)
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:ClearLines()
    if GameTooltip.SetMinimumWidth then
        GameTooltip:SetMinimumWidth(460)
    end
    GameTooltip:SetText(item.name or L["Item"], 1, 0.82, 0)
    local entry = item.entries and GQ.Data:ResolveCatalogReference(item.entries[1])
    if entry and entry.slot and GQ.Data and GQ.Data.SlotHeaderLabel then
        GameTooltip:AddLine(GQ.Data:SlotHeaderLabel(entry.slot), 0.8, 0.8, 0.8, true)
    end
    if #lines == 0 then
        GameTooltip:AddLine(L["Not ranked in this class database."], 0.7, 0.7, 0.7, true)
    else
        for i = 1, #lines do
            local row = lines[i]
            if i > 1 then
                GameTooltip:AddLine(" ")
            end
            GameTooltip:AddLine(row.header, 0.9, 0.75, 0.28, true)
            GameTooltip:AddLine(row.body, 1, 1, 1, true)
        end
    end
    GameTooltip:Show()
end

function GQ.Log:ShowLookupDetail(item)
    local entry = self:LookupDetailEntry(item)
    if not entry or not self.frame then
        return
    end
    self.lookupItemKey = item.key
    self.lookupEntry = entry
    self:ApplyEntryDetail(entry)
    -- Lookup has no rank box. Keep the entry so the source icon still
    -- reserves its margin and the description stays inside the parchment.
    self:LayoutDetailRank(nil, entry)
    self:UpdateFooterButtons()
    self:PaintLookupRows()
end

-- Rows are made on demand, so a long list scrolls instead of stopping at ten.
function GQ.Log:EnsureLookupRow(frame, i)
    local existing = frame.lookupRows[i]
    if existing then
        return existing
    end
    local row = CreateFrame("Button", nil, frame.lookupScrollChild)
    row:SetHeight(18)
    row:RegisterForClicks("LeftButtonUp")
    row.highlight = row:CreateTexture(nil, "BACKGROUND")
    row.highlight:SetAllPoints()
    row.highlight:SetColorTexture(0.28, 0.22, 0.08, 0.55)
    row.highlight:Hide()
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(16, 16)
    row.icon:SetPoint("LEFT", row, "LEFT", 4, 0)
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.text:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
    row.text:SetPoint("RIGHT", row, "RIGHT", -22, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    row.info = CreateFrame("Button", nil, row)
    row.info:SetSize(13, 13)
    row.info:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    row.info:SetFrameLevel(row:GetFrameLevel() + 5)
    row.info.icon = row.info:CreateTexture(nil, "OVERLAY")
    row.info.icon:SetAllPoints()
    row.info.icon:SetTexture("Interface\\FriendsFrame\\InformationIcon")
    row.info:SetScript("OnEnter", function(self)
        local parent = self:GetParent()
        HideItemTooltip()
        if parent and parent.lookupItem and GQ.Log then
            GQ.Log:ShowLookupRankTooltip(self, parent.lookupItem)
        end
    end)
    row.info:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    row.info:SetScript("OnClick", function()
    end)
    row:SetScript("OnEnter", function(self)
        if self.entry then
            ShowItemTooltipForRow(self)
        end
        if self.highlight and self.lookupItem then
            self.highlight:Show()
        end
    end)
    row:SetScript("OnLeave", function(self)
        if self.info and self.info:IsMouseOver() then
            return
        end
        HideItemTooltip()
        local selected = GQ.Log and self.lookupItem and self.lookupItem.key == GQ.Log.lookupItemKey
        if self.highlight then
            if selected then
                self.highlight:Show()
            else
                self.highlight:Hide()
            end
        end
    end)
    row:SetScript("OnClick", function(self)
        HideItemTooltip()
        if self.lookupItem and GQ.Log then
            GQ.Log:ShowLookupDetail(self.lookupItem)
        end
    end)
    if frame.lookupScroll then
        WireMouseWheel(row, frame.lookupScroll)
        WireMouseWheel(row.info, frame.lookupScroll)
    end
    row:Hide()
    frame.lookupRows[i] = row
    self:PlaceLookupRow(frame, i)
    return row
end

function GQ.Log:PlaceLookupRow(frame, i)
    local row = frame.lookupRows and frame.lookupRows[i]
    local child = frame.lookupScrollChild
    if not row or not child then
        return
    end
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", child, "TOPLEFT", 2, -((i - 1) * 20))
    row:SetPoint("RIGHT", child, "RIGHT", -4, 0)
    row:SetHeight(18)
end

function GQ.Log:EnsureLookupWidgets(frame)
    if not frame or frame.lookupInset then
        return
    end
    local page = frame.lookupPage
    if not page then
        return
    end

    local inset = CreateFrame("Frame", nil, page)
    EnableClipping(inset)
    ApplyBlackBackground(inset)
    ApplyMetalEdge(inset, 16)
    frame.lookupInset = inset

    local intro = inset:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    intro:SetJustifyH("LEFT")
    intro:SetJustifyV("TOP")
    intro:SetWordWrap(true)
    intro:SetTextColor(1, 0.97, 0.88)
    frame.lookupIntro = intro

    local prompt = inset:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    prompt:SetJustifyH("LEFT")
    prompt:SetJustifyV("TOP")
    prompt:SetWordWrap(true)
    prompt:SetTextColor(1, 0.82, 0)
    frame.lookupPrompt = prompt

    local box = CreateFrame("EditBox", "GearQuestLookupBox", inset, "InputBoxTemplate")
    box:SetAutoFocus(false)
    box:SetFontObject(GameFontHighlight)
    box:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        if GQ.Log then
            GQ.Log:RunLookup()
        end
    end)
    box:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    -- The template selects the whole query on every focus. A rank list title
    -- is replaced by typing, so that selection stays. A search the player
    -- already ran must keep the cursor where they clicked, or a small change
    -- replaces the text and the next search never sees the edit.
    box:HookScript("OnMouseDown", function(self)
        self._gqCursor = self:GetCursorPosition()
    end)
    box:HookScript("OnEditFocusGained", function(self)
        local log = GQ.Log
        local rankList = log and log._lookupListText and self:GetText() == log._lookupListText
        if rankList then
            if C_Timer and C_Timer.After then
                C_Timer.After(0, function()
                    if self:HasFocus() and self:GetText() == log._lookupListText then
                        self:HighlightText()
                    end
                end)
            else
                self:HighlightText()
            end
            return
        end
        local cursor = self._gqCursor or self:GetCursorPosition()
        local function keepCursor()
            if not self:HasFocus() then
                return
            end
            if log and log._lookupListText and self:GetText() == log._lookupListText then
                return
            end
            self:HighlightText(0, 0)
            self:SetCursorPosition(cursor or 0)
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(0, keepCursor)
        else
            keepCursor()
        end
    end)
    frame.lookupBox = box

    local search = CreateFrame("Button", "GearQuestLookupSearch", inset, "UIPanelButtonTemplate")
    search:SetText(L["Search"])
    -- The result list sits in the same column. A search has to read the box
    -- after focus clears, or the click keeps the previous query.
    local function queueLookup()
        if frame.lookupBox and frame.lookupBox.ClearFocus then
            frame.lookupBox:ClearFocus()
        end
        if search._gqLookupQueued then
            return
        end
        search._gqLookupQueued = true
        local function run()
            search._gqLookupQueued = nil
            if GQ.Log then
                GQ.Log:RunLookup()
            end
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(0, run)
        else
            run()
        end
    end
    search:SetScript("OnMouseDown", queueLookup)
    search:SetScript("OnClick", queueLookup)
    frame.lookupSearch = search

    local searchHost = CreateFrame("Frame", nil, frame.lookupPage)
    searchHost:EnableMouse(true)
    searchHost:SetFrameStrata(LOG_FRAME_STRATA)
    box:SetParent(searchHost)
    search:SetParent(searchHost)
    frame.lookupSearchHost = searchHost

    local resultsScroll = CreatePanelScrollFrame("GearQuestLookupResultsScroll", inset)
    local resultsChild = CreateFrame("Frame", "GearQuestLookupResultsChild", resultsScroll)
    resultsChild:SetSize(200, 200)
    resultsScroll:SetScrollChild(resultsChild)
    resultsChild:EnableMouse(false)
    frame.lookupScroll = resultsScroll
    frame.lookupScrollChild = resultsChild
    WireMouseWheel(resultsScroll, resultsScroll)
    WireMouseWheel(resultsChild, resultsScroll)

    local empty = resultsScroll:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    empty:SetJustifyH("LEFT")
    empty:SetJustifyV("TOP")
    empty:SetWordWrap(true)
    empty:SetTextColor(0.7, 0.7, 0.7)
    empty:SetText(L["No matches. Try another class in the Simulator, or change what you typed."])
    empty:Hide()
    frame.lookupEmpty = empty

    frame.lookupRows = {}
    for i = 1, 10 do
        self:EnsureLookupRow(frame, i)
    end

    local wait = CreateFrame("Frame", nil, resultsScroll)
    wait:SetSize(240, 108)
    wait:Hide()
    local icon = wait:CreateTexture(nil, "ARTWORK")
    icon:SetSize(64, 64)
    icon:SetPoint("TOP", wait, "TOP", 0, 0)
    ApplyPortraitTexture(icon, PORTRAIT_TEXTURE, wait)
    if icon.SetDesaturated then
        icon:SetDesaturated(true)
    end
    icon:SetAlpha(0.88)
    wait.icon = icon
    local label = wait:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("TOP", icon, "BOTTOM", -8, -6)
    label:SetJustifyH("CENTER")
    label:SetText(L["Searching for matching items"])
    label:SetTextColor(1, 0.97, 0.88)
    wait.label = label
    local dots = wait:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    dots:SetPoint("LEFT", label, "RIGHT", 0, 0)
    dots:SetJustifyH("LEFT")
    dots:SetTextColor(1, 0.97, 0.88)
    dots:SetText("")
    wait.dots = dots
    frame.lookupWait = wait
end

function GQ.Log:LayoutLookupPage(frame)
    if not frame or not frame.lookupInset or not frame.lookupPage then
        return
    end
    local inset = frame.lookupInset
    inset:ClearAllPoints()
    inset:SetPoint("TOPLEFT", frame.lookupPage, "TOPLEFT", 0, LOG_SECTION_TOP)
    inset:SetPoint("BOTTOMLEFT", frame.lookupPage, "BOTTOMLEFT", 0, FOOTER_OFFSET)
    inset:SetWidth(LEFT_COLUMN_WIDTH)

    local pad = 12
    local width = LEFT_COLUMN_WIDTH - (pad * 2)
    frame.lookupIntro:ClearAllPoints()
    frame.lookupIntro:SetPoint("TOPLEFT", inset, "TOPLEFT", pad, -pad)
    frame.lookupIntro:SetWidth(width)

    frame.lookupPrompt:ClearAllPoints()
    frame.lookupPrompt:SetPoint("TOPLEFT", frame.lookupIntro, "BOTTOMLEFT", 0, -8)
    frame.lookupPrompt:SetWidth(width)

    local host = frame.lookupSearchHost
    if host then
        host:ClearAllPoints()
        host:SetPoint("TOPLEFT", frame.lookupPrompt, "BOTTOMLEFT", 0, -8)
        host:SetPoint("RIGHT", inset, "RIGHT", -pad, 0)
        host:SetHeight(26)
        host:SetFrameStrata(LOG_FRAME_STRATA)
        host:SetFrameLevel((frame:GetFrameLevel() or 1) + 80)
    end
    frame.lookupSearch:ClearAllPoints()
    frame.lookupSearch:SetPoint("RIGHT", host, "RIGHT", -2, 0)
    GQ:FitButton(frame.lookupSearch, 74, 140)
    local buttonWidth = frame.lookupSearch:GetWidth() or 74
    frame.lookupBox:ClearAllPoints()
    frame.lookupBox:SetPoint("LEFT", host, "LEFT", 8, 0)
    frame.lookupBox:SetSize(math.max(80, width - buttonWidth - 16), 22)
    -- The result rows stay under this strip. A scroll child can take clicks
    -- outside the scroll, which left the first query stuck until the tab
    -- was opened again.

    local scroll = frame.lookupScroll
    local child = frame.lookupScrollChild
    if scroll and child then
        if scroll.SetClipsChildren then
            scroll:SetClipsChildren(true)
        end
        scroll:EnableMouse(false)
        if scroll.EnableMouseWheel then
            scroll:EnableMouseWheel(true)
        end
        scroll:ClearAllPoints()
        scroll:SetPoint("TOPLEFT", host or frame.lookupBox, "BOTTOMLEFT", host and 0 or -8, -8)
        scroll:SetPoint("BOTTOMRIGHT", inset, "BOTTOMRIGHT", -(4 + SCROLLBAR_WIDTH), 8)
        scroll:SetFrameLevel((inset:GetFrameLevel() or 1) + 2)
        local scrollWidth = scroll:GetWidth()
        if not scrollWidth or scrollWidth < 40 then
            scrollWidth = width
        end
        child:SetWidth(math.max(scrollWidth, 40))
        for i = 1, #frame.lookupRows do
            self:PlaceLookupRow(frame, i)
        end
        if frame.lookupEmpty then
            frame.lookupEmpty:SetParent(inset)
            frame.lookupEmpty:ClearAllPoints()
            local anchor = frame.lookupSearchHost or frame.lookupBox
            frame.lookupEmpty:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 8, -12)
            frame.lookupEmpty:SetPoint("RIGHT", inset, "RIGHT", -16, 0)
        end
        if frame.lookupWait then
            frame.lookupWait:ClearAllPoints()
            frame.lookupWait:SetPoint("TOP", scroll, "TOP", 0, -8)
            if frame.lookupWait.SetFrameLevel and scroll.GetFrameLevel then
                frame.lookupWait:SetFrameLevel(scroll:GetFrameLevel() + 8)
            end
        end
        local bar = scroll.GetName and _G[scroll:GetName() .. "ScrollBar"]
        if bar and bar.SetFrameLevel and scroll.GetFrameLevel then
            bar:SetFrameLevel(scroll:GetFrameLevel() + 5)
        end
        self:LayoutLookupResults(frame)
    end
end

function GQ.Log:LayoutLookupResults(frame)
    local scroll = frame and frame.lookupScroll
    local child = frame and frame.lookupScrollChild
    if not scroll or not child then
        return
    end
    local count = self._lookupResults and #self._lookupResults or 0
    if count < 1 then
        count = 1
    end
    local height = (count * 20) + 4
    local empty = frame.lookupEmpty
    if empty and empty:IsShown() then
        local textH = empty:GetStringHeight() or 0
        if textH + 8 > height then
            height = textH + 8
        end
    end
    child:SetHeight(height)
    UpdateScrollChildRect(scroll)
    ApplyScrollBarVisibility(scroll)
end

function GQ.Log:HideLookupSearchWait()
    local wait = self.frame and self.frame.lookupWait
    if not wait then
        return
    end
    wait:SetScript("OnUpdate", nil)
    wait:Hide()
end

function GQ.Log:ShowLookupSearchWait()
    local frame = self.frame
    local wait = frame and frame.lookupWait
    if not wait then
        return
    end
    if frame.lookupEmpty then
        frame.lookupEmpty:Hide()
    end
    if frame.lookupRows then
        for i = 1, #frame.lookupRows do
            frame.lookupRows[i]:Hide()
        end
    end
    wait.angle = 0
    wait.dotT = 0
    wait.dotN = 0
    if wait.dots then
        wait.dots:SetText("")
    end
    if wait.icon and wait.icon.SetRotation then
        wait.icon:SetRotation(0)
    end
    wait:Show()
    -- OnUpdate only while this is on screen. A hidden frame would still tick.
    wait:SetScript("OnUpdate", function(self, elapsed)
        elapsed = elapsed or 0
        local turn = 6.283185
        self.angle = (self.angle or 0) + elapsed * (turn / 1.8)
        if self.angle >= turn then
            self.angle = self.angle - turn
        end
        if self.icon and self.icon.SetRotation then
            self.icon:SetRotation(self.angle)
        end
        self.dotT = (self.dotT or 0) + elapsed
        if self.dotT >= 0.45 then
            self.dotT = self.dotT - 0.45
            self.dotN = ((self.dotN or 0) + 1) % 4
            local marks = { "", ".", "..", "..." }
            if self.dots then
                self.dots:SetText(marks[self.dotN + 1])
            end
        end
    end)
end

function GQ.Log:PaintLookupRows()
    local frame = self.frame
    if not frame or not frame.lookupRows then
        return
    end
    local results = self._lookupResults
    local searched = self._lookupSearched
    local count = results and #results or 0
    if frame.lookupEmpty then
        if searched and count == 0 then
            frame.lookupEmpty:Show()
        else
            frame.lookupEmpty:Hide()
        end
    end
    local places = self._lookupPlaces
    local shown = searched and count or 0
    local emptyShown = searched and count == 0
    if frame.lookupScroll then
        if emptyShown then
            frame.lookupScroll:Hide()
        else
            frame.lookupScroll:Show()
            frame.lookupScroll:EnableMouse(false)
            if frame.lookupScroll.EnableMouseWheel then
                frame.lookupScroll:EnableMouseWheel(true)
            end
        end
    end
    if frame.lookupSearchHost then
        frame.lookupSearchHost:SetFrameLevel((frame:GetFrameLevel() or 1) + 80)
    end
    for i = 1, math.max(#frame.lookupRows, shown) do
        local item = searched and results and results[i]
        local row = item and self:EnsureLookupRow(frame, i) or frame.lookupRows[i]
        if item then
            row.lookupItem = item
            row.entry = self:LookupDetailEntry(item)
            row:EnableMouse(true)
            row:Show()
            local texture = SafeGetItemIcon(item.itemId)
            if texture then
                row.icon:SetTexture(texture)
            else
                row.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
            end
            local r, g, b = GetListItemQualityColor(item.itemId)
            if not item.clientNamed and row.entry and GetItemInfo and GetItemInfo(item.itemId) then
                item.name = self:LookupDisplayName(row.entry, true)
                item.nameLower = GQ.FoldText(item.name)
                item.clientNamed = true
            end
            local place = places and places[i]
            if place then
                row.text:SetText("|cffffd100#" .. tostring(place) .. "|r " .. (item.name or ""))
            else
                row.text:SetText(item.name or "")
            end
            row.text:SetTextColor(r, g, b)
            if item.key == self.lookupItemKey then
                row.highlight:Show()
            elseif not row:IsMouseOver() then
                row.highlight:Hide()
            end
        else
            row.lookupItem = nil
            row.entry = nil
            row.highlight:Hide()
            row:EnableMouse(false)
            row:Hide()
        end
    end
    self:LayoutLookupResults(frame)
end

function GQ.Log:ApplyLookupHits(classFile, query)
    if not self.frame then
        return
    end
    if query ~= "" and (self._lookupIndexClass ~= classFile or self._lookupBuild) then
        self._lookupAgain = query
        self._lookupAgainClass = classFile
        return
    end
    self._lookupAgain, self._lookupAgainClass = nil, nil
    self._lookupSearched = true
    self._lookupClass = classFile
    local hits = {}
    if query ~= "" then
        local index = self._lookupIndex or {}
        for i = 1, #index do
            local item = index[i]
            local rank
            for _, name in ipairs({ item.nameLower or "", item.englishLower or "" }) do
                local found
                if name == query then
                    found = 0
                elseif name:sub(1, #query) == query then
                    found = 1
                elseif name:find(query, 1, true) then
                    found = 2
                end
                if found and (not rank or found < rank) then
                    rank = found
                end
            end
            if rank then
                hits[#hits + 1] = { item = item, rank = rank }
            end
        end
        table.sort(hits, function(a, b)
            if a.rank ~= b.rank then
                return a.rank < b.rank
            end
            return a.item.nameLower < b.item.nameLower
        end)
    end
    local results = {}
    local limit = #hits
    if limit > self.LOOKUP_RESULT_LIMIT then
        limit = self.LOOKUP_RESULT_LIMIT
    end
    for i = 1, limit do
        results[i] = hits[i].item
    end
    self._lookupPlaces = nil
    self._lookupListText = nil
    self:ShowLookupResults(results)
end

GQ.Log.LOOKUP_RESULT_LIMIT = 100

function GQ.Log:ShowLookupResults(results)
    self._lookupResults = results
    local still = false
    for i = 1, #results do
        if results[i].key == self.lookupItemKey then
            still = true
            break
        end
    end
    if not still then
        self.lookupItemKey = nil
        self.lookupEntry = nil
        self:ClearDetail()
    end
    self:HideLookupSearchWait()
    if self.frame and self.frame.lookupScroll then
        self.frame.lookupScroll:SetVerticalScroll(0)
    end
    self:PaintLookupRows()
    self:UpdateFooterButtons()
end

-- The (i) list of a slot, in its rank order. Typing in the box replaces it
-- with a normal search.
function GQ.Log:OpenSlotRankInLookup(row)
    if not row or not self.frame or not GQ.Data then
        return
    end
    local entries, weaponList, title = self:SlotRankListEntries(row)
    if #entries == 0 then
        return
    end
    local places = {}
    for i = 1, #entries do
        places[i] = weaponList and self.WeaponTrueRank and self:WeaponTrueRank(entries[i]) or i
    end
    title = tostring(title or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%*+$", "")
    local label = string.format(L["%s rank list"], title)
    self:HideSlotRankPanel()
    if self:GetPageTab() ~= "lookup" then
        self:SetPageTab("lookup")
    end
    local frame = self.frame
    if not frame.lookupBox then
        return
    end
    local _, classFile = self:LookupClassName()
    self._lookupSerial = (self._lookupSerial or 0) + 1
    local serial = self._lookupSerial
    self._lookupListText = label
    frame.lookupBox:SetText(label)
    frame.lookupBox:ClearFocus()
    local indexReady = self._lookupIndex and self._lookupIndexClass == classFile and not self._lookupBuild
    if not indexReady then
        self:ShowLookupSearchWait()
    end
    self:EnsureLookupIndex(classFile, function()
        local log = GQ.Log
        if log and log._lookupSerial == serial then
            log:ApplyLookupList(classFile, entries, places, label)
        end
    end)
end

function GQ.Log:ApplyLookupList(classFile, entries, places, label)
    if not self.frame or self._lookupIndexClass ~= classFile or self._lookupBuild then
        return
    end
    local byKey = {}
    local index = self._lookupIndex or {}
    for i = 1, #index do
        byKey[index[i].key] = index[i]
    end
    local results, shownPlaces, seen = {}, {}, {}
    for i = 1, #entries do
        local entry = entries[i]
        local key = tostring(entry.itemId) .. "\0" .. tostring(entry.suffix or "")
        if not seen[key] then
            seen[key] = true
            local item = byKey[key]
            if not item then
                local name = self:LookupDisplayName(entry)
                item = {
                    key = key,
                    itemId = entry.itemId,
                    name = name,
                    nameLower = GQ.FoldText(name),
                    englishLower = self:LookupEnglishName(entry),
                    entries = { entry },
                }
            end
            results[#results + 1] = item
            shownPlaces[#results] = places[i]
        end
    end
    self._lookupSearched = true
    self._lookupClass = classFile
    self._lookupPlaces = shownPlaces
    self._lookupListText = label
    self:ShowLookupResults(results)
end

function GQ.Log:RunLookup()
    if not self.frame or not self.frame.lookupBox then
        return
    end
    local _, classFile = self:LookupClassName()
    local query = self.frame.lookupBox:GetText() or ""
    if self._lookupPlaces and self._lookupListText and query == self._lookupListText then
        return
    end
    query = GQ.FoldText((strtrim and strtrim(query)) or query:gsub("^%s+", ""):gsub("%s+$", ""))
    self._lookupAgain = query
    self._lookupAgainClass = classFile
    self._lookupSerial = (self._lookupSerial or 0) + 1
    local serial = self._lookupSerial
    if query == "" then
        self:HideLookupSearchWait()
        self:ApplyLookupHits(classFile, query)
        return
    end
    local indexReady = self._lookupIndex and self._lookupIndexClass == classFile and not self._lookupBuild
    if not indexReady then
        self:ShowLookupSearchWait()
    end
    self:EnsureLookupIndex(classFile, function()
        local log = GQ.Log
        if log and log._lookupSerial == serial then
            log._lookupAgain, log._lookupAgainClass = nil, nil
            log:ApplyLookupHits(classFile, query)
        end
    end)
end

function GQ.Log:ReleaseLookupIndex()
    GQ.Data:SetCatalogLookupClass(nil)
    self._lookupIndex = nil
    self._lookupIndexClass = nil
    self._lookupIndexGeneration = nil
    self._lookupBuild = nil
    self._lookupReady = nil
    if GQ.Data and GQ.Data.ReleaseDetachedEntries then
        GQ.Data:ReleaseDetachedEntries()
    end
    self._lookupSerial = (self._lookupSerial or 0) + 1
    self._lookupAgain, self._lookupAgainClass = nil, nil
    self:HideLookupSearchWait()
    self._lookupResults = nil
    self._lookupPlaces = nil
    self._lookupListText = nil
    self._lookupSearched = false
    self._lookupClass = nil
    self.lookupItemKey = nil
    self.lookupEntry = nil
    if self.frame and self.frame.lookupBox then
        self.frame.lookupBox:SetText("")
    end
    if self.frame and self.frame.lookupRows then
        for i = 1, #self.frame.lookupRows do
            local row = self.frame.lookupRows[i]
            row.lookupItem = nil
            row.entry = nil
            row:Hide()
        end
    end
end

function GQ.Log:RestoreHuntDetail()
    local entry = self.selectedEntry
    if not entry and self.selectedHuntId and GQ.Data and GQ.Data.GetEntryById then
        entry = GQ.Data:GetEntryById(self.selectedHuntId)
        self.selectedEntry = entry
    end
    if entry then
        self:ApplyEntryDetail(entry)
    else
        self:ClearDetail()
    end
end

function GQ.Log:RefreshLookup()
    local frame = self.frame
    if not frame then
        return
    end
    self:EnsureLookupWidgets(frame)
    local name, classFile = self:LookupClassName()
    if frame.lookupIntro then
        frame.lookupIntro:SetText(string.format(
            L["You are currently looking through the %s GearQuest Forever database. We only store items that are relevant for this class. Use the Simulator to switch to another class to get the item database you wish."],
            name
        ))
    end
    if frame.lookupPrompt then
        frame.lookupPrompt:SetText(string.format(
            L["Look up the item you are looking for (%s database)"],
            name
        ))
    end
    if self._lookupClass ~= classFile then
        self._lookupClass = classFile
        self._lookupIndex = nil
        self._lookupIndexClass = nil
        self._lookupBuild = nil
        self._lookupReady = nil
        self._lookupSerial = (self._lookupSerial or 0) + 1
        self:HideLookupSearchWait()
        self._lookupResults = nil
        self._lookupPlaces = nil
        self._lookupListText = nil
        self._lookupSearched = false
        self.lookupItemKey = nil
        self.lookupEntry = nil
        if frame.lookupBox then
            frame.lookupBox:SetText("")
        end
        self:ClearDetail()
    end
    -- The parchment is shared with the log. Opening Lookup must not keep
    -- the hunt that was open there. It stays blank until a result is chosen.
    if not self.lookupEntry then
        self:ClearDetail()
    end
    if frame.detailEmpty then
        frame.detailEmpty:SetText(L["Select an item to see how to get it."])
    end
    self:PaintLookupRows()
    self:LayoutLookupPage(frame)
    self:UpdateFooterButtons()
    self:UpdateContextStatus()
    self:UpdatePageTabVisuals()
end

function GQ.Log:PlaceDetailPanel(frame)
    if not frame or not frame.detailBg or not frame.logPage then
        return
    end
    local page = self:GetPageTab()
    local host = frame.logPage
    if page == "lookup" and frame.lookupPage then
        host = frame.lookupPage
    end
    if frame.detailBg:GetParent() ~= host then
        frame.detailBg:SetParent(host)
    end
    frame.detailBg:ClearAllPoints()
    local detailTop = LOG_SECTION_TOP
    if host == frame.logPage then
        detailTop = LOG_SECTION_TOP - FILTER_ROW_HEIGHT
    end
    frame.detailBg:SetPoint("TOPLEFT", host, "TOPLEFT", LEFT_COLUMN_WIDTH + COLUMN_GAP, detailTop)
    frame.detailBg:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", 0, FOOTER_OFFSET)
    ApplyMetalEdge(frame.detailBg, 16)
end

function GQ.Log:Hide()
    if self.GamepadRelease then
        self:GamepadRelease()
    end
    self:HideSpecPicker()
    if self:GetPageTab() == "lookup" then
        self:ReleaseLookupIndex()
        self:RestoreHuntDetail()
    end
    if self.frame then
        if self.frame.sideTabRail then
            self.frame.sideTabRail:Hide()
        end
        self.frame:Hide()
    end
end

function GQ.Log:Toggle()
    if not self.frame then
        return
    end
    if self.frame:IsShown() then
        self:Hide()
    else
        self:Show()
    end
end
