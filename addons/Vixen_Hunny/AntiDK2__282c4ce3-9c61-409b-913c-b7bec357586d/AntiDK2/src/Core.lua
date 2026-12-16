--[[---------------------------------------------------------------------------
    AntiDK2 - Core
    Namespace, metadata, ability ids, themes, fonts, saved-variable defaults
    and small shared helpers. Loaded first; every other file starts with
    `local ADK = AntiDK2`.

    Data sources (v2):
      * LibFights  - the combat feed (incoming hits, deaths, fight lifecycle)
                     and its models (incoming DR, predicted incoming hits)
      * LibESQL    - ability names / icons / durations (primary-key lookups only)
                     (every rank and morph found by name) and the saved
                     encounter history table `antidk_encounters`
-----------------------------------------------------------------------------]]

AntiDK2 = AntiDK2 or {}
local ADK = AntiDK2

ADK.name             = "AntiDK2"
ADK.displayName      = "Anti DK 2.0"
ADK.author           = "Vixen Hunny"
ADK.version          = "2.0"              -- keep in sync with ## Version in AntiDK2.addon
ADK.slashCommand     = "/antidk"
ADK.savedVarsName    = "AntiDK2_SavedVars"
ADK.savedVarsVersion = 1                  -- unchanged so v1.5 positions carry over

-- ── Ability ids ──────────────────────────────────────────────────────────────
ADK.IDS = {
    CORROSIVE_ARMOR   = 17879,    -- Corrosive Armor DoT tick on you
    WING_BUFFET       = 21007,    -- stagger effect on you
    MOLTEN_WHIP       = 122658,   -- Seething Fury stack on the enemy DK
    MOLTEN_ATTACK     = 20805,    -- Molten Whip hit
    POWER_LASH_EFFECT = 34117,    -- Flame Lash empowerment on the enemy DK
    POWER_LASH        = 20824,    -- Power Lash hit
    SHATTERING_ROCKS  = 32678,
    FOSSILIZE         = 32685,
    SHIFTING_STANDARD = 32958,
}

-- Ids that always identify the source as a Dragonknight, in any zone.
ADK.CORE_DK_IDS = {}
for _, id in pairs(ADK.IDS) do ADK.CORE_DK_IDS[id] = true end

-- Dragonknight skill names (base skills, morphs and named sub-hits). Any id
-- whose name matches is treated as a DK skill (learned per id as it hits you), so the
-- radar recognises ranks and variants the hard-coded ids above miss.
ADK.DK_SKILL_NAMES = {
    -- Ardent Flame
    "Lava Whip", "Molten Whip", "Flame Lash", "Power Lash", "Searing Strike",
    "Venomous Claw", "Burning Embers", "Fiery Breath", "Noxious Breath",
    "Engulfing Flames", "Fiery Grip", "Empowering Chains", "Unrelenting Grip",
    "Flames of Oblivion", "Dragonknight Standard", "Shifting Standard",
    "Standard of Might",
    -- Draconic Power
    "Volatile Armor", "Dark Talons", "Burning Talons", "Choking Talons",
    "Deep Breath", "Draw Essence", "Dragon Leap", "Take Flight", "Ferocious Leap",
    -- Earthen Heart
    "Stonefist", "Obsidian Shard", "Stone Giant", "Petrify", "Fossilize",
    "Shattering Rocks", "Ash Cloud", "Cinder Storm", "Eruption", "Corrosive Armor",
}

-- ── Colours ──────────────────────────────────────────────────────────────────
-- { r, g, b, a, hex = "RRGGBB" }; positional so ADK.RGB() can unpack it.
local function Color(hex, alpha)
    return {
        tonumber(hex:sub(1, 2), 16) / 255,
        tonumber(hex:sub(3, 4), 16) / 255,
        tonumber(hex:sub(5, 6), 16) / 255,
        alpha or 1,
        hex = hex,
    }
end
ADK.Color = Color

-- Neutral, low-contrast greys plus a few saturated status colours. Status
-- colours are the same in every theme so warnings always read the same.
ADK.COLORS = {
    WHITE     = Color("FFFFFF"),
    TEXT      = Color("ECEEF2"),
    MUTED     = Color("8A8F9C"),
    FAINT     = Color("4E5360"),
    SURFACE   = Color("0D0F14"),
    TRACK     = Color("FFFFFF", 0.08),
    RULE      = Color("FFFFFF", 0.06),
    CORROSIVE = Color("9BE15D"),
    DANGER    = Color("FF5A5F"),
    WARN      = Color("FFB547"),
    ROLL      = Color("FFD84D"),
    GOOD      = Color("4ADE9A"),
}

-- A theme is one accent (a1) and a quieter companion (a2). Nothing else.
ADK.THEMES = {
    Pride = { name = "Pride", a1 = Color("5BCEFA"), a2 = Color("F5A9B8") },
    Rose  = { name = "Rose",  a1 = Color("F5A9B8"), a2 = Color("5BCEFA") },
    Ember = { name = "Ember", a1 = Color("FF8A3D"), a2 = Color("FFB547") },
    Mint  = { name = "Mint",  a1 = Color("4ADE9A"), a2 = Color("5BCEFA") },
    Mono  = { name = "Mono",  a1 = Color("ECEEF2"), a2 = Color("8A8F9C") },
}
ADK.THEME_NAMES = { "Pride", "Rose", "Ember", "Mint", "Mono" }

function ADK.Theme()
    if ADK.layout == "Classic" then return ADK.THEMES.Pride end   -- v1.5 had one palette
    return ADK.THEMES[ADK.Get("theme")] or ADK.THEMES.Pride
end

function ADK.Colorize(color, text)
    return "|c" .. color.hex .. tostring(text) .. "|r"
end

function ADK.RGB(color, alphaOverride)
    return color[1], color[2], color[3], alphaOverride or color[4]
end

-- ── Fonts ────────────────────────────────────────────────────────────────────
-- Numbers use the gamepad Futura faces (clean geometric numerals); text uses
-- the standard UI faces. Thin shadow only - enough to read over the world.
local FACES = {
    display = "$(GAMEPAD_MEDIUM_FONT)",
    light   = "$(GAMEPAD_LIGHT_FONT)",
    bold    = "$(BOLD_FONT)",
    medium  = "$(MEDIUM_FONT)",
}

--- Without a backdrop, text sits straight on the game world, so it gets the
--- thick shadow; with a backdrop the thin one is enough.
function ADK.Font(size, face, style)
    style = style or (((tonumber(ADK.Get("glassOpacity")) or 0) > 0) and "soft-shadow-thin" or "soft-shadow-thick")
    return string.format("%s|%d|%s", FACES[face or "medium"] or FACES.medium, math.floor(size + 0.5), style)
end

ADK.FONT_PRESETS        = { "Small", "Medium", "Large", "XLarge" }
ADK.DEFAULT_FONT_PRESET = "Medium"
ADK.FONT_SIZES = {
    corrosive = { Small = 24, Medium = 30, Large = 36, XLarge = 44 },
    avoid     = { Small = 18, Medium = 22, Large = 27, XLarge = 33 },
}

function ADK.PresetSize(group, preset)
    local sizes = ADK.FONT_SIZES[group] or ADK.FONT_SIZES.corrosive
    return sizes[preset] or sizes[ADK.DEFAULT_FONT_PRESET]
end

-- ── Movable windows ──────────────────────────────────────────────────────────
ADK.WINDOWS = {
    main      = { control = "AntiDK2MainPanel",      anchor = TOPLEFT, x = "mainPanelX",      y = "mainPanelY",      scale = "mainPanelScale", show = "showRadar" },
    corrosive = { control = "AntiDK2CorrosivePanel", anchor = CENTER,  x = "corrosivePopupX", y = "corrosivePopupY", scale = "corrosiveScale", font = "corrosiveFontPreset", fontGroup = "corrosive", show = "showCorrosive" },
    avoid     = { control = "AntiDK2StunPanel",      anchor = CENTER,  x = "avoidPopupX",     y = "avoidPopupY",     scale = "avoidScale",     font = "avoidFontPreset",     fontGroup = "avoid", show = "showAlerts" },
    recap     = { control = "AntiDK2RecapPanel",     anchor = CENTER,  x = "recapX",          y = "recapY",          scale = "recapScale", show = "trackDeathRecap" },
}

-- ── Saved-variable defaults ──────────────────────────────────────────────────
ADK.defaults = {
    -- trackers (v1.5 keys kept)
    trackCorrosive        = true,
    trackWings            = true,
    trackMoltenWhip       = true,
    trackPowerLash        = true,
    trackShatteringRocks  = true,
    trackFossilize        = true,
    trackShiftingStandard = true,
    trackPetrify          = true,
    trackDeathRecap       = true,   -- also the death recap's show / hide switch

    -- frames the player wants to see; hidden ones never show, not even in previews
    hideAllFrames         = false,
    showRadar             = true,
    showCorrosive         = true,
    showAlerts            = true,

    -- data
    autoStartLibFights    = true,   -- call Start_Logging() if nobody else has
    deepCatalog           = true,   -- treat any ability named after a DK skill as DK (learned per id)
    catalogPvPOnly        = true,   -- name matches only count in Cyrodiil / IC / BGs
    saveHistory           = true,   -- write antidk_encounters rows at fight end
    historyDays           = 30,

    -- timing (seconds)
    corrosiveFadeDelay    = 2.5,
    avoidFadeDelay        = 2.0,
    rollDelayMs           = 700,
    radarTimeout          = 12,

    -- look
    uiLayout              = "Clean",   -- one of ADK.LAYOUTS; read once at load
    theme                 = "Pride",
    glassOpacity          = 0,      -- panel background opacity, percent (0 = transparent)
    playSounds            = true,
    radarAlwaysShow       = false,
    radarMaxRows          = 5,
    unlocked              = false,  -- session only: always locked again after a reload
    hideOutOfCombat       = true,   -- frames only show in combat (and for a moment after an alert)

    -- positions (v1.5 keys kept)
    mainPanelX = 20,   mainPanelY = 400,  mainPanelScale = 1.0,
    corrosivePopupX = 0, corrosivePopupY = -150, corrosiveScale = 1.0, corrosiveFontPreset = ADK.DEFAULT_FONT_PRESET,
    avoidPopupX = 0,   avoidPopupY = -20, avoidScale = 1.0, avoidFontPreset = ADK.DEFAULT_FONT_PRESET,
    recapX = 0,        recapY = 180,      recapScale = 1.0,

    -- cache of LibESQL name lookups, per API version
    catalog = nil,          -- v2.0 leftover, cleared on load
}

-- ── Editable text ────────────────────────────────────────────────────────────
-- Every word the frames show can be renamed in Settings -> Text. An empty
-- box means "use the default".
ADK.TEXTS = {
    { key = "textAvoid",          default = "AVOID",            name = "Alert: avoid word" },
    { key = "textRoll",           default = "ROLL NOW",         name = "Alert: roll word" },
    { key = "textPetrify",        default = "Petrify",          name = "Alert title: Petrify" },
    { key = "textFossilize",      default = "Fossilize",        name = "Alert title: Fossilize" },
    { key = "textRocks",          default = "Shattering Rocks", name = "Alert title: Shattering Rocks" },
    { key = "textStandard",       default = "",                 name = "Alert title: Standard", tooltip = "Empty = the skill's own name." },
    { key = "textCorrosiveTitle", default = "CORROSIVE ARMOR",  name = "Corrosive card: title" },
    { key = "textCorrosiveHit",   default = "IN RANGE",         name = "Corrosive card: status" },
    { key = "textCorrosiveCrit",  default = "CRITICAL",         classic = "CRITICAL HIT", name = "Corrosive card: crit status" },
    { key = "textRadarTitle",     default = "DRAGONKNIGHTS",    classic = "Anti DK 2.0",  name = "Radar: title" },
    { key = "textKilledBy",       default = "KILLED BY",        name = "Death recap: caption" },
}
local textByKey = {}
for _, t in ipairs(ADK.TEXTS) do textByKey[t.key] = t end

-- "Clean" = the v2 cards, "Classic" = the v1.5 floating text (UI/Classic.lua).
-- ADK.layout is the one actually loaded; the saved setting can differ until
-- the next /reloadui.
ADK.LAYOUTS = { "Clean", "Classic" }
ADK.layout  = "Clean"

--- default wording, which differs slightly between the two layouts
function ADK.TextDefault(key)
    local t = textByKey[key]
    if not t then return "" end
    return ADK.layout == "Classic" and t.classic or t.default
end

--- custom text for key, or its default when unset / empty
function ADK.Text(key)
    local v = ADK.savedVars and ADK.savedVars[key]
    if type(v) == "string" and v ~= "" then return v end
    return ADK.TextDefault(key)
end

--- re-apply text to the frames after a change in Settings
function ADK.ApplyText()
    for _, m in pairs(ADK.UI) do
        if type(m) == "table" and type(m.ApplyText) == "function" then pcall(m.ApplyText) end
    end
end

--- Read a setting. Numeric settings are always returned as numbers: LAM
--- slider edit boxes can hand back strings, and comparing one with a number
--- ("string < number") throws. Bad values are repaired in place.
function ADK.Get(key)
    local sv, def = ADK.savedVars, ADK.defaults[key]
    local v = sv and sv[key]
    if v == nil then return def end
    if type(def) == "number" and type(v) ~= "number" then
        local n = tonumber(v)
        if n == nil then n = def end
        sv[key] = n
        return n
    end
    return v
end

function ADK.Set(key, value)
    if type(ADK.defaults[key]) == "number" then value = tonumber(value) or ADK.defaults[key] end
    ADK.savedVars[key] = value
end

-- ── Helpers ──────────────────────────────────────────────────────────────────
local playerName
function ADK.PlayerName()
    if not playerName or playerName == "" then
        playerName = zo_strformat(SI_UNIT_NAME, GetUnitName("player"))
    end
    return playerName
end

function ADK.CleanName(name)
    if not name or name == "" then return "" end
    return zo_strformat(SI_UNIT_NAME, name)
end

function ADK.IsPlayerName(name)
    return name ~= nil and name ~= "" and ADK.CleanName(name) == ADK.PlayerName()
end

function ADK.Now()
    return GetFrameTimeMilliseconds()
end

function ADK.InPvPZone()
    if IsPlayerInAvAWorld and IsPlayerInAvAWorld() then return true end
    if IsActiveWorldBattleground and IsActiveWorldBattleground() then return true end
    if IsInImperialCity and IsInImperialCity() then return true end
    return false
end

--- 1234 -> "1.2k", 1234567 -> "1.23M"
function ADK.Short(n)
    n = n or 0
    if n >= 1e6 then return string.format("%.2fM", n / 1e6) end
    if n >= 1e4 then return string.format("%.1fk", n / 1e3) end
    if n >= 1e3 then return string.format("%.2fk", n / 1e3) end
    return tostring(math.floor(n + 0.5))
end

function ADK.Clock(ms)
    local s = math.max(0, math.floor((ms or 0) / 1000))
    return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

function ADK.PlaySound(kind)
    if not ADK.Get("playSounds") or not SOUNDS then return end
    local candidates = {
        avoid = { "DUEL_BOUNDARY_WARNING", "ABILITY_NOT_ENOUGH_STAMINA", "GENERAL_ALERT_ERROR" },
        roll  = { "DUEL_START", "COUNTDOWN_TICK", "CHAMPION_POINTS_COMMITTED" },
        death = { "LOCKPICKING_BREAK", "GENERAL_ALERT_ERROR" },
    }
    for _, key in ipairs(candidates[kind] or {}) do
        if SOUNDS[key] then PlaySound(SOUNDS[key]) return end
    end
end

local CHAT_PREFIX
function ADK.Msg(text)
    if not CHAT_PREFIX then
        local t = ADK.THEMES.Pride
        CHAT_PREFIX = ADK.Colorize(t.a1, "Anti") .. ADK.Colorize(t.a2, "DK") .. ADK.Colorize(ADK.COLORS.FAINT, " ›")
    end
    local line = CHAT_PREFIX .. " " .. tostring(text)
    if CHAT_ROUTER and CHAT_ROUTER.AddSystemMessage then CHAT_ROUTER:AddSystemMessage(line) else d(line) end
end

function ADK.Error(context, err)
    ADK.Msg(ADK.Colorize(ADK.COLORS.DANGER, context .. " error: ") .. tostring(err))
end

--- Wrap a handler so an error in it can never escape into the game or into
--- LibFights' own event handling. Each handler reports its first error (and
--- every 100th after that) instead of spamming chat every frame.
local errorCounts = {}
function ADK.Guard(label, fn)
    return function(...)
        local ok, err = pcall(fn, ...)
        if not ok then
            local n = (errorCounts[label] or 0) + 1
            errorCounts[label] = n
            if n == 1 or n % 100 == 0 then
                ADK.Error(label, tostring(err) .. (n > 1 and (" (x" .. n .. ")") or ""))
            end
        end
        return ok and err or nil
    end
end

-- Sub-namespaces
ADK.Data     = ADK.Data or {}
ADK.Feed     = ADK.Feed or {}
ADK.Trackers = ADK.Trackers or {}
ADK.UI       = ADK.UI or {}
ADK.Config   = ADK.Config or {}
