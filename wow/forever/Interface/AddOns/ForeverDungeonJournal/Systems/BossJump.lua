











local FDJ = _G.ForeverDungeonJournal_NS
if not FDJ then return end

local ROW_H, MAX_ROWS, COL_W = 18, 20, 200

local NO_ARROW = { ["Hall of Thanes"] = true }
local arrow, menu, catcher, watch

local function Journal() return _G.ForeverDungeonJournalFrame end



local function Rows(f)
    local list = {}
    local content = f and f.bossContent
    if not (content and content.GetChildren) then return list end
    local cl = content:GetLeft() or 0
    for _, b in ipairs({ content:GetChildren() }) do
        if b.index and b.portrait and b.name and b.name.GetText and b:IsShown() then
            local text = b.name:GetText()
            if text and text ~= "" then
                list[#list + 1] = { button = b, text = text, col = ((b:GetLeft() or cl) - cl) > 100 and 1 or 0, top = b:GetTop() or 0, index = b.index }
            end
        end
    end
    table.sort(list, function(a, c)
        if a.col ~= c.col then return a.col < c.col end
        if math.abs(a.top - c.top) > 1 then return a.top > c.top end
        return a.index < c.index
    end)
    return list
end

local function Scrolls(f)
    local sc, content = f and f.bossListScroll, f and f.bossContent
    if not (sc and content and sc:IsVisible()) then return false end
    return (content:GetHeight() or 0) > (sc:GetHeight() or 0) + 2
end

local function Close()
    if menu then menu:Hide() end
    if catcher then catcher:Hide() end
end
FDJ.CloseBossJump = Close


local function Jump(b)
    Close()
    local f = Journal()
    local click = b and b.GetScript and b:GetScript("OnClick")
    if not click then return end
    click(b, "LeftButton")
    local sc, content = f and f.bossListScroll, f and f.bossContent
    if sc and content then
        local top, ctop = b:GetTop(), content:GetTop()
        if top and ctop then
            local most = math.max(0, (content:GetHeight() or 0) - (sc:GetHeight() or 0))
            sc:SetVerticalScroll(math.max(0, math.min(most, ctop - top - 4)))
        end
    end
end
FDJ.BossJumpTo = Jump

local function Open()
    local f = Journal()
    if not (f and arrow) then return end
    local rows = Rows(f)
    if #rows == 0 then return end
    if not menu then
        catcher = CreateFrame("Button", nil, UIParent)
        catcher:SetAllPoints(UIParent)
        catcher:SetFrameStrata("FULLSCREEN")
        catcher:RegisterForClicks("AnyUp")
        catcher:SetScript("OnClick", Close)
        catcher:Hide()
        menu = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        menu:SetFrameStrata("FULLSCREEN_DIALOG")
        menu:SetClampedToScreen(true)
        menu:EnableMouse(true)
        if menu.SetBackdrop then
            menu:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
            menu:SetBackdropColor(0, 0, 0, 0.92)
            menu:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
        end
        menu.rows = {}
        menu:Hide()
        if f.HookScript then f:HookScript("OnHide", Close) end
    end
    local cols = #rows > MAX_ROWS and 2 or 1
    local per = math.ceil(#rows / cols)
    for i, r in ipairs(rows) do
        local row = menu.rows[i]
        if not row then
            row = CreateFrame("Button", nil, menu)
            row:SetSize(COL_W, ROW_H)
            row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
            row.text = row:CreateFontString(nil, "OVERLAY", "ForeverDJ_GameFontHighlightSmall")
            row.text:SetPoint("LEFT", 6, 0)
            row.text:SetPoint("RIGHT", -4, 0)
            row.text:SetJustifyH("LEFT")
            if row.text.SetWordWrap then row.text:SetWordWrap(false) end
            row:SetScript("OnClick", function(self) Jump(self.fdjButton) end)
            menu.rows[i] = row
        end
        row.fdjButton = r.button
        row.text:SetText(r.text)
        local c = math.floor((i - 1) / per)
        local k = (i - 1) % per
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", menu, "TOPLEFT", 6 + c * COL_W, -6 - k * ROW_H)
        row:Show()
    end
    for i = #rows + 1, #menu.rows do menu.rows[i]:Hide() end
    menu:SetSize(12 + cols * COL_W, 12 + per * ROW_H)
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", arrow, "BOTTOMLEFT", -6, -2)
    catcher:Show()
    menu:Show()
end

local function Build(f)
    local left, title = f and f.leftPanel, f and f.bossListTitle
    if not (left and title) or arrow then return end
    arrow = CreateFrame("Button", nil, left)
    arrow:SetSize(20, 20)
    arrow:SetPoint("LEFT", title, "RIGHT", 6, 0)
    arrow:SetFrameLevel((left:GetFrameLevel() or 1) + 8)
    arrow:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
    arrow:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Down")
    arrow:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    arrow:SetScript("OnClick", function()
        if menu and menu:IsShown() then Close() else Open() end
    end)
    arrow:Hide()


    watch = CreateFrame("Frame", nil, left)
    watch:SetScript("OnUpdate", function(self, elapsed)
        self.t = (self.t or 0) + elapsed
        if self.t < 0.25 then return end
        self.t = 0
        local need = Scrolls(Journal()) and not NO_ARROW[FDJ.GetSelectedDungeon and FDJ.GetSelectedDungeon() or ""]
        if need ~= arrow:IsShown() then arrow:SetShown(need) end
        if not need then Close() end
    end)
    watch:SetScript("OnHide", Close)
end
FDJ.BossJumpParts = function() return arrow, menu, watch, Open end


local before = FDJ.UpdateDungeonArrows
FDJ.UpdateDungeonArrows = function(...)
    local r = before and before(...)
    pcall(Build, Journal())
    if menu and menu:IsShown() then Close() end
    return r
end
