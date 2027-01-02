KoS_SupportTracker = KoS_SupportTracker or {}
local K = KoS_SupportTracker

K.ADDON_NAME = "KoS_SupportTracker"
K.VERSION = "4.2.1"
K.MAX_SAVED_FIGHTS = 60
K.MAX_TRASH_FIGHTS = 15
K.MIN_TRASH_SAVE_MS = 5000
K.MAX_TIMELINE_BUCKETS = 360
K.MAX_SAVED_INCOMING_ABILITIES = 28
K.MAX_PLAYER_DEATH_RECAPS = 6
K.PVE_RESIST_CAP = 33100
K.DEFAULT_ULT_CAP = 500

-- Conservative fallback max durations (ms) when ESO omits endTime on EFFECT_CHANGED
K.EFFECT_FALLBACK_MAX_MS = {
    ["off balance"] = 7000,
    ["major vulnerability"] = 12000,
    ["major force"] = 10000,
    ["aggressive horn"] = 30000,
    ["war horn"] = 30000,
    ["minor brittle"] = 15000,
    ["crusher"] = 15000,
    ["major breach"] = 15000,
    ["minor breach"] = 15000,
    ["major maim"] = 15000,
    ["minor maim"] = 15000,
    ["minor vulnerability"] = 15000,
    ["combat prayer"] = 10000,
    ["minor berserk"] = 12000,
}
K.DEFAULT_EFFECT_FALLBACK_MAX_MS = 30000

-- v3.8.0 Directional/ground/group buffs tracked for per-cast target reach (non-Solo)
K.REACH_BUFF_NAMES = {
    ["combat prayer"] = true,
    ["minor berserk"] = true,
    ["minor resolve"] = true,
    ["aggressive horn"] = true,
    ["war horn"] = true,
    ["major force"] = true,
    ["powerful assault"] = true,
    ["major courage"] = true,
}



function K.GetDamageTypeInfo(damageType)
    if DAMAGE_TYPE_PHYSICAL and damageType == DAMAGE_TYPE_PHYSICAL then return "Phys", { 0.78, 0.68, 0.52, 0.85 } end
    if DAMAGE_TYPE_FIRE and damageType == DAMAGE_TYPE_FIRE then return "Fire", { 0.86, 0.36, 0.24, 0.85 } end
    if DAMAGE_TYPE_SHOCK and damageType == DAMAGE_TYPE_SHOCK then return "Shck", { 0.48, 0.66, 0.90, 0.85 } end
    if DAMAGE_TYPE_COLD and damageType == DAMAGE_TYPE_COLD then return "Frst", { 0.46, 0.78, 0.88, 0.85 } end
    if DAMAGE_TYPE_MAGIC and damageType == DAMAGE_TYPE_MAGIC then return "Mag", { 0.64, 0.50, 0.88, 0.85 } end
    if DAMAGE_TYPE_POISON and damageType == DAMAGE_TYPE_POISON then return "Pois", { 0.48, 0.76, 0.38, 0.85 } end
    if DAMAGE_TYPE_DISEASE and damageType == DAMAGE_TYPE_DISEASE then return "Dis", { 0.56, 0.66, 0.32, 0.85 } end
    if DAMAGE_TYPE_BLEED and damageType == DAMAGE_TYPE_BLEED then return "Bld", { 0.82, 0.24, 0.28, 0.85 } end
    if DAMAGE_TYPE_OBLIVION and damageType == DAMAGE_TYPE_OBLIVION then return "Oblv", { 0.92, 0.30, 0.60, 0.85 } end
    return "Dmg", { 0.68, 0.64, 0.58, 0.80 }
end

K.DEFAULTS = {
    role = "healer",
    roleMode = "auto",
    modeOverride = "auto", -- "auto" / "solo" / "dungeon" / "trial" / "pvp"
    consoleTab = "overview",
    hudMode = "auto", -- "auto" (ON for Tank/Healer, OFF for DPS) / "on" / "off"
    hudHidden = false,
    locked = false,
    offsetX = 390,
    offsetY = 20,
    summaryOffsetX = 390,
    summaryOffsetY = 152,
    hudScale = 1.0,
    detailScale = 1.0,
    autoPhaseSplit = false,
    phaseThresholds = { 75, 50, 25 },
    rosterCapOverride = 0, -- 0 = auto detect (4-man dungeon / 12-man trial / live group)
    alertsMode = "off", -- "off" / "minimal" / "full"
    alertsEnabled = false,
    alertGapThresholdSec = 2.0,
    hornCalloutEnabled = true,
    tauntCountdownEnabled = true,
    syncEnabled = true,
    bossOnlyFilter = false,
    autoHideSummarySec = 0, -- 0 = stay visible until next fight starts or manual dismiss
    v372DefaultsMigrated = false,
    migratedModeAutoV377 = false,
    migratedRoleAutoV383 = false,
    migratedModeAutoV384 = false,
    migratedAutoSplitOffV387 = false,
    migratedHudModeV414 = false,
    exportedReports = {},
    savedFights = {},
    bestBossFights = {},
    encounterCounter = 0,
}

-- Cached abilityId -> formatted display name, lowercase name, and real ESO icon path
K.abilityNameCache = {}
K.abilityLowerCache = {}
K.abilityIconCache = {}
K.abilityIdIconCache = {}

function K.CacheAbilityIcon(abilityId, lowerName, iconPath)
    local icon = iconPath
    if (not icon or icon == "" or string.find(icon, "icon_missing", 1, true)) and abilityId and type(abilityId) == "number" and abilityId > 0 and GetAbilityIcon then
        local apiIcon = GetAbilityIcon(abilityId)
        if type(apiIcon) == "string" and apiIcon ~= "" and not string.find(apiIcon, "icon_missing", 1, true) then
            icon = apiIcon
        end
    end
    if type(icon) == "string" and icon ~= "" and not string.find(icon, "icon_missing", 1, true) then
        if abilityId and type(abilityId) == "number" and abilityId > 0 then
            K.abilityIdIconCache[abilityId] = icon
        end
        if type(lowerName) == "string" and lowerName ~= "" then
            K.abilityIconCache[lowerName] = icon
        end
    end
end

function K.GetCachedAbilityIcon(nameOrLower, abilityId)
    if abilityId and type(abilityId) == "number" and abilityId > 0 then
        local byId = K.abilityIdIconCache[abilityId]
        if byId then return byId end
        if GetAbilityIcon then
            local apiIcon = GetAbilityIcon(abilityId)
            if type(apiIcon) == "string" and apiIcon ~= "" and not string.find(apiIcon, "icon_missing", 1, true) then
                K.abilityIdIconCache[abilityId] = apiIcon
                if type(nameOrLower) == "string" and nameOrLower ~= "" then
                    K.abilityIconCache[string.lower(nameOrLower)] = apiIcon
                end
                return apiIcon
            end
        end
    end
    if type(nameOrLower) == "string" and nameOrLower ~= "" then
        local lower = string.lower(nameOrLower)
        if K.abilityIconCache[lower] then
            return K.abilityIconCache[lower]
        end
    end
    return nil
end

function K.GetCachedAbilityNames(abilityId, fallbackName)
    if abilityId and type(abilityId) == "number" and abilityId > 0 then
        local cached = K.abilityNameCache[abilityId]
        if cached then
            return cached, K.abilityLowerCache[abilityId]
        end
        local raw = (fallbackName and fallbackName ~= "") and fallbackName or (GetAbilityName and GetAbilityName(abilityId)) or ""
        if raw ~= "" then
            local clean = zo_strformat("<<C:1>>", raw)
            local lower = string.lower(clean)
            K.abilityNameCache[abilityId] = clean
            K.abilityLowerCache[abilityId] = lower
            return clean, lower
        end
    end
    if fallbackName and fallbackName ~= "" then
        local clean = zo_strformat("<<C:1>>", fallbackName)
        return clean, string.lower(clean)
    end
    return "", ""
end

-- Built-in crisp fallback icons for core buff/debuff/stat rows when not yet observed in combat
K.FALLBACK_ICONS = {
    ["major resolve"] = "/esoui/art/icons/ability_buff_major_resolve.dds",
    ["minor resolve"] = "/esoui/art/icons/ability_buff_minor_resolve.dds",
    ["major courage"] = "/esoui/art/icons/ability_buff_major_courage.dds",
    ["minor courage"] = "/esoui/art/icons/ability_buff_minor_courage.dds",
    ["major force"] = "/esoui/art/icons/ability_buff_major_force.dds",
    ["minor force"] = "/esoui/art/icons/ability_buff_minor_force.dds",
    ["major berserk"] = "/esoui/art/icons/ability_buff_major_berserk.dds",
    ["minor berserk"] = "/esoui/art/icons/ability_buff_minor_berserk.dds",
    ["major slayer"] = "/esoui/art/icons/ability_buff_major_slayer.dds",
    ["minor slayer"] = "/esoui/art/icons/ability_buff_minor_slayer.dds",
    ["major vitality"] = "/esoui/art/icons/ability_buff_major_vitality.dds",
    ["minor vitality"] = "/esoui/art/icons/ability_buff_minor_vitality.dds",
    ["major protection"] = "/esoui/art/icons/ability_buff_major_protection.dds",
    ["minor protection"] = "/esoui/art/icons/ability_buff_minor_protection.dds",
    ["major expedition"] = "/esoui/art/icons/ability_buff_major_expedition.dds",
    ["major brutality"] = "/esoui/art/icons/ability_buff_major_brutality.dds",
    ["major breach"] = "/esoui/art/icons/ability_debuff_major_breach.dds",
    ["minor breach"] = "/esoui/art/icons/ability_debuff_minor_breach.dds",
    ["major vulnerability"] = "/esoui/art/icons/ability_debuff_major_vulnerability.dds",
    ["minor vulnerability"] = "/esoui/art/icons/ability_debuff_minor_vulnerability.dds",
    ["major maim"] = "/esoui/art/icons/ability_debuff_major_maim.dds",
    ["minor maim"] = "/esoui/art/icons/ability_debuff_minor_maim.dds",
    ["minor brittle"] = "/esoui/art/icons/ability_debuff_minor_brittle.dds",
    ["off balance"] = "/esoui/art/icons/ability_debuff_offbalance.dds",
    ["crusher"] = "/esoui/art/icons/ability_debuff_minor_breach.dds",
    ["stagger"] = "/esoui/art/icons/ability_dragonknight_004_b.dds",
    ["combat prayer"] = "/esoui/art/icons/ability_restorationstaff_003_b.dds",
    ["energy orb"] = "/esoui/art/icons/ability_undaunted_004_b.dds",
    ["radiating regeneration"] = "/esoui/art/icons/ability_restorationstaff_002_b.dds",
    ["echoing vigor"] = "/esoui/art/icons/ability_ava_005_a.dds",
    ["aggressive horn"] = "/esoui/art/icons/ability_ava_003_a.dds",
    ["war horn"] = "/esoui/art/icons/ability_ava_003.dds",
}

-- Canonical ESO ability IDs for live icon lookup when an effect hasn't fired yet
K.FALLBACK_ABILITY_IDS = {
    ["crusher"] = 17906,
    ["aggressive horn"] = 40223,
    ["war horn"] = 38563,
    ["combat prayer"] = 40094,
    ["energy orb"] = 42028,
}

function K.ResolveDisplayIcon(name, abilityId)
    local cached = K.GetCachedAbilityIcon(name, abilityId)
    if cached then return cached end
    if type(name) == "string" and name ~= "" then
        local lower = string.lower(name)
        local fallbackId = K.FALLBACK_ABILITY_IDS and K.FALLBACK_ABILITY_IDS[lower]
        if fallbackId then
            local apiIcon = K.GetCachedAbilityIcon(name, fallbackId)
            if apiIcon then return apiIcon end
        end
        if K.FALLBACK_ICONS[lower] then
            return K.FALLBACK_ICONS[lower]
        end
    end
    return nil
end

-- Comprehensive PvE & PvP support buff lookup (lowercase normalized)
K.SUPPORT_BUFF_NAMES = {
    -- Major / Minor Buffs
    ["minor berserk"] = true,
    ["major berserk"] = true,
    ["minor courage"] = true,
    ["major courage"] = true,
    ["minor force"] = true,
    ["major force"] = true,
    ["minor slayer"] = true,
    ["major slayer"] = true,
    ["minor resolve"] = true,
    ["major resolve"] = true,
    ["minor intellect"] = true,
    ["major intellect"] = true,
    ["minor endurance"] = true,
    ["major endurance"] = true,
    ["minor fortitude"] = true,
    ["major fortitude"] = true,
    ["minor mending"] = true,
    ["major mending"] = true,
    ["minor heroism"] = true,
    ["major heroism"] = true,
    ["minor protection"] = true,
    ["major protection"] = true,
    ["minor evasion"] = true,
    ["major evasion"] = true,
    ["minor vitality"] = true,
    ["major vitality"] = true,
    ["minor expedition"] = true,
    ["major expedition"] = true,
    ["minor toughness"] = true,
    ["major toughness"] = true,
    ["minor sorcery"] = true,
    ["major sorcery"] = true,
    ["minor brutality"] = true,
    ["major brutality"] = true,
    ["minor prophecy"] = true,
    ["major prophecy"] = true,
    ["minor savagery"] = true,
    ["major savagery"] = true,
    ["minor aegis"] = true,
    ["major aegis"] = true,
    ["empower"] = true,

    -- Core Healer & Support Skills
    ["combat prayer"] = true,
    ["radiating regeneration"] = true,
    ["rapid regeneration"] = true,
    ["illustrious healing"] = true,
    ["healing springs"] = true,
    ["orb of light"] = true,
    ["energy orb"] = true,
    ["necrotic orb"] = true,
    ["vigor"] = true,
    ["echoing vigor"] = true,
    ["resolving vigor"] = true,
    ["aggressive horn"] = true,
    ["war horn"] = true,
    ["barrier"] = true,
    ["replenishing barrier"] = true,
    ["reviving barrier"] = true,
    ["mystic guard"] = true,
    ["stalwart guard"] = true,
    ["blood altar"] = true,
    ["sanguine altar"] = true,
    ["overflowing altar"] = true,
    ["sacred ground"] = true,
    ["hold the line"] = true,
    ["illuminate"] = true,
    ["living dark"] = true,
    ["runeguard of freedom"] = true,
    ["monolith of storms"] = true,

    -- Trial / Dungeon / PvP Support Sets
    ["spell power cure"] = true,
    ["vestment of olorime"] = true,
    ["olorime"] = true,
    ["powerful assault"] = true,
    ["martial knowledge"] = true,
    ["jorvuld's guidance"] = true,
    ["wretched vitality"] = true,
    ["pillager's profit"] = true,
    ["saxhleel champion"] = true,
    ["master architect"] = true,
    ["war machine"] = true,
    ["roaring opportunist"] = true,
    ["pearlescent ward"] = true,
    ["symphony of blades"] = true,
    ["meritorious service"] = true,
    ["lucent echoes"] = true,
    ["claw of yolnahkriin"] = true,
    ["spaulder of ruin"] = true,
    ["tzogvin's warband"] = true,
    ["brittle"] = true,
    ["weakness"] = true,
    ["elemental catalyst"] = true,
    ["turning tide"] = true,
    ["pearls of ehlnofey"] = true,
}

-- Comprehensive PvE & PvP target debuff lookup (lowercase normalized)
K.TARGET_DEBUFF_NAMES = {
    ["major breach"] = true,
    ["minor breach"] = true,
    ["major vulnerability"] = true,
    ["minor vulnerability"] = true,
    ["minor brittle"] = true,
    ["major brittle"] = true,
    ["major maim"] = true,
    ["minor maim"] = true,
    ["major cowardice"] = true,
    ["minor cowardice"] = true,
    ["major defile"] = true,
    ["minor defile"] = true,
    ["major uncertainty"] = true,
    ["minor uncertainty"] = true,
    ["minor enervation"] = true,
    ["major enervation"] = true,
    ["minor magickasteal"] = true,
    ["minor lifesteal"] = true,
    ["off balance"] = true,
    ["off-balance"] = true,
    ["stagger"] = true,
    ["crusher"] = true,
    ["crushing"] = true,
    ["glyph of crushing"] = true,
    ["weakening"] = true,
    ["pierce armor"] = true,
    ["puncture"] = true,
    ["ransack"] = true,
    ["elemental drain"] = true,
    ["elemental susceptibility"] = true,
    ["blockade of storms"] = true,
    ["unstable wall of storms"] = true,
    ["wall of elements"] = true,
    ["razor caltrops"] = true,
    ["contagion"] = true,
    ["engulfing flames"] = true,
    ["taunt"] = true,
    ["taunted"] = true,
    ["roar of alkosh"] = true,
    ["alkosh"] = true,
    ["line-breaker"] = true,
    ["tremorscale"] = true,
    ["crimson oath's rive"] = true,
    ["turning tide"] = true,
    ["elemental catalyst"] = true,
    ["zen's redress"] = true,
    ["touch of z'en"] = true,
    ["z'en's redress"] = true,
    ["martial knowledge"] = true,
    ["lucent echoes"] = true,
    ["leeching plate"] = true,
    ["silver leash"] = true,
    ["unrelenting grip"] = true,
    ["void bash"] = true,
    ["rush of agony"] = true,
}

K.TAUNT_ABILITY_NAMES = {
    ["pierce armor"] = true,
    ["puncture"] = true,
    ["ransack"] = true,
    ["inner fire"] = true,
    ["inner rage"] = true,
    ["inner beast"] = true,
    ["frost clench"] = true,
    ["destructive clench"] = true,
    ["tormentor"] = true,
    ["taunt"] = true,
    ["taunted"] = true,
}

K.SYNERGY_NAMES = {
    ["combustion"] = true,
    ["healing combustion"] = true,
    ["blessed shards"] = true,
    ["holy shards"] = true,
    ["purify"] = true,
    ["bone shield"] = true,
    ["spinal surge"] = true,
    ["radiate"] = true,
    ["blood feast"] = true,
    ["blood funnel"] = true,
    ["harvest"] = true,
    ["supernova"] = true,
    ["gravity crush"] = true,
    ["conduit"] = true,
    ["charged lightning"] = true,
    ["impale"] = true,
    ["hidden refresh"] = true,
    ["soul leech"] = true,
    ["black widow"] = true,
    ["arachnophobia"] = true,
    ["shackle"] = true,
    ["ignite"] = true,
    ["grave robber"] = true,
    ["pure agony"] = true,
    ["runebreak"] = true,
    ["passage"] = true,
    ["gripping shards"] = true,
    ["sanguine burst"] = true,
    ["icy escape"] = true,
    ["spawn broodlings"] = true,
}

K.PURGE_NAMES = {
    ["purge"] = true,
    ["cleanse"] = true,
    ["efficient purge"] = true,
    ["extended ritual"] = true,
    ["ritual of retribution"] = true,
    ["purify"] = true,
    ["purging ritual"] = true,
    ["hexproof"] = true,
    ["expunge and modify"] = true,
    ["expunge"] = true,
    ["cleansing ritual"] = true,
}

K.BREAK_FREE_NAMES = {
    ["break free"] = true,
    ["cc break"] = true,
}

-- Mode-tailored checklists
K.HEALER_CHECKLIST = {
    "Combat Prayer",
    "Major Courage",
    "Minor Berserk",
    "Major Force",
    "Energy Orb",
    "Radiating Regeneration",
}

K.HEALER_12MAN_CHECKLIST = {
    "Pillager's Profit",
    "Roaring Opportunist",
    "Major Slayer",
    "Aggressive Horn",
    "Major Courage",
}

K.TANK_CHECKLIST = {
    "Major Breach",
    "Minor Breach",
    "Crusher",
    "Major Vulnerability",
    "Minor Brittle",
    "Off Balance",
}

K.PVP_CHECKLIST = {
    "Major Resolve",
    "Major Vitality",
    "Major Expedition",
    "Minor Berserk",
    "Major Protection",
    "Echoing Vigor",
}

K.SOLO_CHECKLIST = {
    "Major Resolve",
    "Minor Force",
    "Major Brutality",
    "Major Breach",
    "Minor Berserk",
}

function K.GetActiveChecklist(modeTag, role)
    if modeTag == "PvP" then
        return K.PVP_CHECKLIST, "buff"
    elseif modeTag == "Solo" then
        return K.SOLO_CHECKLIST, "buff"
    elseif role == "tank" then
        return K.TANK_CHECKLIST, "debuff"
    elseif modeTag == "12-Man" then
        return K.HEALER_12MAN_CHECKLIST, "buff"
    else
        return K.HEALER_CHECKLIST, "buff"
    end
end

-- Boss Debuff & Penetration Shred Audit (target threshold: >=85% green, 60-84% gold, <60% crimson)
K.BOSS_DEBUFF_AUDIT = {
    "Major Breach",
    "Minor Breach",
    "Crusher",
    "Major Vulnerability",
    "Minor Vulnerability",
    "Off Balance",
    "Minor Brittle",
    "Major Maim",
    "Minor Maim",
    "Stagger",
}

-- Meta Set & Proc Tracker (case-insensitive substring match against EVENT_EFFECT_CHANGED)
K.META_SET_TRACKER = {
    { key = "spc_olo",    label = "SPC / Olorime",      patterns = { "major courage", "spell power cure", "olorime" } },
    { key = "ro_jorv",    label = "RO / Jorvuld",       patterns = { "major slayer", "roaring opportunist", "jorvuld" } },
    { key = "pa",         label = "Powerful Assault",   patterns = { "powerful assault" } },
    { key = "pillager",   label = "Pillager's Profit",  patterns = { "pillager" } },
    { key = "sax_horn",   label = "Saxhleel / Horn",    patterns = { "major force", "saxhleel", "aggressive horn", "war horn" } },
    { key = "turn_tide",  label = "Turning Tide",       patterns = { "turning tide", "major vulnerability" } },
    { key = "lucent",     label = "Lucent Echoes",      patterns = { "lucent echoes" } },
    { key = "pearls",     label = "Pearls of Ehlnofey", patterns = { "pearls of ehlnofey" } },
    { key = "ec",         label = "Elem Catalyst",      patterns = { "elemental catalyst", "brittle", "weakness" } },
}

-- Core group buffs audited for per-player gaps & lowest-covered ally
K.CORE_GROUP_BUFFS = {
    "minor berserk",
    "minor resolve",
    "major courage",
    "major force",
    "aggressive horn",
    "powerful assault",
}

-- Abilities that provide group synergies when cast by the player
K.SYNERGY_PROVIDER_NAMES = {
    ["energy orb"] = true,
    ["necrotic orb"] = true,
    ["healing orb"] = true,
    ["luminous shards"] = true,
    ["blazing spear"] = true,
    ["spear shards"] = true,
    ["blood altar"] = true,
    ["overflowing altar"] = true,
    ["sanguine altar"] = true,
    ["bone shield"] = true,
    ["bone surge"] = true,
    ["spiked bone shield"] = true,
    ["liquid lightning"] = true,
    ["lightning flood"] = true,
    ["boneyard"] = true,
    ["unnerving boneyard"] = true,
    ["avid boneyard"] = true,
    ["trapping webs"] = true,
    ["shadow silk"] = true,
    ["tangling webs"] = true,
}

-- Key member-level debuff keywords (PvP-friendly, PvE-safe; case-insensitive substring)
K.KEY_MEMBER_DEBUFF_KEYWORDS = {
    "defile", "breach", "vulnerability", "vexation", "maim",
    "burning", "poison", "diseas", "chilled", "concuss",
    "off balance", "off-balance", "stun", "root", "snare",
    "immobiliz", "silence", "fear", "chill", "bleed",
}

function K.IsPurgeLikeAbility(lowerName)
    if type(lowerName) ~= "string" or lowerName == "" then return false end
    if K.PURGE_NAMES and K.PURGE_NAMES[lowerName] then return true end
    return string.find(lowerName, "purge", 1, true) ~= nil
        or string.find(lowerName, "cleanse", 1, true) ~= nil
        or string.find(lowerName, "purify", 1, true) ~= nil
        or string.find(lowerName, "expunge", 1, true) ~= nil
        or string.find(lowerName, "ritual", 1, true) ~= nil
        or string.find(lowerName, "hexproof", 1, true) ~= nil
end

function K.IsKeyMemberDebuffName(lowerName)
    if type(lowerName) ~= "string" or lowerName == "" then return false end
    for _, kw in ipairs(K.KEY_MEMBER_DEBUFF_KEYWORDS or {}) do
        if string.find(lowerName, kw, 1, true) then
            return true
        end
    end
    return false
end
