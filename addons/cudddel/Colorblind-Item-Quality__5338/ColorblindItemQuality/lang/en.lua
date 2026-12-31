-- English texts (default)
local strings = {
    SI_COLORBLINDITEMQUALITY_COLOR0 = "Gray",
    SI_COLORBLINDITEMQUALITY_COLOR1 = "White",
    SI_COLORBLINDITEMQUALITY_COLOR2 = "Green",
    SI_COLORBLINDITEMQUALITY_COLOR3 = "Blue",
    SI_COLORBLINDITEMQUALITY_COLOR4 = "Purple",
    SI_COLORBLINDITEMQUALITY_COLOR5 = "Gold",
    SI_COLORBLINDITEMQUALITY_COLOR6 = "Orange",

    SI_COLORBLINDITEMQUALITY_LINE = "Quality: <<1>>",

    SI_COLORBLINDITEMQUALITY_OPT_RECOLOR = "Use own quality colors",
    SI_COLORBLINDITEMQUALITY_OPT_RECOLOR_TT = "Lists that are already open show changed colors after they are refreshed, at the latest after /reloadui.",
    SI_COLORBLINDITEMQUALITY_OPT_MODE = "Quality in item tooltips",
    SI_COLORBLINDITEMQUALITY_MODE_BOTH = "Color name and number",
    SI_COLORBLINDITEMQUALITY_MODE_NAME = "Color name",
    SI_COLORBLINDITEMQUALITY_MODE_NUMBER = "Number (0 to 6)",
    SI_COLORBLINDITEMQUALITY_MODE_ROMAN = "Roman numeral (I to VI)",
    SI_COLORBLINDITEMQUALITY_MODE_STARS = "Stars",
    SI_COLORBLINDITEMQUALITY_MODE_OFF = "Off",
    SI_COLORBLINDITEMQUALITY_OPT_FRAME = "Colored frame in item tooltips",
    SI_COLORBLINDITEMQUALITY_OPT_FRAME_TT = "Draws a frame in the quality color around the tooltip and shows the quality on a badge beside it. If the quality in tooltips is turned off, only the frame is shown.",
    SI_COLORBLINDITEMQUALITY_OPT_BADGE = "Position of the badge at the tooltip",
    SI_COLORBLINDITEMQUALITY_OPT_BADGE_TT = "The badge with the quality is docked to the right or left side of the tooltip. If there is no room, it moves to the other side. On the comparison tooltip of equipped items it always sits on the top right edge.",
    SI_COLORBLINDITEMQUALITY_BADGE_RIGHT = "Right side",
    SI_COLORBLINDITEMQUALITY_BADGE_LEFT = "Left side",
    SI_COLORBLINDITEMQUALITY_BADGE_TOP = "Top, next to the item icon",
    SI_COLORBLINDITEMQUALITY_OPT_LIST = "Quality next to item names in lists",
    SI_COLORBLINDITEMQUALITY_OPT_LIST_TT = "Applies to inventory, bank, stores, crafting, loot and guild store. Number: 0 gray, 1 white, 2 green, 3 blue, 4 purple, 5 gold, 6 orange. As Roman numeral, gray stays 0. Stars: one star per level, gray has none.",
    SI_COLORBLINDITEMQUALITY_OPT_POSITION = "Position in lists",
    SI_COLORBLINDITEMQUALITY_OPT_POSITION_TT = "The game cuts off the end of very long item names. A mark after the name can then be missing.",
    SI_COLORBLINDITEMQUALITY_POSITION_AFTER = "After the name",
    SI_COLORBLINDITEMQUALITY_POSITION_BEFORE = "Before the name",
    SI_COLORBLINDITEMQUALITY_OPT_UNDERLINE = "Underline item names",
    SI_COLORBLINDITEMQUALITY_OPT_UNDERLINE_TT = "Underlines the names of all items of this quality in lists.",
    SI_COLORBLINDITEMQUALITY_OPT_COLORS = "Colors",
    SI_COLORBLINDITEMQUALITY_OPT_RESET = "Reset colors",
    SI_COLORBLINDITEMQUALITY_OPT_RESET_TT = "Purple becomes dark green and gold becomes red, all other qualities get the colors of the game.",
}

for id, text in pairs(strings) do
    ZO_CreateStringId(id, text)
    SafeAddVersion(id, 1)
end
