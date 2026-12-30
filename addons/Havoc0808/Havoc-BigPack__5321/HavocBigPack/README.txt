HAVOC BIGPACK — 0.1.56 (release candidate / Freigabekandidat)
Author / Autor: Havoc
PC / Keyboard & Mouse, ESO API 101051
DE: eigenständiges, zusammenhängendes rot-goldenes Benutzeroberflächen-Paket.
EN: modular red-and-gold user interface collection.

DE: Inventar mit Ausrüstung, Verbrauchsgütern, separatem Zusatzfach, Währungen,
Lern-/Analysesymbolen, Zustand und Waffenladung. Native ESO-Aktionen bleiben erhalten.
Verschiebbare doppelte Aktionsleiste, Ressourcen-/XP-/Reittierbalken, Ziel-, Gruppen-
und Begleiteranzeige, Killzähler, Minimap, Kompass, QuestTracker, Beute-/XP-Anzeige,
Effekt-Timer, Schlossknackhilfe, Reparatur/Aufladung, Menü- und Chatgestaltung.
Alle Module werden in einem einzigen Add-on-Ordner installiert.
Mit der Punkt-Taste werden HUD-Vorschauen und Verschiebegriffe angezeigt. Im HUD-Menue lassen sich diese mit HUD-Positionen sperren abschalten.
Einstellungen: Zahnrad im Inventar oder /havocbigpacksettings. Deutsch/Englisch:
Einstellungen > Sprache, danach /reloadui. Die ESO-Sprache selbst wird nicht geändert.

EN: Equipment and item grid, separate consumables and extras, currencies,
learn/research indicators, durability and weapon charge. Native ESO item actions.
Movable dual action bar, resources/XP/mount bars, target/group/companion frames,
kill counter, minimap, compass, quest tracker, loot/XP feed, effect timer,
visual lockpick assistance, optional armor repair and weapon recharge,
menu and chat skin. One addon folder. Press period to position HUD elements.
Settings: inventory gear or /havocbigpacksettings; language selection then /reloadui.

DE: Keine Pflichtbibliotheken. Optional: LibAddonMenu-2.0 für den Einstieg im
ESO-Add-on-Menü. Unangenommene Questpositionen benötigen die separat installierte
offizielle LibQuestData mit ihren Abhängigkeiten; laufende Quests und QuestTracker
funktionieren ohne diese Bibliothek. Kein fremder Questdatensatz ist eingebettet.
EN: No required libraries. LibAddonMenu-2.0 is optional. Unaccepted quest locations
require the separate official LibQuestData and its dependencies. Active quests and
the quest tracker work without it. No third-party quest location database is bundled.
https://www.esoui.com/downloads/info2625-LibQuestData

DE: Havoc-Markierungen filtern die sichtbaren Verkaufslisten; sie sind keine
vollständige ESO-Gegenstandssperre. Automatische Reparatur/Aufladung nur außerhalb
des Kampfes; Kronen-Reparaturkisten optional und standardmäßig aus.
EN: Havoc marks filter visible sales lists, but are not a full ESO item lock.
Automatic repair/recharge only outside combat; Crown repair kits are opt-in.

HUD positions can be locked in the HUD settings to hide editing previews. 
Concept and design by Havoc; implementation with AI assistance, including
generated code. ESO assets are referenced by their in-game paths.
See CREDITS-Minimap.txt, LICENSE-MapPins.txt and CREDITS.txt.
This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc.
or its affiliates. The Elder Scrolls and related logos are trademarks or registered
trademarks of ZeniMax Media Inc. in the United States and/or other countries.
All rights reserved. https://account.elderscrollsonline.com/add-on-terms

0.1.56: Shared addon namespace, removed redundant undocumented keybind fragment reference. / Gemeinsamer Namensraum, unnoetige Fragmentabfrage entfernt.

0.1.57: Quest objective counters, including when objective text equals the current step. / Fortschrittszaehler pro Questziel.

0.1.58: Compact quest objectives and counters without long background stories. / Kompakte Questziele ohne Hintergrundgeschichte.

0.1.59: Improved quest objective wrapping and row height. / Verbesserter Textumbruch.

0.1.76: Native event filters, safe per-server account profiles, and local API references.
DE: Bestehende Einstellungen werden beim ersten Login ins Serverprofil kopiert; das alte Profil bleibt als Sicherung erhalten.
EN: Legacy settings are copied to the first server profile once; the old profile stays available for rollback.
