-- Share Waypoint - Vorlage für Übersetzungen (English)
-- Hier die Übersetzung zwischen die Anführungszeichen eintragen. Leere Einträge ("") werden automatisch
-- durch den deutschen Text ersetzt. Über jedem Eintrag steht zur Orientierung der deutsche Originaltext.
-- %d, %s usw. müssen erhalten bleiben (gleiche Anzahl, gleiche Reihenfolge); |cRRGGBB ... |r sind Farbcodes.
--
-- Weitere Sprache hinzufügen: Datei kopieren (z.B. fr.lua), unten "en" durch den Sprachcode ersetzen
-- (de, en, fr, es, ru, jp, zh) und die Datei in ShareWaypoint.txt vor ShareWaypoint.lua eintragen.

ShareWaypointStrings = ShareWaypointStrings or {}

ShareWaypointStrings.en = {
  -- DE: ohne Gebiet
  ZONE_NONE = "",
  -- DE: andere Wegschrein-Liste (Spielstand)
  ERR_DB = "",
  -- DE: keine Daten
  ERR_NODATA = "",
  -- DE: Länge
  ERR_LENGTH = "",
  -- DE: Wert
  ERR_VALUE = "",
  -- DE: Füllbits
  ERR_PADBITS = "",
  -- DE: abwechselnd
  OPTS_ALT = "",
  -- DE: wenigste Sprungziele zuerst
  OPTS_W = "",
  -- DE: meiste Sprungziele zuerst
  OPTS_M = "",
  -- DE: Gebiet %d (%s)
  OPTS_ZONE = "",
  -- DE: keine
  OPTS_NONE = "",
  -- DE: Sync fertig mit %d Spielern
  SUMMARY_HEAD = "",
  -- DE:  (keine Daten: %s)
  SUMMARY_NODATA = "",
  -- DE:  | Nichts zu tun
  SUMMARY_NOTHING = "",
  -- DE:  | Nicht erreichbar: %d
  SUMMARY_UNREACHABLE = "",
  -- DE:  | Optionen: %s
  SUMMARY_OPTS = "",
  -- DE: %s | Verfügbar durch andere: %s | Nicht erreichbar: %d | Plan: %d Schritte%s | /wgo startet für alle | /wopt Optionen | /wstop setzt aus | /wreset steigt aus
  SUMMARY_FULL = "",
  -- DE: Synchronisation gestartet von %s.
  SYNC_STARTED_BY = "",
  -- DE: Synchronisation gestartet ...
  SYNC_STARTING = "",
  -- DE: %s: Daten abgelehnt (%s).
  DATA_REJECTED = "",
  -- DE: LibGroupBroadcast nicht bereit: %s
  LIB_NOT_READY = "",
  -- DE: Share Waypoint ist in den LibGroupBroadcast-Einstellungen abgeschaltet. Dort aktivieren, dann nochmal /wsync.
  LIB_DISABLED = "",
  -- DE: Du bist in keiner Gruppe.
  NOT_GROUPED = "",
  -- DE: Noch keine Daten von anderen - erst /wsync.
  NO_DATA_YET = "",
  -- DE: Kein Plan - erst /wsync.
  PLAN_NONE = "",
  -- DE: Reise fehlgeschlagen: %s
  TRAVEL_FAILED = "",
  -- DE: Sprung fehlgeschlagen: %s
  JUMP_FAILED = "",
  -- DE: |c55FF55Plan abgearbeitet.|r
  PLAN_DONE = "",
  -- DE: |cFFFF55Du bist dran (Schritt %d/%d):|r Geh zu einem Wegschrein und drücke E - dann reist du zu %s. Fehlt: %s. Aussetzen: /wstop
  STEP_YOUR_TURN = "",
  -- DE: Schritt %d/%d: Warte auf %s (%s) - du reist automatisch nach.
  STEP_WAIT = "",
  -- DE: Schritt %d/%d: %s reist zu %s, es folgen: %s.
  STEP_OTHERS = "",
  -- DE: Du stehst schon am Ziel-Wegschrein %s.
  AT_TARGET = "",
  -- DE: Wegschrein erkannt - Reise zu %s ...
  TRAVELING = "",
  -- DE: Angekommen - die anderen reisen nach.
  ARRIVED_OWN = "",
  -- DE: |cFFAA55Plan ausgesetzt|r (%s). /wgo setzt ihn für alle fort.
  SUSPENDED = "",
  -- DE: %s: Ankunftsmeldung passt nicht zu deinem Plan (Schritt %d) - /wsync bei allen wiederholen.
  MISMATCH = "",
  -- DE: Schritt %d/%d: %s ist am Wegschrein %s - Sprung ...
  JUMPING = "",
  -- DE: Optionen geändert von %s: %s.
  OPT_CHANGED = "",
  -- DE: Optionen (gelten für die ganze Gruppe): /wopt [a|w|m] [Gebietsnummer] - /wopt 0 setzt alles zurück.
  OPT_HELP = "",
  -- DE: a = Vorreisende wechseln sich Schritt für Schritt ab
  OPT_A = "",
  -- DE: w = Spieler mit den wenigsten Sprungzielen reist zuerst
  OPT_W = "",
  -- DE: m = Spieler mit den meisten Sprungzielen reist zuerst
  OPT_M = "",
  -- DE: Gebiete mit fehlenden Wegschreinen (Nummer Name (Anzahl)):
  OPT_ZONES = "",
  -- DE: Keine Gebiete mit fehlenden Wegschreinen.
  OPT_ZONES_NONE = "",
  -- DE: Aktuell: %s
  OPT_CURRENT = "",
  -- DE: w und m schließen sich aus.
  OPT_CONFLICT_ORDER = "",
  -- DE: a lässt sich nicht mit w oder m kombinieren.
  OPT_CONFLICT_ALT = "",
  -- DE: Unbekannte Option: %s (erlaubt: a, w, m, Gebietsnummer)
  OPT_UNKNOWN = "",
  -- DE: Gebiet %d gibt es nicht - /wopt zeigt die Liste.
  OPT_BAD_ZONE = "",
  -- DE: %s ist ausgestiegen (du hast keinen Plan).
  RESET_NOPLAN = "",
  -- DE: %s ist ausgestiegen - es bleiben weniger als 2 Spieler, der Plan endet.
  RESET_END = "",
  -- DE: %s ist ausgestiegen - Plan ohne ihn neu berechnet. /wgo setzt für alle fort.
  RESET_RECALC = "",
  -- DE: %s ist ausgestiegen - Plan ohne ihn neu berechnet, es geht weiter.
  RESET_RECALC_RUNNING = "",
  -- DE: %s macht nicht mit - Synchronisation ohne ihn.
  RESET_DECLINED = "",
  -- DE: Du bist ausgestiegen: Plan und empfangene Daten gelöscht. Neu einsteigen mit /wsync.
  RESET_SELF = "",
  -- DE: %s hat den Plan gestartet, du hast aber keinen - erst /wsync.
  START_NOPLAN = "",
  -- DE: %s startet den Plan.
  START_BY = "",
  -- DE: Du bist gerade nicht als Vorreisender dran (erst /wgo).
  GO_NOT_HOST = "",
  -- DE: Schritt %d/%d: Reise zu %s (kostet Gold).
  GO_GOLD = "",
  -- DE: Es läuft kein Plan.
  STOP_NOPLAN = "",
  -- DE: von dir
  BY_YOU = "",
  -- DE: |cFF5555FEHLER|r %s
  TEST_ERR = "",
  -- DE: Selbsttest: %d Wegschreine, %d fehlen dir, Wegschrein-Liste-ID %s.
  TEST_HEAD = "",
  -- DE: |cFFAA55Cyrodiil-Erkennung nicht verfügbar (MAP_CONTENT_AVA fehlt) - Cyrodiil-Wegschreine sind NICHT ausgeschlossen.|r
  TEST_AVA_OFF = "",
  -- DE: Cyrodiil-Wegschreine ausgeschlossen: %d (erwartet: 6).
  TEST_AVA_OK = "",
  -- DE: Gebiete mit Wegschreinen: %d.
  TEST_ZONES = "",
  -- DE: LibGroupBroadcast: bereit (Protokolle %d und %d). Freigabe: Daten %s, Ablauf %s.
  TEST_LIB_OK = "",
  -- DE: |cFF5555LibGroupBroadcast NICHT bereit:|r %s
  TEST_LIB_FAIL = "",
  -- DE: Wegschrein-Interaktion: kann abgefragt werden.
  TEST_INTERACTION_OK = "",
  -- DE: |cFFAA55Wegschrein-Interaktion: INTERACTION_FAST_TRAVEL fehlt!|r
  TEST_INTERACTION_NO = "",
  -- DE: Dein Datenpaket: %d Bytes Bitmaske, etwa %d Frames (je 32 Byte, ca. 1 Sekunde).
  TEST_PACKET = "",
  -- DE: |c55FF55Selbsttest BESTANDEN|r: %d Prüfungen ok.
  TEST_PASS = "",
  -- DE: |cFF5555Selbsttest: %d Prüfungen ok, %d FEHLGESCHLAGEN|r.
  TEST_FAIL = "",
  -- DE: eigener Zustand: Roundtrip
  T_ROUNDTRIP = "",
  -- DE: keiner fehlt
  T_NONE_MISSING = "",
  -- DE: alle fehlen
  T_ALL_MISSING = "",
  -- DE: genau Wegschrein %d fehlt
  T_SINGLE_MISSING = "",
  -- DE: genau Wegschrein %d bekannt
  T_SINGLE_KNOWN = "",
  -- DE: Zufallszustand %d
  T_RANDOM = "",
  -- DE: andere Wegschrein-Liste abgelehnt
  T_REJ_DB = "",
  -- DE: zu kurzes Paket abgelehnt
  T_REJ_SHORT = "",
  -- DE: zu langes Paket abgelehnt
  T_REJ_LONG = "",
  -- DE: ungültiger Wert abgelehnt
  T_REJ_VALUE = "",
  -- DE: Füllbits abgelehnt
  T_REJ_PAD = "",
  -- DE: keine Tabelle abgelehnt
  T_REJ_NIL = "",
  -- DE: Plan-Test mit ERFUNDENEN Mitgliedern @TestA und @TestB (keine echten Spieler):
  PT_HEAD = "",
  -- DE: %d) %s -> %s | fehlt: %s
  PT_STEP = "",
  -- DE: Export fertig: %d Knoten. Jetzt /reloadui, danach liegt die Datei in SavedVariables/ShareWaypointSV.lua.
  DUMP_DONE = "",
}
