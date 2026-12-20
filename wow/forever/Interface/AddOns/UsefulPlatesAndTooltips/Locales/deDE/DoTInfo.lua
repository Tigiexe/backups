-- UsefulPlatesAndTooltips: the German texts of the DoTInfo tab. The conventions are in Locales\deDE\Core.lua.
-- Copyright (c) 2026 Ironship. GPL-3.0-or-later, see LICENSE.

local _, BIT = ...

BIT.RegisterLocale("deDE", {
  -- the tabs and buttons
  ["Kill icon"] = "Kill-Symbol",
  ["Behavior"] = "Verhalten",
  ["Pick"] = "Wählen",
  ["Copy from Marker tab"] = "Vom Reiter Markierung kopieren",
  ["Flash"] = "Aufblitzen",
  ["Simulate fight"] = "Kampf simulieren",
  ["Stop"] = "Stopp",
  ["View"] = "Ansehen",
  ["Info"] = "Info",
  ["Forget all"] = "Alle vergessen",

  -- the look presets, the kill icons and the lists
  ["Glass"] = "Glas",
  -- StatsInfo.lua has "Frost" too, but the Retail build does not load that file.
  ["Neon"] = "Neon",
  ["Carbon"] = "Carbon",
  ["Ember"] = "Glut",
  ["Debug"] = "Debug",
  ["Green checkmark"] = "Grünes Häkchen",
  ["Boss skull"] = "Boss-Totenkopf",
  ["Sunglasses"] = "Sonnenbrille",
  ["Fine dots (1px)"] = "Feine Punkte (1px)",
  ["Dots (2px)"] = "Punkte (2px)",
  ["Short dashes (4px)"] = "Kurze Striche (4px)",
  ["Dashes (8px)"] = "Striche (8px)",
  ["Long dashes (16px)"] = "Lange Striche (16px)",
  ["One color (fill color)"] = "Eine Farbe (Füllfarbe)",
  ["By effect type"] = "Nach Effektart",
  ["Never (estimate straight away)"] = "Nie (sofort schätzen)",
  ["When unsure"] = "Bei Unsicherheit",
  ["Always (real ticks only)"] = "Immer (nur echte Ticks)",
  ["Marker only"] = "Nur Markierung",
  ["Marker and kill icon"] = "Markierung und Kill-Symbol",
  ["Right of the health bar"] = "Rechts der Gesundheitsleiste",
  ["Left of the health bar"] = "Links der Gesundheitsleiste",
  ["Above the health bar"] = "Über der Gesundheitsleiste",
  ["Below the health bar"] = "Unter der Gesundheitsleiste",
  ["Fill direction"] = "Füllrichtung",
  ["Follow health bar"] = "Gesundheitsleiste folgen",
  ["Left to right"] = "Links nach rechts",
  ["Right to left"] = "Rechts nach links",
  ["Which end of the target health bar the marker starts from. Follow health bar turns it around on a mirrored bar that drains the other way; choose Right to left if your unit frame addon is not recognized."] =
    "An welchem Ende der Ziel-Gesundheitsleiste die Markierung beginnt. „Gesundheitsleiste folgen“ dreht sie auf einer gespiegelten Leiste um, die sich in die andere Richtung leert; wählt „Rechts nach links“, wenn Euer Einheitenfenster-Addon nicht erkannt wird.",
  ["Shows an icon at the chosen position when your DoTs on the target will kill it."] =
    "Zeigt ein Symbol an der gewählten Position, wenn Eure DoTs das Ziel töten werden.",

  -- the Kill icon tab
  ["Show icon on portrait"] = "Symbol auf Porträt zeigen",
  ["Shows an icon over the target's portrait when your DoTs on it will kill it."] =
    "Zeigt ein Symbol über dem Porträt des Ziels, wenn Eure DoTs es töten werden.",
  ["Pulse"] = "Pulsieren",
  ["Gently pulses the icon while it's showing."] =
    "Lässt das Symbol sanft pulsieren, solange es angezeigt wird.",
  ["Pixels right (+) or left (-) of the portrait's center."] =
    "Pixel rechts (+) oder links (-) von der Mitte des Porträts.",
  ["Pixels up (+) or down (-) from the portrait's center."] =
    "Pixel nach oben (+) oder unten (-) ab der Mitte des Porträts.",

  -- the Marker tab
  ["Show damage marker"] = "Schadensmarkierung zeigen",
  ["Marks the damage your DoTs still have to deal on the target's health bar. If the health ends inside it, the target dies."] =
    "Markiert auf der Gesundheitsleiste des Ziels den Schaden, den Eure DoTs noch verursachen. Endet die Gesundheit innerhalb der Markierung, stirbt das Ziel.",
  ["Keep this on to show the marker on your screen's target health bar. Plater changes nameplates, not that frame; if you use a separate unit frame addon, set its bar under Behavior > Target health bar. Turn off to keep the marker on nameplates and the focus frame only. On Retail this also hides the rogue's aura icons above the target bar. The kill icon has its own switch in the Kill icon tab."] =
    "Lasst dies eingeschaltet, damit die Markierung auf der Gesundheitsleiste Eures Zielfensters erscheint. Plater ändert Namensplaketten, nicht dieses Fenster; nutzt Ihr ein separates Einheitenfenster-Addon, legt dessen Leiste unter Verhalten > Gesundheitsleiste des Ziels fest. Schaltet dies aus, damit die Markierung nur auf Namensplaketten und im Fokusfenster bleibt. In Retail blendet dies auch die Aura-Symbole des Schurken über der Zielleiste aus. Das Kill-Symbol hat im Reiter Kill-Symbol einen eigenen Schalter.",
  ["DoT colors"] = "DoT-Farben",
  ["One color, or one segment per DoT with green poisons, purple curses/shadow damage and red bleeds. Rainbow gives each spell a separate color."] =
    "Eine Farbe oder ein Segment pro DoT, mit grünen Giften, violetten Flüchen/Schattenschaden und roten Blutungen. Regenbogen gibt jedem Zauber eine eigene Farbe.",
  ["Used when DoT colors is set to one color."] =
    "Gilt, wenn für die DoT-Farben nur eine Farbe gewählt ist.",
  ["Dividers between DoTs"] = "Trennlinien zwischen DoTs",
  ["Dash length"] = "Strichlänge",
  ["Outline thickness"] = "Umrissstärke",

  -- the Effects tab
  ["Smooth motion"] = "Sanfte Bewegung",
  ["The marker grows in when it appears and glides to new values instead of jumping."] =
    "Die Markierung wächst beim Erscheinen heran und gleitet zu neuen Werten, statt zu springen.",
  ["Flash on new DoT"] = "Aufblitzen bei neuem DoT",
  ["Spark"] = "Funke",
  ["A bright flare on the marker's edge when a DoT lands."] =
    "Ein heller Lichtblitz am Rand der Markierung, wenn ein DoT sein Ziel trifft.",
  ["Pulse outline"] = "Umriss pulsieren",
  ["Glow"] = "Glühen",
  ["Soft halo in the outline color."] = "Weicher Schein in der Umrissfarbe.",
  ["Glow size"] = "Größe des Glühens",
  ["Shine sweep"] = "Glanz-Durchlauf",
  ["Shine every"] = "Glanz alle",
  ["Scroll stripes"] = "Streifen scrollen",
  ["Animates the diagonal stripes fill."] = "Animiert die Füllung mit diagonalen Streifen.",

  -- the Text tab
  ["Show damage text"] = "Schadenstext zeigen",
  ["Remaining DoT damage next to the health bar (a per-DoT breakdown with DoT colors)."] =
    "Verbleibender DoT-Schaden neben der Gesundheitsleiste (mit den DoT-Farben nach DoT aufgeschlüsselt).",

  -- the Nameplates tab
  ["Draws a marker (and optionally the kill icon) on every enemy nameplate with your DoTs on it, in its own look below."] =
    "Zeichnet eine Markierung (und wahlweise das Kill-Symbol) auf jede gegnerische Namensplakette mit Euren DoTs, in einer eigenen Optik weiter unten.",
  ["Draws the same marker (and optionally the kill icon) on your focus frame's health bar for your DoTs on the focused enemy, in the nameplate look below."] =
    "Zeichnet dieselbe Markierung (und wahlweise das Kill-Symbol) auf die Gesundheitsleiste Eures Fokusfensters für Eure DoTs auf dem Fokusziel, in der Namensplaketten-Optik weiter unten.",
  ["Kill icon size"] = "Größe des Kill-Symbols",
  ["Kill icon position"] = "Position des Kill-Symbols",
  ["Pixels right (+) or left (-) of the chosen position."] =
    "Pixel rechts (+) oder links (-) von der gewählten Position.",
  ["Pixels up (+) or down (-) from the chosen position."] =
    "Pixel nach oben (+) oder unten (-) ab der gewählten Position.",
  ["By effect type: green poisons, purple curses/shadow damage and red bleeds. Rainbow: a separate color per spell."] =
    "Nach Effektart: grüne Gifte, violette Flüche/Schattenschaden und rote Blutungen. Regenbogen: eine eigene Farbe pro Zauber.",

  -- the Behavior tab
  ["Wait for first tick"] = "Auf ersten Tick warten",
  ["Whether a new DoT counts before its first tick lands. \"When unsure\" waits for finishers with unknown combo points and spells the addon hasn't seen tick yet."] =
    "Ob ein neuer DoT schon vor seinem ersten Tick mitzählt. \"Bei Unsicherheit\" wartet bei Abschlussbewegungen mit unbekannter Anzahl an Combopunkten und bei Zaubern, deren Ticks das Addon noch nicht gesehen hat.",
  ["Show refresh marks"] = "Auffrischmarken zeigen",
  ["A gold edge on that DoT's segment while the time left is inside the refresh window: one tick, three seconds, or a quarter of the duration, whichever is longer. The damage number stays off unless you turn it on."] =
    "Ein goldener Rand am Segment dieses DoTs, solange die Restzeit im Auffrischfenster liegt: ein Tick, drei Sekunden oder ein Viertel der Dauer, je nachdem, was länger ist. Die Schadenszahl bleibt ausgeblendet, solange Ihr sie nicht einschaltet.",
  ["Ignite, Deep Wounds, traps"] = "Entzünden, Tiefe Wunden, Fallen",
  ["Mages and warriors: a critical hit lights Ignite (a share of the fire crit over 4 s) or Deep Wounds (a share of your weapon damage over 12 s), with no cast to say so. Assumes you have the talent (when the talent tree can be read and shows no points, nothing is drawn). A crit counts as yours when you cast at that mob just before, or, for Deep Wounds, swing at it while alone; the first tick confirms it. Traps (Immolation Trap) are tracked as well."] =
    "Magier und Krieger: Ein kritischer Treffer löst Entzünden (ein Teil des kritischen Feuerschadens über 4 Sek.) oder Tiefe Wunden (ein Teil Eures Waffenschadens über 12 Sek.) aus, ohne dass ein Zauber dies meldet. Setzt voraus, dass Ihr das Talent habt (ist der Talentbaum lesbar und zeigt keine Punkte, wird nichts gezeichnet). Ein kritischer Treffer gilt als Eurer, wenn Ihr kurz zuvor auf diesen Gegner gezaubert habt; für Tiefe Wunden genügt es auch, ihn allein (ohne Gruppe) im Nahkampf anzugreifen. Der erste Tick bestätigt es. Fallen (Feuerbrandfalle) werden ebenfalls verfolgt.",
  ["Native aura segments"] = "Native Aurasegmente",
  ["Deadly Poison, Deep Wound, Ignite, Righteous Judgement, Immolation Trap, Explosive Trap, Wyvern Sting and Flamestrike are drawn from the real aura: its start, time left and removal come from the game, the size from the spell description and your stats. Switch it off to go back to the plain estimates (the old guesses for traps and Wyvern Sting return). Takes effect at once."] =
    "Deadly Poison, Deep Wound, Ignite, Righteous Judgement, Immolation Trap, Explosive Trap, Wyvern Sting und Flamestrike werden anhand der echten Aura gezeichnet: Beginn, Restzeit und Entfernen kommen vom Spiel, die Größe aus der Zauberbeschreibung und Euren Werten. Ausgeschaltet kehrt das Addon zu den einfachen Schätzungen zurück (die alten Vermutungen für Fallen und Wyvern Sting kehren zurück). Wirkt sofort.",
  ["Deadly Poison stack count"] = "Stapel von Tödlichem Gift",
  ["A small number above the bar's left end with the stacks of your Deadly Poison on that mob (the game draws it, the addon cannot read it)."] =
    "Eine kleine Zahl über dem linken Ende der Leiste mit den Stapeln Eures Tödlichen Gifts auf diesem Gegner (das Spiel zeichnet sie, das Addon kann sie nicht lesen).",
  ["Native segment for every DoT (experimental)"] = "Natives Segment für jeden DoT (experimentell)",
  ["Draws a segment from the real aura (its start, time left and removal) for every damage over time you know, wherever Lua has no DoT of its own on that mob: other mobs, mobs out of sight, effects nothing announces. The size comes from the spell description and your stats. One or two extra aura frames per spell on every hostile nameplate: check /upt perf before keeping it on. On by default in this beta. The spells of \"Native aura segments\" are drawn this way whenever that option is on."] =
    "Zeichnet für jeden Schaden-über-Zeit-Zauber, den Ihr kennt, ein Segment anhand der echten Aura (Beginn, Restzeit und Entfernen), überall dort, wo Lua für diesen Gegner keinen eigenen DoT hat: andere Gegner, Gegner außer Sicht, Effekte, die nichts ankündigt. Die Größe stammt aus der Zauberbeschreibung und Euren Werten. Ein oder zwei zusätzliche Aura-Rahmen pro Zauber an jeder feindlichen Namensplakette: Prüft /upt perf, bevor Ihr es eingeschaltet lasst. In dieser Beta standardmäßig an. Die Zauber von „Native Aurasegmente“ werden so gezeichnet, solange diese Option eingeschaltet ist.",
  ["Native next to plain segments (diagnostic)"] = "Native neben einfachen Segmenten (Diagnose)",
  ["For checking the native segments: they are normally hidden wherever the addon draws the same DoT itself (a warlock's own Corruption, for instance). With this on they are drawn anyway, white and half transparent in a thin row under the bar, starting at its left edge, so you can compare their length and time left with the plain segment on the bar. Cast a single DoT on a mob and watch both. Off by default."] =
    "Zum Prüfen der nativen Segmente: Normalerweise sind sie verborgen, wo das Addon denselben DoT selbst zeichnet (zum Beispiel das eigene Verderbnis eines Hexenmeisters). Eingeschaltet werden sie trotzdem gezeichnet, weiß und halbtransparent in einer dünnen Zeile unter der Leiste, beginnend an ihrem linken Rand, sodass Ihr ihre Länge und Restzeit mit dem einfachen Segment auf der Leiste vergleichen könnt. Wirkt einen einzelnen DoT auf einen Gegner und schaut auf beide. Standardmäßig aus.",
  ["Aura-gated plain segment (experiment)"] = "Von der Aura gesteuertes einfaches Segment (Experiment)",
  ["An experiment: a second thin row under the bar (cyan) as long as the addon's own remaining damage of a DoT it draws (so it drops tick by tick like the segment on the bar), but shown only while the real aura is on the mob: the game shows and hides it, the addon never reads the aura. Watch it when a mob resets after you run away, a DoT is dispelled or resisted. Needs \"Native segment for every DoT\" for DoTs the addon does not have fixed segments for. On by default in this beta."] =
    "Ein Experiment: eine zweite dünne Zeile unter der Leiste (türkis) in der Länge des eigenen Restschadens, den das Addon für einen DoT zeichnet (sie sinkt also Tick für Tick wie das Segment auf der Leiste), aber nur sichtbar, solange die echte Aura auf dem Gegner ist: das Spiel zeigt und verbirgt sie, das Addon liest die Aura nie. Beobachtet sie, wenn ein Gegner sich zurücksetzt, nachdem Ihr weggelaufen seid, ein DoT gebannt oder widerstanden wird. Für DoTs, für die das Addon kein festes Segment hat, wird „Natives Segment für jeden DoT“ gebraucht. In dieser Beta standardmäßig an.",
  ["Aura-gated DoT segments on nameplates (experiment)"] = "Von der Aura gesteuerte DoT-Segmente an Namensplaketten (Experiment)",
  ["The DoT segments on nameplates are drawn by the game's own aura frames, with the length the addon calculates (they still drop tick by tick), so a segment is shown only while the real aura is on the mob: when a mob resets after you run away, a DoT is dispelled or resisted, it disappears at once instead of a few seconds later. The addon never reads the aura. Only DoTs whose spell puts the aura on the target itself are drawn this way (not Curse of Agony, Siphon Life, traps, poisons), and only with a colour per DoT (not \"One colour\"). The kill icon and the damage number still use the addon's own numbers. On by default in this beta."] =
    "Die DoT-Segmente an Namensplaketten werden von den Aura-Rahmen des Spiels gezeichnet, mit der Länge, die das Addon berechnet (sie sinken weiter Tick für Tick), sodass ein Segment nur sichtbar ist, solange die echte Aura auf dem Gegner ist: Setzt sich ein Gegner zurück, nachdem Ihr weggelaufen seid, oder wird ein DoT gebannt oder widerstanden, verschwindet es sofort statt einige Sekunden später. Das Addon liest die Aura nie. Nur DoTs, deren Zauber die Aura selbst auf das Ziel legt, werden so gezeichnet (nicht Fluch der Pein, Lebensraub, Fallen, Gifte), und nur mit einer Farbe pro DoT (nicht „Eine Farbe“). Das Todessymbol und die Schadenszahl nutzen weiter die eigenen Zahlen des Addons. In dieser Beta standardmäßig an.",
  ["Native auras"] = "Native Auren",
  ["Death Mark burst"] = "Todesmal-Ausbruch",
  ["Count stored DoT damage (safe)"] = "Gespeicherten DoT-Schaden zählen (sicher)",
  ["Assume it reaches its cap"] = "Volle Obergrenze annehmen",
  ["Rogues: adds Death Mark's burst to the estimate while it's up. \"Count stored DoT damage (safe)\" predicts its share of your own DoT ticks inside its 6 seconds (Garrote and Rupture double), up to the cap: melee hits aren't counted, so it stays safe in groups. \"Assume it reaches its cap\" counts the full cap, which can show the kill icon early if you don't deal enough damage."] =
    "Schurken: Zählt den Ausbruch von Todesmal zur Schätzung, solange es aktiv ist. \"Gespeicherten DoT-Schaden zählen (sicher)\" berechnet den Anteil Eurer eigenen DoT-Ticks innerhalb der 6 Sekunden (Erdrosseln und Blutung doppelt) bis zur Obergrenze: Nahkampftreffer werden nicht mitgezählt, sodass es auch in Gruppen sicher bleibt. \"Volle Obergrenze annehmen\" zählt das volle Limit, was das Todessymbol zu früh zeigen kann, wenn Ihr nicht genug Schaden verursacht.",
  ["Dynamic DoT talents are not available on this client."] = "Dynamische DoT-Talente sind auf diesem Client nicht verfügbar.",
  ["For packs of mobs with the same name. With the mouse over a second mob of the pack, the addon can't tell which of the two your spell goes to and hides the estimate. With this on, your target (or focus, or the soft target when nothing is targeted) wins over the mob under the mouse. (If you cast with @mouseover macros, the estimate could then show on the wrong mob.)"] =
    "Für Gruppen von Gegnern mit gleichem Namen. Befindet sich die Maus über einem zweiten Gegner der Gruppe, kann das Addon nicht erkennen, auf welchen der beiden Euer Zauber geht, und blendet die Schätzung aus. Ist dies aktiviert, hat Euer Ziel (oder Euer Fokus oder, wenn nichts anvisiert ist, das weiche Ziel) Vorrang vor dem Gegner unter der Maus. (Wirkt Ihr mit @mouseover-Makros, kann die Schätzung dann auf dem falschen Gegner erscheinen.)",
  ["Estimate during casting"] = "Schätzung beim Zaubern",
  ["Shows a DoT with a cast time while you're still casting it. Once the cast lands the normal estimate takes over; an interrupted or failed cast removes it."] =
    "Zeigt einen DoT mit Zauberzeit schon an, während Ihr ihn noch wirkt. Sobald der Zauber trifft, übernimmt die normale Schätzung; ein unterbrochener oder fehlgeschlagener Zauber entfernt sie.",
  ["Count crits"] = "Krits einbeziehen",
  ["Raises remaining-damage estimates by your observed DoT crit rate (blended with your character sheet). Off by default so the kill icon stays conservative; tick learning always excludes crits."] =
    "Erhöht die Restschadensschätzung um Eure beobachtete DoT-Kritrate (kombiniert mit Eurem Charakterbogen). Standardmäßig aus, damit das Todessymbol konservativ bleibt; beim Lernen von Ticks werden Krits immer herausgerechnet.",
  ["Echo trace log to chat"] = "Ablaufprotokoll im Chat ausgeben",
  ["Prints each DoT cast, matched tick and estimate to chat."] =
    "Gibt jeden DoT-Zauber, zugeordneten Tick und jede Schätzung im Chat aus.",
  ["Learned tick sizes"] = "Gelernte Tickgrößen",
  ["What each of your DoTs really ticks for, learned from earlier casts and used instead of the tooltip's number. You can also type /dotinfo ticks."] =
    "Was jeder Eurer DoTs tatsächlich pro Tick verursacht, gelernt aus früheren Zaubern und anstelle der Zahl im Tooltip verwendet. Ihr könnt auch /dotinfo ticks eingeben.",
  ["Forget learned sizes"] = "Gelernte Größen vergessen",
  ["Forget the tick sizes learned from earlier casts."] =
    "Vergisst die aus früheren Zaubern gelernten Tickgrößen.",
  ["Target health bar"] = "Gesundheitsleiste des Ziels",
  ["For unit frame addons that replace Blizzard's target frame (ElvUI, Shadowed Unit Frames, ...). Target something, click Pick, then click its health bar; or type the frame's name (/fstack shows it), like ElvUF_Target.Health. For a bar that drains the other way, see Fill direction on the Marker tab. Empty: Blizzard's, or EllesmereUI's or X-Perl's when it shows its own. Shared with ShieldsInfo and HealPrediction. Plater replaces nameplates, not the screen target frame; its nameplate marker is handled separately."] =
    "Für Einheitenfenster-Addons, die Blizzards Zielfenster ersetzen (ElvUI, Shadowed Unit Frames, ...). Visiert etwas an, klickt auf Wählen und dann auf die Gesundheitsleiste des Fensters; oder tippt den Namen des Fensters ein (/fstack zeigt ihn an), etwa ElvUF_Target.Health. Für eine Leiste, die sich in die andere Richtung leert, siehe „Füllrichtung“ im Reiter Markierung. Leer: die Leiste von Blizzard oder die von EllesmereUI oder X-Perl, wenn dieses eine eigene zeigt. Wird mit ShieldsInfo und HealPrediction geteilt. Plater ersetzt Namensplaketten, nicht das Zielfenster auf dem Bildschirm; seine Markierung auf den Namensplaketten wird gesondert behandelt.",
  ["Kill icon spot"] = "Stelle für Kill-Symbol",
  ["Where the kill icon is centered (e.g. the custom frame's portrait). Empty: Blizzard's portrait, or EllesmereUI's; with a custom health bar and no spot the icon sits on that bar. Fine-tune with the offsets on the Kill icon tab."] =
    "Wo das Kill-Symbol zentriert wird (z. B. das Porträt des eigenen Fensters). Leer: das Porträt von Blizzard oder das von EllesmereUI; mit eigener Gesundheitsleiste und ohne Stelle sitzt das Symbol auf dieser Leiste. Feinabstimmung mit den Versätzen im Reiter Kill-Symbol.",
  ["Focus health bar"] = "Gesundheitsleiste des Fokus",
  ["The same for the focus frame. Empty: Blizzard's, or EllesmereUI's when it shows its own."] =
    "Dasselbe für das Fokusfenster. Leer: das von Blizzard oder das von EllesmereUI, wenn dieses ein eigenes zeigt.",
  ["Nameplate health bar"] = "Gesundheitsleiste der Namensplakette",
  ["Most nameplate addons' bars are found automatically (Plater, EllesmereUI, Platynator, ...). If the marker does not show on yours, type the keys from Blizzard's nameplate to its bar, like unitFrame.healthBar. /dotinfo plates logs what each plate uses. Empty: automatic."] =
    "Die Leisten der meisten Namensplaketten-Addons werden automatisch gefunden (Plater, EllesmereUI, Platynator, ...). Zeigt sich die Markierung bei Eurem nicht, tippt die Schlüssel von Blizzards Namensplakette bis zu ihrer Leiste ein, etwa unitFrame.healthBar. /dotinfo plates protokolliert, was jede Plakette nutzt. Leer: automatisch.",

  -- the Retail build
  ["Retail damage estimate"] = "Retail-Schadensschätzung",
  ["A gold edge when the estimated time left is within the 30% Pandemic refresh window."] =
    "Ein goldener Rand, wenn die geschätzte Restzeit im Pandemie-Fenster von 30% zum Auffrischen liegt.",
  ["Prints each DoT cast and damage estimate to chat."] =
    "Gibt jeden DoT-Zauber und jede Schadensschätzung im Chat aus.",
  ["The skull means estimated damage exceeds health. It is a prediction, not a confirmed kill."] =
    "Der Totenkopf bedeutet, dass der geschätzte Schaden die Gesundheit übersteigt. Das ist eine Prognose, kein bestätigter Kill.",
  ["Rogue bleed and poison icons use WoW's aura timers. DoT damage is estimated from your casts and spell descriptions; dispels, immunities, procs and damage modifiers may change it."] =
    "Die Symbole für Schurken-Blutungen und -Gifte nutzen die Aura-Timer von WoW. Der DoT-Schaden wird aus Euren Zaubern und Zauberbeschreibungen geschätzt; Bannungen, Immunitäten, Procs und Schadensmodifikatoren können ihn verändern.",

  -- the preview and the settings panel
  ["Both bars"] = "Beide Leisten",
  ["DoT damage"] = "DoT-Schaden",
  ["Remaining damage of two sample DoTs, in % of the target's max health."] =
    "Restschaden zweier Beispiel-DoTs in % der maximalen Gesundheit des Ziels.",
  ["Target died"] = "Ziel gestorben",
  ["No DoTs on the target"] = "Keine DoTs am Ziel",
  ["DoTs kill it"] = "DoTs töten das Ziel",
  ["%s vs %s"] = "%s gegen %s",
  ["Survives by %s"] = "Überlebt um %s",
  ["In combat: the marker and kill icon are showing on your target. The preview resumes after combat."] =
    "Im Kampf: Die Markierung und das Kill-Symbol liegen auf Eurem Ziel. Die Vorschau läuft nach dem Kampf weiter.",
  ["While this window is open, the marker and kill icon are drawn here instead of on your target."] =
    "Solange dieses Fenster geöffnet ist, werden die Markierung und das Kill-Symbol hier statt auf Eurem Ziel gezeichnet.",
  ["DoTInfo sample (not your bars)"] = "DoTInfo-Beispiel (nicht Eure Leisten)",
  ["450 over 3 ticks"] = "450 über 3 Ticks",
  ["Open the options window with a live preview. You can also type /dotinfo."] =
    "Öffnet das Einstellungsfenster mit einer Live-Vorschau. Ihr könnt auch /dotinfo eingeben.",
  ["Settings have their own window with a live preview. You can also type /dotinfo."] =
    "Die Einstellungen haben ein eigenes Fenster mit einer Live-Vorschau. Ihr könnt auch /dotinfo eingeben.",
  ["Click the health bar (you may need to move this window). Right-click cancels."] =
    "Klickt auf die Gesundheitsleiste (eventuell müsst Ihr dieses Fenster verschieben). Ein Rechtsklick bricht ab.",
  ["Click where the kill icon should go (you may need to move this window). Right-click cancels."] =
    "Klickt auf die Stelle für das Kill-Symbol (eventuell müsst Ihr dieses Fenster verschieben). Ein Rechtsklick bricht ab.",
  ["Picked %s."] = "%s gewählt.",
  ["%s preset applied to the target frame and nameplates."] =
    "Stilvorlage %s auf das Zielfenster und die Namensplaketten angewendet.",

  -- the chat messages
  ["DoTs: %s"] = "DoTs: %s",
  ["DoTs: %d"] = "DoTs: %d",
  ["Learned tick sizes cleared."] = "Gelernte Tickgrößen zurückgesetzt.",
  ["Couldn't create the options panel; slash commands still work (/dotinfo help)."] =
    "Das Einstellungsfenster konnte nicht erstellt werden; die Slash-Befehle funktionieren weiterhin (/dotinfo help).",
  ["Target portrait not found; kill icon shown beside the target frame."] =
    "Porträt des Ziels nicht gefunden; das Kill-Symbol wird neben dem Zielfenster gezeigt.",
  ["Target frame health bar not found; health bar markers unavailable."] =
    "Gesundheitsleiste des Zielfensters nicht gefunden; Markierungen der Gesundheitsleiste nicht verfügbar.",
  ["Health bar markers ON."] = "Markierungen der Gesundheitsleiste: AN.",
  ["Health bar markers OFF."] = "Markierungen der Gesundheitsleiste: AUS.",
  ["The target frame's stays off (Marker tab)."] = "Die Markierung im Zielfenster bleibt aus (Reiter Markierung).",
  ["Kill icon test for 5 seconds: one icon ON the portrait (the real one) and one ABOVE it (plain test)."] =
    "Kill-Symbol-Test für 5 Sekunden: ein Symbol AUF dem Porträt (das echte) und eines DARÜBER (reiner Test).",
  ["Debug ON."] = "Debug: AN.",
  ["Debug OFF."] = "Debug: AUS.",
  ["Tick sizes are not learned on this client."] = "Auf diesem Client werden keine Tickgrößen gelernt.",
  ["The kill icon on the target's portrait means your DoTs will kill it."] =
    "Das Kill-Symbol auf dem Porträt des Ziels bedeutet, dass Eure DoTs es töten werden.",
  ["/dotinfo - open the options window"] = "/dotinfo - öffnet das Einstellungsfenster",
  ["/dotinfo line - toggle health bar markers on/off"] =
    "/dotinfo line - schaltet die Markierungen der Gesundheitsleiste ein/aus",
  ["/dotinfo skull - show the kill icon for 5 seconds to check its position"] =
    "/dotinfo skull - zeigt das Kill-Symbol 5 Sekunden lang, um seine Position zu prüfen",
  ["/dotinfo plates - check what the addon can reach on visible nameplates (logged)"] =
    "/dotinfo plates - prüft, was das Addon auf sichtbaren Namensplaketten erreichen kann (wird protokolliert)",
  ["/dotinfo marker - report where the damage marker is (also logged); marker screen | marker bar choose what it hangs on"] =
    "/dotinfo marker - meldet, wo die Schadensmarkierung liegt (wird auch protokolliert); marker screen | marker bar wählt, woran sie hängt",
  ["/dotinfo debug - toggle echoing the trace log (casts, ticks, estimates) to chat"] =
    "/dotinfo debug - schaltet die Ausgabe des Ablaufprotokolls (Zauber, Ticks, Schätzungen) im Chat ein/aus",
  ["/dotinfo ticks - show the learned tick sizes"] = "/dotinfo ticks - zeigt die gelernten Tickgrößen",
  ["/dotinfo check - read every spell in your spellbook and list the DoT descriptions it cannot read"] =
    "/dotinfo check - liest jeden Zauber in Eurem Zauberbuch und listet die DoT-Beschreibungen auf, die es nicht lesen kann",
  ["/dotinfo reset - forget learned tick sizes"] = "/dotinfo reset - vergisst gelernte Tickgrößen",

  -- the learned tick sizes window
  ["Spell %d"] = "Zauber %d",
  ["ID %d"] = "ID %d",
  ["Learned per tick"] = "Gelernt pro Tick",
  ["Tooltip per tick"] = "Tooltip pro Tick",
  ["Ticks"] = "Ticks",
  ["%d, every %gs (%gs)"] = "%d, alle %gs (%gs)",
  ["Full duration"] = "Gesamtdauer",
  ["Learned from this spell's ticks on your targets; used instead of the tooltip's number, which leaves out spell power and attack power."] =
    "Aus den Ticks dieses Zaubers auf Euren Zielen gelernt; wird anstelle der Zahl im Tooltip verwendet, die Zaubermacht und Angriffskraft auslässt.",
  ["Shift-click to link it in chat."] = "Umschalt-Klick fügt es in den Chat ein.",
  ["Forget this tick size"] = "Diese Tickgröße vergessen",
  ["The next cast starts from the tooltip again and learns it anew."] =
    "Der nächste Zauber beginnt wieder beim Tooltip und lernt sie neu.",
  ["What each DoT really ticks for, learned from your casts and used instead of its tooltip. Tooltips leave out spell power and attack power: Bonus is how much more yours do. Hover a spell for details, shift-click to link it."] =
    "Was jeder DoT tatsächlich pro Tick verursacht, gelernt aus Euren Zaubern und anstelle seines Tooltips verwendet. Tooltips lassen Zaubermacht und Angriffskraft aus: Der Bonus zeigt, wie viel mehr Eure DoTs verursachen. Bewegt die Maus über einen Zauber für Details; Umschalt-Klick fügt ihn in den Chat ein.",
  ["Per tick"] = "Pro Tick",
  ["Tooltip"] = "Tooltip",
  ["Bonus"] = "Bonus",
  ["Total"] = "Gesamt",
  ["Nothing learned yet. Tick sizes are learned as your DoTs tick on your targets."] =
    "Noch nichts gelernt. Tickgrößen werden gelernt, während Eure DoTs auf Euren Zielen ticken.",
  ["(%d-%d shown; scroll for more)"] = "(%d-%d angezeigt; scrollt für mehr)",
  ["1 learned tick size"] = "1 gelernte Tickgröße",
  ["%d learned tick sizes"] = "%d gelernte Tickgrößen",
  -- the Kill icon tab: weapon hit and kill margin
  ["Count one weapon hit"] = "Einen Waffentreffer mitzählen",
  ["A weapon icon shows when your DoTs plus one average hit of your best weapon attack (melee swing, wand or ranged shot) would kill; the kill icon itself still means the DoTs alone are enough. The hit is the character sheet's average: armor, misses and crits are not counted, and the Kill margin applies. The marker itself still shows only the DoTs."] =
    "Ein Waffensymbol erscheint, wenn Eure DoTs plus ein durchschnittlicher Treffer Eures besten Waffenangriffs (Nahkampfschlag, Zauberstab- oder Fernkampfschuss) das Ziel töten würden; das Kill-Symbol bedeutet weiterhin, dass die DoTs allein genügen. Der Treffer ist der Durchschnitt aus dem Charakterblatt: Rüstung, Fehlschläge und kritische Treffer werden nicht gezählt, und die Kill-Marge gilt. Die Markierung selbst zeigt weiterhin nur die DoTs.",
  ["Kill margin"] = "Kill-Marge",
  ["The icon shows only when this share of the estimated DoT damage is enough to kill. Lower it if mobs that heal or regenerate survive the icon; 100% compares the full estimate. The marker always shows the full estimate."] =
    "Das Symbol erscheint nur, wenn dieser Anteil des geschätzten DoT-Schadens zum Töten reicht. Senkt den Wert, wenn Gegner, die sich heilen oder regenerieren, das Symbol überleben; bei 100% zählt die volle Schätzung. Die Markierung zeigt immer die volle Schätzung.",
  -- the recorded casts view of the learned sizes window
  ["Show casts and heals"] =
    "Zauber und Heilung zeigen",
  ["Show DoT ticks"] =
    "DoT-Ticks zeigen",
  ["Per cast"] =
    "Pro Zauber",
  ["Casts"] =
    "Zauber",
  ["%d spells recorded"] =
    "%d Zauber aufgezeichnet",
  ["Nothing recorded yet. Casts are recorded after each fight, once the damage meter can be read."] =
    "Noch nichts aufgezeichnet. Zauber werden nach jedem Kampf aufgezeichnet, sobald der Schadensmesser lesbar ist.",
  ["What your casts of each spell really did, averaged over the last 100: damage and healing from Blizzard's damage meter, read after each fight. Bonus is how much more yours do than the tooltip says. Hover a spell for details, shift-click to link it."] =
    "Was Eure Zauber jeder Art wirklich bewirkt haben, gemittelt über die letzten 100: Schaden und Heilung aus Blizzards Schadensmesser, nach jedem Kampf gelesen. Bonus ist, wie viel mehr Eure bewirken als der Tooltip angibt. Zauber anfahren für Details, Umschalt-Klick verlinkt ihn.",
  ["Healing per cast"] =
    "Heilung pro Zauber",
  ["Damage per cast"] =
    "Schaden pro Zauber",
  ["Tooltip, one cast"] =
    "Tooltip, ein Zauber",
  ["Casts recorded"] =
    "Aufgezeichnete Zauber",
  ["The average of your last 100 casts: misses, resists and crits are in it, a DoT or HoT counts what it did while you were in combat, and healing is what the damage meter counts."] =
    "Der Durchschnitt Eurer letzten 100 Zauber: Fehlschläge, Widerstände und kritische Treffer sind enthalten, ein DoT oder HoT zählt, was er im Kampf bewirkt hat, und Heilung ist das, was der Schadensmesser zählt.",
  ["Forget this spell's casts"] =
    "Die Zauber dieses Zaubers vergessen",
  ["Its recorded casts are deleted; the next fights start them again."] =
    "Seine aufgezeichneten Zauber werden gelöscht; die nächsten Kämpfe beginnen sie neu.",

  -- party DoTs and execute / finisher kill icon
  ["PARTY"] = "GRUPPE",
  ["Share DoTs with party"] = "DoTs mit Gruppe teilen",
  ["Shares your DoT estimates in open-world parties and raids with group members who also enable this option (compatible with DoesItDie), so the marker and kill icon include everyone's DoTs."] =
    "Teilt Eure DoT-Schätzungen in offenen Gruppen und Schlachtzügen mit Mitgliedern, die diese Option ebenfalls aktivieren (kompatibel mit DoesItDie), sodass Markierung und Kill-Symbol alle DoTs erfassen.",
  ["Party DoT color"] = "Gruppen-DoT-Farbe",
  ["Segment color used for party members' shared DoTs."] =
    "Segmentfarbe für geteilte DoTs von Gruppenmitgliedern.",
  ["EXECUTE / FINISHER"] = "HINRICHTEN / ABSCHLUSS",
  ["Show execute / finisher icon"] = "Hinrichten-/Abschluss-Symbol zeigen",
  ["Shows Execute, Hammer of Wrath, Shadow Word: Death, Shadowburn, Ferocious Bite or Eviscerate above the target portrait when its estimated hit would kill the target. Learns real hit ratios from the damage meter after combat."] =
    "Zeigt Hinrichten, Hammer des Zorns, Schattenwort: Tod, Schattenbrand, Wilder Biss oder Ausweiden über dem Zielporträt, wenn der geschätzte Treffer das Ziel töten würde. Lernt echte Verhältnisse nach dem Kampf aus dem Schadensmesser.",
  ["Also on enemy nameplates"] = "Auch auf feindlichen Namensplaketten",
  ["Shows the execute icon beside enemy nameplates too. Finishers (Ferocious Bite, Eviscerate) show only on the target's plate."] =
    "Zeigt das Hinrichten-Symbol auch neben feindlichen Namensplaketten. Abschlussbewegungen (Wilder Biss, Ausweiden) erscheinen nur an der Zielplakette.",
  ["Execute icon size"] = "Größe des Hinrichten-Symbols",
  ["Nameplate execute icon size"] = "Namensplaketten-Symbolgröße",
  ["Execute horizontal offset"] = "Hinrichten horizontaler Versatz",
  ["Execute vertical offset"] = "Hinrichten vertikaler Versatz",
  ["Pixels right (+) or left (-) of the portrait."] = "Pixel rechts (+) oder links (-) vom Porträt.",
  ["Pixels up (+) or down (-) above the portrait."] = "Pixel nach oben (+) oder unten (-) über dem Porträt.",
  ["Nameplate execute position"] = "Hinrichten-Position (Namensplakette)",
  ["Nameplate execute horizontal offset"] = "Hinrichten horizontaler Versatz (Plakette)",
  ["Nameplate execute vertical offset"] = "Hinrichten vertikaler Versatz (Plakette)",
  ["Pixels right (+) or left (-) of the chosen nameplate position."] = "Pixel nach rechts (+) oder links (-) von der gewählten Position an der Namensplakette.",
  ["Pixels up (+) or down (-) from the chosen nameplate position."] = "Pixel nach oben (+) oder unten (-) von der gewählten Position an der Namensplakette.",
  ["Execute icon is not available on this client."] = "Das Hinrichten-Symbol ist auf diesem Client nicht verfügbar.",
  ["Party DoTs are not available on this client."] = "Gruppen-DoTs sind auf diesem Client nicht verfügbar.",
  ["/dotinfo exec - show what execute/finisher is watched and test its icon for 5 seconds"] =
    "/dotinfo exec - zeigt den überwachten Hinrichten-/Abschlusszauber und testet sein Symbol 5 Sekunden lang",
  ["/dotinfo party - show Party DoTs peers, message counts, and GUID aliases"] =
    "/dotinfo party - zeigt Gruppen-DoT-Partner, Nachrichtenzähler und GUID-Aliase",
  ["No execute ability found (Execute, Hammer of Wrath, Shadow Word: Death, Shadowburn, Ferocious Bite or Eviscerate)."] =
    "Keine Hinrichten-Fähigkeit gefunden (Hinrichten, Hammer des Zorns, Schattenwort: Tod, Schattenbrand, Wilder Biss oder Ausweiden).",
  ["No estimate."] = "Keine Schätzung.",
  ["The execute icon is switched off (Kill icon tab)."] = "Das Hinrichten-Symbol ist ausgeschaltet (Reiter Kill-Symbol).",
  ["%s: no combo points, so no icon."] = "%s: keine Combopunkte, daher kein Symbol.",
  ["%s: its tooltip has no damage number this addon can read."] =
    "%s: der Tooltip enthält keine Schadenszahl, die dieses Addon lesen kann.",
  ["Hide overkill damage"] = "Überzähligen Schaden ausblenden",
  ["Clips the DoT overlay at the enemy's current health on the target frame, focus frame and nameplates, so lethal DoTs don't extend past remaining health. The kill icon and damage numbers still use the full estimate."] =
    "Beschneidet die DoT-Markierung auf dem Ziel-, Fokusfenster und den Namensplaketten an der aktuellen Gesundheit des Gegners, sodass tödliche DoTs nicht über die verbleibende Gesundheit hinausragen. Das Kill-Symbol und die Schadenswerte nutzen weiterhin die volle Schätzung.",
})
