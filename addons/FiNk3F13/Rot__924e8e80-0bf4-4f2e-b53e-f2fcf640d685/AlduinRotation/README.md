# Alduin Rotation 0.5.1 - Skill-HUD

0.5.1: Eigenes Top-Level-HUD-Fenster statt einfachem GuiRoot-Untercontrol mit
zusaetzlicher Scene-Fragment-Steuerung. Die Anzeige besitzt jetzt genau einen
Sichtbarkeitspfad. Szenenwechsel zeichnen neu; einmalig 50 ms spaeter wird
erneut geprueft, falls der Szenenmanager den Wechsel erst nach dem Callback
meldet. Auch ohne laufenden Kampf/angepeiltes Ziel wird das HUD nach Chat oder
Menue wieder gezeichnet. Wiederbelebung aktualisiert die Anzeige ebenfalls.
Der Szenen-Timer beendet sich nach einem Aufruf; AUS beendet auch diesen Timer.

Der Screenshot aus 0.5.0 bestaetigt geladen/aktiv und 9/9 erkannte Profil-Skills.
HUD: nein ist bei geoeffnetem Chat erwartbar und beweist allein keinen Fehler
der Anzeige im eigentlichen Spiel. /alduin status nennt zusaetzlich den
aktuellen Szenennamen und den Ausblendungszustand des Fensters. Nach /alduin
den Konsolenchat vollstaendig verlassen, um das HUD im Spiel zu pruefen.
Skill-Zuordnungen und Reihenfolge wurden in 0.5.1 nicht geaendert.

Das HUD zeigt nur Skills: den naechsten Skill gross und drei weitere als
Vorschau. Die Beschriftung nennt die vordere/hintere Leiste und Slotnummer.
Leichte Angriffe fuehrt der Spieler selbst zwischen den Skills aus. Es gibt
keine LA-Symbole, LA-Pflichtpruefung oder automatische Eingaben.

Der passende Skillbenutzungs-Event schaltet zum naechsten Schritt. Reines
Warten, leichte/schwere Angriffe und der Videozeitstempel schalten nicht weiter.
Wenn ein vorheriger Profil-Skill fehlt, startet auch der erste tatsaechlich
erkannte Skill das Weiterschalten.

Unter den Icons steht die vom Spiel gemeldete verbleibende globale Abklingzeit.
Bei einem Leistenwechsel oder aktuell nicht benutzbarem Skill steht ein Hinweis.
Nur falls die Cooldown-API fehlt, wird ein als ungefaehr gekennzeichneter
Ein-Sekunden-Rhythmus verwendet. Ein gemeldeter Null-Cooldown wird nicht ersetzt.
Das laufende HUD aktualisiert alle 100 ms; ausgeschaltet, bei Tod und beim
Verlassen der Spielwelt endet dieses Update. Der begrenzte Start-Check bleibt.

Beim ersten Laden dieser HUD-Fassung wird sie einmal aktiviert. Spaeteres
ausdrueckliches Ausschalten wird gespeichert und respektiert.
Nach Uebernahme /reloadui bzw. aktualisierte Konsolenfassung laden.
/alduin startet ab dem ersten erkannten Schritt; /alduin status nennt Version,
Aktivierung, HUD-Zustand und Anzahl erkannter Profil-Skills.

Die bisherige Abfolge mit 42 Schritten bis 60,7 s wurde nicht umgeschrieben.
Sie verwendet acht der neun erkannten Profil-Skills, keinen Filler zwischen
den beobachteten Schritten. Zehn Schritte bleiben als unsicher gekennzeichnet.
Dies ist weiterhin kein vollstaendig bestaetigtes oder endlos wiederholtes
Alduin-Rotationsprofil. Das HUD zeigt diese vorhandene Abfolge an.

Lokale Lua-5.1-Tests: Vier-Skill-Vorschau, Fortschritt ohne LA, ignorierte LA,
echter Null-Cooldown, GCD-Countdown und ungefaehrer Fallback, fehlende Vorbereitung,
spaete Leisten/Texturen/HUD, Szenenwechsel, Migration, AUS und Timer-Ende.
Die Darstellung auf PS5 wurde nicht im Spiel geprueft.

## Archiv: Start- und Ladefixes aus 0.4.1

Desktop-Arbeitsordner: AlduinRotation. Kompletten Ordner mit Manifest und Lua
uebernehmen; nur eine Fassung dieses Addons gleichzeitig installieren.

## Anzeige starten

- /alduin: Anzeige aktivieren und ab Vorbereitung starten, auch ohne Gegnerziel.
- /alduin on: aktivieren und aktuelle Vorbereitung anzeigen.
- /alduin off: deaktivieren und Anzeige/Updates beenden.
- /alduin status: Version, Aktivierung, HUD-Sichtbarkeit, Anzahl erkannter
  Profil-Skills und naechsten erkannten Schritt im Chat anzeigen.

Nach einem Datei-Update UI neu laden bzw. aktualisierte Konsolenfassung laden.
Im Menue wird die HUD-Anzeige ausgeblendet. Ohne erkannte Profil-Skills steht
eine entsprechende Meldung statt einer leeren oder bereits beendeten Rotation.

## Korrekturen

0.4.0 konnte beim Zeichnen alle Schritte ueberspringen, wenn ESO die Leisten
noch nicht geliefert hatte. Das Zeichnen veraendert jetzt nicht mehr den
Rotationsfortschritt. Nur die Benutzung des naechsten erkannten Skills schaltet
weiter. Fehlende Profil-Skills werden bei der Vorschau uebersprungen; spaetere
Leistendaten koennen die Anzeige wiederherstellen.

Nach PLAYER_ACTIVATED werden noch nicht bereites HUD, Leisten und erste Textur
begrenzt nachgeprueft: alle 250 ms, hoechstens fuenf Sekunden. Danach endet
dieser Start-Timer. Laden die Daten spaeter, werden die normalen Leisten-/HUD-
Ereignisse weiterhin verarbeitet. Kein endloser Scan im Hintergrund.

Nachladende Texturpfade werden auch bei gleicher Skill-ID aktualisiert.
Beschriftung hat explizite Abmessungen. Initialisierung ist gegen doppelte
Aufrufe abgesichert. Ein gespeichertes AUS wird respektiert; /alduin startet
die Anzeige ausdruecklich wieder.

Die bestehende Abfolge, Skill-Zuordnungen und als unsicher markierten Schritte
aus 0.4.0 sind beibehalten. Dies ist ein endlicher Video-Ausschnitt, keine
vollstaendige dynamische Rotation: nach dem letzten vorhandenen Schritt endet
die Anzeige. Die Profile muessen zu den ausgeruesteten Skills passen.

## Pruefung

tests/display.lua fuehrt die echten Addon-Handler mit simulierten ESO-APIs aus.
Nachgestellt: Der alte Code beendet die Rotation bei leeren Start-Leisten ohne
Skillbenutzung. Geprueft: spaetes HUD/Leisten/Texturen, Fallback-Start, doppelte
Initialisierung, Fortschritt, fehlende Vorbereitung, Leistenwechsel, Menue-
Rueckkehr, Befehle, gespeichertes AUS und begrenzte/beendete Timer.
Kein Test auf einer PS5; dies bestaetigt noch keine Darstellung im Spiel.
