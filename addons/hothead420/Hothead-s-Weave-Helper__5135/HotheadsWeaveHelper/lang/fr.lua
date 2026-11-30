-- Textes français : remplace les textes anglais (lang/en.lua) pour le client en français.
--
-- Pour ajouter une langue : copier ce fichier sous le code de la langue du client
-- (ex. de.lua pour l'allemand) et traduire les textes. Aucun autre fichier à modifier.

local strings = {
    -- Messages
    HOTHEADSWEAVEHELPER_PERFECT                         = "PARFAIT (%d ms)",
    HOTHEADSWEAVEHELPER_SLOW                            = "LENT (%d ms)",
    HOTHEADSWEAVEHELPER_MISSED                          = "PAS D'ATTAQUE LÉGÈRE",
    HOTHEADSWEAVEHELPER_LATE                            = "ATTAQUE LÉGÈRE TARDIVE (+%d ms)",
    HOTHEADSWEAVEHELPER_AFTER                           = "après %s",

    -- Commandes
    HOTHEADSWEAVEHELPER_CHAT_LOCKED                     = "verrouillé",
    HOTHEADSWEAVEHELPER_CHAT_UNLOCKED                   = "déverrouillé",
    HOTHEADSWEAVEHELPER_CHAT_RESET                      = "position réinitialisée",
    HOTHEADSWEAVEHELPER_CHAT_LOG_ON                     = "copie dans le chat activée",
    HOTHEADSWEAVEHELPER_CHAT_LOG_OFF                    = "copie dans le chat désactivée",
    HOTHEADSWEAVEHELPER_CHAT_NEED_LAM                   = "les paramètres nécessitent LibAddonMenu-2.0",
    HOTHEADSWEAVEHELPER_CHAT_DEBUG_ON                   = "journal de diagnostic démarré. Quand vous avez terminé, tapez /reloadui pour l'enregistrer. Retaper /hwh debug arrête l'enregistrement plus tôt ; ce qui a été enregistré est conservé.",
    HOTHEADSWEAVEHELPER_CHAT_DEBUG_OFF                  = "journal de diagnostic arrêté : %d entrées. Tapez /reloadui pour l'enregistrer dans le fichier SavedVariables.",
    HOTHEADSWEAVEHELPER_CHAT_NO_DUMMY                   = "la détection des mannequins n'est pas disponible dans cette version du jeu",

    -- Paramètres : général
    HOTHEADSWEAVEHELPER_HEADER_GENERAL                  = "Général",
    HOTHEADSWEAVEHELPER_OPT_ACCOUNT_WIDE                = "Utiliser les paramètres du compte",
    HOTHEADSWEAVEHELPER_OPT_ACCOUNT_WIDE_TT             = "Enregistré par personnage. Si désactivé, ce personnage utilise ses propres paramètres, copiés de ceux du compte la première fois.",
    HOTHEADSWEAVEHELPER_OPT_LOCK                        = "Verrouiller la position",
    HOTHEADSWEAVEHELPER_OPT_LOCK_TT                     = "Si c'est déverrouillé, la jauge et les messages s'affichent quand le curseur de la souris est actif, pour pouvoir les déplacer.",
    HOTHEADSWEAVEHELPER_OPT_DUMMY                       = "Mannequins d'entraînement seulement",
    HOTHEADSWEAVEHELPER_OPT_DUMMY_TT                    = "Affiche la jauge, les messages et le son seulement quand vous frappez un mannequin d'entraînement (masqués 5 secondes après le dernier coup). Si c'est déverrouillé, tout s'affiche quand le curseur de la souris est actif, pour pouvoir le déplacer.",

    -- Paramètres : messages
    HOTHEADSWEAVEHELPER_HEADER_MESSAGES                 = "Messages",
    HOTHEADSWEAVEHELPER_OPT_POPUP                       = "Afficher les messages popup",
    HOTHEADSWEAVEHELPER_OPT_POPUP_TT                    = "Messages affichés au-dessus de la jauge.",
    HOTHEADSWEAVEHELPER_OPT_CHAT                        = "Copier les messages dans le chat",

    -- Paramètres : jauge
    HOTHEADSWEAVEHELPER_HEADER_BAR                      = "Jauge",
    HOTHEADSWEAVEHELPER_OPT_SHOW_BAR                    = "Afficher la jauge",
    HOTHEADSWEAVEHELPER_OPT_SHOW_BAR_TT                 = "Le son de relance joue même si la jauge est masquée.",
    HOTHEADSWEAVEHELPER_OPT_COMBAT                      = "En combat seulement",
    HOTHEADSWEAVEHELPER_OPT_COMBAT_TT                   = "Affiche la jauge, les messages (popup et chat) et le son seulement en combat. La jauge est vidée quand vous sortez du combat.",
    HOTHEADSWEAVEHELPER_OPT_DIRECTION                   = "Sens de remplissage",
    HOTHEADSWEAVEHELPER_DIR_LTR                         = "De gauche à droite",
    HOTHEADSWEAVEHELPER_DIR_RTL                         = "De droite à gauche",
    HOTHEADSWEAVEHELPER_OPT_WIDTH                       = "Largeur",
    HOTHEADSWEAVEHELPER_OPT_HEIGHT                      = "Hauteur",
    HOTHEADSWEAVEHELPER_OPT_LINE_LEAD                   = "Repère d'attaque légère (ms avant la fin)",
    HOTHEADSWEAVEHELPER_OPT_LINE_LEAD_TT                = "Position de la ligne blanche : combien de millisecondes avant la fin de la jauge lancer votre attaque légère. La ligne suit la durée de chaque compétence (GCD ou temps d'incantation). 0 la place tout au bout.",

    -- Paramètres : seuils
    HOTHEADSWEAVEHELPER_HEADER_THRESHOLDS               = "Seuils de timing",
    HOTHEADSWEAVEHELPER_OPT_PERFECT                     = "Weave parfait (ms)",
    HOTHEADSWEAVEHELPER_OPT_PERFECT_TT                  = "Délai attaque légère -> compétence compté comme PARFAIT. Au-delà, c'est LENT.",
    HOTHEADSWEAVEHELPER_OPT_LATE                        = "Marge d'attaque légère tardive (ms)",
    HOTHEADSWEAVEHELPER_OPT_LATE_TT                     = "Une attaque légère qui arrive plus que ce délai après la fin du GCD est signalée comme ATTAQUE LÉGÈRE TARDIVE.",
    HOTHEADSWEAVEHELPER_OPT_GRACE                       = "Fenêtre d'attaque légère simultanée (ms)",
    HOTHEADSWEAVEHELPER_OPT_GRACE_TT                    = "Une attaque légère enregistrée jusqu'à ce délai APRÈS la compétence compte quand même pour elle : quand les deux sont appuyées ensemble, l'attaque légère arrive souvent à l'addon après la compétence. 0 = strict (seules les attaques légères enregistrées avant la compétence comptent).",

    -- Paramètres : couleurs
    HOTHEADSWEAVEHELPER_HEADER_COLORS                   = "Couleurs des messages",
    HOTHEADSWEAVEHELPER_COLOR_PERFECT                   = "Parfait",
    HOTHEADSWEAVEHELPER_COLOR_SLOW                      = "Lent",
    HOTHEADSWEAVEHELPER_COLOR_MISSED                    = "Pas d'attaque légère",
    HOTHEADSWEAVEHELPER_COLOR_LATE                      = "Attaque légère tardive",

    -- Paramètres : son
    HOTHEADSWEAVEHELPER_HEADER_AUDIO                    = "Signal sonore",
    HOTHEADSWEAVEHELPER_OPT_SOUND_ON                    = "Jouer un son quand on peut relancer",
    HOTHEADSWEAVEHELPER_OPT_SOUND_ON_TT                 = "Joue quand la jauge est pleine (fin du GCD ou du temps d'incantation). Utilise le volume de l'interface du jeu.",
    HOTHEADSWEAVEHELPER_OPT_SOUND                       = "Son",

    -- Paramètres : réinitialisation
    HOTHEADSWEAVEHELPER_HEADER_RESET                    = "Réinitialisation",
    HOTHEADSWEAVEHELPER_OPT_RESET_ALL                   = "Réinitialiser tous les paramètres",
    HOTHEADSWEAVEHELPER_OPT_RESET_ALL_TT                = "Remet tous les paramètres de l'addon à leur valeur par défaut, y compris la position de la jauge (paramètres du compte ou de ce personnage, selon l'option dans Général).",
    HOTHEADSWEAVEHELPER_OPT_RESET_ALL_WARN              = "Tous vos paramètres seront perdus. Si la langue change, rechargez l'interface pour mettre ce panneau à jour.",
    HOTHEADSWEAVEHELPER_SOUND_DEFAULT_CLICK             = "Clic",
    HOTHEADSWEAVEHELPER_SOUND_POSITIVE_CLICK            = "Clic positif",
    HOTHEADSWEAVEHELPER_SOUND_NEGATIVE_CLICK            = "Clic négatif",
    HOTHEADSWEAVEHELPER_SOUND_GENERAL_ALERT_ERROR       = "Alerte d'erreur",
    HOTHEADSWEAVEHELPER_SOUND_ABILITY_SLOTTED           = "Compétence équipée",
    HOTHEADSWEAVEHELPER_SOUND_SKILL_GAINED              = "Compétence obtenue",
    HOTHEADSWEAVEHELPER_SOUND_BOOK_ACQUIRED             = "Livre obtenu",
    HOTHEADSWEAVEHELPER_SOUND_ACHIEVEMENT_AWARDED       = "Succès",
    HOTHEADSWEAVEHELPER_SOUND_CHAMPION_POINTS_COMMITTED = "Points de champion",
    HOTHEADSWEAVEHELPER_SOUND_DUEL_START                = "Début de duel",
    HOTHEADSWEAVEHELPER_SOUND_ENLIGHTENED_STATE_GAINED  = "Illumination",
    HOTHEADSWEAVEHELPER_SOUND_TELVAR_GAINED             = "Tel Var obtenu",
    HOTHEADSWEAVEHELPER_SOUND_LOCKPICKING_BREAK         = "Crochet brisé",
    HOTHEADSWEAVEHELPER_SOUND_JUSTICE_STATE_CHANGED     = "Alerte de justice",
}

for stringId, text in pairs(strings) do
    if _G[stringId] ~= nil then
        SafeAddString(_G[stringId], text, 1)
    end
end
