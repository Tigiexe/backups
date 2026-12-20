# Changelog

## 3.8.0

- New: a search box at the top of the activity list in Dungeons, while "Show all level activities" is on. Start typing as soon as the list opens: it shows only the dungeons whose name contains what you type, plus every dungeon you have ticked, in one list. "No results found" means nothing matches. Enter keeps the list open, Escape closes it, and the x clears the box. The box is empty again each time you open the list.
- Changed: LFG Forever remembers Compact mode for each character. After a /reload or a new login the window opens compact or full, as that character left it.
- Changed: Reset in "Window position and size" (and the settings page's Defaults) now also brings the window out of Compact mode.
- Changed: the Raid manager's Raid groups grid has no Bench any more. When your raid has more players than the Raid size you picked, the ones who don't fit are counted on a line under the groups, "2 players are not visible due to the raid size."; hover it to see who they are. They stay out until you pick a bigger Raid size, load a template or press Reset raid, even if a place frees up. A player you had put on the bench is left out the same way.
- New: "Apply groups", a button in the Raid manager's Raid controls, right of Send loot rules. It lights up while anyone in your raid is in another group than the Raid groups grid shows them in; click it and LFG Forever moves everyone into their group, one player at a time. Players the grid has no place for go to the groups after the grid's. The grid itself never follows the raid: moving someone in Blizzard's raid window changes nothing on the grid until you press Apply groups. Only the raid leader or an assistant can use it. It is greyed while you, or anyone in the raid, is in combat; hover it to see why.

## 3.7.0

- Changed: Player class is back to nine checkboxes, in their own section, Find players by class. Players liked them better than the dropdown.
- New: "Enable advanced messaging", the last row of the Whispers section in LFG Forever's settings, off by default. Turn it on to show the two boxes under Playstyle and Languages on the Filters tab; text you type there is added to the end of your Ask to Join and Invite whispers, as before.
- Changed: the two "Add to ... whisper" boxes on the Filters tab are now hidden until you turn on Enable advanced messaging, and nothing is added to your whispers while it is off. Turning it off empties both boxes.
- New: "Dungeon distance" in the Filters tab's Find players section, under Player level range. Pick "Near the dungeon", "Within 3 zones" or "Same continent" to show only players that close to the dungeon's entrance, counted in zones along land borders. The dungeon is the one you listed for, else the activities you ticked, else the one each player listed for. A capital counts as its zone (Orgrimmar as Durotar), and a player inside a dungeon counts as at its entrance. Players whose location is unknown stay shown, and groups are not affected. "Anywhere", the default, shows everyone.
- Changed: the full LFG Forever window opens taller again (it was 610), so the class section and Dungeon distance fit: 692 tall, or 728 with Enable advanced messaging on. Compact mode can still be made as short as 610. A window you made taller keeps its size.
- Changed: %dungeon_en% now knows Hyjal Summit and The Barrow Deeps.

## 3.6.0

- New: "Hide this player" and "Hide this group", the last entry of the right-click menu in the LFG list. Click it and that player or group leaves the list at once and stays out of every search, in every category, until your next /reload or logout. A player is hidden by name, so they stay hidden when they list again, but a group they lead still shows. A group stays hidden even if its leader changes, but a new group by the same leader still shows. Your own listing is never hidden.
- New: "View character armory" in the right-click menu of the LFG list, the Whispers tab and the Player ratings tab, right before Rate a player. It opens a popup with a link to that player's page on Blizzard's armory site, selected and ready to copy with Ctrl+C, so you can paste it into your browser. For a group in the LFG list it links the group's leader.
- Changed: the right-click menu in the LFG list no longer has "Report Group". "Report Advertisement" is now its only report entry, in groups and players alike, and also while a boss fight hides the leader's name.
- Changed: while the Raid manager is ON, the + button's invite whisper ends with your loot rules only. The text in the Filters tab's "Add to Invite whisper" box is no longer added to it then, even with no loot rule ticked; it is added again once the Raid manager is OFF. The "Add to Ask to Join whisper" box works as before.
- New: "Armory region", under Miscellaneous in LFG Forever's settings, right after Enable chat messages: which armory the link goes to. Auto, the default, uses your game's region; pick Americas, Europe, Korea or Taiwan if Auto gets it wrong.

## 3.5.0

- Changed: in the Filters tab's "Find players" section, Player class and Player level range have swapped places. Player class now sits right under the role boxes, and Player level range under it. Both work as before.

## 3.4.0

- Changed: in the Filters tab's "Find groups by role" section, the two class dropdowns have swapped places. "Has class" (it said "Show groups with...") now sits right after Has healer, and "No groups with..." is under it. Both work as before, and their tooltips are unchanged.
- Changed: the Raid manager tab no longer says it is an experimental feature.
- Changed: in the Filters tab, the nine class boxes of "Find players by class" are now one "Player class" dropdown, right under Player level range, in the section now called "Find players". It works like the group class dropdowns: Select all and Unselect all at the top, then each class. It says "All" while every class is picked, "Only Mage or Warlock" for up to three classes, "No Mage" for all but up to three, and "4 selected" in between; its tooltip names the classes. Your saved filters and My filters keep their classes.
- Changed: the Filters tab's "Find groups by role" section is now called "Find groups", like "Find players" under it.
- Changed: in LFG Forever's settings, Whisper log size and the two auto-whispers with their messages now sit under a "Whispers" header at the top of the page, like Search and Raid manager below them. Nothing else about them changed.
- Changed: in LFG Forever's settings, the player ratings rows have a section of their own, "Player ratings", right after Raid manager: the on/off checkbox, now called "Enable player ratings", then "Ask for a note when rating" and "Player ratings and notes". They are no longer under Miscellaneous. Your choices are kept.
- New: "Player ratings and notes", in LFG Forever's settings, the last row of the new Player ratings section. Its Reset button asks "Delete all player ratings and notes?" and says how many of each you have; Okay deletes every rating and every note you gave to other players, for all your characters, and says so in chat. Cancel keeps them. It can't be undone. The settings page's Defaults button still keeps your ratings and notes.
- Changed: the LFG Forever window can now be made shorter: it opens 610 tall (it was 692) and can be dragged down to that, in the full window and in Compact mode. The Filters tab still fits, with room for more. A window you made bigger keeps its size.
- New: "Rate a player" at the end of the right-click menu in the LFG list, the Whispers tab and the Player ratings tab, in place of "Set Note". It opens one popup with the player's three rating stars and your note about them: click a star to pick a rating, write a note if you like, and press Okay to save both. Cancel saves nothing. For a group in the LFG list it rates the group's leader. A star clicked on the Player ratings tab still saves at once, and with "Ask for a note when rating" on, the same popup then opens with that rating already lit.
- Changed: the LFG list now moves a player as soon as you rate them, clear their rating, reset all ratings or switch player ratings on or off, without a new search. A player you give 1 star drops to the bottom at once. Collapsed lists stay collapsed, and the list keeps its scroll.

## 2.12.0

- New: "Enable chat messages", under Miscellaneous in LFG Forever's settings, right after Show minimap button. On by default; untick it and LFG Forever writes nothing in your chat, not even the load message. Whispers, Auto-respond replies and loot rules you send to other players are still sent.
- New: "Add to whispers", two text boxes on their own row in the Filters tab's Miscellaneous section: the one under Playstyle for your Ask to Join whisper, the one under Languages for your Invite whisper. What you type in a box is added to the end of that whisper, for example "Already have cape", after a full stop when your message ends without punctuation: "...Inv please to Scholomance. Already have cape". Hover a box to see your own message with an example at its end. It is only for now: both boxes empty after a /reload or logout, and when you click Reset filters. The text is only added to a whisper LFG Forever sends anyway, never sent on its own, and when the whisper and your text are too long for one chat message together, Ask to Join opens an empty whisper to the leader and Invite only invites, as with a message that is too long. The LFG Forever window is a little taller to fit the row.
- New: "Role" in "Sort players by", under Search in LFG Forever's settings, orders the Players list by role: tanks at the top, then healers, then damage. A player who signed up for several roles goes with the first of tank, healer, damage, so a tank who also deals damage is with the tanks. Your own listing, friends, 3-star players and guild members still come first, each sorted by role, and the Groups list stays newest first.
- New: "Set role to Tank" (or Healer, or Damage) at the top of a Raid groups cell's menu, when the player sitting there has the wrong role for the cell but the right class. Click it to set their role in your group to the cell's role, as dragging them back onto their own cell does, and their red border goes away once the game has set it. It is also offered for a player with no role yet. It is not offered when the player's class does not fit the cell either, on an Any cell, or when you are not in a group. In combat or during a boss fight the role is set as soon as both are over, with a line in chat saying so. As with a drag, the game sets another player's role only when you are the group's leader or an assistant.
- Changed: hovering the Raid manager's Auto-response now says that it is added to invites and sent as a reply to whispers only while Raid manager is ON.
- Fixed: the Raid manager's %wanted% could name the same class twice, for example "druid dps and rogue/druid dps" when one empty cell wanted a Druid and another a Rogue or Druid. Now each class is named once for each role: "rogue/druid dps". A class that an Any cell wants is named once for every role ("druid", not "druid tank, druid dps and druid"), and a class covers its talent trees on the same role ("priest healer", not "priest healer and holy priest"). The same class on two roles is still named for each: "druid tank and druid dps".

## 2.11.0

- Fixed: an invite whisper from the + button too long for one chat message (for example with many dungeons ticked) caused a Lua error after the invite. Now the player is invited and no whisper is sent.
- Fixed: an Ask to Join message too long for one chat message (possible in languages whose letters take more room, such as Cyrillic: about 130 letters) caused a Lua error and sent nothing. Now Ask to Join opens a whisper to the leader for you to type in, as it does with an empty message.
- Fixed: during a boss fight, right-clicking a player or group in the LFG list caused errors ("attempt to perform numeric conversion on a secret number value", then Menu.lua:2023 on every click) and stopped raid marks from working until the menu was closed with Escape. The game hides group listings from addons during boss fights, so the list now shows "Listings are hidden during boss fights. Click Search after the fight." instead of rows; click Search after the fight to see them again.
- Changed: the category and the activities you pick in the search row are now remembered for each character, after a /reload or logout too. A dungeon you no longer have the level for is unticked when they come back, with a line in chat. The settings page's Defaults button forgets them.
- Changed: "Ask for a note when rating" is now on from the start for new installs, so rating a player with the stars opens the note box for them. If you already had LFG Forever, the setting stays as it was; you can turn it on under Miscellaneous in LFG Forever's settings.
- Changed: for a 40-player raid listing, "Healer role available" now counts 8 healers (it was 6), and "Damage role available" 29 dps (it was 31). The Raid manager uses the same numbers.
- New: a Raid manager tab, the fourth tab beside Filters, Whispers and Player ratings, where a raid leader will plan and manage a raid. It has three sections, Raid controls (the Raid manager ON / OFF button, Send loot rules, My templates and Reset raid, below), Raid settings (the loot rules, below) and Raid groups (the grid, below), which you can collapse like the filter sections. It looks and works the same for every player, whether or not you lead the group. To hide the tab, turn off "Enable Raid manager" in the new Raid manager section of LFG Forever's settings.
- New: loot rules in the Raid manager's Raid settings: tick MS>OS (main spec over off spec, ticked from the start), Soft reserve, Hard reserve and Loot council; hover one to see what it means. Ticking Soft reserve adds two rows, "Reserves per player" to pick how many items each player may soft reserve (1 to 10, 2 at first) and "Soft reserve link" to paste the raid's link from a site such as softres.it; ticking Hard reserve adds "Hard reserved items" to type them; ticking Loot council adds "Loot council rules" to type your council's rules. The rows' labels sit in one column with their fields lined up beside them, and clicking a checkbox's words ticks it too. Your loot rules are saved for each character and in your templates; Reset raid and the settings page's Defaults button put them back to the start. While Raid settings is collapsed, a warning triangle beside its title says the loot rules still apply whenever a checkbox differs from the start.
- New: an Auto-response in the Raid manager's Raid settings, the last row, for the message you advertise your raid with. It starts as "Need %wanted%. Loot: %loot_rules%", and you can change it (up to 255 characters, one chat message); it is saved for each character and in your templates. Hover the "?" after it for the list of words it fills in: %wanted% (who the raid still needs, from the empty cells of Raid groups, such as "tank, resto shaman and mage", or "none" when every cell is filled), %loot_rules% (the ticked loot rules, such as "2 SR, HR: Onslaught Girdle, MS>OS"), %sr_number%, %sr_link% and %hr_items%. Hover the message to see it filled in; if it would be longer than one chat message, %wanted% lists roles only, and the hover says so in red. Click Copy at the end of the row to get the filled-in message in a box, ready to copy with Ctrl+C.
- New: a "Raid manager: OFF" button in the Raid manager's Raid controls. Click it to turn it ON (the button turns green and reads "Raid manager: ON"): everyone who whispers you then gets your Auto-response back, filled in, once per player, and again after your Auto-response changes (for example after you move players in Raid groups or change 2 SR to 3 SR). Click it again to turn it OFF. If you leave it ON, it is ON again after a /reload or the next login on that character while your Group Finder listing is still up, with a line in chat saying so; it forgets who it already answered whenever it turns OFF and at every /reload. Whispers that arrive during a boss fight, or while the game hides chat from addons, get no reply, not later either. While your Auto-response is empty or too long for one chat message, it sends nothing and says so in chat. It turns itself OFF, with a line in chat saying why, when your raid fills up, when your Group Finder listing ends, or when you use Reset raid, a template or the settings page's Defaults button; turning off "Enable Raid manager" turns it OFF too, with no line. While it is ON, the whisper the + button in the players list sends after an invite also ends with your loot rules, for example "Hey! Want to join Scholomance? 2 SR, MS>OS" (as a second whisper when both are too long for one chat message). While it is ON, a pulsing green "Raid manager: ON" sits at the top of the LFG Forever window, beside the arrow left of the Filters tab, so you never forget it is on; click it to open the Raid manager at its ON / OFF button.
- New: Send loot rules, a button beside the Raid manager ON / OFF button in the Raid manager's Raid controls. Click it to post your loot rules in raid chat (in a raid) or party chat (in a party), for example "2 SR https://softres.it/raid/abc. HR: Onslaught Girdle. Officers decide. MS>OS". Each part shows only while its rule is ticked in Raid settings, and Hard reserve and Loot council only with text in their box. Hover the button to see the message before you send it. A message longer than one chat message is sent as several. When you are not in a group, have nothing ticked, or are in a boss fight, it sends nothing and says why in chat. After a send the button waits 2 seconds before it can be clicked again.
- New: on the Raid manager tab, "My templates", "Save new template" and "Reset raid" on the Raid controls title line, working like My filters, Save new filter and Reset filters on the Filters tab. A template is saved for your whole account; Reset raid asks before it puts Raid settings and Raid groups back to their defaults, and keeps your templates. The settings page's Defaults button deletes your templates, as it deletes My filters.
- New: the Raid groups grid on the Raid manager tab: your raid plan as groups of five, four across, for 5, 10, 20 or 40 players. Pick the size with "Raid size", the first row of Raid settings; "Auto", the start, takes the size of the dungeon or raid in your Group Finder listing, keeps your last listing's size once the listing ends, and is 5 if you have never listed. The size you pick is saved for each character and in your templates. A new size places everyone again by its cells, players on the bench included: players with a role first, each in the cell that fits them best, then the free cells, then the bench, so a party grown into a 10-player raid gets its 10-player cells without red borders. Each cell wants one role (or Any), and can want any classes or talent trees too: click a cell, with either mouse button, to choose. Picking a talent tree of another role changes the cell's role, so a Holy Priest turns a Damage cell into a Healer cell; trees of two roles make it Any. By default the tanks come first, then the healers, then damage, so a 10-player plan has both healers in group 1 under the two tanks. Players fill the cells that fit them as they join, each shown by first name (the full name is in the tooltip); a player whose class or role does not match their cell gets a red border, and while Raid groups is collapsed a warning triangle beside its title says some players don't fit; drag a player's box (the cursor turns into a move arrow while you drag) to another cell, onto someone to swap, or to the bench under the groups, and they stay there until the grid's size changes. Dropping a player on a Tank, Healer or Damage cell (their own cell too), or changing the role of the cell they sit in, sets their role in your group to that role, as the Set Role entry of their right-click menu does (in combat or during a boss fight, as soon as both are over); the game allows that only to the group's leader or an assistant, or for your own role. Nobody is moved between groups in the real raid. The cells are saved for each character and in your templates. Where each player sits is saved for each character and kept through a /reload, a logout and a loading screen, even while the game shows your group half loaded; a player loses their place when they leave your group, or when they are not in it once your group has loaded after a /reload. When you leave the group, the whole plan is cleared.

## 2.10.0

- New: player notes. Right-click a player on the Player ratings tab, the Whispers tab or in the LFG list and pick "Set Note" to write a private note about them (for a group's listing, about its leader). The note shows in that player's tooltip in all three places, and is saved for your whole account, like the ratings. Clearing a rating keeps the note; empty the box to delete it.
- New: "Ask for a note when rating" under Miscellaneous in LFG Forever's settings, off by default. Turn it on, and rating a player with the stars opens the note box for them right away.
- Changed: "Set Note" on the Player ratings tab now writes LFG Forever's own note, for every player, instead of opening Blizzard's Recent Allies note (which only pinned allies could have). A note you set in Blizzard's Friends > Recent Allies still shows in the tab's tooltip.
- New: "Copy Character Name" in the Whispers tab's right-click menu works now. It used to be greyed out, because addons cannot write to the clipboard; now it opens a small window with the player's name already selected, so you can press Ctrl+C to copy it.

## 2.9.0

- New: a Portuguese language pack, "LFG Forever - Language Pack Portuguese", in Portuguese as written in Brazil. It works like the other language packs: install and enable it, and LFG Forever is in Portuguese after the next reload.
- Changed: "Show groups with..." now names the class you picked in the singular: "Has Warlock" instead of "With Warlocks", and "Has 2 classes" for more. Its tooltip is unchanged.
- New: "Suggest Invite" in the right-click menu of a player's listing in the LFG list. In a party you do not lead, it takes the place of the greyed-out Group Invite and asks your leader to invite that player, like Blizzard's own player menus do. If your party is full, it says "Your party is full." instead.

## 2.8.0

- New: "Show groups with..." under "No groups with..." in the Groups filters. Pick classes in it, and Search shows only groups that have a player of every class you picked: Mage and Warlock shows groups with both a Mage and a Warlock. A group whose members' classes have not loaded yet is left out until the next Search. Picking every class, or none, shows every group.
- Changed: the window is a little taller (656 instead of 620) to fit the new row, in Compact mode too.

## 2.7.0

- New: with Blizzard's Gamepad UI (Beta) on, LFG Forever's window works with the controller like Blizzard's own windows: the D-pad moves the highlight over its buttons, A presses, B closes it. In combat the controller stays on the game. Known issue in Blizzard's Gamepad UI: after you use one of LFG Forever's dropdowns or right-click menus, closing the window, or entering combat with it open, can show an error saying LFG Forever was blocked from an action. A /reload clears it until the next time.
- Fixed: "Tank role available", "Healer role available" and "Damage role available" now count what a group of its size still needs, not a 5-player party: 2 tanks, 2 healers and 6 dps in a 10-player dungeon such as Upper Blackrock Spire, 2 / 4 / 14 in a 20-player raid, and 3 / 6 / 31 in a 40-player raid. A group with 1 of its 2 tanks now shows under both "Tank role available" and "Has tank".

## 2.6.0

- New: Compact mode. Click the arrow left of the Filters tab to hide the filters, whispers and player ratings and make the window narrower; Category, Activity and Search move above the list. Your filters still apply, and a warning triangle beside the arrow says so while any filter is set. Click the arrow again to bring everything back. Each mode keeps its own size, and the window opens in full again after a /reload.
- New: every listing's details text now shows on a line of its own in the LFG list, after a note icon, in dungeons, raids and battlegrounds too, not only in Quests & Zones. To keep the list shorter, turn off "Show listing notes" under Search in LFG Forever's settings. The change shows on your next search.
- Changed: Location on the Whispers tab now shows where the player is, right in its place: click it, and after a moment it shows their zone, or "Not found" if they are offline. Click the zone to look again. No chat box opens any more, it works in combat, and it no longer pauses the Invite and Ask to Join buttons.

## 2.5.0

- New: when you click List Self, List Group or Update on Blizzard's Create Listing tab, LFG Forever opens on your listing and shows the groups and players for it, and Blizzard's window closes. In combat Blizzard's window cannot be closed by an addon, so both stay open.
- Fixed: the red x on your own listing in LFG Forever's list could show an "action blocked" error after you listed in combat. The x now only delists, with no error, and your listing then leaves the list.

## 2.4.0

- New: favorite dungeons and raids. Hover a row in the activity dropdown and click the star at its end. Your favorites are listed first the next time you open it, even when they are outside your level, and each character keeps its own.
- Changed: at level 60 the activity dropdown lists activities by name, like Blizzard's Group Finder. Below 60 it still lists the highest level first, and your favorites still come first.
- Changed: the sentence about language packs is now the last line of the settings page.
- Changed: your filters are now saved per character. Each character keeps its own filter boxes, level range and collapsed sections. The first time a character logs in after this update, it starts with the filters you had before. My filters is still shared by all your characters.

## 2.3.0

- New: `%dungeon%` and `%dungeon_en%` in the Ask to Join message name the group's dungeon: the ones you ticked in the activity filter, or all of the group's, at most 3. The default message now ends "Inv please to %dungeon_en%", so if you never changed your message, Ask to Join names the dungeon in English.
- Fixed: listed in Quests & Zones, Invite no longer whispers a list of every zone. It only invites.

## 2.2.0

- New: Quests & Zones listings in the LFG list show the group's details on a line of their own, after a note icon.
- New: `%dungeon_en%` in the Invite message names the dungeon or raid in English, whatever your game's language. The default message now uses it, so if you never changed your message, Invite whispers dungeon names in English. `%dungeon%` still uses your game's language.

## 2.1.0

- New: a Search key. Bind it under LFG Forever in Options > Keybindings; if LFG Forever is closed, it opens first.
- Changed: saving a filter under a name you already use now overwrites it, after a red warning, instead of greying out Okay.
- Changed: sharper Player ratings stars, and more room around the Player ratings tab's name.
- Changed: the Languages filter can always be opened, and locked languages say Blizzard locks them.
- Fixed: a dungeon ticked in the activity filter stayed in your searches after you outlevelled it. It is now unticked, with a line in chat.

## 1.5.0

- New: Player ratings, a new tab that lists the players you recently played with. Rate each one 1 to 3 stars.
  - Rated players are marked red, silver or green in the LFG list and the Whispers tab, and players you rated 1 star go to the bottom of the list.
  - A line in chat warns you when a player you rated 1 star joins your party.
  - On by default. You can turn it off under Miscellaneous in the settings.
- New: Add WoW Friend in the right-click menu of a whisper or an ally.
- Changed: your friends now come before your guild members in the LFG list.

## 1.4.0

- New: once you click Ask to Join on a group, its button gets a small green check and says "Ask to join again", so you can see which groups you've already asked. The mark stays until you reload or log out. Translated in every language pack.

## 1.3.0

- New: a "Report a bug" button at the top right of the LFG Forever window, under the title. Click it to get the Discord link, the same one the Discord button in the settings opens. Translated in every language pack.

## 1.2.0

- Fixed: scrolling up in the Whispers tab to read older whispers no longer jumps back to the newest one when a whisper arrives. Scroll back down to the bottom and the list follows new whispers again. Switching to the Filters tab, or closing LFG Forever, brings the list back to the newest whisper.

## 1.1.0

- New: hover the Groups or Players header in the list to see what a click does: "Collapse the Groups list" or "Collapse the Players list" while the list is open, "Expand the Groups list" or "Expand the Players list" while it is collapsed. Translated in every language pack.
- Changed: on a player's row, the level now sits right after the name, without the gap there was before.
- Changed: long names in the list are cut a little shorter, as Blizzard's own Group Finder now does, and shorter still on a listing that shows the newcomer icon, so the icon keeps its room.

## 0.33.0 (beta)

- New: a Simplified Chinese language pack, "LFG Forever - Language Pack Chinese Simplified". It works like the other language packs: install and enable it, and LFG Forever is in Simplified Chinese after the next reload.
- New: the settings page now says where to get LFG Forever in other languages: each language is a separate addon on CurseForge, for example "LFG Forever - Language Pack Korean". You'll find it under Miscellaneous, above the Discord link.

## 0.32.0 (beta)

- New: a Traditional Chinese language pack, "LFG Forever - Language Pack Chinese Traditional". It works like the other language packs: install and enable it, and LFG Forever is in Traditional Chinese after the next reload.

## 0.31.0 (beta)

- New: a French language pack, "LFG Forever - Language Pack French". It works like the other language packs: install and enable it, and LFG Forever is in French after the next reload.

## 0.30.0 (beta)

- New: a German language pack, "LFG Forever - Language Pack German". It works like the other language packs: install and enable it, and LFG Forever is in German after the next reload.

## 0.29.0 (beta)

- New: a class filter for groups, in the last spot of "Find groups by role". Pick classes in its dropdown, for example Mage and Warlock, and click Search: groups that already have a player of one of those classes are hidden. Players listed on their own and your own group are not affected. It is saved with your filters and in My filters, and Reset filters clears it.
- Changed: the Languages dropdown's first two rows now read "Select all" and "Unselect all", the same words as the class filter's links. They said "Check All" and "Uncheck All" before.

## 0.28.0 (beta)

- Fixed: after you opened LFG Forever's settings, changing any key in Blizzard's Keybindings during combat was blocked ("Interface action failed because of an AddOn") until you reloaded.
- Fixed: after you typed in the Options search box, changing any key in Blizzard's Keybindings during combat was blocked until you reloaded.
- Changed: "Open LFG Forever" in LFG Forever's settings is now a Keybindings button. It opens Blizzard's Keybindings page at the LFG Forever section, where you set the key.
- Changed: the Options search box no longer finds LFG Forever's "Found a bug or have an idea?", "Window position and size" and "Open LFG Forever" rows by their names. This keeps LFG Forever's text out of Blizzard's settings search, which could cause the same kind of error.

## 0.27.0 (beta)

- New: a "Sort players by" setting, under Search in LFG Forever's settings (Options > AddOns > LFG Forever), chooses the order of the Players list: newest listings first (as before), oldest listings first, highest level, lowest level, or by class. Your own listing still comes first, then guild members and friends. The Groups list stays newest first.

## 0.26.0 (beta)

- New: a Spanish language pack, "LFG Forever - Language Pack Spanish", in Spanish as written in Spain. It works like the Ukrainian and Czech ones: install and enable it, and LFG Forever is in Spanish after the next reload.
- New: a Korean language pack, "LFG Forever - Language Pack Korean". It works the same way: install and enable it, and LFG Forever is in Korean after the next reload.
- Fixed: the players list's "No groups found" notice, and the Whispers tab's "No whispers yet", wrap onto a second line when a language pack makes them longer, instead of running out of the list.

## 0.25.0 (beta)

- New: a Languages filter in the Filters tab's Miscellaneous section, beside Playstyle. Until now LFG Forever, like Blizzard's Group Finder, only ever found groups and players in your game's language. Tick more languages, or Check All, and click Search to find theirs too; your own language is always included. It is saved with your filters and in My filters.
- Changed: if a search gets no answer within 15 seconds, LFG Forever gives up so you can search again, and the list says "Search Failed. Please wait a moment and try again." It now says this too when the game reports a failed search; it said "No groups found" before.

## 0.24.0 (beta)

- Fixed: the minimap button no longer misplaces itself if its saved position is corrupt.
- Changed: internal cleanup; nothing else should look or behave differently.

## 0.23.0 (beta)

- Changed: players and groups are listed newest first, so the list stays steady between searches. Your own listing still comes first, then guildmates and friends.
- Fixed: a group you report from the players list now disappears from it, as it does in Blizzard's Group Finder.

## 0.22.0 (beta)

- New: a Playstyle filter in the Filters tab's Miscellaneous section. Tick the playstyles you want (Learning, Relaxed, Competitive, Carry Offered) and click Search: players and groups with other playstyles are hidden. It says All while every playstyle (or none) is ticked, and is saved with your filters and in My filters. Listings with no playstyle are always shown.
- New: click a filter section's title to collapse or expand it; the + or - at its left shows which. A collapsed section's filters still apply, and LFG Forever remembers which sections you collapsed. Defaults (Options > AddOns > LFG Forever) expands them all again.
- New: a collapsed filter section shows a warning icon beside its title when its filters are changed from the defaults; they still apply to your search. Hover it for details.
- Changed: the window is a little taller to make room for a new Miscellaneous section on the Filters tab, where upcoming filters will go. If you had made the window taller than before but not as tall as the new size, it opens at the new height and keeps your width.
- Changed: the tooltips that say why Role Check, Save new filter or the save popup's Okay is unavailable now have a title, matching LFG Forever's other tooltips.

## 0.21.0 (beta)

- Fixed: a rare Lua error in the activity dropdown when the game stopped describing the one activity you had ticked. The dropdown now shows "1 activity selected" instead.
- Fixed: a rare Lua error when hovering a players-list row whose leader the game had not named yet.
- Changed: "Mark friends" is no longer experimental: it is confirmed working, and it is now on for new installs. If you already had it off, tick it under Options > AddOns > LFG Forever > Search to see your WoW and Battle.net friends marked.

## 0.20.0 (beta)

- New: %role% in the Ask to Join message becomes the roles you selected in Blizzard's Group Finder: "tank", "heal", "dps", or "tank or dps" for two. Add it to your message yourself, for example "Hi! I am a %talents% %role% %class%, %level%. Inv please"; the default message is unchanged.
- New: a "?" beside each Message box in the settings lists the placeholders that message understands.
- New: a key binding, "Open LFG Forever", opens and closes the window like /lfg. Set it in Options > Keybindings, in the LFG Forever section, or in LFG Forever's own settings (Options > AddOns > LFG Forever > Miscellaneous). No key is bound until you pick one.

## 0.19.0 (beta)

- New: a gear at the right end of the search row, after Role Check, opens LFG Forever's settings (Options > AddOns > LFG Forever). In combat the game does not allow it, and a chat line says so.
- New: the Search button shows "Search Again" when you hover it, as the search button on Blizzard's Group Finder does.

## 0.18.0 (beta)

- The Czech language pack is written without diacritics, so every word shows (some letters were drawn as boxes).

## 0.17.0 (beta)

- New: a Czech language pack, "LFG Forever - Language Pack Czech". It works like the Ukrainian one: install and enable it, and LFG Forever is in Czech after the next reload.

## 0.16.0 (beta)

- New: LFG Forever can be translated by language packs, separate addons such as "LFG Forever - Language Pack Ukrainian". Install and enable a pack, and LFG Forever shows its words after the next reload; disable it to go back to English. If more than one pack is enabled, the first one in the AddOns list is used. Nothing changes without a pack: every word is the same as before. Whispers sent to other players stay in English in every language, and dungeon, zone and category names stay in your game's language.
- Changed: the filters column gets wider by itself if a language pack's words would not fit. In English it is the same as before.

## 0.15.0 (beta)

- New: the LFG Forever window can be made bigger. Drag the grip in its bottom-right corner; the top-left corner stays where it is. The players list gets all the extra room, and the filters keep their width. The window cannot be made smaller than it opens by default. The size is remembered for all your characters. On a smaller screen, a big window is scaled down to fit. Reset window position and size in the settings (Options > AddOns > LFG Forever) puts it back.
- Changed: the invite whisper now names a dungeon even when you have no listing. With no listing, %dungeon% becomes the activities ticked in the activity filter, all of them, as with a listing ("Deadmines", "Deadmines or Wailing Caverns"). You don't need to click Search first. With nothing ticked, the player is only invited, as before. Your listing, when you have one, still comes first, whatever is ticked. As before, only a player in no group or a group leader whispers; an assistant only invites.

## 0.14.0 (beta)

- Changed: the activity dropdown lists dungeons in the order of Blizzard's own Listing tab (where you post a group), rather than its Browse tab's. Within each group, higher-level dungeons now come first: by the game's own order, then the highest level cap (dungeons with no cap first), then the highest minimum level, then by name. The groups themselves keep their order, and so does the invite whisper's list of dungeons.
- Changed: LFG Forever no longer copies the Ask to Join message you had before 0.11.0 (when it was shared by all your characters) to a character that has none yet. Characters that already logged in on 0.11.0 or later keep their own message; a character logging in for the first time now starts with the default message. The old shared message is removed from your saved settings.

## 0.13.0 (beta)

- New: the players list shows each listing's playstyle (Learning, Relaxed, Competitive or Carry Offered), which Blizzard's Group Finder now asks for when you post a listing. It is the last word of the activity line, in the same colour: "Deadmines | Westfall | Relaxed" for a player, "Deadmines | Relaxed" for a group. Listings without a playstyle show none. In dungeons and raids it is not shown, because the game hides it from addons there.
- Changed: a player's zone in the players list now takes only the room its name needs, so the playstyle follows right after it.

## 0.12.0 (beta)

- New: inviting a player with the invite (+) button in the players list also whispers them "Hey! Want to join %dungeon%?". %dungeon% becomes the dungeon of your own listing, or all of them if it has several ("Deadmines, Wailing Caverns or Shadowfang Keep"), with the names the list shows. Turn it off, or write your own message, with "Auto-whisper on Invite" in the settings, under the Ask to Join message. The message is saved for each character. Nothing is whispered (the player is only invited) when you have no listing, when you are in a group you don't lead, when the message is empty, or when the whisper would be longer than 255 characters (a line in chat says so). The Invite link in the Whispers tab and Blizzard's right-click "Group Invite" only invite, as before.

## 0.11.0 (beta)

- New: My filters. Click "Save new filter" on the Filters tab, next to "Reset filters", to keep the role, class and group checkboxes and the player level range under a name of up to 20 letters. The "My filters" dropdown (the words and the small arrow after them) lists your saved filters; click a name to put its filters back (then click Search to use them). Hover a name and click the X to delete it. You can keep up to 20, and they are shared by all your characters. Blizzard's "Defaults" button deletes them.
- New: LFG Forever remembers your filters. The role, class and group checkboxes and the player level range are saved when you click Search or Reset filters or pick one of My filters, and are back when you next log in or reload, on all your characters. The players list uses them from the start. A change you don't search with is kept while you play, but not after a reload. Category and activity are not saved. Blizzard's "Defaults" button on the LFG Forever settings page resets them too.
- Changed: the Ask to Join message is now saved for each character, so every character can have its own. All other settings are still shared by all your characters. The first time each character logs in, it starts with the message you had before (or the default message, if you had none). Blizzard's "Defaults" button resets it to the default message.

## 0.10.0 (beta)

- New: filter players by level. "Find players by role" is now "Find players by role and level", with a "Player level range" row holding a min and a max box. Leave min empty for no lower limit and max empty for no upper limit. It applies when you click Search, like the other filters, and only to players, not groups. If min is above max, Search lowers min to max. Reset filters empties both boxes.
- Changed: clicking the LFG Forever tab on Blizzard's Group Finder now closes Blizzard's Group Finder as it opens LFG Forever. In combat Blizzard does not let addons close its windows, so there both stay open. /lfg, the minimap button and the AddOns menu entry don't close it.
- Fixed: the minimap button now follows a square minimap, running along its edge like other addons' minimap buttons. This works with EnhanceQoL, Leatrix Plus and other minimap addons that report their shape.
- Removed: the line "You can configure the addon and report bugs in LFG Forever settings" under the search row, to make room for the new row. The settings page is still a right-click on the minimap button or on LFG Forever in the AddOns menu by the minimap, or in Options > AddOns.

## 0.9.0 (beta)

- New: %talents% in the Ask to Join message becomes your main talent tree, e.g. "Hi! I am a %talents% %class%, %level%." sends "Hi! I am a prot warrior, 60.". It is the tree you have spent the most points in, in your active spec (the leftmost one on a tie), read when you open the LFG Forever window, and it is left empty when you have no points spent. The default message now uses it (see below).
- Changed: the default Ask to Join message is now "Hi! I am a %talents% %class%, %level%. Inv please", e.g. "Hi! I am a prot warrior, 60. Inv please". If you never changed your message, you get the new one; a message you wrote yourself is kept.
- Changed: %class% in the Ask to Join message is now always the English class name in lower case ("warrior", "druid", ...), whatever language your game is in. It used to be your game's translated name with a capital letter ("Warrior", "Krieger").
- Changed: the "Show All Level Ranges" setting is now "Show all level activities", and its tooltip says it shows activities (not groups) for every dungeon and raid.
- Changed: the "Show activity level ranges" setting is now called "Show suggested level ranges".

## 0.8.0 (beta)

- New: the LFG Forever window can be moved. Drag it by its title bar, and it opens where you left it next time, on every character. The first time, it opens centred across the screen, with its top level with Blizzard's Group Finder.
- New: "Reset" beside "Window position" in the settings moves the window back to where it first opened. Blizzard's "Defaults" button at the bottom of the settings does the same.
- Changed: LFG Forever now opens and closes in combat too.
- The settings page can't be opened in combat: the settings link, and right-clicking the minimap button or the AddOns menu entry, now say so instead of causing an "action blocked" error.
- Changed: LFG Forever no longer closes other windows when it opens, and they no longer close it. Blizzard's Group Finder, your character sheet and other addons' windows can be open at the same time.
- The window stays on the screen, including its side tabs, and still shrinks to fit a small screen.
- Changed: the settings page has two sections now. "Mark guild members" and "Mark friends" moved into "Search", and "Show minimap button", "Report a bug" and the new window reset are together under "Miscellaneous".
- Changed: the default Ask to Join message now ends "Inv please." instead of "Want to join group.". If you never changed your message, you get the new one; a message you wrote yourself is kept.

## 0.7.0 (beta)

- New: a "Role Check" button at the right end of the Search row, on both tabs, a little smaller than Search. It asks everyone in your group to confirm their role, like the one in Blizzard's Group Finder. Only a group leader or assistant can use it, and after a click it rests for 2 seconds.
- New: the activity dropdown shows each dungeon's and raid's suggested level range after its name, for example "Deadmines (17 - 24)", with the same numbers as the level column in Blizzard's Group Finder. You can turn this off with "Show activity level ranges" in the Search section of the settings.
- Changed: "Reset filters" is now a link at the right end of the "Find groups by role" heading. It resets only the checkboxes; your category and activity stay as they are.
- Changed: the Whispers tab has a "Messages from players" heading, with a "Clear chat" link at its right end, in the same place as "Reset filters" on the Filters tab.

## 0.6.0 (beta)

- New: a minimap button. Left-click opens or closes LFG Forever, right-click opens its settings. Drag it to move it around the minimap; it remembers where you put it. You can hide it with "Show minimap button" in the new "Minimap" section of the settings.
- New: LFG Forever is in the AddOns menu by the minimap (the addon compartment), with the same left- and right-click actions as the button. It stays there even when the minimap button is hidden.
- Fixed: LFG Forever showed only dungeons and raids suggested for your level, both in its dropdowns and in its searches, so groups for other levels never appeared. There is now a "Show All Level Ranges" setting under Options → AddOns → LFG Forever, in the new "Search" section. Tick it to see groups for every level. It is off by default, like Blizzard's.
- The setting is separate from "Show All Level Ranges" in Blizzard's Group Finder: changing one does not change the other.

## 0.5.0 (beta)

- Changed: Location in the Whispers tab now opens the chat box with `/who "Name"` typed in; press Enter to look the player up. It no longer opens Blizzard's Who List, and it keeps the LFG Forever window open and works in combat.
- Fixed: after using Location, Blizzard's Group Finder could not be opened in combat ("Interface action failed because of an AddOn").
- Fixed: in the players list, a player's or a group leader's name sometimes showed blank until you searched again. It now fills in as soon as the game sends it. A listing withdrawn while you are looking at it is also greyed out straight away.
- Fixed: in a dungeon or in combat, the players list and the Whispers tab could raise a Lua error ("attempt to compare a secret number value") while drawing a player's name.
- Improved: while the LFG Forever window is closed, it no longer redraws the players list for searches and updates it cannot show; the list is brought up to date when you open the window.
- Fixed: the Report a bug popup could cut the Discord link short if another popup with a short text limit (for example a rename box) had been open before it. The popup now sets its own limit, long enough for the whole link.

## 0.4.0 (beta)

- Guild members are marked with a guild icon, in the players list and the Whispers tab. In the players list they are also moved to the top. For a group, the icon means its leader is in your guild. Hover the icon to see what it means.
- Friends (WoW and Battle.net) can be marked the same way, with a friends icon. This is experimental and off by default: the friend list is disabled in the Forever beta, so it has not been tested yet.
- New settings under Options → AddOns → LFG Forever, in the "Guild and friends" section: "Mark guild members" (on by default) and "Mark friends (Experimental)" (off by default). When one is off, LFG Forever does not look up that list at all. A change applies from your next search, and to new whispers.

## 0.3.0 (beta)

- New settings page under Options → AddOns → LFG Forever. Its first setting, "Whisper log size" (50–500, default 200), sets how many received whispers the Whispers tab keeps; the oldest are removed first.
- New setting "Auto-whisper on Ask to Join" (on by default), with the message it sends. Edit the message on the settings page; %class% and %level% are filled in with your class and level. Turn it off, or empty the message, and Ask to Join opens a whisper for you to type in instead, with no cooldown.
- The settings page has a "Report a bug" section. Its Discord button shows the invite link, ready to copy.
- The beta notice under the search filters is replaced by a link to the settings page: "You can configure the addon and report bugs in LFG Forever settings".
- The Listing, Browse and Who List tabs on the LFG Forever window use Blizzard's new Group Finder tab icons, so they match Blizzard's window again.

## 0.2.0 (beta)

- The Whispers tab now lists only whispers you receive. Whispers you send, and the << / >> markers, are gone.
- Player listings now show the zone the player is in, after their activity (for example, "Deadmines | Westfall").
- Whispers you receive now have a "Remove | Location | Invite" line under them, aligned to the right. Remove takes that whisper out of the list. Location opens the Who List with the player's name already in the search box; press Enter or Search to see where they are. Invite replaces the plus button on whisper rows.

## 0.1.0 (beta)

First public release.

- `/lfg` opens the group finder window. There is also a new tab on Blizzard's Group Finder that opens it.
- Filter players by role (tank, healer, damage) and by class.
- Filter groups by what they still need, or by what they already have.
- Groups and players are shown in separate lists that you can collapse. Collapsed lists stay collapsed when you search again.
- One-click invite for solo players, and one-click "ask to join" whisper to a group's leader.
- Whispers tab: every whisper sent and received this session, with a one-click invite. The tab lights up when a new whisper arrives.
- Right-click menus and listing tooltips come from Blizzard's own UI.
