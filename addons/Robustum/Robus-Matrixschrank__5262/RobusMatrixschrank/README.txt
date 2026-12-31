Robus´Matrixschrank – 0.0.8
Autor / Author: Robustum
API: 101051

CREDITS / DANKSAGUNG
EN: Special thanks to the developers of Wizard’s Wardrobe for inspiring setup management and automatic setup switching.
DE: Besonderer Dank an die Entwickler von Wizard’s Wardrobe für die Inspiration zur Setup-Verwaltung und zum automatischen Setup-Wechsel.
EN: Thanks to Scootworks and Baertram for LibFoodDrinkBuff (separate dependency, version 19+) and ESOUI review feedback.
DE: Vielen Dank an Scootworks und Baertram für LibFoodDrinkBuff (separate Abhängigkeit, Version 19+) und die ESOUI-Prüfhinweise.
EN: ChatGPT (OpenAI) assisted with programming, debugging, optimization, documentation and graphic design.
DE: ChatGPT (OpenAI) unterstützte Programmierung, Fehlerbehebung, Optimierung, Dokumentation und Grafikgestaltung.


DE: Dieses Addon wurde von Robustum mit Unterstützung von ChatGPT entwickelt. KI wurde bei der Programmierung, Gestaltung, Fehlerbehebung, Optimierung und Dokumentation eingesetzt. Die Funktionsprüfung im Spiel erfolgt durch Robustum.
EN: This add-on was developed by Robustum with assistance from ChatGPT. AI was used for programming, design, debugging, optimization and documentation. In-game functionality is tested by Robustum.

DE: Getestet auf EU; NA und PTS nicht geprüft.
EN: Tested on EU; NA and PTS not tested.

DEUTSCH
Kostenloser, charakterbezogener Setup-Manager für The Elder Scrolls Online.
Voraussetzung: LibFoodDrinkBuff (Version 19 oder neuer; separat installieren und aktivieren).
Installation: Den Ordner RobusMatrixschrank in den AddOns-Ordner des ESO-Clients kopieren. Addon und Bibliothek im Spiel aktivieren. Bei Updates SavedVariables nicht löschen.
Bedienung: In der ESO-Tastenbelegung die Taste zum Öffnen des Matrixschranks zuweisen. Raid und Seite auswählen. Umschalt+Klick auf ein Kategorie-Symbol speichert die Kategorie; normaler Klick lädt sie. Der grüne Haken lädt das gesamte gespeicherte Setup. Die Feder benennt es um. Der Papierkorb setzt es zurück. Plus fügt Seiten bzw. Setups hinzu. Die Automatik kann gespeicherte Boss- und Trash-Setups im Raid wechseln. Weitere Raid-Praxistests stehen aus. Das HUD zeigt das aktive Setup an. Unter Einstellungen lassen sich Sprache, Farbthema und Warnton auswählen und der Ton vorhören.
Beim ersten Wechsel von einer älteren accountweiten Speicherung zuerst mit dem Charakter anmelden, dem die bisherigen Setups gehören. Vor Updates Addon und SavedVariables sichern.
Bei Ladefehlern erscheint eine Warnung; der Ton ist optional. API-Anzeige ist keine Garantie für Kompatibilität.
Lizenz: siehe LICENSE.txt. Fremde Bibliotheken behalten ihre eigenen Lizenzen.

ENGLISH
Free character-specific setup manager for The Elder Scrolls Online.
Dependency: LibFoodDrinkBuff (version 19 or newer; install and enable separately).
Installation: Copy the RobusMatrixschrank folder into the ESO client AddOns folder. Enable the addon and library in game. Do not delete SavedVariables when updating.
Usage: Assign a key to open the matrix in ESO keybindings. Select a trial and page. Shift-click a category icon to save it; click normally to load it. The green check loads the complete saved setup. The feather renames it. The trash icon resets it. Plus adds pages or setups. Automation can switch saved boss and trash setups in trials. Further trial testing is pending. The HUD displays the active setup. Settings provide language, theme, warning sound selection and preview.
When migrating from older account-wide storage, first log in with the character that owns the existing setups. Back up the addon and SavedVariables before updating.
Load failures display a warning; sound is optional. The API indicator does not guarantee compatibility.
License: see LICENSE.txt. Third-party libraries retain their own licenses.

DE: Fenster über das goldene Kreuz verschieben, über den Eckpfeil skalieren. Die Feder neben der Seitenanzeige benennt Seiten um. Robo im Tastatur-Rucksackinventar kennzeichnet gespeicherte Gegenstände; der Tooltip zeigt ihre Setup-Zuordnungen. Warnfenster und Warnton sind getrennt schaltbar.
EN: Drag the gold cross to move the window and the corner arrow to resize it. The feather next to the page label renames pages. Robo in the keyboard backpack inventory marks saved items; its tooltip lists setup assignments. Warning window and sound can be toggled separately.

This is an unofficial add-on and is not affiliated with or endorsed by ZeniMax Online Studios. The Elder Scrolls Online and related game assets belong to their respective rights holders.

Credits: siehe / see CREDITS.txt.

DE: Setup-Tasten 1–9 frei belegen; sie laden das entsprechende Setup der ausgewählten Seite. Im Raid-Bereich nur bei ausgeschalteter Automatik, unter Allgemein immer. Bufffood wird beim Essen automatisch gelernt, wenn Verbrauch und Effekt eindeutig erkannt werden.
EN: Bind setup keys 1–9 to load the corresponding setup on the selected page. Trial keys require automation off; General keys remain available. Food is learned automatically when consumption and buff change can be matched unambiguously.

0.0.8
EN:
- Revised six visual themes, banners and mouse icon; improved window controls.
- Correct active food is retained above the configured renewal threshold; avoids treating retained food as a setup failure.
- Configurable food renewal: on expiry or 1, 3, 5, 10 minutes remaining (default 5).
- Expanded credits and AI disclosure; credits available via /rmscredits. Removed automatic startup announcement.
- Known issue: dragging skills out of the matrix remains unresolved. Full raid and timed renewal tests pending.
DE:
- Sechs Farbthemen, Banner und Maussymbol überarbeitet; Fensterbedienung angepasst.
- Passendes aktives Bufffood bleibt oberhalb der eingestellten Restlaufzeit erhalten und wird nicht als Ladefehler gewertet.
- Erneuerung bei Ablauf oder 1, 3, 5, 10 Minuten Restlaufzeit (Standard 5).
- Credits und KI-Offenlegung erweitert; /rmscredits verfügbar. Automatische Startmeldung entfernt.
- Bekannter Fehler: Herausziehen von Fähigkeiten weiterhin offen. Vollständiger Raid- und Restlaufzeittest ausstehend.

