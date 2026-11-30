local moduleStrings = {
    REPAIR = "Reparatur, Aufladen und Forschung",
    REPAIR_TOOLTIP = "Aktiviert automatische Reparaturen, das Aufladen von Waffen und die Erforschung von Handwerkseigenschaften.",
    REPAIR_PANEL = "Universal Assistant Reparatur, Aufladen und Forschung",
}

local strings = {
    AUTO_REPAIR = "Automatische Reparatur",
    AUTO_REPAIR_TOOLTIP = "Einstellungen für die automatische Reparatur ausgerüsteter Gegenstände.",

    ENABLE_REPAIR = "Ausgerüstete Gegenstände automatisch reparieren",
    ENABLE_REPAIR_TOOLTIP = "Prüft und repariert nur ausgerüstete Gegenstände.",

    REPAIR_THRESHOLD = "Reparieren bei oder unter",
    REPAIR_THRESHOLD_TOOLTIP = "Repariert ausgerüstete Gegenstände, wenn ihr Zustand diesen Prozentsatz oder weniger erreicht.",
    REPAIR_THRESHOLD_SET = "Ausrüstung wird bei %d%% repariert.",

    USE_CROWN_REPAIR_KITS_FIRST = "Kronen-Reparatursets zuerst verwenden",
    USE_CROWN_REPAIR_KITS_FIRST_TOOLTIP = "Wenn aktiviert, werden zuerst Kronen-Reparatursets und danach normale Reparatursets verwendet. Wenn deaktiviert, werden nur normale Reparatursets verwendet. Kronen-Reparatursets können nur außerhalb des Kampfes verwendet werden.",

    REPAIR_IN_COMBAT = "Im Kampf reparieren",
    REPAIR_IN_COMBAT_TOOLTIP = "Erlaubt die Verwendung normaler Reparatursets im Kampf. Das Spiel erlaubt Kronen-Reparatursets nur außerhalb des Kampfes.",
    TRACK_REPAIR_KITS = "Verbleibende Reparatursets verfolgen",
    TRACK_REPAIR_KITS_TOOLTIP = "Aktiviert getrennte Warnungen bei wenigen normalen Reparatursets. Kronen-Reparatursets werden nicht gezählt.",
    REPAIR_KIT_WARNING_THRESHOLD = "Warnung für verbleibende Reparatursets anzeigen",
    REPAIR_KIT_WARNING_THRESHOLD_TOOLTIP = "Zeigt nach der Reparatur die Anzahl verbleibender Reparatursets an, wenn sie diesen Wert oder weniger erreicht.",
    REPAIR_CHAT_MESSAGES = "Reparaturmeldungen im Chat",
    REPAIR_CHAT_MESSAGES_TOOLTIP = "Zeigt für jeden automatisch reparierten Gegenstand eine Chatmeldung an.",

    ITEM_REPAIRED = "%s um %d%% repariert.",
    REPAIR_KITS_REMAINING = "Verbleibende Reparatursets: %d.",

    AUTO_RECHARGE = "Automatisches Aufladen von Waffen",
    AUTO_RECHARGE_TOOLTIP = "Einstellungen für das automatische Aufladen ausgerüsteter Waffen.",

    ENABLE_RECHARGE = "Ausgerüstete Waffen automatisch aufladen",
    ENABLE_RECHARGE_TOOLTIP = "Prüft und lädt nur ausgerüstete Waffen auf.",

    RECHARGE_THRESHOLD = "Aufladen bei oder unter",
    RECHARGE_THRESHOLD_TOOLTIP = "Lädt ausgerüstete Waffen auf, wenn ihre Verzauberungsladung diesen Prozentsatz oder weniger erreicht.",
    RECHARGE_THRESHOLD_SET = "Waffen werden bei %d%% aufgeladen.",

    USE_CROWN_SOUL_GEMS_FIRST = "Kronen-Seelensteine zuerst verwenden",
    USE_CROWN_SOUL_GEMS_FIRST_TOOLTIP = "Wenn aktiviert, werden zuerst Kronen-Seelensteine und danach normale gefüllte Seelensteine verwendet. Wenn deaktiviert, werden nur normale Seelensteine verwendet.",

    RECHARGE_IN_COMBAT = "Im Kampf aufladen",
    RECHARGE_IN_COMBAT_TOOLTIP = "Erlaubt das automatische Aufladen ausgerüsteter Waffen im Kampf.",
    TRACK_SOUL_GEMS = "Verbleibende Seelensteine verfolgen",
    TRACK_SOUL_GEMS_TOOLTIP = "Aktiviert getrennte Warnungen bei wenigen normalen gefüllten Seelensteinen. Kronen-Seelensteine werden nicht gezählt.",
    SOUL_GEM_WARNING_THRESHOLD = "Warnung für verbleibende Seelensteine anzeigen",
    SOUL_GEM_WARNING_THRESHOLD_TOOLTIP = "Zeigt nach dem Aufladen die Anzahl verbleibender gefüllter Seelensteine an, wenn sie diesen Wert oder weniger erreicht.",
    RECHARGE_CHAT_MESSAGES = "Auflademeldungen im Chat",
    RECHARGE_CHAT_MESSAGES_TOOLTIP = "Zeigt für jede automatisch aufgeladene Waffe eine Chatmeldung an.",

    ITEM_RECHARGED = "%s um %d%% aufgeladen.",
    SOUL_GEMS_REMAINING = "Verbleibende gefüllte Seelensteine: %d.",

    RESEARCH = "Forschung",
    RESEARCH_TOOLTIP = "Einstellungen für die Erforschung von Handwerkseigenschaften.",
    RESEARCH_CHAT_MESSAGES = "Forschungsmeldungen im Chat",
    RESEARCH_CHAT_MESSAGES_TOOLTIP = "Zeigt, welchen Gegenstand und welche Eigenschaft Universal Assistant automatisch zur Forschung gestartet hat.",
    RESEARCH_STARTED = "Forschung von %s mit der Eigenschaft %s gestartet.",
    RESEARCH_BLACKSMITHING = "Schmiedekunst",
    RESEARCH_CLOTHING = "Schneiderei",
    RESEARCH_WOODWORKING = "Schreinerei",
    RESEARCH_JEWELRY = "Schmuckhandwerk",
    RESEARCH_SELECT_ALL = "Alle auswählen",
    RESEARCH_PRIORITY = "Forschungspriorität",
    RESEARCH_PRIORITY_TOOLTIP = "Der Reihe nach prüft die Optionen von oben nach unten: zuerst den Gegenstand links, dann den Gegenstand rechts. Kürzeste Forschungszeit bevorzugt den verfügbaren Gegenstand, dessen Eigenschaft früher fertig erforscht ist.",
    RESEARCH_PRIORITY_SEQUENCE = "Der Reihe nach",
    RESEARCH_PRIORITY_SHORTEST = "Kürzeste Forschungszeit",
}

local ua = UAssistant
ua.AddLanguageStrings("de", moduleStrings)
ua.AddLanguageStrings("de", strings, "REPAIR")
