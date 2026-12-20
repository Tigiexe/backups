-- UsefulPlatesAndTooltips module CastPrediction: /upt castpred and /upt castprobe diagnostic commands.
-- Copyright (c) 2026 Ironship. GPL-3.0-or-later, see LICENSE.

local _, BIT = ...
local ns = BIT.Module("CastPrediction")
local core = ns._core
local buildView, killIcon, number = core.buildView, core.killIcon, core.number
local predictionFor, print, safeRefresh, spellName = core.predictionFor, core.print, core.safeRefresh, core.spellName

---------------------------------------------------------------------------------------------
-- Commands (/upt castpred, /upt castprobe, ...)
---------------------------------------------------------------------------------------------

if BIT.RegisterCommand then
    BIT.RegisterCommand("castpred", function(rest)
        local cmd = strlower(strtrim(rest or ""))
        if cmd == "" or cmd == "options" or cmd == "config" then
            if BIT.OpenSettings then BIT.OpenSettings("CastPrediction") end
        elseif cmd == "line" then
            ns._settings().showMarker = not ns._settings().showMarker
            print(ns._settings().showMarker and BIT.L("Health bar marker ON.") or BIT.L("Health bar marker OFF."))
        elseif cmd == "reset" then
            ns.resetLearned()
        elseif cmd == "census" or cmd == "census clear" then
            if not ns.Talents or type(ns.Talents.Census) ~= "function" then
                print("Talents file not loaded.")
            elseif cmd == "census clear" then
                ns.Talents.ClearCensus()
                print("The talent census is cleared from the saved settings.")
            else
                local census, why = ns.Talents.Census()
                if not census then
                    print("No census: " .. tostring(why))
                else
                    print(string.format("%d talents read; %d carry a percent next to damage or healing that the lists do not use. "
                        .. "Kept in the saved settings (CastPrediction, census) until /upt castpred census clear.",
                        #census.nodes, census.candidates))
                    if census.unread > 0 then
                        print(string.format("%d talents have no text yet (not loaded): run it again in a minute.", census.unread))
                    end
                    if census.truncated then print("The tree is bigger than the census keeps: the last talents are missing.") end
                    local shown = 0
                    for _, node in ipairs(census.nodes) do
                        if node.c and shown < 12 then
                            shown = shown + 1
                            print(string.format("  %s %d/%d: %s", tostring(node.n), node.r or 0, node.m or 0, node.t))
                        end
                    end
                end
            end
        elseif cmd == "learned" then
            for _, line in ipairs(ns.LearnedLines()) do print(line) end
        elseif cmd == "talents" then
            if ns.Talents and type(ns.Talents.ProbeLines) == "function" then
                for _, line in ipairs(ns.Talents.ProbeLines()) do print(line) end
            else
                print("Talents file not loaded.")
            end
        elseif cmd == "auras" then
            if ns.Auras and type(ns.Auras.ProbeLines) == "function" then
                for _, line in ipairs(ns.Auras.ProbeLines()) do print(line) end
            else
                print("Auras file not loaded.")
            end
        elseif cmd == "layers" then
            ns.dumpLayers()
        elseif cmd == "debug" then
            ns._settings().debug = not ns._settings().debug
            print("Debug " .. (ns._settings().debug and "ON" or "OFF") .. ".")
        elseif cmd == "help" then
            print(BIT.L("/upt castpred - open the settings; line - toggle the marker; talents - what the talent tree "
                .. "answers; auras - what buffs/debuffs are readable; learned - what the hits taught; census - read the whole talent tree into the saved settings (census clear removes it); reset - forget learned factors; debug - echo the trace log"))
        else
            print("CastPrediction: /upt castpred [line|talents|auras|learned|census|census clear|reset|debug|layers]")
        end
    end)
end

-- What spell is on the player's cast bar right now (diagnostics).
local function probeSpellID()
    if type(UnitChannelInfo) == "function" then
        local ok, _, _, _, _, _, _, _, spellID = pcall(UnitChannelInfo, "player")
        if ok and number(spellID) then return spellID, true end
    end
    if type(UnitCastingInfo) == "function" then
        local ok, _, _, _, _, _, _, _, _, spellID = pcall(UnitCastingInfo, "player")
        if ok then return number(spellID), false end
    end
end

if BIT.RegisterCommand then
    BIT.RegisterCommand("castprobe", function()
        local spellID, channel = probeSpellID()
        if not spellID then
            print("No spell is being cast right now.")
            return
        end
        local view = buildView(spellID, channel)
        local name = spellName(spellID) or "?"
        if not view then
            print(string.format("%s (id %d): no readable damage description for this cast.", name, spellID))
            return
        end
        local prediction = predictionFor(view, spellID)
        print(string.format("%s (id %d): %d-%d %s%s; showing %d%s", name, spellID, math.floor(view.min + 0.5),
            math.floor(view.max + 0.5), tostring(view.school),
            view.weapon and " (from weapon)" or (view.estimated and " (with spell power)" or ""),
            math.floor(prediction.value + 0.5),
            prediction.samples and ("; factor from " .. prediction.samples .. " hit(s)") or ""))
    end)
end
