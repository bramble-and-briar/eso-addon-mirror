# WW D-Pad — Version 0.7.10

Version 0.7.10 behebt den gemeldeten Zustand aus dem Raid-Foto:
WW bestätigt, keine aktive beobachtete Setwechsel-Aufgabe, Zielindex und
WW-Index identisch, aber ein Eintrag in der allgemeinen WW-Warteschlange.
Diese allgemeine Warteschlange enthält auch HUD-, Essens- und Reparaturaufgaben.
Nach WWs ausdrücklicher Erfolgsbestätigung und Ende der beobachteten
Setwechsel-Aufgaben verhindert ein noch wartender Eintrag die Freigabe nicht
mehr. Eine gerade laufende Queue-Verarbeitung wird weiterhin abgewartet.

Der Foto-Zustand wurde mit 0.7.9 nachgestellt. Fünf ergänzte Regressionstests
prüfen die Freigabe und den Folgewechsel, wartende Setwechsel-Aufgaben,
eine noch laufende Queue und die fehlende WW-Erfolgsbestätigung.
Beide Testsuiten mit zusammen 28 Fällen sind bestanden.
Der Test im laufenden PS5-Raid steht aus.
# WW D-Pad — Version 0.7.9

Version 0.7.9 überspringt vollständig leere Setup-Plätze beim Weiterschalten.
Ein direkter Setupname wird ebenfalls nur auf belegte Plätze aufgelöst.
Eine erst später verfügbare WW-Abschlussmeldung und neue Eingabe-Tracker
werden beim nächsten Spieler-Aktivierungsereignis erneut angebunden.
Bereits eingerichtete Eingaben erhalten dabei keinen zweiten Hook.

Die gesamte lokale Fassung wurde gelesen. Die beiden Lua-Testsuiten unter
development-tools/test-wwdpad-recovery.cjs und test-wwdpad-lifecycle.cjs
prüfen zusammen 23 Fälle einschließlich einer Folge von 100 Wechseln.
Abgedeckt sind Eingaben ohne Loslassmeldung, Direktziele, leere und mehrdeutige
Setups, Kampf/Blocken, Tod, Menüs, Seitenwechsel, Ladeereignisse, Hotkey-Wechsel,
fehlerhafte Bossautomatik, verzögerte WW-Callbacks und Auftragsfehler.
Alle gelieferten Lua-Dateien und Bindings.xml sind auf Syntax geprüft.
Die Simulation ersetzt keinen Test in einem laufenden PS5-Raid.
# WW D-Pad — Version 0.7.8

Version 0.7.8 beobachtet WW-Aufgaben nach einem Übergabefehler weiter.
Ist die Verarbeitung beendet, wird die Fehlersperre wieder freigegeben.
Eine noch laufende Ausrüstungs- oder Skillaufgabe bleibt bis zum Ende beobachtet.
Die Überwachung berücksichtigt die WW-Aufgaben für Setup, Ausrüstung, Skills
und Validierung. Andere WW-Hintergrundaufgaben halten die Hotkeys nicht fest.

Fehler und Aufgabenmeldungen werden mit Version und Zeitpunkt als höchstens
sechs Einträge in WWDpadSV gespeichert. /wwdpad status zeigt die jüngsten
Diagnosen an. Ein Vergleich mit alten Versionen reproduziert die untersuchten
Sperrfälle. Die korrigierten Fehler-, Kampf- und Folgewechsel sind simuliert
getestet. Ein Test im laufenden Raid auf der PS5 steht aus.
# WW D-Pad — Version 0.7.7

Version 0.7.7 behebt nachgestellte Dauersperren der Wechselüberwachung.
Fehlt die WW-Abschlussmeldung, wird der Auftrag nach zwei ruhigen Prüfungen
freigegeben, sobald die angelegten Teile und Skills mit dem Zielsetup
übereinstimmen. Wartende Championpunkte halten diese Freigabe weiterhin frei.
Ein gespeicherter Fehler einer bereits beendeten Aufgabe sperrt die Eingabe
nicht dauerhaft. Fehlgeschlagene Wechsel zeigen ihre Meldung an und werden
nicht als erfolgreicher Fortschritt in der Setup-Reihenfolge verbucht.

Die Abläufe sind mit simulierten WW-/LibAsync-Aufgaben geprüft.
Ein Test im laufenden Raid bzw. auf der PS5 steht aus.
Bei erneutem Stillstand liefert /wwdpad status den beobachteten Aufgabenstatus.
# WW D-Pad — Version 0.7.6

Autor: FiNk3--F13--

Version 0.7.6 übergibt vorgemerkte Wechsel erst an WW, wenn ESO keinen
aktiven Blockzustand mehr meldet. Bis dahin bleibt das Ziel gelb ausstehend;
Mehrfachdrücken erzeugt keine zusätzlichen Wechsel. Auch außerhalb des
Kampfes wird ein manueller Wechsel bei aktivem Blocken vorgemerkt.
Die Automatik wartet ebenfalls auf einen freien Blockzustand. WWs eigene
Blockprüfung bleibt unverändert. Meldet ESO dauerhaft Blocken, wartet das
Add-on weiter; die Änderung behebt keinen spielinternen Blockzustand.

Version 0.7.5 gibt einen bestätigten, vollständig abgearbeiteten WW-Wechsel
auch dann frei, wenn inzwischen die WW-Seite oder Auswahl geändert wurde.
Veraltete Ziele verändern dabei nicht die gemerkte Reihenfolge. Laufende
Aufgaben und Warteschlangen bleiben geschützt; CP bleibt ausgenommen.
Zusätzlich bleibt die normale Position bei laufenden direkten Sprüngen
erhalten, abgelehnte automatische Wechsel können erneut versucht werden,
und viele Zielereignisse verzögern die Bosserkennung nicht mehr dauerhaft.
800 ms Pause und die stille Chat-Ausgabe bleiben erhalten.

Version 0.7.4 entfernt normale Chatmeldungen beim Wechsel, bei Vormerkung und
beim beobachteten Abschluss. Der ausstehende Wechsel bleibt gelb im kleinen
WW-HUD sichtbar. Auch WWs normale Lade-, Erfolgs- und CP-Wartemeldungen werden
gefiltert, wenn WW diese in den Chat schreiben würde. Andere WW-Meldungen,
Fehler und ausdrücklich aufgerufene Statusausgaben bleiben verfügbar.
Es werden keine globalen Chatfunktionen oder WW-Optionen verändert.

Version 0.7.3 zeigt einen im Kampf vorgemerkten Wechsel direkt in WWs kleinem
HUD an: Zielsetup - ausstehend, in WWs gelber Informationsfarbe. Die Anzeige
bleibt während der Vormerkung bestehen und wird beim Start des Wechsels oder
bei dessen Verwerfen entfernt. WWs nachfolgende Statusanzeige bleibt erhalten.
Dies gilt für Hotkey 1 und Hotkey 2. WWs kleines HUD muss sichtbar sein.

Die Anzeige schreibt ausschließlich den HUD-Text. Sie startet weder einen
zusätzlichen Setupwechsel noch WWs eigene Warteschlange. Ein Test im laufenden
ESO bzw. auf Konsole steht noch aus; Text/Farbe und Statuswechsel sind mit
UI-Stubs für Ausführung, Abbruch und schnelle Mehrfacheingaben geprüft.

Version 0.7.2 behebt einen reproduzierten Eingabefehler: Fehlte ESOs Meldung
zum Loslassen einer Taste, konnte der manuelle Hotkey dauerhaft als gedrückt
gelten. Die Eingabe hält diesen Zustand nicht mehr fest. Der Schutz durch
laufende WW-Aufgaben und die 800-ms-Pause bleibt bestehen.

Bei einem erneuten Aussetzer im LibRadialMenu-Eintrag WW D-Pad → Status anzeigen
den aktuellen Zustand ausgeben lassen. Alternativ /wwdpad status in den Chat
eingeben. Die Meldung zeigt Aktivierung, Tastenbelegung und gegebenenfalls
ausstehende WW-Bestätigung und beobachtete Aufgaben. Die Statusabfrage ändert
keine Einstellung und hebt keine Sicherheitssperre auf.

Version 0.7.1: Ein ausstehender Championpunkte-Wechsel bzw. CP-Cooldown
blockiert die manuellen oder automatischen Setupwechsel nicht mehr.
WWs CPTask wird aus der Abschlusssperre ausgenommen. Ausrüstung, Fähigkeiten
und die übrigen relevanten WW-Aufgaben bleiben geschützt; danach gelten
weiterhin 800 ms Pause. Der CP-Wechsel selbst wird weiterhin von WW verwaltet.
Die Änderung umgeht keine spielseitige CP-Wartezeit.

Version 0.7.0 behebt die dauerhafte Abschaltung nach fehlender WW-Erfolgsmeldung.
Leere oder abgelehnte Setups werden direkt erkannt. WWs asynchrone Aufgaben
werden zusätzlich beobachtet. Wo WW keine Abschlussprüfung startet oder einen
Fehlschlag ausdrücklich meldet, kann die Sperre nach zwei bestätigten
Ruheprüfungen aufgehoben werden. Laufende und verzögerte Aufgaben bleiben
gesperrt. Ein solcher Abschluss bedeutet nicht, dass fehlende Gegenstände
erfolgreich angelegt wurden; entsprechende Hinweise in WW weiterhin beachten.
Die WW-Aufgaben werden weder abgebrochen noch verändert.

## Manuelle Hotkeys

Hotkey 1 lädt das nächste Setup der aktuell gewählten WW-Seite.
Hotkey 2 lädt das im Feld Setupname für Hotkey 2 eingetragene Setup derselben
Seite, zum Beispiel Miniboss. Danach setzt Hotkey 1 die normale Reihenfolge
an der gemerkten Position fort: Trash 3 → Miniboss → Trash 4.
Nach dem letzten normalen Setup wird wieder das erste geladen.

Die normale Reihenfolge umfasst alle Setups auf der Seite. Der Zielname muss
eindeutig sein. Groß-/Kleinschreibung und äußere Leerzeichen werden ignoriert.
Bei leerem, unbekanntem oder doppeltem Zielnamen erfolgt kein direkter Wechsel.

Einstellungen: PC/PTS → Einstellungen → Erweiterungen → WW D-Pad;
Konsole → Optionen → Add-ons → WW D-Pad.

Wähle zwei unterschiedliche Tasten. Verfügbar sind die ESO-Aktionen
Aufgabenwechsel (normal Steuerkreuz rechts), Karte (PlayStation: Touchpad)
und Waffe ziehen/wegstecken. Deine ESO-Belegung gilt entsprechend.
Je nach Aktion ist Gedrückthalten nötig. Belegte Tasten tauschen ihre Rollen.
Die Umbelegung gilt nur im Gamepad-Modus bei geschlossenem Menü.

## Tastendruck im Kampf

Ein Hotkey-Tastendruck im Kampf merkt genau einen Wechsel vor. Es wird nicht
versucht, Ausrüstung oder Fähigkeiten während des Kampfes zu wechseln.
Nach Kampfende wird das vorgemerkte Setup geladen, unter Beachtung der
bestehenden 800-ms-Sperre und bei geschlossenem Menü.

Weitere Eingaben werden nicht aufgestaut. Der erste vorgemerkte Wechsel bleibt
maßgeblich. Es werden also auch beim Spammen nicht mehrere Setups nachgeladen.
Bei Hotkey 1 wird die nächste Position zum Zeitpunkt des Tastendrucks gemerkt;
bei Hotkey 2 das zu diesem Zeitpunkt gefundene Zielsetup.

Der vorgemerkte Wechsel wird bei Tod, einem Ladebildschirm, Ausschalten des
Add-ons oder einer Änderung der WW-Seite bzw. des betroffenen Setup-Eintrags
verworfen. Ein manueller vorgemerkter Wechsel hat Vorrang vor der Automatik.
Während eines bereits laufenden WW-Wechsels werden weitere Hotkeys ignoriert.

## Optionale automatische Bosserkennung

Automatische Bosserkennung ist standardmäßig AUS und unabhängig auswählbar.
Der Hauptschalter Hotkeys aktivieren schaltet auch die Automatik ab.

Bei aktivierter Automatik nutzt WW D-Pad WWs vorhandene GetBossByLocation-
Raumfunktion der ausgewählten WW-Seite und vorhandene Boss-Einheiten.
So können unterstützte Bossbereiche bereits vor dem Auftauchen des Bosses
zugeordnet werden, soweit WWs jeweilige Raumfunktion das liefert.
Es handelt sich um dieselbe Raumgrundlage wie WW, nicht um eine neue Karte.

Bei erkanntem Boss laden bietet zwei Möglichkeiten:

- Passendes WW-Setup: sucht auf der aktuell ausgewählten Seite nach einer
  exakten WW-Bossbedingung oder einem exakt passenden Setupnamen. Im Namensmodus
  kann auch ein passend benanntes anvisiertes angreifbares Ziel einen Miniboss
  identifizieren. Fehlende oder mehrdeutige Zuordnungen führen zu keinem Wechsel.
- Immer Setup von Hotkey 2: lädt bei einem erkannten Bossbereich oder einer
  Boss-Einheit das unter Hotkey 2 eingetragene Setup, zum Beispiel Miniboss.
  Ein beliebiger anvisierter Gegner löst diesen Modus nicht aus.

Automatische Wechsel erfolgen nur außerhalb des Kampfes und ohne geöffnete
Menüs. Eine bereits verarbeitete Begegnung löst nicht fortlaufend neue Wechsel
aus. Ein manueller Hotkey-Wechsel wird nicht sofort durch dieselbe erkannte
Bossbegegnung rückgängig gemacht. Bei einem Erkennungsfehler schaltet sich nur
die Automatik aus; die manuellen Hotkeys bleiben verfügbar.

Zum Prebuffen kannst du die Automatik ausschalten. WWs eigene automatische
Setupwechsel weiterhin ausgeschaltet lassen, damit nicht zwei Automatiksysteme
wechseln. WW D-Pad verändert WWs Einstellungen nicht.

## Schalter im Schnellrad

In LibRadialMenu → WW D-Pad stehen zwei Einträge zur Verfügung:

- WW-Hotkey AN/AUS: Hauptschalter für manuelle Hotkeys und Automatik.
- Bossautomatik AN/AUS: nur die automatische Erkennung umschalten.

Auf PC/PTS kann /wwdpad den Hauptschalter umschalten.

## Schutz und Update

Alle Wechsel teilen sich eine Sperre: WW-Abschluss abwarten und danach 800 ms
Pause. Auch nach einer nativen Erfolgsmeldung werden noch beobachtete laufende
WW-Aufgaben außer der CP-Aufgabe berücksichtigt. Ohne Bestätigung nach 45 Sekunden erscheint nur
noch eine einmalige Warnung. Das Add-on bleibt eingeschaltet und wartet weiter;
die Zeit allein gibt keinen weiteren Wechsel frei. Kampf- und Todeszeit zählen
nicht in diese Frist. Ein später nachweisbarer Abschluss gibt die Sperre ohne
/reloadui frei. Bei unbekanntem Aufgabenstatus bleibt sie zum Schutz bestehen.
Ein echter Fehler beim Start eines WW-Wechsels kann das Add-on weiterhin
vorsorglich deaktivieren; dann WW prüfen, neu laden und wieder aktivieren.

Die gemerkte normale Position ist je ausgewählter WW-Seite und Charakter
getrennt und gilt bis zum Neuladen. Ein zwischenzeitlich manuell geladenes
Prebuff-Setup verschiebt die gemerkte Position nach einem direkten Sprung nicht.

PTS: WWDpad ist im PTS-AddOns-Ordner installiert; nach Update /reloadui.
Manuell den alten WWDpad-Paketordner ersetzen. Vorhandene Hotkey-Einstellungen
und der Zielsetupname bleiben erhalten; die Automatik startet bei Erstinstallation
AUS und behält bei Updates den bisherigen Zustand. War die alte Version bereits
ausgeschaltet, nach dem Update einmal im Menü wieder einschalten.

PS5: Paket über den ESO-Konsolen-Uploader veröffentlichen und anschließend aus
dem Add-on-Katalog installieren. Die PTS-Installation aktualisiert keine Konsole.

Abhängigkeiten: Wizard's Wardrobe mit seinen Bibliotheken, LibRadialMenu,
auf PC LibAddonMenu-2.0, auf Konsole LibHarvensAddonSettings.
Andere Umbelegungen derselben Tasten deaktivieren.

## Prüfung

Mit ESO-Stubs geprüft: normale/directe Wechsel und Rückkehr, Prebuff,
Menüs, Tastenbelegungen und Migration, 1.000 Eingaben über beide Tasten,
1.000 Eingaben im Kampf mit genau einem Wechsel nach Kampfende, Abbruch der
Vormerkung, 800-ms-Sperre, Automatik-Schalter, WW-Bossraum ohne sichtbare
Boss-Einheiten, Namens-/Bedingungszuordnung, fester Automatik-Zielmodus und
Vorrang manueller Eingaben. Test im laufenden ESO und auf Konsole steht aus.

Zusätzliche Regressionstests für 0.7.0: fehlende WW-Abschlussmeldung bei fehlender
Ausrüstung und deaktiviertem Ausrüstungswechsel, laufende/verzögerte Ausrüstungsaufgaben,
Ablehnung leerer Setups, verspätete Erfolgsmeldung, pausierte Kampfzeit und
ausdrücklicher WW-Validierungsfehlschlag. Dabei wird ohne UI-Neuladen fortgesetzt,
sobald der jeweilige Abschluss nachweisbar ist.

Für 0.7.1 zusätzlich geprüft: Bei noch laufender CP-Aufgabe, CP-Verzögerung
und CP-spezifischem Fehler kann nach abgeschlossenem Ausrüstungswechsel und
800 ms zum nächsten Setup gewechselt werden. Laufende Ausrüstungsaufgaben
halten die Sperre weiter aufrecht. Der echte Konsolentest steht noch aus.

Mit KI-Unterstützung erstellt. Nicht von ZeniMax Media Inc. oder verbundenen
Unternehmen erstellt, unterstützt oder gesponsert.
