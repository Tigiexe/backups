-- LFGForever -- core/filterpanel_playerclass.lua
--
-- The "Find players by class" section: one checkbox per class, four to a
-- row, with Unselect all and Select all in the two cells right of the last
-- class. The boxes select which classes of solo players the list shows;
-- every class is ticked at first. The list applies them (core/listpanel.lua),
-- from what Search sends.
--
-- A BUILDER: core/filterpanel.lua calls LFGF.BuildPlayerClassSection once the
-- players section exists, stacks the section with the rest, and still owns
-- what Search sends and what ApplyFilters restores (both read
-- panel.PlayerClassChecks). This file owns the rows, the boxes and the two
-- links.
--
-- THE SAVED FORMAT: playerClasses = { WARRIOR = bool, ... }, every class
-- named, the format every saved filter (the Filters tab, My filters) already
-- holds, so each restores as it was.
-- .claude/rules/player-class-filter.md
local _, LFGF = ...
-- Every word this file shows, from core/locale.lua (loaded first).
local L = LFGF.L
-- The section builder and the grid it shares (core/filterpanel_shared.lua,
-- loaded first).
local Shared = LFGF.FilterShared

-- Four to a row: nine classes make two full rows and Hunter alone on the
-- third, which leaves the two cells after it for the links.
local CLASSES_PER_ROW = 4

--- Every class the client has, as grid rows of four, in CLASS_SORT_ORDER.
---
--- CLASS_SORT_ORDER is the order AND the membership, and on camelot it is the
--- vanilla nine (Camelot/Constants.lua:1-11). Taking it from the client keeps
--- Death Knights and the rest out with no per-class decision here, and it is
--- the list Blizzard builds its class-icon atlases from, so every entry has an
--- icon (LFGF.ClassIconAtlas, core/main.lua).
---
--- Each cell is what Shared.BuildRoleCheckSection builds a box from: `field`
--- is the class token the record and the list key by, `label` the class name
--- (core/locale.lua's, which a language pack may replace). A FRESH table every
--- call: core/filterpanel.lua measures it and builds from it.
function LFGF.PlayerClassRows()
	local rows = {}
	for index, classFilename in ipairs(CLASS_SORT_ORDER) do
		if index % CLASSES_PER_ROW == 1 then
			table.insert(rows, {})
		end
		table.insert(rows[#rows], {
			set = "classes",
			field = classFilename,
			atlas = LFGF.ClassIconAtlas(classFilename),
			label = L["CLASS_" .. classFilename],
		})
	end
	return rows
end

--- Build the section, with its boxes and links, and publish both on the panel.
--- Returns the section; core/filterpanel.lua stacks it.
---
--- ALL TICKED at build: every class ticked means "show everyone", the right
--- start for a filter nobody has touched. Collapse key "classes", the key a
--- saved collapse of this section already carries.
---
--- THE LINKS ARE PLACED FROM THE ROWS, not from a fixed cell: the first free
--- cell of the last row, then the next. Nine over four leaves three spare
--- cells, so a client with a different class list moves the links rather than
--- stranding them; a spec holds that a shorter list moves them too. Each link
--- is centred in its row's band, as the 32-tall box beside it is, and nudged
--- in by the shared label inset (Shared.ROW_LABEL_INSET_X), so its word starts
--- where every label in the grid starts.
---
--- THE LINKS WALK panel.PlayerClassChecks AND NOTHING ELSE: neither the role
--- boxes nor the group boxes. Neither link searches or saves; only Search
--- does, as for a box click.
function LFGF.BuildPlayerClassSection(panel)
	local rows = panel.Layout.classRows
	local columnWidth = panel.Layout.playerColumn
	local section, checks = Shared.BuildRoleCheckSection(panel, L.CLASS_SECTION_TITLE,
		rows, true, columnWidth, "classes")
	panel.PlayerClassChecks = checks.classes

	local lastRow = #rows
	local firstFreeColumn = #rows[lastRow] + 1

	local function BuildLink(column, label, checked)
		local link = LFGF.CreateRowLink(section.Content, label)
		local x, y = Shared.GridCell(column, lastRow, columnWidth)
		link:SetPoint("TOPLEFT", section.Content, "TOPLEFT", x + Shared.ROW_LABEL_INSET_X,
			y - (Shared.ROLE_ROW_HEIGHT - link:GetHeight()) / 2)
		link:SetScript("OnClick", function()
			LFGF.PlayClick()
			for _, check in ipairs(panel.PlayerClassChecks) do
				check:SetChecked(checked)
			end
		end)
		return link
	end

	panel.UnselectAllClasses = BuildLink(firstFreeColumn, L.UNSELECT_ALL, false)
	panel.SelectAllClasses = BuildLink(firstFreeColumn + 1, L.SELECT_ALL, true)

	-- What the collapsed section's warning asks (Shared.UpdateSectionWarning):
	-- whether the boxes narrow anything. None ticked narrows nothing, as every
	-- class ticked does: the list treats an empty set as no filter
	-- (SoloMatchesClassFilter, core/listpanel.lua).
	function section:IsAtDefaults()
		local ticked = 0
		for _, check in ipairs(self.FilterChecks) do
			if check:GetChecked() then
				ticked = ticked + 1
			end
		end
		return ticked == 0 or ticked == #self.FilterChecks
	end

	return section
end
