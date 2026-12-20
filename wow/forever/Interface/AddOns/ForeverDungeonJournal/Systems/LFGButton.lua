


local FDJ = _G.ForeverDungeonJournal_NS
if not FDJ then return end

local EYE = "Interface\\LFGFrame\\LFG-Eye"

local TIP = {
    enUS = "Find a group for %s", deDE = "Gruppe suchen für %s",
    frFR = "Trouver un groupe pour %s", esES = "Buscar grupo para %s",
    itIT = "Cerca un gruppo per %s", ptBR = "Procurar grupo para %s",
    ruRU = "Найти группу: %s", koKR = "%s 파티 찾기",
    zhCN = "为%s寻找队伍", zhTW = "為%s尋找隊伍",
}
local TITLE = {
    enUS = "Looking For Group", deDE = "Gruppensuche", frFR = "Recherche de groupe",
    esES = "Buscar grupo", itIT = "Ricerca gruppo", ptBR = "Procurar grupo",
    ruRU = "Поиск группы", koKR = "파티 찾기", zhCN = "寻找队伍", zhTW = "尋找隊伍",
}
local function Lang() return FDJ.GetLanguage and FDJ.GetLanguage() or "enUS" end




local function IsLFGShown()
    local f = _G.LFGParentFrame
    return f and f.IsVisible and f:IsVisible() or false
end

local function OpenLFG()
    if IsLFGShown() then return true end
    local tries = {}
    if GroupFinderVanillaStyle_LoadUI then tries[#tries + 1] = function() GroupFinderVanillaStyle_LoadUI() end end
    if LFGVanilla_ToggleFrame then tries[#tries + 1] = function() LFGVanilla_ToggleFrame() end end
    if ToggleGroupFinderFrame then tries[#tries + 1] = function() ToggleGroupFinderFrame() end end
    if ToggleLFGParentFrame then tries[#tries + 1] = function() ToggleLFGParentFrame() end end
    if LFGParentFrame then tries[#tries + 1] = function() ShowUIPanel(LFGParentFrame) end end
    if LFGParentFrame then tries[#tries + 1] = function() LFGParentFrame:Show() end end
    for _, try in ipairs(tries) do
        local ok, err = pcall(try)
        if not ok then FDJ.lfgLastError = tostring(err) end

        if IsLFGShown() then return true end
    end
    return IsLFGShown()
end




local ACTIVITY_IDS = {
    ["Ragefire Chasm"] = 798, ["Wailing Caverns"] = 796, ["The Deadmines"] = 799,
    ["Shadowfang Keep"] = 800, ["Blackfathom Deeps"] = 801, ["Gnomeregan"] = 803,
    ["Razorfen Kraul"] = 804, ["Scarlet Monastery: Graveyard"] = 805,
    ["Scarlet Monastery: Library"] = 829, ["Scarlet Monastery: Armory"] = 827,
    ["Scarlet Monastery: Cathedral"] = 828, ["Razorfen Downs"] = 806,
    ["Hall of Thanes"] = 1984, ["City of Dalaran"] = 1983, ["Ruins of Lordaeron"] = 1982,
    ["Excavation Site: Wetlands"] = 1981,
}

local function Norm(s)
    if type(s) ~= "string" then return "" end
    return (s:lower():gsub("^the ", ""):gsub("[^%w]", ""))
end

local function FindActivity(dungeonName)
    local id = ACTIVITY_IDS[dungeonName]
    local info
    if C_LFGList and C_LFGList.GetActivityInfoTable then
        if id then
            local ok, i = pcall(C_LFGList.GetActivityInfoTable, id)
            if ok and type(i) == "table" then return id, i end
        end
        local ok, ids = pcall(C_LFGList.GetAvailableActivities)
        if ok and type(ids) == "table" then
            local wanted = Norm(dungeonName)
            for _, aid in ipairs(ids) do
                local ok2, i = pcall(C_LFGList.GetActivityInfoTable, aid)
                if ok2 and type(i) == "table" and (Norm(i.fullName) == wanted or Norm(i.shortName) == wanted) then
                    return aid, i
                end
            end


            local stem = wanted:gsub("s$", "")
            if #stem >= 5 then
                for _, aid in ipairs(ids) do
                    local ok2, i = pcall(C_LFGList.GetActivityInfoTable, aid)
                    if ok2 and type(i) == "table" then
                        for _, n in ipairs({ Norm(i.fullName), Norm(i.shortName) }) do
                            local ns = n:gsub("s$", "")
                            if ns ~= "" and (ns:find(stem, 1, true) or stem:find(ns, 1, true)) then return aid, i end
                        end
                    end
                end
            end
        end
    end
    return id, info
end




local function SelectActivity(activityID)
    local browse = _G.LFGBrowseFrame
    if not browse or not activityID or not browse.ShowSearchForActivities then return false end
    local ok, err = pcall(browse.ShowSearchForActivities, browse, { activityID })
    if not ok then FDJ.lfgLastError = tostring(err) end
    return ok
end

local function OpenFor(dungeonName)
    FDJ.lfgLastError = nil
    local opened = OpenLFG()
    if ForeverDungeonJournalDB then
        ForeverDungeonJournalDB.lfgClick = { shown = opened, err = FDJ.lfgLastError }
    end
    if not opened then
        FDJ.ChatLine("|cffffd200Dungeon Journal:|r couldn't open the Looking For Group window"
            .. (FDJ.lfgLastError and (" (" .. FDJ.lfgLastError .. ")") or "") .. ".")
        return
    end


    local journal = _G.ForeverDungeonJournalFrame
    if journal and journal:IsShown() then journal:Hide() end


    do return end
    local id = FindActivity(dungeonName)
    if not id then return end
    local ok = SelectActivity(id)
    if ForeverDungeonJournalDB and ForeverDungeonJournalDB.lfgClick then
        ForeverDungeonJournalDB.lfgClick.selected = ok
        ForeverDungeonJournalDB.lfgClick.activity = id
        ForeverDungeonJournalDB.lfgClick.err = FDJ.lfgLastError
    end
end







local function SetLabel(dropdown, text)
    if not dropdown or not text then return end
    local fs = dropdown.Text
    if not (fs and fs.SetText) and dropdown.GetRegions then
        for _, region in ipairs({ dropdown:GetRegions() }) do
            if region.GetObjectType and region:GetObjectType() == "FontString" then fs = region; break end
        end
    end
    if fs and fs.SetText then fs:SetText(text) end
end

function FDJ.SearchDungeonDirect(dungeonName)
    local log = { mode = "direct", dungeon = dungeonName }
    if ForeverDungeonJournalDB then ForeverDungeonJournalDB.lfgClick = log end
    local id, info = FindActivity(dungeonName)
    log.activity = id
    if not id or not (C_LFGList and C_LFGList.Search) then return end
    local categoryID = (info and info.categoryID) or 2
    local ok, err = pcall(C_LFGList.Search, categoryID, 0, 0, nil, false, nil, { id })
    log.ok = ok
    log.err = not ok and tostring(err) or nil
    if not ok then return end
    pcall(function()
        local browse = LFGBrowseFrame
        SetLabel(browse.ActivityDropdown, (info and (info.fullName or info.shortName)) or dungeonName)
        local okCat, catInfo = pcall(C_LFGList.GetLfgCategoryInfo, categoryID)
        if okCat and type(catInfo) == "table" and catInfo.name then SetLabel(browse.CategoryDropdown, catInfo.name) end
    end)
end





local HINT = {
    enUS = "Switch to Group Browser", deDE = "Zum Gruppenbrowser wechseln",
    frFR = "Passer au navigateur de groupes", esES = "Cambiar al buscador de grupos",
    itIT = "Passa al browser dei gruppi", ptBR = "Mudar para o navegador de grupos",
    ruRU = "Перейти к обзору групп", koKR = "파티 찾아보기로 전환",
    zhCN = "切换到队伍浏览器", zhTW = "切換到隊伍瀏覽器",
}
function FDJ.ShowBrowseHint()
    local tab = LFGParentFrame and LFGParentFrame.BrowsingTab
    if not tab or not IsLFGShown() then return end
    if LFGBrowseFrame and LFGBrowseFrame:IsVisible() then return end
    local h = FDJ.browseHint
    if not h then
        h = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        FDJ.browseHint = h
        h:SetFrameStrata("FULLSCREEN_DIALOG")
        h:SetSize(240, 32)
        h:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        h:SetBackdropColor(0, 0, 0, 0.92)
        h:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
        h.arrow = h:CreateTexture(nil, "OVERLAY")
        h.arrow:SetTexture("Interface\\AddOns\\ForeverDungeonJournal\\Media\\QuestPrevArrow")
        h.arrow:SetVertexColor(1, 0.12, 0.08)
        h.arrow:SetSize(24, 24)
        h.arrow:SetPoint("LEFT", 6, 0)
        h.text = h:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontHighlightLarge")
        h.text:SetPoint("LEFT", h.arrow, "RIGHT", 6, 0)
        h.text:SetTextColor(1, 1, 1)
        h.text:SetShadowColor(0, 0, 0, 1)
        h.text:SetShadowOffset(1, -1)
        h:SetScript("OnUpdate", function(self, elapsed)
            self.t = (self.t or 0) + elapsed

            self:SetAlpha(0.55 + 0.45 * math.sin(self.t * 4))
            self.arrow:SetPoint("LEFT", 6 - 3 * math.abs(math.sin(self.t * 4)), 0)
            if (LFGBrowseFrame and LFGBrowseFrame:IsVisible()) or not IsLFGShown() then self:Hide() end
        end)
    end
    local lang = FDJ.GetLanguage and FDJ.GetLanguage() or "enUS"
    h.text:SetText(HINT[lang] or HINT.enUS)
    h:SetWidth((h.text:GetStringWidth() or 180) + 50)
    h:ClearAllPoints()
    h:SetPoint("LEFT", tab, "RIGHT", 6, 0)
    h.t = 0
    h:Show()
end








function FDJ.CreateLFGOverlay(eye)
    local micro = _G.LFDMicroButton or _G.LFGMicroButton
    if not micro or eye.fdjOverlay then return end
    local o = CreateFrame("Button", "ForeverDungeonJournalLFGOverlay", UIParent, "SecureActionButtonTemplate")
    eye.fdjOverlay = o
    o:SetFrameStrata("FULLSCREEN")
    o:RegisterForClicks("AnyUp", "AnyDown")








    local proxy = CreateFrame("Button", "ForeverDungeonJournalLFGBrowseTab", UIParent, "SecureActionButtonTemplate")
    proxy:SetAttribute("type", "click")
    proxy:RegisterForClicks("AnyUp", "AnyDown")
    local function PointProxy()
        if InCombatLockdown and InCombatLockdown() then return end
        local tab = LFGParentFrame and LFGParentFrame.BrowsingTab
        if tab and proxy:GetAttribute("clickbutton") ~= tab then proxy:SetAttribute("clickbutton", tab) end
    end
    PointProxy()
    local loader = CreateFrame("Frame")
    loader:RegisterEvent("ADDON_LOADED")
    loader:RegisterEvent("PLAYER_ENTERING_WORLD")
    loader:SetScript("OnEvent", function() PointProxy() end)
    o.fdjPointProxy = PointProxy



    local macro = "/click " .. micro:GetName()
    o:SetAttribute("type", "macro")
    o:SetAttribute("macrotext", macro)

    o:SetAttribute("type2", "fdjmenu")
    o:Hide()
    o:SetScript("OnEnter", function() local f = eye:GetScript("OnEnter"); if f then f(eye) end; eye:LockHighlight() end)
    o:SetScript("OnLeave", function() GameTooltip:Hide(); eye:UnlockHighlight() end)
    o:SetScript("PreClick", function(_, button)
        PointProxy()


        if button ~= "RightButton" and not (InCombatLockdown and InCombatLockdown()) then
            o:SetAttribute("type", IsLFGShown() and "fdjnone" or "macro")
        end
    end)
    o:SetScript("PostClick", function(_, button, down)
        PointProxy()
        if button == "RightButton" then
            if not down then FDJ.ShowLFGMenu(eye) end
            return
        end

        local now = GetTime and GetTime() or 0
        if o.fdjLast and now - o.fdjLast < 0.5 then return end
        o.fdjLast = now
        if IsLFGShown() and eye.fdjDungeon then
            FDJ.SearchDungeonDirect(eye.fdjDungeon)
            if C_Timer and C_Timer.After then C_Timer.After(0.15, FDJ.ShowBrowseHint) end
        end
        if ForeverDungeonJournalDB and ForeverDungeonJournalDB.lfgClick then
            local log = ForeverDungeonJournalDB.lfgClick
            log.proxyTarget = proxy:GetAttribute("clickbutton") and true or false
            log.shownAtClick = IsLFGShown()
            if C_Timer and C_Timer.After then
                C_Timer.After(1, function()
                    log.browseVisibleLater = LFGBrowseFrame and LFGBrowseFrame:IsVisible() or false
                    log.listingVisibleLater = LFGListingFrame and LFGListingFrame:IsVisible() or false
                    log.tabLater = LFGParentFrame and LFGParentFrame.selectedTab
                end)
            end
        end


        if IsLFGShown() and not (InCombatLockdown and InCombatLockdown()) then
            pcall(function()
                local journal = _G.ForeverDungeonJournalFrame
                LFGParentFrame:SetFrameStrata(journal and journal:GetFrameStrata() or "DIALOG")
                if journal then LFGParentFrame:SetFrameLevel(journal:GetFrameLevel() + 50) end
            end)
        end
    end)

    local function Place()
        if InCombatLockdown and InCombatLockdown() then return end
        if not eye:IsVisible() then
            if o:IsShown() then o:Hide() end
            return
        end
        local l, btm, w, h = eye:GetLeft(), eye:GetBottom(), eye:GetWidth(), eye:GetHeight()
        if not l then return end
        local scale = eye:GetEffectiveScale() / UIParent:GetEffectiveScale()
        o:ClearAllPoints()
        o:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l * scale, btm * scale)
        o:SetSize(w * scale, h * scale)
        if not o:IsShown() then o:Show() end
    end
    eye:HookScript("OnUpdate", Place)
    eye:HookScript("OnHide", function()
        if not (InCombatLockdown and InCombatLockdown()) then o:Hide() end
    end)
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_REGEN_DISABLED")
    ev:SetScript("OnEvent", function() o:Hide() end)
end


local function PortraitSource()
    local candidates = {
        LFGBrowseFrame and LFGBrowseFrame.PortraitContainer and LFGBrowseFrame.PortraitContainer.portrait,
        LFGParentFrame and LFGParentFrame.PortraitContainer and LFGParentFrame.PortraitContainer.portrait,
        LFGListingFrame and LFGListingFrame.PortraitContainer and LFGListingFrame.PortraitContainer.portrait,
        _G.LFGParentFramePortraitTexture,
    }
    for _, tex in pairs(candidates) do
        if tex and tex.GetTexture then
            local atlas = tex.GetAtlas and tex:GetAtlas()
            local file = tex:GetTexture()
            if (atlas and atlas ~= "") or file then return tex, atlas, file end
        end
    end
    return nil
end

local RING = "Interface\\Common\\GoldRing"
function FDJ.ApplyLFGPortrait(b)
    if not b or b.fdjPortraitDone then return end
    pcall(function()
        local src, atlas, file = PortraitSource()
        if not src then return end
        if ForeverDungeonJournalDB then
            ForeverDungeonJournalDB.lfgPortrait = { atlas = atlas, file = file and tostring(file), coords = { src:GetTexCoord() } }
        end
        b.icon:ClearAllPoints()
        b.icon:SetPoint("CENTER")
        b.icon:SetSize(30, 30)
        if atlas and atlas ~= "" then
            b.icon:SetAtlas(atlas)
        else
            b.icon:SetTexture(file)
            b.icon:SetTexCoord(src:GetTexCoord())
        end

        if not b.fdjMask and b.CreateMaskTexture then
            local mask = b:CreateMaskTexture()
            mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            mask:SetAllPoints(b.icon)
            b.icon:AddMaskTexture(mask)
            b.fdjMask = mask
        end
        local hasRing = true
        if GetFileIDFromPath then
            local ok, id = pcall(GetFileIDFromPath, RING)
            hasRing = ok and id ~= nil
        end
        if hasRing and not b.fdjRing then
            local ring = b:CreateTexture(nil, "OVERLAY")
            ring:SetTexture(RING)
            ring:SetPoint("CENTER")
            ring:SetSize(37, 37)
            b.fdjRing = ring
        end
        b.fdjPortraitDone = true
    end)
end


local DISABLE = {
    enUS = "Disable", deDE = "Deaktivieren", frFR = "Désactiver", esES = "Desactivar",
    itIT = "Disattiva", ptBR = "Desativar", ruRU = "Отключить", koKR = "비활성화",
    zhCN = "禁用", zhTW = "停用",
}
local SHOW_PANEL = {
    enUS = "Show LFG Panel", deDE = "LFG-Button anzeigen", frFR = "Afficher le bouton RdG",
    esES = "Mostrar botón de BdG", itIT = "Mostra pulsante Cerca gruppo", ptBR = "Mostrar botão de PdG",
    ruRU = "Показать кнопку поиска группы", koKR = "파티 찾기 버튼 표시", zhCN = "显示寻找队伍按钮", zhTW = "顯示尋找隊伍按鈕",
}
local HIDE_PANEL = {
    enUS = "Hide LFG Panel", deDE = "LFG-Button ausblenden", frFR = "Masquer le bouton RdG",
    esES = "Ocultar botón de BdG", itIT = "Nascondi pulsante Cerca gruppo", ptBR = "Ocultar botão de PdG",
    ruRU = "Скрыть кнопку поиска группы", koKR = "파티 찾기 버튼 숨기기", zhCN = "隐藏寻找队伍按钮", zhTW = "隱藏尋找隊伍按鈕",
}
local PANEL_TIP = {
    enUS = "The eye button next to Show Location on dungeon pages, which opens Looking For Group on that dungeon.",
    deDE = "Der Augen-Button neben „Ort anzeigen“ auf Dungeonseiten, der die Gruppensuche für diesen Dungeon öffnet.",
}

function FDJ.IsLFGButtonHidden()
    return ForeverDungeonJournalDB and ForeverDungeonJournalDB.hideLFGButton == true or false
end

function FDJ.SetLFGButtonHidden(hidden)
    ForeverDungeonJournalDB = ForeverDungeonJournalDB or {}
    ForeverDungeonJournalDB.hideLFGButton = hidden and true or nil
    local frame = _G.ForeverDungeonJournalFrame
    local b = frame and frame.lfgButton
    if b then
        if hidden then b:Hide() elseif b.fdjDungeon then b:Show() end

        if frame.dungeonRouteButton then
            frame.dungeonRouteButton:ClearAllPoints()
            frame.dungeonRouteButton:SetPoint("LEFT", hidden and frame.dungeonLocationButton or b, "RIGHT", 3, 0)
        end
    end
    if FDJ.lfgMenu then FDJ.lfgMenu:Hide() end

    local settings = _G.ForeverDungeonJournalSettings
    if settings and settings:IsShown() then
        local onShow = settings:GetScript("OnShow")
        if onShow then pcall(onShow, settings) end
    end
end

function FDJ.LFGToggleLabel()
    local lang = Lang()
    local t = FDJ.IsLFGButtonHidden() and SHOW_PANEL or HIDE_PANEL
    return t[lang] or t.enUS
end

function FDJ.LFGToggleTip()
    return PANEL_TIP[Lang()] or PANEL_TIP.enUS
end






local LIST_ME = {
    enUS = "List me for this dungeon", deDE = "Mich für diesen Dungeon eintragen",
    frFR = "M'inscrire pour ce donjon", esES = "Apuntarme para esta mazmorra",
    itIT = "Iscrivimi per questa spedizione", ptBR = "Me listar para esta masmorra",
    ruRU = "Записаться в это подземелье", koKR = "이 던전에 등록하기",
    zhCN = "为此地下城登记", zhTW = "為此地城登記",
}
local MSG = {
    listed = "listed for %s.",
    updated = "listing changed to %s.",
    noRoles = "pick your role(s) in the Looking For Group window once, then try again.",
    noActivity = "this dungeon isn't in the Looking For Group list.",
    blocked = "the game doesn't allow addons to list you. Use the Looking For Group window instead.",
    failed = "couldn't list you (%s).",
}
local function Say(text) FDJ.ChatLine("|cffffd200Dungeon Journal:|r " .. text) end

local pendingList
local listWatch = CreateFrame("Frame")
listWatch:RegisterEvent("LFG_LIST_ACTIVE_ENTRY_UPDATE")
listWatch:RegisterEvent("ADDON_ACTION_BLOCKED")
listWatch:RegisterEvent("ADDON_ACTION_FORBIDDEN")
listWatch:SetScript("OnEvent", function(_, event, addon)
    if not pendingList then return end
    if event == "LFG_LIST_ACTIVE_ENTRY_UPDATE" then
        Say(string.format(pendingList.update and MSG.updated or MSG.listed, pendingList.name))
        pendingList = nil
    elseif addon == "ForeverDungeonJournal" then
        Say(MSG.blocked)
        pendingList = nil
    end
end)

function FDJ.ListForDungeon(dungeonName)
    if not dungeonName then return end
    local id = FindActivity(dungeonName)
    if not id then Say(MSG.noActivity) return end
    if C_LFGListRoles and C_LFGListRoles.GetRoles then
        local ok, roles = pcall(C_LFGListRoles.GetRoles)
        if ok and type(roles) == "table" and not (roles.tank or roles.healer or roles.dps) then
            Say(MSG.noRoles)
            return
        end
    end
    if not (C_LFGList and C_LFGList.CreateListing) then Say(MSG.blocked) return end
    local name = (FDJ.LocalizeDungeonName and FDJ.LocalizeDungeonName(dungeonName)) or dungeonName
    local update = C_LFGList.HasActiveEntryInfo and C_LFGList.HasActiveEntryInfo() or false
    pendingList = { name = name, update = update }
    local ok, err = pcall(function()
        if update then
            C_LFGList.UpdateListing({ activityIDs = { id }, newPlayerFriendly = false })
        else
            C_LFGList.CreateListing({ activityIDs = { id }, newPlayerFriendly = false })
        end
    end)
    if ForeverDungeonJournalDB then
        ForeverDungeonJournalDB.lfgList = { dungeon = dungeonName, activity = id, ok = ok, err = not ok and tostring(err) or nil, update = update }
    end
    if not ok then
        pendingList = nil
        Say(string.format(MSG.failed, tostring(err)))
    end
end


function FDJ.ShowLFGMenu(anchor)
    local m = FDJ.lfgMenu
    if not m then
        m = CreateFrame("Frame", "ForeverDungeonJournalLFGMenu", UIParent, "BackdropTemplate")
        FDJ.lfgMenu = m
        m:SetFrameStrata("FULLSCREEN_DIALOG")
        m:EnableMouse(true)
        m:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        m:SetBackdropColor(0.055, 0.05, 0.043, 0.98)
        m:SetBackdropBorderColor(0.57, 0.43, 0.20, 1)
        local function Item(index, onClick)
            local item = CreateFrame("Button", nil, m)
            item:SetPoint("TOPLEFT", 5, -5 - (index - 1) * 20)
            item:SetPoint("RIGHT", -5, 0)
            item:SetHeight(20)
            item:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
            item.text = item:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontHighlight")
            item.text:SetPoint("LEFT", 6, 0)
            item:SetScript("OnClick", function()
                m:Hide()
                onClick()
            end)
            return item
        end




        m.disable = Item(1, function()
            if FDJ.OpenSettingsAt then FDJ.OpenSettingsAt("OPT_HIDE_LFG") else FDJ.SetLFGButtonHidden(true) end
        end)

        m:SetScript("OnUpdate", function(self, elapsed)
            if self:IsMouseOver() or (self.fdjAnchor and self.fdjAnchor:IsMouseOver()) then
                self.fdjAway = 0
            else
                self.fdjAway = (self.fdjAway or 0) + elapsed
                if self.fdjAway > 0.6 then self:Hide() end
            end
        end)
    end
    local lang = Lang()
    m.disable.text:SetText(DISABLE[lang] or DISABLE.enUS)
    m:SetSize(math.max(110, (m.disable.text:GetStringWidth() or 0) + 24), 30)
    m.fdjAnchor = anchor
    m.fdjAway = 0
    m:ClearAllPoints()
    m:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 4, -2)
    m:Show()
    if GameTooltip then GameTooltip:Hide() end
end


function FDJ.CreateLFGButton(frame, header, anchor)
    local b = CreateFrame("Button", nil, header)
    frame.lfgButton = b
    b:SetSize(38, 38)
    b:SetPoint("LEFT", anchor, "RIGHT", 2, 0)
    b:SetFrameLevel(header:GetFrameLevel() + 4)

    b.glow = b:CreateTexture(nil, "BACKGROUND")
    b.glow:SetTexture("Interface\\AddOns\\ForeverDungeonJournal\\Media\\TickGlow")
    b.glow:SetBlendMode("ADD")
    b.glow:SetVertexColor(1, 0.82, 0.35)
    b.glow:SetAlpha(0.75)
    b.glow:SetSize(52, 52)
    b.glow:SetPoint("CENTER")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    local hasEye = true
    if GetFileIDFromPath then
        local ok, id = pcall(GetFileIDFromPath, EYE)
        hasEye = ok and id ~= nil
    end
    if hasEye then
        b.icon:SetTexture(EYE)
        b.icon:SetTexCoord(0, 0.125, 0, 0.25)
    else
        b.icon:SetTexture("Interface\\Icons\\INV_Misc_Eye_01")
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    local hl = b:GetHighlightTexture()
    if hl then hl:ClearAllPoints(); hl:SetPoint("TOPLEFT", 5, -5); hl:SetPoint("BOTTOMRIGHT", -5, 5) end


    pcall(function()
        local micro = _G.LFDMicroButton or _G.LFGMicroButton
        local nt = micro and micro.GetNormalTexture and micro:GetNormalTexture()
        if not nt then return end
        local atlas = nt.GetAtlas and nt:GetAtlas()


        local mw, mh = nt:GetSize()
        local w = 42
        local h = (mw and mw > 0 and mh and mh > 0) and (w * mh / mw) or w
        b.icon:ClearAllPoints()
        b.icon:SetPoint("CENTER", b, "CENTER", 0, 0)
        b.icon:SetSize(w, h)
        if atlas and atlas ~= "" then
            b.icon:SetTexCoord(0, 1, 0, 1)
            b.icon:SetAtlas(atlas)
        elseif nt:GetTexture() then
            b.icon:SetTexture(nt:GetTexture())
            b.icon:SetTexCoord(nt:GetTexCoord())
        end
    end)




    FDJ.ApplyLFGPortrait(b)
    b:HookScript("OnShow", function(self) FDJ.ApplyLFGPortrait(self) end)
    if LFGParentFrame and LFGParentFrame.HookScript then
        LFGParentFrame:HookScript("OnShow", function() FDJ.ApplyLFGPortrait(b) end)
    end

    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local lang = Lang()
        GameTooltip:SetText(TITLE[lang] or TITLE.enUS, 1, 0.82, 0)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(self, button)
        if button == "RightButton" then FDJ.ShowLFGMenu(self) return end


        if self.fdjOverlay then
            if UIErrorsFrame then UIErrorsFrame:AddMessage(ERR_NOT_IN_COMBAT or "Can't do that while in combat", 1, 0.1, 0.1) end
            return
        end
        if self.fdjDungeon then OpenFor(self.fdjDungeon) end
    end)
    FDJ.CreateLFGOverlay(b)
    return b
end

function FDJ.UpdateLFGButton(frame, dungeonName, dungeon)
    local b = frame and frame.lfgButton
    if not b then return end
    local valid = dungeon and not dungeon.recipeSearch and not dungeon.fdjItemCount and not dungeon.previewOnly
        and not dungeon.questChainPage
    b.fdjDungeon = valid and dungeonName or nil
    local show = valid and not FDJ.IsLFGButtonHidden()
    b:SetShown(show and true or false)






    local under = show and dungeonName == "Scarlet Monastery: Armory"
        and FDJ.GetLanguage and FDJ.GetLanguage() == "deDE" and frame.dungeonLocationButton and true or false
    if frame.dungeonLocationButton then
        b:ClearAllPoints()
        if under then
            b:SetPoint("TOP", frame.dungeonLocationButton, "BOTTOM", 0, 12)
        else
            b:SetPoint("LEFT", frame.dungeonLocationButton, "RIGHT", 2, 0)
        end
    end
    if frame.dungeonRouteButton then
        frame.dungeonRouteButton:ClearAllPoints()
        frame.dungeonRouteButton:SetPoint("LEFT", (show and not under) and b or frame.dungeonLocationButton, "RIGHT", 3, 0)
    end
end




local function Describe(obj, depth)
    local out = {}
    if type(obj) ~= "table" then return out end
    for k, v in pairs(obj) do
        if type(k) == "string" and k ~= "__index" then
            local t = type(v)
            local line = k .. "=" .. t
            if t == "table" and depth > 0 then
                local sub = {}
                for k2, v2 in pairs(v) do
                    if type(k2) == "string" then sub[#sub + 1] = k2 .. ":" .. type(v2) end
                    if #sub > 60 then break end
                end
                table.sort(sub)
                line = line .. " {" .. table.concat(sub, " ") .. "}"
            elseif t == "string" or t == "number" or t == "boolean" then
                line = line .. " " .. tostring(v)
            end
            out[#out + 1] = line
        end
    end
    table.sort(out)
    return out
end

local function FrameInfo(f)
    if type(f) ~= "table" or not f.GetObjectType then return nil end
    local info = {}
    pcall(function()
        info.type = f:GetObjectType()
        info.shown = f:IsShown()
        info.strata = f:GetFrameStrata()
        info.protected = f.IsProtected and f:IsProtected() or false
        info.fields = Describe(f, 1)
        local kids = {}
        for _, child in ipairs({ f:GetChildren() }) do
            local name = child.GetName and child:GetName() or "?"
            kids[#kids + 1] = tostring(name) .. ":" .. child:GetObjectType() .. (child:IsShown() and "" or "(hidden)")
        end
        info.children = kids
        if f.GetAttribute then
            info.layout = {}
            for _, a in ipairs({ "UIPanelLayout-defined", "UIPanelLayout-enabled", "UIPanelLayout-area", "UIPanelLayout-pushable" }) do
                info.layout[a] = tostring(f:GetAttribute(a))
            end
        end
    end)
    return info
end

function FDJ.LFGDebug()
    local dump = { time = date and date() or "" }
    local globals = {}
    for k, v in pairs(_G) do
        if type(k) == "string" and (k:find("LFG") or k:find("MicroButton") or k:find("GroupFinder") or k:find("LookingFor")) then
            globals[#globals + 1] = k .. "=" .. type(v)
        end
    end
    table.sort(globals)
    dump.globals = globals
    dump.parent = FrameInfo(_G.LFGParentFrame)
    dump.browse = FrameInfo(_G.LFGBrowseFrame)
    dump.listing = FrameInfo(_G.LFGListingFrame)
    local api = {}
    if C_LFGList then for k in pairs(C_LFGList) do api[#api + 1] = k end end
    table.sort(api)
    dump.api = api
    local binds = {}
    if GetNumBindings and GetBinding then
        for i = 1, GetNumBindings() do
            local ok, cmd = pcall(GetBinding, i)
            if ok and type(cmd) == "string" and (cmd:find("LFG") or cmd:find("GROUP") or cmd:find("PVE")) then
                binds[#binds + 1] = cmd
            end
        end
    end
    dump.bindings = binds
    local acts = {}
    if C_LFGList and C_LFGList.GetAvailableActivities then
        local ok, ids = pcall(C_LFGList.GetAvailableActivities)
        if ok and type(ids) == "table" then
            for _, id in ipairs(ids) do
                local ok2, info = pcall(C_LFGList.GetActivityInfoTable, id)
                if ok2 and info then acts[#acts + 1] = id .. ":" .. tostring(info.fullName) .. ":cat" .. tostring(info.categoryID) end
            end
        end
    end
    dump.activities = acts
    ForeverDungeonJournalDB = ForeverDungeonJournalDB or {}
    ForeverDungeonJournalDB.lfgDebug = dump
    FDJ.ShowCopyBox(FDJ.SerializeDebug(dump))
end


function FDJ.SerializeDebug(t, indent)
    indent = indent or ""
    local lines = {}
    local keys = {}
    for k in pairs(t) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, k in ipairs(keys) do
        local v = t[k]
        if type(v) == "table" then
            lines[#lines + 1] = indent .. tostring(k) .. ":"
            lines[#lines + 1] = FDJ.SerializeDebug(v, indent .. "  ")
        else
            lines[#lines + 1] = indent .. tostring(k) .. " = " .. tostring(v)
        end
    end
    return table.concat(lines, "\n")
end


function FDJ.ShowCopyBox(text)
    local box = FDJ.copyBox
    if not box then
        box = CreateFrame("Frame", "ForeverDungeonJournalCopyBox", UIParent, "BackdropTemplate")
        FDJ.copyBox = box
        box:SetSize(560, 400)
        box:SetPoint("CENTER")
        box:SetFrameStrata("FULLSCREEN_DIALOG")
        box:EnableMouse(true)
        box:SetMovable(true)
        box:RegisterForDrag("LeftButton")
        box:SetScript("OnDragStart", box.StartMoving)
        box:SetScript("OnDragStop", box.StopMovingOrSizing)
        box:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 14,
            insets = { left = 4, right = 4, top = 4, bottom = 4 },
        })
        box:SetBackdropColor(0.06, 0.05, 0.04, 0.97)
        box:SetBackdropBorderColor(0.62, 0.50, 0.30, 1)
        local title = box:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontNormal")
        title:SetPoint("TOPLEFT", 14, -12)
        title:SetText("Dungeon Journal debug: press Ctrl+C to copy, then paste it to the author")
        local close = CreateFrame("Button", nil, box, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -2, -2)
        local scroll = CreateFrame("ScrollFrame", "ForeverDungeonJournalCopyScroll", box, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 12, -34)
        scroll:SetPoint("BOTTOMRIGHT", -32, 12)
        local edit = CreateFrame("EditBox", nil, scroll)
        edit:SetMultiLine(true)
        edit:SetAutoFocus(true)
        edit:SetFontObject(ChatFontNormal)
        edit:SetWidth(500)
        edit:SetScript("OnEscapePressed", function() box:Hide() end)
        edit:SetScript("OnTextChanged", function(self, user)

            if user then self:SetText(box.fdjText or ""); self:HighlightText() end
        end)
        scroll:SetScrollChild(edit)
        box.edit = edit
        tinsert(UISpecialFrames, "ForeverDungeonJournalCopyBox")
    end
    box.fdjText = text
    box.edit:SetText(text)
    box:Show()
    box.edit:SetFocus()
    box.edit:HighlightText()
end










do
    local strings = {
        enUS = { POST_QUESTS = "Post the quests in chat", POST_QUESTS_TIP = "Links this dungeon's quests in your group's chat.",
            POST_QUESTS_SOLO = "You're not in a group: they show in your own chat window only.",
            OPT_HIDE_POST_QUESTS = "Hide the Post quests in chat button", OPT_HIDE_POST_QUESTS_TIP = "Hides the chat bubble next to Quests on dungeon pages, which links the dungeon's quests in your group's chat." },
        deDE = { POST_QUESTS = "Quests im Chat posten", POST_QUESTS_TIP = "Verlinkt die Quests dieses Dungeons im Chat deiner Gruppe.",
            POST_QUESTS_SOLO = "Du bist in keiner Gruppe: Sie erscheinen nur in deinem eigenen Chatfenster.",
            OPT_HIDE_POST_QUESTS = "Schaltfläche „Quests im Chat posten“ ausblenden", OPT_HIDE_POST_QUESTS_TIP = "Blendet die Sprechblase neben „Quests“ auf Dungeonseiten aus, die die Quests des Dungeons im Chat deiner Gruppe verlinkt." },
        frFR = { POST_QUESTS = "Publier les quêtes dans la discussion", POST_QUESTS_TIP = "Met les liens des quêtes de ce donjon dans la discussion de votre groupe.",
            POST_QUESTS_SOLO = "Vous n'êtes pas en groupe : elles s'affichent seulement dans votre propre fenêtre de discussion.",
            OPT_HIDE_POST_QUESTS = "Masquer le bouton Publier les quêtes", OPT_HIDE_POST_QUESTS_TIP = "Masque la bulle à côté de Quêtes sur les pages des donjons, qui met les liens des quêtes du donjon dans la discussion de votre groupe." },
        esES = { POST_QUESTS = "Publicar las misiones en el chat", POST_QUESTS_TIP = "Enlaza las misiones de esta mazmorra en el chat de tu grupo.",
            POST_QUESTS_SOLO = "No estás en un grupo: solo aparecen en tu propia ventana de chat.",
            OPT_HIDE_POST_QUESTS = "Ocultar el botón Publicar las misiones", OPT_HIDE_POST_QUESTS_TIP = "Oculta el bocadillo junto a Misiones en las páginas de las mazmorras, que enlaza las misiones de la mazmorra en el chat de tu grupo." },
        itIT = { POST_QUESTS = "Pubblica le missioni in chat", POST_QUESTS_TIP = "Collega le missioni di questa spedizione nella chat del tuo gruppo.",
            POST_QUESTS_SOLO = "Non sei in un gruppo: compaiono solo nella tua finestra di chat.",
            OPT_HIDE_POST_QUESTS = "Nascondi il pulsante Pubblica le missioni", OPT_HIDE_POST_QUESTS_TIP = "Nasconde il fumetto accanto a Missioni nelle pagine delle spedizioni, che collega le missioni della spedizione nella chat del tuo gruppo." },
        ptBR = { POST_QUESTS = "Publicar as missões no bate-papo", POST_QUESTS_TIP = "Coloca os links das missões desta masmorra no bate-papo do seu grupo.",
            POST_QUESTS_SOLO = "Você não está em um grupo: elas aparecem só na sua própria janela de bate-papo.",
            OPT_HIDE_POST_QUESTS = "Ocultar o botão Publicar as missões", OPT_HIDE_POST_QUESTS_TIP = "Oculta o balão ao lado de Missões nas páginas das masmorras, que coloca os links das missões da masmorra no bate-papo do seu grupo." },
        ruRU = { POST_QUESTS = "Отправить задания в чат", POST_QUESTS_TIP = "Даёт ссылки на задания этого подземелья в чат вашей группы.",
            POST_QUESTS_SOLO = "Вы не в группе: они появятся только в вашем собственном окне чата.",
            OPT_HIDE_POST_QUESTS = "Скрыть кнопку «Отправить задания в чат»", OPT_HIDE_POST_QUESTS_TIP = "Скрывает облачко рядом с «Заданиями» на страницах подземелий, которое даёт ссылки на задания подземелья в чат вашей группы." },
        koKR = { POST_QUESTS = "퀘스트를 대화창에 올리기", POST_QUESTS_TIP = "이 던전의 퀘스트를 파티 대화창에 링크합니다.",
            POST_QUESTS_SOLO = "파티에 속해 있지 않습니다: 내 대화창에만 표시됩니다.",
            OPT_HIDE_POST_QUESTS = "퀘스트 대화창에 올리기 버튼 숨기기", OPT_HIDE_POST_QUESTS_TIP = "던전 페이지의 퀘스트 옆에 있는 말풍선을 숨깁니다. 이 버튼은 던전의 퀘스트를 파티 대화창에 링크합니다." },
        zhCN = { POST_QUESTS = "将任务发到聊天", POST_QUESTS_TIP = "在队伍聊天中发送这个地下城的任务链接。",
            POST_QUESTS_SOLO = "你不在队伍中：只会显示在你自己的聊天窗口里。",
            OPT_HIDE_POST_QUESTS = "隐藏“将任务发到聊天”按钮", OPT_HIDE_POST_QUESTS_TIP = "隐藏地下城页面上“任务”旁边的对话气泡，它会在队伍聊天中发送地下城的任务链接。" },
        zhTW = { POST_QUESTS = "將任務發到聊天", POST_QUESTS_TIP = "在隊伍聊天中發送這個地城的任務連結。",
            POST_QUESTS_SOLO = "你不在隊伍中：只會顯示在你自己的聊天視窗裡。",
            OPT_HIDE_POST_QUESTS = "隱藏「將任務發到聊天」按鈕", OPT_HIDE_POST_QUESTS_TIP = "隱藏地城頁面上「任務」旁邊的對話氣泡，它會在隊伍聊天中發送地城的任務連結。" },
    }



    local share = {
        enUS = { SHARE_QUESTS = "Share the quests", SHARE_QUESTS_TIP = "Shares this dungeon's quests in your quest log with your group, one by one.", SHARE_QUESTS_SOLO = "You're not in a group.", SHARE_QUESTS_NONE = "None of this dungeon's quests in your quest log can be shared.",
            OPT_HIDE_POST_QUESTS = "Hide the Share the quests button", OPT_HIDE_POST_QUESTS_TIP = "Hides the button next to Quests on dungeon pages, which shares the dungeon's quests in your quest log with your group." },
        deDE = { SHARE_QUESTS = "Quests teilen", SHARE_QUESTS_TIP = "Teilt die Quests dieses Dungeons aus deinem Questlog nacheinander mit deiner Gruppe.", SHARE_QUESTS_SOLO = "Du bist in keiner Gruppe.", SHARE_QUESTS_NONE = "Keine Quest dieses Dungeons in deinem Questlog kann geteilt werden.",
            OPT_HIDE_POST_QUESTS = "Schaltfläche „Quests teilen“ ausblenden", OPT_HIDE_POST_QUESTS_TIP = "Blendet die Schaltfläche neben „Quests“ auf Dungeonseiten aus, die die Quests des Dungeons aus deinem Questlog mit deiner Gruppe teilt." },
        frFR = { SHARE_QUESTS = "Partager les quêtes", SHARE_QUESTS_TIP = "Partage une par une avec votre groupe les quêtes de ce donjon qui sont dans votre journal.", SHARE_QUESTS_SOLO = "Vous n'êtes pas en groupe.", SHARE_QUESTS_NONE = "Aucune quête de ce donjon dans votre journal ne peut être partagée.",
            OPT_HIDE_POST_QUESTS = "Masquer le bouton Partager les quêtes", OPT_HIDE_POST_QUESTS_TIP = "Masque le bouton à côté de Quêtes sur les pages des donjons, qui partage avec votre groupe les quêtes du donjon qui sont dans votre journal." },
        esES = { SHARE_QUESTS = "Compartir las misiones", SHARE_QUESTS_TIP = "Comparte con tu grupo, una a una, las misiones de esta mazmorra que tienes en tu registro.", SHARE_QUESTS_SOLO = "No estás en un grupo.", SHARE_QUESTS_NONE = "Ninguna misión de esta mazmorra en tu registro se puede compartir.",
            OPT_HIDE_POST_QUESTS = "Ocultar el botón Compartir las misiones", OPT_HIDE_POST_QUESTS_TIP = "Oculta el botón junto a Misiones en las páginas de las mazmorras, que comparte con tu grupo las misiones de la mazmorra que tienes en tu registro." },
        itIT = { SHARE_QUESTS = "Condividi le missioni", SHARE_QUESTS_TIP = "Condivide con il tuo gruppo, una alla volta, le missioni di questa spedizione nel tuo registro.", SHARE_QUESTS_SOLO = "Non sei in un gruppo.", SHARE_QUESTS_NONE = "Nessuna missione di questa spedizione nel tuo registro si può condividere.",
            OPT_HIDE_POST_QUESTS = "Nascondi il pulsante Condividi le missioni", OPT_HIDE_POST_QUESTS_TIP = "Nasconde il pulsante accanto a Missioni nelle pagine delle spedizioni, che condivide con il tuo gruppo le missioni della spedizione nel tuo registro." },
        ptBR = { SHARE_QUESTS = "Compartilhar as missões", SHARE_QUESTS_TIP = "Compartilha com o seu grupo, uma por uma, as missões desta masmorra que estão no seu registro.", SHARE_QUESTS_SOLO = "Você não está em um grupo.", SHARE_QUESTS_NONE = "Nenhuma missão desta masmorra no seu registro pode ser compartilhada.",
            OPT_HIDE_POST_QUESTS = "Ocultar o botão Compartilhar as missões", OPT_HIDE_POST_QUESTS_TIP = "Oculta o botão ao lado de Missões nas páginas das masmorras, que compartilha com o seu grupo as missões da masmorra que estão no seu registro." },
        ruRU = { SHARE_QUESTS = "Поделиться заданиями", SHARE_QUESTS_TIP = "По одному делится с группой заданиями этого подземелья из вашего журнала.", SHARE_QUESTS_SOLO = "Вы не в группе.", SHARE_QUESTS_NONE = "Ни одним заданием этого подземелья из вашего журнала нельзя поделиться.",
            OPT_HIDE_POST_QUESTS = "Скрыть кнопку «Поделиться заданиями»", OPT_HIDE_POST_QUESTS_TIP = "Скрывает кнопку рядом с «Заданиями» на страницах подземелий, которая делится с группой заданиями подземелья из вашего журнала." },
        koKR = { SHARE_QUESTS = "퀘스트 공유", SHARE_QUESTS_TIP = "퀘스트 목록에 있는 이 던전의 퀘스트를 하나씩 파티와 공유합니다.", SHARE_QUESTS_SOLO = "파티에 속해 있지 않습니다.", SHARE_QUESTS_NONE = "퀘스트 목록에 있는 이 던전의 퀘스트 중 공유할 수 있는 것이 없습니다.",
            OPT_HIDE_POST_QUESTS = "퀘스트 공유 버튼 숨기기", OPT_HIDE_POST_QUESTS_TIP = "던전 페이지의 퀘스트 옆에 있는 버튼을 숨깁니다. 이 버튼은 퀘스트 목록에 있는 던전의 퀘스트를 파티와 공유합니다." },
        zhCN = { SHARE_QUESTS = "共享任务", SHARE_QUESTS_TIP = "将任务日志中这个地下城的任务逐个共享给你的队伍。", SHARE_QUESTS_SOLO = "你不在队伍中。", SHARE_QUESTS_NONE = "任务日志中没有这个地下城可以共享的任务。",
            OPT_HIDE_POST_QUESTS = "隐藏“共享任务”按钮", OPT_HIDE_POST_QUESTS_TIP = "隐藏地下城页面上“任务”旁边的按钮，它会将任务日志中地下城的任务共享给你的队伍。" },
        zhTW = { SHARE_QUESTS = "共享任務", SHARE_QUESTS_TIP = "將任務日誌中這個地城的任務逐一共享給你的隊伍。", SHARE_QUESTS_SOLO = "你不在隊伍中。", SHARE_QUESTS_NONE = "任務日誌中沒有這個地城可以共享的任務。",
            OPT_HIDE_POST_QUESTS = "隱藏「共享任務」按鈕", OPT_HIDE_POST_QUESTS_TIP = "隱藏地城頁面上「任務」旁邊的按鈕，它會將任務日誌中地城的任務共享給你的隊伍。" },
    }
    for locale, values in pairs(share) do
        local into = strings[locale]
        if into then
            for key, value in pairs(values) do into[key] = value end
        end
    end
    strings.esMX = strings.esES
    for locale, values in pairs(strings) do
        local t = FDJ.Locales and FDJ.Locales[locale]
        if t then
            for key, value in pairs(values) do
                if t[key] == nil then t[key] = value end
            end
        end
    end
    local function T(key) return (FDJ.L and FDJ.L(key)) or key end

    function FDJ.IsQuestPostHidden()
        return type(ForeverDungeonJournalDB) == "table" and ForeverDungeonJournalDB.hideQuestPost == true or false
    end
    function FDJ.SetQuestPostHidden(hidden)
        ForeverDungeonJournalDB = ForeverDungeonJournalDB or {}
        ForeverDungeonJournalDB.hideQuestPost = hidden and true or nil
        local frame = _G.ForeverDungeonJournalFrame
        local b = frame and frame.questPostButton
        if b then b:SetShown(not hidden and b.fdjCount ~= nil and b.fdjCount > 0) end
    end


    local function GroupChannel()
        local instance = type(LE_PARTY_CATEGORY_INSTANCE) == "number" and LE_PARTY_CATEGORY_INSTANCE or nil
        if type(IsInGroup) == "function" then
            if instance and IsInGroup(instance) then return "INSTANCE_CHAT" end
            if type(IsInRaid) == "function" and IsInRaid() then return "RAID" end
            if IsInGroup() then return "PARTY" end
            return nil
        end
        if type(GetNumRaidMembers) == "function" and (GetNumRaidMembers() or 0) > 0 then return "RAID" end
        if type(GetNumPartyMembers) == "function" and (GetNumPartyMembers() or 0) > 0 then return "PARTY" end
        return nil
    end














    local LIMIT = 255
    local ICON = "|TInterface\\Icons\\INV_Misc_Book_09:0|t "
    local function Secret(v) return type(issecretvalue) == "function" and issecretvalue(v) or false end



    local index
    local function Index()
        if index then return index end
        index = {}
        local function Add(name, id, level, entry)
            if type(name) ~= "string" or name == "" or type(id) ~= "number" then return end
            local key = string.lower(name)
            local list = index[key]
            if not list then list = {} index[key] = list end
            for _, hit in ipairs(list) do if hit.id == id then return end end
            list[#list + 1] = { id = id, level = tonumber(level), entry = entry }
        end
        local details = FDJ.QUEST_PREREQ_DETAILS or {}
        local function Names(id, name, level, entry)
            Add(name, id, level, entry)
            for _, content in pairs(FDJ.ContentLocales or {}) do
                local q = type(content) == "table" and content.quests and content.quests[id]
                if type(q) == "table" then Add(q.name, id, level, entry) end
            end
        end
        for _, dungeon in pairs(FDJ.DB or {}) do
            for _, quest in ipairs((type(dungeon) == "table" and dungeon.quests) or {}) do
                if type(quest) == "table" and type(quest.id) == "number" then
                    Names(quest.id, quest.name, quest.level, quest)
                end
            end
        end
        for _, chain in pairs(FDJ.QUEST_PREREQ_CHAINS or {}) do
            for _, step in ipairs(type(chain) == "table" and chain or {}) do
                if type(step) == "table" and type(step.id) == "number" then
                    local d = details[step.id]
                    Names(step.id, step.name, d and d.level, nil)
                end
            end
        end
        return index
    end


    local function Lookup(name)
        local list = Index()[string.lower(name)]
        if not list then return nil end
        local inLog = FDJ.IsQuestInLog
        for _, hit in ipairs(list) do
            if inLog and inLog(hit.id) then return hit end
        end
        local faction = UnitFactionGroup and select(1, UnitFactionGroup("player")) or nil
        if faction and FDJ.QuestMatchesFaction then
            for _, hit in ipairs(list) do
                if hit.entry and FDJ.QuestMatchesFaction(hit.entry, faction) then return hit end
            end
        end
        return list[1]
    end
    local function Linked(text)
        return (text:gsub("%[([^%]|]+)%]", function(name)
            local hit = Lookup(name)
            if not hit then return nil end
            return "|cffffff00|Hquest:" .. hit.id .. ":" .. tostring(hit.level or -1) .. "|h[" .. name .. "]|h|r"
        end))
    end

    local function LinkedOutside(text)
        local saved = {}
        local masked = text:gsub("|H.-|h.-|h", function(link)
            saved[#saved + 1] = link
            return "\001" .. #saved .. "\002"
        end)
        masked = Linked(masked)
        return (masked:gsub("\001(%d+)\002", function(i) return saved[tonumber(i)] or "" end))
    end




    local function GameLink(id)
        if type(GetQuestLink) ~= "function" then return nil end
        local function Ask(arg)
            local ok, link = pcall(GetQuestLink, arg)
            if ok and type(link) == "string" and not Secret(link)
                and link:find("|Hquest:" .. tostring(id) .. ":", 1, true) then
                return link
            end
            return nil
        end
        local link = Ask(id)
        if link then return link end
        if C_QuestLog and type(C_QuestLog.GetLogIndexForQuestID) == "function" then
            local ok, i = pcall(C_QuestLog.GetLogIndexForQuestID, id)
            if ok and type(i) == "number" and i > 0 then return Ask(i) end
        end
        return nil
    end

    local function Difficulty(level)
        level = tonumber(level)
        if not level or type(GetQuestDifficultyColor) ~= "function" then return nil end
        local ok, c = pcall(GetQuestDifficultyColor, level)
        if not ok or type(c) ~= "table" or type(c.r) ~= "number" then return nil end
        local function B(v) return math.max(0, math.min(255, math.floor((tonumber(v) or 0) * 255 + 0.5))) end
        return string.format("ff%02x%02x%02x", B(c.r), B(c.g), B(c.b))
    end

    local function LogQuests()
        local out = {}
        if C_QuestLog and type(C_QuestLog.GetNumQuestLogEntries) == "function" and type(C_QuestLog.GetInfo) == "function" then
            local okN, n = pcall(C_QuestLog.GetNumQuestLogEntries)
            for i = 1, (okN and tonumber(n)) or 0 do
                local ok, info = pcall(C_QuestLog.GetInfo, i)
                if ok and type(info) == "table" and not info.isHeader and type(info.questID) == "number" and info.questID > 0 then
                    out[#out + 1] = { id = info.questID, level = info.level }
                    if #out >= 25 then break end
                end
            end
        elseif type(GetNumQuestLogEntries) == "function" and type(GetQuestLogTitle) == "function" then
            local okN, n = pcall(GetNumQuestLogEntries)
            for i = 1, (okN and tonumber(n)) or 0 do
                local ok, _, level, _, isHeader, _, _, _, id = pcall(GetQuestLogTitle, i)
                if ok and not isHeader and type(id) == "number" and id > 0 then
                    out[#out + 1] = { id = id, level = level }
                    if #out >= 25 then break end
                end
            end
        end
        return out
    end


    local function Colours()
        local seen, yellow, byDifficulty = 0, true, {}
        for _, q in ipairs(LogQuests()) do
            local link = GameLink(q.id)
            local hex = link and link:match("^|c(%x%x%x%x%x%x%x%x)|H")
            if hex then
                seen = seen + 1
                hex = string.lower(hex)
                if hex ~= "ffffff00" then yellow = false end
                local d = Difficulty(tonumber(link:match("|Hquest:%d+:(%-?%d+)")) or q.level)
                if d then byDifficulty[d] = hex end
            end
        end
        if seen == 0 or yellow then return function() return "ffffff00" end end
        return function(level)
            local d = Difficulty(level)
            return (d and (byDifficulty[d] or d)) or "ffffff00"
        end
    end

    local function Title(id, fallback)
        if C_QuestLog and type(C_QuestLog.GetQuestInfo) == "function" then
            local ok, t = pcall(C_QuestLog.GetQuestInfo, id)
            if ok and type(t) == "string" and t ~= "" and not Secret(t) then return t end
        end
        if C_QuestLog and type(C_QuestLog.GetTitleForQuestID) == "function" then
            local ok, t = pcall(C_QuestLog.GetTitleForQuestID, id)
            if ok and type(t) == "string" and t ~= "" and not Secret(t) then return t end
        end
        return fallback
    end

    local function Prefetch()
        if not (C_QuestLog and type(C_QuestLog.RequestLoadQuestByID) == "function") then return end
        for _, quest in ipairs(FDJ.ShownQuestsForChat and FDJ.ShownQuestsForChat() or {}) do
            if type(HaveQuestData) ~= "function" or not HaveQuestData(quest.id) then
                pcall(C_QuestLog.RequestLoadQuestByID, quest.id)
            end
        end
    end


    local function Entries(quests)
        local colour = Colours()
        local inLog = FDJ.IsQuestInLog
        local out = {}
        for _, quest in ipairs(quests) do
            local name = tostring(quest.name or ("Quest " .. tostring(quest.id)))
            local e = { name = name }
            local link = GameLink(quest.id)
            if link and inLog and inLog(quest.id) then
                e.game = link
            elseif link then
                e.made = link
            else
                local level = tonumber(quest.level)
                if level and level > 0 then
                    e.made = "|c" .. colour(level) .. "|Hquest:" .. tostring(quest.id) .. ":" .. tostring(level)
                        .. "|h[" .. Title(quest.id, name) .. "]|h|r"
                end
            end
            out[#out + 1] = e
        end
        return out
    end

    local function Piece(e, m)
        if m <= 2 and e.game then return e.game end
        if m <= 1 and e.made then return e.made end
        return "[" .. e.name .. "]"
    end
    local function Render(line, m)
        local parts = {}
        if line.head then parts[1] = line.head end
        for _, e in ipairs(line) do parts[#parts + 1] = Piece(e, m) end
        return table.concat(parts, " ")
    end

    local function Pack(entries, m)
        local lines = {}
        local line = { head = T("DUNGEON_JOURNAL") .. ":" }
        local size = #line.head
        for _, e in ipairs(entries) do
            local piece = Piece(e, m)
            if size > 0 and size + 1 + #piece > LIMIT then
                lines[#lines + 1] = line
                line, size = {}, 0
            end
            size = size + ((size > 0) and 1 or 0) + #piece
            line[#line + 1] = e
        end
        lines[#lines + 1] = line
        return lines
    end

    local mode, blind = 1, false
    local queue, waiting
    local function After(t, f)
        if C_Timer and C_Timer.After then C_Timer.After(t, f) else f() end
    end
    local function Flat(text)
        text = tostring(text or "")
        text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1")
        return text
    end
    local Next, Try, Missed
    Missed = function(line, m)
        local text = Render(line, m)
        for nm = m + 1, 3 do
            if Render(line, nm) ~= text then Try(line, nm) return end
        end


        blind, mode = true, 3
        After(0.4, Next)
    end
    Try = function(line, m)
        local channel = queue and queue.channel
        if not channel then return end
        local text = Render(line, m)
        local sent = pcall(SendChatMessage, text, channel)
        if blind or not (C_Timer and C_Timer.After) then After(0.4, Next) return end
        if not sent then Missed(line, m) return end
        local token = {}
        waiting = { mode = m, flat = Flat(text), token = token }
        C_Timer.After(2, function()
            if waiting and waiting.token == token then
                waiting = nil
                Missed(line, m)
            end
        end)
    end
    Next = function()
        waiting = nil
        if not queue then return end
        local line = table.remove(queue, 1)
        if not line then queue = nil return end
        Try(line, mode)
    end
    local echo = CreateFrame("Frame")
    for _, event in ipairs({ "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER",
        "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER" }) do
        pcall(echo.RegisterEvent, echo, event)
    end
    echo:SetScript("OnEvent", function(_, _, msg, sender, ...)
        local w = waiting
        if not w then return end
        if Secret(msg) or Secret(sender) then

            waiting = nil
            After(0.4, Next)
            return
        end
        if type(msg) ~= "string" then return end
        local me = UnitName and UnitName("player")
        local guid = select(10, ...)
        local mine = type(guid) == "string" and not Secret(guid) and UnitGUID and guid == UnitGUID("player") or false
        if not mine and type(sender) == "string" and me then
            local who = (Ambiguate and Ambiguate(sender, "short")) or sender
            mine = who == me or sender == me or sender:match("^[^-]+") == me
        end
        if not mine then return end
        local flat = Flat(msg)
        if flat ~= w.flat and flat:sub(1, 24) ~= w.flat:sub(1, 24) then return end
        waiting = nil
        if w.mode > mode then mode = w.mode end
        After(0.4, Next)
    end)

    function FDJ.PostQuestsToChat()
        local quests = FDJ.ShownQuestsForChat and FDJ.ShownQuestsForChat() or {}
        if #quests == 0 then return end
        local entries = Entries(quests)
        local channel = GroupChannel()
        if not (channel and type(SendChatMessage) == "function") then
            for i, line in ipairs(Pack(entries, 1)) do
                if DEFAULT_CHAT_FRAME then
                    local okL, text = pcall(LinkedOutside, Render(line, 1))
                    DEFAULT_CHAT_FRAME:AddMessage(((i == 1) and ICON or "") .. ((okL and text) or Render(line, 1)))
                end
            end
            return
        end
        local now = (GetTime and GetTime()) or 0
        if queue and queue.started and now - queue.started < 30 then return end
        queue = { channel = channel, started = now }
        for _, line in ipairs(Pack(entries, mode)) do queue[#queue + 1] = line end
        Next()
    end








    local recent = {}
    local function Decorate(_, _, msg, sender, ...)
        if type(msg) ~= "string" then return false end
        if Secret(msg) or Secret(sender) then return false end
        if msg:find("INV_Misc_Book_09", 1, true) then return false end
        local who = type(sender) == "string" and sender or ""
        local now = (GetTime and GetTime()) or 0
        local heads = { "Dungeon Journal:" }
        for _, t in pairs(FDJ.Locales or {}) do
            if type(t) == "table" and type(t.DUNGEON_JOURNAL) == "string" then heads[#heads + 1] = t.DUNGEON_JOURNAL .. ":" end
        end
        for _, head in ipairs(heads) do
            if msg:sub(1, #head) == head then
                recent[who] = now
                local okL, linked = pcall(LinkedOutside, msg)
                return false, ICON .. ((okL and linked) or msg), sender, ...
            end
        end
        if recent[who] and now - recent[who] <= 10
            and (msg:sub(1, 1) == "[" or msg:find("^|c%x%x%x%x%x%x%x%x|H") or msg:sub(1, 2) == "|H") then
            recent[who] = now
            local okL, linked = pcall(LinkedOutside, msg)
            if okL and linked and linked ~= msg then return false, linked, sender, ... end
        end
        return false
    end
    if type(ChatFrame_AddMessageEventFilter) == "function" then
        for _, event in ipairs({ "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER",
            "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_GUILD", "CHAT_MSG_WHISPER",
            "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_SAY" }) do
            pcall(ChatFrame_AddMessageEventFilter, event, Decorate)
        end
    end
    FDJ.PrefetchPostedQuests = Prefetch





    local sharing = false
    function FDJ.ShareQuestsWithGroup()
        if sharing then return end
        if not GroupChannel() then
            if FDJ.ChatLine then FDJ.ChatLine(T("SHARE_QUESTS_SOLO")) end
            return
        end
        local list = {}
        for _, quest in ipairs(FDJ.ShownQuestsForChat and FDJ.ShownQuestsForChat() or {}) do
            if FDJ.IsQuestShareableNow and FDJ.IsQuestShareableNow(quest.id) then list[#list + 1] = quest.id end
        end
        if #list == 0 then
            if FDJ.ChatLine then FDJ.ChatLine(T("SHARE_QUESTS_NONE")) end
            return
        end
        sharing = true
        local i = 0
        local function Step()
            i = i + 1
            local id = list[i]
            if not id or not GroupChannel() then sharing = false return end
            if FDJ.IsQuestShareableNow(id) and FDJ.ShareQuestByID then pcall(FDJ.ShareQuestByID, id) end
            if C_Timer and C_Timer.After then C_Timer.After(2, Step) else sharing = false end
        end
        Step()
    end

    function FDJ.CreateQuestPostButton(journal, questLeft)
        if not journal or not questLeft or journal.questPostButton then return end
        local b = CreateFrame("Button", nil, questLeft)
        journal.questPostButton = b
        b:SetSize(22, 22)
        b:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIcon-Chat-Up")
        b:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIcon-Chat-Down")
        b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        b:SetScript("OnClick", function() FDJ.ShareQuestsWithGroup() end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(T("SHARE_QUESTS"), 1, 0.82, 0)
            GameTooltip:AddLine(T("SHARE_QUESTS_TIP"), 1, 1, 1, true)
            if not GroupChannel() then GameTooltip:AddLine(T("SHARE_QUESTS_SOLO"), 0.75, 0.75, 0.75, true) end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b:Hide()
    end


    function FDJ.UpdateQuestPostButton(count)
        local journal = _G.ForeverDungeonJournalFrame
        local b = journal and journal.questPostButton
        if not b then return end
        b.fdjCount = tonumber(count) or 0
        if journal.questListTitle then
            b:ClearAllPoints()
            b:SetPoint("LEFT", journal.questListTitle, "RIGHT", 6, 0)
        end
        b:SetShown(b.fdjCount > 0 and not FDJ.IsQuestPostHidden())
    end
end
