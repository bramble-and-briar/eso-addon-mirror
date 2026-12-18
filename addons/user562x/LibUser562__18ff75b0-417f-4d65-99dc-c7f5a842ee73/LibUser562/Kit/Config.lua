local L = LibUser562
if not L then return end
L.parts = L.parts or {}
L.parts.kit = L.parts.kit or {}
local P = L.parts.kit

--------------------------------------------------
-- Config
--------------------------------------------------
L.RAINBOW_COLORS = { "FF2222", "FF9900", "FFEE00", "33DD33", "00CCCC", "3399FF", "BB44EE" }

L.FONT_CHOICES = {
    { name = "Gamepad Medium",  value = "EsoUI/Common/Fonts/FTN57.otf" },
    { name = "Gamepad Bold",    value = "EsoUI/Common/Fonts/FTN87.otf" },
    { name = "Gamepad Light",   value = "EsoUI/Common/Fonts/FTN47.otf" },
    { name = "Univers Regular", value = "EsoUI/Common/Fonts/Univers57.otf" },
    { name = "Univers Light",   value = "EsoUI/Common/Fonts/univers55.otf" },
    { name = "Univers Bold",    value = "EsoUI/Common/Fonts/univers67.otf" },
    { name = "Prose Antique",   value = "EsoUI/Common/Fonts/ProseAntiquePSMT.otf" },
    { name = "Trajan Pro",      value = "EsoUI/Common/Fonts/TrajanPro-Regular.otf" },
    { name = "Handwritten",     value = "EsoUI/Common/Fonts/Handwritten_Bold.otf" },
    { name = "Arial Narrow",    value = "EsoUI/Common/Fonts/arialn.ttf" },
    { name = "Consolas",        value = "EsoUI/Common/Fonts/consola.ttf" },
}

L.WARNING_COLOR = "FF3333"

L.SAVED_ACCOUNT_TIP      = "Account-wide: the same on all your characters."
L.SAVED_CHARACTER_TIP    = "Per character: set separately on each of your characters."
L.CHARACTER_SETTINGS_TIP = "Lets this character have its own settings for this page.\n• On: only this character uses them\n• Off: shared by all your characters"
L.TIP_GOOD_HEX          = "7FD16B"
L.TIP_WARN_HEX          = L.WARNING_COLOR

L.CONTACT = {
    xbox    = "user562",
    discord = "user562.",
}

L.MY_ADDONS = {
    {
        name        = "AllinOne",
        title       = "|cD65AD6All In One|r",
        description = "Your action bar, HUD, gear, builds, group tools, quickslot wheel, games and more, all in one add-on.",
    },
    {
        name        = "PvPUA",
        title       = "|c4F81BDP|r|cC2AA49v|r|cDE5B4EP|r |cFF8800UA!|r",
        description = "Tells you when something is under attack in Cyrodiil, Imperial City and more.",
    },
    {
        name        = "WhereIsIt",
        title       = "Where Is It?",
        description = "Shows where your items and currencies are across your characters, bank, guild banks and houses.",
    },
    {
        name        = "AutoConsume",
        title       = "AutoConsume",
        description = "Uses your food and drinks, plus your XP and AP boosts, for you.",
        mergedInto  = "AllinOne",
    },
    {
        name        = "VerticalBuffsDebuffs",
        title       = "VerticalBuffsDebuffs",
        description = "Shows your buffs and debuffs in vertical lists with timers.",
        mergedInto  = "AllinOne",
    },
    {
        name        = "LibUser562",
        title       = "LibUser562",
        description = "The settings library these add-ons use.",
    },
}

local BOX_FILL   = "LibUser562/Textures/boxfill.dds"
local BOX_EDGE   = "LibUser562/Textures/boxedge.dds"
local BOX_SILVER = 0.55
local BOX_COORDS = {
    { 0,    0.25, 0,    0.25 }, { 0.25, 0.75, 0,    0.25 }, { 0.75, 1,    0,    0.25 },
    { 0,    0.25, 0.25, 0.75 }, { 0.25, 0.75, 0.25, 0.75 }, { 0.75, 1,    0.25, 0.75 },
    { 0,    0.25, 0.75, 1    }, { 0.25, 0.75, 0.75, 1    }, { 0.75, 1,    0.75, 1    },
}

local ADDONS_ENTRY_ID = "LibUser562_Addons"
local WHATS_NEW_ICON  = "EsoUI/Art/AnnounceWindow/gamepad/gp_announcement_Icon.dds"
local MANAGE_SCENE    = "gamepad_addons"

local STATUS_INSTALLED = "|c33DD33Installed|r"
local STATUS_OFF       = "|cFFAA33Turned Off|r"
local STATUS_MISSING   = "|c8C8C8CNot Installed|r"
local STATUS_UNINSTALL = "|cFF3333Uninstall|r"

--------------------------------------------------
-- Shared
--------------------------------------------------
P.BOX_FILL = BOX_FILL
P.BOX_EDGE = BOX_EDGE
P.BOX_SILVER = BOX_SILVER
P.BOX_COORDS = BOX_COORDS
P.ADDONS_ENTRY_ID = ADDONS_ENTRY_ID
P.WHATS_NEW_ICON = WHATS_NEW_ICON
P.MANAGE_SCENE = MANAGE_SCENE
P.STATUS_INSTALLED = STATUS_INSTALLED
P.STATUS_OFF = STATUS_OFF
P.STATUS_MISSING = STATUS_MISSING
P.STATUS_UNINSTALL = STATUS_UNINSTALL
