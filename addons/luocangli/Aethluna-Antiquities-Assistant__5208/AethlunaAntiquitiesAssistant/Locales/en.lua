--[[
    Aethluna Antiquities Assistant
    Locales/en.lua -- English strings
--]]

AethlunaAA = AethlunaAA or {}
AethlunaAA.Strings = AethlunaAA.Strings or {}

AethlunaAA.Strings.en = {

    ------------------------------------------------------------
    -- General
    ------------------------------------------------------------
    CHAT_PREFIX = "AAA",
    MSG_LOADED = "Aethluna Antiquities Assistant v%s loaded. Type |cffff00/aaa help|r for commands.",

    ------------------------------------------------------------
    -- Recording
    ------------------------------------------------------------
    MSG_RECORD_FAILED = "Could not record: no valid position or map.",
    MSG_NO_MAP = "Could not determine the current map.",

    ------------------------------------------------------------
    -- Data
    ------------------------------------------------------------
    MSG_COUNT = "|cffffff%d|r sites across |cffffff%d|r maps.",
    MSG_COUNT_MAP = "Map |cffffff%s|r: |cffffff%d|r sites.",
    MSG_CLEARED_MAP = "Cleared %d records on map |cffffff%s|r.",
    MSG_CLEARED_ALL = "Cleared all %d records.",
    MSG_NEAREST_DELETED = "Removed the nearest record (%.1f m away).",
    MSG_NO_NEAREST = "No record within %.0f m.",
    MSG_MERGED_LOADED = "Merged data: |cffffff%d|r records from |cffffff%d|r maps (generated %s).",
    MSG_MERGED_EMPTY = "No merged data loaded. Run the merge tool in the addon folder.",

    ------------------------------------------------------------
    -- Debug
    ------------------------------------------------------------
    MSG_DEBUG_HEADER = "|c66ccff--- AAA debug ---|r",
    MSG_DEBUG_LINE = "%s = %s",
    MSG_RENDER_HEADER = "|c66ccff--- AAA render debug ---|r",
    MSG_EVENT_MISSING = "INTERACTION_ANTIQUITY_DIG_SPOT not found and no antiquity scene. Auto-recording disabled; use the keybind to record manually.",

    ------------------------------------------------------------
    -- Commands
    ------------------------------------------------------------
    CMD_HELP = "|c66ccff/aaa|r commands:",
    CMD_HELP_LIST = "list site counts per map",
    CMD_HELP_COUNT = "show total site count",
    CMD_HELP_DEL = "delete the nearest record on this map",
    CMD_HELP_CLEAR = "clear records on this map",
    CMD_HELP_CLEARALL = "clear all records",
    CMD_HELP_DEBUG = "print detection diagnostics",

    ------------------------------------------------------------
    -- Settings panel
    ------------------------------------------------------------
    SETTINGS_NAME = "Aethluna Antiquities Assistant",
    MAP_PANEL_NAME = "Antiquities Map Markers",
    MSG_SHARE_APPEAL = "|cffcc66This add-on is still growing|r, and how many dig sites it covers depends on how much data players share.\n\nEvery record you upload becomes a signpost for someone else. The more data we gather, the easier it is for everyone to find dig sites.\n\nIf this add-on has helped you, please consider giving a little data back.",
    -- Title of the top-level "Data sync" block (colored by Title() in Options.lua)
    SEC_MERGE = "Data sync",
    -- The "Data sync" submenu under the map module (self-colored like its siblings)
    SEC_MERGE_SUBMENU = "|c8080ffData sync|r",
    -- Master / sub toggles
    OPT_MAP_ENABLED = "Show map markers",
    OPT_MAP_ENABLED_TOOLTIP = "When off, compass and 3D markers are hidden and nothing is consumed.\nYou can bind a key under Keybind below.",
    OPT_COMPASS_ENABLED = "Show compass markers",
    OPT_COMPASS_ENABLED_TOOLTIP = "Icons on the compass bar. Turn this off if you only want 3D markers.",
    OPT_WORLD_ENABLED = "Show 3D markers",
    OPT_WORLD_ENABLED_TOOLTIP = "Beams and floating icons in the 3D world.",

    -- Per-character toggles
    DESC_CHARACTERS = "Unchecked characters do not enable the antiquities map system. New characters are enabled by default.",
    CHAR_NO_LIST = "|c888888No character list available|r",
    CHAR_CURRENT_SUFFIX = "|c888888 (current)|r",

    -- Map keybind
    MAP_SEC_KEYBIND = "|c8080ffKeybind|r",
    MAP_KEYBIND_CURRENT = "Toggle map markers: %s",
    MAP_KEYBIND_UNBOUND = "|c888888not bound|r",
    MAP_KEYBIND_OPEN = "Open keybind settings",
    MAP_BIND_TOGGLE = "Toggle map markers",

    MSG_MAP_TOGGLE_ON = "Map markers enabled.",
    MSG_MAP_TOGGLE_OFF = "Map markers disabled.",

    SEC_WORLD_PINS = "|c8080ff3D markers|r",
    SEC_WORLD_PINS_TOOLTIP = "Beams and floating icons in the 3D world.",
    SEC_COMPASS_PINS = "|c8080ffCompass markers|r",
    SEC_COMPASS_PINS_TOOLTIP = "Icons on the compass bar at the top of the screen.",
    SEC_COMPASS_SCALE = "|c8080ffScaling sizes|r",
    SEC_COMPASS_SCALE_TOOLTIP = "Bigger when close, smaller when far. Set the pixel sizes at both ends here.",
    OPT_COMPASS_FOLLOW_COLOR = "Compass colour follows 3D markers",
    OPT_COMPASS_FOLLOW_COLOR_TOOLTIP = "When checked, compass pins use the 3D marker colour. Uncheck to give them their own colour.",
    OPT_COMPASS_COLOR = "Compass marker colour",
    OPT_COMPASS_COLOR_TOOLTIP = "Only applies when the follow switch above is unchecked.",
    SEC_CHARACTER_TOGGLE = "|c8080ffCharacter switch|r",
    SEC_DISPLAY = "|c8080ffDisplay|r",



    OPT_PIN_SIZE = "Pin size",
    OPT_PIN_ICON = "Pin icon",
    OPT_PIN_ICON_TOOLTIP = "Choose the marker icon: shovel, magnifier, pickaxe or brush.",
    OPT_PIN_COLOR = "Pin color",

    OPT_COMPASS_FOLLOW = "Compass pins use the 3D marker size",
    OPT_COMPASS_FOLLOW_TOOLTIP = "When checked, compass pins use Marker size. Uncheck to give them their own size.",
    OPT_COMPASS_PIN_SIZE = "Compass pin size (px)",
    OPT_COMPASS_PIN_SIZE_TOOLTIP = "Only applies when the follow switch above is unchecked.",
    OPT_COMPASS_SCALE = "Compass pins scale with distance",
    OPT_COMPASS_SCALE_TOOLTIP = "When on, compass pins grow as you approach and shrink as you move away. The range is set by Compass range above. While on, the compass size settings above are ignored in favour of the two sizes below.",
    OPT_COMPASS_SCALE_MIN = "Farthest size (px, smaller when far)",
    OPT_COMPASS_SCALE_MIN_TOOLTIP = "Size at the far edge (compass range).",
    OPT_COMPASS_SCALE_MAX = "Nearest size (px, larger when close)",
    OPT_COMPASS_SCALE_MAX_TOOLTIP = "Size at distance 0 (nearest).",
    OPT_COMPASS_RANGE = "Compass range (m)",
    OPT_WORLD_RANGE = "3D marker range (m)",


    EYE_OPT_RESET_ALL = "Reset Antiquarian's Eye settings",
    EYE_OPT_RESET_ALL_WARNING = "Only resets this module. Data and other modules are not affected.",
    MSG_RESET_DONE = "Settings restored to defaults.",
    OPT_RESET_COMMON = "Reset general settings",
    OPT_RESET_COMMON_WARNING = "Only resets this module. Data and other modules are not affected.",
    MAP_OPT_RESET = "Reset Antiquities Map Markers settings",
    MAP_OPT_RESET_WARNING = "Only resets this module. Data and other modules are not affected.",
    MSG_MERGE_HINT = "|c8080ff[Upload your own records]|r\n\n  1. |cffcc66Log out to character select|r so the game saves your progress\n     |c888888(Skip this step if you have not recorded any new sites this session)|r\n  2. Double-click |cffffffUploadMapData.bat|r in the add-on folder\n  3. Wait for the success message",

    ------------------------------------------------------------
    -- Position source
    ------------------------------------------------------------

    ------------------------------------------------------------
    -- Keybinds
    ------------------------------------------------------------

    ------------------------------------------------------------
    -- AntiquariansEye 模块
    ------------------------------------------------------------
    EYE_PANEL_NAME = "Antiquarian's Eye",
    EYE_SEC_SETTINGS = "|c8080ffFunction|r",
    EYE_SEC_POSITION = "|c8080ffButton position|r",

    EYE_OPT_UPDATE_INTERVAL = "Refresh interval (ms)",
    EYE_OPT_UPDATE_INTERVAL_TOOLTIP = "How often the button updates. Lower = smoother cooldown display, slightly more CPU.",
    EYE_OPT_DRAG = "Allow dragging the button",
    EYE_OPT_DRAG_TOOLTIP = "Hold the right mouse button to drag the button.",
    EYE_OPT_ZONE_MSG = "Announce entering / leaving excavation areas",
    EYE_OPT_CD_MSG = "Announce when the Eye is ready",
    EYE_OPT_RESET_POS = "Reset button position",
    EYE_POSITION_HINT = "Hold the right mouse button to drag the button. /aaa reseteye also resets the position.",

    EYE_ENTER_ZONE = "Entered an excavation area",
    EYE_EXIT_ZONE = "Left the excavation area",
    EYE_ZONE_MAP_OFF = "|cff9955 (map markers are off)|r",
    EYE_ZONE_KEYBIND_UNBOUND = "|cff9955 (Your Antiquarian's Eye has no keybind; binding one is recommended)|r",
    EYE_READY = "Antiquarian's Eye is ready",
    EYE_BUTTON_RESET = "Button position reset",
    EYE_BIND_USE = "Use Antiquarian's Eye",
    CMD_UNKNOWN = "Unknown command: |cffff00%s|r",
    CMD_AMBIGUOUS = "Ambiguous command '|cffff00%s|r', matches: %s",
    EYE_CMD_RESET_HELP = "reset the Eye button position",
    EYE_CMD_USE_HELP = "use the Antiquarian's Eye",
    CMD_HELP_OPTIONS = "show this help",
    SEC_COMMON = "General",
    EYE_SEC_COMMANDS = "|c8080ffCommands|r",
    EYE_COMMANDS_TEXT = "|cffff00/aaa help|r - list every command\n|cffff00/aaa eye|r - use the Antiquarian's Eye\n|cffff00/aaa reseteye|r - reset the Eye button position",
    MAP_SEC_COMMANDS = "|c8080ffCommands|r",
    MAP_COMMANDS_TEXT = "|cffff00/aaa help|r - list every command\n|cffff00/aaa count|r - show total record count\n|cffff00/aaa list|r - list record counts per map\n|cffff00/aaa debug|r - print detection diagnostics\n|cffff00/aaa del [radius]|r - delete the nearest record on this map\n|cffff00/aaa clear|r - clear records on this map\n|cffff00/aaa clearall|r - clear all records",
    BIND_CATEGORY = "|c66ccffAethluna Antiquities Assistant|r",
    EYE_CMD_INFO_HELP = "diagnose the Eye keybind",
    MSG_OWN_CLEARED_AFTER_MERGE = "Data updated: pruned %d duplicate sites, kept %d local-only records.",
    EYE_SEC_KEYBIND = "|c8080ffKeybind|r",
    EYE_KEYBIND_CURRENT = "Use Antiquarian's Eye: %s",
    EYE_KEYBIND_UNBOUND = "|c888888not bound|r",
    EYE_KEYBIND_OPEN = "Open keybind settings",
    OPT_CLEAR_AFTER_MERGE = "Clear old sites after update",
    OPT_CLEAR_AFTER_MERGE_TOOLTIP = "After downloading new data, wipe local dig sites to avoid showing the same spot twice. Disable to keep them, though they may overlap with cloud data.",
    EYE_OPT_USE_NATIVE = "Use the native Antiquarian's Eye",
    EYE_OPT_USE_NATIVE_TOOLTIP = "When enabled, the game's own Antiquarian's Eye is used as-is: the native prompt is not suppressed, the add-on button is hidden, and no polling runs. Disable to let the add-on take over again.",
    -- Guild promotion
    MSG_SYNC_HINT = "|c8080ff[Download the latest data]|r\n\n  Double-click |cffffffSyncMapData.bat|r in the add-on folder to fetch the latest cloud data.\n\nYour local data is only replaced when the cloud copy is newer. Run /reloadui in game afterwards.",

    -- Intentionally empty: the add-on path hint is only shown on non-English
    -- clients, where the localized add-on name differs from the folder name.
    -- The key still exists so the two locale files stay in sync.
    MSG_ADDON_PATH = "|c8080ff[Add-on folder]|r\n\n  Default: Documents\\Elder Scrolls Online\\live\\AddOns\\\n  AethlunaAntiquitiesAssistant",
    -- Antiquities Leads: panel and submenus
    LEADS_PANEL_NAME = "Antiquities Leads",
    LEADS_SEC_EXPIRY = "|c8080ffLead expiry notice|r",
    LEADS_SEC_KEYBIND = "|c8080ffKeybind|r",
    LEADS_SEC_COMMANDS = "|c8080ffCommands|r",

    -- Antiquities Leads: reset
    LEADS_OPT_RESET = "Reset Antiquities Leads settings",
    LEADS_OPT_RESET_WARNING = "Restore all Antiquities Leads settings to their defaults. Other modules are not affected.",

    -- Antiquities Leads: expiry notice
    LEADS_OPT_EXPIRY_ENABLED = "Enable expiry notice",
    LEADS_OPT_EXPIRY_ENABLED_TOOLTIP = "When enabled, changing zones posts a chat notice about leads that are about to expire. Disable to turn the notice off completely.",
    LEADS_OPT_EXPIRY_SCOPE = "Notice scope",
    LEADS_OPT_EXPIRY_SCOPE_TOOLTIP = "Current zone (dynamic): only leads belonging to the zone you are in; follows zone changes automatically.\nAll zones: every lead regardless of where you are.",
    LEADS_OPT_EXPIRY_TIER = "Notice threshold",
    LEADS_OPT_EXPIRY_TIER_TOOLTIP = "Leads with less time remaining than this threshold are reported.",
    LEADS_SCOPE_CURRENT = "Current zone (dynamic)",
    LEADS_SCOPE_ALL = "All zones",

    -- Antiquities Leads: expiry tiers
    LEADS_TIER_1H = "Within 1 hour",
    LEADS_TIER_1D = "Within 1 day",
    LEADS_TIER_3D = "Within 3 days",
    LEADS_TIER_7D = "Within 7 days",
    LEADS_TIER_30D = "Within 30 days",
    LEADS_TIER_90D = "Within 90 days",
    LEADS_TIER_90D_PLUS = "Over 90 days",

    -- Remaining time format (%d is the number placeholder)
    LEADS_TIME_EXPIRED    = "Expired",
    LEADS_TIME_MINS       = "%d min",
    LEADS_TIME_HOURS_MINS = "%d hr %d min",
    LEADS_TIME_DAYS_HOURS_MINS = "%d d %d hr %d min",
    LEADS_TIME_DAYS       = "%d d",

    -- Antiquities Leads: quality
    LEADS_QUALITY_0 = "White",
    LEADS_QUALITY_1 = "Green",
    LEADS_QUALITY_2 = "Blue",
    LEADS_QUALITY_3 = "Purple",
    LEADS_QUALITY_4 = "Gold",
    LEADS_QUALITY_5 = "Orange",

    -- Antiquities Leads: type
    LEADS_TYPE_FURNISHING = "Furnishing",
    LEADS_TYPE_TREASURE = "Treasure",
    LEADS_TYPE_CONTAINER = "Container",
    LEADS_TYPE_MOTIF = "Motif",
    LEADS_TYPE_HAT = "Hat",
    LEADS_TYPE_FACIAL_ACCESSORY = "Major Adornment",
    LEADS_TYPE_HEAD_MARKING = "Head Marking",
    LEADS_TYPE_BODY_MARKING = "Body Marking",
    LEADS_TYPE_EMOTE = "Emote",
    LEADS_TYPE_SET = "Set",

    -- Antiquities Leads: state
    LEADS_STATE_PENDING_DIG = "Ready to dig",
    LEADS_STATE_PENDING_SCRY = "Ready to scry",
    LEADS_STATE_BASIC = "Basic",
    LEADS_STATE_DUG = "Already dug",
    LEADS_STATE_NEVER_DUG = "Never dug",

    -- Antiquities Leads: filter dimensions
    LEADS_DIM_ZONE = "Zone",
    LEADS_DIM_QUALITY = "Quality",
    LEADS_DIM_TYPE = "Type",
    LEADS_DIM_STATE = "State",
    LEADS_DIM_EXPIRY = "Expiry",
    LEADS_FILTER_ALL_ZONES = "All zones",
    LEADS_FILTER_CURRENT_ZONE = "Current zone (dynamic)",
    LEADS_FILTER_ALL_QUALITY = "All qualities",
    LEADS_FILTER_ALL_TYPE = "All types",
    LEADS_SEARCH_HINT = "Search antiquity or set name...",
    LEADS_FILTER_ALL_STATE = "All states",
    LEADS_FILTER_ALL_EXPIRY = "All times",

    -- Antiquities Leads: window
    LEADS_WINDOW_TITLE = "Antiquities Leads",
    LEADS_COL_NAME = "Antiquity",
    LEADS_COL_QUALITY = "Quality",
    LEADS_COL_STATE = "State",
    LEADS_COL_SETTYPE = "Set / Type",
    LEADS_COL_ZONE = "Zone",
    LEADS_ZONE_WESTERN_SKYRIM_CIRCLE = "Western Skyrim - Antiquarian Circle",
    LEADS_ZONE_UNKNOWN = "Unknown zone",
    LEADS_COL_TIME = "Time left",
    LEADS_WARN_NO_SCRYING = "|cff9955Scrying not learned - 'Ready to dig' cannot be shown|r",
    LEADS_STATS = "%d total · showing %d",
    LEADS_EMPTY = "No antiquities match the current filters",
    LEADS_REFRESH = "Refresh",

    -- Antiquities Leads: keybind
    LEADS_KEYBIND_CURRENT_DESC = "Open leads window: ",
    LEADS_KEYBIND_UNBOUND = "Not bound",
    LEADS_KEYBIND_OPEN_SETTINGS = "Open keybind settings",
    LEADS_BTN_OPEN_WINDOW = "Open leads window",
    LEADS_BIND_OPEN = "Open antiquities leads",

    -- Antiquities Leads: commands
    LEADS_CMD_HELP = "Open the antiquities leads window",
    LEADS_CMD_STATE_HELP = "Show state details for one antiquity",
    LEADS_COMMANDS_TEXT = "|cffff00/aaa help|r - List all commands\n|cffff00/aaa lead|r - Open the antiquities leads window",

    -- Antiquities Leads: zone change notice
    LEADS_NOTIFY_CURRENT = "%d lead(s) in this zone are about to expire.\nSoonest: %s (%s), %s left.",
    LEADS_NOTIFY_ALL = "%d lead(s) are about to expire.\nSoonest: %s (%s), %s left.",

    ------------------------------------------------------------
    -- Guild (referenced by the guild table in Core/Config.lua)
    ------------------------------------------------------------
    GUILD_TITLE  = "Guild",
    GUILD_TEXT   = "We are {GUILD_NAME}, one of the largest Chinese-speaking guilds and newcomer friendly across all playstyles.\nWhether you enjoy PVE, PVP, questing, roleplay, housing, fishing, antiquities, card games, screenshots, guild trading, or anything else, you are welcome here.\nWe are friendly, helpful and relaxed - if this sounds like the guild you are looking for, we would love to have you.\nQQ group: {QQ}",
    GUILD_BUTTON = "Open Lost Ark guild page",

    ------------------------------------------------------------
    -- Contact / donate (referenced by the donate table in Core/Config.lua)
    ------------------------------------------------------------
    DONATE_TITLE   = "Contact the author",
    DONATE_TEXT    = "If you have suggestions about this addon, or it helped you and you would like to donate, you can reach the author here.",
    DONATE_BUTTON  = "Contact the author",
    DONATE_SUBJECT = "About Aethluna Antiquities Assistant",

    ------------------------------------------------------------
    -- Settings panel / module titles
    ------------------------------------------------------------
    OPT_PANEL_NAME     = "Aethluna Antiquities Assistant",
    OPT_SEC_MAP        = "Antiquities Map Markers",
    OPT_SEC_EYE        = "Antiquarian's Eye",
    OPT_SEC_LEADS      = "Antiquities Leads",
    OPT_SEC_COMMON     = "General",
    OPT_CONTACT_AUTHOR = "Contact the author",

    ------------------------------------------------------------
    -- Debug diagnostics (debugMode only, kept translatable)
    ------------------------------------------------------------
    DBG_EYE_HEADER      = "--- Antiquarian's Eye keybind diagnostics ---",
    DBG_READY           = "ready",
    DBG_NOT_CREATED     = "|cff5555not created|r",
    DBG_EXISTS          = "present",
    DBG_MISSING         = "|cff5555absent|r",
    DBG_ABSENT          = "|cff5555missing|r",
    DBG_NONE            = "none",
    DBG_EYE_COMPONENT   = "eyeButton component: %s",
    DBG_EYE_COLLECTIBLE = "collectible id: %s",
    DBG_IN_ANTIQUITY    = "in antiquity zone: %s",
    DBG_DRAG_ENABLED    = "drag enabled: %s",
    DBG_SCRYING_API     = "GetAntiquityScryingToolCollectibleId: %s",
    DBG_BLOCKED_API     = "IsCollectibleBlocked: %s",
    DBG_USE_API         = "UseCollectible: %s",
    DBG_GLOBAL_BIND     = "global bind function: %s",
    DBG_LAST_ERROR      = "last failure: %s",
    DBG_NATIVE_HIDDEN   = "AAE: native Antiquarian's Eye prompt suppressed",
    DBG_NATIVE_RESTORED = "AAE: native Antiquarian's Eye prompt restored",

    ------------------------------------------------------------
    -- Command help
    ------------------------------------------------------------
    CMD_RESETEYE_HELP = "Reset the Antiquarian's Eye button position",
    CMD_MARK_HELP     = "Record a dig site manually",

    ------------------------------------------------------------
    -- Map marker diagnostics (reasons shown by /aaa debug)
    ------------------------------------------------------------
    MAP_WHY_NO_MODULE   = "map module not loaded",
    MAP_WHY_DISABLED    = "map markers are off",
    MAP_WHY_CHAR_OFF    = "map markers are off for this character",
    MAP_WHY_NO_SKILL    = "Antiquity skills not learned",
    MAP_WHY_INDOOR      = "not in the outdoor world",
    MAP_WHY_POLLING = "polling",
    MAP_WHY_OK = "all conditions met",
    MAP_WHY_PVP         = "in a PvP area",

    ------------------------------------------------------------
    -- Internal errors / diagnostics
    ------------------------------------------------------------
    ERR_OPT_UNKNOWN_CTRL = "Settings panel: skipped %s unknown control types: %s",
    ERR_OPT_PARTIAL      = "Settings panel: only %d/%d module sections arrived; building with what is available.",

    ------------------------------------------------------------
    -- Antiquities Leads: /aaa leadstate diagnostic output
    ------------------------------------------------------------
    LEADS_ST_USAGE1   = "|cffff00Usage: /aaa leadstate <antiquity name>|r",
    LEADS_ST_USAGE2   = "|c888888Partial match is supported, e.g. /aaa leadstate fossil|r",
    LEADS_ST_NO_DATA  = "|cff6666No antiquities were scanned|r",
    LEADS_ST_NOT_FOUND= "|cff6666No antiquity matches ''%s''|r",
    LEADS_ST_TOO_MANY = "|cffaa00%d matches, please be more specific|r",
    LEADS_ST_LEAD     = "  |c888888Lead:|r      %s",
    LEADS_ST_YES      = "|c2DC50Eyes|r",
    LEADS_ST_NO       = "|cff6666no|r",
    LEADS_ST_PROGRESS = "  |c888888Progress:|r  %d",
    LEADS_ST_DUG      = "  |c888888Dug:|r       %d times",
    LEADS_ST_REPEAT   = "  |c888888Repeatable:|r %s",
    LEADS_ST_REP_YES  = "|c66ccffyes|r",
    LEADS_ST_REP_NO   = "|c888888no|r",
    LEADS_ST_LORE     = "  |c888888Lore:|r      %d / %d",
    LEADS_ST_ZONE     = "  |c888888Zone:|r      %s",
    LEADS_ST_NAME     = "  |c888888Name:|r      %s",
    LEADS_ST_SET      = "  |c888888Set:|r       %s",
    LEADS_ST_NOT_SET  = "(not a set item)",
    LEADS_ST_STATE    = "  |c888888-> State:|r   |c%s%s|r  (priority %d)",
}
