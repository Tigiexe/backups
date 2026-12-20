-- LFGForever -- core/ratingstars.lua
-- The three rating stars, shared by the Player ratings tab's rows
-- (core/playerratings.lua) and the Rate a player popup (core/playernotes.lua):
-- their art, layout, hover and tooltip. What a click does is the caller's.
-- .claude/rules/rate-a-player.md

local _, LFGF = ...
local L = LFGF.L

-------------------------------------------------------
---------- The rating stars
-------------------------------------------------------
-- BLIZZARD'S FAVOURITE STARS, by the author's decision: the empty star
-- (auctionhouse-icon-favorite-off) at full opacity with the gold star
-- (auctionhouse-icon-favorite) over it, shown `index <= rating`. Blizzard's
-- own on/off pair for a favourite (its stable, Blizzard_StableUI.lua:439-440,
-- shows the -off art at full opacity, Blizzard_StableUI.xml:335). The art is
-- 40 x 36 (AtlasInfo.lua), drawn at exactly half, so it shrinks instead of
-- stretching. The rules file has the history (.claude/rules/player-ratings.md).
--
-- The author's layout: 20 x 18, 4 apart. Hovering star N lights stars 1 to N
-- in gold, a preview; `stars.rating` lights again when the mouse leaves.
local STAR_WIDTH, STAR_HEIGHT = 20, 18
local STAR_GAP = 4
local STAR_COUNT = 3
LFGF.RATING_STARS_WIDTH = STAR_COUNT * STAR_WIDTH + (STAR_COUNT - 1) * STAR_GAP
local STAR_ATLAS, EMPTY_STAR_ATLAS = "auctionhouse-icon-favorite", "auctionhouse-icon-favorite-off"

--- Light the first `count` stars in gold, the rest empty; none for nil.
function LFGF.LightRatingStars(stars, count)
	for index, star in ipairs(stars.Buttons) do
		star.Earned:SetShown(index <= (count or 0))
	end
end

--- The stars' tooltip, the author's choice (option A of six calmer drafts):
--- their sentence on how the player listings mark rated players, a blank line,
--- then one gold line per rating, written out. The sentence is the tooltip's
--- FIRST line, so Blizzard draws it white and in its larger header font
--- (textLeft1Font, GameTooltipHeaderText, SharedTooltipTemplates.xml:12), and
--- GameTooltip_SetTitle wraps it. The same on every star, and read from the
--- language strings on every hover.
local function ShowStarsTooltip(stars)
	GameTooltip:SetOwner(stars, "ANCHOR_RIGHT")
	GameTooltip_SetTitle(GameTooltip, L.PLAYER_RATING_MARKED)
	GameTooltip_AddBlankLineToTooltip(GameTooltip)
	GameTooltip_AddNormalLine(GameTooltip, L.PLAYER_RATING_ONE_STAR_LINE)
	GameTooltip_AddNormalLine(GameTooltip, L.PLAYER_RATING_TWO_STARS_LINE)
	GameTooltip_AddNormalLine(GameTooltip, L.PLAYER_RATING_THREE_STARS_LINE)
	GameTooltip:Show()
end

local function StarOnEnter(star)
	local stars = star:GetParent()
	LFGF.LightRatingStars(stars, star.index)
	ShowStarsTooltip(stars)
end

local function StarOnLeave(star)
	local stars = star:GetParent()
	LFGF.LightRatingStars(stars, stars.rating)
	GameTooltip_Hide()
end

--- Three rating stars on `parent`: a frame RATING_STARS_WIDTH x 18, sized but
--- not anchored, its stars in `.Buttons`, each with its `.index`, `.Unearned`
--- and `.Earned` art. `onClick(star, button)` is each star's OnClick; a star
--- takes the left button only (a Button's default) until the caller registers
--- more. Each star's hit rect reaches half the gap to its neighbour, so a
--- hover never drops between two.
function LFGF.CreateRatingStars(parent, onClick)
	local stars = CreateFrame("Frame", nil, parent)
	stars:SetSize(LFGF.RATING_STARS_WIDTH, STAR_HEIGHT)
	stars.Buttons = {}

	local previous
	for index = 1, STAR_COUNT do
		local star = CreateFrame("Button", nil, stars)
		star:SetSize(STAR_WIDTH, STAR_HEIGHT)
		if previous then
			star:SetPoint("LEFT", previous, "RIGHT", STAR_GAP, 0)
		else
			star:SetPoint("LEFT", stars, "LEFT", 0, 0)
		end
		star:SetHitRectInsets(-STAR_GAP / 2, -STAR_GAP / 2, 0, 0)

		local unearned = star:CreateTexture(nil, "BACKGROUND")
		unearned:SetAtlas(EMPTY_STAR_ATLAS)
		unearned:SetAllPoints()
		star.Unearned = unearned

		local earned = star:CreateTexture(nil, "OVERLAY")
		earned:SetAtlas(STAR_ATLAS)
		earned:SetAllPoints()
		earned:Hide()
		star.Earned = earned

		star.index = index
		star:SetScript("OnEnter", StarOnEnter)
		star:SetScript("OnLeave", StarOnLeave)
		star:SetScript("OnClick", onClick)
		stars.Buttons[index] = star
		previous = star
	end
	return stars
end
