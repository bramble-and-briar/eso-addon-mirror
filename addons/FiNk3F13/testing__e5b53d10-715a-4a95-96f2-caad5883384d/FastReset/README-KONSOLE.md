# FastReset 1.0.26 – Reset und Reiseablauf stabilisieren

Verzoegerte Resetauftraege sind jetzt an den jeweiligen Ablauf gebunden. Nach Abbruch oder Neustart kann ein alter Timer keinen neuen Reset mehr beeinflussen. Eine Trial-Startmeldung unterbricht keinen laufenden Reset, keine Ausreise und keine Ulti-Vorbereitung mehr. Unbekannte Zonenwerte starten keinen Schwierigkeitswechsel.

Spaet bestaetigte Schwierigkeitswechsel und Reiseankuenfte werden vor einer Zeitueberschreitung ausgewertet. Das Zurueckstellen der Schwierigkeit erhaelt eine eigene Wartefrist. Bestaetigte Aktionen starten erst nach dem Schliessen des FastReset-Dialogs. Fehlende Ulti-Daten loesen keine automatische Hausreise aus.

Bei 'Ulti bis 400 auffuellen' EIN wird das Haus ab 400 uebersprungen, auch bei 401 oder 500. Die Rueckreise wird nach bestaetigtem Reset freigegeben. Mitglieder reisen mit 'Schnelle Rueckreise' EIN direkt, mit AUS nach Bestaetigung; der Leader behaelt seine bisherige Rueckreisebestaetigung. Eine angeforderte Reise kann durch ESO oder Bewegung weiterhin abgebrochen werden und wird nicht endlos wiederholt.

Geprueft: Lua-5.1-Simulationen einschliesslich getrennter Leader-/Mitglied-Clients, Dateireihenfolge, Sprachen, Abhaengigkeiten und Paketinhalt. Dies ersetzt keinen Test auf einer echten Konsole. Steht der Leader ausserhalb, gibt es weiterhin keine zonenuebergreifende Todeserkennung; fuer unbekannte Instanzeingaenge kann eine manuelle Rueckreise noetig sein.

## Bisherige Funktionshinweise

Die Uebernahme der Krone wird zusaetzlich anhand der eigenen Gruppenleiterrolle erkannt. Ein noch zwischengespeicherter alter Leadername kann den Wechsel nicht mehr unterdruecken. Gruppenaktualisierungen gleichen einen zu frueh eingetroffenen Leader-Event nachtraeglich ab. Beim neuen Leader in der Instanz werden Instanzziel und Todeserkennung neu gesetzt; wiederholte unveraenderte Gruppenmeldungen brechen keinen laufenden Reset ab. Das fuehrt keine zonenuebergreifende Todeserkennung ein: Steht der Leader ausserhalb, zaehlt die bestehende Todesautomatik weiterhin nur passende lokale Todesereignisse.

Bei Mitgliedern mit Schnelle Rueckreise EIN wird keine Ersatzbestaetigung mehr stillschweigend eingeblendet, falls FastTravelToNode fehlt. Stattdessen wird die fehlende automatische Instanzreise gemeldet; dann ist eine manuelle Reise erforderlich. AUS behaelt die Bestaetigung bei, der Leader behaelt seinen bisherigen bestaetigten Rueckweg. /fr status zeigt jetzt die eigene Rolle, Schnell AN/AUS und die Verfuegbarkeit der Direktreise. Der Chat kennzeichnet, welcher Rueckreisemodus tatsaechlich ausgefuehrt wurde. Eine erfolgreiche Simulation beweist nicht, welche Einstellung oder API auf einer anderen Konsole zur Laufzeit vorliegt.

Vor dem automatischen Schwierigkeitswechsel wird gezielt CanPlayerChangeGroupDifficulty statt der allgemeinen Gruppen-Aenderungsfreigabe geprueft. Wartende Resetphasen melden ihren konkreten Wartegrund. /fr status zeigt Resetphase und Rueckreisestatus. Eine Rueckreisebestaetigung fuer Mitglieder wartet bis zu fuenf Minuten auf das Schliessen eines anderen ESO-Dialogs, statt nach fuenf Sekunden verloren zu gehen. Andere FastReset-Bestaetigungen werden abgewartet; eine bewusst abgebrochene Rueckreisebestaetigung wird nicht automatisch wiederholt. Diese Aenderungen sind in Simulationen geprueft; fuer die Ursache eines weiterhin scheiternden echten Ablaufs wird die Statusausgabe benoetigt.

Mitglieder koennen nach einem bestaetigten gemeinsamen Reset auch dann zur gespeicherten Instanz zurueckreisen, wenn noch niemand darin steht. Ist kein Gruppenmitglied drinnen verfuegbar, wird der gespeicherte Instanzeingang verwendet. Schnelle Rueckreise EIN fordert diese Reise direkt an, AUS zeigt eine Bestaetigung. Nach individuellem manuellem Verlassen funktioniert derselbe Weg ebenfalls. Der eigene Ulti-Zielwert muss erreicht sein; ab 400 (auch bei 500) wird keine automatische Hausreise mehr angefordert. Der Leader behaelt seine bisherige native Rueckreisebestaetigung. Bei einem unbekannten Instanzeingang wird ein Hinweis ausgegeben; dann muss einmal manuell rein gereist werden. Diese Aenderung betrifft die Rueckreise und fuehrt keine zonenuebergreifende Todesmeldung ein.

Die bisherige Option 'Ulti bis Maximum auffuellen' heisst jetzt 'Ulti bis 400 auffuellen'. Bestehende Einstellungen bleiben erhalten. Bei aktivierter Option wartet das Add-on auf 400 Ulti und ueberspringt die automatische Hausreise ab diesem Wert. Rueckreisebestaetigung oder automatische Reise werden ab 400 freigegeben, sobald ein gueltiges Reiseziel verfuegbar ist. Bei deaktivierter Option gilt weiterhin der Bedarf der ausgeruesteten Ulti-Faehigkeiten. Das tatsaechliche ESO-Ressourcenmaximum wird nicht geaendert.

Nach einem gemeinsamen Reset koennen Mitglieder auch zu einem anderen Gruppenmitglied im gespeicherten Raid reisen, waehrend der Leader noch draussen ist. Der Leader meldet dafuer den bestaetigten Abschluss des Resets; der eigene Ulti-Zielwert muss erreicht sein. Es gibt keinen zusaetzlichen Schalter. Schnelle Rueckreise EIN fordert die Reise direkt an, AUS zeigt eine Bestaetigung mit dem Namen des Reiseziels. Offline-Spieler und eigene Gruppenkennungen werden nicht als Reiseziel verwendet. Alle Beteiligten sollen dieselbe Version verwenden.

Technischer Hinweis: Protokoll 35 behaelt seine bisherigen Felder; das bisher ungenutzte Bit 64 des 7-Bit-Todeszaehlers uebertraegt die Reset-Bestaetigung. Der eigentliche Zaehler wird getrennt dekodiert und bleibt unter der Todesgrenze von maximal 48.

Der automatische Reset wartet auf den bestaetigten ersten Schwierigkeitswechsel, bevor er zur urspruenglichen Schwierigkeit zurueckschaltet. Verzoegerte eigene Bestaetigungen werden nicht als manueller Eingriff behandelt. Bei einem echten Gruppenleiterwechsel werden alle alten Resetphasen beendet. /fr status zeigt gegebenenfalls den ESO-Sperrgrund fuer manuelles Umschalten an; ESO-Berechtigungen werden nicht veraendert.

Die automatische Hausreise wird pro Ausreise nur einmal angefordert. Bei Abbruch oder Ablehnung gibt es keine Wiederholungen, auch nicht nach dem Ersatzweg ueber normales Verlassen. Bei Bedarf selbst ueber den Hausreise-Button reisen. Die Rueckreise wartet bei aktivierter Ulti-Automatik weiterhin auf den eigenen Ulti-Zielwert.

Ein zusaetzlicher Normal/Veteran-Wechsel ueber das ESO-Menue waehrend eines FastReset-Ablaufs pausiert das automatische Umschalten. Nach Rueckkehr zur urspruenglichen Schwierigkeit und zwei Sekunden ohne weiteren Wechsel wird die Rueckreise wieder freigegeben, sofern alle die Instanz verlassen haben. Bleibt der Zustand nach 30 Sekunden ungeklaert, wird die automatische Rueckreise gestoppt und ein Hinweis ausgegeben. Der normale ESO-Schalter bleibt bedienbar.

FastReset bleibt beim Verlassen oder Aufloesen einer Gruppe eingeschaltet. Laufende Reisen und Resets werden beendet; nach dem Beitritt zu einer neuen Gruppe wird die Automatik wieder aufgenommen. Nur bewusstes Ausschalten ueber Menue, Radialmenue oder /fr off setzt die gespeicherte Aktivierung auf AUS.

Unter Einstellungen > Add-ons > FastReset: 'Automatisch zum Ulti-Haus' und 'Direkt vom Raid ins Ulti-Haus' einschalten. Ein Haus muss ueber 'Aktuelles Haus als Ulti-Haus speichern' festgelegt sein. Die Direktreise-Option ist standardmaessig AN; die bestehende Haus-Automatik wird nicht ungefragt eingeschaltet.

Ist die ausgewaehlte Ulti-Schwelle (ausgeruestete Ultimates oder Maximum) erreicht, wird das Haus immer uebersprungen. Fehlt Ulti, wird bei aktivierter Direktreise nach der Bestaetigung zum Verlassen die Reise ins gespeicherte Haus angefordert, ohne zusaetzliche Haus-Bestaetigung. Direktreise bestimmt nur den Reiseweg. Nach bestaetigter Ankunft wartet FastReset auf das eigene Ulti-Ziel, bevor die Rueckreise startet. Der Leader wartet weiterhin auf die Gruppenausreise und den Reset.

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
