local strings = {
    ADDON_NAME = "Universal Assistant",

    SHOW_WELCOME = "Willkommensnachricht anzeigen",
    SHOW_WELCOME_TOOLTIP = "Zeigt beim Einloggen mit einem Charakter eine Willkommensnachricht im Chat an.",
    WELCOME_MESSAGE = "|cFFFFFF[|r|c3A92FFU|r|cFFFFFFniversal|r|cFFFF00A|r|cFFFFFFssistant]|r zu Ihren Diensten!",

    LANGUAGE = "Sprache",
    AUTO_LANGUAGE = "Add-on-Sprache automatisch wählen",
    AUTO_LANGUAGE_TOOLTIP = "Verwendet die Sprache des ESO-Clients, wenn sie verfügbar ist. Andernfalls wird Englisch verwendet.",

    ACCOUNT_WIDE = "Kontoweite Einstellungen verwenden",
    ACCOUNT_WIDE_TOOLTIP = "Verwendet ein Einstellungsprofil für alle Charaktere. Ein neues Charakterprofil beginnt mit den standardmäßig deaktivierten Einstellungen.",
    PROFILE_SETTINGS = "Einstellungsprofile",
    PROFILE_SETTINGS_TOOLTIP = "Verwaltet kontoweite Einstellungen oder getrennte Einstellungen für jeden Charakter.",
    PROFILE_ACCOUNT_WIDE = "Kontoweit",

    ACTIVE_PROFILE = "Aktives Profil",
    ACTIVE_PROFILE_TOOLTIP = "Das derzeit verwendete Einstellungsprofil.",

    COPY_SETTINGS_FROM = "Einstellungen kopieren von",
    COPY_SETTINGS_FROM_TOOLTIP = "Wählt ein anderes Charakterprofil, dessen Einstellungen kopiert werden sollen.",
    CONFIRM_COPY = "Kopieren bestätigen",
    CONFIRM_COPY_TOOLTIP = "Öffnet eine Bestätigung zum Kopieren des gewählten Profils.",
    PROFILE_COPY_CONFIRM_TITLE = "Einstellungen kopieren",
    PROFILE_COPY_CONFIRM_TEXT = "Einstellungen von Profil „%s“ nach Profil „%s“ kopieren? Die aktuellen Einstellungen von Profil „%s“ werden überschrieben.",

    DELETE_PROFILE = "Einstellungsprofil löschen",
    DELETE_PROFILE_TOOLTIP = "Wählt ein anderes Charakterprofil zum Löschen.",
    CONFIRM_DELETE = "Löschen bestätigen",
    CONFIRM_DELETE_TOOLTIP = "Öffnet eine Bestätigung zum Löschen des gewählten Profils.",
    PROFILE_DELETE_CONFIRM_TITLE = "Profil löschen",
    PROFILE_DELETE_CONFIRM_TEXT = "Einstellungsprofil „%s“ löschen? Diese Aktion kann nicht rückgängig gemacht werden.",

    MASS_DECONSTRUCT = "Massenzerlegung",
}

local ua = UAssistant
ua.RegisterLanguage("de", "Deutsch", strings)

ZO_CreateStringId("SI_UA_ADDON_NAME", strings.ADDON_NAME)

ZO_CreateStringId("SI_BINDING_NAME_UA_DECONSTRUCT", strings.MASS_DECONSTRUCT)
