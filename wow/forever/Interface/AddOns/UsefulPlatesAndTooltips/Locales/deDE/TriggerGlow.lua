-- UsefulPlatesAndTooltips: German texts for TriggerGlow.
-- Copyright (c) 2026 Ironship. GPL-3.0-or-later, see LICENSE.

local _, BIT = ...

BIT.RegisterLocale("deDE", {
  ["Glow"] = "Leuchten",
  ["Trigger glow"] = "Auslöser-Leuchten",
  ["A glow on the action bar button of a spell whose moment has come: Execute and Hammer of Wrath at low target health, Divine Grace for a hurt friend, Overpower, Revenge and the other reactive spells when the game says they can be cast, Dispel Magic and Cure Disease when the target has something to remove (experimental)."] =
    "Ein Leuchten auf der Aktionsleistenschaltfläche eines Zaubers, dessen Moment gekommen ist: Hinrichten und Hammer des Zorns bei niedriger Zielgesundheit, Göttliche Gnade für verletzte Verbündete, Überwältigen, Rache und andere reaktive Zauber, sobald sie wirkbar sind, sowie Magiebannung und Krankheit heilen bei entfernbaren Effekten (experimentell).",
  ["Glows the button of a spell while it is the right moment to use it. The target's health may be hidden in a fight; the client's own comparison is used then."] =
    "Lässt die Taste eines Zaubers aufleuchten, sobald der richtige Moment dafür ist. Im Kampf kann die Zielgesundheit verborgen sein; dann nutzt das Modul den eigenen Vergleich des Clients.",
  ["Settings"] = "Einstellungen",
  ["Lethal spells (%d)"] = "Tödliche Zauber (%d)",
  ["TriggerGlow sample"] = "TriggerGlow-Beispiel",
  ["A glow on an action button"] = "Ein Leuchten auf einer Aktionstaste",
  ["TriggerGlow: test glow on %d button(s) for %d seconds."] =
    "TriggerGlow: Test-Leuchten auf %d Taste(n) für %d Sekunden.",
  ["Found on your action bars at run time; its damage is priced from the client's text."] =
    "Zur Laufzeit auf Euren Aktionsleisten gefunden; sein Schaden wird aus dem Text des Clients berechnet.",
  ["Glows while the target's health is at or below the damage of this spell. %d ranks (spell ids %d to %d) share this switch. English name: %s."] =
    "Leuchtet, solange die Gesundheit des Ziels höchstens dem Schaden dieses Zaubers entspricht. %d Ränge (Zauber-IDs %d bis %d) teilen diesen Schalter. Englischer Name: %s.",

  -- sections & labels
  ["WHICH SPELLS"] = "WELCHE ZAUBER",
  ["LETHAL DAMAGE"] = "TÖDLICHER SCHADEN",
  ["THE WINDOW"] = "DAS FENSTER",
  ["THE GLOW"] = "DAS LEUCHTEN",
  ["ALL LETHAL SPELLS"] = "ALLE TÖDLICHEN ZAUBER",
  ["OTHER SPELLS FOUND ON YOUR BARS"] = "WEITERE ZAUBER AUF EUREN LEISTEN",
  ["Execute-type"] = "Hinrichten-Typ",
  ["Heal"] = "Heilung",
  ["Reactive"] = "Reaktiv",
  ["Dispel"] = "Bannen",
  ["Lethal"] = "Tödlich",
  ["Blizzard proc glow"] = "Blizzard-Proc-Leuchten",
  ["Pulsing border"] = "Pulsierender Rahmen",
  ["Blizzard gold (no tint)"] = "Blizzard-Gold (ohne Tönung)",
  ["Low end of the damage range"] = "Unteres Ende der Schadensspanne",
  ["Middle of the damage range"] = "Mitte der Schadensspanne",
  ["Reactive spells"] = "Reaktive Zauber",
  ["Dispel and cure spells"] = "Bann- und Heilungszauber",
  ["Glow when a spell would kill"] = "Leuchten, wenn ein Zauber tötet",
  ["Damage counted"] = "Gewerteter Schaden",
  ["Only once the target is hurt"] = "Erst wenn das Ziel verletzt ist",
  ["Execute window"] = "Hinrichten-Fenster",
  ["Friend heal window"] = "Verbündeten-Heilfenster",
  ["Only when it can be cast"] = "Nur wenn wirkbar",
  ["Only in combat"] = "Nur im Kampf",
  ["Style"] = "Stil",
  ["Execute-type color"] = "Farbe für Hinrichten-Typ",
  ["Heal color"] = "Farbe für Heilung",
  ["Reactive color"] = "Farbe für Reaktiv",
  ["Dispel color"] = "Farbe für Bannen",
  ["Lethal damage color"] = "Farbe für tödlichen Schaden",
  ["Glow size"] = "Größe des Leuchtens",
  ["Simulate on my bars"] = "Auf meinen Leisten simulieren",
  ["Glow 6 s"] = "6 s leuchten",
  ["What the game says"] = "Was das Spiel meldet",
  ["Debug lines in chat"] = "Debug-Zeilen im Chat",
  ["All spells on"] = "Alle Zauber an",
  ["All spells off"] = "Alle Zauber aus",
  ["Switch on"] = "Einschalten",
  ["Switch off"] = "Ausschalten",
  ["This class"] = "Diese Klasse",
  ["All on / all off"] = "Alle an / alle aus",
})
