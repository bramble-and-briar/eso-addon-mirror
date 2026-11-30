-- Textes anglais (langue par défaut) : crée les identifiants de chaîne HOTHEADSWEAVEHELPER_*.
-- Chargé avant les autres langues ; les autres fichiers remplacent ces textes.

local strings = {
    -- Messages
    HOTHEADSWEAVEHELPER_PERFECT                         = "PERFECT (%d ms)",
    HOTHEADSWEAVEHELPER_SLOW                            = "SLOW (%d ms)",
    HOTHEADSWEAVEHELPER_MISSED                          = "NO LIGHT ATTACK",
    HOTHEADSWEAVEHELPER_LATE                            = "LATE LA (+%d ms)",
    HOTHEADSWEAVEHELPER_AFTER                           = "after %s",

    -- Commandes
    HOTHEADSWEAVEHELPER_CHAT_LOCKED                     = "locked",
    HOTHEADSWEAVEHELPER_CHAT_UNLOCKED                   = "unlocked",
    HOTHEADSWEAVEHELPER_CHAT_RESET                      = "position reset",
    HOTHEADSWEAVEHELPER_CHAT_LOG_ON                     = "chat log on",
    HOTHEADSWEAVEHELPER_CHAT_LOG_OFF                    = "chat log off",
    HOTHEADSWEAVEHELPER_CHAT_NEED_LAM                   = "settings require LibAddonMenu-2.0",
    HOTHEADSWEAVEHELPER_CHAT_DEBUG_ON                   = "debug log started. When you are done, type /reloadui to save it. Typing /hwh debug again stops recording early; what has been recorded is kept.",
    HOTHEADSWEAVEHELPER_CHAT_DEBUG_OFF                  = "debug log stopped: %d entries. Type /reloadui to save it to the SavedVariables file.",
    HOTHEADSWEAVEHELPER_CHAT_NO_DUMMY                   = "target dummy detection is not available in this game version",

    -- Paramètres : général
    HOTHEADSWEAVEHELPER_HEADER_GENERAL                  = "General",
    HOTHEADSWEAVEHELPER_OPT_ACCOUNT_WIDE                = "Use account-wide settings",
    HOTHEADSWEAVEHELPER_OPT_ACCOUNT_WIDE_TT             = "Saved per character. When off, this character uses its own settings, starting from a copy of the account-wide ones the first time.",
    HOTHEADSWEAVEHELPER_OPT_LOCK                        = "Lock position",
    HOTHEADSWEAVEHELPER_OPT_LOCK_TT                     = "When unlocked, the bar and messages are shown whenever the mouse cursor is active, so you can drag them.",
    HOTHEADSWEAVEHELPER_OPT_DUMMY                       = "Target dummies only",
    HOTHEADSWEAVEHELPER_OPT_DUMMY_TT                    = "Shows the bar, messages and sound only while you are hitting a target dummy (hidden 5 seconds after the last hit). While unlocked, everything is shown when the mouse cursor is active so you can move it.",

    -- Paramètres : messages
    HOTHEADSWEAVEHELPER_HEADER_MESSAGES                 = "Messages",
    HOTHEADSWEAVEHELPER_OPT_POPUP                       = "Show popup messages",
    HOTHEADSWEAVEHELPER_OPT_POPUP_TT                    = "Messages displayed above the progress bar.",
    HOTHEADSWEAVEHELPER_OPT_CHAT                        = "Log messages to chat",

    -- Paramètres : jauge
    HOTHEADSWEAVEHELPER_HEADER_BAR                      = "Progress bar",
    HOTHEADSWEAVEHELPER_OPT_SHOW_BAR                    = "Show progress bar",
    HOTHEADSWEAVEHELPER_OPT_SHOW_BAR_TT                 = "The recast sound still plays when the bar is hidden.",
    HOTHEADSWEAVEHELPER_OPT_COMBAT                      = "Combat only",
    HOTHEADSWEAVEHELPER_OPT_COMBAT_TT                   = "Shows the bar, messages (popup and chat) and sound only in combat. The bar is emptied when you leave combat.",
    HOTHEADSWEAVEHELPER_OPT_DIRECTION                   = "Fill direction",
    HOTHEADSWEAVEHELPER_DIR_LTR                         = "Left to right",
    HOTHEADSWEAVEHELPER_DIR_RTL                         = "Right to left",
    HOTHEADSWEAVEHELPER_OPT_WIDTH                       = "Width",
    HOTHEADSWEAVEHELPER_OPT_HEIGHT                      = "Height",
    HOTHEADSWEAVEHELPER_OPT_LINE_LEAD                   = "Light attack marker (ms before end)",
    HOTHEADSWEAVEHELPER_OPT_LINE_LEAD_TT                = "Position of the white line: how many milliseconds before the end of the bar to start your light attack. The line moves with each skill's duration (GCD or cast time). 0 puts it at the very end.",

    -- Paramètres : seuils
    HOTHEADSWEAVEHELPER_HEADER_THRESHOLDS               = "Timing thresholds",
    HOTHEADSWEAVEHELPER_OPT_PERFECT                     = "Perfect weave (ms)",
    HOTHEADSWEAVEHELPER_OPT_PERFECT_TT                  = "Light attack -> skill delay counted as PERFECT. Above this it is SLOW.",
    HOTHEADSWEAVEHELPER_OPT_LATE                        = "Late light attack margin (ms)",
    HOTHEADSWEAVEHELPER_OPT_LATE_TT                     = "A light attack landing more than this after the end of the GCD is reported as LATE LA.",
    HOTHEADSWEAVEHELPER_OPT_GRACE                       = "Simultaneous light attack window (ms)",
    HOTHEADSWEAVEHELPER_OPT_GRACE_TT                    = "A light attack registered up to this long AFTER the skill still counts for it: when both are pressed together, the light attack often reaches the addon after the skill. 0 = strict (only light attacks registered before the skill count).",

    -- Paramètres : couleurs
    HOTHEADSWEAVEHELPER_HEADER_COLORS                   = "Message colors",
    HOTHEADSWEAVEHELPER_COLOR_PERFECT                   = "Perfect",
    HOTHEADSWEAVEHELPER_COLOR_SLOW                      = "Slow",
    HOTHEADSWEAVEHELPER_COLOR_MISSED                    = "No light attack",
    HOTHEADSWEAVEHELPER_COLOR_LATE                      = "Late light attack",

    -- Paramètres : son
    HOTHEADSWEAVEHELPER_HEADER_AUDIO                    = "Audio cue",
    HOTHEADSWEAVEHELPER_OPT_SOUND_ON                    = "Play a sound when ready to recast",
    HOTHEADSWEAVEHELPER_OPT_SOUND_ON_TT                 = "Plays when the bar fills up (end of the GCD or cast time). Uses the game's interface volume.",
    HOTHEADSWEAVEHELPER_OPT_SOUND                       = "Sound",

    -- Paramètres : réinitialisation
    HOTHEADSWEAVEHELPER_HEADER_RESET                    = "Reset",
    HOTHEADSWEAVEHELPER_OPT_RESET_ALL                   = "Reset all settings",
    HOTHEADSWEAVEHELPER_OPT_RESET_ALL_TT                = "Restores every setting of this addon to its default value, including the bar position (account-wide or this character, depending on the option in General).",
    HOTHEADSWEAVEHELPER_OPT_RESET_ALL_WARN              = "All your settings will be lost. If the language changes, reload the UI to update this panel.",
    HOTHEADSWEAVEHELPER_SOUND_DEFAULT_CLICK             = "Click",
    HOTHEADSWEAVEHELPER_SOUND_POSITIVE_CLICK            = "Positive click",
    HOTHEADSWEAVEHELPER_SOUND_NEGATIVE_CLICK            = "Negative click",
    HOTHEADSWEAVEHELPER_SOUND_GENERAL_ALERT_ERROR       = "Error alert",
    HOTHEADSWEAVEHELPER_SOUND_ABILITY_SLOTTED           = "Ability slotted",
    HOTHEADSWEAVEHELPER_SOUND_SKILL_GAINED              = "Skill gained",
    HOTHEADSWEAVEHELPER_SOUND_BOOK_ACQUIRED             = "Book acquired",
    HOTHEADSWEAVEHELPER_SOUND_ACHIEVEMENT_AWARDED       = "Achievement",
    HOTHEADSWEAVEHELPER_SOUND_CHAMPION_POINTS_COMMITTED = "Champion points",
    HOTHEADSWEAVEHELPER_SOUND_DUEL_START                = "Duel start",
    HOTHEADSWEAVEHELPER_SOUND_ENLIGHTENED_STATE_GAINED  = "Enlightened",
    HOTHEADSWEAVEHELPER_SOUND_TELVAR_GAINED             = "Tel Var gained",
    HOTHEADSWEAVEHELPER_SOUND_LOCKPICKING_BREAK         = "Lockpick break",
    HOTHEADSWEAVEHELPER_SOUND_JUSTICE_STATE_CHANGED     = "Justice alert",
}

for stringId, text in pairs(strings) do
    if _G[stringId] == nil then
        ZO_CreateStringId(stringId, text)
    end
end
