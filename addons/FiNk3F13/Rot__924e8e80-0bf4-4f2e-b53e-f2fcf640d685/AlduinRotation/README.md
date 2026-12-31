# Alduin Rotation 0.6.0

Deine vollstaendige Reihenfolge ist jetzt mit 101 Schritten hinterlegt.
Alle Wiederholungen und beide Ultis bleiben erhalten. Die Zeitangaben sind
entfernt. Ansturm = Kritisches Toben, Begleiter = Skelett-Schuetze,
Schaedel = Giftschaedel. Die komplette lesbare Abfolge steht in Reihenfolge.txt.
Diese Textdatei dient zur Kontrolle; das Spiel verwendet die Lua-Datei.

Die vorher geschaetzte 42-Schritt-Abfolge wurde ersetzt. Es werden keine
zusaetzlichen Skills eingefuegt und kein Wiederholungspunkt geraten. Nach dem
letzten gelieferten Schritt endet die Abfolge; /alduin startet ab Vorbereitung.

## HUD und Position

Breites, flaches HUD (900 x 148 UI-Einheiten), sechs kommende Skill-Symbole.
Der naechste Skill ist groesser. V/H und Slotnummer werden aus den tatsaechlich
belegten Leisten abgelesen. Leistenwechsel werden entsprechend angezeigt.

PC: Mit aktivem Mauszeiger am HUD mit linker Maustaste ziehen.
Konsole: Einstellungen > Alduin Rotation > HUD-Position X / HUD-Position Y.
Nach dem Schliessen des Menues wird die neue Position sichtbar.
Die Position wird in AlduinRotationSaved gespeichert. Normal abmelden, damit
ESO die Einstellungen schreiben kann. Zuruecksetzen im Menue oder mit
/alduin resetpos. Das Fenster wird an den Bildschirmraendern begrenzt.

## Bedienung

/alduin: aktivieren und Reihenfolge von vorne starten.
/alduin on bzw. off: aktivieren bzw. deaktivieren.
/alduin status: Version, Profil-Skills, Szene, Fensterzustand und naechster Skill.
Nur diese Fassung installieren und nach Uebernahme UI bzw. Konsole neu laden.
Den Konsolenchat schliessen, um das HUD im eigentlichen Spiel zu sehen.

Die Anzeige enthaelt nur Skills. LA wird selbst dazwischen ausgefuehrt und
weder angezeigt noch als Pflichtbedingung fuer den Fortschritt ausgewertet.
Nur die Benutzung des passenden naechsten Skills schaltet weiter. Warten allein
schaltet nicht weiter. Bei der Schaedel-Kette erkannte IDs werden derselben
Giftschaedel-Aktion zugeordnet; eine Drei-Stapel-Bedingung wird nicht erzwungen.
Der GCD-Hinweis kommt aus der Spiel-API. Nur bei fehlender API wird ein als
ungefaehr gekennzeichneter Rhythmus verwendet. Keine automatischen Eingaben.

Die Skill-Erkennung und die Start-/Szenenfixes bleiben erhalten: Top-Level-HUD,
Neuzeichnen nach Chat/Menue und Wiederbelebung, begrenzter Start-Check.
Keine gespeicherten Kampfverlaeufe oder fortlaufend wachsenden Trefferlisten.

## Pruefung

Lokale Lua-5.1-Tests spielen alle 101 Benutzungen auf deiner Front-/Backbar-
Belegung durch und pruefen an jedem Schritt die sechs Vorschau-Symbole.
Zusaetzlich geprueft: beide Ultis, wiederholte Siphons und Schaedel, GCD,
spaetes Laden, Chat-Rueckkehr, AUS, Draggen, Konsolenregler, Positionsspeicherung
und Zuruecksetzen. Die Abfolge wurde direkt mit deiner normalisierten Eingabe
verglichen. Kein Test der Anzeige auf einer PS5.
