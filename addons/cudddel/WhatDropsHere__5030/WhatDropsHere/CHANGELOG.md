# Änderungen

## 0.7.2-beta (31.12.2026)

- Gleichnamige Quellen dicht nebeneinander (z. B. Vorkommen eines Fundberichts, mehrere Leichen) mit genau derselben Beute
  wurden manchmal für dieselbe, erneut geöffnete Quelle gehalten und nicht gezählt. Schon genommene Beute gilt jetzt nicht
  mehr als liegen geblieben.

## 0.7.1-beta (30.12.2026)

- Rohstoffe, deren Abbau länger als drei Sekunden dauert (z. B. Erz ohne den passenden Championpunkt), wurden nicht gezählt,
  wenn ein Auto-Loot-Addon das Lootfenster sofort leerte („Plünderung ohne Namen der Quelle verworfen“).
- Die Ernte wird jetzt vom Tastendruck bis zur Beute verfolgt, ohne feste Zeitgrenze. Wer bei dicht stehenden Vorkommen
  (Fundberichte) schon während der Ernte das nächste anklickt, bekommt die Beute trotzdem dem richtigen zugeordnet.
- Ein wiederholt gemeldetes leeres Lootfenster zählt eine Ernte nicht mehr doppelt.

## 0.7.0-beta (30.12.2026)

- **Rohstoffe aller Zonen zusammengefasst:** Am Fadenkreuz und mit `/wdh` zeigt ein Rohstoffvorkommen oder
  eingesammeltes Kleintier (Schmetterling, Fackelkäfer …) die Statistik aus
  allen Zonen zusammen, auch in Zonen, in denen man es noch nie abgebaut hat. Spuren erscheinen nur für die aktuelle Zone
  und beziehen sich auf die Plünderungen dort. Fischgründe, Truhen, Psijik-Portale und Diebesgut bleiben je Zone getrennt.
  Gespeichert wird weiterhin je Zone; im Menü abschaltbar (je Charakter). Idee aus dem ESOUI-Forum.
- **Leichen zählen nur noch, wenn „Beute zusammenfassen“ aus ist.** Ist diese Spieleinstellung an, liegt die Beute mehrerer
  Leichen in einem Fenster unter nur einem Namen; das Spiel meldet das nicht, und bisher zählte alles für diesen einen Gegner.
  Ein Hinweis am Fadenkreuz (abschaltbar) zeigt an Leichen, dass sie nicht gezählt werden. Das Menü zeigt den Stand der
  Einstellung und hat einen Knopf zum Ausschalten. Alle anderen Quellen zählen wie bisher.
- Vorhandene Einträge „Sammelplünderung“ werden beim ersten Login gelöscht. Andere Einträge bleiben; was früher mit
  eingeschalteter Einstellung bei einem Gegner gezählt wurde, lässt sich nicht mehr trennen.
- Nach einem Zonenwechsel konnte am Fadenkreuz noch die Statistik der vorigen Zone stehen, wenn man als Nächstes eine
  Quelle mit demselben Namen anvisierte.

## 0.6.0-beta (24.12.2026)

- **Fischgründe:** Fing man an einem Fischgrund zweimal hintereinander denselben Fisch, galt der zweite Fang als
  „erneut geöffnet“ und wurde nicht gezählt. Fischgründe sind jetzt von dieser Erkennung ausgenommen und zählen als
  Rohstoff (Anzeige-Schwelle „Rohstoffe“) statt als Behälter. Gefangene Fische haben eine eigene Kategorie „Fisch“.
- Ist **Votan's Fisherman** installiert und „Loot im HUD anzeigen“ dort eingeschaltet, blendet WhatDropsHere seine
  Anzeige an Fischgründen aus, damit die Beute nicht doppelt erscheint. Erfasst werden Fischgründe weiterhin
  (`/wdh`). Wer lieber die Statistik von WhatDropsHere sieht, schaltet die Option in Fisherman aus. Gilt für bereits
  erfasste Fischgründe ab dem nächsten Fang.
- **Fenster mit den Sets der Zone** auf dem HUD (Überschrift: Name der Zone): alle Sets, die in der aktuellen Zone droppen, mit dem Stand deiner
  Set-Sammlung (z. B. „12/22“) und wie viele Teile du hier schon gefunden hast. Die vollständige Liste kommt aus
  LibSets (optional); ohne LibSets stehen nur die selbst gefundenen Sets darin. Gewölbe, Städte usw. ohne eigene Sets
  zeigen die Sets der übergeordneten Zone. Mit LibSets nach Art getrennt und im Menü einzeln schaltbar: Beute in der
  offenen Welt (auch öffentliche Verliese), Antiquitäten (mythische Gegenstände), herstellbare Sets (Standard aus), Sets aus Verliesen und Arenen und Sets
  aus Prüfungen – die beiden letzten nur im jeweiligen Verlies, in der Arena oder der Prüfung. Dort steht die Schwierigkeit in der Rubrik (z. B. „Prüfung (Veteran)“), und im normalen Modus fehlen die perfektionierten Sets, die nur im Veteranenmodus droppen. Verschiebbar mit dem Mauszeiger, im Kampf und in Menüs ausgeblendet.
  Ein- und ausblenden mit `/wdh_sets`, per Tastenbelegung oder im Menü (je Charakter).
- **Leuchtende Tinte** (Zutat fürs Schreiben) hat eine eigene Kategorie statt „Sonstiges“. Schon erfasste
  Tinte bleibt bei „Sonstiges“.
- Hinweise aus der automatischen ESOUI-Prüfung: lokale Referenz auf die globale Tabelle in allen Dateien,
  Gold im Lootfenster ohne unnötige Existenzprüfung von `LOOT_SHARED`.

## 0.5.1-beta (05.12.2026)

- **Handwerksaufträge:** Öffnete ein Addon (z. B. SimpleDailyCraft) die Belohnungspakete gleich nach der Abgabe, landete
  deren Inhalt bei der Lieferkiste („Schmiedelieferung“ usw.). Interaktionen, die einen Dialog öffnen, gelten jetzt
  nicht mehr als Beutequelle. Pakete, die ein Addon sofort leert, liefern im Lootfenster keinen Namen: Sie werden jetzt
  unter dem Namen des Behälters erfasst, der kurz vorher im Inventar benutzt wurde (wie von Hand geöffnete Pakete).
  Danke an Hammerschaedel für die Meldung!
- Unidentifizierte Fundberichte (seit Update 47) zählen zur Kategorie „Fundbericht“ statt zu „Sonstiges“. Die Kategorie
  hieß im deutschen Client bisher „Vermessungsbericht“. Schon erfasste unidentifizierte Fundberichte bleiben bei „Sonstiges“.

## 0.5.0-beta (04.12.2026)

- **Verschlossene Truhen je Schwierigkeitsgrad.** Truhen, die man aufschließen muss, werden getrennt nach Schloss
  erfasst: „Truhe (einfach)“, „Truhe (durchschnittlich)“, „Truhe (schwer)“, „Truhe (meisterhaft)“. Die Anzeige am
  Fadenkreuz zeigt schon vor dem Öffnen die Statistik der passenden Stufe. Unverschlossene Truhen (z. B. nach einem
  Dunklen Anker) bleiben „Truhe“. Gilt auch für andere verschlossene Behälter (Tresore beim Diebstahl).
  **Datenverlust:** Die bisherigen Einträge „Truhe“ mischen alle Arten und lassen sich nicht aufteilen. Sie werden beim
  ersten Einloggen gelöscht (Datenversion 4). Ältere Einträge anderer verschlossener Behälter (z. B. Tresore) bleiben
  unter `/wdh_zone` sichtbar, erscheinen aber nicht mehr am Fadenkreuz.
- Vorbereitung für geteilte Daten (Gemeinschaftsdaten, siehe `docs/KONZEPT.md`): Neue Quellen speichern die
  Client-Sprache, in der ihr Name erfasst wurde. Dazu eine zufällige Kennung je Server und Account, die keinen Bezug
  zum @Account hat. Es wird nichts gesendet; die Daten bleiben wie bisher nur in den SavedVariables.
- **Erneut geöffnete Quellen werden jetzt wirklich erkannt.** Lässt man in einer Truhe oder Leiche etwas liegen und
  öffnet sie wieder, wurden die Reste bisher ein zweites Mal gezählt: Das Spiel vergibt beim erneuten Öffnen neue
  Kennungen für die Beute, die bisherige Erkennung griff deshalb nie. Jetzt gilt eine Quelle als erneut geöffnet, wenn
  sie denselben Namen hat, innerhalb von zehn Minuten und höchstens acht Meter entfernt geöffnet wird und genau die
  Reste vom letzten Mal enthält (ohne Gold). Das gilt auch für geknackte Truhen, die beim zweiten Mal unverschlossen sind.
- Rohstoffvorkommen mit langem Abbau (z. B. Eisenerz) wurden als „Truhen und Behälter“ erfasst, weil das Lootfenster
  erst nach mehr als drei Sekunden aufging. Die Art der Interaktion gilt jetzt zehn Sekunden lang. Bereits falsch
  erfasste Vorkommen werden beim nächsten Abbau automatisch korrigiert.

## 0.4.0-beta (22.11.2026)

- **Ausgrabungsstätten.** Der Beifang gelungener Ausgrabungen (Plunder, Ausrüstung, Stilmaterial, Gold, Spuren)
  wird je Ausgrabungsstätte und Zone gezählt und am Fadenkreuz angezeigt. Die Antiquität selbst zählt nicht als Beute,
  misslungene Ausgrabungen zählen nicht. Eigene Anzeige-Schwelle „Ausgrabungsstätten“ im Menü.

- Spuren erscheinen als „Spur: <Antiquität>“ (z. B. „Spur: Thron des Kluftkönigs“). Vorher stand nur der Name
  der Antiquität da, als hätte die Quelle das Möbelstück selbst gegeben.

## 0.3.1-beta (08.11.2026)

- **ESOUI-Regeln:** Nur noch eine globale Variable (`WhatDropsHere`), `EVENT_MONEY_UPDATE` nur noch angemeldet,
  solange ein von Auto-Loot geleertes Lootfenster auf Beute wartet. KI-Hinweis und Danksagungen in der Beschreibung.
- **Daten je Server und Account.** Die SavedVariables heißen jetzt `WhatDropsHere_Saved` (vorher `WDH_Saved`) und sind
  nach Server (EU/NA) und Account getrennt. Die bisherigen Daten übernimmt automatisch der erste Account, der sich nach
  dem Update einloggt; weitere Accounts und der andere Server starten leer.
- LibAddonMenu-2.0 ohne Versionsangabe bei den optionalen Abhängigkeiten (die Prüfung wirkt dort nicht).
- **Herumliegende Gegenstände sind keine eigenen Quellen mehr.** Waffen und Rüstungen, die in der offenen Welt
  herumliegen („Nehmen – Schild" ergibt „Nachtholzschild"), werden nicht mehr gespeichert. Gestohlene Einzelstücke
  ohne Lootfenster (Brot, Flaschen … vom Tisch) landen in einem Sammeleintrag je Zone, „Einzelne Gegenstände [Diebstahl]".
  Ändert Quellen-Schlüssel: vorhandene Daten werden beim ersten Einloggen automatisch umgestellt (Datenversion 3),
  kein Zurücksetzen nötig.
- Mehrere Gegenstände innerhalb von zwei Sekunden ohne Lootfenster nehmen oder stehlen: Ab dem zweiten wurde die Beute
  als „kurz nach Lootfenster" verworfen. Die Nachlauffrist gilt jetzt nur noch nach echten Lootfenstern.

## 0.3.0-beta (07.11.2026)

- **Anzeige-Einstellungen je Charakter.** Jeder Charakter hat seine eigene Anzeige; im Menü lassen sich
  die Einstellungen eines anderen Charakters übernehmen. Beim Update starten alle Charaktere mit den bisherigen Einstellungen.
  Die Daten bleiben für den ganzen Account gemeinsam.
- **Anzeige-Schwelle je Art der Quelle.** Feinde, Truhen und Behälter, Rohstoffe, Kleintiere und Sonstiges und Diebstahl
  haben je eine eigene Schwelle („Aus" oder ab welcher Qualität). Das ersetzt die bisherigen Schalter und die gemeinsame Schwelle.
  `/wdh_show` setzt die Schwelle für alle eingeschalteten Arten.
- **Englische Texte.** Englisch ist jetzt Standard; im deutschen Client bleibt alles deutsch.
  Andere Client-Sprachen (Französisch, Japanisch …) zeigen Englisch.
- Auto-Loot schneller als What Drops Here?: Hat z. B. Much Smarter AutoLoot das Lootfenster schon geleert und geschlossen,
  bevor es gelesen werden konnte, werden Items und Gold jetzt beim Eingang gezählt, statt verloren zu gehen.
- Lootfenster ohne Namen (z. B. die Truhe am Dunklen Anker): Aktualisierungen beim Nehmen der Items
  gehören jetzt zur selben Plünderung, statt als namenlose Plünderung verworfen zu werden.
- `/wdh_reset yes` löscht die Daten in jeder Sprache (im deutschen Client weiterhin auch `/wdh_reset ja`).

## 0.2.0-beta (06.11.2026)

Erste öffentliche Beta.

- Erfassung pro Quelle und Zone: Rohstoffvorkommen, Truhen und Behälter, Leichen, Kleintiere („Nehmen"),
  Taschendiebstahl, Diebstahl, Spuren
- Jeder Fund wird mit Item-ID und Kategorie gespeichert; Stoff und Leder getrennt
- Anzeige am Fadenkreuz, auch für lebende Ziele; im Kampf ausgeblendet
- Anzeige-Filter nach Qualität und nach Art der Quelle (Feinde, Truhen und Behälter, Rohstoffe, Kleintiere und Sonstiges, Diebstahl)
- Sammelplünderungen (Flächenplündern) getrennt gespeichert
- Erneut geöffnete Quellen (Reste, die ein Auto-Loot-Addon liegen lässt) werden nicht doppelt gezählt
- Einstellungsmenü (LibAddonMenu-2.0, optional) und Slash-Befehle
- Debug-Ausgabe standardmäßig aus
- Für Live (API 101051) und Testserver 12.2 (API 101052); neue Trinkets vom Testserver werden erkannt
