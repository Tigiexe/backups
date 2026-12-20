-- Locales.lua: translations. Every text the player reads goes through CU.L["English text"]; without a
-- translation for the game's language the English text is used. The translations are in Locales/<locale>.lua,
-- loaded right after this file (before the files that use them). Placeholders (%s, %d, %.1f ...) must stay in
-- the same order in a translation: tests/locales.lua checks that.
local _, CU = ...

local L = setmetatable({}, { __index = function(_, k) return k end })
CU.L = L

local locale = (GetLocale and GetLocale()) or "enUS"
if locale == "esMX" then locale = "esES" end -- Latin American Spanish uses the Spanish texts
if locale == "ptPT" then locale = "ptBR" end
CU.LOCALE = locale

-- The game's own spec names where it uses words the translations can't hold (user 2026-11-21: use the words WoW Forever
-- itself uses). From WoW Forever's talent tabs (wago.tools TalentTab, product=wowf, checked 2026-11-21):
--   SPEC_NAMES  one English name, two names in the game (Korean: Restoration is 복원 for shamans, 회복 for druids;
--               Protection is 방어 for warriors, 보호 for paladins): class.spec -> the game's name
--   SPEC_ABBR   the game's talent tab shortens a long name (German): used only where the full name doesn't fit
--               (the auction house tab's spec buttons, UI.lua); full name -> the game's short name
CU.SPEC_NAMES = ({ koKR = { ["DRUID.RESTO"] = "회복", ["PALADIN.PROT"] = "보호" } })[locale]
CU.SPEC_ABBR = ({ deDE = { ["Verstärkung"] = "Verstärk", ["Wiederherstellung"] = "Wiederherst" } })[locale]

-- Called by each Locales/<locale>.lua; only the game's own language is kept.
function CU.AddLocale(name, texts)
	if name ~= CU.LOCALE then return end
	for k, v in pairs(texts) do
		if type(v) == "string" and v ~= "" then rawset(L, k, v) end
	end
end
