local ME = AllinOne
local AB = {}
ME.ActionBar = AB
AB.share = {}
local Shared = AB.share

--------------------------------------------------
-- Config
--------------------------------------------------
Shared.FIRST_SLOT    = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1
Shared.SLOT_COUNT    = 5
Shared.ULT_SLOT      = ACTION_BAR_ULTIMATE_SLOT_INDEX + 1
Shared.QUICKSLOT_BAR = HOTBAR_CATEGORY_QUICKSLOT_WHEEL
Shared.UPDATE_MS     = 100
Shared.GLOBAL_CD_MS  = 1500
Shared.POTION_CD_MS  = 5000
Shared.KEY_SCALE     = 100
Shared.MIDDLE_SPACE  = 0.1
Shared.NUMBER_DROP   = 0.12
Shared.PULSE_LOW     = 0.45
Shared.GLOW_INNER    = 1.18
Shared.GLOW_OUTER    = 1.36
Shared.GLOW_INNER_A  = 0.65
Shared.GLOW_OUTER_A  = 0.3
Shared.MOVE_SPEED    = 500
Shared.SCALE_SPEED   = 15
Shared.SIZE_MIN      = 30
Shared.SIZE_MAX      = 80
Shared.HIDE_REASON   = "AllinOne_ActionBar"

Shared.RESOURCE_OFFSET_GAMEPAD  = -105
Shared.RESOURCE_OFFSET_KEYBOARD = -74
Shared.RESOURCE_SIDE_OFFSET     = 237
Shared.STACK_LIFT               = 24

Shared.STACK_GAP    = 12
Shared.STACK_DELAY  = 50
Shared.PROMPT_GUESS = 50
Shared.KEYBOARD_BAR_INSET = 20

Shared.FLOOR_CONTROLS = {
    "ZO_PlayerAttributeHealth",
    "ZO_PlayerAttributeMagicka",
    "ZO_PlayerAttributeStamina",
}
Shared.BUFF_ROWS = {
    "ZO_BuffDebuffTopLevelSelfContainerContainer1",
    "ZO_BuffDebuffTopLevelSelfContainerContainer2",
}
Shared.BUFF_CONTAINER      = "ZO_BuffDebuffTopLevelSelfContainer"
Shared.BUFF_GAP            = 6
Shared.BUFF_SPACE_GAMEPAD  = 80
Shared.BUFF_SPACE_KEYBOARD = 66
Shared.PROMPT_BASE  = "ZO_PlayerToPlayerAreaPromptContainer"
Shared.PROMPT_PARTS = {
    "ZO_PlayerToPlayerAreaPromptContainerActionArea",
    "ZO_PlayerToPlayerAreaPromptContainerActionAreaActionKeybindButton",
    "ZO_PlayerToPlayerAreaPromptContainerActionAreaPromptKeybindButton1",
    "ZO_PlayerToPlayerAreaPromptContainerActionAreaPromptKeybindButton2",
    "ZO_PlayerToPlayerAreaPromptContainerActionAreaAdditionalInfo",
    "ZO_PlayerToPlayerAreaPromptContainerActionAreaPendingResurrectInfo",
}
Shared.STACK_PLACED = {
    "ZO_SynergyTopLevelContainer",
    "ZO_ObjectiveCaptureMeter",
    "ZO_ActiveCombatTipsTip",
    "ZO_InstanceKickWarning_AliveContainer",
    "ZO_RamTopLevel",
}

Shared.DELVE_BUFF_ID  = 66282
Shared.ATTACK_ICON    = "EsoUI/Art/AvA/AvA_tooltipIcon_keep.dds"
Shared.ATTACK_RANK    = 3
Shared.FOOD_DIM      = 0.45
Shared.FOOD_SHOW_MIN = 59
Shared.FOOD_FALLBACK = 61259
Shared.FOOD_IDS = {
    [17407] = true, [17577] = true, [17581] = true, [17608] = true, [17614] = true,
    [61218] = true, [61255] = true, [61257] = true, [61259] = true, [61260] = true,
    [61261] = true, [61294] = true, [61322] = true, [61325] = true, [61328] = true,
    [61335] = true, [61340] = true, [61345] = true, [61350] = true, [66125] = true,
    [66128] = true, [66130] = true, [66132] = true, [66137] = true, [66141] = true,
    [66551] = true, [66568] = true, [66576] = true, [66586] = true, [66590] = true,
    [66594] = true, [68411] = true, [68416] = true, [72816] = true, [72819] = true,
    [72822] = true, [72824] = true, [72956] = true, [72959] = true, [72961] = true,
    [72965] = true, [72968] = true, [72971] = true, [84678] = true, [84681] = true,
    [84700] = true, [84704] = true, [84709] = true, [84720] = true, [84725] = true,
    [84731] = true, [84732] = true, [84733] = true, [84735] = true, [84736] = true,
    [85484] = true, [85497] = true, [86559] = true, [86560] = true, [86673] = true,
    [86674] = true, [86677] = true, [86678] = true, [86746] = true, [86747] = true,
    [86749] = true, [86787] = true, [86789] = true, [86791] = true, [89955] = true,
    [89957] = true, [89971] = true, [92433] = true, [92435] = true, [92437] = true,
    [92474] = true, [92476] = true, [92477] = true, [100488] = true, [100498] = true,
    [100502] = true, [107748] = true, [107789] = true, [127531] = true, [127537] = true,
    [127572] = true, [127578] = true, [127596] = true, [127619] = true, [127736] = true,
    [148633] = true, [267468] = true,
}

Shared.TEX_RING  = "AllinOne/Textures/ActionBar/ring.dds"
Shared.TEX_RING_EDGE = "AllinOne/Textures/ActionBar/ringedge.dds"
Shared.TEX_FRAME = "AllinOne/Textures/ActionBar/frame.dds"
Shared.TEX_DISC  = "AllinOne/Textures/ActionBar/disc.dds"
Shared.TEX_DISC_RAINBOW = "AllinOne/Textures/ActionBar/discrainbow.dds"
Shared.TEX_RING_RAINBOW = "AllinOne/Textures/ActionBar/ringrainbow.dds"
Shared.GOLD_R, Shared.GOLD_G, Shared.GOLD_B = 1, 0.82, 0.2
Shared.TEX_ARROW = "AllinOne/Textures/ActionBar/arrow.dds"
Shared.TEX_ARROW_EDGE = "AllinOne/Textures/ActionBar/arrowedge.dds"
Shared.FONT      = "EsoUI/Common/Fonts/FTN87.otf"

Shared.SUBMENU_ICON = "EsoUI/Art/Addons/Gamepad/gp_mod_listing_category_abilityBar.dds"


Shared.PREVIEW_FRONT  = { 16, 0, 12, 0, 6 }
Shared.PREVIEW_BACK   = { 10, 4, 0, 14, 0 }
Shared.PREVIEW_STACKS = { 0, 5, 3, 0, 0 }
Shared.STACK_COLOR    = { 0.18, 0.86, 0.13 }

AB.charDefaults = {
    actionBarUseCharacter = false,
}

AB.defaults = {
    actionBarEnabled    = false,
    actionBarShow       = "Always",
    actionBarStatic     = true,
    actionBarResources  = "Row",
    actionBarBuffs      = "Above",
    actionBarShowFood     = true,
    actionBarShowDelve    = false,
    actionBarShowAttack   = false,
    actionBarReadyUltimate = true,
    actionBarReadyPotion   = false,
    actionBarReadyPulsate = true,
    actionBarReadyGlow    = false,
    actionBarReadyTint    = false,
    actionBarGlowStyle  = "Gold",
    actionBarGlowColor  = { r = 1, g = 0.82, b = 0.2, a = 1 },
    actionBarReadyStyle = "Gold",
    actionBarReadyColor = { r = 1, g = 0.82, b = 0.2, a = 1 },
    actionBarPulseSpeed = 5,
    actionBarRingStyle  = "Alliance",
    actionBarRingColor  = { r = 1, g = 1, b = 1, a = 1 },
    actionBarNumberStyle = "White",
    actionBarNumColor   = { r = 1, g = 1, b = 1, a = 1 },
    actionBarSize       = 50,
    actionBarStretch    = 100,
    actionBarButtons    = true,
    actionBarButtonsAt  = "Bottom",
    actionBarUltNumber  = "Points",
    actionBarPosX       = 960,
    actionBarPosY       = 1050,
}

AB.showChoices = {
    { name = "Always",    value = "Always" },
    { name = "In Combat", value = "Combat" },
}

AB.buttonChoices = {
    { name = "Bottom", value = "Bottom" },
    { name = "Middle", value = "Middle" },
}

AB.resourceChoices = {
    { name = "Same Row",      value = "Row"   },
    { name = "Health on Top", value = "Split" },
    { name = "Pyramid",       value = "Stacked" },
}

AB.readyChoices = {
    { name = "Pulse",        value = "Pulsate" },
    { name = "Glow",         value = "Glow"    },
    { name = "Color Change", value = "Color"   },
}

AB.potionRingChoices = {
    { name = "Food",              value = "Food"   },
    { name = "Delve Buff",        value = "Delve"  },
    { name = "Continuous Attack", value = "Attack" },
}

Shared.POTION_RING_KEYS = {
    Food   = "actionBarShowFood",
    Delve  = "actionBarShowDelve",
    Attack = "actionBarShowAttack",
}

AB.readyOnChoices = {
    { name = "Ult", value = "Ultimate" },
    { name = "Potion",   value = "Potion"   },
}

Shared.READY_ON_KEYS = {
    Ultimate = "actionBarReadyUltimate",
    Potion   = "actionBarReadyPotion",
}

Shared.READY_KEYS = {
    Pulsate = "actionBarReadyPulsate",
    Glow    = "actionBarReadyGlow",
    Color   = "actionBarReadyTint",
}

AB.buffChoices = {
    { name = "Above Action Bar", value = "Above" },
    { name = "Below Action Bar", value = "Below" },
}

AB.ultChoices = {
    { name = "Points",  value = "Points"  },
    { name = "Percent", value = "Percent" },
}

AB.preview = false

Shared.front      = {}
Shared.back       = {}
Shared.inCombat   = false
Shared.isDead     = false
Shared.ticking    = false
Shared.previewStart = 0

Shared.pulses    = {}
Shared.ringR, Shared.ringG, Shared.ringB    = 0.72, 0.56, 0.09
Shared.numR, Shared.numG, Shared.numB       = 1, 1, 1
Shared.readyR, Shared.readyG, Shared.readyB = 1, 0.82, 0.2
Shared.glowR, Shared.glowG, Shared.glowB    = 1, 0.82, 0.2
Shared.readyRainbow = false
Shared.glowRainbow  = false
Shared.activeBar = HOTBAR_CATEGORY_PRIMARY
Shared.backBar   = HOTBAR_CATEGORY_BACKUP
