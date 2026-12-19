Frame Spike HUD 1.0.1-test
Autor: FiNk3--F13--

PlayStation/Controller: Live-Anzeige fuer auffaellige UI-Frameabstaende.
Benutzt LibHarvensAddonSettings fuer Einstellungen.

Installation: Ordner FrameSpikeHUD als ein Addon hochladen und aktivieren.
LibHarvensAddonSettings ebenfalls aktivieren. Nach dem Einloggen erscheint
das HUD automatisch links. Einstellungen > Addons > Frame Spike HUD.

Die grossen Zahlen zeigen den aktuellen UI-Frameabstand und die von ESO
gemeldeten FPS. Ein Spike ab standardmaessig 50 ms wird rot mit seinem
vollen Spitzenwert hervorgehoben und bleibt drei Sekunden sichtbar.
Das Diagramm zeigt die letzten 30 Sekunden, pro 0,3 Sekunden den groessten
gemessenen Abstand. Hoehere Werte als die Skala werden grafisch begrenzt,
die Zahlenwarnung wird nicht begrenzt. Die Linie markiert 16,7 ms (60 FPS).

Unten stehen die letzten drei Ereignisse mit Uhrzeit und Gebiet.
In Einstellungen / Details stehen maximal die letzten fuenf mit Kampfzeit,
Boss und optionaler Kartenposition. Alle 40 Eintraege bleiben im begrenzten
Sitzungsspeicher; die Liste wird beim Neuladen verworfen. Zusammenhaengende
Spitzen (hoechstens 0,3 s Abstand) werden zu einem Ereignis zusammengefasst.
Der 30s-Zaehler zeigt Ereignisse, die noch in der begrenzten Liste liegen.

Move UI: rechter Stick verschiebt, Kreuz speichert, Kreis bricht ab.
Der Modus bleibt nun direkt in der aktuellen Ansicht/Einstellungen aktiv.
Verwendet die Konsolen-Stick-Helfer wie Group Buff Panels/LibCombatAlerts;
der rechte Stick wird pro Frame exklusiv fuer das Verschieben verwendet.
Nach 3 Sekunden ohne Stickbewegung wird gespeichert. Kampfbeginn bricht
Move UI ab. Ausserhalb des Verschiebemodus belegt das Addon keine Tasten.
Groesse und Spike-Schwelle in den Einstellungen anpassen.

Chatbefehle:
/fsh           HUD und Messung ein-/ausschalten
/fsh on        einschalten
/fsh off       ausschalten
/fsh move      mit rechtem Stick verschieben
/fsh list      Details der letzten fuenf Ereignisse im Chat
/fsh clear     Diagramm und Ereignisse leeren

Messgrenzen:
Gemessen wird der Zeitabstand von ESO-OnUpdate-Aufrufen im Spiel-HUD.
Keine GPU-Zeitmessung, keine CPU-Aufteilung nach Addons und kein Pingtest.
Menues, Ladebildschirme und Move UI werden von der Messung ausgenommen.
Der erste Frame nach einer Pause setzt die Zeitbasis neu. Unterbricht ein
anderer Prozess das Spiel waehrend eines aktiven HUDs, kann das ebenfalls
als langer Abstand erscheinen. Der Ort beschreibt den aktuellen Standort
nach dem Stocken, keine erkannte technische Ursache. Kartenpositionen
werden nur gelesen, wenn die geladene Karte zur Spielerposition passt.
Ein schon laufender Kampf beim Einloggen hat eine entsprechend unvoll-
staendige relative Kampfzeit. Speicherzahl ist der gesamte Addon-Pool.

Speicher/Last: 100 Diagrammbalken und maximal 40 kurze Ereigniseintraege,
keine Treffer- oder Buff-Aufzeichnung, keine gespeicherte Langzeit-Historie.
Diagramm maximal 10x pro Sekunde, normal 5x; Zeitmessung pro UI-Frame.
Exakter Laufzeitverbrauch und visueller Konsolentest stehen noch aus.

This Add-on is not created by, affiliated with or sponsored by ZeniMax
Media Inc. or its affiliates.
