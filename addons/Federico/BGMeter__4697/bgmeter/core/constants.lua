
BGMeter = BGMeter or {}
local BGMeter = BGMeter

local K = {}

K.ADDON_NAME = "bgmeter"
K.TITLE      = "BGmeter"
K.LOGO       = "bgmeter/assets/launcher.dds"
K.VERSION    = "1.1.0"
K.SAVED_VARS = "BGMeterSavedVars"
K.SLASH      = "/bgmeter"

K.DEBUG = false
K.MODE  = ""

function K.dev_tools()
    return K.DEBUG == true and K.MODE == "DEBUG"
end

K.COLOR = {
    bg          = { 0.04, 0.04, 0.05, 0.92 },
    panel       = { 0.08, 0.08, 0.10, 0.95 },
    text        = { 0.90, 0.90, 0.92, 1.0 },
    text_dim    = { 0.55, 0.55, 0.60, 1.0 },
    accent      = { 0.89, 0.26, 0.20, 1.0 },
    heal        = { 0.30, 0.78, 0.45, 1.0 },
    gold        = { 0.95, 0.80, 0.35, 1.0 },
    veterancy   = { 0.55, 0.50, 0.95, 1.0 },
    you         = { 1.00, 0.84, 0.36, 1.0 },
    face_with   = { 0.45, 0.80, 0.55, 1.0 },
    face_vs     = { 0.90, 0.40, 0.38, 1.0 },
    face_mixed  = { 0.62, 0.62, 0.68, 1.0 },
    medal       = { 0.95, 0.80, 0.35, 1.0 },
    team = {
        fire   = { 0.92, 0.48, 0.22, 1.0 },
        pit    = { 0.45, 0.82, 0.35, 1.0 },
        storm  = { 0.62, 0.46, 0.92, 1.0 },
    },
    class = {
        [1]   = { 0.86, 0.42, 0.16 },
        [2]   = { 0.31, 0.56, 0.92 },
        [3]   = { 0.80, 0.19, 0.25 },
        [4]   = { 0.20, 0.76, 0.70 },
        [5]   = { 0.60, 0.42, 0.86 },
        [6]   = { 0.95, 0.82, 0.30 },
        [117] = { 0.38, 0.66, 0.32 },
    },
    class_unknown = { 0.55, 0.55, 0.58 },
}

K.PRESENCE = {
    half_life_s = 45,
    half_life_large_s = 90,
    large_bands = 11,
    variables   = { "damage", "kills", "assists", "healing", "taken", "objective" },
    exponent    = 2,
    contrast    = 2,
    objective   = {
        flag = { { "caps", "carried" }, { "carrierKills" }, { "carrierDmg" }, { "carrierHeal" } },
        area = { { "defPts", "caps" }, { "capKillAtt" }, { "capKillDef" }, { "defHeal" } },
    },
    objective_rule = 2,
    columns     = { 324, 243, 162, 122, 97, 81 },
    budget      = 4096,
    line_budget = 500,
    tone_step   = 0.30,
}

K.SORT_ICON = {
    art       = "bgmeter/assets/sort/",
    glow      = { 0.345, 0.784, 0.329 },
    glow_over = 0.85,
    glow_down = 1.0,
    rest      = 0.76,
    lit       = 1.0,
    pressed   = 0.67,
    sink      = 1,
    fade_in_ms  = 110,
    fade_out_ms = 180,
}

K.SWITCH = {
    w        = 50,
    h        = 22,
    gap      = 6,
    rim      = 0.17,
    knob     = 0.9075,
    disc     = 0.80,
    light    = { 0.345, 0.784, 0.329 },
    off      = 0.72,
    shade    = 0.45,
    knob_off = 0.80,
    ms       = 140,
}

K.TEAM_ART = {
    fire  = "orange",
    pit   = "green",
    storm = "purple",
}

K.LAYOUT = {
    window_w   = 760,
    window_h   = 930,
    min_w      = 700,
    min_h      = 920,
    max_w      = 1240,
    max_h      = 980,
    row_h      = 28,
    margin     = 16,
    header_h   = 68,
    footer_h   = 32,
    gap        = 16,
    haul_w     = 220,
    resize_h   = 8,
    chart_h    = 96,
    pad        = 16,
    dyn_min_cap = 940,
    lane_h     = 12,
    lane_gap   = 8,
    ribbon_top = 20,
    pin_size   = 32,
    occ_h      = 48,
    race_h     = 48,
    kills_h    = 44,
    balance_h  = 50,
    map_h      = 640,
    map_w      = 840,
    map_min    = 280,
}

K.ALPHA = {
    map_art      = 0.24,
    score_art    = 0.22,
    footer_band  = 0.60,
    chart_bg     = 0.04,
    chart_edge   = 0.14,
    chart_grid   = 0.07,
    race_halo    = 0.18,
    race_fill    = 0.12,
    lead_top     = 0.42,
    lead_floor   = 0.06,
    banner_glow  = 0.45,
    bar_fill     = 0.20,
    team_strip   = 0.85,
    team_box     = 0.10,
    team_box_edge = 0.34,
    row_hover    = 0.16,
    row_selected = 0.13,
    row_mvp      = 0.16,
    row_you      = 0.07,
    ribbon_fill    = 0.50,
    presence_fill  = 0.68,
    presence_rule  = 0.22,
    ribbon_neutral = 0.14,
}

K.ANIM = {
    window_fade_ms = 220,
    bar_ms         = 450,
    count_ms       = 520,
    pop_ms         = 460,
}

BGMeter.Constants = K
