# FastReset 1.0.1 – Direkte Ulti-Haus-Reise

Unter Einstellungen > Add-ons > FastReset: 'Automatisch zum Ulti-Haus' und 'Direkt vom Raid ins Ulti-Haus' einschalten. Ein Haus muss ueber 'Aktuelles Haus als Ulti-Haus speichern' festgelegt sein. Die Direktreise-Option ist standardmaessig AN; die bestehende Haus-Automatik wird nicht ungefragt eingeschaltet.

Nach der Bestaetigung zum Verlassen wird die direkte Reise ins gespeicherte Haus angefordert, ohne zusaetzliche Haus-Bestaetigung. Auch mit voller Ulti wird bei aktivierter Direktreise das Haus besucht. Nach bestaetigter Ankunft wartet FastReset auf die ausgewaehlte Ulti-Schwelle (ausgeruestete Ultimates oder Maximum), bevor die bisherige Rueckreise startet. Der Leader wartet weiterhin auf die Gruppenausreise und den Reset. Die Bestaetigung fuer eine spaetere Rueckreise wird dadurch nicht geaendert.

Bei Tod/Kampf, fehlendem Haus oder nicht abgeschlossener Direktreise kann normales Verlassen als Ersatz noetig sein. Nach normalem Verlassen fragt auch die automatische Hausreise nicht mehr nochmals nach. ESO-Reisesperren, Hausberechtigungen und Ladebildschirme koennen nicht umgangen werden. Eine gestellte Reiseanforderung gilt erst nach dem passenden Gebietswechsel als abgeschlossen. Bei unbestaetigter Ausreise wird der Ablauf abgebrochen und gemeldet.

Lua-5.1-Simulationen pruefen direkte Reise, keine doppelte Anfrage, Hausankunft, ausbleibende Reise, tote Spieler, deaktivierte Haus-Automatik, ungueltiges Haus, Abbruch, Ulti-Schwelle und den Weg ueber normales Verlassen ohne zweiten Dialog. Echte Direktreise aus einer Pruefung auf PTS/Konsole noch nicht bestaetigt.

---

# FastReset – Controller-/Konsolen-Testfassung

Basis: FastReset 2025-06-06 von m00nyONE, aus dem vom Benutzer bereitgestellten ZIP. Bearbeitungsstand: 2026-11-28-console.1. Originalautor und Herkunft bleiben erhalten. Dies ist eine lokale Anpassung und keine offizielle Freigabe des Originalautors fuer Konsolen.

## Installation und Bedienung

Benötigt LibHarvensAddonSettings (mindestens 20103), LibGroupBroadcast (mindestens 95) und LibRadialMenu samt deren eigenen Abhängigkeiten. Diese Bibliotheken sind nicht im Paket enthalten. Auf dem PTS in AddOns/FastReset installiert. Danach /reloadui oder Spiel neu starten.

Unter Einstellungen > Add-ons > FastReset einschalten. Teilnahme/Todesautomatik ist bei frischen Einstellungen AUS. Mit dem Einschalten wird die ursprüngliche FastReset-Todesautomatik aktiviert. Der Lead legt die Todesgrenze fest. Alle teilnehmenden Spieler brauchen FastReset und aktivierte Teilnahme; Spieler ohne das Add-on werden nicht hinausbefördert. Die Gruppe bleibt bestehen.

Im LibRadialMenu unter FastReset die gewünschten Aktionen belegen: AN/AUS, gemeinsamen Reset starten, nur selbst verlassen, Instanz zurücksetzen, zum Lead oder gespeicherten Raid reisen, Ulti-Haus speichern/besuchen, Status. Dieselben Aktionen sind im LibHarvens-Menü verfügbar. Native ESO-Bestätigungsdialoge unterstützen Controller.

Zum Setzen des Ulti-Hauses erst das gewünschte Haus betreten, dann 'Aktuelles Haus als Ulti-Haus speichern'. Es wird kein PC-Account als Standardhaus übernommen. Ulti-Haus-Automatik ist standardmäßig AUS.

Chatbefehle bleiben verfügbar: /fr, /fastreset; Unterbefehle enable, disable, status, version, reset, ulti, leader, leave, pb, set ulti und set deaths 1-48.

## Geändert

- LibAddonMenu und LibSlashCommander durch LibHarvens-Einstellungen und native Chatbefehle ersetzt.
- Plattformdialoge und Schnellrad-Bedienung ergänzt; defekte Original-Tastenbindungen korrigiert.
- LibGroupBroadcast-Flagfelder werden als echte boolesche Werte gesendet/empfangen. Original-Protokoll 35 bleibt erhalten; gemischte Versionen wurden nicht im Spiel getestet.
- Todeserkennung ignoriert Pets, prüft echte Spieler und doppelte Todesmeldungen.
- Reset wartet auf die Gruppe außerhalb der Instanz und stellt die zuvor gespeicherte Schwierigkeit wieder her. Bei fehlender Bestätigung gibt es keine automatische erfolgreiche Rückreise. Ein bestätigter Schwierigkeitswechsel beweist allein keinen frischen Raid.
- Abbruch, Leadwechsel und Deaktivieren räumen ausstehende Aktionen auf; Rückreisewartezeiten sind begrenzt.
- Unbekannte Raid-Reiseziele werden gemeldet statt einen Lua-Fehler auszulösen. Die ursprüngliche Reisezieltabelle stammt von 2025: Bei neueren Raids eventuell manuell zurückreisen.

GroupReset und weitere automatische Gruppen-Reset-Funktionen während des Tests nicht parallel aktivieren. Die Datei AddOnSettings.txt wurde nicht geändert. Bestehende FastReset-Einstellungen bleiben erhalten; schon aktivierte Automatik bleibt aktiviert.

## Verifikation

Lua-5.1-Simulation: Start ohne PC-Bibliotheken, Menü und Schnellrad, Befehle, Dialogbestätigung/-abbruch, Gruppenflag-Datentypen und Empfängerschutz, Warten auf Gruppenausreise, Schwierigkeit zurückstellen, Todesmeldungen/Pets, Ulti-Hauswahl und ungültige Reiseziele. Syntax aller Lua-Dateien und Bindings-XML geprüft.

Noch kein Live-Test auf PTS oder echter Konsole. Gruppenausreise, Übertragung, Reiseberechtigungen und native Controllerdialoge müssen mit echten Spielern überprüft werden. Das Paket wurde nicht auf Bethesda.net veröffentlicht oder als konsolenfreigegeben bestätigt.

This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.
