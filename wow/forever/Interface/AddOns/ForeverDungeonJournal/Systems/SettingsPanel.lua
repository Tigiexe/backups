

local FDJ = _G.ForeverDungeonJournal_NS
if not FDJ then return end


local function L(key, ...)
    if FDJ.L then return FDJ.L(key, ...) end
    return key
end

local function Store()
    ForeverDungeonJournalDB = ForeverDungeonJournalDB or {}
    return ForeverDungeonJournalDB
end

local function Plain(v)
    if type(issecretvalue) == "function" and issecretvalue(v) then return nil end
    return v
end




local function PlayerLevel()
    if type(UnitLevel) ~= "function" then return nil end
    local ok, level = pcall(UnitLevel, "player")
    level = ok and Plain(level) or nil
    return type(level) == "number" and level or nil
end

local function PlayerFaction()
    if type(UnitFactionGroup) ~= "function" then return nil end
    local ok, faction = pcall(UnitFactionGroup, "player")
    return ok and Plain(faction) or nil
end

local function PlayerClass()
    if type(UnitClass) ~= "function" then return nil end
    local ok, _, token = pcall(UnitClass, "player")
    token = ok and Plain(token) or nil
    return type(token) == "string" and token:upper() or nil
end


local function MaxDungeonLevel(dungeon)
    local text = dungeon and dungeon.level
    if type(text) ~= "string" then return nil end
    local top
    for number in text:gmatch("%d+") do top = tonumber(number) end
    return top
end




local function AllQuestsDone(dungeon)
    if not FDJ.QuestTurnedIn then return false end
    local faction, class = PlayerFaction(), PlayerClass()
    if not faction then return false end
    local count, any = 0, 0
    for _, quest in ipairs(dungeon.quests or {}) do
        local forFaction = quest.faction == nil or quest.faction == "Both"
            or quest.faction == "Neutral" or quest.faction == faction


        local forClass = not quest.classOnly
            or (class and FDJ.QuestClassMatches(quest.classOnly, class))
        local forProfession = not quest.profession
            or not FDJ.PlayerHasProfession or FDJ.PlayerHasProfession(quest.profession)
        if forFaction and forClass and forProfession and not quest.hideFromMainList and not quest.repeatable
            and not (FDJ.IsQuestLost and FDJ.IsQuestLost(quest)) then
            any = any + 1
            if quest.id then
                count = count + 1
                if not FDJ.QuestTurnedIn(quest.id) then return false end
            end
        end
    end







    if any == 0 then return not dungeon.raidPage and not dungeon.questChainPage end
    return count > 0
end


local function DungeonLevelRange(dungeon)
    local text = dungeon and dungeon.level
    if type(text) ~= "string" then return nil end
    local low, top
    for number in text:gmatch("%d+") do
        if not low then low = tonumber(number) else top = tonumber(number) end
    end
    return low, top
end



local function ListLevel()
    return FDJ.devLevel or PlayerLevel()
end

FDJ.DungeonLevelRange = DungeonLevelRange
FDJ.ListLevel = ListLevel






function FDJ.ShownDungeons()
    ForeverDungeonJournalCharacterDB = ForeverDungeonJournalCharacterDB or {}
    local char = ForeverDungeonJournalCharacterDB
    if type(char.shownDungeons) ~= "table" then char.shownDungeons = {} end
    return char.shownDungeons
end




local function AutoHideReason(dungeonName, ignoreLevelRange, only)
    local db = Store()
    if not db.autoHideOutleveled and not db.autoHideQuestsDone and not db.onlyMyLevelRange then return nil end
    if only then
        db = { [only] = db[only] }
    end
    local dungeon = FDJ.DB and FDJ.DB[dungeonName]
    if not dungeon then return nil end


    if FDJ.CurrentDungeon then
        local ok, current = pcall(FDJ.CurrentDungeon)
        if ok and current == dungeonName then return nil end
    end

    if db.autoHideOutleveled then
        local level, top = ListLevel(), MaxDungeonLevel(dungeon)
        if level and top and level > top then return "OPT_HIDE_OUTLEVELED" end
    end




    if db.onlyMyLevelRange and not ignoreLevelRange then
        local level = ListLevel()
        local low, top = DungeonLevelRange(dungeon)
        if level and low and (level < low or (top and level > top)) then return "OPT_MY_LEVEL_RANGE" end
    end
    if db.autoHideQuestsDone then
        local ok, done = pcall(AllQuestsDone, dungeon)
        if ok and done then return "OPT_HIDE_QUESTS_DONE" end
    end
    return nil
end


function FDJ.IsDungeonAutoHidden(dungeonName, ignoreLevelRange, ignoreShown)
    if not ignoreShown and FDJ.ShownDungeons()[dungeonName] then return false end
    return AutoHideReason(dungeonName, ignoreLevelRange) ~= nil
end
function FDJ.DungeonAutoHideReason(dungeonName)
    return AutoHideReason(dungeonName)
end





local function RehideFor(option)
    local shown = FDJ.ShownDungeons()
    for dungeonName in pairs(shown) do
        if AutoHideReason(dungeonName, nil, option) then shown[dungeonName] = nil end
    end
end






do
    local strings = {
        enUS = { "Tabs",
            "Show Sleeping Bag quest", "Shows the Sleeping Bag icon on the journal's home page (next to the WoW Forever and Raids icons). Untick it to hide the icon; you can also right-click the icon and pick Hide. A tracked Sleeping Bag chain keeps its arrow.",
            "Show Onyxia Attunement", "Shows the Onyxia icon on the journal's home page (next to the Sleeping Bag's). It ticks itself once you can start the chain (level 48 Alliance, 55 Horde); tick it to see the icon sooner. Untick it to hide the icon; you can also right-click the icon and pick Hide.",
            "Show Tier Sets", "Shows the Tier Sets icon on the journal's home page. It stays unticked until level 50; tick it to see the icon sooner. Untick it to hide the icon; you can also right-click the icon and pick Hide.",
            "Show Character Logs icon", "Shows the Character Logs icon (your character's portrait, left of Favourites) on the journal's home page. Untick it to hide the icon; you can also right-click the icon and pick Hide. Runs are still logged; /dj log opens the Character Logs." },
        deDE = { "Reiter",
            "Schlafsack-Quest anzeigen", "Zeigt das Schlafsack-Symbol auf der Startseite des Journals (neben den Symbolen für WoW Forever und Schlachtzüge). Entferne den Haken, um das Symbol auszublenden; geht auch per Rechtsklick auf das Symbol → Ausblenden. Eine verfolgte Schlafsack-Questreihe behält ihren Pfeil.",
            "Onyxia-Einstimmung anzeigen", "Zeigt das Onyxia-Symbol auf der Startseite des Journals (neben dem des Schlafsacks). Der Haken setzt sich von selbst, sobald du die Questreihe beginnen kannst (Stufe 48 Allianz, 55 Horde); setze ihn, um das Symbol früher zu sehen. Entferne den Haken, um es auszublenden; geht auch per Rechtsklick auf das Symbol → Ausblenden.",
            "Tier-Sets anzeigen", "Zeigt das Tier-Sets-Symbol auf der Startseite des Journals. Bis Stufe 50 ist der Haken nicht gesetzt; setze ihn, um das Symbol früher zu sehen. Entferne den Haken, um es auszublenden; geht auch per Rechtsklick auf das Symbol → Ausblenden.",
            "Charakter-Logs-Symbol anzeigen", "Zeigt das Symbol der Charakter-Logs (das Porträt deines Charakters, links von Favoriten) auf der Startseite des Journals. Entferne den Haken, um es auszublenden; geht auch per Rechtsklick auf das Symbol → Ausblenden. Runs werden weiter aufgezeichnet; /dj log öffnet die Charakter-Logs." },
        frFR = { "Onglets",
            "Afficher la quête du sac de couchage", "Affiche l'icône du sac de couchage sur la page d'accueil du journal (à côté des icônes WoW Forever et Raids). Décochez pour masquer l'icône ; clic droit sur l'icône → Masquer fonctionne aussi. Une chaîne du sac de couchage suivie garde sa flèche.",
            "Afficher l'accès à Onyxia", "Affiche l'icône d'Onyxia sur la page d'accueil du journal (à côté de celle du sac de couchage). L'option se coche d'elle-même dès que vous pouvez commencer la suite (niveau 48 Alliance, 55 Horde) ; cochez-la pour voir l'icône plus tôt. Décochez-la pour masquer l'icône ; clic droit sur l'icône → Masquer fonctionne aussi.",
            "Afficher les ensembles de tier", "Affiche l'icône des ensembles de tier sur la page d'accueil du journal. L'option reste décochée jusqu'au niveau 50 ; cochez-la pour voir l'icône plus tôt. Décochez-la pour masquer l'icône ; clic droit sur l'icône → Masquer fonctionne aussi.",
            "Afficher l'icône des journaux du personnage", "Affiche l'icône des journaux du personnage (le portrait de votre personnage, à gauche de Favoris) sur la page d'accueil du journal. Décochez pour masquer l'icône ; vous pouvez aussi faire un clic droit sur l'icône et choisir Masquer. Les runs sont toujours enregistrés ; /dj log ouvre les journaux." },
        esES = { "Pestañas",
            "Mostrar la misión del saco de dormir", "Muestra el icono del saco de dormir en la página de inicio del diario (junto a los iconos de WoW Forever y Bandas). Desmárcalo para ocultar el icono; también puedes hacer clic derecho en el icono y elegir Ocultar. Una cadena del saco de dormir seguida conserva su flecha.",
            "Mostrar sintonización de Onyxia", "Muestra el icono de Onyxia en la página de inicio del diario (junto al del saco de dormir). Se marca sola cuando puedes empezar la cadena (nivel 48 Alianza, 55 Horda); márcala para ver el icono antes. Desmárcala para ocultar el icono; también puedes hacer clic derecho en el icono y elegir Ocultar.",
            "Mostrar conjuntos de tier", "Muestra el icono de conjuntos de tier en la página de inicio del diario. Sigue desmarcada hasta el nivel 50; márcala para ver el icono antes. Desmárcala para ocultar el icono; también puedes hacer clic derecho en el icono y elegir Ocultar.",
            "Mostrar el icono de registros del personaje", "Muestra el icono de los registros del personaje (el retrato de tu personaje, a la izquierda de Favoritos) en la página de inicio del diario. Desmárcalo para ocultar el icono; también puedes hacer clic derecho en el icono y elegir Ocultar. Las runs se siguen registrando; /dj log abre los registros." },
        itIT = { "Schede",
            "Mostra la missione del sacco a pelo", "Mostra l'icona del sacco a pelo nella pagina iniziale del diario (accanto alle icone di WoW Forever e Incursioni). Togli la spunta per nascondere l'icona; funziona anche il clic destro sull'icona → Nascondi. Una catena del sacco a pelo seguita mantiene la sua freccia.",
            "Mostra sintonia di Onyxia", "Mostra l'icona di Onyxia nella pagina iniziale del diario (accanto a quella del sacco a pelo). Si spunta da sola quando puoi iniziare la catena (livello 48 Alleanza, 55 Orda); spuntala per vedere l'icona prima. Togli la spunta per nasconderla; funziona anche il clic destro sull'icona → Nascondi.",
            "Mostra set tier", "Mostra l'icona dei set tier nella pagina iniziale del diario. Resta senza spunta fino al livello 50; spuntala per vedere l'icona prima. Togli la spunta per nasconderla; puoi anche fare clic destro sull'icona e scegliere Nascondi.",
            "Mostra l'icona dei registri del personaggio", "Mostra l'icona dei registri del personaggio (il ritratto del tuo personaggio, a sinistra di Preferiti) nella pagina iniziale del diario. Togli la spunta per nascondere l'icona; puoi anche cliccare col tasto destro sull'icona e scegliere Nascondi. Le run vengono comunque registrate; /dj log apre i registri." },
        ptBR = { "Abas",
            "Mostrar a missão do saco de dormir", "Mostra o ícone do saco de dormir na página inicial do diário (ao lado dos ícones de WoW Forever e Raides). Desmarque para ocultar o ícone; também dá para clicar com o botão direito no ícone e escolher Ocultar. Uma cadeia do saco de dormir acompanhada mantém sua seta.",
            "Mostrar sintonização de Onyxia", "Mostra o ícone de Onyxia na página inicial do diário (ao lado do saco de dormir). Marca-se sozinha quando você pode começar a sequência (nível 48 Aliança, 55 Horda); marque para ver o ícone antes. Desmarque para ocultar o ícone; também dá para clicar com o botão direito no ícone e escolher Ocultar.",
            "Mostrar conjuntos de tier", "Mostra o ícone de conjuntos de tier na página inicial do diário. Fica desmarcada até o nível 50; marque para ver o ícone antes. Desmarque para ocultar o ícone; você também pode clicar com o botão direito no ícone e escolher Ocultar.",
            "Mostrar o ícone de registros do personagem", "Mostra o ícone dos registros do personagem (o retrato do seu personagem, à esquerda de Favoritos) na página inicial do diário. Desmarque para ocultar o ícone; você também pode clicar com o botão direito no ícone e escolher Ocultar. As runs continuam sendo registradas; /dj log abre os registros." },
        ruRU = { "Вкладки",
            "Показывать задание спального мешка", "Показывает значок спального мешка на главной странице журнала (рядом со значками WoW Forever и рейдов). Снимите галочку, чтобы скрыть значок; можно также щёлкнуть по значку правой кнопкой и выбрать «Скрыть». Отслеживаемая цепочка спального мешка сохраняет свою стрелку.",
            "Показывать доступ к Ониксии", "Показывает значок Ониксии на главной странице журнала (рядом со значком спального мешка). Галочка ставится сама, когда вы можете начать цепочку (48 уровень у Альянса, 55 у Орды); поставьте её, чтобы увидеть значок раньше. Снимите галочку, чтобы скрыть значок; можно также щёлкнуть по значку правой кнопкой и выбрать «Скрыть».",
            "Показывать комплекты тиров", "Показывает значок комплектов тиров на главной странице журнала. До 50-го уровня галочка снята; поставьте её, чтобы увидеть значок раньше. Снимите галочку, чтобы скрыть значок; также можно щёлкнуть по значку правой кнопкой и выбрать «Скрыть».",
            "Показывать значок журналов персонажа", "Показывает значок журналов персонажа (портрет вашего персонажа, слева от «Избранного») на главной странице журнала. Снимите галочку, чтобы скрыть значок; также можно щёлкнуть по значку правой кнопкой и выбрать «Скрыть». Забеги по-прежнему записываются; /dj log открывает журналы." },
        koKR = { "탭",
            "침낭 퀘스트 표시", "도감 첫 페이지에 침낭 아이콘을 표시합니다(WoW Forever 및 공격대 아이콘 옆). 체크를 해제하면 아이콘이 숨겨지며, 아이콘을 우클릭하고 숨기기를 선택해도 됩니다. 추적 중인 침낭 퀘스트 연계는 화살표가 계속 표시됩니다.",
            "오닉시아 입장 퀘스트 표시", "도감 첫 페이지에 오닉시아 아이콘을 표시합니다(침낭 아이콘 옆). 연계 퀘스트를 시작할 수 있게 되면(얼라이언스 48레벨, 호드 55레벨) 저절로 체크되며, 더 일찍 보려면 체크하세요. 체크를 해제하면 아이콘이 숨겨지며, 아이콘을 우클릭하고 숨기기를 선택해도 됩니다.",
            "티어 세트 표시", "도감 첫 페이지에 티어 세트 아이콘을 표시합니다. 50레벨까지는 체크가 해제되어 있으며, 체크하면 더 일찍 표시됩니다. 체크를 해제하면 아이콘이 숨겨지며, 아이콘을 우클릭하고 숨기기를 선택해도 됩니다.",
            "캐릭터 기록 아이콘 표시", "도감 첫 페이지에 캐릭터 기록 아이콘(즐겨찾기 왼쪽의 캐릭터 초상화)을 표시합니다. 체크를 해제하면 아이콘이 숨겨지며, 아이콘을 우클릭하고 숨기기를 선택해도 됩니다. 기록은 계속 저장되며 /dj log 로 열 수 있습니다." },
        zhCN = { "标签页",
            "显示睡袋任务", "在日志首页显示睡袋图标（位于WoW Forever和团队副本图标旁）。取消勾选即可隐藏图标；也可以右键点击图标并选择隐藏。已追踪的睡袋任务链仍会显示箭头。",
            "显示奥妮克希亚钥匙任务", "在日志首页显示奥妮克希亚图标（位于睡袋图标旁）。当你可以开始系列任务时（联盟48级，部落55级）会自动勾选；勾选可提前显示。取消勾选即可隐藏图标；也可以右键点击图标并选择隐藏。",
            "显示套装", "在日志首页显示套装图标。50级之前保持未勾选；勾选可提前显示。取消勾选即可隐藏图标；也可以右键点击图标并选择隐藏。",
            "显示角色记录图标", "在日志首页显示角色记录图标（收藏左边的角色头像）。取消勾选即可隐藏图标；也可以右键点击图标并选择隐藏。副本仍会被记录；/dj log 可打开角色记录。" },
        zhTW = { "分頁",
            "顯示睡袋任務", "在日誌首頁顯示睡袋圖示（位於WoW Forever和團隊副本圖示旁）。取消勾選即可隱藏圖示；也可以右鍵點擊圖示並選擇隱藏。已追蹤的睡袋任務鏈仍會顯示箭頭。",
            "顯示奧妮克希亞鑰匙任務", "在日誌首頁顯示奧妮克希亞圖示（位於睡袋圖示旁）。當你可以開始系列任務時（聯盟48級，部落55級）會自動勾選；勾選可提前顯示。取消勾選即可隱藏圖示；也可以右鍵點擊圖示並選擇隱藏。",
            "顯示套裝", "在日誌首頁顯示套裝圖示。50級之前保持未勾選；勾選可提前顯示。取消勾選即可隱藏圖示；也可以右鍵點擊圖示並選擇隱藏。",
            "顯示角色紀錄圖示", "在日誌首頁顯示角色紀錄圖示（最愛左邊的角色頭像）。取消勾選即可隱藏圖示；也可以右鍵點擊圖示並選擇隱藏。副本仍會被紀錄；/dj log 可開啟角色紀錄。" },
    }
    strings.esMX = strings.esES
    local KEYS = { "OPT_TABS", "OPT_SHOW_SLEEPING_BAG", "OPT_SHOW_SLEEPING_BAG_TIP", "OPT_SHOW_ONYXIA", "OPT_SHOW_ONYXIA_TIP",
        "OPT_SHOW_TIER", "OPT_SHOW_TIER_TIP", "OPT_SHOW_RUNLOG", "OPT_SHOW_RUNLOG_TIP" }
    for locale, list in pairs(strings) do
        local t = FDJ.Locales and FDJ.Locales[locale]
        if t then
            for i, key in ipairs(KEYS) do
                if t[key] == nil then t[key] = list[i] end
            end
        end
    end
end



do
    local strings = {
        enUS = { "Show PvP", "Shows the PvP icon on the journal's home page. It stays unticked until level 10; tick it to see the icon sooner. Untick it to hide the icon; you can also right-click the icon and pick Hide." },
        deDE = { "PvP anzeigen", "Zeigt das PvP-Symbol auf der Startseite des Journals. Bis Stufe 10 ist der Haken nicht gesetzt; setze ihn, um das Symbol früher zu sehen. Entferne den Haken, um es auszublenden; geht auch per Rechtsklick auf das Symbol → Ausblenden." },
        frFR = { "Afficher JcJ", "Affiche l'icône JcJ sur la page d'accueil du journal. L'option reste décochée jusqu'au niveau 10 ; cochez-la pour voir l'icône plus tôt. Décochez-la pour masquer l'icône ; clic droit sur l'icône → Masquer fonctionne aussi." },
        esES = { "Mostrar JcJ", "Muestra el icono JcJ en la página de inicio del diario. Sigue desmarcada hasta el nivel 10; márcala para ver el icono antes. Desmárcala para ocultar el icono; también puedes hacer clic derecho en el icono y elegir Ocultar." },
        itIT = { "Mostra PvP", "Mostra l'icona PvP nella pagina iniziale del diario. Resta senza spunta fino al livello 10; spuntala per vedere l'icona prima. Togli la spunta per nasconderla; puoi anche fare clic destro sull'icona e scegliere Nascondi." },
        ptBR = { "Mostrar JxJ", "Mostra o ícone de JxJ na página inicial do diário. Fica desmarcada até o nível 10; marque para ver o ícone antes. Desmarque para ocultar o ícone; você também pode clicar com o botão direito no ícone e escolher Ocultar." },
        ruRU = { "Показывать PvP", "Показывает значок PvP на главной странице журнала. До 10-го уровня галочка снята; поставьте её, чтобы увидеть значок раньше. Снимите галочку, чтобы скрыть значок; также можно щёлкнуть по значку правой кнопкой и выбрать «Скрыть»." },
        koKR = { "PvP 표시", "도감 첫 페이지에 PvP 아이콘을 표시합니다. 10레벨까지는 체크가 해제되어 있으며, 체크하면 더 일찍 표시됩니다. 체크를 해제하면 아이콘이 숨겨지며, 아이콘을 우클릭하고 숨기기를 선택해도 됩니다." },
        zhCN = { "显示PvP", "在日志首页显示PvP图标。10级之前保持未勾选；勾选可提前显示。取消勾选即可隐藏图标；也可以右键点击图标并选择隐藏。" },
        zhTW = { "顯示PvP", "在日誌首頁顯示PvP圖示。10級之前保持未勾選；勾選可提前顯示。取消勾選即可隱藏圖示；也可以右鍵點擊圖示並選擇隱藏。" },
    }
    for locale, pair in pairs(strings) do
        local t = FDJ.Locales and FDJ.Locales[locale]
        if t then
            if t.OPT_SHOW_PVP == nil then t.OPT_SHOW_PVP = pair[1] end
            if t.OPT_SHOW_PVP_TIP == nil then t.OPT_SHOW_PVP_TIP = pair[2] end
        end
    end
end


do
    local strings = {
        enUS = { "Hide chat lines", "Hides the lines the journal writes in your chat: the version when you log in, the note when an update is out, the unlock and run messages and the like." },
        deDE = { "Chatzeilen ausblenden", "Blendet die Zeilen aus, die das Journal in deinen Chat schreibt: die Version beim Einloggen, den Hinweis auf ein Update, die Freischaltungs- und Run-Meldungen und Ähnliches." },
        frFR = { "Masquer les lignes du chat", "Masque les lignes que le journal écrit dans votre chat : la version à la connexion, l'avis de mise à jour, les messages de déblocage et de run, etc." },
        esES = { "Ocultar líneas del chat", "Oculta las líneas que el diario escribe en tu chat: la versión al conectarte, el aviso de actualización, los mensajes de desbloqueo y de runs, etc." },
        itIT = { "Nascondi le righe in chat", "Nasconde le righe che il diario scrive nella tua chat: la versione all'accesso, l'avviso di aggiornamento, i messaggi di sblocco e delle run e simili." },
        ptBR = { "Ocultar linhas do chat", "Oculta as linhas que o diário escreve no seu chat: a versão ao entrar, o aviso de atualização, as mensagens de desbloqueio e de runs e afins." },
        ruRU = { "Скрыть строки в чате", "Скрывает строки, которые журнал пишет в ваш чат: версию при входе, сообщение о новой версии, сообщения о разблокировке и забегах и т. п." },
        koKR = { "채팅 메시지 숨기기", "도감이 채팅창에 쓰는 메시지를 숨깁니다: 접속 시 버전, 업데이트 알림, 잠금 해제 및 던전 기록 메시지 등." },
        zhCN = { "隐藏聊天信息", "隐藏日志在聊天框中显示的信息：登录时的版本、更新提示、解锁和副本记录信息等。" },
        zhTW = { "隱藏聊天訊息", "隱藏日誌在聊天框中顯示的訊息：登入時的版本、更新提示、解鎖和副本紀錄訊息等。" },
    }
    strings.esMX = strings.esES
    for locale, pair in pairs(strings) do
        local t = FDJ.Locales and FDJ.Locales[locale]
        if t then
            if t.OPT_HIDE_CHAT == nil then t.OPT_HIDE_CHAT = pair[1] end
            if t.OPT_HIDE_CHAT_TIP == nil then t.OPT_HIDE_CHAT_TIP = pair[2] end
        end
    end
end

local panel

local OPTIONS = {
    { header = "OPT_UI" },




    { keybind = true, label = "OPT_BIND" },


    {
        buttons = {
            { label = "OPT_RESIZE", tip = "OPT_RESIZE_TIP",
                click = function() if FDJ.StartResizeMode then FDJ.StartResizeMode() end end },

            { label = "OPT_RESET_SIZE", tip = "OPT_RESET_SIZE_TIP",
                click = function() if FDJ.ResetJournalSize then FDJ.ResetJournalSize() end end },
        },
    },
    {


        label = "OPT_DARK_MODE",
        tip = "OPT_DARK_MODE_TIP",
        get = function() return FDJ.IsDarkMode and FDJ.IsDarkMode() or false end,
        set = function(on) if FDJ.SetDarkMode then FDJ.SetDarkMode(on) end end,
    },
    {



        label = "OPT_ALWAYS_PLACES",
        tip = "OPT_ALWAYS_PLACES_TIP",
        get = function() return (FDJ.MapMarkers and FDJ.MapMarkers.AllPlacesOn and FDJ.MapMarkers.AllPlacesOn()) and true or false end,
        set = function(on) if FDJ.MapMarkers and FDJ.MapMarkers.SetAllPlaces then FDJ.MapMarkers.SetAllPlaces(on) end end,
    },
    {
        label = "OPT_HIDE_ITEM_LINE",
        tip = "OPT_HIDE_ITEM_LINE_TIP",
        get = function() return Store().itemSourceStrip == false end,
        set = function(on) Store().itemSourceStrip = not on end,
    },
    {


        label = "OPT_AUTO_COMPARE",
        tip = "OPT_AUTO_COMPARE_TIP",
        get = function() return Store().autoCompare == true end,
        set = function(on) Store().autoCompare = on and true or nil end,
    },
    {
        label = "OPT_HIDE_MINIMAP",
        tip = "OPT_HIDE_MINIMAP_TIP",
        get = function() return Store().minimapHidden == true end,
        set = function(on)
            if on then
                if FDJ.HideMinimapButton then FDJ.HideMinimapButton() end
            elseif FDJ.ShowMinimapButton then
                FDJ.ShowMinimapButton()
            end
        end,
    },
    {

        label = "OPT_HIDE_CHAT",
        tip = "OPT_HIDE_CHAT_TIP",
        get = function() return Store().hideChatLines == true end,
        set = function(on) Store().hideChatLines = on and true or nil end,
    },
    {
        label = "OPT_HIDE_LFG",
        tip = "OPT_HIDE_LFG_TIP",
        get = function() return FDJ.IsLFGButtonHidden and FDJ.IsLFGButtonHidden() or false end,
        set = function(on) if FDJ.SetLFGButtonHidden then FDJ.SetLFGButtonHidden(on) end end,
    },
    {

        label = "OPT_HIDE_EXPORT",
        tip = "OPT_HIDE_EXPORT_TIP",
        get = function() return FDJ.IsExportButtonHidden and FDJ.IsExportButtonHidden() or false end,
        set = function(on) if FDJ.SetExportButtonHidden then FDJ.SetExportButtonHidden(on) end end,
    },
    {

        label = "OPT_HIDE_POST_QUESTS",
        tip = "OPT_HIDE_POST_QUESTS_TIP",
        get = function() return FDJ.IsQuestPostHidden and FDJ.IsQuestPostHidden() or false end,
        set = function(on) if FDJ.SetQuestPostHidden then FDJ.SetQuestPostHidden(on) end end,
    },










    { header = "OPT_TABS" },
    {
        label = "OPT_SHOW_SLEEPING_BAG",
        tip = "OPT_SHOW_SLEEPING_BAG_TIP",
        get = function() return not (FDJ.IsSleepingBagHidden and FDJ.IsSleepingBagHidden()) end,
        set = function(on) if FDJ.SetSleepingBagHidden then FDJ.SetSleepingBagHidden(not on) end end,
    },
    {




        label = "OPT_SHOW_ONYXIA",
        tip = "OPT_SHOW_ONYXIA_TIP",
        get = function() return FDJ.IsOnyxiaIconShown and FDJ.IsOnyxiaIconShown() or false end,
        set = function(on) if FDJ.SetOnyxiaIconShown then FDJ.SetOnyxiaIconShown(on) end end,
        refreshHome = true,
    },
    {

        label = "OPT_SHOW_TIER",
        tip = "OPT_SHOW_TIER_TIP",
        get = function() return not (FDJ.IsTierIconHidden and FDJ.IsTierIconHidden()) end,
        set = function(on) if FDJ.SetTierIconHidden then FDJ.SetTierIconHidden(not on) end end,
        refreshHome = true,
    },
    {


        label = "OPT_SHOW_REALS",
        tip = "OPT_SHOW_REALS_TIP",
        get = function() return not (FDJ.IsRealsIconHidden and FDJ.IsRealsIconHidden()) end,
        set = function(on) if FDJ.SetRealsIconHidden then FDJ.SetRealsIconHidden(not on) end end,
        refreshHome = true,
    },
    {


        label = "OPT_SHOW_PVP",
        tip = "OPT_SHOW_PVP_TIP",
        get = function() return not (FDJ.IsPvPIconHidden and FDJ.IsPvPIconHidden()) end,
        set = function(on) if FDJ.SetPvPIconHidden then FDJ.SetPvPIconHidden(not on) end end,
        refreshHome = true,
    },
    {




        label = "OPT_PVP_SHOW_ALL",
        tip = "OPT_PVP_SHOW_ALL_TIP",
        child = "OPT_SHOW_PVP",
        get = function() return FDJ.IsPvPShowAll and FDJ.IsPvPShowAll() or false end,
        set = function(on) if FDJ.SetPvPShowAll then FDJ.SetPvPShowAll(on) end end,
    },
    {
        label = "OPT_SHOW_RUNLOG",
        tip = "OPT_SHOW_RUNLOG_TIP",
        get = function() return not (FDJ.IsRunLogButtonHidden and FDJ.IsRunLogButtonHidden()) end,
        set = function(on) if FDJ.SetRunLogButtonHidden then FDJ.SetRunLogButtonHidden(not on) end end,
    },
    { header = "OPT_DUNGEON_LIST" },
    {
        label = "OPT_RPG_MODE",
        tip = "OPT_RPG_MODE_TIP",
        get = function() return FDJ.IsRPGMode and FDJ.IsRPGMode() or false end,
        set = function(on) if FDJ.SetJournalMode then FDJ.SetJournalMode(on and "rpg" or "gamer") end end,
        refreshHome = true,
    },
    {




        label = "OPT_FOREVER_ONLY",
        tip = "OPT_FOREVER_ONLY_TIP",
        get = function() return FDJ.IsForeverOnly and FDJ.IsForeverOnly() or false end,
        set = function(on) if FDJ.SetForeverOnly then FDJ.SetForeverOnly(on) end end,
        refreshHome = true,
    },
    {

        label = "OPT_MY_LEVEL_RANGE",
        tip = "OPT_MY_LEVEL_RANGE_TIP",
        get = function() return Store().onlyMyLevelRange == true end,
        set = function(on)
            Store().onlyMyLevelRange = on or nil
            if on then RehideFor("onlyMyLevelRange") end
        end,
        refreshHome = true,
    },
    {
        label = "OPT_HIDE_OUTLEVELED",
        tip = "OPT_HIDE_OUTLEVELED_TIP",
        get = function() return Store().autoHideOutleveled == true end,
        set = function(on)
            Store().autoHideOutleveled = on or nil
            if on then RehideFor("autoHideOutleveled") end
        end,
        refreshHome = true,
    },
    {
        label = "OPT_HIDE_QUESTS_DONE",
        tip = "OPT_HIDE_QUESTS_DONE_TIP",
        get = function() return Store().autoHideQuestsDone == true end,
        set = function(on)
            Store().autoHideQuestsDone = on or nil
            if on then RehideFor("autoHideQuestsDone") end
        end,
        refreshHome = true,
    },
    {
        label = "OPT_HIDE_DONE_TICK",
        tip = "OPT_HIDE_DONE_TICK_TIP",
        get = function() return Store().hideDoneTick == true end,
        set = function(on) Store().hideDoneTick = on or nil end,
        refreshHome = true,
    },




    { header = "OPT_MAPS" },
    {
        label = "OPT_HIDE_DUNGEON_MAP",
        tip = "OPT_HIDE_DUNGEON_MAP_TIP",
        get = function() return Store().worldMapOverlay == false end,
        set = function(on)
            if on then Store().worldMapOverlay = false else Store().worldMapOverlay = nil end
            if FDJ.RefreshWorldMapOverlay and WorldMapFrame and WorldMapFrame:IsShown() then pcall(FDJ.RefreshWorldMapOverlay) end
        end,
    },
    {
        label = "OPT_HIDE_MAP_BOSS_BUTTON",
        tip = "OPT_HIDE_MAP_BOSS_BUTTON_TIP",
        get = function() return FDJ.IsMapButtonHidden and FDJ.IsMapButtonHidden("boss") or false end,
        set = function(on) if FDJ.SetMapButtonHidden then FDJ.SetMapButtonHidden("boss", on) end end,
    },
    {
        label = "OPT_HIDE_MAP_QUESTS_BUTTON",
        tip = "OPT_HIDE_MAP_QUESTS_BUTTON_TIP",
        get = function() return FDJ.IsMapButtonHidden and FDJ.IsMapButtonHidden("quests") or false end,
        set = function(on) if FDJ.SetMapButtonHidden then FDJ.SetMapButtonHidden("quests", on) end end,
    },
    {
        label = "OPT_HIDE_MAP_LIVE_BUTTON",
        tip = "OPT_HIDE_MAP_LIVE_BUTTON_TIP",
        get = function() return FDJ.IsMapButtonHidden and FDJ.IsMapButtonHidden("live") or false end,
        set = function(on) if FDJ.SetMapButtonHidden then FDJ.SetMapButtonHidden("live", on) end end,
    },




    {
        label = "OPT_LIVE_POSITION_OFF",
        tip = "OPT_LIVE_POSITION_OFF_TIP",
        get = function() return Store().livePositionOff == true end,
        set = function(on)
            Store().livePositionOff = on or nil
            if FDJ.DungeonPosLiveChanged then pcall(FDJ.DungeonPosLiveChanged) end
        end,
    },


    { header = "QUESTS" },
    {
        label = "OPT_SHOW_ALL_CLASS",
        tip = "OPT_SHOW_ALL_CLASS_TIP",
        get = function() return Store().showAllClassQuests == true end,
        set = function(on)
            Store().showAllClassQuests = on or nil
            if FDJ.ScheduleQuestRefresh then pcall(FDJ.ScheduleQuestRefresh) end
        end,
        refreshHome = true,
    },
    {
        label = "OPT_SHOW_ALL_PROF",
        tip = "OPT_SHOW_ALL_PROF_TIP",
        get = function() return Store().showAllProfessionQuests == true end,
        set = function(on)
            Store().showAllProfessionQuests = on or nil
            if FDJ.ScheduleQuestRefresh then pcall(FDJ.ScheduleQuestRefresh) end
        end,
        refreshHome = true,
    },
    {



        label = "OPT_BOTH_FACTIONS",
        tip = "OPT_BOTH_FACTIONS_TIP",
        get = function() return Store().showBothFactions == true end,
        set = function(on)
            Store().showBothFactions = on or nil
            if FDJ.RefreshQuestFactionLock then pcall(FDJ.RefreshQuestFactionLock) end
        end,
    },
    {


        label = "OPT_HIDE_CHAIN_GLOW",
        tip = "OPT_HIDE_CHAIN_GLOW_TIP",
        get = function() return Store().hideChainGlow == true end,
        set = function(on)
            Store().hideChainGlow = on or nil
            if FDJ.ScheduleQuestRefresh then pcall(FDJ.ScheduleQuestRefresh) end
        end,
    },
    {



        label = "OPT_HIDE_UNAVAILABLE",
        tip = "OPT_HIDE_UNAVAILABLE_TIP",
        get = function() return Store().hideUnavailableQuests == true end,
        set = function(on)
            Store().hideUnavailableQuests = on or nil
            Store().hideUnavailableSeen = on and FDJ.UnavailableQuestIDs and FDJ.UnavailableQuestIDs() or nil
            if FDJ.ScheduleQuestRefresh then pcall(FDJ.ScheduleQuestRefresh) end
        end,
        refreshHome = true,
    },
    {




        label = "OPT_HIDE_DONE_QUESTS",
        tip = "OPT_HIDE_DONE_QUESTS_TIP",
        get = function() return Store().hideDoneQuests == true end,
        set = function(on)
            Store().hideDoneQuests = on or nil
            if FDJ.ScheduleQuestRefresh then pcall(FDJ.ScheduleQuestRefresh) end
        end,
    },
    {


        label = "OPT_HIDE_BREADCRUMBS",
        tip = "OPT_HIDE_BREADCRUMBS_TIP",
        get = function() return Store().hideBreadcrumbs == true end,
        set = function(on)
            Store().hideBreadcrumbs = on or nil
            if FDJ.ScheduleQuestRefresh then pcall(FDJ.ScheduleQuestRefresh) end
        end,
    },


    { header = "OPT_LOOT" },
    {
        label = "OPT_HIDE_QUEST_DROPS",
        tip = "OPT_HIDE_QUEST_DROPS_TIP",
        get = function() return Store().hideQuestDrops == true end,
        set = function(on)
            Store().hideQuestDrops = on or nil
            if FDJ.RefreshLootNow then pcall(FDJ.RefreshLootNow) end
        end,
    },




    { header = "OPT_TRACKER" },



    { keybind = true, label = "OPT_TRACK_BIND", binding = "FOREVERDUNGEONJOURNAL_TOGGLETRACKER" },
    {


        label = "OPT_TRACK_LOCK",
        tip = "OPT_TRACK_LOCK_TIP",
        get = function() return FDJ.TrackerOption and FDJ.TrackerOption("lock") or false end,
        set = function(on) if FDJ.SetTrackerOption then FDJ.SetTrackerOption("lock", on) end end,
    },
    {


        label = "OPT_TRACK_HIDE",
        tip = "OPT_TRACK_HIDE_TIP",
        get = function() return FDJ.TrackerOption and FDJ.TrackerOption("hide") or false end,
        set = function(on) if FDJ.SetTrackerHidden then FDJ.SetTrackerHidden(on) end end,
    },
    {
        label = "OPT_TRACK_NEVER",
        tip = "OPT_TRACK_NEVER_TIP",
        get = function() return FDJ.TrackerOption and FDJ.TrackerOption("never") or false end,
        set = function(on) if FDJ.SetTrackerOption then FDJ.SetTrackerOption("never", on) end end,
    },
    {
        label = "OPT_TRACK_SOLO",
        tip = "OPT_TRACK_SOLO_TIP",
        get = function() return FDJ.TrackerOption and FDJ.TrackerOption("solo") or false end,
        set = function(on) if FDJ.SetTrackerOption then FDJ.SetTrackerOption("solo", on) end end,
    },
    {
        label = "OPT_TRACK_HIDE_TIME",
        tip = "OPT_TRACK_HIDE_TIME_TIP",
        get = function() return FDJ.TrackerOption and FDJ.TrackerOption("hideTime") or false end,
        set = function(on) if FDJ.SetTrackerOption then FDJ.SetTrackerOption("hideTime", on) end end,
    },
    {
        label = "OPT_TRACK_HIDE_XP",
        tip = "OPT_TRACK_HIDE_XP_TIP",
        get = function() return FDJ.TrackerOption and FDJ.TrackerOption("hideXP") or false end,
        set = function(on) if FDJ.SetTrackerOption then FDJ.SetTrackerOption("hideXP", on) end end,
    },
    {
        label = "OPT_TRACK_HIDE_GOLD",
        tip = "OPT_TRACK_HIDE_GOLD_TIP",
        get = function() return FDJ.TrackerOption and FDJ.TrackerOption("hideGold") or false end,
        set = function(on) if FDJ.SetTrackerOption then FDJ.SetTrackerOption("hideGold", on) end end,
    },
    {

        label = "OPT_TRACK_HIDE_VENDOR",
        tip = "OPT_TRACK_HIDE_VENDOR_TIP",
        get = function() return FDJ.TrackerOption and FDJ.TrackerOption("hideVendor") or false end,
        set = function(on) if FDJ.SetTrackerOption then FDJ.SetTrackerOption("hideVendor", on) end end,
    },
    {
        label = "OPT_TRACK_HIDE_BOSSES",
        tip = "OPT_TRACK_HIDE_BOSSES_TIP",
        get = function() return FDJ.TrackerOption and FDJ.TrackerOption("hideBosses") or false end,
        set = function(on) if FDJ.SetTrackerOption then FDJ.SetTrackerOption("hideBosses", on) end end,
    },
    {

        label = "OPT_TRACK_MUTE_RARE",
        tip = "OPT_TRACK_MUTE_RARE_TIP",
        get = function() return FDJ.TrackerOption and FDJ.TrackerOption("muteRare") or false end,
        set = function(on) if FDJ.SetTrackerOption then FDJ.SetTrackerOption("muteRare", on) end end,
    },

    { header = "OPT_RPG_PAGE" },
    {

        label = "OPT_RPG_ENABLE",
        tip = "OPT_RPG_MODE_TIP",
        get = function() return FDJ.IsRPGMode and FDJ.IsRPGMode() or false end,
        set = function(on) if FDJ.SetJournalMode then FDJ.SetJournalMode(on and "rpg" or "gamer") end end,
        refreshHome = true,
    },
    {


        label = "OPT_RPG_ACCOUNT",
        tip = "OPT_RPG_ACCOUNT_TIP",
        get = function() return FDJ.RPGOption and FDJ.RPGOption("accountWide") or false end,
        set = function(on) if FDJ.SetRPGOption then FDJ.SetRPGOption("accountWide", on) end end,
        refreshHome = true,
    },
    {


        label = "OPT_RPG_SHOW_QUESTS",
        tip = "OPT_RPG_SHOW_QUESTS_TIP",
        get = function() return FDJ.RPGOption and FDJ.RPGOption("showQuests") or false end,
        set = function(on) if FDJ.SetRPGOption then FDJ.SetRPGOption("showQuests", on) end end,
        refreshHome = true,
    },
    {
        label = "OPT_RPG_HIDE_QUEST",
        tip = "OPT_RPG_HIDE_QUEST_TIP",
        get = function() return FDJ.RPGOption and FDJ.RPGOption("hideQuestPopups") or false end,
        set = function(on) if FDJ.SetRPGOption then FDJ.SetRPGOption("hideQuestPopups", on) end end,
    },
    {
        label = "OPT_RPG_HIDE_BOSS",
        tip = "OPT_RPG_HIDE_BOSS_TIP",
        get = function() return FDJ.RPGOption and FDJ.RPGOption("hideBossPopups") or false end,
        set = function(on) if FDJ.SetRPGOption then FDJ.SetRPGOption("hideBossPopups", on) end end,
    },
    {
        label = "OPT_RPG_MUTE",
        tip = "OPT_RPG_MUTE_TIP",
        get = function() return FDJ.RPGOption and FDJ.RPGOption("mute") or false end,
        set = function(on) if FDJ.SetRPGOption then FDJ.SetRPGOption("mute", on) end end,
    },
    {
        slider = true,
        label = "OPT_RPG_VOLUME",
        tip = "OPT_RPG_VOLUME_TIP",
        min = 0, max = 100, step = 5,
        get = function() return FDJ.RPGOption and FDJ.RPGOption("volume") or 85 end,
        set = function(v) if FDJ.SetRPGOption then FDJ.SetRPGOption("volume", v) end end,
    },
    {

        buttons = {
            { label = "OPT_RPG_EXPORT", tip = "OPT_RPG_EXPORT_TIP",
                click = function() if FDJ.ShowProgressExport then FDJ.ShowProgressExport() end end },
            { label = "OPT_RPG_IMPORT", tip = "OPT_RPG_IMPORT_TIP",
                click = function() if FDJ.ShowProgressImport then FDJ.ShowProgressImport() end end },
        },
    },
}




local BINDING = "FOREVERDUNGEONJOURNAL_TOGGLE"
local MODIFIER_KEYS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true, LMETA = true, RMETA = true }

local function Say(text) FDJ.ChatLine("|cffd8a83cDungeonJournal:|r " .. text) end


local MODIFIER_NAMES = { CTRL = "Ctrl", SHIFT = "Shift", ALT = "Alt", META = "Cmd" }
local function PrettyKey(key)
    if not key or key == "" then return nil end
    local parts = {}
    for part in key:gmatch("[^%-]+") do parts[#parts + 1] = part end
    if key:sub(-1) == "-" then parts[#parts + 1] = "-" end
    local last = table.remove(parts) or key
    local out = {}
    for _, mod in ipairs(parts) do out[#out + 1] = MODIFIER_NAMES[mod] or mod end
    local name = last
    if #last > 1 and _G["KEY_" .. last] then name = _G["KEY_" .. last] end
    out[#out + 1] = name
    return table.concat(out, "-")
end

local function BindingText(binding)
    if not GetBindingKey then return nil end
    local key1, key2 = GetBindingKey(binding or BINDING)
    if key1 and key2 then return PrettyKey(key1) .. ", " .. PrettyKey(key2) end
    return PrettyKey(key1)
end

local function SaveBindingSet()
    if SaveBindings and GetCurrentBindingSet then SaveBindings(GetCurrentBindingSet()) end
end

local function ClearJournalKeys(binding)
    if not GetBindingKey or not SetBinding then return end
    local key1, key2 = GetBindingKey(binding or BINDING)
    if key1 then SetBinding(key1) end
    if key2 then SetBinding(key2) end
end

local function CreateKeybindRow(parent, option, y)

    local binding = option.binding or BINDING
    local label = parent:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontNormal")
    label:SetPoint("TOPLEFT", 34, y - 4)
    label:SetText(L(option.label))
    panel.texts[#panel.texts + 1] = { label, option.label }



    local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
    button:SetSize(156, 21)
    button:SetPoint("TOPLEFT", parent, "TOPLEFT", 252, y)
    button:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 9,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    button:SetBackdropColor(0.085, 0.066, 0.074, 1)
    button:SetBackdropBorderColor(0.46, 0.45, 0.43, 1)
    local hover = button:CreateTexture(nil, "HIGHLIGHT")
    hover:SetPoint("TOPLEFT", 2, -2)
    hover:SetPoint("BOTTOMRIGHT", -2, 2)
    hover:SetTexture("Interface\\Buttons\\WHITE8X8")
    hover:SetVertexColor(1, 1, 1, 0.07)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button.text = button:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontHighlightSmall")
    button.text:SetPoint("LEFT", 6, 0)
    button.text:SetPoint("RIGHT", -6, 0)
    button.text:SetJustifyH("CENTER")
    button.text:SetWordWrap(false)

    local capturing = false
    local pending
    local function Refresh()
        local bound = BindingText(binding)
        local text = capturing and L("OPT_PRESS_KEY") or bound or L("OPT_NOT_BOUND")
        button.text:SetText(text)
        if capturing then
            button.text:SetTextColor(1.00, 0.82, 0.00)
            button:SetBackdropBorderColor(0.95, 0.95, 0.92, 1)
        elseif bound then
            button.text:SetTextColor(1, 1, 1)
            button:SetBackdropBorderColor(0.46, 0.45, 0.43, 1)
        else
            button.text:SetTextColor(0.50, 0.49, 0.47)
            button:SetBackdropBorderColor(0.46, 0.45, 0.43, 1)
        end
    end
    local function Stop()
        capturing = false
        pending = nil
        button:EnableKeyboard(false)
        if button.SetPropagateKeyboardInput then button:SetPropagateKeyboardInput(true) end
        Refresh()
    end

    button:SetScript("OnClick", function(_, mouse)
        if InCombatLockdown and InCombatLockdown() then
            Say(L("OPT_NO_COMBAT"))
            return
        end
        if mouse == "RightButton" then
            ClearJournalKeys(binding)
            SaveBindingSet()
            Stop()
            return
        end
        if capturing then Stop() return end
        capturing = true
        button:EnableKeyboard(true)
        if button.SetPropagateKeyboardInput then button:SetPropagateKeyboardInput(false) end
        Refresh()
    end)
    button:SetScript("OnKeyDown", function(_, key)
        if not capturing then return end
        if key == "ESCAPE" then Stop() return end
        if MODIFIER_KEYS[key] then return end
        local combo = ""
        if IsControlKeyDown and IsControlKeyDown() then combo = combo .. "CTRL-" end
        if IsShiftKeyDown and IsShiftKeyDown() then combo = combo .. "SHIFT-" end
        if IsAltKeyDown and IsAltKeyDown() then combo = combo .. "ALT-" end
        combo = combo .. key


        local current = GetBindingAction and GetBindingAction(combo)
        if current and current ~= "" and current ~= binding then
            Say(L("OPT_KEY_TAKEN", PrettyKey(combo)))
            Stop()
            return
        end


        pending = { combo = combo, key = key }
    end)
    button:SetScript("OnKeyUp", function(_, key)
        if not capturing or not pending or key ~= pending.key then return end
        local combo = pending.combo
        ClearJournalKeys(binding)
        if SetBinding then SetBinding(combo, binding) SaveBindingSet() end
        Stop()
    end)
    button:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L(option.label), 1, 0.82, 0.27)
        GameTooltip:AddLine(L("OPT_BIND_TIP"), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

    button:SetScript("OnHide", Stop)




    button:EnableKeyboard(false)
    if button.SetPropagateKeyboardInput then button:SetPropagateKeyboardInput(true) end
    button.Refresh = Refresh
    return button
end

local function Version()
    local getter = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    if getter then
        local ok, version = pcall(getter, "ForeverDungeonJournal", "Version")
        if ok and version then return tostring(version) end
    end
    return ""
end











local PANEL_W, PANEL_H = 660, 430
local SIDEBAR_W = 178
local LABEL_X, BOX_X = 34, 300

local BRONZE = { 0.50, 0.39, 0.22 }
local function Edge(frame, size, alpha)
    frame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = size or 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    frame:SetBackdropBorderColor(BRONZE[1], BRONZE[2], BRONZE[3], alpha or 1)
end

local function Line(parent, r, g, b, a)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetTexture("Interface\\Buttons\\WHITE8X8")
    t:SetVertexColor(r, g, b, a or 1)
    return t
end


local function GoldFade(tex, fromAlpha, toAlpha)
    tex:SetTexture("Interface\\Buttons\\WHITE8X8")
    local ok = pcall(function()
        tex:SetGradient("HORIZONTAL", CreateColor(1.00, 0.78, 0.10, fromAlpha), CreateColor(1.00, 0.78, 0.10, toAlpha))
    end)
    if not ok then tex:SetVertexColor(1.00, 0.78, 0.10, (fromAlpha + toAlpha) / 2) end
end



local function LinedFrame(frame, layers, drawLayer, openBottom)
    for i, c in ipairs(layers) do
        local d = i - 1
        local r, g, b, a = c[1] / 255, c[2] / 255, c[3] / 255, c[4] or 1
        local function L1()
            local t = frame:CreateTexture(nil, drawLayer or "BORDER")
            t:SetTexture("Interface\\Buttons\\WHITE8X8")
            t:SetVertexColor(r, g, b, a)
            return t
        end
        local top = L1()
        top:SetPoint("TOPLEFT", d, -d); top:SetPoint("TOPRIGHT", -d, -d); top:SetHeight(1)
        local left = L1()
        left:SetPoint("TOPLEFT", d, -d); left:SetPoint("BOTTOMLEFT", d, openBottom and 0 or d); left:SetWidth(1)
        local right = L1()
        right:SetPoint("TOPRIGHT", -d, -d); right:SetPoint("BOTTOMRIGHT", -d, openBottom and 0 or d); right:SetWidth(1)
        if not openBottom then
            local bottom = L1()
            bottom:SetPoint("BOTTOMLEFT", d, d); bottom:SetPoint("BOTTOMRIGHT", -d, d); bottom:SetHeight(1)
        end
    end
end


local WINDOW_EDGE = {
    { 51, 31, 14 }, { 182, 150, 104 }, { 177, 150, 109 }, { 49, 31, 16 },
    { 112, 76, 38 }, { 59, 41, 25 }, { 10, 7, 6 },
}
local BOX_EDGE = { { 100, 76, 60 }, { 64, 47, 38 } }
local TAB_EDGE = { { 122, 92, 72 }, { 96, 72, 58, 0.8 } }



local NINE = { "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner",
    "TopEdge", "BottomEdge", "LeftEdge", "RightEdge", "Center" }

local function CopyTexture(src, dst)
    local atlas = src.GetAtlas and src:GetAtlas()
    if atlas then
        dst:SetAtlas(atlas, false)
    else
        local tex = src:GetTexture()
        if not tex then return false end
        dst:SetTexture(tex)
        if src.GetTexCoord then dst:SetTexCoord(src:GetTexCoord()) end
    end
    if src.GetHorizTile and dst.SetHorizTile then dst:SetHorizTile(src:GetHorizTile()) end
    if src.GetVertTile and dst.SetVertTile then dst:SetVertTile(src:GetVertTile()) end
    if src.GetVertexColor then dst:SetVertexColor(src:GetVertexColor()) end
    return true
end

local function CopyGameFrameArt(dst)
    local sp = _G.SettingsPanel
    local nine = sp and sp.NineSlice
    if not nine or not nine.TopLeftCorner then return false end
    local holder = CreateFrame("Frame", nil, dst)
    holder:SetAllPoints(dst)
    holder:SetFrameLevel(dst:GetFrameLevel() + 1)
    local made, keyOf = {}, {}
    for _, key in ipairs(NINE) do
        local src = nine[key]
        if src then keyOf[src] = key end
        local hasArt = src and ((src.GetAtlas and src:GetAtlas()) or src:GetTexture())
        if hasArt then
            local layer, sub = src:GetDrawLayer()
            local t = holder:CreateTexture(nil, layer or "BORDER", nil, sub or 0)
            if CopyTexture(src, t) then
                t:SetSize(src:GetWidth(), src:GetHeight())
                made[key] = t
            end
        end
    end
    if not (made.TopLeftCorner and made.TopEdge and made.LeftEdge) then holder:Hide() return false end

    for key, t in pairs(made) do
        local src = nine[key]
        for i = 1, src:GetNumPoints() do
            local point, rel, relPoint, x, y = src:GetPoint(i)
            local target = holder
            if rel and keyOf[rel] and made[keyOf[rel]] then target = made[keyOf[rel]] end
            t:SetPoint(point, target, relPoint, x, y)
        end
    end
    dst.fdjNine = holder
    return true
end



local function DumpGameOptions()
    local sp = _G.SettingsPanel
    if not sp or not ForeverDungeonJournalDB then return end
    local out, n = {}, 0
    local function Walk(obj, path, depth)
        if n > 400 or depth > 4 then return end
        local function Add(region, p)
            n = n + 1
            if n > 400 then return end
            local line = p .. " [" .. (region.GetObjectType and region:GetObjectType() or "?") .. "]"
            if region.GetAtlas and region:GetAtlas() then line = line .. " atlas=" .. tostring(region:GetAtlas()) end
            if region.GetTexture and region:GetObjectType() == "Texture" and not region:GetAtlas() then line = line .. " tex=" .. tostring(region:GetTexture()) end
            if region.GetSize then local w, h = region:GetSize(); line = line .. string.format(" %.0fx%.0f", w or 0, h or 0) end
            if region.GetText and region:GetObjectType() == "FontString" then line = line .. " text=" .. tostring(region:GetText()) end
            out[#out + 1] = line
        end
        for key, value in pairs(obj) do
            if type(key) == "string" and type(value) == "table" and value.GetObjectType then
                local ok, kind = pcall(value.GetObjectType, value)
                if ok and (kind == "Texture" or kind == "FontString") then
                    Add(value, path .. "." .. key)
                elseif ok and depth < 4 and key ~= "parent" and value ~= obj then
                    Add(value, path .. "." .. key)
                    Walk(value, path .. "." .. key, depth + 1)
                end
            end
        end
    end
    pcall(Walk, sp, "SettingsPanel", 0)
    local function Kids(frame, path)
        if not (frame and frame.GetChildren) then return end
        for i, child in ipairs({ frame:GetChildren() }) do
            if i > 12 then break end
            pcall(Walk, child, path .. "#" .. i, 2)
            for _, r in ipairs({ child:GetRegions() }) do
                if r.GetObjectType and r:GetObjectType() == "Texture" then
                    n = n + 1
                    out[#out + 1] = path .. "#" .. i .. ".region [" .. tostring(r:GetDrawLayer()) .. "] atlas=" .. tostring(r:GetAtlas()) .. " tex=" .. tostring(r:GetTexture()) .. string.format(" %.0fx%.0f", r:GetWidth() or 0, r:GetHeight() or 0)
                end
            end
        end
    end
    pcall(Kids, sp.CategoryList and sp.CategoryList.ScrollBox and sp.CategoryList.ScrollBox.ScrollTarget, "CategoryRow")
    pcall(Kids, sp.Container and sp.Container.SettingsList and sp.Container.SettingsList.ScrollBox and sp.Container.SettingsList.ScrollBox.ScrollTarget, "SettingRow")
    table.sort(out)
    ForeverDungeonJournalDB.fdjOptionsDump = out
end



local function GoldBand(parent, layer, peak, split)
    local f = CreateFrame("Frame", nil, parent)
    local left = f:CreateTexture(nil, layer or "ARTWORK")
    local right = f:CreateTexture(nil, layer or "ARTWORK")
    GoldFade(left, 0, peak)
    GoldFade(right, peak, 0)
    left:SetPoint("TOPLEFT"); left:SetPoint("BOTTOMLEFT")
    right:SetPoint("TOPRIGHT"); right:SetPoint("BOTTOMRIGHT")
    right:SetPoint("LEFT", left, "RIGHT")
    f:SetScript("OnSizeChanged", function(self, w) left:SetWidth(math.max(1, (w or 0) * (split or 0.5))) end)
    left:SetWidth(40)
    return f
end

local function PageTitle(page, key)
    local title = page:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontHighlightHuge")
    title:SetPoint("TOPLEFT", 22, -18)
    title:SetTextColor(1, 1, 1)
    panel.texts[#panel.texts + 1] = { title, key }
    local rule = GoldBand(page, "ARTWORK", 0.75, 0.3)
    rule:SetPoint("TOPLEFT", 18, -52)
    rule:SetPoint("TOPRIGHT", -18, -52)
    rule:SetHeight(1)
    return -66
end


local function RowHover(page, y, height)
    local band = page:CreateTexture(nil, "BACKGROUND", nil, 1)
    band:SetPoint("TOPLEFT", 10, y + 2)
    band:SetPoint("TOPRIGHT", -10, y + 2)
    band:SetHeight(height or 32)
    band:SetTexture("Interface\\Buttons\\WHITE8X8")
    band:SetVertexColor(0.62, 0.60, 0.66, 0.16)
    band:Hide()
    return band
end

local function CreateOptionRow(page, option, y)
    local label = page:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontNormal")
    local indent = option.child and 22 or 0
    label:SetPoint("TOPLEFT", LABEL_X + indent, y - 7)
    label:SetWidth(BOX_X - LABEL_X - indent - 12)
    if option.child then

        local down = page:CreateTexture(nil, "ARTWORK")
        down:SetColorTexture(0.57, 0.43, 0.20, 0.8)
        down:SetSize(1, 12)
        down:SetPoint("TOPLEFT", LABEL_X + 6, y + 1)
        local across = page:CreateTexture(nil, "ARTWORK")
        across:SetColorTexture(0.57, 0.43, 0.20, 0.8)
        across:SetSize(10, 1)
        across:SetPoint("TOPLEFT", LABEL_X + 6, y - 11)
    end
    label:SetJustifyH("LEFT")
    label:SetText(L(option.label))
    panel.texts[#panel.texts + 1] = { label, option.label }

    local check = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
    FDJ.OwnFonts(check)
    check:SetSize(30, 30)
    check:SetPoint("TOPLEFT", BOX_X, y)
    check.option = option
    check.label = label

    check:SetHitRectInsets(-(BOX_X - LABEL_X), 0, 0, 0)
    check:SetScript("OnClick", function(self)
        local on = self:GetChecked() and true or false
        pcall(self.option.set, on)
        if self.option.refreshHome and FDJ.RefreshHomeCards then pcall(FDJ.RefreshHomeCards) end

        if FDJ.RefreshSettingsChecks then pcall(FDJ.RefreshSettingsChecks) end
    end)
    local band = RowHover(page, y)
    check:SetScript("OnEnter", function(self)
        band:Show()
        label:SetTextColor(1, 1, 1)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L(self.option.label), 1, 0.82, 0.27)
        GameTooltip:AddLine(L(self.option.tip), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    check:SetScript("OnLeave", function(self)
        band:Hide()
        if self.fdjOff then label:SetTextColor(0.50, 0.50, 0.50) else label:SetTextColor(1.00, 0.82, 0.00) end
        if GameTooltip then GameTooltip:Hide() end
    end)
    panel.checks[#panel.checks + 1] = check
end



local function CreateSliderRow(page, option, y)
    local label = page:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontNormal")
    label:SetPoint("TOPLEFT", LABEL_X, y - 7)
    label:SetJustifyH("LEFT")
    label:SetText(L(option.label))
    panel.texts[#panel.texts + 1] = { label, option.label }

    local slider = CreateFrame("Slider", nil, page, "BackdropTemplate")
    slider:SetOrientation("HORIZONTAL")
    slider:SetSize(190, 16)
    slider:SetPoint("TOPLEFT", LABEL_X + 4, y - 30)
    slider:SetBackdrop({
        bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
        edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
        tile = true, tileSize = 8, edgeSize = 8,
        insets = { left = 3, right = 3, top = 6, bottom = 6 },
    })
    slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    slider:SetMinMaxValues(option.min or 0, option.max or 100)
    slider:SetValueStep(option.step or 5)
    if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
    slider.option = option
    local value = page:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontHighlight")
    value:SetPoint("LEFT", slider, "RIGHT", 12, 0)
    slider.valueText = value
    slider:SetScript("OnValueChanged", function(self, v)
        v = math.floor(v + 0.5)
        self.valueText:SetText(v .. "%")
        if self.fdjSetting then return end
        pcall(self.option.set, v)
    end)
    slider:SetScript("OnMouseUp", function()
        if FDJ.PlayRPGFanfare then pcall(FDJ.PlayRPGFanfare) end
    end)
    slider:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L(self.option.label), 1, 0.82, 0.27)
        GameTooltip:AddLine(L(self.option.tip), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    slider:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    slider.Refresh = function(self)
        local ok, v = pcall(self.option.get)
        self.fdjSetting = true
        self:SetValue(ok and tonumber(v) or 85)
        self.valueText:SetText(math.floor(self:GetValue() + 0.5) .. "%")
        self.fdjSetting = nil
    end
    panel.sliders = panel.sliders or {}
    panel.sliders[#panel.sliders + 1] = slider
end


local function CreateButtonsRow(page, option, y)
    local x = LABEL_X
    for _, spec in ipairs(option.buttons) do
        local button = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
        FDJ.OwnFonts(button)
        button:SetSize(spec.width or 150, 24)
        button:SetPoint("TOPLEFT", page, "TOPLEFT", x, y - 6)
        button:SetText(L(spec.label))
        panel.texts[#panel.texts + 1] = { button, spec.label }
        button:SetScript("OnClick", function()
            if spec.click then pcall(spec.click) end
        end)
        button:SetScript("OnEnter", function(self)
            if not GameTooltip or not spec.tip then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(L(spec.label), 1, 0.82, 0.27)
            GameTooltip:AddLine(L(spec.tip), 1, 1, 1, true)
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        x = x + (spec.width or 150) + 12
    end
end

local function BuildDiscordPage(page)
    local y = PageTitle(page, "OPT_DISCORD")
    local text = page:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontNormal")
    text:SetPoint("TOPLEFT", LABEL_X, y - 10)
    text:SetPoint("RIGHT", page, "RIGHT", -34, 0)
    text:SetJustifyH("LEFT")
    panel.texts[#panel.texts + 1] = { text, "OPT_DISCORD_TEXT" }

    local link = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
    link:SetSize(300, 26)
    link:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 6, -22)
    link:SetAutoFocus(false)
    link:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    link:SetScript("OnTextChanged", function(self, user)
        if user then self:SetText(FDJ.DISCORD_LINK or ""); self:HighlightText() end
    end)
    link:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    link:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)

    local hint = page:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", link, "BOTTOMLEFT", -4, -8)
    hint:SetTextColor(0.75, 0.72, 0.66)
    panel.texts[#panel.texts + 1] = { hint, "OPT_DISCORD_COPY" }

    link:SetScript("OnKeyDown", function(self, key)
        if key == "C" and IsControlKeyDown and IsControlKeyDown() then
            C_Timer.After(0.05, function()
                self:ClearFocus()
                hint:SetText(L("OPT_COPIED"))
                hint:SetTextColor(0.25, 1.00, 0.25)
            end)
        end
    end)
    link:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0) end)



    page:SetScript("OnShow", function()
        link:SetText(FDJ.DISCORD_LINK or "")
        link:ClearFocus()
        hint:SetText(L("OPT_DISCORD_COPY"))
        hint:SetTextColor(0.75, 0.72, 0.66)
    end)
end








local function BuildExportPage(page)
    local y = PageTitle(page, "OPT_EXPORT")
    local info = page:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontNormal")
    info:SetPoint("TOPLEFT", LABEL_X, y - 10)
    info:SetPoint("RIGHT", page, "RIGHT", -34, 0)
    info:SetJustifyH("LEFT")

    local code = CreateFrame("EditBox", nil, page)
    code:SetMultiLine(false)
    code:SetMaxLetters(0)
    code:SetFontObject("ForeverDJ_GameFontHighlightSmall")
    code:SetPoint("TOPLEFT", info, "BOTTOMLEFT", 6, -22)
    code:SetPoint("RIGHT", page, "RIGHT", -40, 0)
    code:SetHeight(22)
    code:SetAutoFocus(false)
    code:SetTextInsets(4, 4, 0, 0)
    if code.SetClipsChildren then code:SetClipsChildren(true) end
    code:SetScript("OnMouseUp", function(self) self:HighlightText() end)
    code:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    code:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0) end)
    code:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    code:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)

    code:SetScript("OnTextChanged", function(self, byUser)
        if byUser then
            self:SetText(page.code or "")
            self:HighlightText()
        end
    end)
    local codeBg = CreateFrame("Frame", nil, page, "BackdropTemplate")
    codeBg:SetPoint("TOPLEFT", code, -6, 6)
    codeBg:SetPoint("BOTTOMRIGHT", code, 6, -6)
    codeBg:SetFrameLevel(math.max(0, code:GetFrameLevel() - 1))
    if codeBg.SetBackdrop then
        codeBg:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 10,
            insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
        codeBg:SetBackdropColor(0, 0, 0, 0.6)
        codeBg:SetBackdropBorderColor(0.28, 0.28, 0.28, 1)
    end





    local glow = page:CreateTexture(nil, "BACKGROUND", nil, 2)
    glow:SetPoint("LEFT", page, "LEFT", 10, 0)
    glow:SetPoint("RIGHT", page, "RIGHT", -10, 0)
    glow:SetPoint("TOP", codeBg, "TOP", 0, 5)
    glow:SetPoint("BOTTOM", codeBg, "BOTTOM", 0, -5)
    glow:SetTexture("Interface\\Buttons\\WHITE8X8")
    glow:SetVertexColor(1.00, 0.78, 0.25, 0.35)
    glow:SetAlpha(0)
    local pulse = glow:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local fade = pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(0)
    fade:SetToAlpha(1)
    fade:SetDuration(0.4)
    pulse:SetScript("OnLoop", function(self)
        self.loops = (self.loops or 0) + 1
        if self.loops >= 6 then self:Stop() end
    end)
    function page.PulseCode()
        pulse.loops = 0
        pulse:Stop()
        pulse:Play()
    end


    local siteLabel = page:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontNormal")
    siteLabel:SetPoint("TOPLEFT", code, "BOTTOMLEFT", -6, -26)
    panel.texts[#panel.texts + 1] = { siteLabel, "EXPORT_SITE" }
    local site = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
    if FDJ.OwnFonts then FDJ.OwnFonts(site) end
    site:SetSize(250, 22)
    site:SetPoint("LEFT", siteLabel, "RIGHT", 12, 0)
    site:SetAutoFocus(false)
    site:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    site:SetScript("OnMouseUp", function(self) self:HighlightText() end)
    site:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0) end)
    site:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    site:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    site:SetScript("OnTextChanged", function(self, byUser)
        if byUser then
            self:SetText(FDJ.SITE_CHARACTER_URL or "")
            self:HighlightText()
        end
    end)

    local copy = page:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontHighlightSmall")
    copy:SetPoint("TOPLEFT", siteLabel, "BOTTOMLEFT", 0, -22)
    copy:SetPoint("RIGHT", page, "RIGHT", -34, 0)
    copy:SetJustifyH("LEFT")
    copy:SetTextColor(0.75, 0.72, 0.66)
    panel.texts[#panel.texts + 1] = { copy, "EXPORT_COPY" }





    local bottom = CreateFrame("Frame", nil, page)
    bottom:SetPoint("BOTTOMLEFT", 0, 8)
    bottom:SetPoint("BOTTOMRIGHT", 0, 8)
    bottom:SetHeight(40)
    local rule = GoldBand(page, "ARTWORK", 0.75, 0.3)
    rule:SetPoint("BOTTOMLEFT", bottom, "TOPLEFT", 18, 4)
    rule:SetPoint("BOTTOMRIGHT", bottom, "TOPRIGHT", -18, 4)
    rule:SetHeight(1)
    CreateOptionRow(bottom, {
        label = "OPT_HIDE_EXPORT",
        tip = "OPT_HIDE_EXPORT_TIP",
        get = function() return FDJ.IsExportButtonHidden and FDJ.IsExportButtonHidden() or false end,
        set = function(on) if FDJ.SetExportButtonHidden then FDJ.SetExportButtonHidden(on) end end,
    }, -4)





    local function Fill()
        local ok, text, questCount, name = false, nil, nil, nil
        if FDJ.BuildExportCode then ok, text, questCount, name = pcall(FDJ.BuildExportCode) end
        if ok and type(text) == "string" then
            page.code = text
            info:SetText(string.format(L("EXPORT_HINT"), name or "?", questCount or 0))
        else
            page.code = ""
            info:SetText(L("EXPORT_ERROR"))
        end
        code:SetText(page.code)
        if code.SetCursorPosition then code:SetCursorPosition(0) end
        if page.pulseWanted then
            page.pulseWanted = nil



            local db = ForeverDungeonJournalDB
            if type(db) == "table" and not db.exportPulseSeen then
                db.exportPulseSeen = true
                page.PulseCode()
            end
        end
    end
    page:SetScript("OnShow", function()
        page.code = ""
        info:SetText("")
        code:SetText("")
        code:ClearFocus()
        site:SetText(FDJ.SITE_CHARACTER_URL or "")
        if site.SetCursorPosition then site:SetCursorPosition(0) end
        site:ClearFocus()
        page.fillToken = (page.fillToken or 0) + 1
        local token = page.fillToken
        local function Later()
            if page.fillToken == token and page:IsVisible() then Fill() end
        end
        if C_Timer and C_Timer.After then C_Timer.After(0.05, Later) else Fill() end
    end)
    page:SetScript("OnHide", function() page.fillToken = (page.fillToken or 0) + 1 end)
end








local SCROLL_TOP = 58
local SCROLL_BOTTOM = 6
local SCROLL_BAR_SPACE = 24
local SCROLL_STEP = 35



local function GameScrollBar(page, scroll)
    if not (ScrollUtil and ScrollUtil.InitScrollFrameWithScrollBar) then return nil end
    local ok, bar = pcall(CreateFrame, "EventFrame", nil, page, "MinimalScrollBar")
    if not (ok and bar) then return nil end
    bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 8, -2)
    bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 8, 2)
    if not pcall(ScrollUtil.InitScrollFrameWithScrollBar, scroll, bar) then
        bar:Hide()
        return nil
    end
    if scroll.SetPanExtent then scroll:SetPanExtent(SCROLL_STEP) end
    return bar
end



local function PlainScrollBar(page, scroll)
    local bar = CreateFrame("Slider", nil, page)
    bar:SetOrientation("VERTICAL")
    bar:SetWidth(8)
    bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 8, -2)
    bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 8, 2)
    local track = bar:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints(bar)
    track:SetTexture("Interface\\Buttons\\WHITE8X8")
    track:SetVertexColor(0, 0, 0, 0.55)
    bar:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
    local thumb = bar:GetThumbTexture()
    if thumb then
        thumb:SetSize(8, 34)
        thumb:SetVertexColor(0.72, 0.45, 0.16, 1)
    end
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    bar:SetScript("OnValueChanged", function(_, value)
        if math.abs((scroll:GetVerticalScroll() or 0) - value) > 0.5 then scroll:SetVerticalScroll(value) end
    end)
    scroll:SetScript("OnScrollRangeChanged", function(self, _, range)
        range = math.max(0, range or 0)
        bar:SetMinMaxValues(0, range)
        bar:SetValue(math.min(self:GetVerticalScroll() or 0, range))
    end)
    scroll:SetScript("OnVerticalScroll", function(_, offset)
        if math.abs(bar:GetValue() - offset) > 0.5 then bar:SetValue(offset) end
    end)
    scroll:SetScript("OnMouseWheel", function(_, delta)
        local _, max = bar:GetMinMaxValues()
        bar:SetValue(math.max(0, math.min(max or 0, bar:GetValue() - delta * SCROLL_STEP)))
    end)
    return bar
end



local function ScrollPage(page, titleY)
    local scroll = CreateFrame("ScrollFrame", nil, page)
    scroll:SetPoint("TOPLEFT", 0, -SCROLL_TOP)
    scroll:SetPoint("BOTTOMRIGHT", -SCROLL_BAR_SPACE, SCROLL_BOTTOM)
    scroll:EnableMouseWheel(true)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(PANEL_W - 28 - SIDEBAR_W - 1 - SCROLL_BAR_SPACE, 1)
    scroll:SetScrollChild(content)
    content.fdjScroll = scroll
    page.scroll, page.content = scroll, content

    local bar = GameScrollBar(page, scroll) or PlainScrollBar(page, scroll)
    page.scrollBar = bar


    local function Refresh()
        if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
        local view = scroll:GetHeight() or 0
        local fits = view <= 0 or (content:GetHeight() or 0) <= view + 0.5
        if fits and (scroll:GetVerticalScroll() or 0) > 0 then scroll:SetVerticalScroll(0) end
        bar:SetShown(not fits)
    end
    page.fdjRefreshScroll = Refresh
    scroll:HookScript("OnScrollRangeChanged", Refresh)
    scroll:HookScript("OnSizeChanged", function(self, w)
        if w and w > 0 then content:SetWidth(w) end
        Refresh()
    end)
    page:HookScript("OnShow", Refresh)
    bar:Hide()
    return content, titleY + SCROLL_TOP
end


local function ScrollRowIntoView(row)
    local content = row and row:GetParent()
    local scroll = content and content.fdjScroll
    if not scroll then return end
    if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
    local _, _, _, _, y = row:GetPoint(1)
    local top = math.max(0, -(y or 0) - 8)
    local bottom = top + 36
    local view = scroll:GetHeight() or 0
    local current = scroll:GetVerticalScroll() or 0
    local target = current
    if top < current then
        target = top
    elseif bottom > current + view then
        target = bottom - view
    end
    local range = scroll:GetVerticalScrollRange() or 0
    target = math.max(0, math.min(range, target))
    if math.abs(target - current) > 0.5 then scroll:SetVerticalScroll(target) end
end


local function CreatePanel()
    panel = CreateFrame("Frame", "ForeverDungeonJournalSettings", UIParent, "BackdropTemplate")
    panel:SetSize(PANEL_W, PANEL_H)
    panel:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    panel:SetFrameStrata("FULLSCREEN_DIALOG")
    panel:SetToplevel(true)
    panel:SetClampedToScreen(true)
    panel:EnableMouse(true)
    panel:SetMovable(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", panel.StartMoving)
    panel:SetScript("OnDragStop", panel.StopMovingOrSizing)


    local function Scale() return (ForeverDungeonJournalDB and ForeverDungeonJournalDB.optionsScale) or 1 end
    panel:SetScale(Scale())
    local function PinTopLeft(newScale)
        local eff = panel:GetEffectiveScale()
        local left, top = panel:GetLeft(), panel:GetTop()
        if not (left and top) then panel:SetScale(newScale) return end
        local sx, sy = left * eff, top * eff
        panel:SetScale(newScale)
        local e2 = panel:GetEffectiveScale()
        panel:ClearAllPoints()
        panel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", sx / e2, sy / e2)
    end
    local grip = CreateFrame("Button", nil, panel)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -4, 4)
    grip:SetFrameLevel(panel:GetFrameLevel() + 20)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function(self)
        local cx = GetCursorPosition()
        self.startX = cx
        self.startScale = panel:GetScale()
        self.startW = panel:GetWidth() * panel:GetEffectiveScale()
        self:SetScript("OnUpdate", function(g)
            local x = GetCursorPosition()
            local s = g.startScale * (g.startW + (x - g.startX)) / g.startW
            s = math.max(0.75, math.min(2.0, s))
            if math.abs(s - panel:GetScale()) > 0.005 then PinTopLeft(s) end
        end)
    end)
    grip:SetScript("OnMouseUp", function(self)
        self:SetScript("OnUpdate", nil)
        ForeverDungeonJournalDB = ForeverDungeonJournalDB or {}
        ForeverDungeonJournalDB.optionsScale = panel:GetScale()
    end)
    panel:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", insets = { left = 6, right = 6, top = 6, bottom = 6 } })
    panel:SetBackdropColor(0.176, 0.13, 0.15, 0.90)
    pcall(DumpGameOptions)
    local copied = false
    do local ok, res = pcall(CopyGameFrameArt, panel); copied = ok and res end
    panel.fdjGameArt = copied
    if not copied then LinedFrame(panel, WINDOW_EDGE, "BORDER") end
    for _, p in ipairs(copied and {} or { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
        local glint = panel:CreateTexture(nil, "ARTWORK")
        glint:SetTexture("Interface\\Buttons\\WHITE8X8")
        glint:SetVertexColor(0.85, 0.77, 0.62, 1)
        glint:SetSize(3, 3)
        glint:SetPoint(p, (p:find("LEFT") and 1 or -1), (p:find("TOP") and -1 or 1))
    end
    if UISpecialFrames then tinsert(UISpecialFrames, "ForeverDungeonJournalSettings") end

    panel.checks, panel.keybinds, panel.texts = {}, {}, {}


    local bar = panel:CreateTexture(nil, "BACKGROUND", nil, 2)
    bar:SetPoint("TOPLEFT", 7, -7)
    bar:SetPoint("TOPRIGHT", -7, -7)
    bar:SetHeight(20)
    bar:SetTexture("Interface\\Buttons\\WHITE8X8")
    bar:SetVertexColor(0.15, 0.095, 0.06, 1)
    local rule = { { 26, 17, 12 }, { 58, 39, 18 }, { 107, 74, 34 }, { 93, 67, 37 }, { 40, 16, 4 } }
    if copied then bar:Hide(); rule = {} end
    for i, c in ipairs(rule) do
        local t = panel:CreateTexture(nil, "BORDER")
        t:SetTexture("Interface\\Buttons\\WHITE8X8")
        t:SetVertexColor(c[1] / 255, c[2] / 255, c[3] / 255, 1)
        t:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -(i - 1))
        t:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, -(i - 1))
        t:SetHeight(1)
    end
    local over = CreateFrame("Frame", nil, panel)
    over:SetAllPoints(panel)
    over:SetFrameLevel(panel:GetFrameLevel() + 3)
    local title = over:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontNormalSmall")
    title:SetPoint("CENTER", panel, "TOP", 9, -12)
    local titleIcon = over:CreateTexture(nil, "OVERLAY")
    titleIcon:SetSize(15, 15)
    titleIcon:SetPoint("RIGHT", title, "LEFT", -4, 0)
    titleIcon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
    titleIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    title:SetText("Dungeon Journal")
    local version = over:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontDisableSmall")
    version:SetPoint("LEFT", panel, "TOPLEFT", 12, -12)
    version:SetText(Version())
    local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
    close:SetPoint("CENTER", panel, "TOPRIGHT", -13, -13)
    close:SetScript("OnClick", function() panel:Hide() end)


    local box = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    box:SetPoint("TOPLEFT", 14, -66)
    box:SetPoint("BOTTOMRIGHT", -14, 44)
    box:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    box:SetBackdropColor(0.11, 0.078, 0.067, 0.92)
    box:SetBackdropBorderColor(0.50, 0.39, 0.31, 1)
    box:SetFrameLevel(panel:GetFrameLevel() + 4)


    local optionsView = CreateFrame("Frame", nil, box)
    optionsView:SetAllPoints(box)
    local divider = Line(optionsView, BRONZE[1], BRONZE[2], BRONZE[3], 0.8)
    divider:SetPoint("TOPLEFT", SIDEBAR_W, -4)
    divider:SetPoint("BOTTOMLEFT", SIDEBAR_W, 4)
    divider:SetWidth(1)

    local header = CreateFrame("Frame", nil, optionsView, "BackdropTemplate")
    header:SetPoint("TOPLEFT", 6, -10)
    header:SetSize(SIDEBAR_W - 12, 28)
    Edge(header, 10)
    header:SetBackdropColor(0.20, 0.14, 0.09, 0.96)
    header:SetBackdropBorderColor(0.36, 0.27, 0.15, 1)
    local headerText = header:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontHighlightLarge")
    headerText:SetPoint("LEFT", 12, 0)
    headerText:SetText("Dungeon Journal")

    local pages, entries = {}, {}
    local page, y
    local rows, bottom
    for _, option in ipairs(OPTIONS) do
        if option.header then
            page = CreateFrame("Frame", nil, optionsView)
            page:SetPoint("TOPLEFT", SIDEBAR_W + 1, 0)
            page:SetPoint("BOTTOMRIGHT", 0, 0)
            page:Hide()
            pages[#pages + 1] = page
            page.key = option.header
            y = PageTitle(page, option.header)
            rows, y = ScrollPage(page, y)
            bottom = nil
        elseif option.keybind then
            local row = CreateKeybindRow(rows, option, y - 4)
            panel.keybinds[#panel.keybinds + 1] = row
            bottom = y - 26
            y = y - 36
        elseif option.slider then
            CreateSliderRow(rows, option, y)
            bottom = y - 48
            y = y - 54
        elseif option.buttons then
            CreateButtonsRow(rows, option, y)
            bottom = y - 32
            y = y - 40
        elseif not option.action then
            CreateOptionRow(rows, option, y)
            bottom = y - 32
            y = y - 35
        end

        if rows and bottom then rows:SetHeight(math.max(1, -bottom + 4)) end
    end

    local function SelectPage(index)
        panel.selectedPage = index
        for i, p in ipairs(pages) do
            p:SetShown(i == index)
            local e = entries[i]
            e.fade:SetShown(i == index)
            e.text:SetTextColor(i == index and 1 or 1, i == index and 1 or 0.82, i == index and 1 or 0)
        end
    end
    for i, p in ipairs(pages) do
        local e = CreateFrame("Button", nil, optionsView)
        e:SetSize(SIDEBAR_W - 14, 22)
        e:SetPoint("TOPLEFT", 8, -44 - (i - 1) * 22)
        e.fade = GoldBand(e, "BACKGROUND", 0.32, 0.35)
        e.fade:SetPoint("BOTTOMLEFT", 0, 0)
        e.fade:SetPoint("BOTTOMRIGHT", 0, 0)
        e.fade:SetHeight(22)
        e.fade:SetFrameLevel(e:GetFrameLevel())
        e.underline = GoldBand(e, "ARTWORK", 0.95, 0.35)
        e.underline:SetPoint("BOTTOMLEFT", 0, 0)
        e.underline:SetPoint("BOTTOMRIGHT", 0, 0)
        e.underline:SetHeight(1)
        e.fade:Hide()
        e.text = e:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontNormal")
        e.text:SetPoint("LEFT", 22, 0)
        panel.texts[#panel.texts + 1] = { e.text, p.key }
        e:SetScript("OnClick", function() SelectPage(i) end)
        e:SetScript("OnEnter", function(self) if panel.selectedPage ~= i then self.text:SetTextColor(1, 1, 1) end end)
        e:SetScript("OnLeave", function(self) if panel.selectedPage ~= i then self.text:SetTextColor(1, 0.82, 0) end end)
        entries[i] = e
    end

    local baseSelect = SelectPage
    SelectPage = function(index)
        baseSelect(index)
        for i, e in ipairs(entries) do e.underline:SetShown(i == index) end
    end



    local exportView = CreateFrame("Frame", nil, box)
    exportView:SetAllPoints(box)
    exportView:Hide()
    BuildExportPage(exportView)
    panel.exportView, panel.exportTab = exportView, 2


    local discordView = CreateFrame("Frame", nil, box)
    discordView:SetAllPoints(box)
    BuildDiscordPage(discordView)


    local views = { optionsView, exportView, discordView }
    local tabKeys = { "OPT_TAB_OPTIONS", "RUNLOG_EXPORT", "OPT_DISCORD" }
    panel.tabs = {}
    local function SelectTab(index)
        panel.selectedTab = index
        for i, tab in ipairs(panel.tabs) do
            local on = (i == index)
            views[i]:SetShown(on)
            tab.text:SetTextColor(on and 1 or 1, on and 1 or 0.82, on and 1 or 0)
            tab.fill:SetVertexColor(1, 1, 1, on and 0.05 or 0)
            if tab.SetActive then tab:SetActive(on) end
        end
    end
    for i, key in ipairs(tabKeys) do
        local tab = CreateFrame("Button", nil, panel)
        tab:SetHeight(26)
        tab.fill = tab:CreateTexture(nil, "BACKGROUND")
        tab.fill:SetPoint("TOPLEFT", 2, -2)
        tab.fill:SetPoint("BOTTOMRIGHT", -2, 0)
        tab.fill:SetTexture("Interface\\Buttons\\WHITE8X8")


        local hasAtlas = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("Options_Tab_Middle")
        if hasAtlas then
            tab.fill:SetAlpha(0)
            tab.L = tab:CreateTexture(nil, "BORDER")
            tab.M = tab:CreateTexture(nil, "BORDER")
            tab.R = tab:CreateTexture(nil, "BORDER")
            tab.L:SetPoint("BOTTOMLEFT")
            tab.R:SetPoint("BOTTOMRIGHT")
            tab.M:SetPoint("BOTTOMLEFT", tab.L, "BOTTOMRIGHT")
            tab.M:SetPoint("BOTTOMRIGHT", tab.R, "BOTTOMLEFT")
            function tab.SetActive(self, on)
                local p = on and "Options_Tab_Active_" or "Options_Tab_"
                local h = on and 26 or 23
                self.L:SetAtlas(p .. "Left"); self.L:SetSize(7, h)
                self.M:SetAtlas(p .. "Middle"); self.M:SetHeight(h)
                self.R:SetAtlas(p .. "Right"); self.R:SetSize(7, h)
                self.text:ClearAllPoints()
                self.text:SetPoint("CENTER", self, "BOTTOM", 0, on and 13 or 11)
            end
        else
            LinedFrame(tab, TAB_EDGE, "BORDER", true)
        end
        tab.text = tab:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontNormalSmall")
        tab.text:SetPoint("CENTER", 0, 1)
        tab.key = key
        tab:SetScript("OnClick", function()
            if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_TAB) end
            SelectTab(i)
        end)
        tab:SetScript("OnEnter", function(self) if panel.selectedTab ~= i then self.text:SetTextColor(1, 1, 1) end end)
        tab:SetScript("OnLeave", function(self) if panel.selectedTab ~= i then self.text:SetTextColor(1, 0.82, 0) end end)
        panel.tabs[i] = tab
    end
    local function LayoutTabs()
        local left = 14
        for _, tab in ipairs(panel.tabs) do
            tab:SetWidth(math.max(86, (tab.text:GetStringWidth() or 50) + 40))
            tab:ClearAllPoints()
            tab:SetPoint("BOTTOMLEFT", box, "TOPLEFT", left, -2)
            left = left + tab:GetWidth() + 6
        end
    end


    do






        local results = CreateFrame("Frame", nil, optionsView)
        results:SetPoint("TOPLEFT", SIDEBAR_W + 1, 0)
        results:SetPoint("BOTTOMRIGHT", 0, 0)
        results:Hide()
        local resultsRows, resultsY = ScrollPage(results, PageTitle(results, "OPT_SEARCH_RESULTS"))
        local noneFound = resultsRows:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontDisable")
        noneFound:SetPoint("TOPLEFT", LABEL_X, resultsY - 7)
        panel.texts[#panel.texts + 1] = { noneFound, "OPT_SEARCH_NONE" }
        noneFound:Hide()



        local function Fold(text)
            local s = tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower()
            s = s:gsub("\195([\128-\158])", function(c)
                local b = c:byte()
                if b ~= 151 then return "\195" .. string.char(b + 32) end
            end)
            s = s:gsub("\208\129", "\209\145")
            s = s:gsub("\208([\144-\159])", function(c) return "\208" .. string.char(c:byte() + 32) end)
            s = s:gsub("\208([\160-\175])", function(c) return "\209" .. string.char(c:byte() - 32) end)
            return s
        end
        local function OptionText(option, section)
            local parts = { L(section) }
            if option.label then parts[#parts + 1] = L(option.label) end
            if option.tip then parts[#parts + 1] = L(option.tip) end
            if option.keybind then parts[#parts + 1] = L("OPT_BIND_TIP") end
            for _, spec in ipairs(option.buttons or {}) do
                parts[#parts + 1] = L(spec.label)
                if spec.tip then parts[#parts + 1] = L(spec.tip) end
            end
            return Fold(table.concat(parts, " "))
        end


        local mirrors, sectionNames = {}, {}
        local function Mirror(option)
            local holder = mirrors[option]
            if holder then return holder end
            holder = CreateFrame("Frame", nil, resultsRows)
            if option.keybind then
                panel.keybinds[#panel.keybinds + 1] = CreateKeybindRow(holder, option, -4)
                holder.h = 36
            elseif option.slider then
                CreateSliderRow(holder, option, 0)
                holder.h = 54
            elseif option.buttons then
                CreateButtonsRow(holder, option, 0)
                holder.h = 40
            else
                CreateOptionRow(holder, option, 0)
                holder.h = 35
            end
            mirrors[option] = holder
            return holder
        end
        local function SectionName(key)
            local s = sectionNames[key]
            if not s then
                s = resultsRows:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontHighlightSmall")
                s:SetTextColor(0.80, 0.68, 0.45)
                sectionNames[key] = s
            end
            return s
        end
        local function RefreshValues()
            for _, button in ipairs(panel.keybinds) do button.Refresh() end
            for _, slider in ipairs(panel.sliders or {}) do slider:Refresh() end
            for _, check in ipairs(panel.checks) do
                local ok, value = pcall(check.option.get)
                check:SetChecked(ok and value or false)
            end
        end

        local searching = false
        local function RunSearch(text)
            local words = {}
            for w in Fold(text):gmatch("%S+") do words[#words + 1] = w end
            if #words == 0 then
                if searching then
                    searching = false
                    results:Hide()
                    SelectPage(panel.selectedPage or 1)
                    RefreshValues()
                end
                return
            end
            searching = true
            if panel.selectedTab ~= 1 then SelectTab(1) end
            for _, p in ipairs(pages) do p:Hide() end
            for _, e in ipairs(entries) do
                e.fade:Hide()
                e.underline:Hide()
                e.text:SetTextColor(1, 0.82, 0)
            end
            for _, holder in pairs(mirrors) do holder:Hide() end
            for _, s in pairs(sectionNames) do s:Hide() end
            local y, found, section, shownSection = resultsY, 0, nil, nil
            for _, option in ipairs(OPTIONS) do
                if option.header then
                    section = option.header
                elseif not option.action then
                    local text = OptionText(option, section)
                    local all = true
                    for _, w in ipairs(words) do
                        if not text:find(w, 1, true) then all = false break end
                    end
                    if all then
                        if shownSection ~= section then
                            shownSection = section
                            local s = SectionName(section)
                            s:SetText(L(section))
                            s:ClearAllPoints()
                            s:SetPoint("TOPLEFT", 22, y - 6)
                            s:Show()
                            y = y - 24
                        end
                        local holder = Mirror(option)
                        holder:ClearAllPoints()
                        holder:SetPoint("TOPLEFT", resultsRows, "TOPLEFT", 0, y)
                        holder:SetPoint("TOPRIGHT", resultsRows, "TOPRIGHT", 0, y)
                        holder:SetHeight(holder.h)
                        holder:Show()
                        y = y - holder.h
                        found = found + 1
                    end
                end
            end
            noneFound:SetShown(found == 0)
            resultsRows:SetHeight(math.max(1, -y + 4))
            results:Show()
            if results.scroll then results.scroll:SetVerticalScroll(0) end
            if results.fdjRefreshScroll then results.fdjRefreshScroll() end
            RefreshValues()
        end


        local search = CreateFrame("EditBox", "ForeverDungeonJournalSettingsSearch", panel, "BackdropTemplate")
        search:SetSize(176, 22)
        search:SetPoint("BOTTOMRIGHT", box, "TOPRIGHT", -4, 4)
        search:SetFrameLevel(box:GetFrameLevel() + 2)
        search:SetAutoFocus(false)
        search:SetMaxLetters(40)
        search:SetFontObject("ForeverDJ_GameFontHighlightSmall")
        search:SetTextInsets(22, 20, 0, 0)
        search:SetJustifyH("LEFT")
        search:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 10,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        search:SetBackdropColor(0.045, 0.043, 0.040, 0.98)
        search:SetBackdropBorderColor(0.34, 0.31, 0.27, 1)
        local icon = search:CreateTexture(nil, "ARTWORK")
        icon:SetSize(12, 12)
        icon:SetPoint("LEFT", 6, 0)
        icon:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
        icon:SetVertexColor(0.72, 0.70, 0.66)
        local placeholder = search:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontHighlightSmall")
        placeholder:SetPoint("LEFT", 22, 0)
        placeholder:SetPoint("RIGHT", -20, 0)
        placeholder:SetJustifyH("LEFT")
        placeholder:SetWordWrap(false)
        placeholder:SetTextColor(0.48, 0.47, 0.44)
        panel.texts[#panel.texts + 1] = { placeholder, "OPT_SEARCH" }
        local clear = CreateFrame("Button", nil, search)
        clear:SetSize(14, 14)
        clear:SetPoint("RIGHT", -4, 0)
        clear:SetNormalTexture("Interface\\Buttons\\UI-StopButton")
        clear:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
        clear:Hide()
        clear:SetScript("OnClick", function()
            search:SetText("")
            search:ClearFocus()
        end)
        search:SetScript("OnTextChanged", function(self)
            local text = self:GetText() or ""
            placeholder:SetShown(text == "")
            clear:SetShown(text ~= "")
            RunSearch(text)
        end)
        search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
        panel.searchBox = search


        for _, e in ipairs(entries) do
            e:HookScript("OnClick", function()
                if searching then
                    search:SetText("")
                    search:ClearFocus()
                end
            end)
        end

        panel:HookScript("OnHide", function()
            search:ClearFocus()
            if (search:GetText() or "") ~= "" then search:SetText("") end
        end)
    end





    panel:SetScript("OnShow", function(self)
        for _, entry in ipairs(self.texts) do entry[1]:SetText(L(entry[2])) end
        for _, tab in ipairs(self.tabs) do tab.text:SetText(L(tab.key)) end
        LayoutTabs()
        SelectTab(self.selectedTab or 1)
        SelectPage(self.selectedPage or 1)
        for _, button in ipairs(self.keybinds) do button.Refresh() end
        for _, slider in ipairs(self.sliders or {}) do slider:Refresh() end
        for _, check in ipairs(self.checks) do
            local ok, value = pcall(check.option.get)
            check:SetChecked(ok and value or false)
        end
    end)
    panel:Hide()
end



function FDJ.RefreshSettingsChecks()
    if not (panel and panel.checks) then return end
    local on = {}
    for _, check in ipairs(panel.checks) do
        local ok, value = pcall(check.option.get)
        check:SetChecked(ok and value or false)
        on[check.option.label] = ok and value and true or false
    end

    for _, check in ipairs(panel.checks) do
        local parent = check.option.child
        if parent and on[parent] ~= nil then
            check.fdjOff = not on[parent]
            if check.fdjOff then check:Disable() else check:Enable() end
            if check.label then
                if check.fdjOff then check.label:SetTextColor(0.50, 0.50, 0.50) else check.label:SetTextColor(1.00, 0.82, 0.00) end
            end
        end
    end
end

function FDJ.ToggleSettingsPanel()
    if not panel then CreatePanel() end
    if panel:IsShown() then panel:Hide() else panel:Show() end
end







function ForeverDungeonJournal_OnAddonCompartmentClick(_, mouseButton)
    if mouseButton == "RightButton" then
        if FDJ.ToggleSettingsPanel then FDJ.ToggleSettingsPanel() end
    elseif FDJ.ToggleJournal then
        FDJ.ToggleJournal()
    end
end

function ForeverDungeonJournal_OnAddonCompartmentEnter(_, owner)
    if not GameTooltip then return end
    GameTooltip:SetOwner(owner or UIParent, "ANCHOR_LEFT")
    GameTooltip:AddLine("Dungeon Journal", 1, 0.82, 0.25)
    GameTooltip:AddLine(L("MINIMAP_LEFT"), 1, 1, 1)
    GameTooltip:AddLine(L("MINIMAP_OPTIONS"), 0.8, 0.8, 0.8)
    GameTooltip:Show()
end

function ForeverDungeonJournal_OnAddonCompartmentLeave()
    if GameTooltip then GameTooltip:Hide() end
end




local function PulseRow(check)
    if not check.fdjPulse then
        local page = check:GetParent()
        local _, _, _, _, y = check:GetPoint(1)
        local glow = page:CreateTexture(nil, "BACKGROUND", nil, 2)
        glow:SetPoint("TOPLEFT", 10, (y or 0) + 2)
        glow:SetPoint("TOPRIGHT", -10, (y or 0) + 2)
        glow:SetHeight(32)
        glow:SetTexture("Interface\\Buttons\\WHITE8X8")
        glow:SetVertexColor(1.00, 0.78, 0.25, 0.35)
        glow:SetAlpha(0)
        local pulse = glow:CreateAnimationGroup()
        pulse:SetLooping("BOUNCE")
        local fade = pulse:CreateAnimation("Alpha")
        fade:SetFromAlpha(0)
        fade:SetToAlpha(1)
        fade:SetDuration(0.4)
        pulse:SetScript("OnLoop", function(self)
            self.loops = (self.loops or 0) + 1
            if self.loops >= 6 then self:Stop() end
        end)
        check.fdjPulse = pulse
    end
    check.fdjPulse.loops = 0
    check.fdjPulse:Stop()
    check.fdjPulse:Play()
end




function FDJ.OpenExportTab()
    if not panel then CreatePanel() end
    panel.selectedTab = panel.exportTab or 2
    if panel.exportView then panel.exportView.pulseWanted = true end
    if panel:IsShown() then panel:Hide() end
    panel:Show()
    if panel.Raise then panel:Raise() end
end


function FDJ.OpenSettingsAt(label, quiet)
    if not panel then CreatePanel() end
    local pageIndex, pages = 1, 0
    for _, option in ipairs(OPTIONS) do
        if option.header then pages = pages + 1 end
        if option.label == label then
            pageIndex = math.max(1, pages)
            break
        end
    end
    panel.selectedTab = 1
    panel.selectedPage = pageIndex
    if panel:IsShown() then panel:Hide() end
    panel:Show()
    if panel.Raise then panel:Raise() end


    local function Reveal()
        for _, check in ipairs(panel.checks or {}) do
            if check.option and check.option.label == label then ScrollRowIntoView(check) end
        end
    end
    if C_Timer and C_Timer.After then C_Timer.After(0.05, Reveal) else Reveal() end
    if quiet then return end
    for _, check in ipairs(panel.checks or {}) do
        if check.option and check.option.label == label then PulseRow(check) end
    end
end








do
    local strings = {
        enUS = { OPT_HIDE_UNAVAILABLE = "Hide unavailable quests",
            OPT_HIDE_UNAVAILABLE_TIP = "Hides the quests marked Unavailable (not in WoW Forever for now, or not for your race). If an update makes one of them available again, this option turns itself off so you see it." },
        deDE = { OPT_HIDE_UNAVAILABLE = "Nicht verfügbare Quests ausblenden",
            OPT_HIDE_UNAVAILABLE_TIP = "Blendet Quests aus, die als nicht verfügbar markiert sind (derzeit nicht in WoW Forever oder nicht für dein Volk). Wird eine davon durch ein Update wieder verfügbar, schaltet sich diese Option von selbst aus, damit du sie siehst." },
        frFR = { OPT_HIDE_UNAVAILABLE = "Masquer les quêtes indisponibles",
            OPT_HIDE_UNAVAILABLE_TIP = "Masque les quêtes marquées indisponibles (absentes de WoW Forever pour l'instant, ou pas pour votre race). Si une mise à jour en rend une de nouveau disponible, cette option se désactive d'elle-même pour que vous la voyiez." },
        esES = { OPT_HIDE_UNAVAILABLE = "Ocultar misiones no disponibles",
            OPT_HIDE_UNAVAILABLE_TIP = "Oculta las misiones marcadas como no disponibles (aún no están en WoW Forever o no son para tu raza). Si una actualización vuelve a hacer disponible alguna, esta opción se desactiva sola para que la veas." },
        itIT = { OPT_HIDE_UNAVAILABLE = "Nascondi missioni non disponibili",
            OPT_HIDE_UNAVAILABLE_TIP = "Nasconde le missioni segnate come non disponibili (per ora non in WoW Forever, o non per la tua razza). Se un aggiornamento ne rende di nuovo disponibile una, questa opzione si disattiva da sola così la vedi." },
        ptBR = { OPT_HIDE_UNAVAILABLE = "Ocultar missões indisponíveis",
            OPT_HIDE_UNAVAILABLE_TIP = "Oculta as missões marcadas como indisponíveis (ainda não estão no WoW Forever ou não são para a sua raça). Se uma atualização deixar alguma disponível de novo, esta opção se desliga sozinha para você vê-la." },
        ruRU = { OPT_HIDE_UNAVAILABLE = "Скрывать недоступные задания",
            OPT_HIDE_UNAVAILABLE_TIP = "Скрывает задания, помеченные как недоступные (пока нет в WoW Forever или не для вашей расы). Если обновление снова сделает какое-то из них доступным, этот параметр отключится сам, чтобы вы его увидели." },
        koKR = { OPT_HIDE_UNAVAILABLE = "이용 불가 퀘스트 숨기기",
            OPT_HIDE_UNAVAILABLE_TIP = "이용 불가로 표시된 퀘스트를 숨깁니다(현재 WoW Forever에 없거나 내 종족은 받을 수 없음). 업데이트로 그중 하나가 다시 가능해지면 이 옵션이 자동으로 꺼져 그 퀘스트가 보입니다." },
        zhCN = { OPT_HIDE_UNAVAILABLE = "隐藏不可用的任务",
            OPT_HIDE_UNAVAILABLE_TIP = "隐藏标为不可用的任务（目前不在WoW Forever中，或你的种族无法接取）。如果更新让其中某个任务重新可用，此选项会自动关闭，让你看到它。" },
        zhTW = { OPT_HIDE_UNAVAILABLE = "隱藏無法使用的任務",
            OPT_HIDE_UNAVAILABLE_TIP = "隱藏標為無法使用的任務（目前不在WoW Forever中，或你的種族無法接取）。如果更新讓其中某個任務重新可用，此選項會自動關閉，讓你看到它。" },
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


    FDJ.UnavailableQuestIDs = function()
        local ids = {}
        for _, dungeon in pairs(FDJ.DB or {}) do
            local quests = type(dungeon) == "table" and dungeon.quests
            for _, q in ipairs(type(quests) == "table" and quests or {}) do
                if type(q) == "table" and type(q.id) == "number"
                    and (q.unavailable or type(q.unavailableRaces) == "table") then
                    ids[q.id] = true
                end
            end
        end
        return ids
    end
    FDJ.CheckHideUnavailable = function()
        local db = Store()
        if not db.hideUnavailableQuests then db.hideUnavailableSeen = nil return end
        local now = FDJ.UnavailableQuestIDs()
        for id in pairs(type(db.hideUnavailableSeen) == "table" and db.hideUnavailableSeen or {}) do
            if not now[id] then
                db.hideUnavailableQuests = nil
                db.hideUnavailableSeen = nil
                return
            end
        end
        db.hideUnavailableSeen = now
    end
    if type(CreateFrame) == "function" then
        local watcher = CreateFrame("Frame")
        watcher:RegisterEvent("PLAYER_LOGIN")
        watcher:SetScript("OnEvent", function() pcall(FDJ.CheckHideUnavailable) end)
    end
end



do
    local strings = {
        enUS = { OPT_HIDE_BREADCRUMBS = "Hide breadcrumb quests",
            OPT_HIDE_BREADCRUMBS_TIP = "Leaves out the optional breadcrumb quests: the Breadcrumb Quests section at the bottom of a dungeon's quest list, and the breadcrumbs before step 1 in quest chains." },
        deDE = { OPT_HIDE_BREADCRUMBS = "Hinführungsquests ausblenden",
            OPT_HIDE_BREADCRUMBS_TIP = "Lässt die optionalen Hinführungsquests weg: den Abschnitt Hinführungsquests unten in der Questliste eines Dungeons und die Hinführungsquests vor Schritt 1 in Questreihen." },
        frFR = { OPT_HIDE_BREADCRUMBS = "Masquer les quêtes d'introduction",
            OPT_HIDE_BREADCRUMBS_TIP = "Retire les quêtes d'introduction facultatives : la section des quêtes d'introduction en bas de la liste des quêtes d'un donjon, et celles placées avant l'étape 1 dans les suites de quêtes." },
        esES = { OPT_HIDE_BREADCRUMBS = "Ocultar misiones de introducción",
            OPT_HIDE_BREADCRUMBS_TIP = "Quita las misiones de introducción opcionales: la sección de misiones de introducción al final de la lista de misiones de una mazmorra y las que aparecen antes del paso 1 en las cadenas de misiones." },
        itIT = { OPT_HIDE_BREADCRUMBS = "Nascondi missioni introduttive",
            OPT_HIDE_BREADCRUMBS_TIP = "Toglie le missioni introduttive facoltative: la sezione delle missioni introduttive in fondo all'elenco delle missioni di una spedizione e quelle prima del passo 1 nelle catene di missioni." },
        ptBR = { OPT_HIDE_BREADCRUMBS = "Ocultar missões introdutórias",
            OPT_HIDE_BREADCRUMBS_TIP = "Tira as missões introdutórias opcionais: a seção de missões introdutórias no fim da lista de missões de uma masmorra e as que aparecem antes da etapa 1 nas cadeias de missões." },
        ruRU = { OPT_HIDE_BREADCRUMBS = "Скрывать вводные задания",
            OPT_HIDE_BREADCRUMBS_TIP = "Убирает необязательные вводные задания: раздел вводных заданий внизу списка заданий подземелья и вводные задания перед шагом 1 в цепочках." },
        koKR = { OPT_HIDE_BREADCRUMBS = "안내 퀘스트 숨기기",
            OPT_HIDE_BREADCRUMBS_TIP = "선택 사항인 안내 퀘스트를 숨깁니다. 던전 퀘스트 목록 아래의 안내 퀘스트 항목과 연계 퀘스트의 1단계 앞에 있는 안내 퀘스트가 사라집니다." },
        zhCN = { OPT_HIDE_BREADCRUMBS = "隐藏引导任务",
            OPT_HIDE_BREADCRUMBS_TIP = "不显示可选的引导任务：副本任务列表底部的引导任务部分，以及任务链中第1步之前的引导任务。" },
        zhTW = { OPT_HIDE_BREADCRUMBS = "隱藏引導任務",
            OPT_HIDE_BREADCRUMBS_TIP = "不顯示可選的引導任務：副本任務列表底部的引導任務部分，以及任務鏈中第1步之前的引導任務。" },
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



do
    local strings = {
        enUS = { OPT_HIDE_DONE_QUESTS = "Hide completed quests",
            OPT_HIDE_DONE_QUESTS_TIP = "Leaves the quests you've handed in out of a dungeon's quest list, so you only see what's left to do. The dungeon list still counts them." },
        deDE = { OPT_HIDE_DONE_QUESTS = "Abgeschlossene Quests ausblenden",
            OPT_HIDE_DONE_QUESTS_TIP = "Lässt die Quests, die du abgegeben hast, aus der Questliste eines Dungeons weg, damit du nur siehst, was noch zu tun ist. Die Dungeonliste zählt sie weiterhin." },
        frFR = { OPT_HIDE_DONE_QUESTS = "Masquer les quêtes terminées",
            OPT_HIDE_DONE_QUESTS_TIP = "Retire de la liste des quêtes d'un donjon celles que vous avez rendues, pour ne voir que ce qu'il reste à faire. La liste des donjons les compte toujours." },
        esES = { OPT_HIDE_DONE_QUESTS = "Ocultar misiones completadas",
            OPT_HIDE_DONE_QUESTS_TIP = "Quita de la lista de misiones de una mazmorra las que ya entregaste, para que solo veas lo que te queda por hacer. La lista de mazmorras las sigue contando." },
        itIT = { OPT_HIDE_DONE_QUESTS = "Nascondi missioni completate",
            OPT_HIDE_DONE_QUESTS_TIP = "Toglie dall'elenco delle missioni di una spedizione quelle che hai già consegnato, così vedi solo cosa ti resta da fare. L'elenco delle spedizioni le conta comunque." },
        ptBR = { OPT_HIDE_DONE_QUESTS = "Ocultar missões concluídas",
            OPT_HIDE_DONE_QUESTS_TIP = "Tira da lista de missões de uma masmorra as que você já entregou, para você ver só o que falta fazer. A lista de masmorras continua contando-as." },
        ruRU = { OPT_HIDE_DONE_QUESTS = "Скрывать выполненные задания",
            OPT_HIDE_DONE_QUESTS_TIP = "Убирает из списка заданий подземелья те, что вы уже сдали, чтобы видеть только то, что осталось. Список подземелий по-прежнему их учитывает." },
        koKR = { OPT_HIDE_DONE_QUESTS = "완료한 퀘스트 숨기기",
            OPT_HIDE_DONE_QUESTS_TIP = "이미 완료한 퀘스트를 던전 퀘스트 목록에서 빼서 남은 것만 보이게 합니다. 던전 목록에서는 계속 집계됩니다." },
        zhCN = { OPT_HIDE_DONE_QUESTS = "隐藏已完成的任务",
            OPT_HIDE_DONE_QUESTS_TIP = "在副本的任务列表中不显示你已交付的任务，只显示还要做的。副本列表仍会计入它们。" },
        zhTW = { OPT_HIDE_DONE_QUESTS = "隱藏已完成的任務",
            OPT_HIDE_DONE_QUESTS_TIP = "在副本的任務列表中不顯示你已交付的任務，只顯示還要做的。副本列表仍會計入它們。" },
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



do
    local strings = {
        enUS = { OPT_LOOT = "Loot",
            OPT_HIDE_QUEST_DROPS = "Hide quest item drops", OPT_HIDE_QUEST_DROPS_TIP = "Boss loot pages don't list the quest items a boss drops." },
        deDE = { OPT_LOOT = "Beute",
            OPT_HIDE_QUEST_DROPS = "Questgegenstände in der Beute ausblenden", OPT_HIDE_QUEST_DROPS_TIP = "Die Beuteseiten der Bosse führen die Questgegenstände nicht auf, die ein Boss fallen lässt." },
        frFR = { OPT_LOOT = "Butin",
            OPT_HIDE_QUEST_DROPS = "Masquer les objets de quête du butin", OPT_HIDE_QUEST_DROPS_TIP = "Les pages de butin des boss ne listent pas les objets de quête qu'un boss laisse tomber." },
        esES = { OPT_LOOT = "Botín",
            OPT_HIDE_QUEST_DROPS = "Ocultar objetos de misión del botín", OPT_HIDE_QUEST_DROPS_TIP = "Las páginas de botín de los jefes no muestran los objetos de misión que suelta un jefe." },
        itIT = { OPT_LOOT = "Bottino",
            OPT_HIDE_QUEST_DROPS = "Nascondi oggetti di missione dal bottino", OPT_HIDE_QUEST_DROPS_TIP = "Le pagine del bottino dei boss non elencano gli oggetti di missione che un boss lascia cadere." },
        ptBR = { OPT_LOOT = "Saque",
            OPT_HIDE_QUEST_DROPS = "Ocultar itens de missão do saque", OPT_HIDE_QUEST_DROPS_TIP = "As páginas de saque dos chefes não listam os itens de missão que um chefe deixa cair." },
        ruRU = { OPT_LOOT = "Добыча",
            OPT_HIDE_QUEST_DROPS = "Скрыть предметы для заданий", OPT_HIDE_QUEST_DROPS_TIP = "На страницах добычи боссов не показываются предметы для заданий, которые падают с босса." },
        koKR = { OPT_LOOT = "전리품",
            OPT_HIDE_QUEST_DROPS = "퀘스트 아이템 숨기기", OPT_HIDE_QUEST_DROPS_TIP = "우두머리 전리품 페이지에 우두머리가 떨구는 퀘스트 아이템을 표시하지 않습니다." },
        zhCN = { OPT_LOOT = "掉落",
            OPT_HIDE_QUEST_DROPS = "隐藏任务物品掉落", OPT_HIDE_QUEST_DROPS_TIP = "首领掉落页面不列出首领掉落的任务物品。" },
        zhTW = { OPT_LOOT = "掉落",
            OPT_HIDE_QUEST_DROPS = "隱藏任務物品掉落", OPT_HIDE_QUEST_DROPS_TIP = "首領掉落頁面不列出首領掉落的任務物品。" },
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


do
    local strings = {
        enUS = { OPT_HIDE_MAP_LIVE_BUTTON = "Hide \"Disable Live Position\" button", OPT_HIDE_MAP_LIVE_BUTTON_TIP = "Hides the Disable Live Position box on the dungeon maps. The live position itself is not changed." },
        deDE = { OPT_HIDE_MAP_LIVE_BUTTON = "Schaltfläche „Live-Position deaktivieren“ ausblenden", OPT_HIDE_MAP_LIVE_BUTTON_TIP = "Blendet das Feld „Live-Position deaktivieren“ auf den Dungeonkarten aus. Die Live-Position selbst bleibt unverändert." },
        frFR = { OPT_HIDE_MAP_LIVE_BUTTON = "Masquer le bouton « Désactiver la position en direct »", OPT_HIDE_MAP_LIVE_BUTTON_TIP = "Masque le cadre « Désactiver la position en direct » sur les cartes de donjon. La position en direct elle-même ne change pas." },
        esES = { OPT_HIDE_MAP_LIVE_BUTTON = "Ocultar el botón «Desactivar la posición en directo»", OPT_HIDE_MAP_LIVE_BUTTON_TIP = "Oculta el recuadro «Desactivar la posición en directo» de los mapas de mazmorra. La posición en directo no cambia." },
        itIT = { OPT_HIDE_MAP_LIVE_BUTTON = "Nascondi il pulsante «Disattiva la posizione in tempo reale»", OPT_HIDE_MAP_LIVE_BUTTON_TIP = "Nasconde il riquadro «Disattiva la posizione in tempo reale» sulle mappe delle spedizioni. La posizione in tempo reale non cambia." },
        ptBR = { OPT_HIDE_MAP_LIVE_BUTTON = "Ocultar o botão “Desativar a posição ao vivo”", OPT_HIDE_MAP_LIVE_BUTTON_TIP = "Oculta a caixa “Desativar a posição ao vivo” nos mapas de masmorra. A posição ao vivo em si não muda." },
        ruRU = { OPT_HIDE_MAP_LIVE_BUTTON = "Скрыть кнопку «Отключить позицию в реальном времени»", OPT_HIDE_MAP_LIVE_BUTTON_TIP = "Скрывает поле «Отключить позицию в реальном времени» на картах подземелий. Сама позиция в реальном времени не меняется." },
        koKR = { OPT_HIDE_MAP_LIVE_BUTTON = "'실시간 위치 끄기' 버튼 숨기기", OPT_HIDE_MAP_LIVE_BUTTON_TIP = "던전 지도의 '실시간 위치 끄기' 상자를 숨깁니다. 실시간 위치 설정은 바뀌지 않습니다." },
        zhCN = { OPT_HIDE_MAP_LIVE_BUTTON = "隐藏“禁用实时位置”按钮", OPT_HIDE_MAP_LIVE_BUTTON_TIP = "隐藏地下城地图上的“禁用实时位置”框。实时位置本身不会改变。" },
        zhTW = { OPT_HIDE_MAP_LIVE_BUTTON = "隱藏「停用即時位置」按鈕", OPT_HIDE_MAP_LIVE_BUTTON_TIP = "隱藏地城地圖上的「停用即時位置」框。即時位置本身不會改變。" },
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



do
    local strings = {
        enUS = { OPT_MAPS = "Maps",
            OPT_HIDE_MAP_BOSS_BUTTON = "Hide Boss icons button", OPT_HIDE_MAP_BOSS_BUTTON_TIP = "Hides the Boss icons box (- and +) at the bottom left of the dungeon maps. The boss icons keep the size you set.",
            OPT_HIDE_MAP_QUESTS_BUTTON = "Hide quests button", OPT_HIDE_MAP_QUESTS_BUTTON_TIP = "Hides the Hide quests box on the dungeon maps. The quests stay shown or hidden as you left them." },
        deDE = { OPT_MAPS = "Karten",
            OPT_HIDE_MAP_BOSS_BUTTON = "Schaltfläche „Boss-Symbole“ ausblenden", OPT_HIDE_MAP_BOSS_BUTTON_TIP = "Blendet das Feld „Boss-Symbole“ (- und +) unten links auf den Dungeonkarten aus. Die Boss-Symbole behalten die eingestellte Größe.",
            OPT_HIDE_MAP_QUESTS_BUTTON = "Schaltfläche „Quests ausblenden“ ausblenden", OPT_HIDE_MAP_QUESTS_BUTTON_TIP = "Blendet das Feld „Quests ausblenden“ auf den Dungeonkarten aus. Die Quests bleiben so angezeigt oder ausgeblendet, wie du sie gelassen hast." },
        frFR = { OPT_MAPS = "Cartes",
            OPT_HIDE_MAP_BOSS_BUTTON = "Masquer le bouton « Icônes des boss »", OPT_HIDE_MAP_BOSS_BUTTON_TIP = "Masque le cadre « Icônes des boss » (- et +) en bas à gauche des cartes de donjon. Les icônes des boss gardent la taille choisie.",
            OPT_HIDE_MAP_QUESTS_BUTTON = "Masquer le bouton « Masquer les quêtes »", OPT_HIDE_MAP_QUESTS_BUTTON_TIP = "Masque le cadre « Masquer les quêtes » sur les cartes de donjon. Les quêtes restent affichées ou masquées comme vous les avez laissées." },
        esES = { OPT_MAPS = "Mapas",
            OPT_HIDE_MAP_BOSS_BUTTON = "Ocultar el botón «Iconos de jefes»", OPT_HIDE_MAP_BOSS_BUTTON_TIP = "Oculta el recuadro «Iconos de jefes» (- y +) abajo a la izquierda de los mapas de mazmorra. Los iconos de jefes mantienen el tamaño elegido.",
            OPT_HIDE_MAP_QUESTS_BUTTON = "Ocultar el botón «Ocultar misiones»", OPT_HIDE_MAP_QUESTS_BUTTON_TIP = "Oculta el recuadro «Ocultar misiones» de los mapas de mazmorra. Las misiones siguen mostradas u ocultas como las dejaste." },
        itIT = { OPT_MAPS = "Mappe",
            OPT_HIDE_MAP_BOSS_BUTTON = "Nascondi il pulsante «Icone dei boss»", OPT_HIDE_MAP_BOSS_BUTTON_TIP = "Nasconde il riquadro «Icone dei boss» (- e +) in basso a sinistra sulle mappe delle spedizioni. Le icone dei boss mantengono la dimensione scelta.",
            OPT_HIDE_MAP_QUESTS_BUTTON = "Nascondi il pulsante «Nascondi missioni»", OPT_HIDE_MAP_QUESTS_BUTTON_TIP = "Nasconde il riquadro «Nascondi missioni» sulle mappe delle spedizioni. Le missioni restano mostrate o nascoste come le hai lasciate." },
        ptBR = { OPT_MAPS = "Mapas",
            OPT_HIDE_MAP_BOSS_BUTTON = "Ocultar o botão “Ícones de chefes”", OPT_HIDE_MAP_BOSS_BUTTON_TIP = "Oculta a caixa “Ícones de chefes” (- e +) no canto inferior esquerdo dos mapas de masmorra. Os ícones dos chefes mantêm o tamanho escolhido.",
            OPT_HIDE_MAP_QUESTS_BUTTON = "Ocultar o botão “Ocultar missões”", OPT_HIDE_MAP_QUESTS_BUTTON_TIP = "Oculta a caixa “Ocultar missões” nos mapas de masmorra. As missões continuam mostradas ou ocultas como você deixou." },
        ruRU = { OPT_MAPS = "Карты",
            OPT_HIDE_MAP_BOSS_BUTTON = "Скрыть кнопку «Значки боссов»", OPT_HIDE_MAP_BOSS_BUTTON_TIP = "Скрывает поле «Значки боссов» (- и +) в левом нижнем углу карт подземелий. Значки боссов сохраняют выбранный размер.",
            OPT_HIDE_MAP_QUESTS_BUTTON = "Скрыть кнопку «Скрыть задания»", OPT_HIDE_MAP_QUESTS_BUTTON_TIP = "Скрывает поле «Скрыть задания» на картах подземелий. Задания остаются показанными или скрытыми, как вы их оставили." },
        koKR = { OPT_MAPS = "지도",
            OPT_HIDE_MAP_BOSS_BUTTON = "'우두머리 아이콘' 버튼 숨기기", OPT_HIDE_MAP_BOSS_BUTTON_TIP = "던전 지도 왼쪽 아래의 '우두머리 아이콘' 상자(- 및 +)를 숨깁니다. 우두머리 아이콘은 설정한 크기를 유지합니다.",
            OPT_HIDE_MAP_QUESTS_BUTTON = "'퀘스트 숨기기' 버튼 숨기기", OPT_HIDE_MAP_QUESTS_BUTTON_TIP = "던전 지도의 '퀘스트 숨기기' 상자를 숨깁니다. 퀘스트는 마지막으로 둔 대로 표시되거나 숨겨집니다." },
        zhCN = { OPT_MAPS = "地图",
            OPT_HIDE_MAP_BOSS_BUTTON = "隐藏“首领图标”按钮", OPT_HIDE_MAP_BOSS_BUTTON_TIP = "隐藏地下城地图左下角的“首领图标”框（- 和 +）。首领图标保持你设置的大小。",
            OPT_HIDE_MAP_QUESTS_BUTTON = "隐藏“隐藏任务”按钮", OPT_HIDE_MAP_QUESTS_BUTTON_TIP = "隐藏地下城地图上的“隐藏任务”框。任务保持你上次设置的显示或隐藏状态。" },
        zhTW = { OPT_MAPS = "地圖",
            OPT_HIDE_MAP_BOSS_BUTTON = "隱藏「首領圖示」按鈕", OPT_HIDE_MAP_BOSS_BUTTON_TIP = "隱藏地城地圖左下角的「首領圖示」框（- 和 +）。首領圖示保持你設定的大小。",
            OPT_HIDE_MAP_QUESTS_BUTTON = "隱藏「隱藏任務」按鈕", OPT_HIDE_MAP_QUESTS_BUTTON_TIP = "隱藏地城地圖上的「隱藏任務」框。任務保持你上次設定的顯示或隱藏狀態。" },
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


do
    local strings = {
        enUS = { OPT_LIVE_POSITION_OFF = "Disable Live Position", OPT_LIVE_POSITION_OFF_TIP = "Your position is no longer shown on the dungeon maps." },
        deDE = { OPT_LIVE_POSITION_OFF = "Live-Position deaktivieren", OPT_LIVE_POSITION_OFF_TIP = "Deine Position wird auf den Dungeonkarten nicht mehr angezeigt." },
        frFR = { OPT_LIVE_POSITION_OFF = "Désactiver la position en direct", OPT_LIVE_POSITION_OFF_TIP = "Votre position n'est plus affichée sur les cartes de donjon." },
        esES = { OPT_LIVE_POSITION_OFF = "Desactivar la posición en directo", OPT_LIVE_POSITION_OFF_TIP = "Tu posición ya no se muestra en los mapas de mazmorra." },
        itIT = { OPT_LIVE_POSITION_OFF = "Disattiva la posizione in tempo reale", OPT_LIVE_POSITION_OFF_TIP = "La tua posizione non viene più mostrata sulle mappe delle spedizioni." },
        ptBR = { OPT_LIVE_POSITION_OFF = "Desativar a posição ao vivo", OPT_LIVE_POSITION_OFF_TIP = "Sua posição não é mais mostrada nos mapas de masmorra." },
        ruRU = { OPT_LIVE_POSITION_OFF = "Отключить позицию в реальном времени", OPT_LIVE_POSITION_OFF_TIP = "Ваше положение больше не отображается на картах подземелий." },
        koKR = { OPT_LIVE_POSITION_OFF = "실시간 위치 끄기", OPT_LIVE_POSITION_OFF_TIP = "던전 지도에 내 위치가 더 이상 표시되지 않습니다." },
        zhCN = { OPT_LIVE_POSITION_OFF = "禁用实时位置", OPT_LIVE_POSITION_OFF_TIP = "地下城地图上不再显示你的位置。" },
        zhTW = { OPT_LIVE_POSITION_OFF = "停用即時位置", OPT_LIVE_POSITION_OFF_TIP = "地城地圖上不再顯示你的位置。" },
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


do
    local strings = {
        enUS = { OPT_SEARCH = "Search options", OPT_SEARCH_RESULTS = "Search results", OPT_SEARCH_NONE = "No options found." },
        deDE = { OPT_SEARCH = "Optionen durchsuchen", OPT_SEARCH_RESULTS = "Suchergebnisse", OPT_SEARCH_NONE = "Keine Optionen gefunden." },
        frFR = { OPT_SEARCH = "Rechercher une option", OPT_SEARCH_RESULTS = "Résultats de la recherche", OPT_SEARCH_NONE = "Aucune option trouvée." },
        esES = { OPT_SEARCH = "Buscar opciones", OPT_SEARCH_RESULTS = "Resultados de la búsqueda", OPT_SEARCH_NONE = "No se encontraron opciones." },
        itIT = { OPT_SEARCH = "Cerca opzioni", OPT_SEARCH_RESULTS = "Risultati della ricerca", OPT_SEARCH_NONE = "Nessuna opzione trovata." },
        ptBR = { OPT_SEARCH = "Buscar opções", OPT_SEARCH_RESULTS = "Resultados da busca", OPT_SEARCH_NONE = "Nenhuma opção encontrada." },
        ruRU = { OPT_SEARCH = "Поиск настроек", OPT_SEARCH_RESULTS = "Результаты поиска", OPT_SEARCH_NONE = "Настройки не найдены." },
        koKR = { OPT_SEARCH = "옵션 검색", OPT_SEARCH_RESULTS = "검색 결과", OPT_SEARCH_NONE = "옵션을 찾을 수 없습니다." },
        zhCN = { OPT_SEARCH = "搜索选项", OPT_SEARCH_RESULTS = "搜索结果", OPT_SEARCH_NONE = "未找到选项。" },
        zhTW = { OPT_SEARCH = "搜尋選項", OPT_SEARCH_RESULTS = "搜尋結果", OPT_SEARCH_NONE = "找不到選項。" },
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
