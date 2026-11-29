-- Default
local strings =
{
    CBAR_SUBMENU_GENERAL = "|cFFFACDGeneral|r",
    CBAR_SUBMENU_CUSTOMUI = "|cFFFACDUI Customization|r",
    CBAR_SUBMENU_TIMER = "|cFFFACDTimer Display|r",
    CBAR_SUBMENU_TIMERKB = "|cFFFACDKeyboard UI|r",
    CBAR_SUBMENU_DECIMALS = "|cFFFACDTimer Decimals|r",
    CBAR_SUBMENU_MISC = "|cFFFACDMiscellaneous|r",

    CBAR_SUBMENU_TIMER_DESC = "Here you can adjust size and postion of the timer, stacks, and target counts displays.\nThe settings are individual to the keyboard and gamepad UI's in their respective submenu, and can be changed regardless of which mode your UI is currently in.\nThe timer decimals options apply to both UI modes",
    CBAR_SUBMENU_TIMERKB_DESC = "Keyboard UI timer display settings",
    CBAR_SUBMENU_STACKKB_DESC = "Keyboard UI target count display settings",
    CBAR_SUBMENU_TARGETKB_DESC = "Keyboard UI target count display settings",

    CBAR_CAT_FBVISUAL = "[ |cffdf80Front Bar Visibility|r ]",
    CBAR_CAT_BBVISUAL = "[ |cffdf80Back Bar Visibility|r ]",
    CBAR_CAT_HOTKEY = "[ |cffdf80Hotkey Text|r ]",
    CBAR_CAT_FRAMES = "[ |cffdf80Button Frames|r ]",
    CBAR_CAT_HIGHLIGHT = "[ |cffdf80Active Ability Highlight|r ]",
    CBAR_CAT_ARROW = "[ |cffdf80Active Bar Arrow|r ]",
    CBAR_CAT_MARKER = "[ |cffdf80Enemy Markers|r ]",
    CBAR_CAT_DEBUG = "[ |cffdf80Debugging|r ]",

    CBAR_CAT_FRAMES_DESC = "Only for keyboard UI.",
    CBAR_CAT_ARROW_DESC = "Weapon swap once after clicking the Show arrow button to make the change take effect.",
    CBAR_CAT_MARKER_DESC = "yes.. I completely stole this from Untaunted.",

    CBAR_ALPHA_NAME = "Inactive bar alpha",
    CBAR_ALPHA_TT = "Higher value = more solid.\nLower value = more see through.",

    CBAR_APPLY_ACTIVE_ALPHA_NAME = "Apply active bar alpha",
    CBAR_APPLY_ACTIVE_ALPHA_TT = "Allow overriding the active bar transparency. Note that this conflicts with how the basegame indicates that targeted abilities are castable.",

    CBAR_APPLY_ACTIVE_DESAT_NAME = "Apply active bar desaturation",
    CBAR_APPLY_ACTIVE_DESAT_TT = "Allow overriding the active bar saturation/greyscale. Note that this conflicts with how the basegame indicates that targeted abilities are castable.",

    CBAR_ALPHA_USABLE_NAME = "Usable ability alpha",
    CBAR_ALPHA_USABLE_TT = "Icon opacity while the slotted ability can be used.\n100 matches the base game default.",

    CBAR_ALPHA_UNUSABLE_NAME = "Unusable ability alpha",
    CBAR_ALPHA_UNUSABLE_TT = "Icon opacity while the slotted ability cannot be used.\n57 matches the base game default.",

    CBAR_DESAT_NAME = "Inactive bar desaturation",
    CBAR_DESAT_TT = "Higher value = more grey.\nLower value = more colors.",

    CBAR_TINT_INACTIVE_NAME = "Inactive bar tint",
    CBAR_TINT_INACTIVE_TT = "Icon color tint for the inactive (back) bar.\nWhite leaves hue unchanged.",

    CBAR_DESAT_USABLE_NAME = "Usable ability desaturation",
    CBAR_DESAT_USABLE_TT = "Greyscale while the slotted ability can be used.\n0 matches the base game default.",

    CBAR_DESAT_UNUSABLE_NAME = "Unusable ability desaturation",
    CBAR_DESAT_UNUSABLE_TT = "Greyscale while the slotted ability cannot be used.\n100 matches the base game default for cooldown greyscale.",

    CBAR_APPLY_ACTIVE_TINT_NAME = "Apply active bar icon tint",
    CBAR_APPLY_ACTIVE_TINT_TT = "Allow overriding the active bar icon color tint. The base game uses a dark grey tint (not desaturation) for many unusable abilities.",

    CBAR_TINT_USABLE_NAME = "Usable ability tint",
    CBAR_TINT_USABLE_TT = "Icon color while the slotted ability can be used.\nWhite matches the base game default.",

    CBAR_TINT_UNUSABLE_NAME = "Unusable ability tint",
    CBAR_TINT_UNUSABLE_TT = "Icon color while the slotted ability cannot be used.\nDark grey (30%) matches the base game disabled tint for cost failures.",

    CBAR_OVERLAY_FRAME_ACTIVE_NAME = "Active Bar frame alpha",
    CBAR_OVERLAY_BG_ACTIVE_NAME = "Active bar button backdrop alpha",
    CBAR_OVERLAY_FRAME_INACTIVE_NAME = "Inactive Bar frame alpha",
    CBAR_OVERLAY_BG_INACTIVE_NAME = "Inactive bar button backdrop alpha",
    CBAR_BUTTON_BACKDROP_ALPHA_TT = "Opacity for the backdrop behind the ability icon.\nHigher value = more solid.\nLower value = more see through.",
    CBAR_FRAME_BORDER_ALPHA_TT = "Opacity for the button frame.\nOnly applies when Custom frames is enabled.\nHigher value = more solid.\nLower value = more see through.",

    CBAR_HOTKEY_NAME = "Show hotkeys",
    CBAR_HOTKEY_TT = "Show hotkeys under the action bar.",

    CBAR_FRAME_NAME = "Show frames",
    CBAR_FRAME_TT = "Show a frame around buttons on the actionbar.",
    CBAR_FRAME_COLOR = "Frame color",

    CBAR_HIGHLIGHT_NAME = "Show highlight",
    CBAR_HIGHLIGHT_TT = "Active skills will be highlighted.",
    CBAR_HIGHLIGHT_COLOR = "Highlight color",

    CBAR_ARROW_NAME = "Show arrow",
    CBAR_ARROW_TT = "Show an arrow near the currently active bar.",
    CBAR_ARROW_COLOR = "Arrow color",
    CBAR_ARROW_ADJUSTQS_NAME = "Adjust Quick Slot placement",
    CBAR_ARROW_ADJUSTQS_TT = "Move Quick Slot closer to the Action Bar if the arrow is hidden.\nFor keyboard UI only.",

    CBAR_TIMER_FONTKB_TT = "Timer font for keyboard UI timer.",
    CBAR_TIMER_STYLEKB_TT = "Edge effect for Keyboard UI timer numbers.",
    CBAR_STACK_FONTKB_TT = "Stacks Counter font for keyboard UI.",
    CBAR_STACK_STYLEKB_TT = "Edge effect of the Keyboard UI stacks counter.",
    CBAR_TARGET_FONTKB_TT = "Target Counter font for keyboard UI.",
    CBAR_TARGET_STYLEKB_TT = "Edge effect of the Keyboard UI targets counter.",

    CBAR_TIMER_FONTGP_TT = "Timer font for Gamepad UI timer.",
    CBAR_TIMER_STYLEGP_TT = "Edge effect for Gamepad UI timer numbers.",
    CBAR_STACK_FONTGP_TT = "Stacks Counter font for Gamepad UI.",
    CBAR_STACK_STYLEGP_TT = "Edge effect of the Gamepad UI stacks counter.",
    CBAR_TARGET_FONTGP_TT = "Target Counter font for Gamepad UI.",
    CBAR_TARGET_STYLEGP_TT = "Edge effect of the Gamepad UI targets counter.",

    CBAR_TIMER_FONT = "Timer font",
    CBAR_TIMER_SIZE = "Timer size",
    CBAR_TIMER_STYLE = "Timer style",
    CBAR_TIMER_Y_NAME = "Adjust timer height",
    CBAR_TIMER_Y_TT = "Move timer [<- down] or [up ->]",

    CBAR_STACK_FONT = "Stack counter font",
    CBAR_STACK_SIZE = "Stacks counter size",
    CBAR_STACK_STYLE = "Stacks counter style",
    CBAR_STACK_X_NAME = "Adjust stacks position",
    CBAR_STACK_X_TT = "Move stacks counter [<- left] or [right ->]",

    CBAR_TARGET_FONT = "Target counter font",
    CBAR_TARGET_SIZE = "Targets counter size",
    CBAR_TARGET_STYLE = "Targets counter style",
    CBAR_TARGET_X_NAME = "Adjust targets position",
    CBAR_TARGET_X_TT = "Move targets counter [<- left] or [right ->]",

    CBAR_DECIMAL_CHOICE_NAME = "Enable timer decimals",
    CBAR_DECIMAL_CHOICE_TT = "Always = Will always display decimals if the timer is active.\nExpire = Will enable more options.\nNever = Never.",
    CBAR_DECIMAL_THOLD_NAME = "Decimals threshold",
    CBAR_DECIMAL_THOLD_TT = "Decimals will show when timers fall below selected amount of seconds remaining",

    CBAR_EXPIRE_NAME = "Change expiring timer color",
    CBAR_EXPIRE_TT = "Change timer color when duration is running out.",
    CBAR_EXPIRE_THOLD_NAME = "Expiring timer threshold",
    CBAR_EXPIRE_THOLD_TT = "Color will change when timers fall below selected amount of seconds remaining if the setting is enabled",
    CBAR_EXPIRE_COLOR = "Expiring timer color",

    CBAR_MARKER_NAME = "Show Enemy Markers",
    CBAR_MARKER_TT = "Display a red arrow over the head of enemies you are currently in combat with.",
    CBAR_MARKER_SIZE = "Enemy Marker Size",

    CBAR_DBG_NAME = "Debug mode",
    CBAR_DBG_TT = "Display ability update events in the chat (|cFF0000SPAM WARNING!|r).",

    CBAR_DISCLAIMER = "All credit goes to |cFFFF00@andy.s|r for his incredible work and dedication to the community.\nAt first I only made a few customization changes to better suit myself personally and added options to enable adjustments of these.\nThe tracking functions for the ability timers are inspired by the work of Solinur and Phinix, and I've learned all I know about it from reading their code (and I still have much to learn).",
}

for stringId, stringValue in pairs(strings) do
    ZO_CreateStringId(stringId, stringValue)
    SafeAddVersion(stringId, 1)
end
