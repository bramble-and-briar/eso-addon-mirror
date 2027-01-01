-- lang/en.lua
-- English strings (default; other languages override single entries)

-- Only global of the addon (shared by all lua files): WhatDropsHere
WhatDropsHere = {}
local WDH = WhatDropsHere

local WDH_STRINGS = {
    -- General
    PREFIX              = "|c66CCFF[WDH]|r ",
    DEBUG_PREFIX        = "|c888888[WDH-Debug]|r ",

    -- Debug
    DEBUG_ON            = "|c88FF88[WDH]|r Debug mode ON.",
    DEBUG_OFF           = "|c88FF88[WDH]|r Debug mode OFF.",
    -- %s = source, %s = zone, %s = targetType, %s = AoE setting, %d = gold, %s = type
    DEBUG_SESSION       = "%s |cAAAAAA(zone: %s, targetType=%s, AoE setting=%s, gold=%d, type=%s)|r",
    -- %s = item, %d = count, %s = category
    DEBUG_PREV          = "Leftovers of %s? Distance %.1f m",
    DEBUG_ITEM          = "  %s x%d |cAAAAAA-> %s|r",
    -- %s = item link, %d = count
    DEBUG_NO_WINDOW     = "Loot without loot window: %s x%d",
    DEBUG_NEW_TARGET    = "New target without LOOT_CLOSED in between, previous session saved.",
    -- %s = source
    DEBUG_REOPEN        = "%s reopened, only known leftovers - not counted again.",
    DEBUG_FROM_CONTAINER = "  |cAAAAAAsource name from the container used in the backpack: %s|r",
    -- %s = source, %s = name of the game setting
    DEBUG_AOE_SKIPPED   = "%s: \"%s\" is on, not counted:",
    DEBUG_NO_NAME       = "Loot without a source name discarded:",
    -- %s = action, %s = target
    DEBUG_INTERACT_DIALOG = "%s opens a dialog: no loot source",
    DEBUG_HARVEST       = "Harvested in %.1f s (from the interact key to the loot)",
    DEBUG_INTERACT      = "Interaction: %s - %s |cAAAAAA(info=%s, context=%s, unit=%s)|r",
    -- %s = item link, %d = count, %s = source of the open loot window
    DEBUG_DURING_WINDOW = "Loot during loot window, but not in its list (not counted): %s x%d (window: %s)",
    -- %s = item link, %d = count
    DEBUG_AFTER_WINDOW  = "Loot shortly after loot window, but not in its list (not counted): %s x%d",
    DEBUG_TIMEOUT       = "No LOOT_CLOSED after 5 sec., session saved anyway.",
    DEBUG_LATE          = "|cFFAA00Loot window was already empty (auto-loot was faster), counting the received loot:|r",

    -- Statistics (/wdh)
    -- %s = source, %s = zone, %d = loots, %d = gold
    RECORD_HEADER       = "|cFFFFFF%s|r |cAAAAAA(%s)|r - looted %dx, %d gold",
    RECORD_ALL_ZONES    = "all %d zones",  -- instead of the zone, %d = number of zones
    RECORD_PICKPOCKET   = " |cFFAA00[pickpocketing]|r",
    RECORD_THEFT        = " |cFF6666[theft]|r",
    RECORD_LOOSE        = "Loose items",
    DEBUG_LOOSE_IGNORED = "|cFFAA00Item lying around (%s), not recorded:|r",
    -- %s = name, %d = count, %d = hits, %d = loots, %s = qualities
    RECORD_LINE         = "  %s: %d total, in %d of %d (%s)",
    RECORD_ITEM         = "      %s: %d total, in %d of %d (%s)",
    -- %s = set name, %s = slots, %d = count, %d = hits, %d = loots, %s = qualities
    RECORD_SET          = "  Set %s [%s]: %d total, in %d of %d (%s)",
    RECORD_NONE         = "|cAAAAAA[WDH]|r No data found.",
    RECORD_NO_LAST      = "|cAAAAAA[WDH]|r No last source known. Usage: /wdh [source name], overview: /wdh_zones",

    -- Zone list (/wdh_zone)
    ZONE_HEADER         = "|cFFFFFF[WDH] Sources in %s:|r",
    ZONE_ENTRY          = "  %s: %dx",

    -- Zone overview (/wdh_zones)
    ZONES_HEADER        = "|cFFFFFF[WDH] Saved data:|r",
    -- %s = zone, %d = sources, %d = loots
    ZONES_ENTRY         = "  %s: %d sources, %d loots",

    -- Crosshair display
    -- %d = loots
    HUD_HEADER          = "|cAAAAAAlooted %dx|r",
    -- %d = number of zones (resource nodes combined over all zones)
    -- %s = name of the game setting
    HUD_AOE_HINT        = "|cFFAA00\"%s\" is on: not counted|r",
    HUD_ZONES           = "|cAAAAAA · %d zones|r",
    -- %d = gold per loot
    HUD_GOLD            = "|cAAAAAA · avg %d gold|r",
    -- %s = name (colored), %d = count, %d = percent
    HUD_ITEM            = "%s  |cAAAAAA%dx · %d %%|r",
    -- %s = set name (colored), %s = slots, %d = count, %d = percent
    HUD_SET             = "%s [%s]  |cAAAAAA%dx · %d %%|r",
    -- %d = number of further entries, %s = name for /wdh
    HUD_MORE            = "|cAAAAAA+%d more (/wdh %s)|r",

    -- Settings
    NAMES_SET           = "|c88FF88[WDH]|r Show names at the crosshair from: %s",
    NAMES_USAGE         = "|cFFFF00[WDH]|r Usage: /wdh_names 0-5 (0 = everything by name, 2 = green and up, 3 = blue and up)",
    SHOW_SET            = "|c88FF88[WDH]|r Display threshold for all enabled source types: %s",
    SHOW_USAGE          = "|cFFFF00[WDH]|r Usage: /wdh_show 0-5 (0 = everything, 1 = white and up, 3 = blue and up)",
    HUD_ON              = "|c88FF88[WDH]|r Crosshair display ON.",
    HUD_OFF             = "|c88FF88[WDH]|r Crosshair display OFF.",
    HUD_UNITS_ON        = "|c88FF88[WDH]|r Display for living targets ON.",
    HUD_UNITS_OFF       = "|c88FF88[WDH]|r Display for living targets OFF.",
    SETS_ON             = "|c88FF88[WDH]|r Zone sets window ON.",
    SETS_OFF            = "|c88FF88[WDH]|r Zone sets window OFF.",

    -- Zone sets window
    SETS_SUBTITLE       = "Sets",                -- after the zone name
    SETS_SEEN           = "%dx found",           -- %d = set pieces you got in this zone
    SETS_MORE           = "+%d more",
    SETS_NONE           = "No sets known for this zone yet.",
    SETS_NO_LIBSETS     = "Only sets you found here. All sets of the zone with LibSets.",
    SETS_GROUP_OVERLAND = "Drops",
    SETS_GROUP_ANTIQUITY = "Antiquities",
    SETS_GROUP_CRAFTED  = "Crafted",
    SETS_GROUP_DUNGEON  = "Dungeon",
    SETS_GROUP_TRIAL    = "Trial",
    SETS_NORMAL         = "Normal",              -- difficulty after the dungeon/trial heading
    SETS_VETERAN        = "Veteran",

    -- Reset
    RESET_CONFIRM       = "yes",
    RESET_USAGE         = "|cFFFF00[WDH]|r Delete all data: /wdh_reset yes",
    RESET_DONE          = "|c88FF88[WDH]|r All data deleted.",

    -- Misc
    PICKPOCKET_UNKNOWN  = "Unknown victim",
    LEAD_NAME           = "Lead: %s",
    DIG_SITE            = "Dig Site",  -- fallback when the "Excavate" interaction is missing
    -- %s = dig site, %s = antiquity
    DEBUG_DIG_START     = "Excavation: %s (%s)",
    -- %s = game over flags
    DEBUG_DIG_FAILED    = "Excavation failed (%s), not counted.",
    -- %s = item link
    DEBUG_DIG_REWARD    = "  %s: reward of the antiquity, not counted",
    ZONE_ANYWHERE       = "anywhere",
    SET_UNKNOWN         = "Set #%d",
}

-- Settings menu (LibAddonMenu)
WDH_STRINGS.MENU_INTRO            = "Remembers what every loot source has given you so far and shows it at the crosshair.\n" ..
                                    "|cFFFF88All loot is recorded (for corpses see below).|r The display settings only decide what appears at the crosshair."
WDH_STRINGS.MENU_AOE_HEADER       = "Exact counts for corpses"
WDH_STRINGS.MENU_AOE_ON           = "|cFFAA00The game setting \"%s\" is on: corpses are not counted.|r\n" ..
                                    "The game puts the loot of several corpses into one window and only gives one name. All other sources are still counted."
WDH_STRINGS.MENU_AOE_OFF          = "|c88FF88The game setting \"%s\" is off: corpses are counted.|r"
WDH_STRINGS.MENU_AOE_BUTTON       = "Turn off"
WDH_STRINGS.MENU_AOE_BUTTON_TT    = "Turns off the game setting \"%s\". You then have to loot every corpse separately."
WDH_STRINGS.MENU_AOE_HINT         = "Hint at the crosshair"
WDH_STRINGS.MENU_AOE_HINT_TT      = "Shows a hint at corpses while \"%s\" is on and they are therefore not counted."
WDH_STRINGS.MENU_HUD_HEADER       = "Crosshair display"
WDH_STRINGS.MENU_HUD              = "Enable display"
WDH_STRINGS.MENU_HUD_TT           = "Shows next to the crosshair what the targeted source has given you so far. Hidden in combat."
WDH_STRINGS.MENU_MAX_LINES        = "Maximum entries"
WDH_STRINGS.MENU_MAX_LINES_TT     = "Further entries appear as \"+N more\". Full list with /wdh <name>."
WDH_STRINGS.MENU_TYPES_HEADER     = "Display by source type"
WDH_STRINGS.MENU_TYPES_INFO       = "Per source type: from which quality entries appear at the crosshair, or \"Off\". Entries below are only hidden, everything is always recorded."
WDH_STRINGS.MENU_ENEMIES          = "Enemies"
WDH_STRINGS.MENU_ENEMIES_TT       = "Corpses of enemies, animals and NPCs."
WDH_STRINGS.MENU_UNITS            = "   also living enemies"
WDH_STRINGS.MENU_SETS_HEADER      = "Sets of the zone"
WDH_STRINGS.MENU_SETS             = "Show window"
WDH_STRINGS.MENU_SETS_TT          = "Window on the HUD with the sets that drop in the current zone (all of them with LibSets), " ..
                                    "how many pieces of each you have collected and how many you found here. " ..
                                    "Move it with the mouse cursor. Hidden in combat. Also /wdh_sets or a keybind."
WDH_STRINGS.MENU_SETS_OVERLAND    = "Drops in the open world"
WDH_STRINGS.MENU_SETS_OVERLAND_TT = "Sets from enemies, bosses, delves, public dungeons and chests of the zone " ..
                                    "(also Cyrodiil, Imperial City, battlegrounds)."
WDH_STRINGS.MENU_SETS_ANTIQUITY   = "Antiquities"
WDH_STRINGS.MENU_SETS_ANTIQUITY_TT = "Mythic items of the zone: single-piece sets you excavate and assemble from fragments."
WDH_STRINGS.MENU_SETS_CRAFTED     = "Crafted sets"
WDH_STRINGS.MENU_SETS_CRAFTED_TT  = "Sets that can be crafted at the set stations of the zone. They never drop."
WDH_STRINGS.MENU_SETS_DUNGEON     = "Dungeon sets"
WDH_STRINGS.MENU_SETS_DUNGEON_TT  = "Sets of dungeons and arenas, including monster sets. Only shown inside the dungeon or arena."
WDH_STRINGS.MENU_SETS_TRIAL       = "Trial sets"
WDH_STRINGS.MENU_SETS_TRIAL_TT    = "Sets of trials. Only shown inside the trial."
WDH_STRINGS.MENU_UNITS_TT         = "Shows the statistics as soon as you target a living enemy (outside of combat)."
WDH_STRINGS.MENU_CONTAINERS       = "Chests and containers"
WDH_STRINGS.MENU_CONTAINERS_TT    = "Chests, sacks, barrels, crates, backpacks and other containers with a loot window."
WDH_STRINGS.MENU_RESOURCES        = "Resources"
WDH_STRINGS.MENU_RESOURCES_TT     = "Ore, wood, plants, fibers, runestones, solvents."
WDH_STRINGS.MENU_ALL_ZONES        = "Combine resources of all zones"
WDH_STRINGS.MENU_ALL_ZONES_TT     = "Shows the statistics of a resource node or collected critter (e.g. butterfly) from all zones together, at the crosshair and with /wdh. Leads are only shown for the current zone. Fishing holes, chests, Psijic portals and stolen goods stay separate per zone. The data is still stored per zone."
WDH_STRINGS.MENU_OTHER            = "Critters and other"
WDH_STRINGS.MENU_OTHER_TT         = "Critters picked up with \"Take\" and items without a loot window."
WDH_STRINGS.MENU_THEFT            = "Theft"
WDH_STRINGS.MENU_THEFT_TT         = "Owned containers, safeboxes and items that belong to someone. Stored separately from free containers with the same name."
WDH_STRINGS.MENU_EXCAVATION       = "Dig sites"
WDH_STRINGS.MENU_EXCAVATION_TT    = "Bonus loot of successful excavations. The antiquity itself is not counted."
WDH_STRINGS.MENU_DATA_HEADER      = "Database"
WDH_STRINGS.MENU_DATA_INFO        = "Every loot is stored completely: each item with item ID and category. All settings above only affect the display and can be changed at any time, also for past data."
WDH_STRINGS.MENU_NAME_QUALITY     = "Show names from quality"
WDH_STRINGS.MENU_NAME_QUALITY_TT  = "Below this, items are grouped into their category (e.g. \"Blacksmithing material\"). Set items, furnishings, style pages, treasure maps and leads always by name; trash, treasures and gear without a set always as a category. Full list with /wdh <name>."
-- %d = zones, %d = sources, %d = loots
WDH_STRINGS.MENU_DATA_SUMMARY     = "Recorded: %d zones, %d sources, %d loots."
WDH_STRINGS.MENU_ZONES            = "Zones in chat"
WDH_STRINGS.MENU_ZONES_TT         = "Lists all zones with recorded data in chat (like /wdh_zones)."
WDH_STRINGS.MENU_RESET            = "Delete all data"
WDH_STRINGS.MENU_RESET_TT         = "Deletes all collected loot. Settings are kept."
WDH_STRINGS.MENU_RESET_WARNING    = "All collected loot will be deleted permanently."
WDH_STRINGS.MENU_DEV_HEADER       = "Development"
WDH_STRINGS.MENU_DEBUG            = "Debug output in chat"
WDH_STRINGS.MENU_DEBUG_TT         = "Shows every loot with source, type and categories in chat. Applies to all characters."

-- Per-character settings
-- %s = character name
WDH_STRINGS.MENU_CHAR_INFO        = "The display settings apply to |cFFFFFF%s|r only. Every character has its own."
WDH_STRINGS.MENU_SHOW_OFF         = "Off"
WDH_STRINGS.MENU_COPY_HEADER      = "Settings of other characters"
WDH_STRINGS.MENU_COPY_INFO        = "Copies all display settings of another character to this character."
WDH_STRINGS.MENU_COPY_FROM        = "Copy from"
WDH_STRINGS.MENU_COPY_FROM_TT     = "A character appears here once it has logged in with What Drops Here?."
WDH_STRINGS.MENU_COPY_NONE        = "(no other characters)"
WDH_STRINGS.MENU_COPY             = "Copy"
WDH_STRINGS.MENU_COPY_TT          = "Replaces the display settings of this character with those of the selected character."
WDH_STRINGS.MENU_COPY_WARNING     = "The display settings of this character will be overwritten."
-- %s = character name
WDH_STRINGS.COPY_DONE             = "|c88FF88[WDH]|r Display settings copied from %s."

-- Gear slots
local WDH_SLOT_NAMES = {
    armor   = "Armor",
    weapon  = "Weapon",
    jewelry = "Jewelry",
    -- New slot since API 101052; name from the game
    trinket = ITEMTYPE_TRINKET and GetString("SI_ITEMTYPE", ITEMTYPE_TRINKET) or "Trinket",
}

-- Category display names (keys from WDH_Categories.lua)
local WDH_CAT_NAMES = {
    SET             = "Set gear",
    GEAR_ARMOR      = "Armor without set",
    GEAR_WEAPON     = "Weapon without set",
    GEAR_JEWELRY    = "Jewelry without set",
    GEAR_COMPANION  = "Companion gear",
    TREASURE        = "Treasures",
    TRASH           = "Trash",
    FURNISHING      = "Furnishing",
    FURNISHING_PLAN = "Furnishing plan",
    MOTIF           = "Motif",
    STYLE_PAGE      = "Style page",
    RECIPE          = "Recipe",
    COLLECTIBLE     = "Collectible",
    TREASURE_MAP    = "Treasure map",
    SURVEY          = "Survey report",
    SCRIBING_INK    = "Luminous ink",
    TROPHY          = "Trophy",
    CONTAINER       = "Container",
    MAT_SMITH       = "Blacksmithing material",
    MAT_CLOTH       = "Clothing material (cloth)",
    MAT_LEATHER     = "Clothing material (leather)",
    MAT_WOOD        = "Woodworking material",
    MAT_JEWELRY     = "Jewelry material",
    MAT_STYLE       = "Style material",
    MAT_TRAIT       = "Trait material",
    MAT_FURNISHING  = "Furnishing material",
    TEMPER          = "Temper",
    REAGENT         = "Reagent",
    SOLVENT         = "Solvent",
    INGREDIENT      = "Ingredient",
    FISH            = "Fish",
    RUNE_ASPECT     = "Aspect rune",
    RUNE_ESSENCE    = "Essence rune",
    RUNE_POTENCY    = "Potency rune",
    LURE            = "Bait",
    CONSUMABLE      = "Consumable",
    GLYPH           = "Glyph",
    SOUL_GEM        = "Soul gem",
    TOOL            = "Tool",
    LEAD            = "Lead",
    TRINKET         = ITEMTYPE_TRINKET and GetString("SI_ITEMTYPE", ITEMTYPE_TRINKET) or "Trinket",
    NO_ITEM         = "Other (no item)",
    MISC            = "Other",
}

WDH.L          = WDH_STRINGS
WDH.SLOT_NAMES = WDH_SLOT_NAMES
WDH.CAT_NAMES  = WDH_CAT_NAMES

-- Keybind (bindings.xml)
ZO_CreateStringId("SI_BINDING_NAME_WHATDROPSHERE_TOGGLE_ZONE_SETS", "Show/hide zone sets")
