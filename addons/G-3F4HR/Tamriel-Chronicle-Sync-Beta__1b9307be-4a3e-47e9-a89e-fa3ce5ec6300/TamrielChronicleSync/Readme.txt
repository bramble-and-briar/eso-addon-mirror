TAMRIEL CHRONICLE SYNC  |  0.7.0  |  Deutsche Testfassung
Stand 29.12.2026  ·  ESO-API 101051  ·  3.068 Quest-IDs  ·  Setdaten aus ESO

ZWECK

Übertrage deinen Charakterbogen, das Stickerbuch für den aktuellen Server
sowie Sammlungen, Questabschlüsse und Puppentests getrennt per QR-Code.
Du startest jede Abfrage selbst. Keine weiteren Add-ons erforderlich.

Das Add-on liest nur im Spiel. Es erstellt keine SavedVariables, enthält
keinen Webzugang und schickt keine Nachrichten an andere Spieler.
Du überträgst die Daten selbst per QR-Code. Die bisherigen Scans laufen nur
außerhalb des Kampfes. Nur der Puppentest zeichnet Kampfdaten auf.

SAMMLUNGEN   ·   NEU IN 0.7.0

  1. Außerhalb des Kampfes /tcsync collect eingeben. Die Abfrage dauert
     einen Moment. Der Export enthält Objektnamen aus der Spielsprache,
     Kategorien und ESO-IDs. Eigene Spitznamen werden nicht abgefragt.
  2. In der Chronik „Sammlung“ und „PS5-Import“ öffnen. Konto und Server
     prüfen. Die Kamera bleibt beim Blättern aktiv. Erst nach der Bestätigung
     mit R2 weiterblättern. L2 geht zurück. „Ansicht“ wechselt die Größe.
  3. Anzahl und Vorschau prüfen, dann bestätigen. Bei großen Sammlungen
     kannst du die Kamera beenden und einen Teil übernehmen. Für die
     automatische Zuordnung empfiehlt sich ein vollständiger Durchlauf.

TCO1 erfasst die unterstützten Kategorien aus den ESO-Sammlungen. Es zählen
eigene Freischaltungen, bekannte Farben und mindestens einmal geborgene
Antiquitäten. Ein Hinweis oder eine Spur allein genügt nicht. Bei Fragmenten
zählt der aktuell gemeldete Besitz. Der Import entfernt keine Häkchen, auch wenn
ein Fragment später verbraucht wird. Abo- und Testfreischaltungen sind ausgeschlossen.
Hausgäste zählen nur bei passender Unterart. Andere Einrichtungsgegenstände,
Häuser, DLCs und Monturstile sind nicht Teil dieses Exports.

Die Chronik unterscheidet ESO-IDs und Wiki-Seitenzahlen. Bei abweichenden
Übersetzungen können zwei Einträge dasselbe Objekt beschreiben. Die Auswahl
„PS5 · Nicht verknüpft“ zeigt separate Objekte. In ihren Details kannst du
den passenden Katalogeintrag auswählen. Die Zuordnung bleibt gespeichert.

Die Befehle /tcsync qr und /tcsync dps mit ihren Zusätzen bleiben gültig.

PUPPENTEST   ·   BETA

  1. Stelle dich allein vor eine Übungspuppe mit vollem Leben. Gib vor dem
     Kampf /tcsync battle ein. Warte auf „Bereit“. Greife innerhalb von zwei
     Minuten an. „Messung gestartet“ bestätigt die erkannte Puppe.
  2. Die erste erkannte Puppe bleibt das einzige Ziel der Messung. Kämpfe
     bis zum Ende oder beende einen Teiltest mit /tcsync battle stop.
     Gemessen wird vom ersten bis zum letzten erfassten Schadenstreffer.
     Die Wartezeit bis zur Abschlussmeldung zählt nicht dazu.
  3. Öffne außerhalb des Kampfes mit /tcsync battle qr die letzte Messung.
     Mit R2 und L2 blätterst du, „Ansicht“ ändert die Größe. Wähle in
     der Chronik den passenden Charakter, dann „Builder“, „Kampfanalyse“
     und „Kampf importieren“. Scanne alle Seiten und prüfe die Vorschau.
     Der Bericht verändert weder den Charakterbogen noch den Buildplan.
  4. Übertrage das Ergebnis vor dem nächsten Start. Das Add-on hält nur
     den letzten Bericht im Arbeitsspeicher. Ein neuer Test, ein Neuladen
     der Oberfläche oder /tcsync battle aus löscht ihn. Gebietswechsel
     brechen eine laufende Messung ab.

Während der Messung zeigt /tcsync battle den Status. Fehlt „Messung gestartet“,
prüfe die Meldung zu Puppenkennung oder Ziel-ID. Ohne eindeutige Erkennung
entsteht kein Bericht. Nach erkanntem Zielende läuft eine Sekunde nach.
Sonst endet die Messung nach vier Sekunden Trefferpause außerhalb des
Kampfes, nach 15 Sekunden ohne Treffer oder nach spätestens 15 Minuten.

TCD2 überträgt Zeit, Ziel, Schaden je Fähigkeit und Herkunft, kritische
Treffer, Schaden über Zeit, beobachtete Effektdauern und Stichproben
der Ressourcen. Eigene Begleiterkreaturen und Gefährten zählen separat
zum Gesamtschaden. Schaden anderer Spieler wird ausgeschlossen. Der
Zielname und die maximalen Lebenspunkte hängen von den ESO-Meldungen ab.
Visiere die Puppe während des Tests an. Es gibt keine automatische
Verknüpfung mit einem vorher gemessenen Build und keine DPS-Prognose.

Neu ab 0.6.1 sind die gemeinsamen Laufzeiten der acht Statuseffektarten
auf der erkannten Puppe. Die Messung erfasst Verbrennung, Vergiftung,
Blutend, Unterkühlung, Verwirrung, Verseuchung, Durchtrennung und Überladen.
Sie fasst gleiche Arten zusammen. Für jede beobachtete Kombination wird
die Gesamtdauer übertragen. Die Reihenfolge der Kombinationen bleibt lokal.
Ein Treffer allein belegt keine Dauer. Unklare Zeitspannen, fehlende
Meldungen oder weitere Spieler können das Ergebnis beeinflussen. Bei
mehr als 4.096 gemeldeten Statusintervallen endet die Erfassung weiterer
Intervalle. Die Chronik weist auf unvollständige Messungen hin.

Leisteneinsätze, Waffenwechsel sowie leichte und schwere Treffer werden
in einem 20-ms-Raster exportiert. Schaden wird zusätzlich je zwei Sekunden
summiert. Einzelne Schadensticks haben keinen eigenen Zeitstempel im Code.
Die Weaving-Quote ist eine zeitliche Zuordnung, keine Eingabeaufzeichnung.
Fehlende Effekte und unbekannte Angriffsarten bleiben möglich. Bis zu
200 Fähigkeiten, 180 Schadenszeilen, 100 Effekte und 2.400 Aktionen passen
in den Bericht. Bei Platzmangel entfallen zuerst Namen, danach Aktionen.
Hinweise in der Chronik zeigen erkannte Kürzungen. Maximal 40 QR-Seiten.
Die Codes enthalten weder Konto- noch Charakternamen. Sie können aber
Rückschlüsse auf Fähigkeiten und Spielweise erlauben.

CHARAKTERBOGEN   ·   WAFFENVERGLEICH

  1. Wähle den gewünschten Charakter aus. Bleibe außerhalb eines Kampfes,
     warte kurzzeitige Effekte ab und verwende die normale Waffenleiste.
     Gib /tcsync char in den Chat ein und bleibe zunächst auf dieser Leiste.
  2. Warte auf „Vorne gemessen“ oder „Hinten gemessen“. Wechsle dann
     einmal die Waffen und warte gut eine Sekunde. Die Messung funktioniert
     in beiden Richtungen. Bei Erfolg öffnet sich die QR-Ansicht.
     Das Add-on wartet höchstens etwa eine Minute. Abbruch mit /tcsync aus.
     Ändert sich der ausgelesene Build, starte neu. Bei nur einer verfügbaren
     Leiste nimmt /tcsync char1 nur deren Werte auf. Die andere bleibt leer.
  3. Wähle in „Meine Chronik“ das passende Profil. Öffne PS5-Import und
     „Charakter“. Scanne alle Seiten dieses Durchlaufs, einschließlich der
     ersten Seite. Wechsle mit R2 und L2 zwischen den Codes. „Ansicht“
     ändert die Größe. „Erster Code“ springt zum Anfang. Für eine neue
     Messung schließe die Ansicht und starte den Befehl erneut.
  4. Prüfe in der Vorschau Waffen, Setnamen, Eigenschaften, Fertigkeiten,
     CP-Sterne und Werte. Δ ist der Wert hinten abzüglich des Werts vorne.
     Vergleiche unter „Werte“ Bufffood und Mundus mit den aktiven Effekten
     in ESO. Die Restzeit gilt für den Scan. Kontrolliere die Zuordnung.
     Erst die Bestätigung ersetzt den letzten Bogen dieses Charakters.
     Quests und Stickerbuch bleiben unberührt.

BUFFFOOD UND MUNDUS

Die Messung übernimmt die Gesamtwerte mit angewendeten Boni direkt aus
dem Spiel. Die Chronik zeigt erkannte Speisen, Getränke und Mundussteine
zusätzlich an. Sie addiert die Boni kein zweites Mal. ESO kann mehreren
Rezepten denselben Effekt zuordnen. In diesem Fall erscheint der Effektname.
Unbekannte Effekt-IDs können fehlen. „Kein Bufffood erkannt“ schließt eine
aktive Mahlzeit deshalb nicht aus. Ein Fragezeichen bei der Anzahl im
Add-on bedeutet, dass die Abfrage nicht verfügbar war.

Lass deine Mahlzeit aktiv. Wechsle nach der ersten Messung die Waffe.
Wenn ein erkannter Effekt ausläuft oder ein anderer Mundusstein aktiv wird,
starte die Messung neu. Die Restzeit im Bogen ist eine Momentaufnahme.
Die Beschreibungen stammen aus den aktiven Effekten, sofern ESO sie liefert.

PASSIVE FÄHIGKEITEN UND KLASSENMEISTERSCHAFT

Unter „Skills“ im Charakterbogen findest du drei Ansichten.

  Aktiv           Deine beiden Fertigkeitsleisten.
  Passiv          Erlernte Ränge und Maximalränge aus aktiven, entdeckten
                  Fertigkeitslinien. Suche nach Namen, Linie oder Kategorie.
                  „Offene Ränge“ zeigt auch nicht erlernte Fähigkeiten.
                  Voraussetzungen und verfügbare Punkte separat prüfen.
  Meisterschaft   Gewählte Klassenmeisterschaften, ihre Beschreibungen,
                  falls ESO diese liefert, und weitere Optionen.

Gemeldet wird der bestätigte Stand des Charakters. Übernimm Änderungen an
der Skillung im Spiel vor dem Export. Die Passivanzahl zählt erlernte
Fähigkeiten jeweils einmal, auch wenn sie mehrere Ränge haben. Gewählte
Klassenmeisterschaften werden getrennt gezählt. Championpunkte, aktive
Fähigkeiten und Gefährten gehören zu keiner dieser beiden Zahlen.
Eine erlernte Passive kann eine bestimmte Waffe oder Situation voraussetzen.
Es werden keine zusätzlichen Boni auf die Messwerte aufgeschlagen.

Ändert sich die Auswahl zwischen den Waffenmessungen, startet die
Übertragung erst nach einer neuen Messung. Bei „Teil“ oder fehlender
Abfrage prüfe das Fertigkeitenmenü und wiederhole den Scan. Einen
unvollständigen Stand musst du nicht übernehmen. Bereits gespeicherte
ältere Bögen bleiben bis zur Bestätigung lesbar. Für Passiva und
Klassenmeisterschaften ist ein neuer Scan ab Version 0.5.0 nötig.

Für bekannte deutsche Namen und IDs gibt es eine feste Kurzschreibweise.
Erst wenn der Name und die ID übereinstimmen, wird der kurze Code genutzt.
Andere Bezeichnungen werden ausgeschrieben. Die Zahl der QR-Seiten hängt
vom Charakter ab. Jeder Durchlauf ist eigenständig.

TCH3 enthält Messzeit, API-Version, Stufe, Klasse, Volk, Attribute,
Ausrüstung einschließlich belegter Giftplätze, Fertigkeitsplätze, CP,
Werte, erkannte Bufffood- und Munduseffekte, Passiva und Meisterschaften.
TCH2 enthält keine Passiva oder Meisterschaften. In TCH1 fehlen zusätzlich
die Angaben zu Bufffood und Mundus. Keines der Formate enthält
Charakter- oder Kontonamen. Codes und Fotos können
deinen Build verraten. Veröffentliche sie nur, wenn du ihn teilen willst.
Das Add-on ändert keine
Ausrüstung, Fertigkeiten oder CP und wechselt die Waffe nicht selbst.

SETGEGENSTÄNDE   ·   STICKERBUCH

  1. Melde dich auf der richtigen Plattform und dem richtigen Server an.
     Der Stand gilt für alle Charaktere dieses Kontos auf dem Server.
     Gib außerhalb eines Kampfes im Gamepad-Modus /tcsync sets ein.
  2. Warte, bis „Code 1 von …“ und das vollständige QR-Muster erscheinen.
     Prüfe die Anzahl der Teile und die Meldung „ungeklärt“. Unklare
     Sets werden beim Export ausgelassen. Die erste betroffene Set-ID
     und der Grund stehen gegebenenfalls unter der Anzahl.
  3. Öffne in der privaten Chronik auf dem Handy „Sets“ und den PS5-Import.
     Scanne den Code oder wähle ein Foto mit vollständigem weißem Rand.
     Bei mehreren Codes blätterst du mit R2 weiter und mit L2 zurück.
     Scanne jede Seite einmal. Die Chronik zeigt an, welche noch fehlen.
     „Ansicht“ wechselt die Darstellungsgröße. /tcsync sets2 öffnet die
     zweite Ansicht direkt. Beim Übertragen das Importfenster offen lassen.
  4. Vergleiche die Gesamtzahl und prüfe einzelne Sets in der Vorschau.
     Bestätige erst danach. Vorhandene Häkchen und Notizen bleiben erhalten.
     Lass die Chronik geöffnet, bis „Synchronisiert“ erscheint.

Der Export enthält nur Sets mit mindestens einer bestätigten Freischaltung.
Er liest die Teile aus der Gegenstandsset-Sammlung. Handwerkssets, die
Inventarmenge, Eigenschaften und Beute ohne Freischaltung werden nicht
übertragen. Nach neuen Freischaltungen kannst du „Neu prüfen“ wählen
und mit einem frischen Import ab Seite 1 beginnen. Vermische keine
verschiedenen Stände. Bei unklaren Ergebnissen die Sammlung im Spiel öffnen,
erneut prüfen und vor dem Übernehmen vergleichen.

Jeder Code im Format TSS1 enthält einen Teil der kompakten Daten mit
Set-IDs, verfügbaren und freigeschalteten Plätzen sowie Prüfwerten.
Ein gewöhnlicher QR-Leser zeigt Text. Konto, Name, Server und Anmeldedaten
stehen nicht darin. Wer die Codes sieht, kann den Sammlungsstand lesen.
Halte sie bei Screenshots und Streams verdeckt. Die private Chronik ist
ein separates Projekt. Unbekannte IDs werden beim Import angezeigt und
übersprungen. Dieses Add-on gewährt keinen Zugang zur Chronik.

QUESTS   ·   EIN CODE PRO CHARAKTER

  1. Mit dem gewünschten Charakter außerhalb eines Kampfs im Chat
     /tcsync quests eingeben. Alternativ /tcsync starten und mit „Ansicht“
     zu „QR-Export“ wechseln. Für den grafischen Export ist der
     Gamepad-Modus erforderlich.
  2. Warte, bis du ein schwarz-weißes Muster mit weißem Rand und drei
     großen Quadraten in den Ecken siehst. Bleibt die Fläche einfarbig
     oder ist der Code schwer lesbar, drücke im QR-Export R2. Die zweite
     Ansicht kannst du auch direkt mit /tcsync qr2 öffnen. Beide Ansichten
     zeigen denselben Code. Ein Scan genügt.
  3. Wähle in der privaten Chronik den passenden Charakter aus. Öffne unter
     „Meine Chronik“ den PS5-Import. Scanne den Code oder wähle ein Foto
     mit dem gesamten weißen Rand. Ein gewöhnlicher QR-Leser zeigt den
     Text im TCS1-Format an. Die Chronik ist ein separates Projekt. Dieses
     Add-on gewährt keinen Zugang und enthält keine Anmeldedaten.
  4. Vergleiche die Gesamtzahl im Import mit den bestätigten Abschlüssen
     im Spiel. Übernimm die neuen Häkchen erst bei Übereinstimmung.
     Bereits gesetzte Häkchen bleiben erhalten.

Ein Code enthält nur die doppelt bestätigten Abschlüsse im regulären
Katalog und technische Prüfwerte. Die 3.068 Positionen sind nach numerischer
Quest-ID sortiert. Namen, Server, PSN-ID und Notizen sind nicht enthalten.
Wer den Code sieht, kann den Questfortschritt auslesen. Behandle auch
Screenshots entsprechend. Bei einer abgebrochenen Abschlussliste oder null
bestätigten Abschlüssen wird kein QR-Code erstellt.

Bei Lesefehlern näher herangehen, den weißen Rand im Bild lassen und
Spiegelungen vermeiden. Als Alternative einen Screenshot verwenden. Öffnet
sich die Ansicht nicht, funktioniert /tcsync kurz 1799 als Texttest.

INSTALLATION

PS5
  Ein lokales ZIP lässt sich auf der PS5 nicht direkt installieren. Für einen
  Konsolentest muss das Add-on zuvor über Bethesda veröffentlicht sein.
  Eine Beta ist öffentlich sichtbar. Ein Entwurf reicht für die Installation
  im Spiel nicht aus. Nach einer Veröffentlichung in der Erweiterungssuche
  nach Tamriel Chronicle Sync suchen, installieren und aktivieren.
  Die persönliche Chronik und die Ergebnisse bleiben davon getrennt.

Windows mit ESO
  Entpacke den Ordner TamrielChronicleSync nach
  Dokumente\Elder Scrolls Online\live\AddOns\
  Im Unterordner TamrielChronicleSync muss direkt die Datei
  TamrielChronicleSync.addon liegen. Aktiviere die Erweiterung im Spiel.
  Nutze den Gamepad-Modus für die grafische Ansicht. Bei Tastatur und Maus
  erscheint eine Textausgabe. Ein PC-Charakter liefert nur seine eigenen Daten.

KURZTEST FÜR QUESTS

  1. Mit dem gewünschten Charakter außerhalb eines Kampfes den Chat öffnen.
  2. /tcsync eingeben und warten, bis der Abgleich beendet ist.
  3. Ansicht durchschalten, mit den angezeigten Tasten blättern und schließen.
  4. Eine sicher abgeschlossene Hauptquest, eine alte erledigte Nebenquest
     und eine noch aktive, einmalige Quest auswählen. Verwende die IDs aus
     der Chronik. Beispiel für die Eingabe mehrerer IDs
     /tcsync 4296 4887 1799
     Die Beispiel-IDs sagen nichts über deinen tatsächlichen Fortschritt aus.
  5. Bei Bedarf die aktive Quest abschließen und neu prüfen. Vergleiche die
     Zeile vor und nach der Abgabe. Bei einer Abweichung die ID, beide Spalten,
     die Spielversion und den erwarteten Stand nennen. Private Daten abdecken.

BEFEHLE

  /tcsync quests         Questabschlüsse zeigen, auch /tcsync qr
  /tcsync qr2            QR-Code mittig anzeigen (Ansicht B)
  R2 oder L2             Beim Questexport zwischen A und B wechseln
  /tcsync char           Charakterbogen mit gemessenem Waffenwechsel
  /tcsync char1          Nur die Werte der gerade aktiven Leiste messen
  /tcsync battle         Puppentest vorbereiten oder Status lesen
  /tcsync battle stop    Mit bisherigem Schaden beenden
  /tcsync battle qr      Letzten Bericht nach Kampfende öffnen
  /tcsync battle aus     Abbrechen und den letzten Bericht löschen
  /tcsync sets           QR-Export des Stickerbuchs auf diesem Server
  /tcsync collect        Sammlungen dieses Servers
  /tcsync sets2          Stickerbuch mit großer Anzeige öffnen
  R2 oder L2             Bei mehrseitigen Exporten blättern
  Ansicht                Bei mehrseitigen Exporten die Größe wechseln
  /tcsync                Abgleich mit sechs Beispielen
  /tcsync 1799           Eine Stadt in Schwarz
  /tcsync 1799 4887      Eigene Stichprobe mit bis zu sechs regulären IDs
  /tcsync kurz 1799      Textausgabe im eigenen Chatfenster
  /tcsync help           Kurzinfo, auch hilfe oder ?
  /tcsync aus            Schließen oder Abbrechen

  /chronik funktioniert als Kurzname, sofern er frei ist. Ist /tcsync durch
  ein anderes Add-on belegt, verwende /tamrielchroniclesync.

ERGEBNISSE DES QUESTABGLEICHS

  Einzeln   HasCompletedQuest für die angegebene ID.
  Liste     Vorkommen in der Folge aus GetNextCompletedQuestId.
  Ja / Ja   Beide API-Abfragen zeigen einen Abschluss an. Die Ansichten
            „Bestätigte Abschlüsse“ und „Bestätigte IDs“ enthalten nur diese IDs.
  Nein / Nein
            Kein Nachweis. Das ist kein Beweis, dass die Quest spielbar
            oder sicher unerledigt ist. HasQuest prüft zusätzlich das Tagebuch.
  Ja / Nein oder Nein / Ja
            Abweichung. Siehe die Ansicht „Prüffälle“.
  ?         Antwort fehlt oder die Liste wurde vorzeitig abgebrochen.
  Erledigt + aktiv
            Die ID ist bereits bestätigt und erneut im Tagebuch.

Der Zähler umfasst die 3.068 regulären IDs des Katalogs, ohne Allianz- oder
Gebietsfilter und ohne 104 Archiveinträge. Andere IDs in der ESO-Liste zählen
unter „davon außerhalb“. Darunter können ältere, neue oder weitere interne
Varianten sein. Ein prüfbares Ergebnis ist noch kein erreichbares 100-%-Ziel.
Wiederholungen derselben ID zählen einmal. Die beiden Abfragen können auf
denselben Spieldaten beruhen. Sie garantieren keine lückenlose Historie.

Jede Seite „Bestätigte IDs“ enthält eine separate JSON-Liste mit bis zu 72
IDs zum Ablesen oder für einen Screenshot. Die Anzeige erzeugt keine Datei.
Die Textausgabe zeigt die Stichprobe und die Summen.

Der Questexport wurde mit Version 0.2.1 auf PS5 erfolgreich genutzt.
Der Setexport in Version 0.3.0 wurde ebenfalls auf der PS5 getestet.
Ausrüstung und aktive Fertigkeiten wurden mit 0.4.0 auf PS5 geprüft.
Bufffood und Mundus wurden mit Version 0.4.1 auf PS5 geprüft.
Passiva und Klassenmeisterschaften in 0.5.0 wurden auf PS5 geprüft.
Der Puppentest mit 0.6.0 wurde auf PS5 genutzt.
Die zusätzliche Statusmessung in 0.6.1 wurde mit simulierten Spieldaten
geprüft. Ein Praxistest der neuen Messung auf PS5 steht noch aus.

Für den Sammlungsimport 0.7.0 wurden Testdaten und QR-Bilder geprüft.
Die Bestätigung direkt im PS5-Spiel steht noch aus.

QUELLEN

Sammlungs-, Farb- und Antiquitätenabfragen gemäß ESO-UI, API 101051.
Fertigkeitsabfragen gemäß ESO-UI, API-Version 101051.
Namens- und ID-Abgleich für die Kurzschreibweise mit deutschen Spieldaten
aus LibMultilingualName und dem Tamriel-Almanach. Keine Installation nötig.
https://github.com/esoui/esoui/blob/live/esoui/ingame/skills/playerskillsdata.lua
https://www.esoui.com/downloads/info2666-LibMultilingualName.html
https://www.elderscrollsportal.de/almanach/Online:Fertigkeiten

Effekt-IDs für Speisen und Getränke wurden mit öffentlich dokumentierten
ESO-Daten abgeglichen. Die Erweiterung benötigt keine externe Bibliothek.
https://www.esoui.com/forums/archive/index.php/t-6313.html
https://github.com/Solinur/LibCombat/blob/master/LibCombat/LibCombat.lua
https://www.esoui.com/downloads/fileinfo.php?id=3170&page=23&so=oldest

Encoder.lua basiert auf luaqrcode von Patrick Gundlach und Mitwirkenden
in der ESO-Portierung von LibQRCode 1.0.8. BSD-3-Clause, vollständige
Lizenz in Encoder.lua. Der Einstiegspunkt ist auf dieses Add-on begrenzt.
https://github.com/speedata/luaqrcode
https://www.esoui.com/downloads/info4102-LibQRCode.html

https://github.com/esoui/esoui/blob/live/ESOUIDocumentation.txt
https://hilfe.elderscrollsonline.com/app/answers/detail/a_id/69630
https://www.esoui.com/forums/showpost.php?p=52738&postcount=9
https://www.esoui.com/forums/faq.php?faq=install
https://account.elderscrollsonline.com/add-on-terms

Numerische Referenzen aus dem Katalog der Chronik von Tamriel. Die Titel im
Spiel liefert die ESO-API. Mit Dank an LibQuestData (Sharlikran und Team),
LibUespQuestData (Enodoc), UESP und den Tamriel-Almanach.
https://www.esoui.com/downloads/info2625-LibQuestData.html
https://www.esoui.com/downloads/info2484-LibUespQuestData.html
https://en.uesp.net/wiki/Online:Quests
https://www.elderscrollsportal.de/almanach/Online:Quests

This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.

--[[
-------------------------------------------------------------------------------
-- LibQuestData
-------------------------------------------------------------------------------
-- Original data sources: SnowmanDK (Destinations), CaptainBlagbird (Quest Map)
-- Initial integration and library creation by Sharlikran
-- LibQuestInfo created 2020-05-17, renamed to LibQuestData 2020-06-13
-- Maintained by Sharlikran since 2020-05-17
--
-------------------------------------------------------------------------------
-- License: MIT License
--   Permission is hereby granted, free of charge, to any person obtaining a copy
--   of this software and associated documentation files (the "Software"), to deal
--   in the Software without restriction, including without limitation the rights
--   to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
--   copies of the Software, and to permit persons to whom the Software is
--   furnished to do so, subject to the conditions in the LICENSE file.
--
-------------------------------------------------------------------------------
-- Data Integrity and Attribution Notice:
-- While quest information can be collected using the ESO API, the compiled
-- dataset in LibQuestData is the result of years of effort by multiple addon
-- projects and contributors. This includes legacy data from Quest Map and
-- Destinations, merged and maintained with continued contributions since 2020.
--
-- Reuse, redistribution, or repackaging of the quest data (in whole or part)
-- without permission is discouraged. Claiming authorship of derived works
-- without proper attribution violates the intent of open collaboration and
-- disrespects the extensive effort by past and present contributors.
-------------------------------------------------------------------------------

MIT License

Copyright (c) Sharlikran and contributors. Original data sources: SnowmanDK (Destinations), CaptainBlagbird (Quest Map).

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.