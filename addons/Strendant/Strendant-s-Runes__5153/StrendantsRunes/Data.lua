-- Strendant's Runes - data: rune types, defaults, profiles

StrendantsRunes = StrendantsRunes or {}
local R = StrendantsRunes

R.TEX = "StrendantsRunes/Textures/"
R.MAX_RINGS = 10
R.MIN_SLOTS, R.MAX_SLOTS = 3, 16

-- Rune symbols (the right-angle set from the design canvas); texture = sym_<code>.dds.
-- Names (3.20): the shapes' rune names, shown in the setups (saved settings keep the codes).
R.SYMBOLS = {
    { "z1", "Rise" }, { "z2", "Fall" }, { "z3", "Wane" },
    { "z4", "Wax" }, { "z5", "Shard" }, { "z6", "Anvil" },
    { "z7", "Moon" }, { "z8", "Onslaught" }, { "z9", "Exile" },
    { "a1", "Sands" }, { "a2", "Oath" }, { "b1", "Grail" },
    { "b2", "Tear" }, { "c1", "Dawn" }, { "c2", "Beacon" },
    { "d1", "Omen" }, { "d2", "Relic" }, { "e1", "Spine" },
    { "e2", "Fetter" }, { "g1", "Throne" }, { "g4", "Ruin" },
    { "g5", "Cairn" }, { "g6", "Barrow" }, { "h1", "Abyss" },
    { "h2", "Pyre" }, { "k1", "Vigil" }, { "k2", "Ward" },
    { "k4", "Eclipse" }, { "k5", "Seal" },
}
R.SYMBOL_SET = {}
for _, e in ipairs(R.SYMBOLS) do R.SYMBOL_SET[e[1]] = true end

-- the symbol sprite covers 5.2667 canvas units, the background 4.9: same scale inside one rune
R.SYMBOL_SCALE = 5.2667 / 4.9
-- effect marks (sprite size / rune size): a small circle just outside the symbol = minor, a diamond
-- outside the circle with a gap = major (its edges come closest to the circle, at 0.33 of its size)
R.MARK_MINOR, R.MARK_MAJOR = 1.08, 1.72
R.FLASK = { potion = true, food = true }          -- drawn as two crossed flask sprites instead of background + symbol
R.LOADING = { ultimate = true, cooldown = true, dot = true }   -- background fills clockwise while it charges
R.LOADING_STEPS = 24
-- resource runes fill with what you have (3.19); the empty part of the background at this share of
-- its opacity. Pies exist for these backgrounds only (pie_<bg>_1..24): others are drawn whole.
R.RES_EMPTY = 0.25
R.PIE_BG = { ci_rays = true, sq_rays = true, di_rays = true, ci_neg = true, sq_neg = true, di_neg = true }
function R.HasPie(bg) return R.PIE_BG[bg] == true end


R.TYPES = { "stamina", "magicka", "health", "block", "ultimate", "potion", "quickslot", "proc", "dot", "cooldown", "food", "cc", "alert" }
R.TYPE_LABEL = {
    stamina = "Stamina", magicka = "Magicka", health = "Health", block = "Block",
    ultimate = "Ultimate", potion = "Potion", quickslot = "Quickslot item", proc = "Proc", dot = "DoT (recast)", cooldown = "Cooldown",
    food = "Food / drink", cc = "CC / immunity", alert = "Alert",
}
-- (3.18.0: the resources on the negative backgrounds; immunity and quickslot took the frames)
R.TYPE_DEFAULT = {
    stamina  = { color = { 0.30, 1.00, 0.40 }, bg = "sq_neg", symbol = "z6" },    -- shapes match: square / diamond / circle
    magicka  = { color = { 0.30, 0.60, 1.00 }, bg = "di_neg", symbol = "z5" },
    health   = { color = { 1.00, 0.45, 0.45 }, bg = "ci_neg", symbol = "z7" },
    ultimate = { color = { 1.00, 0.80, 0.20 }, bg = "sq_rays", symbol = "k1" },
    potion   = { color = { 0.80, 0.60, 1.00 }, bg = "flask", symbol = nil },
    quickslot = { color = { 0.85, 0.85, 0.85 }, bg = "sq_frame", symbol = nil },   -- the item's own icon on the background
    proc     = { color = { 0.25, 0.95, 0.85 }, bg = "ci_text", symbol = "g1" },
    dot      = { color = { 1.00, 0.55, 0.20 }, bg = "ci_rays", symbol = "c1" },
    cooldown = { color = { 0.95, 0.95, 0.70 }, bg = "di_rays", symbol = "a1" },
    food     = { color = { 0.95, 0.75, 0.45 }, bg = "flask", symbol = nil },
    cc       = { color = { 0.75, 0.85, 1.00 }, bg = "di_frame", symbol = "a2" },
    alert    = { color = { 0.85, 0.05, 0.10 }, bg = "di_text", symbol = "z2" },
    -- 3.20: drawn with the look of your stamina or magicka rune (whichever blocking costs);
    -- this is only its look in the setup's ring diagram
    block    = { color = { 0.30, 1.00, 0.40 }, bg = "sq_neg", symbol = "z6" },
}
R.questUsers = {}           -- add-ons that asked for the quest targets (API.UseQuestTargets)
R.RESOURCE = { stamina = true, magicka = true, health = true }
-- where an ultimate rune reads from: the bar you are on, a given bar, or your companion's ultimate
R.ULT_SOURCES = { { "active", "Active bar" }, { "front", "Front bar" }, { "back", "Back bar" }, { "companion", "Companion" } }
R.POTION_LOW = 20               -- potion / quickslot: red outline at or below this many
R.FOOD_LOW = 5                  -- food: red outline when the last food you ate is down to this many
R.FOOD_ZONE_SECS = 30           -- food: lit (if missing) this long after entering a zone, besides in combat
R.WW_WARN = 100                 -- werewolf: blink while the ultimate is below this (the next upkeep)

---------------------------------------------------------------------------
-- Effect rings: a ring whose content is "buffs", "debuffs" or "status" fills itself with the
-- whitelisted effects that are on you. Buffs and debuffs: the game's Major / Minor effects
-- (told by the game's buff type of the ability: R.ParseEffect).
-- A family = a buff and its debuff counterpart with the same stat, one symbol for both.
-- The order here is the order in the ring (stable: a refreshed effect keeps its place).
---------------------------------------------------------------------------
R.EFFECT_FAMILIES = {
    { key = "berserk",      buff = { "Berserk" },               debuff = { "Maim" },          symbol = "z4" },
    { key = "protection",   buff = { "Protection" },            debuff = { "Vulnerability" }, symbol = "z6" },
    { key = "brutality",    buff = { "Brutality", "Sorcery" },                                symbol = "z1" },
    { key = "savagery",     buff = { "Savagery", "Prophecy" },  debuff = { "Uncertainty" },   symbol = "z8" },
    { key = "force",        buff = { "Force" },                 debuff = { "Enervation" },    symbol = "k2" },
    { key = "resolve",      buff = { "Resolve" },               debuff = { "Breach" },        symbol = "e1" },
    { key = "vitality",     buff = { "Vitality" },              debuff = { "Defile" },        symbol = "z7" },
    { key = "courage",      buff = { "Courage" },               debuff = { "Cowardice" },     symbol = "c1" },
    { key = "toughness",    buff = { "Toughness" },             debuff = { "Mangle" },        symbol = "d1" },
    { key = "expedition",   buff = { "Expedition" },            debuff = { "Hindrance" },     symbol = "z9" },
    { key = "heroism",      buff = { "Heroism" },               debuff = { "Timidity" },      symbol = "k1" },
    { key = "slayer",       buff = { "Slayer" },                                              symbol = "z3" },
    { key = "aegis",        buff = { "Aegis" },                                               symbol = "e2" },
    { key = "evasion",      buff = { "Evasion" },                                             symbol = "a2" },
    { key = "mending",      buff = { "Mending" },                                             symbol = "c2" },
    { key = "endurance",    buff = { "Endurance" },                                           symbol = "g1" },
    { key = "intellect",    buff = { "Intellect" },                                           symbol = "z5" },
    { key = "fortitude",    buff = { "Fortitude" },                                           symbol = "g5" },
    { key = "gallop",       buff = { "Gallop" },                                              symbol = "h2" },
    { key = "brittle",                                          debuff = { "Brittle" },       symbol = "z2" },
    { key = "lifesteal",                                        debuff = { "Lifesteal" },     symbol = "b1" },
    { key = "magickasteal",                                     debuff = { "Magickasteal" },  symbol = "b2" },
}
-- shown by default (the rest can be ticked in the whitelist): all debuffs, the buffs that matter in a fight
R.EFFECT_DEFAULT_SHOW = {
    buff = { berserk = true, protection = true, brutality = true, savagery = true, force = true, resolve = true,
             courage = true, heroism = true, slayer = true, vitality = true, evasion = true },
    debuff = true,
}

-- status effects on you; "minors" = the families of the minor debuffs a status brings along (Chilled:
-- Minor Maim and Minor Brittle): while the status is
-- on you, that minor is left out of the debuff ring (one rune, not two)
R.STATUSES = {
    { key = "burning",      label = "Burning",      names = { "burning" },                    symbol = "g1" },
    { key = "chilled",      label = "Chilled",      names = { "chilled", "chill" },           symbol = "e2", minors = { "berserk", "brittle" } },
    { key = "concussed",    label = "Concussed",    names = { "concussed", "concussion" },    symbol = "k2", minors = { "protection" } },
    { key = "diseased",     label = "Diseased",     names = { "diseased" },                   symbol = "b1", minors = { "vitality" } },
    { key = "hemorrhaging", label = "Hemorrhaging", names = { "hemorrhaging" },               symbol = "z2" },
    { key = "overcharged",  label = "Overcharged",  names = { "overcharged" },                symbol = "k4", minors = { "magickasteal" } },
    { key = "poisoned",     label = "Poisoned",     names = { "poisoned" },                   symbol = "b2" },
    { key = "sundered",     label = "Sundered",     names = { "sundered" },                   symbol = "e1", minors = { "resolve" } },
}
R.EFFECT_KINDS = { { "buffs", "Buffs (Major / Minor)" }, { "debuffs", "Debuffs (Major / Minor)" }, { "status", "Status effects" } }
R.EFFECT_COLOR = { buff = { 1, 1, 1 }, debuff = { 1, 0.55, 0.55 }, status = { 1, 0.72, 0.35 } }

-- lookups built from the lists above
R.FAMILY = {}                   -- key -> family
for i, f in ipairs(R.EFFECT_FAMILIES) do
    f.order = i
    R.FAMILY[f.key] = f
end
R.STATUS_BY_NAME = {}
for i, s in ipairs(R.STATUSES) do
    s.order = i
    for _, n in ipairs(s.names) do R.STATUS_BY_NAME[n] = s end
end

-- the account-wide effect settings (whitelist, symbols, colours, blinking, effects seen without a duration)
function R.EffectSettings()
    local sv = R.sv
    local e = sv.effects
    if type(e) ~= "table" then e = {}; sv.effects = e end
    e.show = e.show or {}
    e.sym = e.sym or {}
    e.colors = e.colors or {}
    e.perm = e.perm or {}           -- effect name -> true: seen on you with no duration (passives, sets)
    e.icons = e.icons or {}         -- "buff:berserk" -> the game's icon of the effect, once seen
    for kind, c in pairs(R.EFFECT_COLOR) do
        if type(e.colors[kind]) ~= "table" then e.colors[kind] = R.Copy(c) end
    end
    if e.blinkLast == nil then e.blinkLast = 3 end          -- blink the last seconds ...
    if e.blinkMin == nil then e.blinkMin = 10 end           -- ... of effects lasting at least this long
    if not e.defaultsSet then
        e.defaultsSet = true
        for _, f in ipairs(R.EFFECT_FAMILIES) do
            if f.buff then e.show["buff:" .. f.key] = R.EFFECT_DEFAULT_SHOW.buff[f.key] == true end
            if f.debuff then e.show["debuff:" .. f.key] = R.EFFECT_DEFAULT_SHOW.debuff == true end
        end
        for _, s in ipairs(R.STATUSES) do e.show["status:" .. s.key] = true end
    end
    return e
end

-- the symbol of a family ("berserk") or a status ("status:burning")
function R.EffectSymbol(key)
    local e = R.EffectSettings()
    local v = e.sym[key]
    if v ~= nil then return v or nil end
    if key:sub(1, 7) == "status:" then
        for _, s in ipairs(R.STATUSES) do if "status:" .. s.key == key then return s.symbol end end
        return nil
    end
    local f = R.FAMILY[key]
    return f and f.symbol
end

-- Major / Minor effects are told by the game's buff type of the ability (GetAbilityBuffType: the
-- same in every client language, and new sources of a buff are known without any list of ids):
-- buff type -> family, kind, tier (2 major, 1 minor)
local BUFF_TYPES = {
    [BUFF_TYPE_MAJOR_BERSERK] = { "berserk", "buff", 2 },        [BUFF_TYPE_MINOR_BERSERK] = { "berserk", "buff", 1 },
    [BUFF_TYPE_MAJOR_MAIM] = { "berserk", "debuff", 2 },         [BUFF_TYPE_MINOR_MAIM] = { "berserk", "debuff", 1 },
    [BUFF_TYPE_MAJOR_PROTECTION] = { "protection", "buff", 2 },  [BUFF_TYPE_MINOR_PROTECTION] = { "protection", "buff", 1 },
    [BUFF_TYPE_MAJOR_VULNERABILITY] = { "protection", "debuff", 2 }, [BUFF_TYPE_MINOR_VULNERABILITY] = { "protection", "debuff", 1 },
    [BUFF_TYPE_MAJOR_BRUTALITY] = { "brutality", "buff", 2 },    [BUFF_TYPE_MINOR_BRUTALITY] = { "brutality", "buff", 1 },
    [BUFF_TYPE_MAJOR_SORCERY_DEPRECATED] = { "brutality", "buff", 2 }, [BUFF_TYPE_MINOR_SORCERY_DEPRECATED] = { "brutality", "buff", 1 },
    [BUFF_TYPE_MAJOR_SAVAGERY] = { "savagery", "buff", 2 },      [BUFF_TYPE_MINOR_SAVAGERY] = { "savagery", "buff", 1 },
    [BUFF_TYPE_MAJOR_PROPHECY_DEPRECATED] = { "savagery", "buff", 2 }, [BUFF_TYPE_MINOR_PROPHECY_DEPRECATED] = { "savagery", "buff", 1 },
    [BUFF_TYPE_MINOR_UNCERTAINTY] = { "savagery", "debuff", 1 },
    [BUFF_TYPE_MAJOR_FORCE] = { "force", "buff", 2 },            [BUFF_TYPE_MINOR_FORCE] = { "force", "buff", 1 },
    [BUFF_TYPE_MINOR_ENERVATION] = { "force", "debuff", 1 },
    [BUFF_TYPE_MAJOR_RESOLVE] = { "resolve", "buff", 2 },        [BUFF_TYPE_MINOR_RESOLVE] = { "resolve", "buff", 1 },
    [BUFF_TYPE_MAJOR_BREACH] = { "resolve", "debuff", 2 },       [BUFF_TYPE_MINOR_BREACH] = { "resolve", "debuff", 1 },
    [BUFF_TYPE_MAJOR_VITALITY] = { "vitality", "buff", 2 },      [BUFF_TYPE_MINOR_VITALITY] = { "vitality", "buff", 1 },
    [BUFF_TYPE_MAJOR_DEFILE] = { "vitality", "debuff", 2 },      [BUFF_TYPE_MINOR_DEFILE] = { "vitality", "debuff", 1 },
    [BUFF_TYPE_MAJOR_COURAGE] = { "courage", "buff", 2 },        [BUFF_TYPE_MINOR_COURAGE] = { "courage", "buff", 1 },
    [BUFF_TYPE_MAJOR_COWARDICE] = { "courage", "debuff", 2 },    [BUFF_TYPE_MINOR_COWARDICE] = { "courage", "debuff", 1 },
    [BUFF_TYPE_MINOR_TOUGHNESS] = { "toughness", "buff", 1 },
    [BUFF_TYPE_MAJOR_MANGLE] = { "toughness", "debuff", 2 },     [BUFF_TYPE_MINOR_MANGLE] = { "toughness", "debuff", 1 },
    [BUFF_TYPE_MAJOR_EXPEDITION] = { "expedition", "buff", 2 },  [BUFF_TYPE_MINOR_EXPEDITION] = { "expedition", "buff", 1 },
    [BUFF_TYPE_MAJOR_HEROISM] = { "heroism", "buff", 2 },        [BUFF_TYPE_MINOR_HEROISM] = { "heroism", "buff", 1 },
    [BUFF_TYPE_MAJOR_TIMIDITY] = { "heroism", "debuff", 2 },     [BUFF_TYPE_MINOR_TIMIDITY] = { "heroism", "debuff", 1 },
    [BUFF_TYPE_MAJOR_SLAYER] = { "slayer", "buff", 2 },          [BUFF_TYPE_MINOR_SLAYER] = { "slayer", "buff", 1 },
    [BUFF_TYPE_MAJOR_AEGIS] = { "aegis", "buff", 2 },            [BUFF_TYPE_MINOR_AEGIS] = { "aegis", "buff", 1 },
    [BUFF_TYPE_MAJOR_EVASION] = { "evasion", "buff", 2 },        [BUFF_TYPE_MINOR_EVASION] = { "evasion", "buff", 1 },
    [BUFF_TYPE_MAJOR_MENDING] = { "mending", "buff", 2 },        [BUFF_TYPE_MINOR_MENDING] = { "mending", "buff", 1 },
    [BUFF_TYPE_MAJOR_ENDURANCE] = { "endurance", "buff", 2 },    [BUFF_TYPE_MINOR_ENDURANCE] = { "endurance", "buff", 1 },
    [BUFF_TYPE_MAJOR_INTELLECT] = { "intellect", "buff", 2 },    [BUFF_TYPE_MINOR_INTELLECT] = { "intellect", "buff", 1 },
    [BUFF_TYPE_MAJOR_FORTITUDE] = { "fortitude", "buff", 2 },    [BUFF_TYPE_MINOR_FORTITUDE] = { "fortitude", "buff", 1 },
    [BUFF_TYPE_GALLOP] = { "gallop", "buff", 2 },
    [BUFF_TYPE_MAJOR_BRITTLE] = { "brittle", "debuff", 2 },      [BUFF_TYPE_MINOR_BRITTLE] = { "brittle", "debuff", 1 },
    [BUFF_TYPE_MINOR_LIFESTEAL] = { "lifesteal", "debuff", 1 },
    [BUFF_TYPE_MINOR_MAGICKASTEAL] = { "magickasteal", "debuff", 1 },
}

-- what a game effect is: kind ("buff" / "debuff" / "status"), tier (2 major, 1 minor, 0 status),
-- the family or status, the whitelist key; nil for anything else. Major / Minor by the ability's
-- buff type (any language); status effects still by their English name (English client only).
-- Memoised by ability id and by name.
local byId, byName = {}, {}
local function ByName(name)
    local lname = zo_strlower(name or "")
    local p = byName[lname]
    if p == nil then
        local s = R.STATUS_BY_NAME[lname]
        p = s and { kind = "status", tier = 0, status = s, key = "status:" .. s.key, order = s.order, symKey = "status:" .. s.key } or false
        byName[lname] = p
    end
    return p
end
function R.ParseEffect(abilityId, name)
    -- (the game can list an effect without an ability id - seen on targets: then only its name)
    if not abilityId then return ByName(name) or nil end
    local p = byId[abilityId]
    if p ~= nil then return p or nil end
    local bt = BUFF_TYPES[GetAbilityBuffType(abilityId, "player")]
    if bt then
        local f = R.FAMILY[bt[1]]
        p = { kind = bt[2], tier = bt[3], fam = f, key = bt[2] .. ":" .. f.key, order = f.order, symKey = f.key }
        byId[abilityId] = p
        return p
    end
    p = ByName(name)
    byId[abilityId] = p
    return p or nil
end

-- color palette, shared by all characters (stored account-wide)
R.PALETTE_SIZE = 10
R.PALETTE_DEFAULT = {
    { 0.30, 1.00, 0.40 }, { 0.30, 0.60, 1.00 }, { 1.00, 0.45, 0.45 }, { 1.00, 0.80, 0.20 }, { 0.80, 0.60, 1.00 },
    { 0.25, 0.95, 0.85 }, { 0.78, 0.00, 1.00 }, { 0.85, 0.05, 0.10 }, { 0.75, 0.85, 1.00 }, { 1.00, 1.00, 1.00 },
}
function R.Palette()
    local sv = R.sv
    if type(sv.palette) ~= "table" then sv.palette = R.Copy(R.PALETTE_DEFAULT) end
    for i = 1, R.PALETTE_SIZE do
        if type(sv.palette[i]) ~= "table" then sv.palette[i] = R.Copy(R.PALETTE_DEFAULT[i]) end
    end
    return sv.palette
end
R.RESOURCE_DEFAULT = {                  -- light up at / blink at, in percent
    stamina = { 50, 25 },
    magicka = { 50, 25 },
    health  = { 75, 40 },
}
R.SKILL_RUNE = { proc = true, dot = true, cooldown = true }
-- 3.20: block rune (shown while you block): fade in / out (s), sparks per blocked hit, their size
-- and the shake (percent)
R.BLOCK_DEFAULT = { fadeIn = 0.15, fadeOut = 0.30, sparks = 8, sparkSize = 100, shake = 100 }
R.BLOCK_SPARK_MS = 150          -- at most one burst of sparks this often
R.SHIELD_WALL_IDS = { 83272, 83292, 83310 }     -- Shield Wall and its morphs: block costs nothing
R.STORMWEAVER_LINK = "|H0:item:190887:364:50:0:0:0:0:0:0:0:0:0:0:0:2048:10:0:0:0:10000:0|h|h"   -- mythic: block costs magicka
-- 3.20: proc rune: lit by a buff on you ("buff", its own duration) or by one of your own hits
-- ("hit": a set proc, lit for "dur" seconds); blinks the last "blinkLast" seconds
R.PROC_TRIGGERS = { { "buff", "Buff on me" }, { "hit", "My hit (set proc)" } }
R.PROC_DUR, R.PROC_BLINK = 10, 2
R.CATCH_SECS = 60               -- "Catch a proc" collects new buffs and your own hits this long

-- crowd control kinds for the CC rune: key, label, immunity after it ends (s), fixed light time (s), on by default
R.CC_KINDS = {
    { "stun",       "Stun",               7, 0, true },
    { "fear",       "Fear",               7, 0, true },
    { "charm",      "Charm",              7, 0, true },
    { "pull",       "Pull / levitate",    7, 0, true },
    { "knockback",  "Knockback",          7, 0, false },
    { "immobilize", "Immobilize (root)",  3, 0, true },
    { "snare",      "Snare",              3, 0, true },
    { "offbalance", "Off balance",        0, 7, true },
    { "disorient",  "Disorient",          0, 0, false },
    { "silence",    "Silence",            0, 0, false },
}

-- Enemy abilities that are dangerous in PvP. Names are matched as a part of the
-- ability name (English client), so "Dawnbreaker" also covers its morphs.
R.ALERT_DEFAULTS = {
    "Corrosive Armor",
    "Northern Storm",
    "Permafrost",
    "Sleet Storm",
    "Meteor",
    "Ice Comet",
    "Shooting Star",
    "Dawnbreaker",
    "Incapacitating Strike",
    "Soul Harvest",
    "Shifting Standard",
    "Standard of Might",
    "Goliath",
    "Rune Cage",
}

function R.Copy(t)
    if type(t) ~= "table" then return t end
    local o = {}
    for k, v in pairs(t) do o[k] = R.Copy(v) end
    return o
end

function R.NewRune(kind)
    local d = R.TYPE_DEFAULT[kind]
    local r = {
        type = kind,
        color = R.Copy(d.color),
        symbol = d.symbol,
        aActive = 100,          -- opacity in percent when the rune is lit
        aInactive = 10,         -- opacity in percent when it is not
        aBg = 50,               -- background opacity in percent, relative to the symbol
        mirror = false,         -- also show it on the opposite side of the ring
    }
    if R.RESOURCE[kind] then
        r.lit = R.RESOURCE_DEFAULT[kind][1]
        r.blink = R.RESOURCE_DEFAULT[kind][2]
    elseif R.SKILL_RUNE[kind] then
        -- proc: lit while the proc buff is on you; dot: lit while the DoT is NOT running (time to recast)
        r.abilityId = nil
        r.abilityName = ""
        r.match = ""            -- optional buff/effect name override
        if kind == "cooldown" then r.cd = 0 end   -- 0 = cooldown from the game, otherwise seconds since you used it
        if kind == "proc" then
            r.trigger = "buff"      -- R.PROC_TRIGGERS
            r.procId = nil          -- "hit": the ability id of your hit (a set proc)
            r.dur = R.PROC_DUR      -- "hit": seconds it stays lit
            r.blinkLast = R.PROC_BLINK
        end
    elseif kind == "block" then
        r.mirror = true             -- seen from behind too
        for k, v in pairs(R.BLOCK_DEFAULT) do r[k] = v end
    elseif kind == "ultimate" then
        r.src = "active"        -- R.ULT_SOURCES
    elseif kind == "potion" or kind == "quickslot" then
        r.low = R.POTION_LOW    -- red outline at or below this many (0 = never)
        if kind == "potion" then r.aFill = 80 end   -- opacity of the filling while it cools down
    elseif kind == "food" then
        r.match = ""            -- optional: name of the buff that counts as food
        r.zoneSecs = R.FOOD_ZONE_SECS
        r.low = R.FOOD_LOW
    elseif kind == "cc" then
        r.kinds = {}
        for _, k in ipairs(R.CC_KINDS) do r.kinds[k[1]] = k[5] end
    elseif kind == "alert" then
        r.secs = 5
        r.list = {}
        for _, n in ipairs(R.ALERT_DEFAULTS) do r.list[#r.list + 1] = { name = n, on = true } end
    end
    return r
end

function R.NewRing()
    return {
        enabled = true,
        height = 1.0,           -- metres above the feet
        diameter = 1.6,         -- metres
        follow = "character",
        facing = "upright",     -- "upright" = stand and turn to the camera, "outward" = stand facing out of the ring, "camera" = face the camera fully
        gap = 90,               -- degrees of the fully faded part away from the camera
        count = 10,
        depth = false,          -- the character and the world cover the runes (depth buffer)
        glow = false,           -- a soft glow behind each rune (a third more sprites)
        size = 0.35,            -- rune (background) size in metres
        plane = "horizontal",   -- "horizontal" = around the waist, "vertical" = stands like a wheel, gap toward the ground
        offX = 0,               -- metres to the right (in the ring's frame: character or camera)
        offY = 0,               -- metres forward
        runOff = 0,             -- metres the ring moves at jog speed (positive = the way you run, negative = trails)
        sprintOff = 0,          -- ... at sprint speed
        backOff = 0,            -- ... walking backwards (positive = the way you walk)
        strafeOff = 0,          -- ... strafing sideways (positive = the way you strafe)
        tiltF = 0,              -- degrees, positive = front edge down
        tiltS = 0,              -- degrees, positive = right edge down
        runesTilt = false,      -- runes lean with a tilted ring
        spin = 0,               -- degrees per second, negative = the other way
        spinWhen = "always",    -- "always" or "combat"
        spinBoost = 1,          -- spin multiplier while an alert rune is lit
        spinHome = true,        -- 3.20: when the spin stops, the runes glide back (slot 1 in front)
        barMode = "always",     -- "always" or "bars" (opacity per active bar)
        frontAlpha = 100,       -- percent, when the front bar is active
        backAlpha = 100,        -- percent, when the back bar is active
        slots = {},
    }
end

-- The default for a fresh install (3.20: Strendant's own "test" setup): resources up high,
-- alert and crowd control low at the feet, food and potion on a small ring at the waist, two
-- mirrored block runes in front, and a ring of your debuffs. Alerts, resources and crowd control
-- are invisible while inactive (0 %).
local function Set(t, v) for k, x in pairs(v) do t[k] = x end return t end
local function CC(kinds)
    local r = R.NewRune("cc")
    for k in pairs(r.kinds) do r.kinds[k] = kinds[k] == true end
    return r
end

function R.DefaultProfile()
    local res = Set(R.NewRing(), {
        height = 2.35, diameter = 1.0, count = 3, size = 0.26, gap = 0, spin = 40, spinBoost = 3,
        tiltF = 1, facing = "camera", follow = "camera",
    })
    res.slots[1] = Set(R.NewRune("magicka"), { symbol = "z5", blink = 25, lit = 50, aBg = 35, aInactive = 0 })
    res.slots[2] = Set(R.NewRune("health"), { symbol = "z7", blink = 40, lit = 75, aBg = 50, aInactive = 0 })
    res.slots[3] = Set(R.NewRune("stamina"), { symbol = "z6", blink = 25, lit = 50, aBg = 35, aInactive = 0 })

    local feet = Set(R.NewRing(), {
        height = 0.25, diameter = 1.1, count = 3, size = 0.30, gap = 85, spin = 40, spinBoost = 2.5,
        facing = "camera", follow = "character",
    })
    feet.slots[1] = Set(R.NewRune("alert"), { symbol = "z2", aInactive = 0 })
    feet.slots[2] = Set(CC({ stun = true, knockback = true, charm = true, pull = true, fear = true }),
        { symbol = "k5", color = { 0.75, 0.85, 1.00 }, aInactive = 0 })
    feet.slots[3] = Set(CC({ snare = true, immobilize = true }),
        { symbol = "z5", color = { 0.75, 0.85, 1.00 }, aInactive = 0 })

    local waist = Set(R.NewRing(), {
        height = 1.2, diameter = 0.5, count = 16, size = 0.10, gap = 120, facing = "upright", follow = "character",
        offY = -0.1, runOff = 0.3, sprintOff = 0.5, backOff = -0.1, strafeOff = 0.15,
    })
    waist.slots[7] = Set(R.NewRune("potion"), { aFill = 20, aInactive = 5 })
    waist.slots[8] = Set(R.NewRune("food"), { aInactive = 0 })

    local block = Set(R.NewRing(), {
        height = 1.5, diameter = 2.25, count = 4, size = 0.49, gap = 25, spin = -40, spinBoost = 2,
        facing = "outward", follow = "character",
    })
    block.slots[1] = Set(R.NewRune("block"), { sparks = 6 })
    block.slots[2] = R.NewRune("block")

    local debuffs = Set(R.NewRing(), {
        height = 0.65, diameter = 2.8, count = 10, size = 0.15, gap = 90, facing = "camera", follow = "character",
        auto = "debuffs",
    })

    return {
        show = "combat",        -- "never", "always", "combat"
        hideFx = "sparks",      -- "fade" or "sparks"
        compass = false,        -- flickering lights toward your waypoint and the group rally point (3.20: off by default)
        compassDiameter = 12,   -- metres
        compassHeight = 3,      -- metres above the feet
        compassDepth = false,   -- walls and the character cover the compass lights (depth buffer)
        compassShow = { waypoint = true, rally = true, leader = true, quest = true, flags = true },
        hideGameCompass = false,   -- hide the game's compass bar
        hideMounted = false,       -- hide the runes while riding
        hideDodge = true,          -- 3.20: hide the runes during a roll dodge
        sparkSize = 1.5,        -- multiplier for the spark effects
        view = "shift",         -- setup open: "shift" = camera offset moves the character left, "frame" = framed like the inventory, "off"
        camShift = 0.8,         -- horizontal camera offset used by "shift"
        perf = "balanced",      -- "quality", "balanced" or "light"
        boldBelow = 60,         -- runes smaller than this on screen (px) use the bold textures; 0 = never
        hud = { show = true, x = 0, y = 600 },
        rings = { res, feet, waist, block, debuffs },
        presets = { { name = "Preset 1", btn = { bg = "di_frame", symbol = "z2", color = { 0.30, 0.60, 1.00 } } } },
        preset = 1,
    }
end

-- bring older saved runes up to date
function R.Migrate(p)
    R.EnsurePresets(p)
    local all = { p.rings }
    for _, pr in ipairs(p.presets) do if pr.rings then all[#all + 1] = pr.rings end end
    -- 3.20: the band along the ring is gone; its settings go too
    for _, rings in ipairs(all) do
        for _, ring in ipairs(rings) do
            ring.band, ring.bandTex, ring.bandAlpha, ring.bandColor, ring.bandSize, ring.bandOrient = nil, nil, nil, nil, nil, nil
        end
    end
    for _, rings in ipairs(all) do
    for _, ring in ipairs(rings) do
        if ring.size == 0.22 then ring.size = 0.35 end   -- old untouched default: runes now carry a background
        for si = 1, ring.count or 0 do
            local rune = ring.slots and ring.slots[si]
            if rune and rune.type == "proc" and rune.mode == "dot" then rune.type = "dot" end
            if rune then rune.mode = nil end
            -- untouched old default thresholds -> new defaults
            if rune and R.RESOURCE[rune.type] and rune.lit == 30 and rune.blink == 10 then
                rune.lit, rune.blink = R.RESOURCE_DEFAULT[rune.type][1], R.RESOURCE_DEFAULT[rune.type][2]
            end
            -- 2.x runes had a futhark "shape": now a symbol + opacities
            if rune then
                local d = R.TYPE_DEFAULT[rune.type]
                rune.shape = nil
                if not R.SYMBOL_SET[rune.symbol or ""] then rune.symbol = d and d.symbol or nil end
                rune.aActive = rune.aActive or 100
                rune.aInactive = rune.aInactive or 10
                rune.aBg = rune.aBg or 50
                if rune.mirror == nil then rune.mirror = false end
            end
        end
    end
    end
end

-- Presets: sets of rings to switch between (builds). The active preset's rings live in
-- p.rings; the others keep theirs in p.presets[i].rings. The active one holds none, so no
-- table is saved twice.
R.BTN_BGS = {
    { "sq_frame", "Square frame" }, { "sq_rays", "Square rays" }, { "sq_text", "Square text" }, { "sq_neg", "Square neg." },
    { "di_frame", "Diamond frame" }, { "di_rays", "Diamond rays" }, { "di_text", "Diamond text" }, { "di_neg", "Diamond neg." },
    { "ci_frame", "Circle frame" }, { "ci_rays", "Circle rays" }, { "ci_text", "Circle text" }, { "ci_neg", "Circle neg." },
}
function R.NewPresetButton(i)
    local bgs = { "ci_frame", "di_frame", "sq_frame", "ci_rays", "di_rays", "sq_rays" }
    return {
        bg = bgs[(i - 1) % #bgs + 1],
        symbol = R.SYMBOLS[(i - 1) % #R.SYMBOLS + 1][1],
        color = R.Copy(R.PALETTE_DEFAULT[(i - 1) % #R.PALETTE_DEFAULT + 1]),
    }
end

function R.EnsurePresets(p)
    if type(p.presets) ~= "table" or #p.presets == 0 then
        p.presets = { { name = "Preset 1", btn = R.NewPresetButton(1) } }
        p.preset = 1
    end
    p.preset = math.max(1, math.min(p.preset or 1, #p.presets))
    for i, pr in ipairs(p.presets) do
        pr.name = pr.name or ("Preset " .. i)
        pr.btn = pr.btn or R.NewPresetButton(i)
        if i ~= p.preset and type(pr.rings) ~= "table" then pr.rings = { R.NewRing() } end
    end
    p.presets[p.preset].rings = nil
    if type(p.rings) ~= "table" or #p.rings == 0 then p.rings = { R.NewRing() } end
    if type(p.hud) ~= "table" then p.hud = { show = true } end
    if p.view == nil then p.view = "shift"; p.frameChar = nil end
    -- 3.11.1: bold below 60 px instead of 48 (only the old default is changed)
    if not p.boldV then
        if p.boldBelow == 48 then p.boldBelow = 60 end
        p.boldV = 1
    end
end
