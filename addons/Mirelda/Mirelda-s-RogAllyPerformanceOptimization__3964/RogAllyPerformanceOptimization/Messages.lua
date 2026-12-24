-- Output is a one-way sink. Callers report facts, never ask for labels,
-- delivery status or the trace switch. Only this file talks to chat.
-- Add handlers before the final binding loop. Accept only snapshot values.
-- Use notify for localized notices, log for literal traces, logFormatted
-- for traces formatted only when enabled, and printChat for command replies.
local Rapo = RAPO_Handheld
local Output = {}

-- Automatic notices, commands and diagnostics share one set of locale keys.
-- Keep the order parallel. Stored keys and persistent debug logs are language-neutral.
-- Match menu and transition punctuation to the language of the displayed text.
local ok, client = pcall(GetCVar, "language.2")
local language = ok and client or "en"
if language == "ja" then language = "jp" end
local messages = {
    en = {
        init = "RAPO set the FSR mode at startup: %s -> %s.",
        same = "FSR mode at startup: %s (unchanged).",
        start = "FPS monitoring started. RAPO will adjust your graphics automatically.",
        enter = "ESO's Idle Power Reduction appears to be active. RAPO has paused automatic graphics adjustments.",
        leave = "ESO's Idle Power Reduction no longer appears to be active. RAPO has resumed automatic graphics adjustments.",
        min = "Warning: FPS may still be low even with graphics settings at minimum and FSR in its lowest mode (Performance).",
        off = "RAPO needs FSR on handhelds to keep performance stable. If FSR stays off, RAPO will try once to restore Quality mode.",
        manual = "FSR mode changed manually: %s -> %s (user override).",
        down = "FSR down: %s -> %s (sustained low FPS).",
        up = "FSR up: %s -> %s (stable high FPS).",
        saved = "Saved report #%s: FSR %s -> %s, FPS %.2f -> %.2f. RAPO may have missed a 30 FPS cap (confidence: %s).",
        possible = "possible", high = "high", unknown = "Unknown",
        session = "Session", effective = "Active time", lock = "Low FPS lock", current = "Current FSR", mode = "Mode",
        zoneEnter = "Entered Cyrodiil. Automatic FSR upgrades and downgrades are paused.",
        zoneLeave = "Left Cyrodiil. Automatic FSR upgrades and downgrades have resumed.",
        zoneBalanced = "RAPO set FSR to Balanced for Cyrodiil.",
        zoneStart = "FPS monitoring started. Automatic FSR upgrades and downgrades remain paused in Cyrodiil.",
        zoneResume = "ESO's Idle Power Reduction no longer appears to be active. RAPO is adjusting View Distance and effects again. Automatic FSR upgrades and downgrades remain paused in Cyrodiil.",
        debugOn = "Debug logging enabled.",
        debugOff = "Debug logging disabled.",
        debugCleared = "All saved debug entries cleared.",
        disabled = "RAPO disabled.",
        cmdDisabled = "RAPO is disabled. In the gamepad menu, open RAPO Settings, turn on 'Enable RAPO' and select Apply to reload the UI.",
        lifetime = "Lifetime",
        old = "Old", statsColon = ": ", statsComma = ", ",
        cyrodiil = "Cyrodiil",
        cmdUsage = "Usage: /rapo stats | /rapo sync [detail] | /rapo debug | /rapo diag [why/list/show/clear] | /rapo mode [name] | /rapo confirm | /rapo cancel",
        cmdNoticeUsage = "Preview notifications with /rn i [language] for installation or /rn u [language] for updates. Example: /rn uzh",
        cmdNoticeLanguage = "Unsupported language. Use en, de, fr, es, ru, jp or zh.",
        cmdNoticeUnavailable = "Notification preview unavailable. Return to the game in Gamepad Mode and try /rn again.",
        cmdMode = "Active performance mode: %s.",
        cmdSavedMode = "RAPO is disabled. Saved mode: %s.",
        cmdSavedModePending = "RAPO is disabled. Saved mode: %s. Pending mode: %s. Type /rapo cancel to discard it.",
        cmdModePending = "Active performance mode: %s. Pending mode: %s. Type /rapo confirm to reload the UI and apply the change, or /rapo cancel to discard it.",
        cmdUnknownMode = "Unknown performance mode: %s. Available modes: 45fps, 60fps.",
        cmdAlreadyActive = "Performance mode %s is already active.",
        cmdAlreadyPending = "Performance mode %s is already pending. Type /rapo confirm to reload the UI and apply the change, or /rapo cancel to discard it.",
        cmdPending = "Performance mode change pending: %s -> %s. Type /rapo confirm to reload the UI and apply the change, or /rapo cancel to discard it.",
        cmdNoPending = "No pending performance mode change.",
        cmdApplying = "Performance mode %s confirmed. Reloading the UI in 3 seconds to apply it.",
        cmdReloading = "Reloading UI...",
        cmdCanceled = "Pending performance mode change canceled.",
        cmdNoPendingCancel = "No pending performance mode change to cancel.",
        syncView = "View Distance",
        syncAlly = "Show Additional Ally Effects",
        syncDistortion = "Distortion",
        syncRays = "Sunlight Rays",
        syncStartup = "Startup",
        syncOn = "On",
        syncOff = "Off",
        syncPending = "pending",
        syncFailed = "failed",
        syncMismatch = " (%d mismatched)",
        syncFallback = "Default layout",
        syncInvalid = "Invalid view layout. Using release defaults.",
        syncMissing = "unknown",
        syncLevels = " (nominal %.2f, %d levels)",
        syncLabel = "ESO label",
        syncAttempt = "last attempt: %s (%s)",
        syncApiError = "API error",
        syncDifferent = "different readback",
        syncUnconfirmed = "no confirmation",
        syncAudit = "Startup settings: %d/%d match.",
        syncPanel = "panel",
        syncProfile = "profile",
        diagUnavailable = "SavedVariables are not ready.",
        diagNoAttempts = "No observed automatic FSR downgrade attempts this session.",
        diagDisabled = "disabled: %s %s",
        diagEmpty = "saved=0",
        diagInvalidPage = "page %s out of range (1-%d).",
        diagPage = "page %d/%d, newest first:",
        diagUnknownId = "Unknown report ID. Use /rapo diag list to see the available IDs.",
        diagClearedAll = "All saved reports cleared.",
        diagCleared = "Report #%s cleared.",
        diagUsage = "Usage: /rapo diag [why | list [page] | show <id> | clear <id|all>]",
        diagWatcher = "watcher=%s phase=%s saved=%d latest=%s; use list [page], show <id>, clear <id|all>.",
        diagSummary = "%s status=%s confidence=%s mode=%s events=%d",
        diagSaved = "saved #%s",
        diagAttempt = "%s->%s %s, pre %s, post %s, readback %s, age %.1fs",
        diagNone = "none",
        diagNever = "never",
        diagUnknown = "unknown",
        diagYes = "true",
        diagNo = "false",
        diagMismatch = "mismatch",
        diagWaiting = "waiting",
        diagWatching = "watching",
        diagReadback = "readback",
        diagSettling = "settling",
        diagPost = "post",
        diagInactive = "disabled",
        diagObserving = "settling/post",
        diagOverlap = "overlap",
        diagShortPre = "short-pre",
        diagShortPost = "short-post",
        diagUnstablePre = "unstable-pre",
        diagUnstablePost = "unstable-post",
        diagGainLimit = "gain-over-limit",
        diagDeadline = "readback-deadline",
        diagFinal = "final-readback",
        diagFsrChanged = "FSR-changed",
        diagRegionChanged = "region-changed",
        diagContextChanged = "context-changed",
        diagLoading = "loading",
        diagUi = "ui",
        diagUnfocused = "unfocused",
        diagEnergy = "energy-detector",
        diagCombat = "combat",
        diagWithdrawn = "write-withdrawn",
        diagWriteError = "write-API error",
        diagWriteDifferent = "write-different readback",
        diagMoving = "player-moving",
        diagLoaded = "addon-load",
        diagNormal = "normal",
        diagProbe = "probe",
        diagActive = "active",
        diagPre = "pre",
        diagAfter = "post",
        diagGain = "gain",
        diagIdle = "idle",
        diagActivity = "activity",
        diagMain = "main",
        diagDetector = "detector",
        diagFlags = "flags",
        traceLock = "Low FPS lock enabled",
        traceRelease = "Low FPS lock released",
        traceRenew = "Low FPS lock renewed at minimum combat settings",
        traceRecover = "View recovery started",
        traceEnd = "View recovery ended",
        traceUp = "FSR upgrade review started",
        traceDown = "FSR downgrade review started",
        traceUpEnd = "FSR upgrade review ended",
        traceDownEnd = "FSR downgrade review ended",
        traceFailed = "Setting not confirmed",
        traceStopped = "Passive energy diagnostic disabled",
        traceAbort = "View recovery interrupted",
        names = { "Performance", "Balanced", "Quality", "Ultra Quality", [0] = "Off" },
    },
    de = {
        init = "Beim Start hat RAPO den FSR-Modus angepasst: %s -> %s.",
        same = "FSR-Modus beim Start von RAPO: %s (unverändert).",
        start = "Überwachung gestartet (dynamische Anpassung aktiv).",
        enter = "Die ESO-Funktion „Reduzierter Stromverbrauch bei Inaktivität“ scheint aktiv zu sein. RAPO setzt die automatische Grafikanpassung aus.",
        leave = "Die ESO-Funktion „Reduzierter Stromverbrauch bei Inaktivität“ scheint nicht mehr aktiv zu sein. RAPO passt die Grafik wieder automatisch an.",
        min = "Warnung: Auch bei minimalen Grafikeinstellungen und niedrigster FSR-Stufe kann die Bildrate zu niedrig sein.",
        off = "Für eine stabile Bildrate benötigt RAPO auf Handhelds FSR. Bleibt FSR ausgeschaltet, versucht RAPO einmal, den Modus „Qualität“ wiederherzustellen.",
        manual = "FSR-Modus manuell geändert: %s -> %s.",
        down = "FSR-Stufe automatisch gesenkt: %s -> %s (anhaltend niedrige Bildrate).",
        up = "FSR-Stufe automatisch erhöht: %s -> %s (gleichbleibend hohe Bildrate).",
        saved = "Bericht Nr. %s gespeichert: FSR %s -> %s, FPS %.2f -> %.2f (nicht erkannte Begrenzung auf 30 FPS: %s).",
        possible = "möglich", high = "sehr wahrscheinlich", unknown = "Unbekannt",
        session = "Sitzung", effective = "aktiv", lock = "Sperre bei niedrigen FPS", current = "Aktueller FSR-Modus", mode = "Modus",
        zoneEnter = "Cyrodiil betreten. RAPO setzt die automatische Anpassung der FSR-Stufe an die Bildrate aus.",
        zoneLeave = "Cyrodiil verlassen. RAPO passt die FSR-Stufe wieder automatisch an die Bildrate an.",
        zoneBalanced = "RAPO hat den FSR-Modus für Cyrodiil auf „Ausgeglichen“ gestellt.",
        zoneStart = "Überwachung gestartet. In Cyrodiil bleibt die automatische Anpassung der FSR-Stufe an die Bildrate ausgesetzt.",
        zoneResume = "Die ESO-Funktion „Reduzierter Stromverbrauch bei Inaktivität“ scheint nicht mehr aktiv zu sein. RAPO passt Sichtweite und Effekte wieder an. In Cyrodiil bleibt die automatische Anpassung der FSR-Stufe an die Bildrate ausgesetzt.",
        debugOn = "Debug-Protokollierung aktiviert.",
        debugOff = "Debug-Protokollierung deaktiviert.",
        debugCleared = "Alle Einträge im Debug-Protokoll gelöscht.",
        disabled = "RAPO deaktiviert.",
        cmdDisabled = "RAPO ist deaktiviert. Schalte es in den RAPO-Einstellungen wieder ein und wähle „Anwenden“. Die Benutzeroberfläche wird neu geladen.",
        lifetime = "Gesamtstatistik",
        old = "Frühere Statistik", statsColon = ": ", statsComma = ", ",
        cyrodiil = "Cyrodiil",
        cmdUsage = "Verwendung: /rapo stats | /rapo sync [detail] | /rapo debug | /rapo diag [why/list/show/clear] | /rapo mode [Name] | /rapo confirm | /rapo cancel",
        cmdNoticeUsage = "Vorschau der Benachrichtigungen: /rn i [Sprache] für die Installation, /rn u [Sprache] für Updates. Beispiel: /rn uzh",
        cmdNoticeLanguage = "Unbekannte Sprache. Verwende en, de, fr, es, ru, jp oder zh.",
        cmdNoticeUnavailable = "Die Vorschau ist nicht verfügbar. Wechsle zurück ins Spiel und versuche es im Controller-Modus erneut mit /rn.",
        cmdMode = "Aktiver Leistungsmodus: %s.",
        cmdSavedMode = "RAPO ist deaktiviert. Gespeicherter Modus: %s.",
        cmdSavedModePending = "RAPO ist deaktiviert. Gespeicherter Modus: %s. Vorgemerkt: %s. Mit /rapo cancel verwerfen.",
        cmdModePending = "Aktiver Leistungsmodus: %s. Vorgemerkt: %s. Mit /rapo confirm lädst du die Benutzeroberfläche neu und aktivierst den neuen Modus. Mit /rapo cancel verwirfst du die Auswahl.",
        cmdUnknownMode = "Unbekannter Leistungsmodus: %s. Verfügbar: 45fps, 60fps.",
        cmdAlreadyActive = "Der Leistungsmodus %s ist bereits aktiv.",
        cmdAlreadyPending = "Der Leistungsmodus %s ist bereits vorgemerkt. Mit /rapo confirm lädst du die Benutzeroberfläche neu und aktivierst den Modus. Mit /rapo cancel verwirfst du die Auswahl.",
        cmdPending = "Wechsel des Leistungsmodus vorgemerkt: %s -> %s. Mit /rapo confirm lädst du die Benutzeroberfläche neu und aktivierst den neuen Modus. Mit /rapo cancel verwirfst du die Auswahl.",
        cmdNoPending = "Kein Wechsel des Leistungsmodus vorgemerkt.",
        cmdApplying = "Wechsel zum Leistungsmodus %s bestätigt. Die Benutzeroberfläche wird in 3 Sekunden neu geladen. Danach ist der neue Modus aktiv.",
        cmdReloading = "Benutzeroberfläche wird neu geladen...",
        cmdCanceled = "Vorgemerkter Moduswechsel verworfen.",
        cmdNoPendingCancel = "Kein vorgemerkter Moduswechsel zum Verwerfen.",
        syncView = "Sichtweite",
        syncAlly = "Zusätzliche Effekte von Verbündeten",
        syncDistortion = "Verzerrungen",
        syncRays = "Lichtstrahlen",
        syncStartup = "Startwerte",
        syncOn = "Ein",
        syncOff = "Aus",
        syncPending = "ausstehend",
        syncFailed = "fehlgeschlagen",
        syncMismatch = " (%d abweichend)",
        syncFallback = "Standardstufen für die Sichtweite",
        syncInvalid = "Ungültige Sichtweitenstufen. Standardwerte werden verwendet.",
        syncMissing = "unbekannt",
        syncLevels = " (Sollwert für die Sichtweite %.2f, %d Stufen)",
        syncLabel = "ESO-Anzeige",
        syncAttempt = "letzter Versuch: %s (%s)",
        syncApiError = "API-Fehler",
        syncDifferent = "abweichender Rücklesewert",
        syncUnconfirmed = "keine Bestätigung",
        syncAudit = "Starteinstellungen: %d/%d stimmen überein.",
        syncPanel = "Menü",
        syncProfile = "Profil",
        diagUnavailable = "SavedVariables sind noch nicht bereit.",
        diagNoAttempts = "In dieser Sitzung wurde kein Versuch beobachtet, die FSR-Stufe automatisch zu senken.",
        diagDisabled = "deaktiviert: %s %s",
        diagEmpty = "gespeichert=0",
        diagInvalidPage = "Seite %s außerhalb des Bereichs (1–%d).",
        diagPage = "Seite %d/%d, neueste zuerst:",
        diagUnknownId = "Unbekannte Berichtsnummer. Zuerst /rapo diag list eingeben.",
        diagClearedAll = "Alle gespeicherten Berichte gelöscht.",
        diagCleared = "Bericht Nr. %s gelöscht.",
        diagUsage = "Verwendung: /rapo diag [why | list [Seite] | show <Nummer> | clear <Nummer|all>]",
        diagWatcher = "Beobachter=%s Phase=%s gespeichert=%d zuletzt=%s. Befehle: list [Seite], show <Nummer>, clear <Nummer|all>.",
        diagSummary = "%s Status=%s Sicherheit=%s Modus=%s Ereignisse=%d",
        diagSaved = "gespeichert Nr. %s",
        diagAttempt = "%s->%s %s, vorher %s, danach %s, Rücklesen %s, vor %.1fs",
        diagNone = "keiner",
        diagNever = "nie",
        diagUnknown = "unbekannt",
        diagYes = "ja",
        diagNo = "nein",
        diagMismatch = "Abweichung",
        diagWaiting = "wartet",
        diagWatching = "aktiv",
        diagReadback = "Rücklesen",
        diagSettling = "Stabilisierung",
        diagPost = "Nachmessung",
        diagInactive = "deaktiviert",
        diagObserving = "Stabilisierung/Nachmessung",
        diagOverlap = "Überschneidung",
        diagShortPre = "zu wenige Messwerte vor dem Wechsel",
        diagShortPost = "zu wenige Messwerte nach dem Wechsel",
        diagUnstablePre = "vorher instabil",
        diagUnstablePost = "danach instabil",
        diagGainLimit = "FPS-Anstieg über Grenzwert",
        diagDeadline = "Rücklesefrist abgelaufen",
        diagFinal = "Endprüfung fehlgeschlagen",
        diagFsrChanged = "FSR geändert",
        diagRegionChanged = "Gebiet gewechselt",
        diagContextChanged = "Bedingungen geändert",
        diagLoading = "Ladevorgang",
        diagUi = "Benutzeroberfläche",
        diagUnfocused = "Fokus verloren",
        diagEnergy = "Energiesparerkennung",
        diagCombat = "Kampf",
        diagWithdrawn = "Schreibvorgang zurückgezogen",
        diagWriteError = "API-Fehler beim Schreiben",
        diagWriteDifferent = "abweichender Wert nach Schreiben",
        diagMoving = "Spieler bewegt sich",
        diagLoaded = "Add-on geladen",
        diagNormal = "normal",
        diagProbe = "Prüfung",
        diagActive = "aktiv",
        diagPre = "vorher",
        diagAfter = "danach",
        diagGain = "Differenz",
        diagIdle = "inaktiv",
        diagActivity = "Aktivität",
        diagMain = "Hauptprüfung",
        diagDetector = "Erkennung",
        diagFlags = "Kennungen",
        traceLock = "Sperre bei niedrigen FPS aktiviert",
        traceRelease = "Sperre bei niedrigen FPS aufgehoben",
        traceRenew = "Sperre wegen niedriger Bildrate bei minimalen Grafikeinstellungen im Kampf verlängert",
        traceRecover = "Sichtweite wird wiederhergestellt",
        traceEnd = "Wiederherstellung der Sichtweite beendet",
        traceUp = "Prüfung einer FSR-Erhöhung gestartet",
        traceDown = "Prüfung einer FSR-Senkung gestartet",
        traceUpEnd = "Prüfung einer FSR-Erhöhung beendet",
        traceDownEnd = "Prüfung einer FSR-Senkung beendet",
        traceFailed = "Einstellung nicht bestätigt",
        traceStopped = "Passive Energiespardiagnose deaktiviert",
        traceAbort = "Wiederherstellung der Sichtweite unterbrochen",
        names = { "Leistung", "Ausgeglichen", "Qualität", "Extreme Qualität", [0] = "Aus" },
    },
    fr = {
        init = "Au démarrage, RAPO a réglé le mode FSR : %s -> %s.",
        same = "Mode FSR au démarrage de RAPO : %s (inchangé).",
        start = "Suivi démarré (réglage dynamique activé).",
        enter = "L’option « Réduction de consommation d'inactivité » semble avoir pris effet dans ESO. RAPO suspend les réglages automatiques.",
        leave = "L’option « Réduction de consommation d'inactivité » ne semble plus faire effet dans ESO. RAPO reprend les réglages automatiques.",
        min = "Attention : même avec les graphismes et le FSR réglés au minimum, la fréquence d’images peut rester faible.",
        off = "Sur console portable, RAPO a besoin du FSR pour stabiliser les performances. S’il reste désactivé, RAPO tentera une seule fois de rétablir le mode Qualité.",
        manual = "Mode FSR modifié manuellement : %s -> %s (choix du joueur).",
        down = "Qualité du FSR réduite : %s -> %s (la fréquence d’images est restée basse).",
        up = "Qualité du FSR augmentée : %s -> %s (fréquence d’images élevée et stable).",
        saved = "Rapport n° %s enregistré : FSR %s -> %s, %.2f -> %.2f IPS (anomalie %s dans la détection de la limite de 30 IPS).",
        possible = "possible", high = "très probable", unknown = "Inconnu",
        session = "Session", effective = "durée active", lock = "verrouillage à faible fréquence d’images", current = "FSR actuel", mode = "Mode",
        zoneEnter = "Entrée en Cyrodiil. RAPO cesse d’adapter automatiquement le mode FSR à la fréquence d’images.",
        zoneLeave = "Sortie de Cyrodiil. RAPO recommence à adapter automatiquement le mode FSR à la fréquence d’images.",
        zoneBalanced = "Pour Cyrodiil, RAPO a réglé le FSR sur « Équilibrée ».",
        zoneStart = "Suivi démarré. En Cyrodiil, l’ajustement automatique du FSR selon la fréquence d’images reste suspendu.",
        zoneResume = "L’option « Réduction de consommation d'inactivité » ne semble plus faire effet dans ESO. RAPO ajuste à nouveau la distance de vue et les effets. En Cyrodiil, l’ajustement automatique du FSR selon la fréquence d’images reste suspendu.",
        debugOn = "Journal de débogage activé.",
        debugOff = "Journal de débogage désactivé.",
        debugCleared = "Le journal de débogage a été vidé.",
        disabled = "RAPO désactivé.",
        cmdDisabled = "RAPO est désactivé. En mode manette, ouvrez les paramètres de RAPO, activez l’extension puis choisissez « Appliquer » pour recharger l’interface.",
        lifetime = "Statistiques cumulées",
        old = "Anciennes statistiques", statsColon = " : ", statsComma = ", ",
        cyrodiil = "Cyrodiil",
        cmdUsage = "Utilisation : /rapo stats | /rapo sync [detail] | /rapo debug | /rapo diag [why/list/show/clear] | /rapo mode [nom] | /rapo confirm | /rapo cancel",
        cmdNoticeUsage = "Aperçu de la notification : /rn i [langue] pour l’installation ou /rn u [langue] pour la mise à jour. Exemple : /rn uzh",
        cmdNoticeLanguage = "Langue non prise en charge. Utilisez en, de, fr, es, ru, jp ou zh.",
        cmdNoticeUnavailable = "Aperçu indisponible. Revenez en jeu et réessayez /rn en mode manette.",
        cmdMode = "Mode de performance actif : %s.",
        cmdSavedMode = "RAPO est désactivé. Mode enregistré : %s.",
        cmdSavedModePending = "RAPO est désactivé. Mode enregistré : %s. Mode en attente de confirmation : %s. Tapez /rapo cancel pour annuler ce changement.",
        cmdModePending = "Mode de performance actif : %s. Mode en attente de confirmation : %s. Tapez /rapo confirm pour recharger l’interface et appliquer le changement, ou /rapo cancel pour l’annuler.",
        cmdUnknownMode = "Mode de performance inconnu : %s. Modes disponibles : 45fps, 60fps.",
        cmdAlreadyActive = "Le mode de performance %s est déjà actif.",
        cmdAlreadyPending = "Le mode %s est déjà en attente de confirmation. Tapez /rapo confirm pour recharger l’interface et appliquer le changement, ou /rapo cancel pour l’annuler.",
        cmdPending = "Changement de mode à confirmer : %s -> %s. Tapez /rapo confirm pour recharger l’interface et appliquer le changement, ou /rapo cancel pour l’annuler.",
        cmdNoPending = "Aucun changement de mode en attente.",
        cmdApplying = "Mode %s confirmé. L’interface sera rechargée dans 3 secondes pour appliquer ce mode.",
        cmdReloading = "Rechargement de l’interface...",
        cmdCanceled = "Le changement de mode en attente a été annulé.",
        cmdNoPendingCancel = "Aucun changement de mode en attente à annuler.",
        syncView = "Distance de vue",
        syncAlly = "Afficher plus d'effets alliés",
        syncDistortion = "Distortion",
        syncRays = "Rayons de soleil",
        syncStartup = "Démarrage",
        syncOn = "Oui",
        syncOff = "Non",
        syncPending = "en attente",
        syncFailed = "échec",
        syncMismatch = " (écarts : %d)",
        syncFallback = "Paliers de distance de vue par défaut",
        syncInvalid = "Paliers de distance de vue non valides. RAPO utilise les paliers par défaut.",
        syncMissing = "inconnu",
        syncLevels = " (valeur nominale %.2f, %d paliers)",
        syncLabel = "Valeur ESO",
        syncAttempt = "dernière tentative : %s (%s)",
        syncApiError = "erreur de l’API",
        syncDifferent = "valeur relue différente",
        syncUnconfirmed = "aucune confirmation",
        syncAudit = "Réglages conformes au profil de démarrage : %d/%d.",
        syncPanel = "panneau",
        syncProfile = "profil",
        diagUnavailable = "Les données SavedVariables ne sont pas prêtes.",
        diagNoAttempts = "Aucune tentative de réduction automatique de la qualité du FSR observée pendant cette session.",
        diagDisabled = "désactivé : %s %s",
        diagEmpty = "Rapports enregistrés : 0.",
        diagInvalidPage = "Page %s hors limites (1–%d).",
        diagPage = "Page %d/%d, du plus récent au plus ancien :",
        diagUnknownId = "Numéro de rapport inconnu. Tapez d’abord /rapo diag list.",
        diagClearedAll = "Tous les rapports enregistrés ont été supprimés.",
        diagCleared = "Rapport n° %s supprimé.",
        diagUsage = "Utilisation : /rapo diag [why | list [page] | show <numéro> | clear <numéro|all>]",
        diagWatcher = "Suivi=%s phase=%s enregistrés=%d dernier=%s. Commandes : list [page], show <numéro>, clear <numéro|all>.",
        diagSummary = "%s état=%s confiance=%s mode=%s événements=%d",
        diagSaved = "enregistré n° %s",
        diagAttempt = "%s->%s %s, avant %s, après %s, relecture %s, il y a %.1fs",
        diagNone = "aucun",
        diagNever = "jamais",
        diagUnknown = "inconnu",
        diagYes = "oui",
        diagNo = "non",
        diagMismatch = "anomalie",
        diagWaiting = "en attente",
        diagWatching = "en cours",
        diagReadback = "relecture",
        diagSettling = "stabilisation",
        diagPost = "mesure après",
        diagInactive = "désactivé",
        diagObserving = "stabilisation/mesure après",
        diagOverlap = "chevauchement",
        diagShortPre = "mesures insuffisantes avant",
        diagShortPost = "mesures insuffisantes après",
        diagUnstablePre = "instable avant",
        diagUnstablePost = "instable après",
        diagGainLimit = "gain d’IPS trop élevé",
        diagDeadline = "délai de relecture dépassé",
        diagFinal = "vérification finale échouée",
        diagFsrChanged = "FSR modifié",
        diagRegionChanged = "changement de zone",
        diagContextChanged = "contexte modifié",
        diagLoading = "chargement",
        diagUi = "interface",
        diagUnfocused = "fenêtre inactive",
        diagEnergy = "détection d’économie d’énergie",
        diagCombat = "combat",
        diagWithdrawn = "écriture annulée",
        diagWriteError = "erreur d’API à l’écriture",
        diagWriteDifferent = "valeur différente après écriture",
        diagMoving = "déplacement du joueur",
        diagLoaded = "chargement de l’extension",
        diagNormal = "normal",
        diagProbe = "test",
        diagActive = "actif",
        diagPre = "avant",
        diagAfter = "après",
        diagGain = "gain",
        diagIdle = "inactivité",
        diagActivity = "activité",
        diagMain = "contrôle",
        diagDetector = "détecteur",
        diagFlags = "indicateurs",
        traceLock = "Verrouillage activé en raison d’une faible fréquence d’images",
        traceRelease = "Fin du verrouillage lié à une faible fréquence d’images",
        traceRenew = "Verrouillage prolongé avec les réglages graphiques minimaux en combat",
        traceRecover = "Début du rétablissement de la distance de vue",
        traceEnd = "Fin du rétablissement de la distance de vue",
        traceUp = "Début de l’évaluation d’une hausse de la qualité du FSR",
        traceDown = "Début de l’évaluation d’une baisse de la qualité du FSR",
        traceUpEnd = "Fin de l’évaluation d’une hausse de la qualité du FSR",
        traceDownEnd = "Fin de l’évaluation d’une baisse de la qualité du FSR",
        traceFailed = "Paramètre non confirmé",
        traceStopped = "Diagnostic passif d’économie d’énergie désactivé",
        traceAbort = "Rétablissement de la distance de vue interrompu",
        names = { "Performances", "Équilibrée", "Qualité", "Qualité ultra", [0] = "Désactivé" },
    },
    es = {
        init = "Al iniciarse, RAPO ha ajustado el modo FSR: %s -> %s.",
        same = "Al iniciarse, RAPO ha mantenido el modo FSR en %s (sin cambios).",
        start = "Supervisión iniciada (ajuste dinámico activado).",
        enter = "Parece que se ha activado la función «Ahorro de energía en inactividad» de ESO. RAPO ha pausado los ajustes automáticos.",
        leave = "Parece que la función «Ahorro de energía en inactividad» de ESO ya no está activa. RAPO ha reanudado los ajustes automáticos.",
        min = "¡Atención! Los FPS pueden seguir bajos incluso con la calidad gráfica y la del FSR al mínimo.",
        off = "En dispositivos portátiles, RAPO necesita el FSR para mantener un rendimiento estable. Si sigue desactivado, RAPO intentará restablecer el modo «Calidad» una sola vez.",
        manual = "Modo FSR modificado manualmente: %s -> %s (ajuste del jugador).",
        down = "RAPO ha reducido la calidad del FSR (%s -> %s) porque los FPS seguían bajos.",
        up = "RAPO ha aumentado la calidad del FSR (%s -> %s) porque los FPS se mantenían altos y estables.",
        saved = "Informe n.º %s guardado (FSR %s -> %s, FPS %.2f -> %.2f). Es %s que RAPO no haya detectado el límite de 30 FPS.",
        possible = "posible", high = "muy probable", unknown = "Desconocido",
        session = "Sesión", effective = "tiempo activo", lock = "bloqueo por FPS bajos", current = "FSR actual", mode = "Modo",
        zoneEnter = "Has entrado en Cyrodiil. RAPO ha pausado las subidas y bajadas automáticas de calidad del FSR.",
        zoneLeave = "Has salido de Cyrodiil. RAPO vuelve a subir o bajar la calidad del FSR automáticamente según los FPS.",
        zoneBalanced = "RAPO ha aplicado el modo FSR «Equilibrado» para Cyrodiil.",
        zoneStart = "RAPO ha iniciado la supervisión. En Cyrodiil siguen en pausa las subidas y bajadas automáticas de calidad del FSR.",
        zoneResume = "Parece que la función «Ahorro de energía en inactividad» de ESO ya no está activa. RAPO vuelve a ajustar la distancia de visión y los efectos. En Cyrodiil siguen en pausa las subidas y bajadas automáticas de calidad del FSR.",
        debugOn = "Registro de depuración activado.",
        debugOff = "Registro de depuración desactivado.",
        debugCleared = "Se han borrado todos los registros de depuración.",
        disabled = "RAPO desactivado.",
        cmdDisabled = "RAPO está desactivado. En el modo mando, abre los ajustes de RAPO, activa el complemento y elige «Aplicar» para recargar la interfaz.",
        lifetime = "Estadísticas acumuladas",
        old = "Estadísticas anteriores", statsColon = ": ", statsComma = ", ",
        cyrodiil = "Cyrodiil",
        cmdUsage = "Uso: /rapo stats | /rapo sync [detail] | /rapo debug | /rapo diag [why/list/show/clear] | /rapo mode [nombre] | /rapo confirm | /rapo cancel",
        cmdNoticeUsage = "Vista previa de avisos: /rn i [idioma] para la instalación o /rn u [idioma] para la actualización. Ejemplo: /rn uzh",
        cmdNoticeLanguage = "Idioma no admitido. Usa en, de, fr, es, ru, jp o zh.",
        cmdNoticeUnavailable = "La vista previa no está disponible. Vuelve al juego en modo mando y prueba /rn de nuevo.",
        cmdMode = "Modo de rendimiento activo: %s.",
        cmdSavedMode = "RAPO está desactivado. Modo guardado: %s.",
        cmdSavedModePending = "RAPO está desactivado. Modo guardado: %s. Modo pendiente: %s. Usa /rapo cancel para descartarlo.",
        cmdModePending = "Modo activo: %s. Modo pendiente: %s. Usa /rapo confirm para recargar la interfaz y aplicar el cambio o /rapo cancel para descartarlo.",
        cmdUnknownMode = "Modo de rendimiento desconocido: %s. Modos disponibles: 45fps, 60fps.",
        cmdAlreadyActive = "El modo de rendimiento %s ya está activo.",
        cmdAlreadyPending = "El modo %s ya está pendiente de confirmación. Usa /rapo confirm para recargar la interfaz y aplicarlo o /rapo cancel para descartarlo.",
        cmdPending = "Cambio de modo pendiente: %s -> %s. Usa /rapo confirm para recargar la interfaz y aplicar el cambio o /rapo cancel para descartarlo.",
        cmdNoPending = "No hay cambios de modo pendientes.",
        cmdApplying = "El modo %s se aplicará cuando se recargue la interfaz dentro de 3 segundos.",
        cmdReloading = "Recargando la interfaz...",
        cmdCanceled = "Se ha cancelado el cambio de modo pendiente.",
        cmdNoPendingCancel = "No hay cambios de modo pendientes que cancelar.",
        syncView = "Distancia de visión",
        syncAlly = "Efectos adicionales de aliados",
        syncDistortion = "Distorsión",
        syncRays = "Rayos de luz solar",
        syncStartup = "Inicio",
        syncOn = "Activado",
        syncOff = "Desactivado",
        syncPending = "pendiente",
        syncFailed = "error",
        syncMismatch = " (diferencias: %d)",
        syncFallback = "Niveles de distancia de visión predeterminados",
        syncInvalid = "Los niveles de distancia de visión no son válidos. Se usan los predeterminados.",
        syncMissing = "desconocido",
        syncLevels = " (valor nominal %.2f, %d niveles)",
        syncLabel = "Valor de ESO",
        syncAttempt = "último intento: %s (%s)",
        syncApiError = "error de API",
        syncDifferent = "lectura diferente",
        syncUnconfirmed = "sin confirmación",
        syncAudit = "Ajustes de inicio: coinciden %d/%d.",
        syncPanel = "panel",
        syncProfile = "perfil",
        diagUnavailable = "Los datos de SavedVariables aún no están disponibles.",
        diagNoAttempts = "En esta sesión no se han observado intentos de bajar automáticamente la calidad del FSR.",
        diagDisabled = "desactivado: %s %s",
        diagEmpty = "guardados=0",
        diagInvalidPage = "Página %s fuera de rango (1–%d).",
        diagPage = "Página %d/%d, más recientes primero:",
        diagUnknownId = "Identificador de informe desconocido. Usa primero /rapo diag list.",
        diagClearedAll = "Se han borrado todos los informes guardados.",
        diagCleared = "Informe n.º %s borrado.",
        diagUsage = "Uso: /rapo diag [why | list [página] | show <id> | clear <id|all>]",
        diagWatcher = "Monitor=%s fase=%s guardados=%d último=%s. Usa list [página], show <id>, clear <id|all>.",
        diagSummary = "%s estado=%s confianza=%s modo=%s eventos=%d",
        diagSaved = "guardado n.º %s",
        diagAttempt = "%s->%s %s, antes %s, después %s, lectura %s, hace %.1fs",
        diagNone = "ninguno",
        diagNever = "nunca",
        diagUnknown = "desconocido",
        diagYes = "sí",
        diagNo = "no",
        diagMismatch = "discrepancia",
        diagWaiting = "en espera",
        diagWatching = "observando",
        diagReadback = "lectura",
        diagSettling = "estabilización",
        diagPost = "medición posterior",
        diagInactive = "desactivado",
        diagObserving = "estabilización/medición posterior",
        diagOverlap = "solapamiento",
        diagShortPre = "pocas muestras previas",
        diagShortPost = "pocas muestras posteriores",
        diagUnstablePre = "inestable antes",
        diagUnstablePost = "inestable después",
        diagGainLimit = "aumento de FPS superior al límite",
        diagDeadline = "tiempo de lectura agotado",
        diagFinal = "falló la comprobación final",
        diagFsrChanged = "cambio de FSR",
        diagRegionChanged = "cambio de zona",
        diagContextChanged = "cambio de contexto",
        diagLoading = "cargando",
        diagUi = "interfaz",
        diagUnfocused = "ventana inactiva",
        diagEnergy = "detección de ahorro",
        diagCombat = "combate",
        diagWithdrawn = "escritura cancelada",
        diagWriteError = "error de API al escribir",
        diagWriteDifferent = "lectura distinta tras escribir",
        diagMoving = "jugador en movimiento",
        diagLoaded = "carga del complemento",
        diagNormal = "normal",
        diagProbe = "prueba",
        diagActive = "activo",
        diagPre = "antes",
        diagAfter = "después",
        diagGain = "cambio",
        diagIdle = "inactividad",
        diagActivity = "actividad",
        diagMain = "control",
        diagDetector = "detector",
        diagFlags = "marcas",
        traceLock = "Bloqueo por FPS bajos activado",
        traceRelease = "Bloqueo por FPS bajos desactivado",
        traceRenew = "Bloqueo por FPS bajos renovado con los ajustes mínimos de combate",
        traceRecover = "Iniciada la recuperación de la distancia de visión",
        traceEnd = "Finalizada la recuperación de la distancia de visión",
        traceUp = "Iniciada la evaluación de subida de FSR",
        traceDown = "Iniciada la evaluación de bajada de FSR",
        traceUpEnd = "Finalizada la evaluación de subida de FSR",
        traceDownEnd = "Finalizada la evaluación de bajada de FSR",
        traceFailed = "Ajuste sin confirmar",
        traceStopped = "Diagnóstico pasivo de ahorro de energía desactivado",
        traceAbort = "Interrumpida la recuperación de la distancia de visión",
        names = { "Rendimiento", "Equilibrado", "Calidad", "Calidad Ultra", [0] = "Desactivado" },
    },
    ru = {
        init = "При запуске RAPO режим FSR изменён: %s -> %s.",
        same = "При запуске RAPO режим FSR остался прежним: %s.",
        start = "Мониторинг FPS запущен. Автоматическая настройка графики включена.",
        enter = "Похоже, в ESO сработала функция «Снижение энергопотребления в простое». Автоматическая настройка графики приостановлена.",
        leave = "Похоже, функция «Снижение энергопотребления в простое» в ESO больше не активна. Автоматическая настройка графики возобновлена.",
        min = "Внимание! Даже при минимальных настройках графики и FSR частота кадров может оставаться низкой.",
        off = "На портативных устройствах для стабильной работы RAPO нужен FSR. Если FSR останется выключенным, RAPO один раз попытается вернуть режим «Качество».",
        manual = "Режим FSR изменён вручную: %s -> %s (выбор игрока).",
        down = "Качество FSR автоматически снижено: %s -> %s (частота кадров долго оставалась низкой).",
        up = "Качество FSR автоматически повышено: %s -> %s (стабильно высокая частота кадров).",
        saved = "Сохранён отчёт № %s: FSR %s -> %s, FPS %.2f -> %.2f. Сбой при распознавании ограничения в 30 FPS %s.",
        possible = "возможен", high = "весьма вероятен", unknown = "Неизвестно",
        session = "Сеанс", effective = "активное время", lock = "блокировка при низком FPS", current = "Текущий FSR", mode = "Режим",
        zoneEnter = "Вы вошли в Сиродил. Автоматическое повышение и снижение качества FSR приостановлены.",
        zoneLeave = "Вы покинули Сиродил. Автоматическое повышение и снижение качества FSR возобновлены.",
        zoneBalanced = "Для Сиродила выбран режим FSR «Баланс».",
        zoneStart = "Мониторинг FPS запущен. В Сиродиле автоматическое повышение и снижение качества FSR по-прежнему приостановлены.",
        zoneResume = "Похоже, функция «Снижение энергопотребления в простое» в ESO больше не активна. RAPO снова регулирует дальность прорисовки и эффекты. В Сиродиле автоматическое повышение и снижение качества FSR по-прежнему приостановлены.",
        debugOn = "Журнал отладки включён.",
        debugOff = "Журнал отладки отключён.",
        debugCleared = "Все записи журнала отладки удалены.",
        disabled = "RAPO отключён.",
        cmdDisabled = "RAPO отключён. В режиме геймпада откройте настройки RAPO, включите дополнение и нажмите «Применить». Интерфейс перезагрузится.",
        lifetime = "Общая статистика",
        old = "Прежняя статистика", statsColon = ": ", statsComma = ", ",
        cyrodiil = "Сиродил",
        cmdUsage = "Формат: /rapo stats | /rapo sync [detail] | /rapo debug | /rapo diag [why/list/show/clear] | /rapo mode [имя] | /rapo confirm | /rapo cancel",
        cmdNoticeUsage = "Просмотр уведомлений об установке — /rn i [язык], об обновлении — /rn u [язык]. Пример: /rn uzh",
        cmdNoticeLanguage = "Неподдерживаемый язык. Выберите en, de, fr, es, ru, jp или zh.",
        cmdNoticeUnavailable = "Предпросмотр недоступен. Вернитесь в игру в режиме геймпада и снова введите /rn.",
        cmdMode = "Текущий режим производительности: %s.",
        cmdSavedMode = "RAPO отключён. Сохранённый режим: %s.",
        cmdSavedModePending = "RAPO отключён. Сохранённый режим: %s. Ожидает подтверждения: %s. Для отмены введите /rapo cancel.",
        cmdModePending = "Текущий режим производительности: %s. Ожидает подтверждения: %s. Введите /rapo confirm, чтобы перезагрузить интерфейс и применить изменение, или /rapo cancel, чтобы отменить выбор.",
        cmdUnknownMode = "Неизвестный режим производительности: %s. Доступны 45fps и 60fps.",
        cmdAlreadyActive = "Режим производительности %s уже активен.",
        cmdAlreadyPending = "Режим %s уже ожидает подтверждения. Введите /rapo confirm, чтобы перезагрузить интерфейс и применить его, или /rapo cancel, чтобы отменить выбор.",
        cmdPending = "Смена режима производительности ожидает подтверждения: %s -> %s. Введите /rapo confirm, чтобы перезагрузить интерфейс и применить изменение, или /rapo cancel, чтобы отменить выбор.",
        cmdNoPending = "Нет смены режима, которую нужно подтвердить.",
        cmdApplying = "Выбран режим производительности %s. Он вступит в силу после перезагрузки интерфейса, которая начнётся через 3 секунды.",
        cmdReloading = "Перезагрузка интерфейса...",
        cmdCanceled = "Смена режима отменена.",
        cmdNoPendingCancel = "Смена режима не запланирована. Отменять нечего.",
        syncView = "Дальность прорисовки",
        syncAlly = "Доп. эффекты союзников",
        syncDistortion = "Искажение",
        syncRays = "Солнечные лучи",
        syncStartup = "При запуске",
        syncOn = "Вкл.",
        syncOff = "Откл.",
        syncPending = "ожидание",
        syncFailed = "ошибка",
        syncMismatch = " (отличий: %d)",
        syncFallback = "Стандартные уровни дальности прорисовки",
        syncInvalid = "Неверно заданы уровни дальности прорисовки. Используются стандартные значения.",
        syncMissing = "неизвестно",
        syncLevels = " (номинал %.2f, уровней: %d)",
        syncLabel = "Значение ESO",
        syncAttempt = "последняя попытка: %s (%s)",
        syncApiError = "ошибка API",
        syncDifferent = "считано другое значение",
        syncUnconfirmed = "нет подтверждения",
        syncAudit = "Совпадений с настройками при запуске: %d/%d.",
        syncPanel = "панель",
        syncProfile = "профиль",
        diagUnavailable = "Данные SavedVariables ещё не загружены.",
        diagNoAttempts = "В этом сеансе не зафиксировано попыток автоматически снизить качество FSR.",
        diagDisabled = "отключено: %s %s",
        diagEmpty = "сохранено=0",
        diagInvalidPage = "Страница %s вне диапазона (1–%d).",
        diagPage = "Страница %d/%d, сначала новые:",
        diagUnknownId = "Неизвестный номер отчёта. Сначала введите /rapo diag list.",
        diagClearedAll = "Все сохранённые отчёты удалены.",
        diagCleared = "Отчёт № %s удалён.",
        diagUsage = "Формат: /rapo diag [why | list [страница] | show <номер> | clear <номер|all>]",
        diagWatcher = "Наблюдение=%s этап=%s сохранено=%d последний=%s. Команды: list [страница], show <номер>, clear <номер|all>.",
        diagSummary = "%s статус=%s сбой распознавания ограничения в 30 FPS=%s режим=%s событий=%d",
        diagSaved = "сохранено № %s",
        diagAttempt = "%s->%s %s, до %s, после %s, считывание %s, прошло %.1fс",
        diagNone = "нет",
        diagNever = "никогда",
        diagUnknown = "неизвестно",
        diagYes = "да",
        diagNo = "нет",
        diagMismatch = "несоответствие",
        diagWaiting = "ожидание",
        diagWatching = "наблюдение",
        diagReadback = "считывание",
        diagSettling = "стабилизация",
        diagPost = "после смены",
        diagInactive = "отключено",
        diagObserving = "стабилизация/замер",
        diagOverlap = "наложение",
        diagShortPre = "мало замеров до смены",
        diagShortPost = "мало замеров после смены",
        diagUnstablePre = "нестабильно до смены",
        diagUnstablePost = "нестабильно после смены",
        diagGainLimit = "прирост FPS выше порога",
        diagDeadline = "истекло время считывания",
        diagFinal = "сбой итоговой проверки",
        diagFsrChanged = "смена FSR",
        diagRegionChanged = "смена зоны",
        diagContextChanged = "смена условий",
        diagLoading = "загрузка",
        diagUi = "интерфейс",
        diagUnfocused = "окно неактивно",
        diagEnergy = "проверка энергосбережения",
        diagCombat = "бой",
        diagWithdrawn = "запись отменена",
        diagWriteError = "ошибка API при записи",
        diagWriteDifferent = "после записи считано другое значение",
        diagMoving = "движение игрока",
        diagLoaded = "загрузка дополнения",
        diagNormal = "обычный",
        diagProbe = "проверка",
        diagActive = "активен",
        diagPre = "до",
        diagAfter = "после",
        diagGain = "разница",
        diagIdle = "простой",
        diagActivity = "действие",
        diagMain = "контроль",
        diagDetector = "датчик",
        diagFlags = "флаги",
        traceLock = "Включена блокировка при низком FPS",
        traceRelease = "Блокировка при низком FPS снята",
        traceRenew = "В бою продлена блокировка при низком FPS с минимальными настройками графики",
        traceRecover = "Начато восстановление дальности прорисовки",
        traceEnd = "Восстановление дальности прорисовки завершено",
        traceUp = "Начата проверка условий для повышения качества FSR",
        traceDown = "Начата проверка условий для снижения качества FSR",
        traceUpEnd = "Проверка условий для повышения качества FSR завершена",
        traceDownEnd = "Проверка условий для снижения качества FSR завершена",
        traceFailed = "Настройка не подтверждена",
        traceStopped = "Пассивная диагностика энергосбережения отключена",
        traceAbort = "Восстановление дальности прорисовки прервано",
        names = { "Производительность", "Баланс", "Качество", "Сверхвысок. кач.", [0] = "Откл." },
    },
    jp = {
        init = "アドオン起動時にFSRモードを設定しました：%s → %s。",
        same = "アドオン起動時のFSRモード：%s（変更なし）。",
        start = "FPSの監視を開始しました。プレイ中の画質を自動で調整します。",
        enter = "ESOの「アイドリング中の電力消費」設定により省電力状態に入ったと判断し、画質の自動調整を一時停止しました。",
        leave = "ESOの「アイドリング中の電力消費」設定による省電力状態が解除されたと判断し、画質の自動調整を再開しました。",
        min = "警告：画質とFSRを最低設定にしても、FPSが低い状態が続く場合があります。",
        off = "携帯型ゲーム機でRAPOを使うにはFSRが必要です。オフの状態が続く場合は、動作を安定させるために一度だけ「品質」への切り替えを試みます。",
        manual = "FSRモードが手動で変更されました：%s → %s。",
        down = "FPSが低い状態が続いたため、FSRの画質を下げました：%s → %s。",
        up = "FPSが高い状態で安定したため、FSRの画質を上げました：%s → %s。",
        saved = "診断レポート #%s を保存しました。FSR %s → %s、FPS %.2f → %.2f（30 FPS制限の見落とし：%s）。",
        possible = "可能性あり", high = "可能性が高い", unknown = "不明",
        session = "セッション", effective = "有効時間", lock = "低FPS時の画質制限", current = "現在のFSR", mode = "モード",
        zoneEnter = "シロディールに入りました。FPSに応じたFSRの自動切り替えを一時停止しました。",
        zoneLeave = "シロディールを出ました。FPSに応じたFSRの自動切り替えを再開しました。",
        zoneBalanced = "シロディールの設定に従い、FSRを「バランスモード」に変更しました。",
        zoneStart = "FPSの監視を開始しました。シロディールでは、FPSに応じたFSRの自動切り替えを一時停止しています。",
        zoneResume = "ESOの「アイドリング中の電力消費」設定による省電力状態が解除されたと判断し、「視野の範囲」と視覚効果の自動調整を再開しました。シロディールでは、FPSに応じたFSRの自動切り替えを引き続き一時停止しています。",
        debugOn = "デバッグログを有効にしました。",
        debugOff = "デバッグログを無効にしました。",
        debugCleared = "すべてのデバッグログを消去しました。",
        disabled = "RAPOを無効にしました。",
        cmdDisabled = "RAPOは無効です。ゲームパッドモードで「RAPO 設定」を開き、RAPOをオンにして「適用する」を選んでください。UIが再読み込みされます。",
        lifetime = "累計統計",
        old = "過去の統計", statsColon = "：", statsComma = "、",
        cyrodiil = "シロディール",
        cmdUsage = "使い方： /rapo stats | /rapo sync [detail] | /rapo debug | /rapo diag [why/list/show/clear] | /rapo mode [モード名] | /rapo confirm | /rapo cancel",
        cmdNoticeUsage = "通知のプレビュー：初回インストール時は /rn i [言語]、更新時は /rn u [言語] を入力してください。例：/rn uzh",
        cmdNoticeLanguage = "未対応の言語です。en、de、fr、es、ru、jp、zh のいずれかを指定してください。",
        cmdNoticeUnavailable = "通知をプレビューできません。ゲームパッドモードでゲーム画面に戻り、もう一度 /rn を入力してください。",
        cmdMode = "現在のパフォーマンスモード：%s。",
        cmdSavedMode = "RAPOは無効です。保存済みのモード：%s。",
        cmdSavedModePending = "RAPOは無効です。保存済みのモード：%s。確認待ち：%s。取り消すには /rapo cancel を入力してください。",
        cmdModePending = "現在のモード：%s。確認待ちのモード：%s。/rapo confirm を入力するとUIが再読み込みされ、変更が適用されます。取り消すには /rapo cancel を入力してください。",
        cmdUnknownMode = "不明なパフォーマンスモード：%s。使用可能なモード：45fps、60fps。",
        cmdAlreadyActive = "パフォーマンスモード %s は既に有効です。",
        cmdAlreadyPending = "モード %s はすでに確認待ちです。/rapo confirm を入力するとUIが再読み込みされ、変更が適用されます。取り消すには /rapo cancel を入力してください。",
        cmdPending = "モード変更の確認待ち：%s → %s。/rapo confirm を入力するとUIが再読み込みされ、変更が適用されます。取り消すには /rapo cancel を入力してください。",
        cmdNoPending = "確認待ちのモード変更はありません。",
        cmdApplying = "モード %s への変更を確定しました。3秒後にUIを再読み込みして適用します…",
        cmdReloading = "UIを再読み込みしています…",
        cmdCanceled = "確認待ちのモード変更を取り消しました。",
        cmdNoPendingCancel = "取り消せるモード変更はありません。",
        syncView = "視野の範囲",
        syncAlly = "味方の効果をさらに表示",
        syncDistortion = "ゆがみの表現",
        syncRays = "太陽光の表現",
        syncStartup = "起動時の設定",
        syncOn = "オン",
        syncOff = "オフ",
        syncPending = "確認待ち",
        syncFailed = "失敗",
        syncMismatch = "（不一致 %d 件）",
        syncFallback = "視野の範囲：既定の段階設定",
        syncInvalid = "「視野の範囲」の段階設定が無効なため、既定値を使用します。",
        syncMissing = "不明",
        syncLevels = "（公称値 %.2f、%d 段階）",
        syncLabel = "ESOの表示値",
        syncAttempt = "前回の試行：%s（%s）",
        syncApiError = "APIエラー",
        syncDifferent = "読み取り値の不一致",
        syncUnconfirmed = "未確認",
        syncAudit = "起動時の設定：%d/%d項目が一致。",
        syncPanel = "パネル",
        syncProfile = "プロファイル",
        diagUnavailable = "SavedVariables の準備ができていません。",
        diagNoAttempts = "このセッションでは、FSRの画質を自動で下げようとした記録はありません。",
        diagDisabled = "無効：%s %s",
        diagEmpty = "保存済み=0",
        diagInvalidPage = "%s ページは範囲外です（1～%d）。",
        diagPage = "%d/%d ページ、新しい順：",
        diagUnknownId = "不明なレポート番号です。先に /rapo diag list を入力してください。",
        diagClearedAll = "保存済みのレポートをすべて削除しました。",
        diagCleared = "レポート #%s を削除しました。",
        diagUsage = "使い方： /rapo diag [why | list [ページ] | show <番号> | clear <番号|all>]",
        diagWatcher = "監視=%s 段階=%s 保存済み=%d 最新=%s。コマンド：list [ページ]、show <番号>、clear <番号|all>",
        diagSummary = "%s 状態=%s 確度=%s モード=%s イベント数=%d",
        diagSaved = "保存済み #%s",
        diagAttempt = "%s→%s %s、変更前 %s、変更後 %s、読み取り %s、%.1f秒前",
        diagNone = "なし",
        diagNever = "未実行",
        diagUnknown = "不明",
        diagYes = "はい",
        diagNo = "いいえ",
        diagMismatch = "不一致",
        diagWaiting = "待機中",
        diagWatching = "監視中",
        diagReadback = "読み取り中",
        diagSettling = "安定待ち",
        diagPost = "変更後の測定",
        diagInactive = "無効",
        diagObserving = "安定待ち・変更後の測定",
        diagOverlap = "観測の重複",
        diagShortPre = "変更前のサンプル不足",
        diagShortPost = "変更後のサンプル不足",
        diagUnstablePre = "変更前が不安定",
        diagUnstablePost = "変更後が不安定",
        diagGainLimit = "FPSの上昇が上限超過",
        diagDeadline = "読み取り期限切れ",
        diagFinal = "最終確認失敗",
        diagFsrChanged = "FSR変更",
        diagRegionChanged = "エリア変更",
        diagContextChanged = "状況変化",
        diagLoading = "ロード中",
        diagUi = "UI表示中",
        diagUnfocused = "非アクティブ",
        diagEnergy = "省電力検出",
        diagCombat = "戦闘中",
        diagWithdrawn = "書き込み取り消し",
        diagWriteError = "書き込み時のAPIエラー",
        diagWriteDifferent = "書き込み後の値が不一致",
        diagMoving = "プレイヤーの移動",
        diagLoaded = "アドオンの読み込み",
        diagNormal = "通常",
        diagProbe = "検出中",
        diagActive = "有効",
        diagPre = "変更前",
        diagAfter = "変更後",
        diagGain = "増減",
        diagIdle = "移動未検出時間",
        diagActivity = "計測開始のきっかけ",
        diagMain = "主判定",
        diagDetector = "検出",
        diagFlags = "フラグ",
        traceLock = "低FPS時の画質制限を開始しました",
        traceRelease = "低FPS時の画質制限を解除しました",
        traceRenew = "戦闘時の最低設定のまま、低FPS時の画質制限を延長しました",
        traceRecover = "「視野の範囲」の復元を開始しました",
        traceEnd = "「視野の範囲」の復元が終了しました",
        traceUp = "FSRの画質を上げるかどうかの判定を開始しました",
        traceDown = "FSRの画質を下げるかどうかの判定を開始しました",
        traceUpEnd = "FSRの画質を上げるかどうかの判定が終了しました",
        traceDownEnd = "FSRの画質を下げるかどうかの判定が終了しました",
        traceFailed = "設定を確認できませんでした",
        traceStopped = "省電力の受動診断を無効にしました",
        traceAbort = "「視野の範囲」の復元が中断されました",
        names = { "パフォーマンス", "バランスモード", "品質", "ウルトラ品質", [0] = "オフ" },
    },
    zh = {
        init = "FSR 模式已初始化：%s → %s（插件启动）。",
        same = "FSR 模式已初始化：%s 保持不变（插件启动）。",
        start = "已开始监控（动态调节已启用）。",
        enter = "进入 ESO 待机节能状态，自动调节已暂停。",
        leave = "退出 ESO 待机节能状态，自动调节已恢复。",
        min = "警告：画质和 FSR 均已降至最低，性能仍可能不足。",
        off = "掌机不支持关闭 FSR。为保持性能稳定，稍后将恢复为质量模式。",
        manual = "已手动更改 FSR 模式：%s → %s（玩家设置）。",
        down = "FSR 降档：%s → %s（帧率持续偏低）。",
        up = "FSR 升档：%s → %s（帧率持续稳定在较高水平）。",
        saved = "已保存记录 #%s：FSR %s → %s，FPS %.2f → %.2f（30 FPS 上限判定异常，%s）。",
        possible = "可能性一般", high = "可能性高", unknown = "未知",
        session = "本次游戏", effective = "有效时间", lock = "锁定", current = "当前 FSR", mode = "模式",
        zoneEnter = "已进入西罗帝尔，FSR 自动升降档已暂停。",
        zoneLeave = "已离开西罗帝尔，FSR 自动升降档已恢复。",
        zoneBalanced = "FSR 已调整至平衡（西罗帝尔区域设置）。",
        zoneStart = "已开始监控。西罗帝尔内 FSR 自动升降档仍暂停。",
        zoneResume = "已退出 ESO 待机节能状态，画质调节已恢复。西罗帝尔内 FSR 自动升降档仍暂停。",
        debugOn = "已启用调试日志。",
        debugOff = "已停用调试日志。",
        debugCleared = "已清除所有调试日志。",
        disabled = "RAPO 已停用。",
        cmdDisabled = "RAPO 已停用。请先启用 RAPO。",
        lifetime = "累计统计",
        old = "历史统计", statsColon = "：", statsComma = "，",
        cyrodiil = "西罗帝尔",
        cmdUsage = "用法：/rapo stats | /rapo sync [detail] | /rapo debug | /rapo diag [why/list/show/clear] | /rapo mode [名称] | /rapo confirm | /rapo cancel",
        cmdNoticeUsage = "预览首次安装通知用 /rn i [语言]，预览更新通知用 /rn u [语言]。例如 /rn uzh",
        cmdNoticeLanguage = "不支持该语言。请使用 en、de、fr、es、ru、jp 或 zh。",
        cmdNoticeUnavailable = "暂时无法预览通知。请在手柄模式下返回游戏画面后重试 /rn。",
        cmdMode = "当前性能模式：%s。",
        cmdSavedMode = "RAPO 已停用。已保存的性能模式：%s。",
        cmdSavedModePending = "RAPO 已停用。已保存的性能模式：%s。待确认模式：%s。输入 /rapo cancel 取消。",
        cmdModePending = "当前性能模式：%s。待确认模式：%s。输入 /rapo confirm 在重载界面后应用，或输入 /rapo cancel 取消。",
        cmdUnknownMode = "未知性能模式：%s。可用模式：45fps、60fps。",
        cmdAlreadyActive = "性能模式 %s 已启用。",
        cmdAlreadyPending = "性能模式 %s 已在等待确认。输入 /rapo confirm 应用，或输入 /rapo cancel 取消。",
        cmdPending = "性能模式变更待确认：%s → %s。输入 /rapo confirm 在重载界面后应用，或输入 /rapo cancel 取消。",
        cmdNoPending = "没有待确认的性能模式变更。",
        cmdApplying = "正在应用性能模式 %s。将在 3 秒后重载界面……",
        cmdReloading = "正在重载界面……",
        cmdCanceled = "已取消待确认的性能模式变更。",
        cmdNoPendingCancel = "没有可取消的性能模式变更。",
        syncView = "视距",
        syncAlly = "显示额外盟友效果",
        syncDistortion = "失真",
        syncRays = "光线",
        syncStartup = "启动设置",
        syncOn = "开",
        syncOff = "关",
        syncPending = "待确认",
        syncFailed = "失败",
        syncMismatch = "（%d项不符）",
        syncFallback = "默认视距",
        syncInvalid = "视距分级无效，已使用默认设置。",
        syncMissing = "未知",
        syncLevels = "（标称 %.2f，共 %d 级）",
        syncLabel = "ESO 显示值",
        syncAttempt = "上次尝试：%s（%s）",
        syncApiError = "API 错误",
        syncDifferent = "回读值不符",
        syncUnconfirmed = "未获确认",
        syncAudit = "启动设置：%d/%d 项相符。",
        syncPanel = "面板",
        syncProfile = "预设",
        diagUnavailable = "存档数据尚未就绪。",
        diagNoAttempts = "本次游戏未观察到自动降档。",
        diagDisabled = "已停用：%s %s",
        diagEmpty = "已保存=0",
        diagInvalidPage = "页码 %s 超出范围（1～%d）。",
        diagPage = "第 %d/%d 页，最新记录在前：",
        diagUnknownId = "找不到该报告编号。请先输入 /rapo diag list 查看列表。",
        diagClearedAll = "已清除所有已保存的报告。",
        diagCleared = "已清除报告 #%s。",
        diagUsage = "用法：/rapo diag | list [页码] | show <编号> | clear <编号|all>",
        diagWatcher = "观察器=%s 阶段=%s 已保存=%d 最新=%s。可用命令：list [页码]、show <编号>、clear <编号|all>。",
        diagSummary = "%s 状态=%s 可信度=%s 模式=%s 事件数=%d",
        diagSaved = "已保存 #%s",
        diagAttempt = "%s→%s %s，调整前 %s，调整后 %s，回读 %s，距今 %.1f秒",
        diagNone = "无",
        diagNever = "从未执行",
        diagUnknown = "未知",
        diagYes = "是",
        diagNo = "否",
        diagMismatch = "不符",
        diagWaiting = "等待",
        diagWatching = "观察中",
        diagReadback = "回读中",
        diagSettling = "等待稳定",
        diagPost = "后窗采样",
        diagInactive = "已停用",
        diagObserving = "等待稳定或后窗采样",
        diagOverlap = "观测重叠",
        diagShortPre = "前窗样本不足",
        diagShortPost = "后窗样本不足",
        diagUnstablePre = "前窗不稳定",
        diagUnstablePost = "后窗不稳定",
        diagGainLimit = "帧率增幅超过上限",
        diagDeadline = "回读超时",
        diagFinal = "最终回读检查未通过",
        diagFsrChanged = "FSR 已改变",
        diagRegionChanged = "区域已改变",
        diagContextChanged = "环境已改变",
        diagLoading = "加载中",
        diagUi = "界面打开",
        diagUnfocused = "失去焦点",
        diagEnergy = "节能检测",
        diagCombat = "战斗中",
        diagWithdrawn = "写入已撤回",
        diagWriteError = "写入时发生 API 错误",
        diagWriteDifferent = "写入后回读值不符",
        diagMoving = "玩家移动",
        diagLoaded = "插件加载",
        diagNormal = "正常",
        diagProbe = "探测",
        diagActive = "已激活",
        diagPre = "调整前",
        diagAfter = "调整后",
        diagGain = "增幅",
        diagIdle = "闲置",
        diagActivity = "活动",
        diagMain = "主检查",
        diagDetector = "检测器",
        diagFlags = "标志",
        traceLock = "已启用低帧率锁定",
        traceRelease = "已解除低帧率锁定",
        traceRenew = "已在战斗最低设置下续锁",
        traceRecover = "开始恢复视距",
        traceEnd = "视距恢复结束",
        traceUp = "开始评估 FSR 升档",
        traceDown = "开始评估 FSR 降档",
        traceUpEnd = "FSR 升档评估结束",
        traceDownEnd = "FSR 降档评估结束",
        traceFailed = "设置未获确认",
        traceStopped = "被动节能诊断已停用",
        traceAbort = "视距恢复已中断",
        names = { "性能", "平衡", "质量", "最高品质", [0] = "关" },
    },
}

local labels = messages[language] or messages.en
-- Only the optional settings panel consumes the shared presentation labels.
Rapo.labels = labels
local fsrNames = {}
for i = 0, 4 do fsrNames[tostring(i)] = labels.names[i] end

-- Transport. A chat hook may synchronously trigger more events or fail.
-- Drop recursive chat, then release the guard even after a broken hook.
local isPrinting = false
local isStopped = false
local function printChat(line)
    if isPrinting then return end
    isPrinting = true
    pcall(d, line)
    isPrinting = false
end

local function notify(key, ...)
    if isStopped and key ~= "disabled" and key ~= "debugCleared" then return end
    local valid, text = pcall(string.format, labels[key], ...)
    if not valid then return end
    local prefix = key == "saved" and "[RAPO][Diag] " or "[RAPO] "
    printChat(prefix .. text)
end

-- One generation per switch. A queued chat line cannot cross an off/on
-- boundary. Keep the record even if the game cannot display the summary.
local isDebugEnabled = false
local traceEpochMs, traceGeneration = 0, 0
local failures = {}
local englishNames = messages.en.names
local LOG_LIMIT = 10000

function Output.loaded(loadedAtMs)
    traceEpochMs = loadedAtMs
end

-- Older arrays are chronological. Retain the most recent LOG_LIMIT rows
-- once. A full ring starts at nextSlot, including after reload.
function Output.initLog()
    local logs = Rapo.saved.logs
    local count = #logs
    if count > LOG_LIMIT then
        local extra = count - LOG_LIMIT
        local recent = {nextSlot = 1}
        for i = 1, LOG_LIMIT do recent[i] = logs[extra + i] end
        Rapo.saved.logs = recent
    elseif count < LOG_LIMIT then
        logs.nextSlot = nil
    else
        local slot = logs.nextSlot
        if type(slot) ~= "number" or slot < 1 or slot > LOG_LIMIT or slot % 1 ~= 0 then logs.nextSlot = 1 end
    end
end

-- This small UI interface exposes no saved tables or controller state.
local DebugLog = {}
function DebugLog.snapshot()
    local logs = Rapo.saved and Rapo.saved.logs
    if type(logs) ~= "table" then return false, 0, LOG_LIMIT end
    return isDebugEnabled, #logs, LOG_LIMIT
end

function DebugLog.clear()
    if not Rapo.saved then return end
    traceGeneration = traceGeneration + 1
    failures, Rapo.saved.logs = {}, {}
    notify("debugCleared")
end
Rapo.debugLog = DebugLog

local function writeLog(message, summary, atMs)
    local generation = traceGeneration
    local nowMs = atMs or GetGameTimeMilliseconds()
    if generation ~= traceGeneration then return end
    local prefix = string.format("[RAPO][%.3f][%d] ", (nowMs - traceEpochMs) / 1000, nowMs)
    local logs = Rapo.saved.logs
    local slot = logs.nextSlot or (#logs % LOG_LIMIT + 1)
    logs[slot] = prefix .. message
    if logs.nextSlot or #logs == LOG_LIMIT then
        logs.nextSlot = slot % LOG_LIMIT + 1
    end
    if summary and not isPrinting then
        local line = prefix .. labels[summary]
        pcall(zo_callLater, function()
            if isDebugEnabled and generation == traceGeneration then printChat(line) end
        end, 0)
    end
end

local function log(message, summary, atMs)
    if not isDebugEnabled or not Rapo.saved then return end
    pcall(writeLog, message, summary, atMs)
end

local function logFormatted(summary, template, ...)
    if not isDebugEnabled then return end
    local valid, message = pcall(string.format, template, ...)
    if valid then log(message, summary) end
end

-- Hold only the current rejection per setting. The first occurrence is
-- immediate. Summarize any additional failures on change, success or stop.
local function finishFailures(key)
    local previous = failures[key]
    failures[key] = nil
    if previous and previous.repeats > 0 then
        logFormatted(nil, "%s repeated %s more times: %s target=%s origin=%s",
            key, previous.repeats, previous.cause, previous.requested, previous.source or "-")
    end
end

function Output.disabled()
    isStopped = true
    traceGeneration = traceGeneration + 1
    isDebugEnabled, failures = false, {}
    notify("disabled")
end

function Output.toggleDebug(fromGamepad)
    if isStopped then return end
    traceGeneration = traceGeneration + 1
    local generation = traceGeneration
    local source = fromGamepad and "gamepad settings" or "/rapo debug command"
    if isDebugEnabled then
        for key in pairs(failures) do finishFailures(key) end
        log("Debug logging disabled via " .. source)
        if generation ~= traceGeneration then return end
        isDebugEnabled = false
        notify("debugOff")
    else
        isDebugEnabled = true
        log("Debug logging enabled via " .. source)
        if generation ~= traceGeneration then return end
        notify("debugOn")
    end
end

function Output.monitoringStarted(isInside)
    notify(isInside and "zoneStart" or "start")
end

function Output.idleChanged(state, wasActive, isInside, reason, rawFps, probes, hits)
    if state == "active" then
        notify("enter")
    elseif wasActive then
        notify(isInside and "zoneResume" or "leave")
    end
    logFormatted(nil, "Energy detector: %s reason=%s fps=%s probes=%s hits=%s",
        state, reason or "-", rawFps or "-", probes or "-", hits or "-")
end

function Output.pauseChanged(reason, isPaused, stillPaused)
    logFormatted(nil, "Pause %s %s; control=%s", reason, isPaused and "on" or "off",
        stillPaused and "paused" or "active")
end

function Output.regionChanged(isInside)
    notify(isInside and "zoneEnter" or "zoneLeave")
    log(isInside and "Cyrodiil entered; automatic FSR suspended" or "Cyrodiil left; automatic FSR resumed")
end

function Output.regionOverrideCancelled(reason)
    logFormatted(nil, "Cyrodiil Balanced override cancelled: %s", reason)
end

function Output.fsrChanged(beforeCode, newCode, origin, isLate)
    local previousName = fsrNames[beforeCode] or labels.unknown
    local currentName = fsrNames[newCode] or labels.unknown
    if origin == "startup" then
        notify("init", previousName, currentName)
    elseif origin == "cyrodiil" then
        notify("zoneBalanced")
    elseif origin == "down" or origin == "emergency" then
        notify("down", previousName, currentName)
    elseif origin == "up" then
        notify("up", previousName, currentName)
    elseif origin == "external" and newCode ~= "0" and not isLate then
        notify("manual", previousName, currentName)
    end
    logFormatted(nil, "FSR baseline %s (%s) previous=%s late=%s",
        englishNames[tonumber(newCode)] or "Unknown", origin,
        beforeCode or "-", isLate and "yes" or "no")
end

function Output.fsrOff()
    notify("off")
    log("FSR Off observed; Quality recovery scheduled")
end

function Output.scoreChanged(points, total, reason, fps, rawFps, elapsedMs, lowDurationMs)
    logFormatted(nil, "reason=%s fps=%s raw=%s elapsedMs=%s lowMs=%s FSR score +%s = %s",
        reason or "-", fps or "-", rawFps or "-", elapsedMs or "-", lowDurationMs or "-", points, total)
end

function Output.scoreState(state, total, reason, fps, rawFps, sinceDowngradeMs)
    logFormatted(nil, "FSR points %s total=%s reason=%s fps=%s raw=%s sinceDownMs=%s",
        state, total, reason, fps or "-", rawFps or "-", sinceDowngradeMs or "-")
end

function Output.reviewStarted(direction, delayMs, fps, highMs)
    logFormatted(direction == "up" and "traceUp" or "traceDown",
        "FSR %s Stage 2 started delayMs=%s fps=%s highMs=%s", direction, delayMs or "-", fps or "-", highMs or "-")
end

function Output.reviewEnded(direction, reason, checks, lowHits, severeHits, meanFps, recentFps, rawFps,
        supportMs, isInCombat, submitted)
    if not isDebugEnabled then return end
    if direction == "emergency" or reason == "admissionRevoked" then
        logFormatted(nil, "FSR %s %s mean=%s raw=%s submitted=%s", direction,
            reason == "admissionRevoked" and "Stage 2 admission revoked" or "switch",
            meanFps or "-", rawFps or "-", tostring(submitted))
        return
    end
    logFormatted(direction == "up" and "traceUpEnd" or "traceDownEnd",
        "FSR %s Stage 2 ended reason=%s checks=%s low=%s severe=%s mean=%s recent=%s raw=%s supportMs=%s combat=%s submitted=%s",
        direction, reason, checks, lowHits or "-", severeHits or "-", meanFps or "-", recentFps or "-",
        rawFps or "-", supportMs or "-", tostring(isInCombat), tostring(submitted))
end

-- Warning cadence is in active time and survives successive locks.
local WARNING_INTERVAL_MS = 30000
local lastWarningAtMs
function Output.minimumPressure(activeNowMs)
    if lastWarningAtMs and activeNowMs - lastWarningAtMs < WARNING_INTERVAL_MS then return end
    lastWarningAtMs = activeNowMs
    notify("min")
end

function Output.recoveryStarted(origin)
    logFormatted("traceRecover", "View recovery started (%s)", origin)
end

function Output.recoveryEnded(result, elapsedMs, origin, confirmedStepCount, lowDurationMs, eligibility)
    logFormatted("traceEnd", "View recovery %s after %s ms origin=%s steps=%s lowMs=%s eligibility=%s",
        result, elapsedMs, origin or "-", confirmedStepCount or "-", lowDurationMs or "-", eligibility or "-")
end

function Output.recoveryInterrupted(origin, reason, confirmedStepCount, keptTask)
    logFormatted(not keptTask and "traceAbort" or nil, "View recovery %s origin=%s reason=%s steps=%s",
        keptTask and "held" or "cancelled", origin, reason, confirmedStepCount)
end

function Output.lockEntered(reason, fps, rawFps, isInCombat)
    logFormatted("traceLock", "Low FPS lock enabled reason=%s fps=%s raw=%s combat=%s",
        reason or "-", fps or "-", rawFps or "-", isInCombat and "yes" or "no")
end

function Output.lockReleased(elapsedMs, reason, hasEvidence, fps, unlockMeanFps)
    logFormatted("traceRelease", "Low FPS lock released at %s ms reason=%s floorSample=%s fps=%s unlockMean=%s",
        elapsedMs, reason or "-", hasEvidence and "yes" or "no", fps or "-", unlockMeanFps or "-")
end

function Output.lockRenewed(fps, unlockMeanFps)
    logFormatted("traceRenew", "Low FPS lock renewed at combat floor fps=%s unlockMean=%s", fps or "-", unlockMeanFps or "-")
end

-- Command handlers own parsing and mode changes. Output owns every reply,
-- including the difference between an active and a pending mode.
do
    local commandReplies = {
        disabled = labels.cmdDisabled,
        usage = labels.cmdUsage,
        noticeUsage = labels.cmdNoticeUsage,
        noticeLanguage = labels.cmdNoticeLanguage,
        noticeUnavailable = labels.cmdNoticeUnavailable,
        mode = labels.cmdMode,
        modePending = labels.cmdModePending,
        savedMode = labels.cmdSavedMode,
        savedModePending = labels.cmdSavedModePending,
        unknownMode = labels.cmdUnknownMode,
        alreadyActive = labels.cmdAlreadyActive,
        alreadyPending = labels.cmdAlreadyPending,
        pending = labels.cmdPending,
        noPending = labels.cmdNoPending,
        applying = labels.cmdApplying,
        reloading = labels.cmdReloading,
        canceled = labels.cmdCanceled,
        noPendingCancel = labels.cmdNoPendingCancel,
    }

    function Output.commandReply(key, mode, pending)
        if pending and (key == "mode" or key == "savedMode") then key = key .. "Pending" end
        printChat("[RAPO] " .. string.format(commandReplies[key], mode, pending))
    end
end

-- Session reports use total time, including pauses. An explicit query at a
-- boundary consumes that deadline. A late wake never emits a backlog.
do
    local REPORT_INTERVAL_MS = 15 * 60 * 1000
    local nextReportAtMs = REPORT_INTERVAL_MS

    local function formatDuration(ms)
        local minutes = math.floor(ms / 60000)
        return string.format("%d:%02dh", math.floor(minutes / 60), minutes % 60)
    end

    local function addShare(parts, code, durationMs, denominatorMs)
        if durationMs > 0 then
            parts[#parts + 1] = string.format("%s %.0f%%", fsrNames[code], durationMs / denominatorMs * 100)
        end
    end

    function Output.statistics(kind, totalTimeMs, activeTimeMs, lockTimeMs, currentCode, mode,
            performanceMs, balancedMs, qualityMs, ultraMs, cyrodiilTimeMs)
        if kind == "periodic" and totalTimeMs < nextReportAtMs then return end
        local isSession = kind == "periodic" or kind == "session"
        if isSession and totalTimeMs >= nextReportAtMs then
            nextReportAtMs = (math.floor(totalTimeMs / REPORT_INTERVAL_MS) + 1) * REPORT_INTERVAL_MS
        end
        if kind == "periodic" and (isStopped or Rapo.saved and Rapo.saved.periodic == false) then return end

        local isLegacy = kind == "old"
        local label = isSession and labels.session or (isLegacy and labels.old or labels.lifetime)
        local parts = { label .. " " .. formatDuration(isLegacy and activeTimeMs or totalTimeMs) }
        if not isLegacy then
            parts[#parts + 1] = labels.effective .. " " .. formatDuration(activeTimeMs)
        end
        if not isLegacy and (cyrodiilTimeMs or 0) > 0 then
            parts[#parts + 1] = labels.cyrodiil .. " " .. formatDuration(cyrodiilTimeMs)
        end
        if activeTimeMs > 0 then
            parts[#parts + 1] = string.format("%s %.1f%%", labels.lock, lockTimeMs / activeTimeMs * 100)
        else
            parts[#parts + 1] = labels.lock .. " 0%"
        end
        -- The old archive keeps its original denominator. Current buckets
        -- include only recorded, enabled FSR modes in the distribution.
        local denominatorMs = isLegacy and activeTimeMs or (performanceMs + balancedMs + qualityMs + ultraMs)
        if denominatorMs > 0 then
            local shares = {}
            addShare(shares, "4", ultraMs, denominatorMs)
            addShare(shares, "3", qualityMs, denominatorMs)
            addShare(shares, "2", balancedMs, denominatorMs)
            addShare(shares, "1", performanceMs, denominatorMs)
            if #shares > 0 then parts[#parts + 1] = "FSR" .. labels.statsColon .. table.concat(shares, " / ") end
        end
        if isSession then parts[#parts + 1] = labels.current .. labels.statsColon .. (fsrNames[currentCode] or labels.unknown) end
        parts[#parts + 1] = labels.mode .. labels.statsColon .. mode
        printChat("[RAPO] " .. table.concat(parts, labels.statsComma))
    end
end

-- Startup and graphics. The caller has already read and compared the
-- settings. A rendering failure never changes a write or an audit result.
do
    function Output.settingPending(key, previous, target, origin, submittedAtMs)
        if not isDebugEnabled then return end
        local previousFailure = failures[key]
        if previousFailure and previousFailure.requested == target and previousFailure.source == origin then return end
        -- The reservation already captured this time. A new engine read could
        -- synchronously confirm the write before its submission is logged.
        log(string.format("%s submitted %s -> %s (%s); awaiting readback",
            key, previous or "-", target, origin), nil, submittedAtMs)
    end

    function Output.settingRejected(key, reason, target, origin)
        if not isDebugEnabled then return end
        local previous = failures[key]
        if previous and previous.cause == reason and previous.requested == target and previous.source == origin then
            previous.repeats = previous.repeats + 1
            return
        end
        finishFailures(key)
        failures[key] = { cause = reason, requested = target, source = origin, repeats = 0 }
        logFormatted("traceFailed", "%s write unconfirmed: %s target=%s origin=%s", key, reason, target, origin or "-")
    end

    function Output.settingConfirmed(key, value, origin)
        if not isDebugEnabled then return end
        finishFailures(key)
        logFormatted(nil, "%s confirmed: %s (%s)", key, value, origin)
    end

    function Output.initialFsrUnchanged(code)
        notify("same", fsrNames[code])
    end

    function Output.startupWriteFailed(key)
        logFormatted("traceFailed", "CVar write failed: %s", key)
    end

    local reasons = {
        ["API error"] = labels.syncApiError,
        ["different readback"] = labels.syncDifferent,
        ["no confirmation"] = labels.syncUnconfirmed,
    }
    local BLUE, YELLOW, RED = "|c87CEFA", "|cFFD54F", "|cFF6666"
    local function field(label, value, state)
        local text = BLUE .. label .. "|r " .. (value or (RED .. labels.unknown .. "|r"))
        if state == "pending" then
            return text .. " " .. YELLOW .. labels.syncPending .. "|r"
        elseif state == "failed" then
            return text .. " " .. RED .. labels.syncFailed .. "|r"
        end
        return text
    end

    local function effectValue(code)
        return code == "1" and labels.syncOn or (code == "0" and labels.syncOff or nil)
    end

    -- Use one chat item. Reset the colour before every normal value and
    -- after every warning so it cannot spill into the following field.
    function Output.settingsSummary(fsr, viewSlider, ally, distortion, rays,
            fsrState, viewState, allyState, distortionState, raysState, count, differences, usedLayoutFallback)
        local view = viewSlider and string.format("%.2f", viewSlider):gsub("0+$", ""):gsub("%.$", "")
        local startup = string.format("%d/%d", count - differences, count)
        if differences > 0 then startup = startup .. RED .. string.format(labels.syncMismatch, differences) .. "|r" end
        if usedLayoutFallback then startup = startup .. " " .. RED .. labels.syncFallback .. "|r" end
        printChat("[RAPO] " .. table.concat({
            field("FSR", fsrNames[fsr], fsrState),
            field(labels.syncView, view, viewState),
            field(labels.syncAlly, effectValue(ally), allyState),
            field(labels.syncDistortion, effectValue(distortion), distortionState),
            field(labels.syncRays, effectValue(rays), raysState),
            field(labels.syncStartup, startup),
        }, " | "))
    end

    function Output.layoutFallback()
        printChat("[RAPO] " .. labels.syncInvalid)
    end

    function Output.currentSetting(key, value, pending, reason, target, slider, levels, label, native)
        local line = "[RAPO] " .. key .. "=" .. tostring(value or labels.syncMissing)
        if slider then
            line = line .. string.format(labels.syncLevels, slider, levels)
            if label then line = line .. " " .. labels.syncLabel .. "=" .. tostring(label) end
        end
        if native then line = line .. " " .. fsrNames[value] .. " (ESO " .. native .. ")" end
        if pending then line = line .. " " .. labels.syncPending .. " " .. tostring(pending)
        elseif reason then line = line .. " " .. string.format(labels.syncAttempt, reasons[reason] or reason, tostring(target)) end
        printChat(line)
    end

    function Output.startupAudit(count, differences)
        printChat("[RAPO] " .. string.format(labels.syncAudit, count - differences, count))
    end

    function Output.startupDifference(isVerbose, key, value, target, hasPanel, video)
        if not isVerbose and not isDebugEnabled then return end
        local text = isVerbose and labels or messages.en
        local extra = hasPanel and (", " .. text.syncPanel .. "=" .. tostring(video)) or ""
        local line = key .. "=" .. tostring(value) .. extra .. " (" .. text.syncProfile .. " " .. target .. ")"
        if isVerbose then printChat("[RAPO] " .. line) else log(line) end
    end
end

-- Keep codes in diagnostic snapshots unchanged. Translate known reasons,
-- phases and evidence only when displaying them. Preserve technical values.
do
    local diagnosticReplies = {
        unavailable = labels.diagUnavailable,
        noAttempts = labels.diagNoAttempts,
        disabled = labels.diagDisabled,
        empty = labels.diagEmpty,
        invalidPage = labels.diagInvalidPage,
        page = labels.diagPage,
        unknownId = labels.diagUnknownId,
        clearedAll = labels.diagClearedAll,
        usage = labels.diagUsage,
    }

    local diagnosticTerms = {
        [true] = labels.diagYes,
        [false] = labels.diagNo,
        possible = labels.possible,
        high = labels.high,
        unknown = labels.diagUnknown,
        mismatch = labels.diagMismatch,
        waiting = labels.diagWaiting,
        watching = labels.diagWatching,
        readback = labels.diagReadback,
        settling = labels.diagSettling,
        post = labels.diagPost,
        disabled = labels.diagInactive,
        ["settling/post"] = labels.diagObserving,
        overlap = labels.diagOverlap,
        ["short-pre"] = labels.diagShortPre,
        ["short-post"] = labels.diagShortPost,
        ["unstable-pre"] = labels.diagUnstablePre,
        ["unstable-post"] = labels.diagUnstablePost,
        ["gain-over-limit"] = labels.diagGainLimit,
        ["readback-deadline"] = labels.diagDeadline,
        ["final-readback"] = labels.diagFinal,
        ["FSR-changed"] = labels.diagFsrChanged,
        ["region-changed"] = labels.diagRegionChanged,
        ["context-changed"] = labels.diagContextChanged,
        loading = labels.diagLoading,
        ui = labels.diagUi,
        unfocused = labels.diagUnfocused,
        ["energy-detector"] = labels.diagEnergy,
        combat = labels.diagCombat,
        ["write-withdrawn"] = labels.diagWithdrawn,
        ["write-API error"] = labels.diagWriteError,
        ["write-different readback"] = labels.diagWriteDifferent,
        ["player-moving"] = labels.diagMoving,
        ["addon-load"] = labels.diagLoaded,
        normal = labels.diagNormal,
        probe = labels.diagProbe,
        active = labels.diagActive,
    }

    local function term(value)
        return diagnosticTerms[value] or tostring(value)
    end

    local function formatReportId(id, maxId)
        local width = math.max(1, #tostring(math.floor(maxId)))
        return string.format("%0" .. tostring(width) .. "d", tonumber(id) or 0)
    end

    local function formatWindow(hits, samples, averageFps)
        if not samples then return "-" end
        return string.format("%d/%d @ %.2f", hits, samples, averageFps)
    end

    local function formatMainAge(ageMs)
        return (ageMs or -1) >= 0 and string.format("%.1fs", ageMs / 1000) or labels.diagNever
    end

    function Output.diagnosticStarted()
        log("Independent passive energy diagnostic observer started")
    end

    function Output.diagnosticStopped(phase, reason)
        logFormatted("traceStopped", "Passive energy diagnostic disabled after %s %s", phase, reason)
    end

    function Output.diagnosticSaved(id, maxId, fromCode, toCode, preFps, postFps, confidence)
        notify("saved", formatReportId(id, maxId), fsrNames[fromCode] or fromCode, fsrNames[toCode] or toCode,
            preFps, postFps, labels[confidence])
    end

    function Output.diagnosticReply(key, first, second)
        printChat("[RAPO][Diag] " .. string.format(diagnosticReplies[key], first, second))
    end

    function Output.diagnosticAttempt(fromCode, toCode, reason, reportId,
            preHits, preSamples, preAverage, postHits, postSamples, postAverage, readbackDelayMs, startedAtMs)
        local result = reportId and string.format(labels.diagSaved, tostring(reportId)) or term(reason)
        printChat(string.format("[RAPO][Diag] " .. labels.diagAttempt,
            fromCode, toCode, result, formatWindow(preHits, preSamples, preAverage),
            formatWindow(postHits, postSamples, postAverage),
            readbackDelayMs and (tostring(readbackDelayMs) .. "ms") or "-", (GetGameTimeMilliseconds() - startedAtMs) / 1000))
    end

    function Output.diagnosticStatus(isWatching, phase, count, id, maxId, stamp, confidence)
        local latest = maxId and string.format("#%s %s %s", formatReportId(id, maxId),
            tostring(stamp or labels.diagUnknown), term(confidence or "unknown")) or labels.diagNone
        printChat(string.format("[RAPO][Diag] " .. labels.diagWatcher, term(isWatching), term(phase), count, latest))
    end

    function Output.diagnosticEntry(id, maxId, stamp)
        printChat(string.format("#%s | %s", formatReportId(id, maxId), tostring(stamp or labels.diagUnknown)))
    end

    function Output.diagnosticSummary(id, maxId, stamp, status, confidence, mode, count)
        printChat(string.format("[RAPO][Diag #%s] " .. labels.diagSummary,
            formatReportId(id, maxId), tostring(stamp), term(status), term(confidence), tostring(mode), count))
    end

    -- Mirror the two evidence groups in the report, in switch/after order.
    -- No references to the report, its events or the observer survive here.
    function Output.diagnosticEvent(id, maxId, sequence, fromCode, toCode,
            preAverage, preHits, preSamples, postAverage, postHits, postSamples,
            switchIdleMs, switchReason, switchMainMs, switchState, switchHits, switchTicks, switchFlag, switchPauses,
            afterIdleMs, afterReason, afterMainMs, afterState, afterHits, afterTicks, afterFlag, afterPauses)
        local gain = (postAverage or 0) - (preAverage or 0)
        printChat(string.format(
            "[RAPO][Diag #%s.%d] %s>%s " .. labels.diagPre .. "=%.2f[%d/%d] " .. labels.diagAfter .. "=%.2f[%d/%d] "
            .. labels.diagGain .. "=%+.2f " .. labels.diagIdle .. "=%.1f>%.1fs " .. labels.diagActivity .. "=%s>%s "
            .. labels.diagMain .. "=%s>%s " .. labels.diagDetector .. "=%s:%d/%d/%s>%s:%d/%d/%s " .. labels.diagFlags .. "=%s>%s",
            formatReportId(id, maxId), sequence, tostring(fsrNames[fromCode] or fromCode), tostring(fsrNames[toCode] or toCode),
            preAverage or 0, preHits or 0, preSamples or 0, postAverage or 0, postHits or 0, postSamples or 0, gain,
            (switchIdleMs or 0) / 1000, (afterIdleMs or 0) / 1000,
            term(switchReason or "unknown"), term(afterReason or "unknown"),
            formatMainAge(switchMainMs), formatMainAge(afterMainMs),
            term(switchState or "unknown"), switchHits or 0, switchTicks or 0, term(switchFlag),
            term(afterState or "unknown"), afterHits or 0, afterTicks or 0, term(afterFlag),
            tostring(switchPauses or "??????"), tostring(afterPauses or "??????")))
    end

    function Output.diagnosticCleared(id, maxId)
        printChat(string.format("[RAPO][Diag] " .. labels.diagCleared, formatReportId(id, maxId)))
    end
end

-- Bind once after all handlers have been defined. Each entry has its own
-- guard: a recursive hook cannot loop back into the same handler, while a
-- distinct event (e.g. an FSR change during a score trace) can still arrive.
-- Neither successful results nor failures propagate to callers.
local function protect(handler)
    local isDelivering = false
    return function(...)
        if isDelivering then return end
        isDelivering = true
        pcall(handler, ...)
        isDelivering = false
    end
end

for name, handler in pairs(Output) do
    Output[name] = protect(handler)
end
Rapo.output = Output
