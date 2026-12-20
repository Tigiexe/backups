

































































local FDJ = _G.ForeverDungeonJournal_NS
if not FDJ then return end

local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local GLOW = "Interface\\AddOns\\ForeverDungeonJournal\\Media\\TickGlow"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local EDGE = "Interface\\Tooltips\\UI-Tooltip-Border"
local REAL_ITEM = 226404
local REAL_CURRENCY = 3469
local REAL_CAP = 165
local REAL_ICON = "Interface\\Icons\\INV_Misc_Coin_16"




local NAMES = {
    enUS = "Tarnished Undermine Real",
    deDE = "Angelaufener Real aus Undermine",
    frFR = "Réal de Terremine terni",
    esES = "Real deslustrado de Minahonda",
    itIT = "Tarnished Undermine Real",
    ptBR = "Real da Inframina Desgastado",
    ruRU = "Потускневший реал Нижней шахты",
    koKR = "빛바랜 언더마인화",
    zhCN = "褐色的安德麦雷亚尔",
    zhTW = "黯淡的幽坑城真币",
}

do
    local strings = {
        enUS = { REALS_CRATE_CONTAINS = "Can contain", REALS_CRATE_CLICK = "Click to see what it can contain.",
            REALS_ONLY_MINE = "Only for me", REALS_DROPS = "Drops once a day from bosses from high level dungeons, starting from Sunken Temple.", REALS_REDEEM = "Redeem in Booty Bay",
            REALS_ICON_TIP = "All the rewards you can get with them.",
            REALS_TRACK = "Track Reals", REALS_TRACK_TIP = "Shows on the dungeon cards (bottom right) how many Reals you have looted there today, and in each dungeon's boss list whether a boss's Real is still there for you today (faded: looted).",
            REALS_TRACK_NEW = "You can now track Reals",
            OPT_SHOW_REALS = "Show Tarnished Undermine Real",
            OPT_SHOW_REALS_TIP = "Shows the Tarnished Undermine Real icon on the journal's home page. Untick it to hide the icon; you can also right-click the icon and pick Hide." },
        deDE = { REALS_CRATE_CONTAINS = "Kann enthalten", REALS_CRATE_CLICK = "Klicken, um zu sehen, was sie enthalten kann.",
            REALS_ONLY_MINE = "Nur für mich", REALS_DROPS = "Fällt einmal am Tag bei Bossen in hochstufigen Dungeons, ab dem Tempel von Atal'Hakkar.", REALS_REDEEM = "In der Beutebucht einlösen",
            REALS_ICON_TIP = "Alle Belohnungen, die du dafür bekommen kannst.",
            REALS_TRACK = "Reals verfolgen", REALS_TRACK_TIP = "Zeigt auf den Dungeon-Karten (unten rechts), wie viele Reals du dort heute geplündert hast, und in der Bossliste jedes Dungeons, ob das Real eines Bosses heute noch für dich da ist (blass: geplündert).",
            REALS_TRACK_NEW = "Du kannst jetzt Reals verfolgen",
            OPT_SHOW_REALS = "Angelaufener Real aus Undermine anzeigen",
            OPT_SHOW_REALS_TIP = "Zeigt das Symbol „Angelaufener Real aus Undermine“ auf der Startseite des Journals. Entferne den Haken, um es auszublenden; geht auch per Rechtsklick auf das Symbol → Ausblenden." },
        frFR = { REALS_CRATE_CONTAINS = "Peut contenir", REALS_CRATE_CLICK = "Cliquez pour voir ce qu'elle peut contenir.",
            REALS_ONLY_MINE = "Seulement pour moi", REALS_DROPS = "Tombe une fois par jour sur les boss des donjons de haut niveau, à partir du temple d'Atal'Hakkar.", REALS_REDEEM = "À échanger à Baie-du-Butin",
            REALS_ICON_TIP = "Toutes les récompenses que vous pouvez obtenir avec.",
            REALS_TRACK = "Suivre les réaux", REALS_TRACK_TIP = "Affiche sur les cartes des donjons (en bas à droite) combien de réaux vous y avez pillés aujourd'hui, et dans la liste des boss de chaque donjon si le réal d'un boss vous attend encore aujourd'hui (estompé : pillé).",
            REALS_TRACK_NEW = "Vous pouvez maintenant suivre les réaux",
            OPT_SHOW_REALS = "Afficher Réal de Terremine terni",
            OPT_SHOW_REALS_TIP = "Affiche l'icône Réal de Terremine terni sur la page d'accueil du journal. Décochez-la pour masquer l'icône ; clic droit sur l'icône → Masquer fonctionne aussi." },
        esES = { REALS_CRATE_CONTAINS = "Puede contener", REALS_CRATE_CLICK = "Haz clic para ver lo que puede contener.",
            REALS_ONLY_MINE = "Solo para mí", REALS_DROPS = "Cae una vez al día de los jefes de mazmorras de nivel alto, a partir del Templo de Atal'Hakkar.", REALS_REDEEM = "Canjéalos en Bahía del Botín",
            REALS_ICON_TIP = "Todas las recompensas que puedes conseguir con ellos.",
            REALS_TRACK = "Seguir reales", REALS_TRACK_TIP = "Muestra en las tarjetas de las mazmorras (abajo a la derecha) cuántos reales has saqueado hoy allí, y en la lista de jefes de cada mazmorra si el real de un jefe sigue ahí para ti hoy (atenuado: saqueado).",
            REALS_TRACK_NEW = "Ya puedes seguir los reales",
            OPT_SHOW_REALS = "Mostrar Real deslustrado de Minahonda",
            OPT_SHOW_REALS_TIP = "Muestra el icono de Real deslustrado de Minahonda en la página de inicio del diario. Desmárcala para ocultar el icono; también puedes hacer clic derecho en el icono y elegir Ocultar." },
        itIT = { REALS_CRATE_CONTAINS = "Può contenere", REALS_CRATE_CLICK = "Clicca per vedere cosa può contenere.",
            REALS_ONLY_MINE = "Solo per me", REALS_DROPS = "Si ottiene una volta al giorno dai boss dei dungeon di alto livello, a partire dal Tempio Sommerso.", REALS_REDEEM = "Riscattali a Baia del Bottino",
            REALS_ICON_TIP = "Tutte le ricompense che puoi ottenere con essi.",
            REALS_TRACK = "Traccia i Real", REALS_TRACK_TIP = "Mostra sulle schede dei dungeon (in basso a destra) quanti Real hai raccolto lì oggi, e nell'elenco dei boss di ogni dungeon se il Real di un boss è ancora lì per te oggi (sbiadito: raccolto).",
            REALS_TRACK_NEW = "Ora puoi tracciare i Real",
            OPT_SHOW_REALS = "Mostra Tarnished Undermine Real",
            OPT_SHOW_REALS_TIP = "Mostra l'icona Tarnished Undermine Real nella pagina iniziale del diario. Togli la spunta per nasconderla; puoi anche fare clic destro sull'icona e scegliere Nascondi." },
        ptBR = { REALS_CRATE_CONTAINS = "Pode conter", REALS_CRATE_CLICK = "Clique para ver o que ela pode conter.",
            REALS_ONLY_MINE = "Só para mim", REALS_DROPS = "Cai uma vez por dia de chefes de masmorras de nível alto, a partir do Templo de Atal'Hakkar.", REALS_REDEEM = "Troque em Angra do Butim",
            REALS_ICON_TIP = "Todas as recompensas que você pode obter com eles.",
            REALS_TRACK = "Rastrear Reais", REALS_TRACK_TIP = "Mostra nos cartões das masmorras (canto inferior direito) quantos Reais você saqueou lá hoje e, na lista de chefes de cada masmorra, se o Real de um chefe ainda está lá para você hoje (esmaecido: saqueado).",
            REALS_TRACK_NEW = "Agora você pode rastrear Reais",
            OPT_SHOW_REALS = "Mostrar Real da Inframina Desgastado",
            OPT_SHOW_REALS_TIP = "Mostra o ícone de Real da Inframina Desgastado na página inicial do diário. Desmarque para ocultar o ícone; você também pode clicar com o botão direito no ícone e escolher Ocultar." },
        ruRU = { REALS_CRATE_CONTAINS = "Может содержать", REALS_CRATE_CLICK = "Нажмите, чтобы увидеть, что может быть внутри.",
            REALS_ONLY_MINE = "Только для меня", REALS_DROPS = "Выпадает раз в день с боссов подземелий высокого уровня, начиная с Затонувшего храма.", REALS_REDEEM = "Обменять в Пиратской Бухте",
            REALS_ICON_TIP = "Все награды, которые можно за них получить.",
            REALS_TRACK = "Отслеживать реалы", REALS_TRACK_TIP = "Показывает на карточках подземелий (внизу справа), сколько реалов вы там добыли сегодня, а в списке боссов каждого подземелья — ждёт ли вас сегодня ещё реал босса (бледный — добыт).",
            REALS_TRACK_NEW = "Теперь вы можете отслеживать реалы",
            OPT_SHOW_REALS = "Показывать «Потускневший реал Нижней шахты»",
            OPT_SHOW_REALS_TIP = "Показывает значок «Потускневший реал Нижней шахты» на главной странице журнала. Снимите галочку, чтобы скрыть значок; также можно щёлкнуть по значку правой кнопкой и выбрать «Скрыть»." },
        koKR = { REALS_CRATE_CONTAINS = "포함될 수 있는 아이템", REALS_CRATE_CLICK = "클릭하면 들어 있을 수 있는 아이템을 볼 수 있습니다.",
            REALS_ONLY_MINE = "나를 위한 것만", REALS_DROPS = "아탈학카르 신전부터 고레벨 던전의 우두머리에게서 하루에 한 번 획득합니다.", REALS_REDEEM = "무법항에서 교환",
            REALS_ICON_TIP = "이것으로 얻을 수 있는 모든 보상입니다.",
            REALS_TRACK = "언더마인화 추적", REALS_TRACK_TIP = "던전 카드(오른쪽 아래)에 오늘 그곳에서 획득한 언더마인화 수를 보여 주고, 각 던전의 우두머리 목록에서 우두머리의 언더마인화를 오늘 아직 얻을 수 있는지 보여 줍니다(흐리게: 획득함).",
            REALS_TRACK_NEW = "이제 언더마인화를 추적할 수 있습니다",
            OPT_SHOW_REALS = "빛바랜 언더마인화 표시",
            OPT_SHOW_REALS_TIP = "도감 첫 페이지에 빛바랜 언더마인화 아이콘을 표시합니다. 체크를 해제하면 아이콘이 숨겨지며, 아이콘을 우클릭하고 숨기기를 선택해도 됩니다." },
        zhCN = { REALS_CRATE_CONTAINS = "可能包含", REALS_CRATE_CLICK = "点击查看可能包含的物品。",
            REALS_ONLY_MINE = "仅限自己", REALS_DROPS = "从阿塔哈卡神庙开始，高等级地下城的首领每天掉落一次。", REALS_REDEEM = "在藏宝海湾兑换",
            REALS_ICON_TIP = "可以用它们换取的所有奖励。",
            REALS_TRACK = "追踪雷亚尔", REALS_TRACK_TIP = "在地下城卡片右下角显示你今天在那里拾取了多少雷亚尔，并在每个地下城的首领列表中显示首领的雷亚尔今天是否还在等你（变淡：已拾取）。",
            REALS_TRACK_NEW = "你现在可以追踪雷亚尔了",
            OPT_SHOW_REALS = "显示褐色的安德麦雷亚尔",
            OPT_SHOW_REALS_TIP = "在日志首页显示褐色的安德麦雷亚尔图标。取消勾选即可隐藏图标；也可以右键点击图标并选择隐藏。" },
        zhTW = { REALS_CRATE_CONTAINS = "可能包含", REALS_CRATE_CLICK = "點擊查看可能包含的物品。",
            REALS_ONLY_MINE = "僅限自己", REALS_DROPS = "從阿塔哈卡神廟開始，高等級地城的首領每天掉落一次。", REALS_REDEEM = "在藏寶海灣兌換",
            REALS_ICON_TIP = "可以用它們換取的所有獎勵。",
            REALS_TRACK = "追蹤真币", REALS_TRACK_TIP = "在地城卡片右下角顯示你今天在那裡拾取了多少真币，並在每個地城的首領列表中顯示首領的真币今天是否還在等你（變淡：已拾取）。",
            REALS_TRACK_NEW = "你現在可以追蹤真币了",
            OPT_SHOW_REALS = "顯示黯淡的幽坑城真币",
            OPT_SHOW_REALS_TIP = "在日誌首頁顯示黯淡的幽坑城真币圖示。取消勾選即可隱藏圖示；也可以右鍵點擊圖示並選擇隱藏。" },
    }
    strings.esMX = strings.esES
    for locale, entries in pairs(strings) do
        local t = FDJ.Locales and FDJ.Locales[locale]
        if t then
            for key, value in pairs(entries) do
                if t[key] == nil then t[key] = value end
            end
        end
    end
end

local function L(key, ...)
    if FDJ.L then return FDJ.L(key, ...) end
    return key
end
local function ClientText()
    return not FDJ.CanUseClientLocalizedText or FDJ.CanUseClientLocalizedText()
end
local function Num(v, default)
    v = tonumber(v)
    if not v or v <= 0 then return default end
    return v
end



function FDJ.UndermineRealName()
    if ClientText() then
        local name
        if C_Item and C_Item.GetItemNameByID then
            local ok, v = pcall(C_Item.GetItemNameByID, REAL_ITEM)
            if ok and type(v) == "string" and v ~= "" then name = v end
        end
        if not name and type(GetItemInfo) == "function" then
            local ok, v = pcall(GetItemInfo, REAL_ITEM)
            if ok and type(v) == "string" and v ~= "" then name = v end
        end
        if name then return name end
        if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, REAL_ITEM) end
    end
    local lang = FDJ.GetLanguage and FDJ.GetLanguage() or "enUS"
    if lang == "esMX" then lang = "esES" end
    return NAMES[lang] or NAMES.enUS
end



local function RealIcon()
    local icon
    if C_Item and C_Item.GetItemIconByID then
        local ok, v = pcall(C_Item.GetItemIconByID, REAL_ITEM)
        if ok and v then icon = v end
    end
    if not icon and type(GetItemIcon) == "function" then
        local ok, v = pcall(GetItemIcon, REAL_ITEM)
        if ok and v then icon = v end
    end
    return icon or REAL_ICON
end






function FDJ.RealRoundCoin(owner, tex)
    if not (owner and tex) then return end
    tex:SetTexCoord(0.12, 0.88, 0.12, 0.88)
    if tex.fdjRound or not (owner.CreateMaskTexture and tex.AddMaskTexture) then return end
    local ok, mask = pcall(owner.CreateMaskTexture, owner)
    if not (ok and mask) then return end
    mask:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(tex)
    pcall(tex.AddMaskTexture, tex, mask)
    tex.fdjRound = true
end

local function Journal() return _G.ForeverDungeonJournalFrame end



local REWARDS = {
    { 272151, 5 },
    { 272393, 100 },
    { 272394, 100 },

    { 272395, 100 },
    { 272398, 100 },
    { 272401, 100 },
    { 272396, 100 },
    { 272402, 100 },
    { 272397, 100 },
    { 272399, 100 },
    { 272410, 100 },
    { 272405, 100 },
    { 272403, 100 },
    { 272404, 100 },
    { 272406, 75 },
    { 272407, 75 },
    { 272408, 75 },
    { 272409, 75 },
    { 272411, 75 },
    { 272413, 75 },
    { 272414, 75 },
    { 272415, 75 },
    { 272427, 50 },
    { 272428, 50 },
    { 272429, 50 },
    { 272430, 50 },
    { 272431, 50 },
    { 272432, 50 },
    { 272433, 50 },
    { 272434, 50 },
    { 272435, 50 },
    { 272436, 50 },
    { 272437, 125 },
    { 272438, 125 },
    { 272439, 125 },
    { 272440, 125 },
}

local REWARD_NAMES = {
    [272151] = "Damaged Undermine Supply Crate", [272393] = "Magician's Cord", [272394] = "Penitent's Cinch",
    [272406] = "Channeler's Ring", [272407] = "Blessed Band of Light", [272408] = "Cutthroat's Signet",
    [272409] = "Ring of Awareness", [272411] = "Arcanoweave Cloak", [272413] = "Drape of Recovery",
    [272414] = "Howler's Furs", [272415] = "Stalwart Cloak", [272427] = "Howling Idol", [272428] = "Enraged Idol",
    [272429] = "Idol of Synthesis", [272430] = "Swarming Idol", [272431] = "Tidal Totem",
    [272432] = "Totem of the Maelstrom", [272433] = "Burning Totem", [272434] = "Sentinel's Libram",
    [272435] = "Libram of Law", [272436] = "Libram of Economy", [272437] = "Adaptive Combat Assistant",
    [272438] = "Weakness Analyzer", [272439] = "Serenity Field", [272440] = "Defender's Grip Stabilizer",
    [272395] = "Assassin's Waistguard", [272398] = "Caretaker's Cord", [272401] = "Elunite Cord",
    [272396] = "Shifter's Belt", [272402] = "Prophet's Waistcord", [272397] = "Ranger's Belt",
    [272399] = "Stormseeker's Girdle", [272410] = "Windseeker's Belt", [272405] = "Redeemer's Waistcord",
    [272403] = "Valiant's Waistguard", [272404] = "Vindicator's Belt",
}



local FOR_CLASSES = {
    [272393] = { PRIEST = true, MAGE = true, WARLOCK = true },
    [272394] = { PRIEST = true },
    [272395] = { ROGUE = true },
    [272398] = { DRUID = true },
    [272401] = { DRUID = true },
    [272396] = { DRUID = true },
    [272402] = { SHAMAN = true },
    [272397] = { HUNTER = true },
    [272399] = { SHAMAN = true },
    [272410] = { SHAMAN = true },
    [272405] = { PALADIN = true },
    [272403] = { WARRIOR = true },
    [272404] = { PALADIN = true },
    [272427] = { DRUID = true }, [272428] = { DRUID = true }, [272429] = { DRUID = true }, [272430] = { DRUID = true },
    [272431] = { SHAMAN = true }, [272432] = { SHAMAN = true }, [272433] = { SHAMAN = true },
    [272434] = { PALADIN = true }, [272435] = { PALADIN = true }, [272436] = { PALADIN = true },
}
local function OnlyMine()
    return not (ForeverDungeonJournalDB and ForeverDungeonJournalDB.realsShowAll)
end
local function ForMe(id)
    local need = FOR_CLASSES[id]
    if not need then return true end
    if type(UnitClass) ~= "function" then return true end
    local _, class = UnitClass("player")
    if type(class) ~= "string" then return true end
    return need[class] == true
end
local ROW_H, ROW_GAP, COL_GAP = 52, 6, 10


FDJ.UNDERMINE_REAL_VENDOR = { mapID = 1434, x = 0.285, y = 0.758, label = "Pix Xizzix — Booty Bay", targetName = "Pix Xizzix", display = 121329, npc = 227853 }
local ROW_H_C, ROW_GAP_C = 28, 3

local function Compact()
    return ForeverDungeonJournalDB and ForeverDungeonJournalDB.realsCompact == true or false
end


local function QualityRGB(q)
    q = tonumber(q)
    if not q then return 1, 1, 1 end
    if C_Item and type(C_Item.GetItemQualityColor) == "function" then
        local ok, r, g, b = pcall(C_Item.GetItemQualityColor, q)
        if ok and type(r) == "number" then return r, g, b end
    end
    if type(GetItemQualityColor) == "function" then
        local ok, r, g, b = pcall(GetItemQualityColor, q)
        if ok and type(r) == "number" then return r, g, b end
    end
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if type(c) == "table" and type(c.r) == "number" then return c.r, c.g, c.b end
    local rgb = FDJ.QUALITY_RGB and FDJ.QUALITY_RGB[q]
    if rgb then return rgb[1], rgb[2], rgb[3] end
    return 1, 1, 1
end








local function Remembered()
    if type(ForeverDungeonJournalDB) ~= "table" then return nil end
    if type(ForeverDungeonJournalDB.realItems) ~= "table" then ForeverDungeonJournalDB.realItems = {} end
    return ForeverDungeonJournalDB.realItems
end
local function ClientLocale()
    local ok, loc = pcall(GetLocale)
    return (ok and type(loc) == "string" and loc) or "enUS"
end
local function ItemData(id)
    local name, link, quality

    local get = (C_Item and type(C_Item.GetItemInfo) == "function" and C_Item.GetItemInfo)
        or (type(GetItemInfo) == "function" and GetItemInfo) or nil
    if get then
        local ok, n, l, q = pcall(get, id)
        if ok then name, link, quality = n, l, q end
    end
    if not name and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    if quality == nil and C_Item and C_Item.GetItemQualityByID then
        local ok, q = pcall(C_Item.GetItemQualityByID, id)
        if ok then quality = q end
    end
    local saved = Remembered()
    if saved then
        local mine = saved[id]
        if type(name) == "string" and name ~= "" and tonumber(quality) then
            if type(mine) ~= "table" then mine = {}; saved[id] = mine end
            mine.q = tonumber(quality)
            mine[ClientLocale()] = name
        elseif type(mine) == "table" then
            if not tonumber(quality) then quality = mine.q end
            if not name then name = mine[ClientLocale()] end
        end
    end
    return name, link, quality
end


local function TypeLine(id)
    local itemType, subType, equipLoc
    if C_Item and C_Item.GetItemInfoInstant then
        local ok, _, t, st, loc = pcall(C_Item.GetItemInfoInstant, id)
        if ok then itemType, subType, equipLoc = t, st, loc end
    elseif type(GetItemInfoInstant) == "function" then
        local ok, _, t, st, loc = pcall(GetItemInfoInstant, id)
        if ok then itemType, subType, equipLoc = t, st, loc end
    end
    local slot = type(equipLoc) == "string" and equipLoc ~= "" and _G[equipLoc] or nil
    local misc = _G.MISCELLANEOUS or "Miscellaneous"
    if slot and slot ~= "" then
        if type(subType) == "string" and subType ~= "" and subType ~= misc and subType ~= slot then
            return slot .. ", " .. subType
        end
        return slot
    end
    if type(subType) == "string" and subType ~= "" and subType ~= misc then return subType end
    return type(itemType) == "string" and itemType or ""
end

local function RealCount()
    local function Plain(v)
        if type(issecretvalue) == "function" and issecretvalue(v) then return nil end
        return tonumber(v)
    end
    local have, cap
    if C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
        local ok, info = pcall(C_CurrencyInfo.GetCurrencyInfo, REAL_CURRENCY)
        if ok and type(info) == "table" then have, cap = Plain(info.quantity), Plain(info.maxQuantity) end
    end
    if have == nil and type(GetCurrencyInfo) == "function" then
        local ok, _, amount, _, _, _, total = pcall(GetCurrencyInfo, REAL_CURRENCY)
        if ok then have, cap = Plain(amount), Plain(total) end
    end
    if have == nil then return nil end
    if not cap or cap <= 0 then cap = REAL_CAP end
    return have, cap
end
local function Theme()
    return (FDJ.THEMES and FDJ.THEMES["Hall of Thanes"]) or {}
end
local function ItemIconOf(id)
    if C_Item and C_Item.GetItemIconByID then
        local ok, v = pcall(C_Item.GetItemIconByID, id)
        if ok and v then return v end
    end
    if type(GetItemIcon) == "function" then
        local ok, v = pcall(GetItemIcon, id)
        if ok and v then return v end
    end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end














local CRATE_ID, CRATE_OPENED = 272151, 457
local CRATE = {
    { 13465, "Mountain Silversage", 1, 2, 5, 10.9 },
    { 13466, "Plaguebloom", 1, 2, 5, 10.5 },
    { 8846, "Gromsblood", 1, 2, 5, 10.2 },
    { 13467, "Icecap", 1, 2, 5, 8.8 },
    { 15417, "Devilsaur Leather", 1, 2, 3, 8.6 },
    { 13755, "Raw Winter Squid", 1, 2, 4, 8.4 },
    { 10620, "Thorium Ore", 1, 2, 5, 8.2 },
    { 13463, "Dreamfoil", 1, 2, 5, 7.2 },
    { 13422, "Stonescale Eel", 1, 2, 5, 6.8 },
    { 12820, "Winterfall Firewater", 1, 2, 3, 6.7 },
    { 14344, "Large Brilliant Shard", 3, 1, 3, 6.4 },
    { 13468, "Black Lotus", 2, 1, 1, 6.2 },
    { 7078, "Essence of Fire", 2, 1, 1, 5.6 },
    { 16203, "Greater Eternal Essence", 2, 2, 3, 4.1 },
    { 12363, "Arcane Crystal", 2, 1, 1, 3.8 },
    { 7082, "Essence of Air", 2, 1, 1, 3.7 },
    { 7080, "Essence of Water", 2, 1, 1, 3.6 },
    { 12811, "Righteous Orb", 2, 1, 1, 2.1 },
    { 12364, "Huge Emerald", 2, 1, 1, 0.8 },
}
local cratePop
local function CratePopup(row)
    if cratePop and cratePop:IsShown() and cratePop.row == row then cratePop:Hide() return end
    local p = cratePop
    if not p then





        p = CreateFrame("Frame", "ForeverDungeonJournalCrateContents", UIParent, "BackdropTemplate")
        cratePop = p
        p:SetScript("OnUpdate", function(self)
            if not (self.row and self.row:IsVisible() and self.row.itemID == CRATE_ID) then self:Hide() end
        end)



        p:SetFrameStrata("FULLSCREEN_DIALOG")
        p:SetToplevel(true)
        p:SetClampedToScreen(true)
        p:EnableMouse(true)
        p:SetBackdrop({ bgFile = WHITE, edgeFile = EDGE, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        p:SetBackdropColor(0.07, 0.05, 0.03, 0.97)
        p:SetBackdropBorderColor(0.72, 0.56, 0.28, 1)
        p.title = p:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontNormal")
        p.title:SetPoint("TOPLEFT", 12, -10)
        p.title:SetTextColor(1.00, 0.82, 0.27)
        p.close = CreateFrame("Button", nil, p, "UIPanelCloseButton")
        p.close:SetSize(24, 24)
        p.close:SetPoint("TOPRIGHT", -2, -2)
        p.lines = {}
        for i, entry in ipairs(CRATE) do
            local line = CreateFrame("Button", nil, p)
            line:SetHeight(18)
            line:SetPoint("TOPLEFT", 10, -30 - (i - 1) * 19)
            line:SetPoint("RIGHT", -10, 0)
            line:RegisterForClicks("LeftButtonUp")
            line.icon = line:CreateTexture(nil, "ARTWORK")
            line.icon:SetSize(16, 16)
            line.icon:SetPoint("LEFT", 0, 0)
            line.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            line.pct = line:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontHighlightSmall")
            line.pct:SetPoint("RIGHT", 0, 0)
            line.pct:SetWidth(40)
            line.pct:SetJustifyH("RIGHT")
            line.stack = line:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontHighlightSmall")
            line.stack:SetPoint("RIGHT", line.pct, "LEFT", -6, 0)
            line.stack:SetWidth(30)
            line.stack:SetJustifyH("RIGHT")
            line.stack:SetTextColor(0.75, 0.75, 0.75)
            line.name = line:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontHighlightSmall")
            line.name:SetPoint("LEFT", line.icon, "RIGHT", 6, 0)
            line.name:SetPoint("RIGHT", line.pct, "LEFT", -6, 0)
            line.stack:Hide()
            line.name:SetJustifyH("LEFT")
            line.name:SetWordWrap(false)
            line.hl = line:CreateTexture(nil, "HIGHLIGHT")
            line.hl:SetAllPoints()
            line.hl:SetColorTexture(1, 0.82, 0.27, 0.12)
            line.entry = entry
            line:SetScript("OnEnter", function(self)
                if not GameTooltip then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.entry[1])
                GameTooltip:Show()
            end)
            line:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
            line:SetScript("OnClick", function(self)
                if IsModifiedClick and IsModifiedClick() and HandleModifiedItemClick then
                    local _, link = ItemData(self.entry[1])
                    if link then HandleModifiedItemClick(link) end
                end
            end)
            p.lines[i] = line
        end
        p:SetWidth(300)
    end
    p.row = row
    p.title:SetText(L("REALS_CRATE_CONTAINS"))
    for _, line in ipairs(p.lines) do
        local e = line.entry
        local name, _, quality = ItemData(e[1])
        quality = tonumber(quality) or e[3]
        line.icon:SetTexture(ItemIconOf(e[1]))
        line.name:SetText(name or e[2])
        line.name:SetTextColor(QualityRGB(quality))
        line.pct:SetText(string.format("%.1f%%", e[6]))
    end


    p:SetHeight(30 + #CRATE * 19 + 10)
    do
        local j = Journal()
        local js = j and j.GetEffectiveScale and j:GetEffectiveScale()
        local us = UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()
        if js and us and us > 0 then p:SetScale(js / us) end
    end
    p:ClearAllPoints()
    p:SetPoint("TOPLEFT", row, "TOPRIGHT", 6, 0)
    p:Show()
    p:Raise()
end


local panel



local function HideList(f)
    for _, part in ipairs({ f.homeScroll, f.homeEmptyText, f.homeShowAllButton, f.hideDungeonsButton }) do
        if part then part:Hide() end
    end
    if FDJ.HideHomeTop then pcall(FDJ.HideHomeTop, f) end
end

local function MakeRewardRow(parent)
    local row = CreateFrame("Button", nil, parent, "BackdropTemplate")
    row:SetHeight(ROW_H)
    row:RegisterForClicks("LeftButtonUp")
    row:SetBackdrop({ bgFile = WHITE, edgeFile = EDGE, edgeSize = 10, insets = { left = 2, right = 2, top = 2, bottom = 2 } })
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(38, 38)
    row.icon:SetPoint("LEFT", 10, 0)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.coin = row:CreateTexture(nil, "ARTWORK")
    row.coin:SetSize(16, 16)
    row.coin:SetPoint("RIGHT", -10, 0)
    FDJ.RealRoundCoin(row, row.coin)
    row.cost = row:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontNormal")
    row.cost:SetPoint("RIGHT", row.coin, "LEFT", -4, 0)
    row.cost:SetJustifyH("RIGHT")
    row.cost:SetTextColor(1.00, 0.82, 0.27)
    row.name = row:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontNormal")
    row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, -4)
    row.name:SetPoint("RIGHT", row.cost, "LEFT", -8, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row.slot = row:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontHighlightSmall")
    row.slot:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -5)
    row.slot:SetPoint("RIGHT", row.cost, "LEFT", -8, 0)
    row.slot:SetJustifyH("LEFT")
    row.slot:SetWordWrap(false)
    row:SetScript("OnEnter", function(self)
        self.fdjHover = true
        local c = Theme().rowSelected or { 0.36, 0.22, 0.08, 0.95 }
        self:SetBackdropColor(c[1], c[2], c[3], 1)
        if not GameTooltip or not self.itemID then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.itemID)
        if self.itemID == CRATE_ID then GameTooltip:AddLine(L("REALS_CRATE_CLICK"), 0.25, 1, 0.25, true) end
        GameTooltip:Show()


        if FDJ.GameTooltipShiftCompare then FDJ.GameTooltipShiftCompare(self) end
    end)
    row:SetScript("OnLeave", function(self)
        self.fdjHover = nil
        local c = Theme().lootRow or { 0.17, 0.11, 0.06, 0.94 }
        self:SetBackdropColor(c[1], c[2], c[3], c[4] or 0.94)
        if GameTooltip then GameTooltip:Hide() end
    end)
    row:SetScript("OnHide", function(self) self.fdjHover = nil end)

    row:SetScript("OnClick", function(self)
        if not self.itemID then return end
        if IsModifiedClick and IsModifiedClick() and HandleModifiedItemClick then
            local _, link = ItemData(self.itemID)
            if link then HandleModifiedItemClick(link) end
        elseif self.itemID == CRATE_ID then
            CratePopup(self)
        end
    end)
    return row
end

local function Layout()
    if not panel then return end
    panel.icon:SetTexture(RealIcon())
    panel.title:SetText(FDJ.UndermineRealName())

    local have, cap = RealCount()
    panel.count:SetText(have and (tostring(have) .. " / " .. tostring(cap)) or "")
    panel.count:SetShown(have ~= nil)
    local theme = Theme()
    local back, border = theme.lootRow or { 0.17, 0.11, 0.06, 0.94 }, theme.border or { 0.52, 0.36, 0.16, 1 }

    panel.info:SetText(L("REALS_DROPS"))

    panel.mine.label:SetText(L("REALS_ONLY_MINE"))
    panel.mine:SetChecked(OnlyMine())
    local mineW = 22 + 2 + math.ceil(Num(panel.mine.label:GetStringWidth(), 70))
    panel.mine:SetHitRectInsets(0, -(mineW - 22), 0, 0)
    panel.mine:ClearAllPoints()
    panel.mine:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -8 - (mineW - 22), -30)
    panel.info:SetWidth(math.max(200, Num(panel:GetWidth(), 860) - 16 - mineW - 16))
    panel.vendorText:SetText(L("REALS_REDEEM"))
    local vendor = FDJ.UNDERMINE_REAL_VENDOR
    if FDJ.DrawMobPortrait then
        pcall(FDJ.DrawMobPortrait, panel.vendor.tex, vendor.display)
    else
        panel.vendor.tex:SetTexture("Interface\\CharacterFrame\\TempPortrait")
    end
    local top = 36 + math.ceil(Num(panel.info:GetStringHeight(), 14)) + 8
    panel.vendor:ClearAllPoints()
    panel.vendor:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -top)
    top = top + 32 + 10
    panel.scroll:ClearAllPoints()
    panel.scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, -top)
    panel.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -22, 2)
    local compact = Compact()
    panel.compact.text:SetText(L(compact and "LOOT_DETAILED" or "LOOT_COMPACT"))
    panel.compact:SetWidth(math.max(104, math.ceil(Num(panel.compact.text:GetStringWidth(), 80) + 20)))
    if panel.track then
        local on = FDJ.RealTrackOn and FDJ.RealTrackOn()
        panel.track.text:SetText(L("REALS_TRACK"))



        local w = math.ceil(Num(panel.track.text:GetStringWidth(), 100) + 52)
        panel.track:SetWidth(w)

        local f = _G.ForeverDungeonJournalFrame
        local y = 30
        local icon = f and f.realsButton
        local top = panel:GetTop()
        if icon and icon:IsShown() and top then
            local _, cy = icon:GetCenter()
            if cy then y = cy - top end
        end
        local x = 0
        local left, mid = panel:GetLeft(), select(1, panel:GetCenter())
        if left and mid then
            local reach = 0
            for _, other in ipairs({ f and f.pvpButton or false, icon or false }) do
                if other and other:IsShown() and other:GetRight() then reach = math.max(reach, other:GetRight()) end
            end
            if reach > 0 and mid - w / 2 < reach + 16 then x = reach + 16 + w / 2 - mid end
        end
        panel.track:ClearAllPoints()
        panel.track:SetPoint("CENTER", panel, "TOP", x, y)
        panel.track:SetBackdropColor(on and 0.22 or 0.12, on and 0.17 or 0.10, on and 0.06 or 0.08, 0.95)
        panel.track:SetBackdropBorderColor(on and 1.00 or 0.52, on and 0.82 or 0.33, on and 0.20 or 0.11, 1)
        panel.track.text:SetTextColor(on and 1.00 or 0.62, on and 0.82 or 0.58, on and 0.10 or 0.52)
        panel.track.coin:SetDesaturated(not on)
        panel.track.coin:SetAlpha(on and 1 or 0.55)
    end
    local rowH, rowGap = compact and ROW_H_C or ROW_H, compact and ROW_GAP_C or ROW_GAP
    local width = math.max(300, math.floor((Num(panel.scroll:GetWidth(), 760)) - 4))
    panel.content:SetWidth(width)
    local cols = width >= 640 and 2 or 1
    local rowW = math.floor((width - (cols - 1) * COL_GAP) / cols)
    local english = (GetLocale and GetLocale() or "enUS") == "enUS"
    local coin = RealIcon()

    local shown = {}
    for _, entry in ipairs(REWARDS) do
        if not OnlyMine() or ForMe(entry[1]) then shown[#shown + 1] = entry end
    end
    for i, entry in ipairs(shown) do
        local id, cost = entry[1], entry[2]
        local row = panel.rows[i] or MakeRewardRow(panel.content)
        panel.rows[i] = row
        row.itemID = id
        local name, _, quality = ItemData(id)
        row:SetHeight(rowH)
        row.icon:SetSize(compact and 22 or 38, compact and 22 or 38)
        row.icon:ClearAllPoints()
        row.icon:SetPoint("LEFT", compact and 5 or 10, 0)
        row.name:ClearAllPoints()
        if compact then
            row.name:SetPoint("LEFT", row.icon, "RIGHT", 7, 0)
        else
            row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, -4)
        end
        row.name:SetPoint("RIGHT", row.cost, "LEFT", -8, 0)
        row.name:SetFontObject(compact and "ForeverDJ_GameFontNormalSmall" or "ForeverDJ_GameFontNormal")
        row.cost:SetFontObject(compact and "ForeverDJ_GameFontNormalSmall" or "ForeverDJ_GameFontNormal")
        row.coin:SetSize(compact and 14 or 16, compact and 14 or 16)
        row.slot:SetShown(not compact)
        row.icon:SetTexture(ItemIconOf(id))
        row.name:SetText(name or (english and REWARD_NAMES[id]) or "")
        row.name:SetTextColor(QualityRGB(quality))
        row.cost:SetTextColor(1.00, 0.82, 0.27)
        row.slot:SetText(TypeLine(id))
        row.slot:SetTextColor(0.82, 0.74, 0.60)
        row.cost:SetText(tostring(cost))
        row.coin:SetTexture(coin)






        if row.fdjHover then
            local c = theme.rowSelected or { 0.36, 0.22, 0.08, 0.95 }
            row:SetBackdropColor(c[1], c[2], c[3], 1)
        else
            row:SetBackdropColor(back[1], back[2], back[3], back[4] or 0.94)
        end
        row:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 1)
        local col = (i - 1) % cols
        local line = math.floor((i - 1) / cols)
        row:SetWidth(rowW)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", panel.content, "TOPLEFT", col * (rowW + COL_GAP), -(line * (rowH + rowGap)))
        row:Show()
    end
    for i = #shown + 1, #panel.rows do panel.rows[i]:Hide() end
    local lines = math.ceil(#shown / cols)
    local height = lines * (rowH + rowGap)
    panel.content:SetHeight(math.max(1, height))
    local bar = rawget(panel.scroll, "ScrollBar") or _G["ForeverDungeonJournalRealsScrollScrollBar"]
    if type(bar) == "table" and bar.SetShown then bar:SetShown(height > Num(panel.scroll:GetHeight(), 0) + 1) end
end

local function Build(f)
    if panel then return panel end
    local home = f.homePanel
    panel = CreateFrame("Frame", "ForeverDungeonJournalRealsPanel", home)
    panel:SetPoint("TOPLEFT", home, "TOPLEFT", 14, -62)
    panel:SetPoint("BOTTOMRIGHT", home, "BOTTOMRIGHT", -14, 12)
    panel:SetFrameLevel((tonumber(home:GetFrameLevel()) or 1) + 6)
    panel:EnableMouse(true)
    panel.icon = panel:CreateTexture(nil, "ARTWORK")
    panel.icon:SetSize(26, 26)
    panel.icon:SetPoint("TOPLEFT", 6, -2)
    FDJ.RealRoundCoin(panel, panel.icon)
    panel.title = panel:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontNormalLarge")
    panel.title:SetPoint("LEFT", panel.icon, "RIGHT", 8, 0)
    panel.count = panel:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontHighlightLarge")
    panel.count:SetPoint("LEFT", panel.title, "RIGHT", 12, 0)
    panel.title:SetTextColor(1.00, 0.82, 0.27)

    panel.compact = CreateFrame("Button", nil, panel, "BackdropTemplate")
    panel.compact:SetSize(104, 20)
    panel.compact:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -6, -4)
    panel.compact:SetBackdrop({ bgFile = WHITE, edgeFile = EDGE, edgeSize = 9, insets = { left = 2, right = 2, top = 2, bottom = 2 } })
    panel.compact:SetBackdropColor(0.12, 0.10, 0.08, 0.95)
    panel.compact:SetBackdropBorderColor(0.52, 0.33, 0.11, 1)
    panel.compact.text = panel.compact:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontNormalSmall")
    panel.compact.text:SetPoint("CENTER")
    panel.compact:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    panel.compact:SetScript("OnClick", function()
        ForeverDungeonJournalDB = ForeverDungeonJournalDB or {}
        ForeverDungeonJournalDB.realsCompact = not Compact() or nil
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then
            pcall(PlaySound, SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        end
        if panel.scroll.SetVerticalScroll then panel.scroll:SetVerticalScroll(0) end
        Layout()
    end)







    panel.track = CreateFrame("Button", nil, panel, "BackdropTemplate")
    panel.track:SetSize(190, 32)
    panel.track:SetBackdrop({ bgFile = WHITE, edgeFile = EDGE, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    panel.track.coin = panel.track:CreateTexture(nil, "ARTWORK")
    panel.track.coin:SetSize(22, 22)
    panel.track.coin:SetPoint("LEFT", 10, 0)
    panel.track.coin:SetTexture(REAL_ICON)
    FDJ.RealRoundCoin(panel.track, panel.track.coin)
    panel.track.text = panel.track:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontNormalLarge")
    panel.track.text:SetPoint("LEFT", panel.track.coin, "RIGHT", 8, 0)
    panel.track:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    panel.track:SetScript("OnClick", function()
        if FDJ.SetRealTrack then FDJ.SetRealTrack(not (FDJ.RealTrackOn and FDJ.RealTrackOn())) end
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then
            pcall(PlaySound, SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        end
        Layout()
    end)
    panel.track:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L("REALS_TRACK"), 1, 0.82, 0)
        GameTooltip:AddLine(L("REALS_TRACK_TIP"), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    panel.track:SetScript("OnLeave", function() GameTooltip:Hide() end)

    panel.mine = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    if FDJ.OwnFonts then FDJ.OwnFonts(panel.mine) end
    panel.mine:SetSize(22, 22)
    panel.mine.label = panel.mine:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontHighlightSmall")
    panel.mine.label:SetPoint("LEFT", panel.mine, "RIGHT", 2, 1)
    panel.mine.label:SetJustifyH("LEFT")
    panel.mine:SetScript("OnClick", function(self)
        ForeverDungeonJournalDB = ForeverDungeonJournalDB or {}
        ForeverDungeonJournalDB.realsShowAll = (not self:GetChecked()) or nil
        if panel.scroll.SetVerticalScroll then panel.scroll:SetVerticalScroll(0) end
        Layout()
    end)

    panel.info = panel:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontHighlight")
    panel.info:SetPoint("TOPLEFT", panel, "TOPLEFT", 8, -36)
    panel.info:SetJustifyH("LEFT")
    panel.info:SetWordWrap(true)
    do
        local t = Theme().text or { 0.93, 0.84, 0.66 }
        panel.info:SetTextColor(t[1], t[2], t[3])
    end
    local b = CreateFrame("Button", nil, panel)
    b:SetSize(32, 32)
    b.disc = b:CreateTexture(nil, "BACKGROUND")
    b.disc:SetTexture(MASK)
    b.disc:SetPoint("CENTER")
    b.disc:SetSize(36, 36)
    b.disc:SetVertexColor(0.62, 0.46, 0.16, 1)
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetAllPoints()
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetTexture(MASK)
    b.hl:SetBlendMode("ADD")
    b.hl:SetAlpha(0.25)
    b.hl:SetAllPoints()
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(FDJ.UNDERMINE_REAL_VENDOR.targetName, 1.00, 0.82, 0.10)
        GameTooltip:AddLine(L("SHOW_LOCATION"), 1, 1, 1)
        GameTooltip:AddLine(L("ITEM_CLICK_MAP"), 0.35, 1.00, 0.35, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function()
        local loc = FDJ.UNDERMINE_REAL_VENDOR
        if loc and FDJ.MapMarkers and FDJ.MapMarkers.ShowRecordedLocationOnMap then
            FDJ.MapMarkers.ShowRecordedLocationOnMap(loc, loc.label)
        end
    end)
    panel.vendor = b
    panel.vendorText = panel:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontNormal")
    panel.vendorText:SetPoint("LEFT", b, "RIGHT", 10, 0)
    panel.vendorText:SetTextColor(1.00, 0.82, 0.27)

    panel.scroll = CreateFrame("ScrollFrame", "ForeverDungeonJournalRealsScroll", panel, "UIPanelScrollFrameTemplate")
    panel.scroll:SetPoint("TOPLEFT", 4, -36)
    panel.scroll:SetPoint("BOTTOMRIGHT", -22, 2)
    panel.content = CreateFrame("Frame", nil, panel.scroll)
    panel.content:SetSize(700, 1)
    panel.scroll:SetScrollChild(panel.content)
    panel.rows = {}
    panel:SetScript("OnSizeChanged", function(self)
        if self:IsShown() then Layout() end
    end)
    panel:SetScript("OnShow", function()
        HideList(f)
        if FDJ.PaintHomeTabs then pcall(FDJ.PaintHomeTabs) end
    end)

    panel:SetScript("OnHide", function()
        if f.homeScroll then f.homeScroll:Show() end
        if f.hideDungeonsButton then f.hideDungeonsButton:Show() end
        if FDJ.ShowHomeTop then pcall(FDJ.ShowHomeTop, f) end
        if home:IsShown() and FDJ.RefreshHomeCards then pcall(FDJ.RefreshHomeCards) end
        if FDJ.PaintHomeTabs then pcall(FDJ.PaintHomeTabs) end
    end)

    home:HookScript("OnHide", function() panel:Hide() end)

    local pending
    panel:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    panel:RegisterEvent("CURRENCY_DISPLAY_UPDATE")
    pcall(panel.RegisterEvent, panel, "ITEM_DATA_LOAD_RESULT")
    panel:SetScript("OnEvent", function(self)
        if pending or not self:IsVisible() then return end
        pending = true
        local function redraw()
            pending = nil
            if self:IsVisible() then Layout() end
        end
        if C_Timer and C_Timer.After then C_Timer.After(0.05, redraw) else redraw() end
    end)
    panel:Hide()
    return panel
end

function FDJ.IsRealsPageShown()
    local f = Journal()
    return panel ~= nil and panel:IsShown() and f ~= nil and f.currentView == "home"
end

function FDJ.HideRealsPage()
    if panel and panel:IsShown() then panel:Hide() end
end

local function ClickBack(f)
    if f and f.currentView ~= "home" and f.backButton then
        local back = f.backButton:GetScript("OnClick")
        if back then pcall(back, f.backButton) end
    end
end

function FDJ.OpenRealsPage()
    local f = Journal()
    if FDJ.ToggleJournal and not (f and f:IsShown()) then pcall(FDJ.ToggleJournal) end
    f = Journal()
    if not (f and f.homePanel) then return end
    ClickBack(f)
    Build(f)
    local tier = _G.ForeverDungeonJournalTierPanel
    if tier and tier:IsShown() then tier:Hide() end
    if FDJ.HidePvPPage then FDJ.HidePvPPage() end
    panel:Show()
    HideList(f)
    Layout()
    if FDJ.PaintHomeTabs then pcall(FDJ.PaintHomeTabs) end
end


local activeBefore = FDJ.ActiveHomeTab
FDJ.ActiveHomeTab = function(...)
    if FDJ.IsRealsPageShown() then return "reals" end
    if activeBefore then return activeBefore(...) end
    return "dungeons"
end

local tierBefore = FDJ.OpenTierPage
if tierBefore then
    FDJ.OpenTierPage = function(...)
        FDJ.HideRealsPage()
        return tierBefore(...)
    end
end
local dungeonsBefore = FDJ.ShowDungeonsTab
if dungeonsBefore then
    FDJ.ShowDungeonsTab = function(...)
        FDJ.HideRealsPage()
        return dungeonsBefore(...)
    end
end



local function Acquired()
    local char = ForeverDungeonJournalCharacterDB
    if type(char) == "table" and char.realsSeen then return true end
    local have = RealCount()
    local found = have ~= nil and have > 0
    if not found and C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
        local ok, info = pcall(C_CurrencyInfo.GetCurrencyInfo, REAL_CURRENCY)
        if ok and type(info) == "table" then
            local seen = info.discovered
            if not (type(issecretvalue) == "function" and issecretvalue(seen)) and seen == true then found = true end
        end
    end
    if found then
        ForeverDungeonJournalCharacterDB = ForeverDungeonJournalCharacterDB or {}
        ForeverDungeonJournalCharacterDB.realsSeen = true
    end
    return found
end



function FDJ.IsRealsIconHidden()
    local choice = ForeverDungeonJournalDB and ForeverDungeonJournalDB.hideReals
    if choice == true then return true end
    if choice == false then return false end
    return not Acquired()
end

local placed
local Place
local function Replace()
    if placed then pcall(Place, placed[1], placed[2], placed[3]) end
end

function FDJ.SetRealsIconHidden(hidden)
    ForeverDungeonJournalDB = ForeverDungeonJournalDB or {}
    ForeverDungeonJournalDB.hideReals = hidden and true or false
    if hidden and FDJ.IsRealsPageShown() and FDJ.ShowDungeonsTab then FDJ.ShowDungeonsTab() end
    Replace()
    if FDJ.RefreshSettingsChecks then pcall(FDJ.RefreshSettingsChecks) end
end


local menu
local function ShowHideMenu(anchor)
    if not menu then
        menu = CreateFrame("Frame", "ForeverDungeonJournalRealsMenu", UIParent, "BackdropTemplate")
        menu:SetFrameStrata("FULLSCREEN_DIALOG")
        menu:EnableMouse(true)
        menu:SetBackdrop({ bgFile = WHITE, edgeFile = EDGE, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        menu:SetBackdropColor(0.055, 0.05, 0.043, 0.98)
        menu:SetBackdropBorderColor(0.57, 0.43, 0.20, 1)
        local item = CreateFrame("Button", nil, menu)
        item:SetPoint("TOPLEFT", 5, -5)
        item:SetPoint("RIGHT", -5, 0)
        item:SetHeight(20)
        item:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        item.text = item:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontHighlight")
        item.text:SetPoint("LEFT", 6, 0)
        item:SetScript("OnClick", function()
            menu:Hide()
            FDJ.SetRealsIconHidden(true)
            if FDJ.OpenSettingsAt then FDJ.OpenSettingsAt("OPT_SHOW_REALS") end
        end)
        menu.hide = item
        menu:SetScript("OnUpdate", function(self, elapsed)
            if self:IsMouseOver() or (self.fdjAnchor and self.fdjAnchor:IsMouseOver()) then
                self.fdjAway = 0
            else
                self.fdjAway = (self.fdjAway or 0) + elapsed
                if self.fdjAway > 0.6 then self:Hide() end
            end
        end)
    end
    menu.hide.text:SetText(L("TIER_HIDE"))
    menu:SetSize(math.max(110, Num(menu.hide.text:GetStringWidth(), 60) + 24), 30)
    menu.fdjAnchor = anchor
    menu.fdjAway = 0
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 4, -2)
    menu:Show()
    if GameTooltip then GameTooltip:Hide() end
end

local function Masked(owner, tex)
    if owner.CreateMaskTexture and tex.AddMaskTexture then
        local mask = owner:CreateMaskTexture()
        mask:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(tex)
        tex:AddMaskTexture(mask)
    end
end

local function BuildButton(frame)
    local home = frame.homePanel
    local b = CreateFrame("Button", nil, home)
    frame.realsButton = b
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetSize(36, 36)
    b:SetFrameLevel((tonumber(home:GetFrameLevel()) or 1) + 5)

    b.halo = b:CreateTexture(nil, "BACKGROUND", nil, -1)
    b.halo:SetTexture(GLOW)
    b.halo:SetBlendMode("ADD")
    b.halo:SetVertexColor(1, 0.82, 0.35)
    b.halo:SetAlpha(0.75)
    b.halo:SetPoint("CENTER")

    b.icon = b:CreateTexture(nil, "ARTWORK", nil, 1)
    b.icon:SetPoint("CENTER")
    b.icon:SetTexture(RealIcon())
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    Masked(b, b.icon)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetTexture(MASK)
    b.hl:SetBlendMode("ADD")
    b.hl:SetAlpha(0.25)
    b.hl:SetPoint("CENTER")
    b:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" then return end
        self.icon:ClearAllPoints()
        self.icon:SetPoint("CENTER", 1, -1)
    end)
    b:SetScript("OnMouseUp", function(self)
        self.icon:ClearAllPoints()
        self.icon:SetPoint("CENTER")
    end)
    b:SetScript("OnClick", function(self, button)
        if button == "RightButton" then ShowHideMenu(self) return end
        if GameTooltip then GameTooltip:Hide() end
        if PlaySound then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.IG_ABILITY_PAGE_TURN) or 836) end
        if FDJ.ActiveHomeTab() ~= "reals" then FDJ.OpenRealsPage() end
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(FDJ.UndermineRealName(), 1, 0.82, 0)
        GameTooltip:AddLine(L("REALS_ICON_TIP"), 1, 1, 1, true)
        GameTooltip:AddLine(L("TIER_HIDE_TIP"), 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end




Place = function(frame, raid, size)
    if not frame or not frame.homePanel or not raid then return end
    placed = { frame, raid, size }
    local b = frame.realsButton or BuildButton(frame)
    size = size or 40
    local inner = math.floor(size * 0.9 + 0.5)
    b:SetSize(inner, inner)
    b.icon:SetSize(inner, inner)
    b.hl:SetSize(inner, inner)
    local glow = math.floor(inner * 1.92 + 0.5)
    b.halo:SetSize(glow, glow)
    local anchor = raid
    for _, other in ipairs({ frame.tierButton or false, frame.onyxiaButton or false, frame.sleepingBagButton or false }) do
        if other and other:IsShown() then anchor = other break end
    end
    b:ClearAllPoints()
    b:SetPoint("LEFT", anchor, "RIGHT", size >= 40 and 12 or (size >= 30 and 10 or 8), 0)
    b:SetShown(not FDJ.IsRealsIconHidden())

    for _, other in ipairs({ frame.tierButton or false, frame.onyxiaButton or false, frame.sleepingBagButton or false }) do
        if other and not other.fdjRealsHooked then
            other.fdjRealsHooked = true
            other:HookScript("OnShow", Replace)
            other:HookScript("OnHide", Replace)
        end
    end
end





do
    local warm = CreateFrame("Frame")
    warm:RegisterEvent("PLAYER_ENTERING_WORLD")
    warm:SetScript("OnEvent", function(self)
        self:UnregisterAllEvents()
        if not (C_Item and type(C_Item.RequestLoadItemDataByID) == "function") then return end
        local function Missing()
            local saved, loc, list = Remembered(), ClientLocale(), {}
            for _, entry in ipairs(REWARDS) do
                local mine = saved and saved[entry[1]]
                if not (type(mine) == "table" and mine.q and mine[loc]) then list[#list + 1] = entry[1] end
            end
            return list
        end
        local function Keep()
            for _, id in ipairs(Missing()) do pcall(ItemData, id) end
        end
        local function Ask()
            local list = Missing()
            if #list == 0 then return end
            for _, id in ipairs(list) do pcall(C_Item.RequestLoadItemDataByID, id) end
            if C_Timer and C_Timer.After then C_Timer.After(5, Keep) end
        end
        if C_Timer and C_Timer.After then C_Timer.After(3, Ask) else Ask() end
    end)
end




do
    local watch = CreateFrame("Frame")
    watch:RegisterEvent("PLAYER_ENTERING_WORLD")
    watch:RegisterEvent("CURRENCY_DISPLAY_UPDATE")
    watch:SetScript("OnEvent", function(self, event, currencyType)
        if event == "CURRENCY_DISPLAY_UPDATE" and type(currencyType) == "number"
            and not (type(issecretvalue) == "function" and issecretvalue(currencyType))
            and currencyType ~= REAL_CURRENCY then
            return
        end
        local char = ForeverDungeonJournalCharacterDB
        if type(char) == "table" and char.realsSeen then
            self:UnregisterAllEvents()
            Replace()
            return
        end
        if Acquired() then
            self:UnregisterAllEvents()
            Replace()
        end
    end)
end





local PlaceBefore = FDJ.PlaceSleepingBagButton
FDJ.PlaceSleepingBagButton = function(frame, raid, size, ...)
    if PlaceBefore then pcall(PlaceBefore, frame, raid, size, ...) end
    pcall(Place, frame, raid, size)
    if FDJ.PaintHomeTabs then pcall(FDJ.PaintHomeTabs) end
end


















do
    local COIN = "|T" .. REAL_ICON .. ":16:16:0:0:64:64:5:59:5:59|t"






    local countFont
    local function CountFont()
        if countFont ~= nil then return countFont or nil end
        countFont = false
        local defs = {
            { "roman", "Fonts\\FRIZQT__.TTF", 13 }, { "korean", "Fonts\\2002.TTF", 14 },
            { "simplifiedchinese", "Fonts\\ARKai_T.ttf", 18 }, { "traditionalchinese", "Fonts\\blei00d.TTF", 18 },
            { "russian", "Fonts\\FRIZQT___CYR.TTF", 13 },
        }
        local made
        if type(CreateFontFamily) == "function" then
            local members = {}
            for i, d in ipairs(defs) do members[i] = { alphabet = d[1], file = d[2], height = d[3], flags = "OUTLINE" } end
            local ok, f = pcall(CreateFontFamily, "ForeverDJ_RealCountFont", members)
            if ok and f then made = f end
        end
        if not made and type(CreateFont) == "function" then
            local ok, f = pcall(CreateFont, "ForeverDJ_RealCountFont")
            if ok and f then
                local locale = GetLocale and GetLocale() or "enUS"
                local d = defs[1]
                if locale == "koKR" then d = defs[2] elseif locale == "zhCN" then d = defs[3]
                elseif locale == "zhTW" then d = defs[4] elseif locale == "ruRU" then d = defs[5] end
                pcall(f.SetFont, f, d[2], d[3], "OUTLINE")
                made = f
            end
        end
        if made then
            local list = { made }
            if made.GetFontObjectForAlphabet then
                for _, d in ipairs(defs) do
                    local ok, m = pcall(made.GetFontObjectForAlphabet, made, d[1])
                    if ok and m then list[#list + 1] = m end
                end
            end
            for _, f in ipairs(list) do
                pcall(f.SetShadowOffset, f, 1, -1)
                pcall(f.SetShadowColor, f, 0, 0, 0, 1)
            end
            countFont = made
        end
        return countFont or nil
    end
    local entriesCache = {}



    local NONE = {
        ["Lower Blackrock Spire"] = { "Quartermaster Zigris" },
        ["Upper Blackrock Spire"] = { "Solakar Flamewreath", "Goraluk Anvilcrack", "Gyth" },
        ["Dire Maul: North"] = { "Guard Mol'dar", "Stomper Kreeg", "Guard Fengus", "Guard Slip'kik", "Captain Kromcrush", "Cho'Rush the Observer" },
        ["Shaper's Terrace"] = { "Cinder", "Bolt", "Snowtalon", "Vitrix" },



        ["Stratholme: Undead"] = { "Black Guard Swordsmith" },

        ["Stratholme: Living"] = { "Crimson Hammersmith" },
        ["Sunken Temple"] = { "Gasher", "Hukku", "Loro", "Mijan", "Zolo", "Zul'Lor" },
        ["Blackrock Depths"] = { "High Interrogator Gerstahn", "Lord Roccor", "Houndmaster Grebmar",
            "Gorosh the Dervish", "Grizzle", "Eviscerator", "Ok'thor the Breaker", "Anub'shiah", "Hedrum the Creeper",
            "Pyromancer Loregrain", "Warder Stilgiss", "Ribbly Screwspigot", "Plugger Spazzring", "Princess Moira Bronzebeard" },
    }






    local ALSO = { ["Sunken Temple"] = true }
    local TOGETHER = {
        ["Sunken Temple"] = { ["Jammal'an the Prophet"] = "Jammal'an & Ogom", ["Ogom the Wretched"] = "Jammal'an & Ogom" },
    }



    local WORTH = {
        ["Lower Blackrock Spire"] = { ["Overlord Wyrmthalak"] = 3 },


        ["Blackrock Depths"] = { ["Emperor Dagran Thaurissan"] = 2 },

        ["Stratholme: Undead"] = { ["Baron Rivendare"] = 2 },

        ["Upper Blackrock Spire"] = { ["General Drakkisath"] = 3 },
    }
    local none = {}
    for dungeon, list in pairs(NONE) do
        none[dungeon] = {}
        for _, name in ipairs(list) do none[dungeon][name] = true end
    end
    function FDJ.RealTrackOn()
        return type(ForeverDungeonJournalDB) == "table" and ForeverDungeonJournalDB.trackReals == true
    end
    function FDJ.SetRealTrack(on)
        ForeverDungeonJournalDB = type(ForeverDungeonJournalDB) == "table" and ForeverDungeonJournalDB or {}
        ForeverDungeonJournalDB.trackReals = on and true or nil
    end
    local function Now() return (GetServerTime and GetServerTime()) or time() end

    function FDJ.RealDayStart()
        local now, left = Now(), nil
        if C_DateAndTime and type(C_DateAndTime.GetSecondsUntilDailyReset) == "function" then
            local ok, v = pcall(C_DateAndTime.GetSecondsUntilDailyReset)
            if ok then left = tonumber(v) end
        end
        if not left and type(GetQuestResetTime) == "function" then
            local ok, v = pcall(GetQuestResetTime)
            if ok then left = tonumber(v) end
        end
        if not left or left <= 0 or left > 86400 then return now - (now % 86400) end
        return now + left - 86400
    end

    function FDJ.RealEntries(name)
        if entriesCache[name] then return entriesCache[name] end
        local d = FDJ.DB and FDJ.DB[name]
        local list, groups = {}, {}
        local faction = UnitFactionGroup and UnitFactionGroup("player")
        local skip = none[name] or {}
        local together = TOGETHER[name] or {}
        local worth = WORTH[name] or {}
        for _, b in ipairs(type(d) == "table" and d.bosses or {}) do
            if type(b) == "table" and type(b.name) == "string" and not skip[b.name] and not b.trash and not b.recipeTab and not b.rare
                and not b.childOf and not b.children and not b.runLogHidden and not b.trackerHidden
                and not (type(b.factionOnly) == "string" and faction and b.factionOnly ~= faction) then
                local gkey = (type(b.fightGroup) == "string" and b.fightGroup) or together[b.name]
                if gkey then
                    local g = groups[gkey]
                    if not g then
                        g = { key = gkey, members = {} }
                        groups[gkey] = g
                        list[#list + 1] = g
                    end
                    g.members[#g.members + 1] = b.name
                    if worth[b.name] and worth[b.name] > (g.worth or 1) then g.worth = worth[b.name] end
                else
                    list[#list + 1] = { key = b.name, members = { b.name }, worth = worth[b.name] }
                end
            end
        end
        entriesCache[name] = list
        return list
    end
    function FDJ.RealDungeon(name)
        local d = FDJ.DB and FDJ.DB[name]
        if type(d) ~= "table" or d.raidPage or d.previewOnly then return false end
        local lo = tonumber(tostring(d.level or ""):match("^%s*(%d+)"))
        if not ALSO[name] and (not lo or lo < 52) then return false end
        return #FDJ.RealEntries(name) > 0
    end
    local function Store(dungeon, make)
        local c = ForeverDungeonJournalCharacterDB
        if type(c) ~= "table" then
            if not make then return nil end
            ForeverDungeonJournalCharacterDB = {}
            c = ForeverDungeonJournalCharacterDB
        end
        if type(c.realLoot) ~= "table" then
            if not make then return nil end
            c.realLoot = {}
        end
        local t = c.realLoot[dungeon]
        if type(t) ~= "table" and make then t = {} c.realLoot[dungeon] = t end
        return type(t) == "table" and t or nil
    end
    function FDJ.RealRecord(dungeon, boss)
        if type(dungeon) ~= "string" or type(boss) ~= "string" then return end
        Store(dungeon, true)[boss] = Now()
    end
    local function EntryOf(dungeon, boss)
        for _, e in ipairs(FDJ.RealEntries(dungeon)) do
            for _, m in ipairs(e.members) do
                if m == boss then return e end
            end
        end
    end
    FDJ.RealBossEntry = EntryOf
    local function EntryLooted(dungeon, e, since)
        local t = Store(dungeon)
        if not (t and e) then return false end
        for _, m in ipairs(e.members) do
            if (tonumber(t[m]) or 0) >= since then return true end
        end
        return false
    end
    function FDJ.RealLooted(dungeon, boss)
        return EntryLooted(dungeon, EntryOf(dungeon, boss), FDJ.RealDayStart())
    end
    function FDJ.RealCount(dungeon)
        local list, since, n, all = FDJ.RealEntries(dungeon), FDJ.RealDayStart(), 0, 0
        for _, e in ipairs(list) do
            local w = tonumber(e.worth) or 1
            all = all + w
            if EntryLooted(dungeon, e, since) then n = n + w end
        end
        return n, all
    end


    local pats
    function FDJ.IsMyLootLine(text)
        if type(text) ~= "string" then return false end
        if not pats then
            pats = {}
            for _, key in ipairs({ "LOOT_ITEM_SELF", "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF",
                "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "LOOT_ITEM_CREATED_SELF", "CURRENCY_GAINED", "CURRENCY_GAINED_MULTIPLE",
                "CURRENCY_GAINED_MULTIPLE_BONUS" }) do
                local f = _G[key]
                if type(f) == "string" and f ~= "" then
                    local p = f:gsub("%%%d+%$s", "\001"):gsub("%%%d+%$d", "\002"):gsub("%%s", "\001"):gsub("%%d", "\002")
                    p = p:gsub("([%^%$%(%)%.%[%]%*%+%-%?%%])", "%%%1")
                    p = p:gsub("\001", "(.+)"):gsub("\002", "(%%d+)")
                    pats[#pats + 1] = "^" .. p
                end
            end
        end
        for _, p in ipairs(pats) do
            if text:find(p) then return true end
        end
        return false
    end

    function FDJ.ApplyRealCardMark(card, dungeonName)
        local fs = card.fdjReals
        local n, all = 0, 0
        if FDJ.RealTrackOn() and FDJ.RealDungeon(dungeonName) then n, all = FDJ.RealCount(dungeonName) end




        if all == 0 then
            if fs then fs:Hide() end
            if card.fdjRealsCoin then card.fdjRealsCoin:Hide() end
            return
        end
        if not fs then
            fs = card:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontHighlight")
            local big = CountFont()
            if big then fs:SetFontObject(big) end
            fs:SetJustifyH("RIGHT")
            fs:SetTextColor(1.00, 0.95, 0.82)
            fs:SetShadowColor(0, 0, 0, 1)
            fs:SetShadowOffset(1, -1)
            card.fdjReals = fs
        end
        fs:SetText(n .. "/" .. all)
        fs:Show()
        local coin = card.fdjRealsCoin
        if not coin then
            coin = card:CreateTexture(nil, "OVERLAY")
            coin:SetTexture(REAL_ICON)
            coin:SetSize(16, 16)
            FDJ.RealRoundCoin(card, coin)
            card.fdjRealsCoin = coin
        end
        coin:Show()
        FDJ.PlaceRealCardMark(card)
    end

















    local listCol = { need = 0, text = 0, cards = setmetatable({}, { __mode = "k" }) }
    local function ListAnchor(card)
        local fs, coin = card.fdjReals, card.fdjRealsCoin
        if not (fs and coin) then return end
        fs:ClearAllPoints()
        coin:ClearAllPoints()
        coin:SetPoint("LEFT", card, "RIGHT", -(listCol.need + listCol.text + 4 + 16), 0)
        fs:SetPoint("LEFT", coin, "RIGHT", 4, 0)
        fs:SetJustifyH("LEFT")
    end
    function FDJ.PlaceRealCardMark(card)
        local fs = card and card.fdjReals
        if not fs then return end
        if card.fdjView == "list" and card.counts then
            listCol.cards[card] = true
            local need = 12 + (card.counts:GetStringWidth() or 0) + 3 + 22 + 14
            local text = fs:IsShown() and (fs:GetStringWidth() or 0) or 0
            local grew = false
            if need > listCol.need then listCol.need, grew = need, true end
            if text > listCol.text then listCol.text, grew = text, true end
            if grew then
                for other in pairs(listCol.cards) do
                    if other ~= card and other.fdjView == "list" then ListAnchor(other) end
                end
            end
            ListAnchor(card)
            return
        end
        fs:ClearAllPoints()
        fs:SetJustifyH("RIGHT")
        if card.fdjRealsCoin then
            card.fdjRealsCoin:ClearAllPoints()
            card.fdjRealsCoin:SetPoint("RIGHT", fs, "LEFT", -4, 0)
        end
        if card.fdjView == "small" then
            fs:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -8)
            if fs:IsShown() and card.title and card.GetWidth then
                local coin = card.fdjRealsCoin
                local mark = (fs:GetStringWidth() or 30) + 4 + ((coin and coin:GetWidth()) or 16)
                local width = card:GetWidth() or 177
                card.title:SetWidth(math.max(60, width - 20 - mark - 6))
            end
        else
            fs:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -14, 10)
        end
    end

    function FDJ.ApplyBossRealMark(button, boss, dungeonName, compact)
        local m = button.fdjRealMark
        local name = type(boss) == "table" and rawget(boss, "name")
        local show = FDJ.RealTrackOn() and type(name) == "string" and type(dungeonName) == "string"
            and FDJ.RealDungeon(dungeonName) and EntryOf(dungeonName, name) ~= nil
        if not show then
            if m then m:Hide() end
            if button.fdjRealTimes then button.fdjRealTimes:Hide() end
            return
        end
        if not m then
            m = button:CreateTexture(nil, "OVERLAY", nil, 3)
            m:SetTexture(REAL_ICON)
            FDJ.RealRoundCoin(button, m)
            button.fdjRealMark = m
        end
        local looted = FDJ.RealLooted(dungeonName, name)
        local size = compact and 12 or 16
        m:SetSize(size, size)
        m:ClearAllPoints()
        local tag = (button.fdjFactionTag and button.fdjFactionTag:IsShown() and button.fdjFactionTag)
            or (button.fdjFactionIcon and button.fdjFactionIcon:IsShown() and button.fdjFactionIcon)
        if tag then
            m:SetPoint("RIGHT", tag, "LEFT", -6, 0)
        else
            m:SetPoint("RIGHT", button, "RIGHT", compact and -4 or -12, compact and 0 or 1)
        end
        m:SetDesaturated(looted and true or false)
        m:SetAlpha(looted and 0.35 or 1)
        m:Show()




        local e = EntryOf(dungeonName, name)
        local worth = tonumber(e and e.worth) or 1
        local x = button.fdjRealTimes
        if worth > 1 then
            if not x then
                x = button:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontHighlightSmall")
                x:SetTextColor(1.00, 0.95, 0.82)
                x:SetShadowColor(0, 0, 0, 1)
                x:SetShadowOffset(1, -1)
                button.fdjRealTimes = x
            end
            x:SetText(worth .. "x")
            x:ClearAllPoints()
            x:SetPoint("RIGHT", m, "LEFT", -2, 0)
            x:SetAlpha(looted and 0.35 or 1)
            x:Show()
            button.name:SetPoint("RIGHT", x, "LEFT", -6, 0)
        else
            if x then x:Hide() end
            button.name:SetPoint("RIGHT", m, "LEFT", -6, 0)
        end
    end
end












do
    local note
    local function Hide() if note and note:IsShown() then note:Hide() end end
    local function Show(f)
        local icon = f and f.realsButton
        if not (icon and icon:IsVisible()) then return false end
        if not note then
            note = CreateFrame("Frame", nil, f.homePanel, "BackdropTemplate")
            note:EnableMouse(true)
            note:SetClampedToScreen(true)
            note:SetBackdrop({ bgFile = WHITE, edgeFile = EDGE, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
            note:SetBackdropColor(0, 0, 0, 1)
            note:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
            note.arrow = note:CreateTexture(nil, "OVERLAY")
            note.arrow:SetTexture("Interface\\AddOns\\ForeverDungeonJournal\\Media\\QuestPrevArrow")
            note.arrow:SetSize(20, 20)
            note.arrow:SetPoint("LEFT", 6, 0)
            note.text = note:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontHighlight")
            note.text:SetTextColor(1, 1, 1)
            note.text:SetShadowColor(0, 0, 0, 1)
            note.text:SetShadowOffset(1, -1)
            note.text:SetPoint("LEFT", 30, 0)
            note.text:SetJustifyH("LEFT")
            note.ok = CreateFrame("Button", nil, note, "UIPanelButtonTemplate")
            if FDJ.OwnFonts then FDJ.OwnFonts(note.ok) end
            note.ok:SetSize(40, 18)
            note.ok:SetNormalFontObject("ForeverDJ_GameFontNormalSmall")
            note.ok:SetHighlightFontObject("ForeverDJ_GameFontHighlightSmall")
            note.ok:SetText(OKAY or "OK")
            note.ok:SetPoint("LEFT", note.text, "RIGHT", 8, 0)
            note.ok:SetScript("OnClick", function() note:Hide() end)
            note.glow = note:CreateTexture(nil, "BACKGROUND", nil, -8)
            note.glow:SetTexture(GLOW)
            note.glow:SetBlendMode("ADD")
            note.glow:SetVertexColor(1, 0.78, 0.2)
            note.glow:SetPoint("TOPLEFT", -16, 14)
            note.glow:SetPoint("BOTTOMRIGHT", 16, -14)
            note:SetScript("OnUpdate", function(self, elapsed)
                local j = _G.ForeverDungeonJournalFrame
                local b = j and j.realsButton
                if not (b and b:IsVisible()) then self:Hide() return end
                self.t = (self.t or 0) + elapsed
                local fl = 0.5 + 0.5 * math.sin(self.t * 6)
                self:SetBackdropBorderColor(0.6 + 0.4 * fl, 0.6 + 0.22 * fl, 0.6 - 0.6 * fl, 1)
                self.glow:SetAlpha(0.25 + 0.6 * fl)
                self.arrow:SetAlpha(0.55 + 0.45 * math.sin(self.t * 4))
                if b.halo then b.halo:SetAlpha(0.45 + 0.55 * fl) end
            end)
            note:SetScript("OnHide", function()
                local j = _G.ForeverDungeonJournalFrame
                local b = j and j.realsButton
                if b and b.halo then b.halo:SetAlpha(0.75) end
            end)
            if f.HookScript then f:HookScript("OnHide", Hide) end
            if icon.HookScript then icon:HookScript("OnClick", Hide) end
            note:Hide()
        end
        note:SetFrameLevel((f.homePanel:GetFrameLevel() or 1) + 60)
        note.text:SetText(L("REALS_TRACK_NEW"))
        local w = math.ceil(Num(note.text:GetStringWidth(), 160))
        note:SetSize(30 + w + 8 + 40 + 10, 34)
        note.t = 0
        note:ClearAllPoints()
        note:SetPoint("LEFT", icon, "RIGHT", 2, 0)
        note:Show()
        return true
    end
    local function Seen()
        ForeverDungeonJournalDB = type(ForeverDungeonJournalDB) == "table" and ForeverDungeonJournalDB or {}
        ForeverDungeonJournalDB.realNoteSeen = true
        if type(ForeverDungeonJournalCharacterDB) == "table" then ForeverDungeonJournalCharacterDB.realNotePending = nil end
    end
    local function Pending()
        local c = ForeverDungeonJournalCharacterDB
        return type(c) == "table" and c.realNotePending == true
            and not (type(ForeverDungeonJournalDB) == "table" and ForeverDungeonJournalDB.realNoteSeen)
            and not FDJ.RealTrackOn()
    end
    local function Mark()
        if type(ForeverDungeonJournalDB) == "table" and ForeverDungeonJournalDB.realNoteSeen then return end
        ForeverDungeonJournalCharacterDB = type(ForeverDungeonJournalCharacterDB) == "table" and ForeverDungeonJournalCharacterDB or {}
        ForeverDungeonJournalCharacterDB.realNotePending = true
    end

    local record = FDJ.RealRecord
    FDJ.RealRecord = function(...)
        Mark()
        return record(...)
    end


    local watch = CreateFrame("Frame")
    pcall(watch.RegisterEvent, watch, "PLAYER_LOGIN")
    pcall(watch.RegisterEvent, watch, "CURRENCY_DISPLAY_UPDATE")
    watch:SetScript("OnEvent", function(_, event)
        local have = RealCount()
        if type(have) ~= "number" then return end
        ForeverDungeonJournalCharacterDB = type(ForeverDungeonJournalCharacterDB) == "table" and ForeverDungeonJournalCharacterDB or {}
        local c = ForeverDungeonJournalCharacterDB
        local last = tonumber(c.realLastCount)
        if last and have > last then Mark() end
        c.realLastCount = have
    end)


    local chrome
    local function Chrome(f, ...)
        local r = chrome and chrome(f, ...)
        f = f or _G.ForeverDungeonJournalFrame
        if Pending() and f and f.currentView == "home" and not (note and note:IsShown())
            and not (FDJ.EditModeNoteUp and FDJ.EditModeNoteUp()) then
            if C_Timer and C_Timer.After then
                C_Timer.After(0.3, function()
                    if Pending() and pcall(Show, _G.ForeverDungeonJournalFrame) then
                        if note and note:IsShown() then Seen() end
                    end
                end)
            end
        end
        return r
    end
    local function Wrap()
        if FDJ.ApplyHomeEditChrome == Chrome then return end
        chrome = FDJ.ApplyHomeEditChrome
        FDJ.ApplyHomeEditChrome = Chrome
    end
    local login = CreateFrame("Frame")
    login:RegisterEvent("PLAYER_LOGIN")
    login:SetScript("OnEvent", Wrap)


    function FDJ.ShowRealTrackNote()
        local f = _G.ForeverDungeonJournalFrame
        if not (f and f:IsShown()) and FDJ.ToggleJournal then pcall(FDJ.ToggleJournal) end
        f = _G.ForeverDungeonJournalFrame
        if not (f and f.homePanel) then return false end
        if FDJ.ActiveHomeTab and FDJ.ActiveHomeTab() ~= "dungeons" and FDJ.ShowDungeonsTab then pcall(FDJ.ShowDungeonsTab) end
        if f.currentView ~= "home" and f.backButton and f.backButton.Click then pcall(f.backButton.Click, f.backButton) end
        local ok, shown = pcall(Show, f)
        return ok and shown
    end
end
