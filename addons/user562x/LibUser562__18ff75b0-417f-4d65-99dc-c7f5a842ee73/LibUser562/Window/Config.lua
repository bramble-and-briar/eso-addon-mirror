local L = LibUser562
if not (L and L.IsSupported()) then return end
L.parts = L.parts or {}
L.parts.window = L.parts.window or {}
local P = L.parts.window

local S = {}
L.window = S

--------------------------------------------------
-- Config
--------------------------------------------------
local SCENE_PREFIX = "LibUser562_"

local TAB_TEMPLATE = "LibUser562_WindowTab"
local ROW_TEMPLATE = "LibUser562_WindowRow"

local SELECT_DIALOG    = "LIBUSER562_SELECT"
local CHECKLIST_DIALOG = "LIBUSER562_CHECKLIST"
local TEXT_DIALOG      = "LIBUSER562_TEXT"
local DEFAULTS_DIALOG  = "LIBUSER562_DEFAULTS"
local CONFIRM_DIALOG   = "LIBUSER562_CONFIRM"

local PANE_CATEGORIES = 1
local PANE_SETTINGS   = 2

local PANE_CENTER         = { 0.02, 0.02, 0.03, 0.70 }
local HEADER_EDGE         = { 1, 0.533, 0, 1 }
local ROW_CENTER          = { 0.08, 0.09, 0.11, 0.55 }
local DEFAULT_OPACITY     = 70

S.paneAlpha = PANE_CENTER[4]
S.rowAlpha  = ROW_CENTER[4]
local ROW_EDGE            = { 0.22, 0.24, 0.28, 0.6 }
local TRACK_CENTER        = { 0.12, 0.13, 0.15, 0.95 }
local TEXT_FOCUSED        = { 1, 1, 1, 1 }
local TEXT_NORMAL         = { 0.82, 0.85, 0.9, 1 }
local INACTIVE_EDGE_ALPHA = 0.7
local DETAILS_EDGE_ALPHA  = 1
local DISABLED_ALPHA      = 0.4

local SLIDER_TRACK_W    = 220
local SLIDER_BIG_STEPS  = 10
local TEXT_MAX_CHARS    = 200
local ROW_GAP             = 4
local REFRESH_THROTTLE_MS = 100
local REFRESH_UPDATE_NAME = "LibUser562_WindowRefresh"

local FRAME_WIDTH          = 1792
local FRAME_TOP            = 34
local FRAME_SIDE_MARGIN    = 32
local FRAME_FOOTER_GAP     = 25
local PANE_TOP             = 124
local PANE_MIN_HEIGHT      = 560
local LIST_INSET           = 80

local WIN_PANE_TOP     = 134
local WIN_FOOTER_GAP   = 8
local WIN_MIN_HEIGHT   = 520
local PANE_WIDTH       = 885
local LIST_PAD         = 12
local LIST_WIDTH       = 843
local PATH_GAP         = 12
local DETAILS_PAD      = 30
local VALUE_RIGHT      = 44
local VALUE_PAD        = 22
local NAME_MIN_WIDTH   = 220

local TAB_WIDTH   = 68
local TAB_HEIGHT  = 64
local TAB_GAP     = 6
local TAB_BUTTON  = 64
local TAB_SIDE    = 50

local CHECKED_ICON   = "EsoUI/Art/Buttons/Gamepad/gp_checkBox_downOver.dds"
local UNCHECKED_ICON = "EsoUI/Art/Buttons/Gamepad/gp_checkBox_upOver.dds"
local CURRENT_ICON   = "EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_equipped.dds"
local PATH_ICON      = "EsoUI/Art/Buttons/Gamepad/gp_menu_rightArrow.dds"
local TAB_FALLBACK_ICON = "EsoUI/Art/Addons/Gamepad/gp_mod_listing_category_misc.dds"

local SUPPORTED = {
    toggle = true, slider = true, dropdown = true, selector = true, checklist = true,
    colorpicker = true, iconpicker = true, editbox = true, button = true, submenu = true,
    stylecolor = true, header = true,
}

local HORIZONTAL = { toggle = true, slider = true, selector = true, iconpicker = true, stylecolor = true }

local DETAILS_WIDTH      = 825
local DETAILS_ICON_SIZE  = 128
local SAMPLE_ICON_MIN    = 24
local SWATCH_ROW_OFFSET  = -34

local VALUE_ON    = { 0.498, 0.82, 0.42, 1 }
local VALUE_OFF   = { 0.6, 0.63, 0.68, 1 }
local SELECT_BASE = { 0.12, 0.125, 0.15 }
local LINE_COLOR  = { 1, 1, 1, 0.12 }
local BOX_COLOR   = { 1, 1, 1, 0.08 }
local PATH_COLOR  = { 0.75, 0.78, 0.84, 1 }

local function AllianceColor(alliance)
    local c = GetAllianceColor(alliance)
    return { c.r, c.g, c.b }
end

local COLOR_DC = AllianceColor(ALLIANCE_DAGGERFALL_COVENANT)
local COLOR_AD = AllianceColor(ALLIANCE_ALDMERI_DOMINION)
local COLOR_EP = AllianceColor(ALLIANCE_EBONHEART_PACT)

local ACCENT = { 1, 1, 1 }

local DEFAULT_TEXT_SIZE = 27
local TEXT_SIZE_MIN     = 18
local TEXT_SIZE_MAX     = 44
local TEXT_SCALE        = 1.2
local ROW_TEXT_MAX      = 50
local DETAILS_NAME_SIZE = 34
local DETAILS_BODY_SIZE = 25

local DEFAULT_FONT_FACE = "$(GAMEPAD_MEDIUM_FONT)"

S.fontSize = DEFAULT_TEXT_SIZE
S.fontFace = DEFAULT_FONT_FACE
S.fonts    = {}

local function GamepadFont(size, face)
    return (face or DEFAULT_FONT_FACE) .. "|" .. tostring(size) .. "|soft-shadow-thick"
end

local function RefreshAccent()
    local custom = S.menu and S.menu.accentColor
    if type(custom) == "function" then
        local r, g, b = custom()
        if r and g and b then
            ACCENT[1], ACCENT[2], ACCENT[3] = r, g, b
            return
        end
    end
    local c = GetAllianceColor(GetUnitAlliance("player"))
    ACCENT[1], ACCENT[2], ACCENT[3] = c.r, c.g, c.b
end

--------------------------------------------------
-- State
--------------------------------------------------
S.panel         = nil
S.menu          = nil
S.categories    = {}
S.stack         = {}
S.pane          = PANE_SETTINGS
S.categoryIndex = 1
S.raised        = {}
S.waitRelease   = false
S.keybindsAdded = false
S.inputActive   = false
S.registered    = false
S.valueVersion  = 1
S.pageEntries   = {}
S.rootPages     = {}
S.categoryEntries = {}
S.lastRefreshMs = 0
S.refreshPending = false
S.detailsOption = nil
S.keybindState  = {}

--------------------------------------------------
-- Shared
--------------------------------------------------
P.S = S
P.SCENE_PREFIX = SCENE_PREFIX
P.TAB_TEMPLATE = TAB_TEMPLATE
P.ROW_TEMPLATE = ROW_TEMPLATE
P.SELECT_DIALOG = SELECT_DIALOG
P.CHECKLIST_DIALOG = CHECKLIST_DIALOG
P.TEXT_DIALOG = TEXT_DIALOG
P.DEFAULTS_DIALOG = DEFAULTS_DIALOG
P.CONFIRM_DIALOG = CONFIRM_DIALOG
P.PANE_CATEGORIES = PANE_CATEGORIES
P.PANE_SETTINGS = PANE_SETTINGS
P.PANE_CENTER = PANE_CENTER
P.HEADER_EDGE = HEADER_EDGE
P.ROW_CENTER = ROW_CENTER
P.DEFAULT_OPACITY = DEFAULT_OPACITY
P.ROW_EDGE = ROW_EDGE
P.TRACK_CENTER = TRACK_CENTER
P.TEXT_FOCUSED = TEXT_FOCUSED
P.TEXT_NORMAL = TEXT_NORMAL
P.INACTIVE_EDGE_ALPHA = INACTIVE_EDGE_ALPHA
P.DETAILS_EDGE_ALPHA = DETAILS_EDGE_ALPHA
P.DISABLED_ALPHA = DISABLED_ALPHA
P.SLIDER_TRACK_W = SLIDER_TRACK_W
P.SLIDER_BIG_STEPS = SLIDER_BIG_STEPS
P.TEXT_MAX_CHARS = TEXT_MAX_CHARS
P.ROW_GAP = ROW_GAP
P.REFRESH_THROTTLE_MS = REFRESH_THROTTLE_MS
P.REFRESH_UPDATE_NAME = REFRESH_UPDATE_NAME
P.FRAME_WIDTH = FRAME_WIDTH
P.FRAME_TOP = FRAME_TOP
P.FRAME_SIDE_MARGIN = FRAME_SIDE_MARGIN
P.FRAME_FOOTER_GAP = FRAME_FOOTER_GAP
P.PANE_TOP = PANE_TOP
P.PANE_MIN_HEIGHT = PANE_MIN_HEIGHT
P.LIST_INSET = LIST_INSET
P.CHECKED_ICON = CHECKED_ICON
P.UNCHECKED_ICON = UNCHECKED_ICON
P.CURRENT_ICON = CURRENT_ICON
P.SUPPORTED = SUPPORTED
P.HORIZONTAL = HORIZONTAL
P.DETAILS_WIDTH = DETAILS_WIDTH
P.DETAILS_ICON_SIZE = DETAILS_ICON_SIZE
P.SAMPLE_ICON_MIN = SAMPLE_ICON_MIN
P.SWATCH_ROW_OFFSET = SWATCH_ROW_OFFSET
P.COLOR_DC = COLOR_DC
P.COLOR_AD = COLOR_AD
P.COLOR_EP = COLOR_EP
P.ACCENT = ACCENT
P.DEFAULT_TEXT_SIZE = DEFAULT_TEXT_SIZE
P.TEXT_SIZE_MIN = TEXT_SIZE_MIN
P.TEXT_SIZE_MAX = TEXT_SIZE_MAX
P.DETAILS_NAME_SIZE = DETAILS_NAME_SIZE
P.DETAILS_BODY_SIZE = DETAILS_BODY_SIZE
P.DEFAULT_FONT_FACE = DEFAULT_FONT_FACE
P.GamepadFont = GamepadFont
P.WIN_PANE_TOP = WIN_PANE_TOP
P.WIN_FOOTER_GAP = WIN_FOOTER_GAP
P.WIN_MIN_HEIGHT = WIN_MIN_HEIGHT
P.PANE_WIDTH = PANE_WIDTH
P.LIST_PAD = LIST_PAD
P.LIST_WIDTH = LIST_WIDTH
P.PATH_GAP = PATH_GAP
P.DETAILS_PAD = DETAILS_PAD
P.VALUE_RIGHT = VALUE_RIGHT
P.VALUE_PAD = VALUE_PAD
P.NAME_MIN_WIDTH = NAME_MIN_WIDTH
P.TAB_WIDTH = TAB_WIDTH
P.TAB_HEIGHT = TAB_HEIGHT
P.TAB_GAP = TAB_GAP
P.TAB_BUTTON = TAB_BUTTON
P.TAB_SIDE = TAB_SIDE
P.PATH_ICON = PATH_ICON
P.TAB_FALLBACK_ICON = TAB_FALLBACK_ICON
P.VALUE_ON = VALUE_ON
P.VALUE_OFF = VALUE_OFF
P.SELECT_BASE = SELECT_BASE
P.LINE_COLOR = LINE_COLOR
P.BOX_COLOR = BOX_COLOR
P.PATH_COLOR = PATH_COLOR
P.TEXT_SCALE = TEXT_SCALE
P.ROW_TEXT_MAX = ROW_TEXT_MAX
P.RefreshAccent = RefreshAccent
