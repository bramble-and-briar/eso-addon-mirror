# What Drops Here? (Beta)

> **Beta-Version 0.7.2.** Die Grundfunktionen sind getestet, aber vieles lässt sich allein nicht in absehbarer Zeit prüfen:
> Verliese und Prüfungen, Weltbosse, Taschendiebstahl, Diebstahl, Spuren, andere Auto-Loot-Addons, Gamepad-Modus.
> Rückmeldungen sind sehr willkommen, siehe [Beta-Rückmeldung](#beta-rückmeldung).
>
> **Daten können während der Beta ungültig werden.** Wie Quellen und Beute eingeordnet werden, kann sich noch ändern
> (z. B. eingefangene Kleintiere als Feinde; für 0.5.0 wurden die alten Truhen-Einträge gelöscht, um Truhen nach Schloss zu trennen).
> Gesammelte Daten lassen sich nicht immer nachträglich korrigieren; ein Update kann dann empfehlen, alle Daten
> mit `/wdh_reset ja` zu löschen. Das steht dann deutlich im CHANGELOG. Ab Version 1.0 bleibt die Datenbank stabil.

Merkt sich, was dir jede Beutequelle bisher gegeben hat, und zeigt es dir neben dem Fadenkreuz,
bevor du plünderst.

> *Schwere Truhe – 47x geplündert · Ø 32 Gold*
> *Härtungsmittel 3x · 6 %*

Eine vollständige Loot-Tabelle wie in anderen Spielen gibt es in ESO nicht: Fast jede Quelle kann fast alles droppen,
und vieles hängt von Zone und Level ab. What Drops Here? sammelt deshalb **deine eigene Statistik**, Quelle für Quelle.

## Was erfasst wird

- **Rohstoffvorkommen** mit Hauptrohstoff und Beifang (z. B. Kernholz, Stilmaterial, Härtungsmittel)
- **Behälter** wie Truhen, Säcke, Fässer, Kisten, Rucksäcke; verschlossene Truhen getrennt nach Schloss
  („Truhe (einfach)“ … „Truhe (meisterhaft)“)
- **Leichen** von Gegnern und Tieren
- **Kleintiere**, die du mit „Nehmen" einsammelst (Insekten, Quallen, Motten …)
- **Taschendiebstahl**
- **Gestohlene Einzelstücke** ohne Lootfenster (Brot, Flaschen … vom Tisch): ein Sammeleintrag je Zone,
  „Einzelne Gegenstände [Diebstahl]" (`/wdh_zone`, `/wdh einzelne`)
- **Spuren** (Antiquitäten), angezeigt als „Spur: <Antiquität>"
- **Ausgrabungsstätten**: Beifang gelungener Ausgrabungen (Plunder, Ausrüstung, Stilmaterial, Gold, Spuren);
  die Antiquität selbst zählt nicht

**Nicht erfasst:** Waffen und Rüstungen, die in der offenen Welt herumliegen (z. B. „Nehmen – Schild").
Sie sind keine Beutequelle, sondern nur der Gegenstand selbst, immer von geringer Qualität.

Jeder Fund wird vollständig gespeichert: mit seiner Item-ID und seiner Kategorie (z. B. „Schmiedematerial").
Ob ein Item am Fadenkreuz mit Namen oder zusammengefasst in seiner Kategorie erscheint, entscheidet erst die Anzeige.
Die Statistik gilt pro Quelle und Zone und für alle Charaktere deines Accounts, getrennt je Server (EU/NA).
Rohstoffvorkommen und eingesammelte Kleintiere (z. B. Schmetterlinge) werden in der Anzeige über alle Zonen zusammengefasst (im Menü abschaltbar), Spuren nur für die aktuelle
Zone. Fischgründe, Truhen, Psijik-Portale und Diebesgut bleiben je Zone getrennt.

## Anzeige am Fadenkreuz

- Erscheint bei Vorkommen, Behältern, Leichen, Kleintieren und auch bei **lebenden** Gegnern, Tieren und NPCs.
- Je Eintrag: Gesamtmenge und Anteil der Plünderungen, in denen er dabei war.
- **Im Kampf ausgeblendet.**
- An **Fischgründen** überlässt WDH die Anzeige Votan's Fisherman, wenn es installiert ist und Beute im HUD zeigt.
  Die Fänge werden trotzdem gespeichert.

## Fenster „Sets der Zone“

Ein kleines Fenster im HUD zeigt die Gegenstandssets der aktuellen Zone. Verschiebbar, im Kampf ausgeblendet,
an/aus mit `/wdh_sets` oder einer Taste (Steuerung → Tastenbelegung).

- **Rubriken:** Beute (Overland-Sets, auch aus öffentlichen Verliesen), Antiquitäten (mythische Gegenstände),
  Herstellbar, Verlies, Prüfung. Jede ist im Menü abschaltbar; Verlies- und Prüfungssets erscheinen nur in der Instanz, mit der Schwierigkeit
  in der Rubrik (z. B. „Prüfung (Veteran)“); perfektionierte Sets droppen nur im Veteranenmodus und fehlen im normalen Modus.
- **(19/22)** ist der Stand in der Set-Sammlung des Spiels (*Sammlungen → Gegenstandssets*): 22 Teile führt das Spiel
  für dieses Set (Rüstung, Waffen, Schmuck), 19 davon sind freigeschaltet. Freigeschaltet wird ein Teil, sobald es an den
  Account gebunden ist (beim Aufheben oder Ausrüsten); ein ungebundenes Teil in der Bank zählt nicht. Die Sammlung gilt
  für den ganzen Account. Vollständige Sets sind grün.
- **„5x gefunden“** stammt aus den eigenen Daten von WDH: wie oft in dieser Zone ein Teil des Sets erbeutet wurde,
  gebunden oder nicht.
- Die Set-Liste braucht [LibSets](https://www.esoui.com/downloads/info2241-LibSets.html). Ohne LibSets zeigt das
  Fenster nur Sets, die in der Zone schon gefunden wurden.

## Einstellungen

Im Spiel unter *Einstellungen → Erweiterungen → What Drops Here?* oder mit `/wdh_menu` (benötigt LibAddonMenu-2.0).

**Alle Plünderungen werden immer gespeichert.** Die Anzeige-Einstellungen bestimmen nur, was am Fadenkreuz erscheint:
- Anzeige an/aus, wie viele Einträge
- **je Art der Quelle eine eigene Schwelle**: „Aus" oder ab welcher Qualität. Arten: **Feinde** (auch lebende),
  **Truhen und Behälter**, **Rohstoffe**, **Kleintiere und Sonstiges**, **Diebstahl**, **Ausgrabungsstätten**.
  So zeigt z. B. ein Farm-Charakter bei Rohstoffen schon grüne Funde, bei Feinden erst lila.

**Je Charakter:** Jeder Charakter hat seine eigenen Anzeige-Einstellungen; im Menü unter *Einstellungen anderer Charaktere*
lassen sich die eines anderen übernehmen. Die gesammelten Daten gelten weiterhin für den ganzen Account.

**Mit Namen anzeigen ab Qualität:** darunter erscheinen Items zusammengefasst in ihrer Kategorie, darüber einzeln
mit Namen. Weil immer alles mit Item-ID gespeichert wird, wirkt die Einstellung sofort auch auf alle bisherigen Funde.

**Diebstahl** aus fremden Behältern und Tresoren wird getrennt gespeichert, einzelne gestohlene Gegenstände
im Sammeleintrag der Zone.
Eine gestohlene „Kiste" verfälscht also nicht die Statistik freier Kisten, und am Fadenkreuz
erscheint bei einem fremden Behälter die Diebstahl-Statistik.

## Befehle

| Befehl | Wirkung |
|---|---|
| `/wdh_menu` | Einstellungsmenü öffnen |
| `/wdh` | Statistik der zuletzt geplünderten Quelle |
| `/wdh <Name>` | Quelle suchen (erst aktuelle Zone, dann alle) |
| `/wdh_zone` | alle Quellen der aktuellen Zone |
| `/wdh_zones` | alle Zonen mit gespeicherten Daten |
| `/wdh_sets` | Fenster „Sets der Zone“ an/aus |
| `/wdh_hud` | Anzeige am Fadenkreuz an/aus |
| `/wdh_units` | Anzeige für lebende Ziele an/aus |
| `/wdh_show 0-5` | Anzeige-Schwelle (Qualität) für alle eingeschalteten Arten; einzeln im Menü |
| `/wdh_names 0-5` | am Fadenkreuz mit Namen ab Qualität, darunter als Kategorie |
| `/wdh_debug` | Debug-Ausgabe im Chat an/aus |
| `/wdh_reset ja` | alle Daten löschen (`yes` geht in jeder Sprache) |

## Bekannte Einschränkungen

### Beute zusammenfassen (mehrere Leichen auf einmal)

Ist die Spieleinstellung **„Beute zusammenfassen“** an (englisch „Consolidate Area Loot“), legt ESO die Beute aller Leichen
in der Nähe in **ein** Lootfenster und nennt nur **einen** Namen als Quelle. Welcher Gegenstand von welcher Leiche stammt,
ist nicht mehr feststellbar, und das Spiel verrät auch nicht, ob ein Fenster wirklich mehrere Leichen umfasst.

What Drops Here? **zählt Leichen deshalb nur, wenn die Einstellung aus ist.** Sonst erscheint an Leichen ein Hinweis am
Fadenkreuz (abschaltbar). Das Menü zeigt den Stand und hat einen Knopf zum Ausschalten; von selbst ändert das Addon die
Einstellung nie. Alle anderen Quellen zählen immer.

*Lykeion's AutoLoot+* (früher *Much Smarter AutoLoot*) schaltet die Einstellung ein, wenn man es in seinem Menü aktiviert;
danach einmal ausschalten genügt. Die alte Version 6.1.1 schaltet sie nach jedem Login wieder ein: bitte aktualisieren.

### Weitere Einschränkungen

- **Nicht jeder Gegner wird unter dem Fadenkreuz erkannt.** Das liegt am Spiel; bei solchen Gegnern bleibt die Anzeige leer.
- **Gleichnamige Quellen werden zusammengefasst.** ESO liefert keine eindeutige Kennung pro Objekt; alle „Eisenerz"-Vorkommen
  einer Zone landen im selben Eintrag. Das ist gewollt, denn so entsteht die Statistik.
- **Gespeichert wird beim Ausloggen, bei `/reloadui` und beim normalen Beenden.** Bei einem Absturz oder Alt+F4
  gehen die Plünderungen seit dem letzten Speichern verloren. Das betrifft alle Addons.
- **Taschendiebstahl:** Der Name des Opfers kommt von der letzten Interaktion bzw. dem Ziel unter dem Fadenkreuz.

### Sprachen

Die Texte gibt es auf Deutsch und Englisch; andere Client-Sprachen zeigen Englisch.
Die Erfassung funktioniert in jeder Sprache, Quellen werden aber unter ihrem Namen in der Client-Sprache gespeichert.
Daten aus verschiedenen Client-Sprachen mischen sich deshalb nicht.

## Geplant

- **Datenbanken zusammenführen:** ein kleines externes Werkzeug (ähnlich HarvestMapData), das die Statistiken
  mehrerer Spieler zusammenführt. Eigene und gemeinsame Daten sollen getrennt sichtbar bleiben.
- **Feinere Anzeige:** z. B. für Rohstoffe die Spanne pro Plünderung (Minimum–Maximum) statt nur der Gesamtmenge.
- **Heatmap:** Karte, wo bestimmte Rohstoffe oder Set-Gegenstände besonders häufig droppen, zum gezielten Farmen.
- **Weitere Sprachen:** Übersetzungen (z. B. Französisch) sind willkommen, eine Vorlage ist `lang/en.lua`.

## Beta-Rückmeldung

Am meisten helfen Berichte aus Situationen, die bisher wenig getestet sind: Verliese, Prüfungen, Weltbosse,
Taschendiebstahl, Diebstahl, Spuren, Gamepad-Modus und andere Auto-Loot-Addons.

1. Debug-Ausgabe einschalten: `/wdh_debug` oder im Menü unter *Entwicklung*.
2. Plündern wie gewohnt. Im Chat steht zu jeder Plünderung Quelle, Zone, Art der Quelle und jedes Item mit Kategorie.
3. Fällt etwas auf (falsche Quelle, falsche Kategorie, fehlende Beute, Lua-Fehler), die betreffenden Chatzeilen
   mit kurzer Beschreibung in die Kommentare auf ESOUI schreiben.

## Zusammenspiel mit Auto-Loot-Addons und Beuteanzeigen

What Drops Here? nimmt selbst keine Beute und schließt kein Lootfenster. Es erfasst, was eine Quelle angeboten hat,
nicht nur was genommen wurde – sofern es das Fenster lesen kann.

- **Lykeion's AutoLoot+** (früher *Much Smarter AutoLoot*): „Lootfenster automatisch überspringen“ am besten ausschalten.
  Sonst schließt es das Fenster manchmal, bevor What Drops Here? es liest; dann zählt nur, was im Inventar ankommt,
  und liegen gelassene Beute fehlt. Ist „Autoloot Währungen“ aus, bleibt Gold liegen.
- **Smarter AutoLoot**: keine Besonderheiten. Nur ein Auto-Loot-Addon gleichzeitig nutzen.
- **LootDrop Reborn**: zeigt nur an. „Standard-Beuteverlauf ausblenden“ (dort Standard) unterdrückt die Beutemeldungen
  des Spiels, z. B. für Gold; die Beute kommt trotzdem an.
- Für Handwerksaufträge getestet mit *SimpleDailyCraft* und *Dolgubon's Lazy Writ Crafter*.

## Installation

ZIP von den [Releases](https://github.com/cudddel-spec/WhatDropsHere/releases) laden und nach
`Dokumente\Elder Scrolls Online\live\AddOns\` entpacken, sodass dort der Ordner `WhatDropsHere` liegt.

Optional: [LibAddonMenu-2.0](https://www.esoui.com/downloads/info7-LibAddonMenu.html) für das Einstellungsmenü,
[LibSets](https://www.esoui.com/downloads/info2241-LibSets.html) für das Fenster „Sets der Zone“.

## Entwicklung

- Das Repository liegt **nicht** im `AddOns`-Ordner: Minion ersetzt bei jedem Update den ganzen Addon-Ordner
  (samt `.git`, `docs`, `tools`). `python tools/deploy.py [AddOns-Ordner]` kopiert die Spieldateien zum Testen nach
  `AddOns/WhatDropsHere` (Standard: `%ESO_ADDONS%` bzw. `D:\Dokumente\Elder Scrolls Online\live\AddOns`), danach `/reloadui`.
- `python tools/build_release.py` baut `dist/WhatDropsHere-<Version>.zip` mit nur den Dateien, die Spieler brauchen.
- `docs/` enthält das Konzept mit Testprotokollen und offenen Fragen sowie die ESOUI-Beschreibungen (Deutsch und Englisch) und die Änderungsliste für ESOUI.
- Fehler und Ideen gern als [Issue](https://github.com/cudddel-spec/WhatDropsHere/issues).
- **KI:** Der Code wurde nach Vorgaben des Autors mit einem KI-Assistenten (Claude von Anthropic) geschrieben und im Spiel getestet.
- Einzige globale Variable ist `WhatDropsHere` (dazu die SavedVariables `WhatDropsHere_Saved`). Die Loot-Events sind immer angemeldet,
  weil jede Plünderung gespeichert wird; `EVENT_MONEY_UPDATE` nur, solange ein von Auto-Loot geleertes Fenster auf Beute wartet.
- `WhatDropsHere_Saved` ist nach Server und Account getrennt: `WhatDropsHere_Saved[Server][@Account]`.
  Bis 0.3.1 hieß sie `WDH_Saved` und galt für alle; die alten Daten übernimmt der erste Account, der sich nach dem
  Update einloggt. `WDH_Saved` steht nur noch für diese Übernahme im Manifest und fällt vor 1.0 weg.

## Danke

- **Votan's Fisherman** (votan): Idee, Informationen direkt am Fadenkreuz zu zeigen
- **HarvestMap** (Shinni): Rohstoffvorkommen an der Art der Interaktion erkennen
- **Much Smarter AutoLoot** (Lykeion): Gold des Lootfensters aus `LOOT_SHARED` lesen
- **LibSets** (Baertram): Set-Daten für das Fenster „Sets der Zone“ (optionale Bibliothek)

Aus diesen Addons wurde kein Code kopiert.

## Lizenz

MIT, siehe [LICENSE](LICENSE).
