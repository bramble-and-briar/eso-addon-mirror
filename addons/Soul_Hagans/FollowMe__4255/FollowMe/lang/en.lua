-- Default language (English). Also used as fallback for any missing translations.
-- To add a new language: create lang/<code >.lua using SafeAddString(..., "...", 1) as in ru.lua.

ZO_CreateStringId("FOLLOWME_NOT_IN_GROUP", "You are not in a group.")
ZO_CreateStringId("FOLLOWME_AUTO_TELEPORT", "Auto-teleporting to ")
ZO_CreateStringId("FOLLOWME_TELEPORTING", "Teleporting to ")

ZO_CreateStringId("FOLLOWME_DIALOG_SUMMONED", "YOU ARE SUMMONED")
ZO_CreateStringId("FOLLOWME_DIALOG_YES", "Yes")
ZO_CreateStringId("FOLLOWME_DIALOG_NO", "No")
ZO_CreateStringId("FOLLOWME_DIALOG_TEXT", "<<1>>\n<<2>>\n\nTeleport?")

ZO_CreateStringId("FOLLOWME_SETTINGS_AUTO_ACCEPT", "Auto-accept")
ZO_CreateStringId("FOLLOWME_SETTINGS_AUTO_ACCEPT_TT", "Automatically teleport to the sender without a prompt.")
ZO_CreateStringId("FOLLOWME_SETTINGS_SHOW_OWN", "Show own signals")
ZO_CreateStringId("FOLLOWME_SETTINGS_SHOW_OWN_TT", "Show the teleport dialog when receiving your own signal.")
ZO_CreateStringId("FOLLOWME_SETTINGS_HIDE_CHAT", "Hide beacon messages in chat")
ZO_CreateStringId("FOLLOWME_SETTINGS_HIDE_CHAT_TT", "Hides technical FM: beacon messages from the chat window.")
ZO_CreateStringId("FOLLOWME_SETTINGS_SHOW_BUTTON", "Show chat button")
ZO_CreateStringId("FOLLOWME_SETTINGS_SHOW_BUTTON_TT", "Display a button for sending a signal in the chat window.")
ZO_CreateStringId("FOLLOWME_SETTINGS_BUTTON_X", "Button X Position")
ZO_CreateStringId("FOLLOWME_SETTINGS_BUTTON_X_TT", "Adjusts the horizontal position of the button in the chat window.")
ZO_CreateStringId("FOLLOWME_SETTINGS_RESET_BUTTON", "Reset button position")
ZO_CreateStringId("FOLLOWME_SETTINGS_RESET_BUTTON_TT", "Resets the button position to the default value.")
ZO_CreateStringId("FOLLOWME_SETTINGS_ACCOUNT_WIDE", "Save settings account-wide")
ZO_CreateStringId("FOLLOWME_SETTINGS_ACCOUNT_WIDE_TT", "If enabled, settings will be shared across all characters on your account.")

ZO_CreateStringId("SI_BINDING_NAME_FOLLOWME_SEND", "FollowMe: Send Signal")
ZO_CreateStringId("SI_BINDING_NAME_FOLLOWME_YES", "FollowMe: Accept Summon (Teleport)")
ZO_CreateStringId("SI_BINDING_NAME_FOLLOWME_NO", "FollowMe: Decline Summon (Cancel)")

ZO_CreateStringId("FOLLOWME_HELP_TITLE", "FollowMe - commands:")
ZO_CreateStringId("FOLLOWME_HELP_FM", "/fm - prepare signal with current location")
ZO_CreateStringId("FOLLOWME_HELP_FMAUTO", "/fmauto - toggle auto-accept teleport")
ZO_CreateStringId("FOLLOWME_HELP_FMSHOW", "/fmshow - toggle showing own signals")
ZO_CreateStringId("FOLLOWME_HELP_FMPOS", "/fmpos [number] - set button X position (0-500)")
ZO_CreateStringId("FOLLOWME_HELP_FMSETTINGS", "/fmsettings - open settings")

ZO_CreateStringId("FOLLOWME_STATUS_ON", "|c00FF00ON|r")
ZO_CreateStringId("FOLLOWME_STATUS_OFF", "|cFF0000OFF|r")
ZO_CreateStringId("FOLLOWME_ACCOUNT_WIDE", "|c00FF00account-wide|r")
ZO_CreateStringId("FOLLOWME_CHARACTER_ONLY", "|cFF0000character only|r")

ZO_CreateStringId("FOLLOWME_BUTTON_RESET", "Button position reset.")
ZO_CreateStringId("FOLLOWME_BUTTON_POSITION_SET", "Button position set: ")
ZO_CreateStringId("FOLLOWME_BUTTON_POSITION_USAGE", "Usage: /fmpos [0-500]")
ZO_CreateStringId("FOLLOWME_BUTTON_CURRENT_POSITION", "Current button position: ")
ZO_CreateStringId("FOLLOWME_SETTINGS_APPLIED", "Settings now save for: ")
ZO_CreateStringId("FOLLOWME_RELOAD_UI_REQUIRED", "Reload UI to apply changes (/reloadui)")

ZO_CreateStringId("FOLLOWME_TOOLTIP_TITLE", "|cFFFFFFFollowMe|r")
ZO_CreateStringId("FOLLOWME_TOOLTIP_DESC", "LMB - prepare beacon with current location")

ZO_CreateStringId("FOLLOWME_DEMO_PLAYER", "Test Player")
ZO_CreateStringId("FOLLOWME_DEMO_ZONE", "Test Zone")