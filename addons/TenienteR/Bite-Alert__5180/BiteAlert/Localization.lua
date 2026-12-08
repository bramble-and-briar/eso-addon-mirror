-- Localización. Los archivos lang\<idioma>.lua rellenan BiteAlert.strings.
-- Si falta un idioma o una clave, se usan los textos por defecto en inglés.
BiteAlert = BiteAlert or {}

local DEFAULT_STRINGS = {
    BITE_ALERT_TEXT = "Fish on! Reel in",
    MENU_SECTION_GENERAL = "General",
    MENU_SECTION_SOUND = "Sound",
    MENU_SECTION_POSITION = "Alert position",
    MENU_PREVIEW_INFO = "The previews are only shown while this panel is open.",
    MENU_PREVIEW_ALERT = "Alert preview",
    MENU_PREVIEW_ALERT_TIP = "Shows the alert on screen so you can place it.",
    MENU_PREVIEW_REFERENCE = "Fishing prompt reference",
    MENU_PREVIEW_REFERENCE_TIP = "Shows a copy of the game fishing prompt, to place the alert relative to it.",
    REFERENCE_HOLE_NAME = "Lake Fishing Hole",
    MENU_ENABLED = "Show alert",
    MENU_ENABLED_TIP = "Turns the bite alert on or off.",
    MENU_SOUND_INFO = "The game does not let addons play their own audio files, only sounds that already exist in the game. This one is only heard at the cooking station, so it is unlikely to be mistaken for another sound while fishing.",
    MENU_SOUND = "Bite sound",
    MENU_SOUND_TIP = "Plays a sound when a fish bites.",
    MENU_SOUND_PLAY = "Play sound",
    MENU_SOUND_PLAY_TIP = "Plays the bite sound so you know what to expect.",
    MENU_OFFSET_X = "Horizontal position",
    MENU_OFFSET_X_TIP = "Offset from the screen center. Negative values move the alert to the left.",
    MENU_OFFSET_Y = "Vertical position",
    MENU_OFFSET_Y_TIP = "Offset from the screen center. Positive values move the alert down.",
}

BiteAlert.strings = BiteAlert.strings or {}

function BiteAlert.L(key)
    return BiteAlert.strings[key] or DEFAULT_STRINGS[key] or key
end
