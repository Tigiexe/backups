



















local FDJ = _G.ForeverDungeonJournal_NS
if not (FDJ and FDJ.DB and FDJ.TIER1_SETS and FDJ.TIER1_TOKENS) then return end

local PAGE = "Tier 1 Token Quests"
FDJ.TIER1Q_PAGE = PAGE

local function L(key)
    return FDJ.L and FDJ.L(key) or key
end

do
    local strings = {
        enUS = { "Tier 1 Token Quests", "The quests that cleanse your Corrupted Tier 1 tokens into your class's pieces.", "Back to Boss", "After receiving your tier token, you need to go speak to Loren Ravenlock to start the quest that unlocks that piece." },
        deDE = { "Tier-1-Marken-Quests", "Die Quests, die eure verderbten Tier-1-Marken zu den Teilen eurer Klasse reinigen.", "Zurück zum Boss", "Nachdem ihr eure Tier-Marke erhalten habt, müsst ihr mit Loren Ravenlock sprechen, um die Quest zu beginnen, die dieses Teil freischaltet." },
        frFR = { "Quêtes des jetons du Tier 1", "Les quêtes qui purifient vos jetons corrompus du Tier 1 en pièces de votre classe.", "Retour au boss", "Après avoir reçu votre jeton de tier, allez parler à Loren Ravenlock pour commencer la quête qui débloque cette pièce." },
        esES = { "Misiones de fichas de Tier 1", "Las misiones que purifican tus fichas corruptas de Tier 1 en piezas de tu clase.", "Volver al jefe", "Tras recibir tu ficha de tier, tienes que ir a hablar con Loren Ravenlock para empezar la misión que desbloquea esa pieza." },
        itIT = { "Missioni dei gettoni Tier 1", "Le missioni che purificano i tuoi gettoni corrotti del Tier 1 nei pezzi della tua classe.", "Torna al boss", "Dopo aver ricevuto il tuo gettone del tier, devi andare a parlare con Loren Ravenlock per iniziare la missione che sblocca quel pezzo." },
        ptBR = { "Missões de fichas do Tier 1", "As missões que purificam suas fichas corrompidas do Tier 1 nas peças da sua classe.", "Voltar ao chefe", "Depois de receber sua ficha de tier, você precisa ir falar com Loren Ravenlock para começar a missão que desbloqueia essa peça." },
        ruRU = { "Задания за жетоны Тир 1", "Задания, которые очищают ваши оскверненные жетоны Тир 1 и превращают их в предметы вашего класса.", "Назад к боссу", "Получив жетон тира, поговорите с Loren Ravenlock, чтобы начать задание, которое открывает этот предмет." },
        koKR = { "티어 1 토큰 퀘스트", "타락한 티어 1 토큰을 정화해 직업 방어구로 바꾸는 퀘스트입니다.", "우두머리로 돌아가기", "티어 토큰을 받은 후 Loren Ravenlock에게 가서 말을 걸어 해당 부위를 해제하는 퀘스트를 시작해야 합니다." },
        zhCN = { "T1 兑换物任务", "净化腐化的T1兑换物、换取你职业装备的任务。", "返回首领", "拿到兑换物后，你需要去找Loren Ravenlock交谈，接取解锁该部位的任务。" },
        zhTW = { "T1 兌換物任務", "淨化腐化的T1兌換物、換取你職業裝備的任務。", "返回首領", "拿到兌換物後，你需要去找Loren Ravenlock交談，接取解鎖該部位的任務。" },
    }
    strings.esMX = strings.esES
    for locale, pair in pairs(strings) do
        local t = FDJ.Locales and FDJ.Locales[locale]
        if t then
            if t.TIER1Q_TITLE == nil then t.TIER1Q_TITLE = pair[1] end
            if t.TIER1Q_TIP == nil then t.TIER1Q_TIP = pair[2] end
            if t.BACK_TO_BOSS == nil then t.BACK_TO_BOSS = pair[3] end
            if t.TIER1Q_HEAD == nil then t.TIER1Q_HEAD = pair[4] end
        end
    end
end



local GROUPS = {
    { name = "Warden", classes = { "HUNTER", "MAGE", "DRUID" } },
    { name = "Sentinel", classes = { "PALADIN", "ROGUE", "PRIEST" } },
    { name = "Harbinger", classes = { "WARRIOR", "SHAMAN", "WARLOCK" } },
}
local AT = "Loren Ravenlock, Mount Hyjal"
local LOREN = { mapID = 2482, x = 0.686, y = 0.476, label = "Loren Ravenlock — Mount Hyjal", targetName = "Loren Ravenlock" }


local TOKEN_QUESTS = {
    {
        slot = 1, name = "The Eyes of the Spire", ids = { 98970, 98974, 98969 },
        token = "Corrupted Helm of the %s", tokenWhere = "Dropped by Onyxia, Onyxia's Lair",
        objective = "Travel to Blackrock Spire and collect the Eye of Blackhand and Eye of Drakkisath for Loren Ravenlock.",
        items = {
            { 285808, "Eye of Blackhand", 1, "Dropped by Warchief Rend Blackhand, Upper Blackrock Spire" },
            { 285868, "Eye of Drakkisath", 1, "Dropped by General Drakkisath, Upper Blackrock Spire" },
        },
    },
    {
        slot = 2, name = "The Weight of the World", ids = { 99004, 98979, 98981 },
        token = "Corrupted Pauldrons of the %s", tokenWhere = "Dropped by Kathris the Haunted, Hyjal Summit",
        objective = "Travel to Stratholme and collect the Mantle of the Grand Crusader and the Shattered Pauldron of Rivendare for Loren Ravenlock.",
        items = {
            { 285872, "Mantle of the Grand Crusader", 1, "Dropped by Balnazzar, Stratholme" },
            { 285873, "Shattered Pauldron of Rivendare", 1, "Dropped by Baron Rivendare, Stratholme" },
        },
    },
    {

        slot = 3, name = "Heart of Flesh, Heart of Stone", ids = { 99020, 99025, nil },
        token = "Corrupted Chestguard of the %s", tokenWhere = "Dropped by The Wild King, Hyjal Summit",
        objective = "Travel to the Shaper's Terrace and collect the Direhorn Matriarch's Heart and the Stone Heart of the Watcher for Loren Ravenlock.",
        items = {
            { 285951, "Direhorn Matriarch's Heart", 1, "Dropped by the Direhorn Matriarch, Shaper's Terrace" },
            { 285952, "Stone Heart of the Watcher", 1, "Dropped by Nanaya, Shaper's Terrace" },
        },
    },
    {
        slot = 6, name = "The Path of Frost", ids = { 99042, 99039, 99036 },
        token = "Corrupted Boots of the %s", tokenWhere = "Dropped by Tracker Stillwind, Hyjal Summit",
        objective = "Travel to Scholomance and retrieve an Everfrost Sample and Gandling's Signet Ring.",
        items = {
            { 285960, "Everfrost Sample", 1, "Dropped by Ras Frostwhisper, Scholomance" },
            { 285962, "Gandling's Signet Ring", 1, "Dropped by Darkmaster Gandling, Scholomance" },
        },
    },
}



local function Pieces(class, slot, list)
    list = list or {}
    for _, set in ipairs(FDJ.TIER1_SETS[class] or {}) do
        if set[slot] then list[#list + 1] = { set[slot], set.name or "", 4 } end
    end
    return list
end

local quests = {}
local TOKEN_QUEST = {}
for _, q in ipairs(TOKEN_QUESTS) do
    for g, group in ipairs(GROUPS) do if q.ids[g] then
        local tokenID = FDJ.TIER1_TOKENS[q.slot] and FDJ.TIER1_TOKENS[q.slot][g]
        local required = { { tokenID, q.token:format(group.name), 4, q.tokenWhere } }
        for _, item in ipairs(q.items) do required[#required + 1] = { item[1], item[2], item[3], item[4] } end
        if tokenID then TOKEN_QUEST[tokenID] = q.ids[g] end


        quests[#quests + 1] = {
            id = q.ids[g], name = q.name, faction = "Both", classOnly = group.classes, noClassTag = true,
            ownClassOnly = true,
            level = 60, requires = 60,
            objective = q.objective,
            pickup = AT, turnin = AT, startMap = LOREN, turninMap = LOREN,
            objectiveInDungeon = false,
            requiredItems = required,
            rewardSummary = "",
            fdjSlot = q.slot, fdjGroup = g,
        }
    end end
end

local function Plain(v)
    if type(issecretvalue) == "function" and issecretvalue(v) then return nil end
    return v
end
local function PlayerClass()
    if type(UnitClass) ~= "function" then return nil end
    local ok, _, token = pcall(UnitClass, "player")
    token = ok and Plain(token) or nil
    if type(token) == "string" and token ~= "" then return token end
end



local function FillRewards()
    local own = PlayerClass()
    for _, quest in ipairs(quests) do
        local items = {}
        if own and FDJ.QuestClassMatches(quest.classOnly, own) then
            Pieces(own, quest.fdjSlot, items)
        else
            for _, class in ipairs(quest.classOnly) do Pieces(class, quest.fdjSlot, items) end
        end
        quest.rewardItems = items
        quest.rewardChoice = #items > 1 or nil
    end
end
FillRewards()
do
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_LOGIN")
    f:SetScript("OnEvent", function(self) FillRewards(); self:UnregisterAllEvents() end)
end

FDJ.DB[PAGE] = {
    questChainPage = true,
    noArrow = true,
    level = "60",
    location = "",
    description = "",
    bosses = {},
    quests = quests,
}

local baseName = FDJ.LocalizeDungeonName
FDJ.LocalizeDungeonName = function(name, ...)
    if name == PAGE then return L("TIER1Q_TITLE") end
    if baseName then return baseName(name, ...) end
    return name
end


local arrowsBefore = FDJ.UpdateDungeonArrows
FDJ.UpdateDungeonArrows = function(...)
    if arrowsBefore then arrowsBefore(...) end
    local f = _G.ForeverDungeonJournalFrame
    local page = FDJ.GetSelectedDungeon and FDJ.GetSelectedDungeon()
    if f and page == PAGE then
        if f.prevDungeonButton then f.prevDungeonButton:Hide() end
        if f.nextDungeonButton then f.nextDungeonButton:Hide() end
    end








    local t = f and f.dungeonTitle
    if not t then return end
    local head = f.fdjTier1Head
    if page == PAGE then
        if not head then
            local box = t:GetParent()
            head = box:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontNormalLarge")
            head:SetPoint("TOPLEFT", box, "TOPLEFT", 16, -6)
            head:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -136, 6)
            head:SetJustifyH("LEFT")
            if head.SetJustifyV then head:SetJustifyV("MIDDLE") end
            if head.SetWordWrap then head:SetWordWrap(true) end
            f.fdjTier1Head = head
        end
        head:SetText(L("TIER1Q_HEAD"))
        local r, g, b = t:GetTextColor()
        if r then head:SetTextColor(r, g, b) end
        t:SetText("")
        if f.dungeonMeta then f.dungeonMeta:SetText("") end
        head:Show()
    elseif head then
        head:Hide()
    end
end


function FDJ.OpenTier1Quests()
    if not FDJ.OpenQuestPage then return end
    local own = PlayerClass()
    local first, open
    for _, quest in ipairs(quests) do
        if not own or FDJ.QuestClassMatches(quest.classOnly, own) then
            first = first or quest.id
            if not open and not (FDJ.QuestTurnedIn and Plain(FDJ.QuestTurnedIn(quest.id))) then open = quest.id end
        end
    end
    local id = open or first
    local function go() FDJ.OpenQuestPage(PAGE, id) end
    if FDJ.OpenFromTierPage then FDJ.OpenFromTierPage(PAGE, go) else go() end
end








local function TokenQuest(itemID)
    itemID = tonumber(itemID) or 0

    local slot
    for i, ids in ipairs(FDJ.TIER1_TOKENS) do
        for _, token in ipairs(ids) do if token == itemID then slot = i end end
    end
    if not slot then return nil end
    local id = TOKEN_QUEST[itemID]
    local own = PlayerClass()
    if own then
        local mine
        for _, quest in ipairs(quests) do
            if quest.fdjSlot == slot and FDJ.QuestClassMatches(quest.classOnly, own) then mine = quest.id break end
        end
        return mine
    end
    return id
end
function FDJ.ItemQuestHint(itemID)
    if TokenQuest(itemID) then return L("PVP_CLICK_QUEST") end
    return nil
end
function FDJ.ItemQuestJump(itemID)
    local id = TokenQuest(itemID)
    if not (id and FDJ.OpenQuestPage) then return false end




    local from, boss = nil, nil
    if FDJ.GetSelectedDungeon then from, boss = FDJ.GetSelectedDungeon() end
    local function go() FDJ.OpenQuestPage(PAGE, id) end
    if from and from ~= PAGE and FDJ.OpenFromPage and FDJ.OpenBossPage then
        FDJ.OpenFromPage(PAGE, go, {
            text = function() return L("BACK_TO_BOSS") end,
            open = function()
                FDJ.OpenBossPage(from, boss)
                if FDJ.FocusBossLootItem and C_Timer and C_Timer.After then
                    C_Timer.After(0.05, function() pcall(FDJ.FocusBossLootItem, itemID) end)
                end
            end,
        })
    else
        go()
    end
    return true
end




local function Button(panel)
    if panel.fdjT1Q then return panel.fdjT1Q end
    local b = CreateFrame("Button", nil, panel, "BackdropTemplate")
    panel.fdjT1Q = b
    b:SetHeight(28)
    b:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    b:SetBackdropColor(0.12, 0.10, 0.08, 0.95)
    b:SetBackdropBorderColor(0.52, 0.33, 0.11, 1)
    b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    b.icon = b:CreateTexture(nil, "OVERLAY")
    b.icon:SetSize(24, 24)
    b.icon:SetPoint("LEFT", 5, 0)
    local ok, set = false, nil
    if b.icon.SetAtlas then ok, set = pcall(b.icon.SetAtlas, b.icon, "QuestNormal", false) end
    if not ok or set == false then b.icon:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon") end
    b.icon:SetSize(24, 24)
    b.text = b:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontNormal")
    b.text:SetPoint("LEFT", b.icon, "RIGHT", 3, 0)
    b.text:SetTextColor(1.00, 0.82, 0.27)
    b:SetScript("OnClick", function()
        if PlaySound then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.IG_ABILITY_PAGE_TURN) or 836) end
        GameTooltip:Hide()
        FDJ.OpenTier1Quests()
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L("TIER1Q_TITLE"), 1, 0.82, 0)
        GameTooltip:AddLine(L("TIER1Q_TIP"), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end
local function PlaceButton(panel)
    local above = panel and panel.fdjT05
    if not (above and above:IsShown()) then
        if panel and panel.fdjT1Q then panel.fdjT1Q:Hide() end
        return
    end
    local b = Button(panel)
    b.text:SetText(L("TIER1Q_TITLE"))
    b:SetWidth(math.ceil(5 + 24 + 3 + (b.text:GetStringWidth() or 130) + 12))
    b:ClearAllPoints()
    b:SetPoint("TOP", above, "BOTTOM", 0, -4)
    b:Show()

    if panel.scroll and not panel.fdjT1QRoom then
        panel.fdjT1QRoom = true
        panel.scroll:SetPoint("TOPLEFT", 4, -66)
    end
end
local function Place()
    local panel = _G.ForeverDungeonJournalTierPanel
    if panel then pcall(PlaceButton, panel) end
end
local baseOpen = FDJ.OpenTierPage
if baseOpen then
    FDJ.OpenTierPage = function(...)
        local r = baseOpen(...)
        Place()

        if C_Timer and C_Timer.After then C_Timer.After(0, Place) end
        return r
    end
end
