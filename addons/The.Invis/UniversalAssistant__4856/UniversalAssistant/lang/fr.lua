local strings = {
    ADDON_NAME = "Universal Assistant",
    SHOW_WELCOME = "Afficher le message de bienvenue",
    SHOW_WELCOME_TOOLTIP = "Affiche un message de bienvenue dans le chat lors de la connexion d'un personnage.",
    WELCOME_MESSAGE = "|cFFFFFF[|r|c3A92FFU|r|cFFFFFFniversal|r|cFFFF00A|r|cFFFFFFssistant]|r à votre service !",
    LANGUAGE = "Langue",
    AUTO_LANGUAGE = "Sélectionner automatiquement la langue de l'add-on",
    AUTO_LANGUAGE_TOOLTIP = "Utilise la langue du client ESO lorsqu'elle est disponible. Sinon, l'anglais est utilisé.",
    ACCOUNT_WIDE = "Utiliser les paramètres du compte",
    ACCOUNT_WIDE_TOOLTIP = "Utilise un profil de paramètres pour tous les personnages. Un nouveau profil de personnage commence avec les paramètres désactivés par défaut.",
    PROFILE_SETTINGS = "Profils de paramètres",
    PROFILE_SETTINGS_TOOLTIP = "Gère les paramètres du compte ou des paramètres distincts pour chaque personnage.",
    PROFILE_ACCOUNT_WIDE = "Compte entier",
    ACTIVE_PROFILE = "Profil actif",
    ACTIVE_PROFILE_TOOLTIP = "Le profil de paramètres actuellement utilisé.",
    COPY_SETTINGS_FROM = "Copier les paramètres depuis",
    COPY_SETTINGS_FROM_TOOLTIP = "Sélectionne le profil d'un autre personnage dont les paramètres doivent être copiés.",
    CONFIRM_COPY = "Confirmer la copie",
    CONFIRM_COPY_TOOLTIP = "Ouvre une confirmation pour copier le profil sélectionné.",
    PROFILE_COPY_CONFIRM_TITLE = "Copier les paramètres",
    PROFILE_COPY_CONFIRM_TEXT = "Copier les paramètres du profil « %s » vers le profil « %s » ? Les paramètres actuels du profil « %s » seront écrasés.",
    DELETE_PROFILE = "Supprimer le profil de paramètres",
    DELETE_PROFILE_TOOLTIP = "Sélectionne le profil d'un autre personnage à supprimer.",
    CONFIRM_DELETE = "Confirmer la suppression",
    CONFIRM_DELETE_TOOLTIP = "Ouvre une confirmation pour supprimer le profil sélectionné.",
    PROFILE_DELETE_CONFIRM_TITLE = "Supprimer le profil",
    PROFILE_DELETE_CONFIRM_TEXT = "Supprimer le profil de paramètres « %s » ? Cette action est irréversible.",
    MASS_DECONSTRUCT = "Déconstruction de masse",
}

local ua = UAssistant
ua.RegisterLanguage("fr", "Francais", strings)
ZO_CreateStringId("SI_UA_ADDON_NAME", strings.ADDON_NAME)
ZO_CreateStringId("SI_BINDING_NAME_UA_DECONSTRUCT", strings.MASS_DECONSTRUCT)
