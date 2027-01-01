-- The buffs that can be picked. "ids" are seeds: the tracker also matches any
-- effect that shares the same in-game name, so every source of a buff counts.
PixelGroupBuffs = { name = "PixelGroupBuffs", version = "3.1.0", NUM_PANELS = 6 }
local PGB = PixelGroupBuffs

PGB.BUFFS = {
    { key = "none", name = "None" },
    { key = "custom", name = "Custom (enter an ID below)" },
    { key = "maj_aegis", name = "Major Aegis", ids = { 93123 } },
    { key = "maj_berserk", name = "Major Berserk", ids = { 61745 } },
    { key = "maj_brutality", name = "Major Brutality", title = "Maj Brutal", ids = { 61665 } },
    { key = "maj_courage", name = "Major Courage", ids = { 109966 } },
    { key = "maj_endurance", name = "Major Endurance", ids = { 61705 } },
    { key = "maj_evasion", name = "Major Evasion", ids = { 61716 } },
    { key = "maj_exped", name = "Major Expedition", title = "Maj Expedit", ids = { 61736 } },
    { key = "maj_force", name = "Major Force", ids = { 61747, 40225 } },
    { key = "maj_fortitude", name = "Major Fortitude", ids = { 61698 } },
    { key = "maj_gallop", name = "Major Gallop", ids = { 63569 } },
    { key = "maj_heroism", name = "Major Heroism", ids = { 61709 } },
    { key = "maj_intellect", name = "Major Intellect", ids = { 61707 } },
    { key = "maj_mending", name = "Major Mending", ids = { 61711 } },
    { key = "maj_protect", name = "Major Protection", title = "Maj Protect", ids = { 61722 } },
    { key = "maj_resolve", name = "Major Resolve", ids = { 61694 } },
    { key = "maj_savagery", name = "Major Savagery", title = "Maj Savagery", ids = { 61667 } },
    { key = "maj_slayer", name = "Major Slayer", ids = { 93109, 93442 } },
    { key = "maj_vitality", name = "Major Vitality", title = "Maj Vitality", ids = { 61713 } },
    { key = "min_aegis", name = "Minor Aegis", ids = { 147225 } },
    { key = "min_berserk", name = "Minor Berserk", ids = { 61744 } },
    { key = "min_brutality", name = "Minor Brutality", title = "Min Brutal", ids = { 61662 } },
    { key = "min_courage", name = "Minor Courage", ids = { 147417 } },
    { key = "min_endurance", name = "Minor Endurance", ids = { 61704 } },
    { key = "min_evasion", name = "Minor Evasion", ids = { 61715 } },
    { key = "min_exped", name = "Minor Expedition", title = "Min Expedit", ids = { 61735 } },
    { key = "min_force", name = "Minor Force", ids = { 61746 } },
    { key = "min_fortitude", name = "Minor Fortitude", ids = { 61697 } },
    { key = "min_heroism", name = "Minor Heroism", ids = { 61708 } },
    { key = "min_intellect", name = "Minor Intellect", ids = { 61706 } },
    { key = "min_mending", name = "Minor Mending", ids = { 61710 } },
    { key = "min_protect", name = "Minor Protection", title = "Min Protect", ids = { 61721 } },
    { key = "min_resolve", name = "Minor Resolve", ids = { 61693 } },
    { key = "min_savagery", name = "Minor Savagery", title = "Min Savagery", ids = { 61666 } },
    { key = "min_slayer", name = "Minor Slayer", ids = { 147226, 76617 } },
    { key = "min_tough", name = "Minor Toughness", title = "Min Tough", ids = { 88490 } },
    { key = "min_vitality", name = "Minor Vitality", title = "Min Vitality", ids = { 61549 } },
    { key = "barrier", name = "Barrier (any)", title = "Barrier", ids = { 38573, 40237, 40239 } },
    { key = "empower", name = "Empower", ids = { 61737 } },
    { key = "hircine", name = "Hircine's Veneer", title = "Hircine", ids = { 47365, 88760 } },
    { key = "pearl", name = "Pearlescent Ward", title = "Pearl Ward", ids = { 172621 } },
    { key = "assault", name = "Powerful Assault", title = "Pwr Assault", ids = { 61771 } },
    { key = "regen", name = "Radiating Regeneration", title = "Rad Regen", ids = { 40079 } },
    { key = "transmute", name = "Robes of Transmutation", title = "Transmutation", ids = { 76936, 76934 } },
    { key = "sanctuary", name = "Sanctuary", ids = { 32834, 88764 } },
    { key = "vigor", name = "Vigor (any)", title = "Vigor", ids = { 61506, 61505, 61504, 61503, 61509, 61507 } },
    { key = "horn", name = "War Horn (any)", title = "War Horn", ids = { 40224, 40223, 40221, 40220, 38564, 38563 } },
    { key = "cyrodiil", name = "Ward of Cyrodiil", title = "Cyrodiil Ward", ids = { 32837 } },
    { key = "worm", name = "Worm's Raiment", ids = { 47367, 88763 } },
}

-- Update 51 folded Sorcery into Brutality and Prophecy into Savagery.
PGB.RENAMED = {
    maj_sorcery = "maj_brutality", min_sorcery = "min_brutality",
    maj_prophecy = "maj_savagery", min_prophecy = "min_savagery",
}

PGB.BUFF_BY_KEY, PGB.BUFF_BY_NAME = {}, {}
for _, buff in ipairs(PGB.BUFFS) do
    PGB.BUFF_BY_KEY[buff.key] = buff
    PGB.BUFF_BY_NAME[buff.name] = buff
end

-- The buff a panel follows, or nil when the panel is off.
local customBuffs = {}
function PGB.BuffFor(cfg)
    if cfg.buff ~= "custom" then
        local buff = PGB.BUFF_BY_KEY[cfg.buff]
        return buff and buff.ids and buff or nil
    end
    local id = tonumber(cfg.customId) or 0
    if id <= 0 or not DoesAbilityExist(id) then return nil end
    if not customBuffs[id] then
        local name = zo_strformat("<<1>>", GetAbilityName(id) or "")
        customBuffs[id] = { key = "id" .. id, name = name ~= "" and name or tostring(id), ids = { id } }
    end
    return customBuffs[id]
end

PGB.DEFAULTS = {
    enabled = true, pve = true, pvp = true, combatOnly = false, solo = false,
    x = 98, y = 30, previewCount = 4, scale = 2, panelWidth = 148, gap = 6, stacked = false,
    nameStyle = "over", font = "bold", titleFont = "bold", colorMode = "one",
    smooth = true, motion = "off", sweep = false, spark = false, pop = true, frameFx = "none", pattern = "stripe", drain = "left",
    barExtra = 0, rowGap = 1, dimLevel = 45, sort = "group", decimals = true, showAt = true,
    showSelf = true, markSelf = false, selfColor = { 0.55, 1, 0.22 }, flash = false,
    tanks = true, healers = true, damage = true, showIcon = true, showTitle = true, showCount = true,
    showNames = true, showTime = true, charNames = false, rows = "all", who = "group",
    warnOn = true, warnAt = 3, opacity = 100,
    warnColor = { 0.9, 0.16, 0.24 }, textColor = { 1, 1, 1 }, timeColor = { 1, 0.85, 0.3 },
    titleColor = { 1, 0.85, 0.3 }, countColor = { 0.55, 1, 0.22 },
    trimColor = { 0.56, 0.22, 0.78 }, tipColor = { 1, 0.55, 0.26 },
    panelColor = { 0.07, 0.043, 0.12, 0.95 }, emptyColor = { 0.02, 0.015, 0.035, 1 },
    panels = {
        { buff = "maj_courage", color = { 1, 0.76, 0.2 }, color2 = { 1, 0.35, 0.45 },    own = false, x = 40, y = 30, when = "always", customId = "", look = {}, build = "always", gear = {} },
        { buff = "assault",     color = { 0.95, 0.42, 0.24 }, color2 = { 1, 0.8, 0.3 }, own = false, x = 50, y = 30, when = "always", customId = "", look = {}, build = "always", gear = {} },
        { buff = "maj_resolve", color = { 0.3, 0.62, 1 }, color2 = { 0.5, 0.95, 1 },    own = false, x = 60, y = 30, when = "always", customId = "", look = {}, build = "always", gear = {} },
        { buff = "none",        color = { 0.36, 0.85, 0.42 }, color2 = { 0.95, 1, 0.4 }, own = false, x = 40, y = 60, when = "always", customId = "", look = {}, build = "always", gear = {} },
        { buff = "none",        color = { 0.72, 0.45, 1 }, color2 = { 1, 0.55, 0.85 },   own = false, x = 50, y = 60, when = "always", customId = "", look = {}, build = "always", gear = {} },
        { buff = "none",        color = { 0.25, 0.88, 0.85 }, color2 = { 0.45, 0.55, 1 }, own = false, x = 60, y = 60, when = "always", customId = "", look = {}, build = "always", gear = {} },
    },
}
