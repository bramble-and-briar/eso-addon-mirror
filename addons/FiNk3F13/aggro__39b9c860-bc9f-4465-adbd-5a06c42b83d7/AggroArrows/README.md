# AggroArrows 0.1.9 - Speichern der Einstellungen

Dies ist eine Diagnose-Erweiterung, kein bestaetigter Fix fuer schwarze Kaestchen.
Der Markierungsaufruf und die aus 0.2.3 wiederhergestellte gruene Grafik bleiben
unveraendert. Keine weiteren Pfad- oder Formatversuche.

Den kompletten Ordner AggroArrows inklusive arrow.dds uebernehmen.
ESO nach Installation oder Einstellungswechsel vollstaendig neu starten.

Grafiktest: /aggroarrows test oder /aggroarrows diagnose.
Im HUD erscheinen gruene Datei und eingebaute ESO-Grafik nebeneinander.
Nach 15 Sekunden nennt der Chat fuer beide den Ladestatus und die Pixelgroesse.
Die lokale gruene Datei ist 64x64 Pixel gross.
Bitte die Ergebniszeile mitteilen. Die Anzeige des Dateipfades allein beweist
nicht, dass die Datei im installierten Konsolenpaket vorhanden oder geladen ist.
Ein erfolgreicher HUD-Test bestaetigt noch nicht die Darstellung im 3D-Renderer.

Die Welt-Markierung wird pro UI-Ladevorgang hoechstens einmal eingerichtet.
Keine automatischen Grafikwechsel, Texturpruefungen oder dauernden Updates.
Der nur auf Anfrage gestartete Test verwendet zwei wiederverwendete Textur-
Controls und einen nach 15 Sekunden beendeten Timer. Er aendert keine Welt-Marker.
Ausschalten eigener Gegnerpfeile ueberlaesst die Anzeige nach Neustart wieder ESO.
Falls ESO beim Gebietswechsel Marker zuruecksetzt, werden sie nicht neu gesetzt.

Die urspruengliche gruene arrow.dds aus der gesicherten Version 0.2.3 liegt
bytegleich vor: 64x64, unkomprimiertes 32-Bit-RGBA mit Alpha. Kein Totenkopf,
keine clear.dds und keine spaeter handgefertigte DXT5-Grafik.
Lokale Lua-Tests pruefen keine PS5-Grafikverarbeitung oder Absturzfreiheit.

0.1.8: Der Ladestatus wird vor dem Ausblenden der Diagnose gelesen. Das vermeidet
falsche negative Ergebnisse durch Freigabe nicht mehr sichtbarer Texturen.
Zusaetzlich gibt es ein separates rotes Vergleichs-ZIP. Code und Manifest sind
mit dem gruenen Paket identisch; ausschliesslich arrow.dds ist darin die fruehere
rote Datei. Hauptordner und normales ZIP behalten die gruene Datei.

0.1.9: Nach einer Einstellungs-Aenderung wird nach 500 ms einmalig
AddOnManager:RequestAddOnSavedVariablesPrioritySave angefordert, sofern verfuegbar.
Schnelle Aenderungen werden zusammengefasst. Kein staendiger Speicher-Timer.
Die Anforderung bestaetigt noch nicht den Abschluss des asynchronen Schreibens.
Wichtig auf PS5: Eigene Pfeilgrafik einschalten, zuerst normal abmelden und erst
danach ESO vollstaendig schliessen und neu starten. Direktes Beenden der App kann
ungespeicherte Aenderungen verlieren. Auf PC bleibt normales Speichern aktiv.
