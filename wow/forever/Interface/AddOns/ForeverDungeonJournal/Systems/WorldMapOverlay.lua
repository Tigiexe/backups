



local FDJ = _G.ForeverDungeonJournal_NS
if not FDJ then return end

local function L(key, ...)
    if FDJ.L then return FDJ.L(key, ...) end
    return key
end

local attached = false
local PlaceToggle
local saved
local wantWorld = false
local peekName, peekWas, peekList = nil, false, nil
local toggle, backdrop
local RaiseOverlay
local smallHolds = false
local SmallRelease, SmallUpdate, smallButton








local LEVEL_FLOOR, LEVEL_CAP = 9300, 9600


local keepWithJournal = false









local DM_WINGS = { "Dire Maul: East", "Dire Maul: West", "Dire Maul: North" }
local dmView
local dmGuess = false
local wingHint
do
    local strings = {
        enUS = "Pick your wing", deDE = "Wähle deinen Flügel", frFR = "Choisissez votre aile",
        esES = "Elige tu ala", esMX = "Elige tu ala", itIT = "Scegli la tua ala", ptBR = "Escolha sua ala",
        ruRU = "Выберите своё крыло", koKR = "현재 구역을 선택하세요", zhCN = "选择你所在的区域", zhTW = "選擇你所在的區域",
    }
    for locale, text in pairs(strings) do
        local t = FDJ.Locales and FDJ.Locales[locale]
        if t and t.WM_PICK_WING == nil then t.WM_PICK_WING = text end
    end
end
local function InDireMaul()
    if type(IsInInstance) == "function" then
        local ok, inside = pcall(IsInInstance)
        if ok and not inside then return false end
    end
    if type(GetInstanceInfo) ~= "function" then return false end
    local ok, id = pcall(function() return select(8, GetInstanceInfo()) end)
    return ok and tonumber(id) == 429
end
local function IsDireMaulWing(name)
    for _, w in ipairs(DM_WINGS) do if w == name then return true end end
    return false
end

local function Enabled()
    ForeverDungeonJournalDB = ForeverDungeonJournalDB or {}
    return ForeverDungeonJournalDB.worldMapOverlay ~= false
end

local function Journal() return _G.ForeverDungeonJournalFrame end

local function Detach()
    if not attached then return end
    attached = false
    local journal = Journal()
    local panel = journal and journal.dungeonMapPanel
    if panel and saved then
        panel:Hide()
        panel:SetParent(saved.parent)
        panel:ClearAllPoints()
        for _, p in ipairs(saved.points) do panel:SetPoint(p[1], p[2], p[3], p[4], p[5]) end
        if saved.strata then panel:SetFrameStrata(saved.strata) end
        if saved.level then panel:SetFrameLevel(saved.level) end
    end
    saved = nil
    if backdrop then backdrop:Hide() end
end

local function Attach(dungeonName)
    local journal = Journal()
    local panel = journal and journal.dungeonMapPanel
    local mapData = FDJ.DUNGEON_MAPS and FDJ.DUNGEON_MAPS[dungeonName]
    if not panel or not mapData or not WorldMapFrame then return false end
    if journal:IsShown() and not keepWithJournal then return false end

    if FDJ.SetMapDungeon then FDJ.SetMapDungeon(dungeonName) end
    if smallHolds and SmallRelease then SmallRelease() end

    local host = WorldMapFrame.ScrollContainer or WorldMapFrame
    if not attached then
        saved = { parent = panel:GetParent(), points = {}, strata = panel:GetFrameStrata(), level = panel:GetFrameLevel() }
        for i = 1, panel:GetNumPoints() do
            local a, rel, b, x, y = panel:GetPoint(i)
            saved.points[#saved.points + 1] = { a, rel, b, x, y }
        end
    end
    attached = true

    if not backdrop then
        backdrop = CreateFrame("Frame", nil, WorldMapFrame)
        local tex = backdrop:CreateTexture(nil, "BACKGROUND")
        tex:SetAllPoints()
        tex:SetColorTexture(0.03, 0.025, 0.02, 1)
        backdrop:EnableMouse(true)
    end
    backdrop:ClearAllPoints()
    backdrop:SetAllPoints(host)
    backdrop:SetFrameStrata(WorldMapFrame:GetFrameStrata())


    local top = host.GetFrameLevel and host:GetFrameLevel() or 1
    local function Scan(f, depth)
        if not f or depth > 4 or not f.GetChildren then return end
        for _, child in ipairs({ f:GetChildren() }) do
            if child ~= backdrop and child.GetFrameLevel then
                local ok, lvl = pcall(child.GetFrameLevel, child)
                if ok and type(lvl) == "number" and lvl > top then top = lvl end
                Scan(child, depth + 1)
            end
        end
    end
    pcall(Scan, host, 1)
    backdrop:SetFrameLevel(math.max(LEVEL_FLOOR, math.min(top + 20, LEVEL_CAP)))
    backdrop:Show()

    panel:SetParent(backdrop)


    if not panel.fdjWorldMapHideHook then
        panel.fdjWorldMapHideHook = true
        panel:HookScript("OnHide", function(self)
            if not attached then return end
            if C_Timer and C_Timer.After then
                C_Timer.After(0, function() if attached and self:GetParent() == backdrop then self:Show() end end)
            end
        end)
    end
    panel:ClearAllPoints()
    panel:SetAllPoints(backdrop)
    panel:SetFrameLevel(backdrop:GetFrameLevel() + 1)
    panel:Show()


    if RaiseOverlay then
        pcall(RaiseOverlay)
        if C_Timer and C_Timer.After then
            for _, wait in ipairs({ 0.1, 0.5, 1.5 }) do
                C_Timer.After(wait, function() if attached then pcall(RaiseOverlay) end end)
            end
        end
    end



    if not FDJ.worldMapRightClickHooked then
        FDJ.worldMapRightClickHooked = true
        local function OnRightClick(_, button)
            if button ~= "RightButton" or not attached then return end
            wantWorld = true
            if not pcall(FDJ.RefreshWorldMapOverlay) then pcall(Detach) end
        end
        for _, target in ipairs({ backdrop, panel, journal.dungeonMapCanvas, journal.dungeonMapArtHolder }) do
            if target and target.HookScript then
                pcall(target.HookScript, target, "OnMouseUp", OnRightClick)
            end
        end
    end
    if FDJ.SetupDungeonMapZoom then FDJ.SetupDungeonMapZoom() end
    if FDJ.ResetDungeonMapView then FDJ.ResetDungeonMapView() end
    local floor = FDJ.SavedMapFloor and FDJ.SavedMapFloor(dungeonName, mapData)
        or (mapData.entrance and mapData.entrance.floor) or 1
    FDJ.RenderCustomDungeonMap(mapData, floor)
    return true
end










local wingButtons = {}
local PlaceWingButtons
local function UpdateWingButtons(dungeonName)
    local inScarlet = false
    if FDJ.InScarletMonastery then
        local ok, value = pcall(FDJ.InScarletMonastery)
        inScarlet = ok and value or false
    end
    local inDM = not inScarlet and InDireMaul()

    local peekWings = peekName and peekList and #peekList > 1 and peekList or nil
    if peekName then inScarlet, inDM = false, false end
    local journal = Journal()
    local panel = journal and journal.dungeonMapPanel
    local show = (inScarlet or inDM or peekWings) and dungeonName and Enabled() and not wantWorld and attached and panel
    local shown = {}
    local wings = peekWings or (inDM and DM_WINGS) or FDJ.SCARLET_WINGS or {}
    for i = #wings + 1, #wingButtons do wingButtons[i]:Hide() end
    for i, wing in ipairs(wings) do
        local button = wingButtons[i]
        if show and not button then
            button = CreateFrame("Button", nil, WorldMapFrame, "UIPanelButtonTemplate")
            FDJ.OwnFonts(button)
            button:SetSize(110, 22)
            button:SetFrameStrata("HIGH")
            button:SetScript("OnClick", function(self)
                if self.fdjPeek and peekName then
                    peekName = self.fdjWing
                    pcall(FDJ.RefreshWorldMapOverlay)
                elseif IsDireMaulWing(self.fdjWing) then
                    dmView = self.fdjWing
                    ForeverDungeonJournalDB = ForeverDungeonJournalDB or {}
                    ForeverDungeonJournalDB.dmMapWing = self.fdjWing
                    pcall(FDJ.RefreshWorldMapOverlay)
                elseif FDJ.PickScarletMapWing then FDJ.PickScarletMapWing(self.fdjWing)
                elseif FDJ.SetScarletWing then FDJ.SetScarletWing(self.fdjWing) end
            end)
            wingButtons[i] = button
        end
        if button then
            if show then
                local label = FDJ.LocalizeDungeonName and FDJ.LocalizeDungeonName(wing) or wing

                label = type(label) == "string" and (label:match("[:：]%s*(.+)$")
                    or label:match("%s%-%s+(.+)$") or label:match("%s\226\128\147%s+(.+)$") or label) or wing
                button.fdjWing = wing
                button.fdjPeek = peekWings ~= nil
                button:SetText(label)
                local fs = button.GetFontString and button:GetFontString()
                button:SetSize(math.max(90, math.ceil(((fs and fs:GetStringWidth()) or 70) + 24)), 22)
                if backdrop then button:SetFrameStrata(backdrop:GetFrameStrata()) end
                button:SetFrameLevel(panel:GetFrameLevel() + 40)
                if button.SetEnabled then button:SetEnabled(wing ~= dungeonName) end
                button:Show()
                shown[#shown + 1] = button
            else
                button:Hide()
            end
        end
    end
    if #shown > 0 and PlaceWingButtons then
        PlaceWingButtons(shown, panel)

        if C_Timer and C_Timer.After then C_Timer.After(0.2, function() pcall(PlaceWingButtons, shown, panel) end) end
    end

    if inDM and dmGuess and show and shown[1] then
        if not wingHint then
            wingHint = WorldMapFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            wingHint:SetShadowOffset(1, -1)
        end
        local holder = shown[1]
        wingHint:SetParent(holder)
        wingHint:SetDrawLayer("OVERLAY")
        wingHint:ClearAllPoints()
        wingHint:SetPoint("LEFT", holder, "RIGHT", 8, 0)
        wingHint:SetText(L("WM_PICK_WING"))
        wingHint:Show()
    elseif wingHint then
        wingHint:Hide()
    end
end




local function ScreenRect(f)
    if not f or not f.GetRect then return nil end
    local l, b, w, h = f:GetRect()
    if not l or not w or w <= 0 or h <= 0 then return nil end
    local s = f:GetEffectiveScale() or 1
    return l * s, b * s, (l + w) * s, (b + h) * s
end

local function IsOurs(f)
    if f == toggle or f == backdrop or (smallButton and f == smallButton) then return true end
    local journal = Journal()
    for _, b in ipairs((journal and journal.dungeonMapFloorButtons) or {}) do if f == b then return true end end
    for _, b in ipairs(wingButtons) do if f == b then return true end end
    return false
end











local STRATA = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG" }
local STRATA_RANK = {}
for i, s in ipairs(STRATA) do STRATA_RANK[s] = i end
local function ButtonStrata()
    local s = backdrop and backdrop:GetFrameStrata()
    if s and (STRATA_RANK[s] or 0) > STRATA_RANK.HIGH then return s end
    return "HIGH"
end
RaiseOverlay = function()
    if not (attached and backdrop and WorldMapFrame) then return end
    local journal = Journal()
    local panel = journal and journal.dungeonMapPanel
    local host = WorldMapFrame.ScrollContainer or WorldMapFrame
    local rank = STRATA_RANK[WorldMapFrame:GetFrameStrata()] or STRATA_RANK.HIGH
    local top = host.GetFrameLevel and host:GetFrameLevel() or 1
    local hl, hb, hr, ht = ScreenRect(host)
    local area = hl and (hr - hl) * (ht - hb) or 0
    local function Look(f)
        if not f or f == backdrop or f == panel or IsOurs(f) then return false end
        local ok, shown = pcall(f.IsShown, f)
        if not (ok and shown) then return false end
        local okL, lvl = pcall(f.GetFrameLevel, f)
        if okL and type(lvl) == "number" and lvl > top then top = lvl end

        local okS, s = pcall(f.GetFrameStrata, f)
        local r = okS and STRATA_RANK[s]
        if r and r > rank and area > 0 then
            local l, b, rr, t = ScreenRect(f)
            if l and (math.min(rr, hr) - math.max(l, hl)) * (math.min(t, ht) - math.max(b, hb)) >= area * 0.5 then
                rank = r
            end
        end
        return true
    end
    local function Scan(f, depth)
        if not f or depth > 4 or not f.GetChildren then return end
        for _, child in ipairs({ f:GetChildren() }) do
            if Look(child) then Scan(child, depth + 1) end
        end
    end
    pcall(Scan, host, 1)
    if host ~= WorldMapFrame and WorldMapFrame.GetChildren then
        for _, child in ipairs({ WorldMapFrame:GetChildren() }) do
            if child ~= host and child ~= WorldMapFrame.BorderFrame then pcall(Look, child) end
        end
    end
    local strata = STRATA[rank] or WorldMapFrame:GetFrameStrata()
    backdrop:SetFrameStrata(strata)
    backdrop:SetFrameLevel(math.max(LEVEL_FLOOR, math.min(top + 20, LEVEL_CAP)))
    if panel and panel:GetParent() == backdrop then
        panel:SetFrameStrata(strata)
        panel:SetFrameLevel(backdrop:GetFrameLevel() + 1)
    end
    if toggle then
        toggle:SetFrameStrata(ButtonStrata())
        toggle:SetFrameLevel(backdrop:GetFrameLevel() + 50)
    end
    for _, b in ipairs(wingButtons) do
        b:SetFrameStrata(strata)
        if panel then b:SetFrameLevel(panel:GetFrameLevel() + 40) end
    end
end

local function BlockingFrame()
    local tl, tb, tr, tt = ScreenRect(toggle)
    if not tl then return nil end
    local parents = { WorldMapFrame, WorldMapFrame.ScrollContainer, WorldMapFrame.BorderFrame }
    local best, bestRight
    for _, parent in ipairs(parents) do
        if parent and parent.GetChildren then
            for _, child in ipairs({ parent:GetChildren() }) do
                if not IsOurs(child) and child.IsVisible and child:IsVisible() then
                    local l, b, r, top = ScreenRect(child)

                    if l and (r - l) <= 220 and (top - b) <= 80
                        and l < tr and r > tl and b < tt and top > tb then
                        if not bestRight or r > bestRight then best, bestRight = child, r end
                    end
                end
            end
        end
    end
    return best, bestRight
end

PlaceToggle = function()
    if not toggle or not WorldMapFrame then return end
    local host = WorldMapFrame.ScrollContainer or WorldMapFrame
    local offset = -8
    toggle:ClearAllPoints()
    toggle:SetPoint("TOPRIGHT", host, "TOPRIGHT", offset, -8)
    for _ = 1, 6 do
        local blocker = BlockingFrame()
        if not blocker then break end
        local _, _, tr = ScreenRect(toggle)
        local bl = ScreenRect(blocker)
        if not tr or not bl then break end
        local scale = toggle:GetEffectiveScale() or 1
        offset = offset - ((tr - bl) / scale) - 4
        toggle:ClearAllPoints()
        toggle:SetPoint("TOPRIGHT", host, "TOPRIGHT", offset, -8)
    end



    local hl = ScreenRect(host)
    local tl = ScreenRect(toggle)
    if hl and tl and tl < hl + 4 then
        toggle:ClearAllPoints()
        toggle:SetPoint("TOPRIGHT", host, "TOPRIGHT", -8, -8)
    end
end






local function FloorBlocker(buttons)
    local parents = { WorldMapFrame, WorldMapFrame.ScrollContainer, WorldMapFrame.BorderFrame }
    local best, bestRight
    for _, btn in ipairs(buttons) do
        local bl, bb, br, bt = ScreenRect(btn)
        if bl then
            for _, parent in ipairs(parents) do
                if parent and parent.GetChildren then
                    for _, child in ipairs({ parent:GetChildren() }) do
                        if not IsOurs(child) and child.IsVisible and child:IsVisible() then
                            local l, b, r, top = ScreenRect(child)
                            if l and (r - l) <= 220 and (top - b) <= 80
                                and l < br and r > bl and b < bt and top > bb then
                                if not bestRight or r > bestRight then best, bestRight = child, r end
                            end
                        end
                    end
                end
            end
        end
    end
    return best, bestRight
end

function FDJ.PlaceMapFloorButtons()
    local journal = Journal()
    local panel = journal and journal.dungeonMapPanel
    local all = journal and journal.dungeonMapFloorButtons
    if not (attached and panel and all and WorldMapFrame) then return end
    local buttons = {}
    for _, btn in ipairs(all) do if btn:IsShown() then buttons[#buttons + 1] = btn end end
    if #buttons == 0 then return end
    local x = 10
    local function Put()
        for i, btn in ipairs(buttons) do
            btn:ClearAllPoints()
            btn:SetPoint("TOPLEFT", panel, "TOPLEFT", x, -10 - (i - 1) * 24)
        end
    end
    Put()
    for _ = 1, 6 do
        local _, right = FloorBlocker(buttons)
        if not right then break end
        local bl = ScreenRect(buttons[1])
        if not bl then break end
        local scale = buttons[1]:GetEffectiveScale() or 1
        x = x + (right - bl) / scale + 4
        Put()
    end
end



local function WingBlockers(buttons, panel)
    local list = {}
    for _, parent in ipairs({ WorldMapFrame, WorldMapFrame.ScrollContainer, WorldMapFrame.BorderFrame }) do
        if parent and parent.GetChildren then
            for _, child in ipairs({ parent:GetChildren() }) do list[#list + 1] = child end
        end
    end
    local journal = Journal()
    for _, m in ipairs((journal and journal.dungeonMapBossMarkers) or {}) do list[#list + 1] = m end
    for _, b in ipairs((journal and journal.dungeonMapFloorButtons) or {}) do list[#list + 1] = b end
    if panel then
        list[#list + 1] = panel.fdjBossSizer
        list[#list + 1] = panel.fdjQuestToggle
    end
    local lowest, lowestBottom
    for _, btn in ipairs(buttons) do
        local bl, bb, br, bt = ScreenRect(btn)
        if bl then
            for _, child in ipairs(list) do
                local mine = false
                for _, w in ipairs(wingButtons) do if child == w then mine = true end end
                if child and not mine and child ~= toggle and child ~= smallButton and child ~= backdrop and child.IsVisible and child:IsVisible() then
                    local l, b, r, top = ScreenRect(child)
                    if l and (r - l) <= 220 and (top - b) <= 120
                        and l < br and r > bl and b < bt and top > bb then
                        if not lowestBottom or b < lowestBottom then lowest, lowestBottom = child, b end
                    end
                end
            end
        end
    end
    return lowest, lowestBottom
end

PlaceWingButtons = function(buttons, panel)
    if not (panel and buttons[1]) then return end
    local x, y = 10, -10

    local journal = Journal()
    local floors = 0
    for _, b in ipairs((journal and journal.dungeonMapFloorButtons) or {}) do
        if b:IsShown() then floors = floors + 1 end
    end
    if floors > 0 then y = -10 - floors * 24 - 8 end
    local function Put()
        for i, b in ipairs(buttons) do
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", panel, "TOPLEFT", x, y - (i - 1) * 24)
        end
    end
    Put()
    local panelBottom = select(2, ScreenRect(panel))
    for _ = 1, 10 do
        local blocker, bottom = WingBlockers(buttons, panel)
        if not blocker then break end
        local _, _, _, top = ScreenRect(buttons[1])
        if not top then break end
        local scale = buttons[1]:GetEffectiveScale() or 1
        local nextY = y - ((top - bottom) / scale) - 4

        local _, lastBottom = ScreenRect(buttons[#buttons])
        if panelBottom and lastBottom and lastBottom - (top - bottom) - 4 * scale < panelBottom then break end
        y = nextY
        Put()
    end
end

local function UpdateToggle(dungeonName)
    if not WorldMapFrame then return end
    if not toggle then
        toggle = CreateFrame("Button", "ForeverDungeonJournalWorldMapToggle", WorldMapFrame, "UIPanelButtonTemplate")
        FDJ.OwnFonts(toggle)
        toggle:SetSize(130, 22)
        toggle:SetPoint("TOPRIGHT", WorldMapFrame.ScrollContainer or WorldMapFrame, "TOPRIGHT", -8, -8)
        toggle:SetFrameStrata("HIGH")
        toggle:SetScript("OnClick", function()
            if peekName then
                peekName, wantWorld, peekList = nil, peekWas, nil
            else
                wantWorld = not wantWorld
            end
            local ok = pcall(FDJ.RefreshWorldMapOverlay)
            if not ok then Detach() end
        end)
    end
    if dungeonName and Enabled() then
        toggle:SetText(wantWorld and L("WM_DUNGEON_MAP") or L("WM_WORLD_MAP"))
        PlaceToggle()


        if C_Timer and C_Timer.After then C_Timer.After(0.2, function() pcall(PlaceToggle) end) end
        toggle:SetFrameStrata(ButtonStrata())
        toggle:SetFrameLevel(((backdrop and backdrop:GetFrameLevel()) or 1) + 50)
        toggle:Show()
    else
        toggle:Hide()
    end














    if dungeonName and Enabled() and not wantWorld and attached and not peekName then
        if not smallButton then
            smallButton = CreateFrame("Button", "ForeverDungeonJournalSmallMapButton", WorldMapFrame, "BackdropTemplate")
            smallButton:SetBackdrop({
                bgFile = "Interface\\Buttons\\WHITE8X8",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                edgeSize = 10,
                insets = { left = 3, right = 3, top = 3, bottom = 3 },
            })
            smallButton:SetBackdropColor(0, 0, 0, 0.9)
            smallButton:SetBackdropBorderColor(1.00, 0.82, 0.10, 1)
            smallButton.icon = smallButton:CreateTexture(nil, "ARTWORK")
            smallButton.icon:SetPoint("TOPLEFT", 4, -4)
            smallButton.icon:SetPoint("BOTTOMRIGHT", -4, 4)
            smallButton.icon:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
            smallButton.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            smallButton:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
            local hl = smallButton:GetHighlightTexture()
            if hl then hl:ClearAllPoints() hl:SetPoint("TOPLEFT", smallButton.icon) hl:SetPoint("BOTTOMRIGHT", smallButton.icon) end
            smallButton:SetScript("OnMouseDown", function(self)
                self.icon:SetPoint("TOPLEFT", 5, -5)
                self.icon:SetPoint("BOTTOMRIGHT", -3, 3)
            end)
            smallButton:SetScript("OnMouseUp", function(self)
                self.icon:SetPoint("TOPLEFT", 4, -4)
                self.icon:SetPoint("BOTTOMRIGHT", -4, 4)
            end)
            smallButton:SetScript("OnClick", function()
                local db = ForeverDungeonJournalDB or {}
                ForeverDungeonJournalDB = db
                if type(db.smallMap) ~= "table" then db.smallMap = {} end
                db.smallMap.on = true
                if WorldMapFrame and WorldMapFrame:IsShown() then
                    if HideUIPanel then pcall(HideUIPanel, WorldMapFrame) end
                    if WorldMapFrame:IsShown() then pcall(WorldMapFrame.Hide, WorldMapFrame) end
                end
                if C_Timer and C_Timer.After then C_Timer.After(0, function() pcall(SmallUpdate) end) end
            end)
            smallButton:SetScript("OnEnter", function(self)
                self:SetBackdropBorderColor(1.00, 0.95, 0.55, 1)
                GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
                GameTooltip:SetText(L("WM_SMALL_MAP_MINIMIZE"), 1, 0.82, 0)
                GameTooltip:Show()
            end)
            smallButton:SetScript("OnLeave", function(self)
                self:SetBackdropBorderColor(1.00, 0.82, 0.10, 1)
                GameTooltip:Hide()
            end)
        end
        local side = math.floor((toggle:GetHeight() or 22) + 0.5) + 4
        smallButton:SetSize(side, side)
        smallButton:ClearAllPoints()
        smallButton:SetPoint("RIGHT", toggle, "LEFT", -4, 0)
        smallButton:SetFrameStrata(toggle:GetFrameStrata())
        smallButton:SetFrameLevel(toggle:GetFrameLevel())
        smallButton:Show()
    elseif smallButton then
        smallButton:Hide()
    end
    pcall(UpdateWingButtons, dungeonName)
end


local function MapDungeon()

    if peekName and FDJ.DUNGEON_MAPS and FDJ.DUNGEON_MAPS[peekName] and Enabled()
        and not (FDJ.IsDungeonMapLocked and FDJ.IsDungeonMapLocked(peekName)) then
        dmGuess = false
        return peekName
    end
    local dungeonName = FDJ.CurrentDungeon and FDJ.CurrentDungeon()




    if not dungeonName and FDJ.CurrentRaidPage then
        local okR, page = pcall(FDJ.CurrentRaidPage)
        if okR and page then dungeonName = page end
    end

    do
        local view = FDJ.ScarletMapView and FDJ.ScarletMapView()
        if view and FDJ.DUNGEON_MAPS and FDJ.DUNGEON_MAPS[view] then dungeonName = view end
    end






    if dungeonName == "Lower Blackrock Spire" and FDJ.RunLogSpireSide
        and type(IsInInstance) == "function" and IsInInstance() then
        local okSide, side = pcall(FDJ.RunLogSpireSide)
        if okSide and side ~= "Lower Blackrock Spire" then dungeonName = nil end
    end

    dmGuess = false
    if InDireMaul() then
        if dmView then
            dmGuess = not IsDireMaulWing(dungeonName)
            dungeonName = dmView
        elseif not IsDireMaulWing(dungeonName) then
            local kept = ForeverDungeonJournalDB and ForeverDungeonJournalDB.dmMapWing
            dungeonName = IsDireMaulWing(kept) and kept or DM_WINGS[1]
            dmGuess = true
        end
    end

    if not dungeonName or not (FDJ.DUNGEON_MAPS and FDJ.DUNGEON_MAPS[dungeonName]) or not Enabled()
        or (FDJ.IsDungeonMapLocked and FDJ.IsDungeonMapLocked(dungeonName)) then
        return nil
    end
    return dungeonName
end












local SMALL_W, SMALL_H, SMALL_BAR = 540, 360, 28
local SMALL_MIN, SMALL_MAX, SMALL_SCALE = 0.35, 1.3, 0.7
local small, smallSaved, smallName, smallTick
do
    local strings = {
        enUS = { "Small map", "Keeps a small copy of this dungeon map on screen while you play. Drag its top bar to move it and its corner to resize it.", "Open the big map", "Close the small map", "Minimize map on screen" },
        deDE = { "Kleine Karte", "Behält eine kleine Kopie dieser Dungeonkarte beim Spielen auf dem Bildschirm. Zieh an der oberen Leiste, um sie zu verschieben, und an der Ecke, um ihre Größe zu ändern.", "Große Karte öffnen", "Kleine Karte schließen", "Karte auf dem Bildschirm minimieren" },
        frFR = { "Petite carte", "Garde une petite copie de cette carte du donjon à l'écran pendant que vous jouez. Faites glisser sa barre du haut pour la déplacer et son coin pour la redimensionner.", "Ouvrir la grande carte", "Fermer la petite carte", "Réduire la carte à l'écran" },
        esES = { "Mapa pequeño", "Mantiene una copia pequeña de este mapa de la mazmorra en pantalla mientras juegas. Arrastra su barra superior para moverla y su esquina para cambiar su tamaño.", "Abrir el mapa grande", "Cerrar el mapa pequeño", "Minimizar el mapa en pantalla" },
        esMX = { "Mapa pequeño", "Mantiene una copia pequeña de este mapa de la mazmorra en pantalla mientras juegas. Arrastra su barra superior para moverla y su esquina para cambiar su tamaño.", "Abrir el mapa grande", "Cerrar el mapa pequeño", "Minimizar el mapa en pantalla" },
        itIT = { "Mappa piccola", "Tiene una piccola copia di questa mappa della spedizione sullo schermo mentre giochi. Trascina la barra in alto per spostarla e l'angolo per ridimensionarla.", "Apri la mappa grande", "Chiudi la mappa piccola", "Riduci la mappa sullo schermo" },
        ptBR = { "Mapa pequeno", "Mantém uma cópia pequena deste mapa da masmorra na tela enquanto você joga. Arraste a barra de cima para movê-la e o canto para mudar o tamanho.", "Abrir o mapa grande", "Fechar o mapa pequeno", "Minimizar o mapa na tela" },
        ruRU = { "Малая карта", "Держит на экране маленькую копию этой карты подземелья, пока вы играете. Перетащите верхнюю полосу, чтобы переместить её, и угол, чтобы изменить размер.", "Открыть большую карту", "Закрыть малую карту", "Свернуть карту на экране" },
        koKR = { "작은 지도", "플레이하는 동안 이 던전 지도의 작은 사본을 화면에 띄워 둡니다. 위쪽 막대를 끌어 옮기고, 모서리를 끌어 크기를 바꿉니다.", "큰 지도 열기", "작은 지도 닫기", "화면에 지도 최소화" },
        zhCN = { "小窗地图", "游戏时在屏幕上保留这张地下城地图的小窗。拖动顶部栏可移动，拖动右下角可调整大小。", "打开大地图", "关闭小窗地图", "将地图最小化到屏幕上" },
        zhTW = { "小窗地圖", "遊戲時在畫面上保留這張地城地圖的小窗。拖曳頂部列可移動，拖曳右下角可調整大小。", "打開大地圖", "關閉小窗地圖", "將地圖最小化到畫面上" },
    }
    local keys = { "WM_SMALL_MAP", "WM_SMALL_MAP_TIP", "WM_SMALL_MAP_BIG", "WM_SMALL_MAP_CLOSE", "WM_SMALL_MAP_MINIMIZE" }
    for locale, list in pairs(strings) do
        local t = FDJ.Locales and FDJ.Locales[locale]
        if t then
            for i, key in ipairs(keys) do
                if t[key] == nil then t[key] = list[i] end
            end
        end
    end
end

local function SmallDB()
    ForeverDungeonJournalDB = ForeverDungeonJournalDB or {}
    local s = ForeverDungeonJournalDB.smallMap
    if type(s) ~= "table" then s = {}; ForeverDungeonJournalDB.smallMap = s end
    return s
end


local function SmallPlace()
    local s = SmallDB()
    local scale = math.max(SMALL_MIN, math.min(SMALL_MAX, tonumber(s.scale) or SMALL_SCALE))
    small:SetScale(scale)
    small:ClearAllPoints()
    if tonumber(s.left) and tonumber(s.top) then
        small:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", s.left / scale, s.top / scale)
    else
        small:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -24 / scale, -250 / scale)
    end
end
local function SmallKeepPlace()
    local scale = small:GetScale() or 1
    local l, t = small:GetLeft(), small:GetTop()
    if not l or not t then return end
    local s = SmallDB()
    s.left, s.top, s.scale = l * scale, t * scale, scale
end

local function Tip(owner, text)
    GameTooltip:SetOwner(owner, "ANCHOR_TOP")
    GameTooltip:SetText(text, 1, 0.82, 0)
    GameTooltip:Show()
end

local function MakeSmall()
    if small then return end
    small = CreateFrame("Frame", "ForeverDungeonJournalSmallMap", UIParent, "BackdropTemplate")
    small:SetSize(SMALL_W, SMALL_H + SMALL_BAR)
    small:SetFrameStrata("MEDIUM")
    small:SetMovable(true)
    small:SetClampedToScreen(true)
    small:EnableMouse(true)
    if small.SetBackdrop then
        small:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        small:SetBackdropColor(0.03, 0.025, 0.02, 0.96)
        small:SetBackdropBorderColor(0.52, 0.34, 0.13, 1)
    end
    small:Hide()

    local bar = CreateFrame("Frame", nil, small)
    small.bar = bar
    bar:SetPoint("TOPLEFT", 3, -3)
    bar:SetPoint("TOPRIGHT", -3, -3)
    bar:SetHeight(SMALL_BAR - 3)
    bar.bg = bar:CreateTexture(nil, "BACKGROUND")
    bar.bg:SetAllPoints()
    bar.bg:SetColorTexture(0.13, 0.09, 0.05, 0.95)
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function() small:StartMoving() end)
    bar:SetScript("OnDragStop", function()
        small:StopMovingOrSizing()
        SmallKeepPlace()
        SmallPlace()
    end)
    bar.title = bar:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontNormal")
    bar.title:SetPoint("LEFT", 8, 0)
    bar.title:SetPoint("RIGHT", -58, 0)
    bar.title:SetJustifyH("LEFT")
    if bar.title.SetWordWrap then bar.title:SetWordWrap(false) end

    local close = CreateFrame("Button", nil, bar, "UIPanelCloseButton")
    close:SetSize(26, 26)
    close:SetPoint("RIGHT", 2, 0)
    close:SetScript("OnClick", function()
        SmallDB().on = false
        SmallRelease()
        if smallTick then smallTick:Hide() end
    end)
    close:SetScript("OnEnter", function(self) Tip(self, L("WM_SMALL_MAP_CLOSE")) end)
    close:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local big = CreateFrame("Button", nil, bar)
    big:SetSize(19, 19)
    big:SetPoint("RIGHT", close, "LEFT", -3, 0)
    big.icon = big:CreateTexture(nil, "ARTWORK")
    big.icon:SetAllPoints()
    big.icon:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
    big.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    big:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    big:SetScript("OnClick", function()
        if ToggleWorldMap then pcall(ToggleWorldMap)
        elseif WorldMapFrame then
            if ShowUIPanel then pcall(ShowUIPanel, WorldMapFrame) else WorldMapFrame:Show() end
        end
    end)
    big:SetScript("OnEnter", function(self) Tip(self, L("WM_SMALL_MAP_BIG")) end)
    big:SetScript("OnLeave", function() GameTooltip:Hide() end)

    small.body = CreateFrame("Frame", nil, small)
    small.body:SetPoint("TOPLEFT", 3, -SMALL_BAR)
    small.body:SetPoint("BOTTOMRIGHT", -3, 3)


    local grip = CreateFrame("Button", nil, small)
    small.grip = grip
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -3, 3)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    local function CursorX() return (GetCursorPosition()) / (UIParent:GetEffectiveScale() or 1) end
    grip:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" then return end
        local scale = small:GetScale() or 1
        self.fdjSize = { x = CursorX(), scale = scale, left = (small:GetLeft() or 0) * scale, top = (small:GetTop() or 0) * scale }
    end)
    local function StopSize(self)
        if not self.fdjSize then return end
        self.fdjSize = nil
        SmallKeepPlace()
    end
    grip:SetScript("OnMouseUp", StopSize)
    grip:SetScript("OnHide", StopSize)
    grip:SetScript("OnUpdate", function(self)
        local d = self.fdjSize
        if not d then return end
        local scale = (SMALL_W * d.scale + (CursorX() - d.x)) / SMALL_W
        scale = math.max(SMALL_MIN, math.min(SMALL_MAX, scale))
        small:SetScale(scale)
        small:ClearAllPoints()
        small:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", d.left / scale, d.top / scale)
    end)


    smallTick = CreateFrame("Frame")
    smallTick:Hide()
    local wait = 0
    smallTick:SetScript("OnUpdate", function(_, elapsed)
        wait = wait + elapsed
        if wait < 1 then return end
        wait = 0
        pcall(SmallUpdate)
    end)
end

SmallRelease = function()
    if not smallHolds then
        if small then small:Hide() end
        return
    end
    smallHolds = false
    local journal = Journal()
    local panel = journal and journal.dungeonMapPanel
    if panel and smallSaved then
        panel:Hide()
        panel:SetParent(smallSaved.parent)
        panel:ClearAllPoints()
        for _, p in ipairs(smallSaved.points) do panel:SetPoint(p[1], p[2], p[3], p[4], p[5]) end
        if smallSaved.strata then panel:SetFrameStrata(smallSaved.strata) end
        if smallSaved.level then panel:SetFrameLevel(smallSaved.level) end
    end
    smallSaved = nil
    smallName = nil
    if small then small:Hide() end
end

local function SmallTake(dungeonName)
    local journal = Journal()
    local panel = journal and journal.dungeonMapPanel
    local mapData = FDJ.DUNGEON_MAPS and FDJ.DUNGEON_MAPS[dungeonName]
    if not panel or not mapData or attached then return false end
    MakeSmall()
    if not smallHolds then
        smallSaved = { parent = panel:GetParent(), points = {}, strata = panel:GetFrameStrata(), level = panel:GetFrameLevel() }
        for i = 1, panel:GetNumPoints() do
            local a, rel, b, x, y = panel:GetPoint(i)
            smallSaved.points[#smallSaved.points + 1] = { a, rel, b, x, y }
        end
        smallHolds = true
        SmallPlace()
    end
    if FDJ.SetMapDungeon then FDJ.SetMapDungeon(dungeonName) end
    small:Show()
    panel:SetParent(small.body)
    panel:ClearAllPoints()
    panel:SetAllPoints(small.body)
    panel:SetFrameStrata(small:GetFrameStrata())
    panel:SetFrameLevel(small.body:GetFrameLevel() + 1)
    panel:Show()
    small.grip:SetFrameLevel(math.min(small:GetFrameLevel() + 400, 9000))

    if not panel.fdjSmallHideHook then
        panel.fdjSmallHideHook = true
        panel:HookScript("OnHide", function(self)
            if not smallHolds or not small or self:GetParent() ~= small.body then return end
            if C_Timer and C_Timer.After then
                C_Timer.After(0, function()
                    if smallHolds and small and small:IsShown() and self:GetParent() == small.body then self:Show() end
                end)
            end
        end)
    end
    if FDJ.SetupDungeonMapZoom then FDJ.SetupDungeonMapZoom() end
    if smallName ~= dungeonName and FDJ.ResetDungeonMapView then FDJ.ResetDungeonMapView() end
    smallName = dungeonName
    local label = FDJ.LocalizeDungeonName and FDJ.LocalizeDungeonName(dungeonName) or dungeonName
    small.bar.title:SetText(type(label) == "string" and label or dungeonName)
    local floor = FDJ.SavedMapFloor and FDJ.SavedMapFloor(dungeonName, mapData)
        or (mapData.entrance and mapData.entrance.floor) or 1
    FDJ.RenderCustomDungeonMap(mapData, floor)
    return true
end








local function SmallOff()
    SmallDB().on = false
    if smallTick then smallTick:Hide() end
    SmallRelease()
end

SmallUpdate = function()
    local on = SmallDB().on == true
    if smallTick then smallTick:SetShown(on) end
    local journal = Journal()
    local busy = (WorldMapFrame and WorldMapFrame:IsShown()) or (journal and journal:IsShown()) or attached
    local name = (on and not busy) and MapDungeon() or nil
    if on and not busy and not name and IsInInstance and not IsInInstance() then SmallOff() return end
    if not name then SmallRelease() return end
    if not small then MakeSmall(); smallTick:SetShown(on) end
    if smallHolds and smallName == name and small:IsShown() then return end
    if not SmallTake(name) then SmallRelease() end
end


function FDJ.SmallMapShown() return smallHolds end

function FDJ.RefreshWorldMapOverlay()
    if not WorldMapFrame or not WorldMapFrame:IsShown() then Detach() return end
    local dungeonName = MapDungeon()
    if not dungeonName then
        Detach()
        UpdateToggle(nil)
        return
    end
    if wantWorld then
        Detach()
    elseif not Attach(dungeonName) then
        Detach()
    end
    UpdateToggle(dungeonName)
end

local reportedError = false
local function Safe()
    local ok, err = pcall(FDJ.RefreshWorldMapOverlay)
    if not ok then
        pcall(Detach)

        if not reportedError then
            reportedError = true
            FDJ.ChatLine("|cffffd100Dungeon Journal|r map error: " .. tostring(err))
        end
    end
end

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_LOGIN")
watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
watcher:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" then
        wantWorld = false
        dmView = nil
        if WorldMapFrame and WorldMapFrame:IsShown() then Safe() end

        if C_Timer and C_Timer.After then
            C_Timer.After(0.5, function() pcall(SmallUpdate) end)
            C_Timer.After(2, function() pcall(SmallUpdate) end)
        end
        return
    end
    if WorldMapFrame and WorldMapFrame.HookScript and not FDJ.worldMapHooked then
        FDJ.worldMapHooked = true
        WorldMapFrame:HookScript("OnShow", function()
            if smallHolds or SmallDB().on then pcall(SmallOff) end
            Safe()
        end)
        WorldMapFrame:HookScript("OnHide", function()
            keepWithJournal = false
            if peekName then peekName, wantWorld, peekList = nil, peekWas, nil end
            pcall(Detach)
            if C_Timer and C_Timer.After then C_Timer.After(0, function() pcall(SmallUpdate) end) end
        end)
    end
    local journal = Journal()
    if journal and journal.HookScript and not FDJ.worldMapJournalHooked then
        FDJ.worldMapJournalHooked = true

        journal:HookScript("OnShow", function()
            if smallHolds or SmallDB().on then pcall(SmallOff) end
            if keepWithJournal then return end
            pcall(Detach)
            if toggle and WorldMapFrame and WorldMapFrame:IsShown() then pcall(UpdateToggle, nil) end
        end)
        journal:HookScript("OnHide", function()
            keepWithJournal = false
            if WorldMapFrame and WorldMapFrame:IsShown() then Safe() end
            if C_Timer and C_Timer.After then C_Timer.After(0, function() pcall(SmallUpdate) end) end
        end)
    end
end)



function FDJ.IsWorldMapOverlayAttached() return attached or smallHolds end
function FDJ.OpenBossFromWorldMap(dungeonName, bossIndex)
    if not dungeonName or not bossIndex then return end
    keepWithJournal = true
    local journal = Journal()
    if journal and not journal:IsShown() then journal:Show() end
    local function open()
        if FDJ.OpenBossPage then pcall(FDJ.OpenBossPage, dungeonName, bossIndex) end

        if WorldMapFrame and WorldMapFrame:IsShown() then pcall(FDJ.RefreshWorldMapOverlay) end
    end
    open()

    if C_Timer and C_Timer.After then C_Timer.After(0.05, open) end
end



function FDJ.OpenQuestFromWorldMap(dungeonName, questID, stepID)
    if not dungeonName or not questID then return end
    keepWithJournal = true
    local journal = Journal()
    if journal and not journal:IsShown() then journal:Show() end
    local function open()
        if stepID and FDJ.OpenQuestChainStep then
            pcall(FDJ.OpenQuestChainStep, dungeonName, questID, stepID)
        elseif FDJ.OpenQuestPage then
            pcall(FDJ.OpenQuestPage, dungeonName, questID)
        end
        if WorldMapFrame and WorldMapFrame:IsShown() then pcall(FDJ.RefreshWorldMapOverlay) end
    end
    open()
    if C_Timer and C_Timer.After then C_Timer.After(0.05, open) end
end




function FDJ.PeekDungeonMap(dungeonName, list)
    if not (WorldMapFrame and WorldMapFrame:IsShown()) then return false end
    if not (dungeonName and FDJ.DUNGEON_MAPS and FDJ.DUNGEON_MAPS[dungeonName]) then return false end
    if not peekName then peekWas = wantWorld end
    local wings = {}
    for _, w in ipairs(type(list) == "table" and list or {}) do
        if FDJ.DUNGEON_MAPS[w] then wings[#wings + 1] = w end
    end
    local function Rank(w)
        for i, x in ipairs(DM_WINGS) do if x == w then return i end end
        for i, x in ipairs(FDJ.SCARLET_WINGS or {}) do if x == w then return 10 + i end end
        return 100
    end
    table.sort(wings, function(a, c)
        local ra, rc = Rank(a), Rank(c)
        if ra ~= rc then return ra < rc end
        return a < c
    end)
    peekName, wantWorld, peekList = dungeonName, false, wings
    if GameTooltip then GameTooltip:Hide() end
    Safe()
    return true
end


function FDJ.DetachWorldMapOverlay()
    keepWithJournal = false
    Detach()
    if smallHolds then pcall(SmallRelease) end
end


function FDJ.ToggleWorldMapOverlay()
    ForeverDungeonJournalDB = ForeverDungeonJournalDB or {}
    ForeverDungeonJournalDB.worldMapOverlay = not Enabled()
    Safe()
    return Enabled()
end
